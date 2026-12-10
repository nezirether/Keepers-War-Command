-- Guild PvP bounty ledger. Pledges and payouts are user-reported accounting
-- records only; this module never moves or verifies gold.
local _, ns = ...
local K = ns.Engine
local B = {}
K.Bounties = B

local MAX_COPPER = 1000000000
local MAX_REWARD_SECONDS = 30 * 86400
local MAX_PLEDGERS = 500
local function boundedInteger(value, default, minimum, maximum)
    value = tonumber(value)
    if not value or value ~= value or value == math.huge or value == -math.huge then return default end
    return math.max(minimum, math.min(math.floor(value), maximum))
end
local function clean(value, limit)
    if type(value) ~= "string" then return nil end
    value = value:gsub("[%c|]", " "):gsub("%s+", " "):match("^%s*(.-)%s*$")
    if value == "" then return nil end
    if #value > limit then value = value:sub(1, limit) end
    return value
end
local function currentTime() return K.Native.EpochTime() end
local function memberKey(name) return K.Native.NormalizeName(name) end
local function send(fields)
    return K.Transport.Send("BOUNTY_UPDATE", fields)
end
local function totalPledged(bounty)
    local total = 0
    for _, pledge in pairs(bounty.pledges or {}) do total = total + (tonumber(pledge.copper) or 0) end
    return total
end
local function pledgeCount(bounty)
    local count = 0
    for _ in pairs(bounty.pledges or {}) do count = count + 1 end
    return count
end
local function pledgeSnapshot(bounty)
    local rows = {}
    for _, pledge in pairs(bounty.pledges or {}) do
        local member = type(pledge) == "table" and clean(pledge.name, 64)
        local copper = type(pledge) == "table" and tonumber(pledge.copper)
        if copper and (copper ~= copper or copper == math.huge or copper == -math.huge
            or copper < 1 or copper > MAX_COPPER or copper ~= math.floor(copper)) then copper = nil end
        if member and copper then
            rows[#rows + 1] = { member = member, copper = copper,
                pledgedAt = type(pledge.updatedAt) == "number" and pledge.updatedAt or nil,
                evidence = pledge.evidence == "member-pledged" and "member-pledged" or "guild-reported" }
        end
    end
    table.sort(rows, function(a, b)
        if a.copper ~= b.copper then return a.copper > b.copper end
        return string.lower(a.member) < string.lower(b.member)
    end)
    while #rows > MAX_PLEDGERS do rows[#rows] = nil end
    return rows
end

local function targetIdentityResolver()
    if not K.Storage or type(K.Storage.GetEnemies) ~= "function" then return nil end
    local names = {}
    for _, dossier in ipairs(K.Storage.GetEnemies()) do
        local key = type(dossier.name) == "string" and string.lower(dossier.name)
        if key then
            names[key] = names[key] or {}
            names[key][#names[key] + 1] = dossier
        end
    end
    return function(target)
        if type(target) ~= "string" then return nil end
        local name, realm = target:match("^([^-]+)%-(.+)$")
        if not name then name = target end
        local candidates, match, count = names[string.lower(name)] or {}, nil, 0
        local wantedRealm = realm and string.lower(realm) or nil
        for _, dossier in ipairs(candidates) do
            if not wantedRealm or string.lower(dossier.realm or "") == wantedRealm then
                count = count + 1
                match = dossier
            end
        end
        if count ~= 1 or type(match.nativeIdentity) ~= "table"
            or match.nativeIdentity.evidence ~= "native-unit-api" then return nil end
        local native = match.nativeIdentity
        local result = {
            race = clean(native.race, 32), class = clean(native.class, 32),
            level = type(native.level) == "number" and native.level >= 1 and native.level <= 100 and native.level or nil,
            sex = (native.sex == 2 or native.sex == 3) and native.sex or nil,
            zone = clean(native.zone, 80),
            observedAt = type(native.observedAt) == "number" and native.observedAt == math.floor(native.observedAt)
                and native.observedAt > 0 and native.observedAt or nil,
            evidence = "native-unit-api"
        }
        if not (result.race or result.class or result.level or result.sex) then return nil end
        return result
    end
end
local function canManage(name, bounty)
    return memberKey(name) == memberKey(bounty.owner) or K.Native.IsOfficer(name)
end
local function changed(bounty, action)
    K.Storage.PutBounty(bounty)
    K.Emit("BOUNTY_CHANGED", bounty, action)
end
local function validCopper(value, allowZero)
    value = tonumber(value)
    if not value or value ~= math.floor(value) or value < (allowZero and 0 or 1) or value > MAX_COPPER then return nil end
    return value
end
local function killAlreadyClaimed(killId, exceptId)
    for _, saved in ipairs(K.Storage.GetBounties()) do
        if saved.id ~= exceptId then
            for _, claim in pairs(saved.claims or {}) do if claim.killId == killId then return true end end
        end
    end
    return false
end
local function active(bounty, now)
    if not bounty or bounty.status ~= "ACTIVE" then return false end
    if bounty.expiresAt and now and bounty.expiresAt <= now then
        bounty.status = "EXPIRED"
        K.Storage.PutBounty(bounty)
        return false
    end
    return true
end
local function validEventTime(value, now, earliest, latest)
    value = tonumber(value)
    return value and value == math.floor(value) and value >= (earliest or 0)
        and value <= (now or value) + 300 and (not latest or value <= latest)
end

function B.Create(target, rewardCopper, durationSeconds)
    if not K.Storage.IsReady() then return nil, "saved data is unavailable" end
    if not K.Storage.GetGuildScope() then return nil, "join a guild to post a shared bounty" end
    target = clean(target, 64)
    rewardCopper = validCopper(rewardCopper, false)
    durationSeconds = tonumber(durationSeconds) or 7 * 86400
    if not target or not rewardCopper then return nil, "target and positive copper reward are required" end
    if durationSeconds ~= math.floor(durationSeconds) or durationSeconds < 3600 or durationSeconds > MAX_REWARD_SECONDS then
        return nil, "bounty duration must be between one hour and thirty days"
    end
    local now = currentTime()
    if not now then return nil, "server time is unavailable" end
    local identity = K.Native.PlayerIdentity()
    if not identity.name then return nil, "player name is unavailable" end
    local bounty = {
        id = K.Storage.NextId("bounty"), target = target, realm = identity.realm,
        rewardCopper = rewardCopper, owner = identity.name, createdAt = now,
        expiresAt = now + durationSeconds, status = "ACTIVE", pledges = {}, claims = {},
        payouts = {}, evidence = "owner-posted"
    }
    if not bounty.id or not K.Storage.PutBounty(bounty) then return nil, "bounty history is full" end
    local sent, detail = send({ action = "open", id = bounty.id, target = bounty.target,
        realm = bounty.realm or "", owner = identity.name, reward = tostring(rewardCopper),
        created = tostring(now), expires = tostring(bounty.expiresAt) })
    bounty.syncState = sent and (detail == "queued" and "queued" or "sent") or "local"
    changed(bounty, "created")
    if sent then return bounty end
    return bounty, "bounty saved locally; guild delivery failed: " .. tostring(detail)
end

local function storePledge(bounty, key, member, amount, at, evidence)
    bounty.pledges = bounty.pledges or {}
    bounty.pledgeRevisions = bounty.pledgeRevisions or {}
    local previous = bounty.pledges[key]
    local last = bounty.pledgeRevisions[key] or (previous and previous.updatedAt)
    if last and (at < last or at == last and (amount ~= 0 or not previous)) then
        return false, "pledge is unchanged or older"
    end
    if not bounty.pledgeRevisions[key] then
        local count = 0
        for _ in pairs(bounty.pledgeRevisions) do count = count + 1 end
        if count >= MAX_PLEDGERS then return false, "the bounty contributor history is full" end
    end
    if amount > 0 and not previous and pledgeCount(bounty) >= MAX_PLEDGERS then
        return false, "the bounty contributor list is full"
    end
    bounty.pledgeRevisions[key] = at
    bounty.pledges[key] = amount > 0 and { name = member, copper = amount, updatedAt = at, evidence = evidence } or nil
    return true
end

function B.Pledge(id, copper)
    local bounty = K.Storage.FindBounty(id)
    if not active(bounty, currentTime()) then return false, "active bounty not found" end
    local amount = validCopper(copper, true)
    local identity = K.Native.PlayerIdentity()
    local key = identity.name and memberKey(identity.name)
    if not amount or not key then return false, "valid pledge amount and player identity required" end
    local now = currentTime()
    if not now then return false, "server time is unavailable" end
    local stored, reason = storePledge(bounty, key, identity.name, amount, now, "member-pledged")
    if not stored then return false, reason end
    changed(bounty, amount == 0 and "pledge-withdrawn" or "pledged")
    local sent, detail = send({ action = "pledge", id = id, amount = tostring(amount), at = tostring(now or 0), member = identity.name })
    if sent then return true end
    return true, "pledge saved locally; guild delivery failed: " .. tostring(detail)
end

local function eligibleKill(id, bounty)
    local kills = K.Storage.GetCombatRecords("kill")
    for index = #kills, 1, -1 do
        local kill = kills[index]
        if kill.id == id then
            return kill.honorObserved == true and kill.context == "WORLD"
                and memberKey(kill.opponent) == memberKey(bounty.target)
                and kill.observedAt and bounty.createdAt and kill.observedAt >= bounty.createdAt, kill
        end
    end
    return false
end

function B.Claim(id, killId)
    local bounty = K.Storage.FindBounty(id)
    if not bounty or bounty.status ~= "ACTIVE" then return false, "active bounty not found" end
    local now = currentTime()
    if bounty.expiresAt and now and bounty.expiresAt <= now then return false, "bounty has expired" end
    killId = clean(killId, 96)
    if not killId then
        local kills = K.Storage.GetCombatRecords("kill")
        for index = #kills, 1, -1 do
            if eligibleKill(kills[index].id, bounty) and not killAlreadyClaimed(kills[index].id) then
                killId = kills[index].id
                break
            end
        end
    end
    local eligible, kill = eligibleKill(killId, bounty)
    if not eligible then return false, "claim requires a matching World honorable-kill record after the bounty was posted" end
    if killAlreadyClaimed(killId) then return false, "this honorable-kill record was already claimed" end
    local identity = K.Native.PlayerIdentity()
    local claimId = K.Storage.NextId("claim")
    if not claimId then return false, "could not allocate a claim id" end
    bounty.claims = bounty.claims or {}
    bounty.claims[claimId] = { id = claimId, claimant = identity.name, killId = killId,
        claimedAt = now, status = "LOCAL_VERIFIED", evidence = "local-honor-kill" }
    bounty.status = "CLAIM_REPORTED"
    bounty.claimId = claimId
    bounty.claimedAt = now
    changed(bounty, "claim")
    local sent, detail = send({ action = "claim", id = id, claim = claimId, kill = killId, at = tostring(now or 0) })
    local savedClaim = bounty.claims[claimId]
    if sent then return true, nil, savedClaim end
    return true, "claim saved locally; guild delivery failed: " .. tostring(detail), savedClaim
end

function B.ReportPayout(id, claimId, copper)
    local bounty = K.Storage.FindBounty(id)
    if not bounty then return false, "bounty not found" end
    local claim = bounty.claims and bounty.claims[claimId]
    if not claim then return false, "claim not found" end
    local identity, amount = K.Native.PlayerIdentity(), validCopper(copper, false)
    if not canManage(identity.name, bounty) then return false, "only the bounty owner or configured officer can record payout" end
    if not amount then return false, "positive copper amount required" end
    if amount > (bounty.rewardCopper or 0) + totalPledged(bounty) then return false, "reported amount exceeds bounty and pledged total" end
    bounty.payouts = bounty.payouts or {}
    if bounty.payouts[claimId] then return false, "payout already recorded for this claim" end
    local now = currentTime()
    bounty.payouts[claimId] = { claimId = claimId, copper = amount, reportedAt = now,
        reportedBy = identity.name, status = "REPORTED_PAID", evidence = "manual-member-report", receiptVerified = false }
    claim.payoutStatus = "REPORTED_PAID"
    changed(bounty, "payout-reported")
    local sent, detail = send({ action = "payout", id = id, claim = claimId,
        amount = tostring(amount), at = tostring(now or 0) })
    if sent then return true end
    return true, "payout report saved locally; guild delivery failed: " .. tostring(detail)
end

function B.AcknowledgeReceipt(id, claimId)
    local bounty = K.Storage.FindBounty(id)
    local claim = bounty and bounty.claims and bounty.claims[claimId]
    local identity = K.Native.PlayerIdentity()
    if not claim or memberKey(claim.claimant) ~= memberKey(identity.name) then return false, "only the claimant can acknowledge receipt" end
    local payout = bounty.payouts and bounty.payouts[claimId]
    if not payout or payout.status == "DISPUTED" then return false, "no undisputed reported payout exists" end
    payout.status = "RECIPIENT_REPORTED_RECEIVED"
    payout.receiptVerified = false
    payout.receiptAt = currentTime()
    claim.payoutStatus = payout.status
    changed(bounty, "receipt-reported")
    local sent, detail = send({ action = "receipt", id = id, claim = claimId, at = tostring(payout.receiptAt or 0) })
    if sent then return true end
    return true, "receipt report saved locally; guild delivery failed: " .. tostring(detail)
end

function B.DisputePayout(id, claimId)
    local bounty = K.Storage.FindBounty(id)
    local claim = bounty and bounty.claims and bounty.claims[claimId]
    local identity = K.Native.PlayerIdentity()
    local isClaimant = claim and memberKey(claim.claimant) == memberKey(identity.name)
    if not bounty or not claim or not (isClaimant or canManage(identity.name, bounty)) then return false, "only a payout party or officer can dispute it" end
    local payout = bounty.payouts and bounty.payouts[claimId]
    if not payout then return false, "payout has not been reported" end
    payout.status = "DISPUTED"
    payout.receiptVerified = false
    payout.disputedAt = currentTime()
    claim.payoutStatus = "DISPUTED"
    changed(bounty, "payout-disputed")
    local sent, detail = send({ action = "dispute", id = id, claim = claimId, at = tostring(payout.disputedAt or 0) })
    if sent then return true end
    return true, "dispute saved locally; guild delivery failed: " .. tostring(detail)
end

function B.Close(id, status)
    local bounty = K.Storage.FindBounty(id)
    if not bounty then return false, "bounty not found" end
    if status ~= "CLOSED" and status ~= "CANCELLED" then return false, "status must be CLOSED or CANCELLED" end
    local identity = K.Native.PlayerIdentity()
    if not canManage(identity.name, bounty) then return false, "only the bounty owner or configured officer can close it" end
    if status == "CANCELLED" and bounty.status ~= "ACTIVE" then return false, "only an unclaimed active bounty can be cancelled" end
    local now = currentTime()
    bounty.status, bounty.closedAt = status, now
    changed(bounty, "closed")
    local sent, detail = send({ action = "close", id = id, state = status, at = tostring(now or 0) })
    if sent then return true end
    return true, "bounty status saved locally; guild delivery failed: " .. tostring(detail)
end

function B.List(status)
    local result, now = {}, currentTime()
    for _, bounty in ipairs(K.Storage.GetBounties()) do
        if bounty.status == "ACTIVE" and bounty.expiresAt and now and bounty.expiresAt <= now then
            bounty.status = "EXPIRED"
            changed(bounty, "expired")
        end
        if not status or bounty.status == status then result[#result + 1] = bounty end
    end
    return result
end

function B.Snapshot(limit, options)
    if type(limit) == "table" then options, limit = limit, limit.limit end
    options = type(options) == "table" and options or {}
    local result, now = {}, currentTime()
    local identity = K.Native.PlayerIdentity()
    local resolver = targetIdentityResolver()
    local view = options.view
    if view ~= "mine" and view ~= "history" and view ~= "all" then view = "active" end
    local query = string.lower(clean(options.query or "", 64) or "")
    local statusFilter = type(options.status) == "string" and string.upper(options.status) or nil
    local validStatus = { ACTIVE = true, CLAIM_REPORTED = true, CLOSED = true, CANCELLED = true, EXPIRED = true }
    if statusFilter and not validStatus[statusFilter] then statusFilter = "__INVALID__" end
    local mineOnly = options.mineOnly == true or view == "mine"
    for _, bounty in ipairs(B.List()) do
        local final = bounty.status == "CLOSED" or bounty.status == "CANCELLED" or bounty.status == "EXPIRED"
        local viewMatch = view == "all" or view == "mine" and memberKey(bounty.owner) == memberKey(identity.name)
            or view == "history" and bounty.status ~= "ACTIVE"
            or view == "active" and not final
        local mine = memberKey(bounty.owner) == memberKey(identity.name)
        if viewMatch and (not mineOnly or mine) and (not statusFilter or bounty.status == statusFilter)
            and (query == "" or string.lower(bounty.target or ""):find(query, 1, true)) then
            result[#result + 1] = {
            id = bounty.id, target = bounty.target, race = bounty.race, class = bounty.class,
            targetIdentity = resolver and resolver(bounty.target) or nil,
            reward = string.format("%dg %02ds %02dc", math.floor((bounty.rewardCopper or 0) / 10000),
                math.floor((bounty.rewardCopper or 0) % 10000 / 100), (bounty.rewardCopper or 0) % 100),
            zone = bounty.lastZone, seenAge = bounty.lastSeenAt and now and math.max(0, now - bounty.lastSeenAt) or nil,
            createdAt = bounty.createdAt, expiresAt = bounty.expiresAt,
            status = bounty.status == "ACTIVE" and "active" or string.lower(bounty.status),
            mine = mine, evidence = bounty.evidence == "owner-posted" and "reported" or "observed",
            totalPledgedCopper = totalPledged(bounty), owner = bounty.owner,
            contributors = pledgeSnapshot(bounty),
            claimStatus = bounty.claimId and bounty.claims[bounty.claimId] and bounty.claims[bounty.claimId].status or nil,
            claimant = bounty.claimId and bounty.claims[bounty.claimId] and bounty.claims[bounty.claimId].claimant or nil,
            payoutStatus = bounty.claimId and bounty.claims[bounty.claimId] and bounty.claims[bounty.claimId].payoutStatus or nil
            }
        end
    end
    table.sort(result, function(a, b)
        if (a.createdAt or 0) ~= (b.createdAt or 0) then return (a.createdAt or 0) > (b.createdAt or 0) end
        return tostring(a.id) < tostring(b.id)
    end)
    local total = #result
    limit = boundedInteger(limit, 25, 0, 100)
    local offset = boundedInteger(options.offset, 0, 0, 200)
    local page = {}
    for index = offset + 1, math.min(total, offset + limit) do page[#page + 1] = result[index] end
    return page, total
end

local snapshotReplies = {}
local pendingRecovery

local function requestPage(cursor)
    return K.Transport.Send("STATE_REQUEST",
        { request = cursor == "0" and "active-bounties" or ("active-bounties:" .. cursor) })
end

function B.RequestSync()
    local scope = K.Storage.GetGuildScope()
    if not scope then return false, "guild unavailable" end
    pendingRecovery = { scope = scope, cursor = "0", at = K.Native.MonotonicTime(), pages = 0 }
    local ok, reason = requestPage("0")
    if not ok then pendingRecovery = nil end
    return ok, reason
end

local function sendBountySnapshot(bounty)
    if not send({ action = "syncopen", id = bounty.id, target = bounty.target, realm = bounty.realm or "", owner = bounty.owner,
        reward = tostring(bounty.rewardCopper), created = tostring(bounty.createdAt), expires = tostring(bounty.expiresAt) }) then return false end
    local pledges = {}
    for key, pledge in pairs(bounty.pledges or {}) do pledges[#pledges + 1] = { key = key, pledge = pledge } end
    table.sort(pledges, function(a, b) return a.key < b.key end)
    for i = 1, math.min(#pledges, 3) do
        local pledge = pledges[i].pledge
        if not send({ action = "syncpledge", id = bounty.id, amount = tostring(pledge.copper),
            at = tostring(pledge.updatedAt or bounty.createdAt), member = pledge.name }) then return false end
    end
    return true
end

local function sendActiveSnapshots(requester, cursor)
    local key, clock = memberKey(requester), K.Native.MonotonicTime()
    local identity = K.Native.PlayerIdentity()
    local officer = K.Native.IsOfficer(identity.name)
    if not key or (cursor ~= "0" and not officer) then return end
    local previous = snapshotReplies[key]
    if previous and previous.cursor == cursor and clock - previous.at < 20 then return end
    local rows = {}
    for _, bounty in ipairs(B.List("ACTIVE")) do
        if (cursor == "0" or bounty.id > cursor) and canManage(identity.name, bounty) then
            rows[#rows + 1] = bounty
        end
    end
    table.sort(rows, function(a, b) return a.id < b.id end)
    local limit = math.min(#rows, 4)
    for i = 1, limit do
        if not sendBountySnapshot(rows[i]) then return end
    end
    if officer then
        if not send({ action = "syncdone", id = limit > 0 and rows[limit].id or "none",
            member = cursor, state = #rows > limit and "MORE" or "DONE" }) then return end
    end
    snapshotReplies[key] = { at = clock, cursor = cursor }
end

local function receiveMarker(sender, fields, id)
    local pending, clock = pendingRecovery, K.Native.MonotonicTime()
    if not pending or pending.scope ~= K.Storage.GetGuildScope() or pending.cursor ~= fields.member
        or clock - pending.at > 120 or not K.Native.IsOfficer(sender) then return end
    if fields.state == "DONE" then pendingRecovery = nil; return end
    if fields.state ~= "MORE" or not id:match("^[%w%-_%.]+$") or id == "none"
        or id <= pending.cursor or pending.pages >= 49 then return end
    pending.cursor, pending.at, pending.pages = id, clock, pending.pages + 1
    if not requestPage(id) then pendingRecovery = nil end
end

local function receive(sender, fields)
    local action, id = fields.action, clean(fields.id, 96)
    if not action or not id then return end
    if action == "syncdone" then receiveMarker(sender, fields, id); return end
    local bounty = K.Storage.FindBounty(id)
    local senderKey = memberKey(sender)
    local now = currentTime()
    if action == "open" or action == "syncopen" then
        if bounty then return end
        local target, reward = clean(fields.target, 64), validCopper(fields.reward, false)
        local created, expires = tonumber(fields.created), tonumber(fields.expires)
        local owner = clean(fields.owner, 64)
        local authorized = owner and (action == "open" and memberKey(owner) == senderKey
            or action == "syncopen" and K.Native.IsGuildMember(owner) and canManage(sender, { owner = owner }))
        if not target or not reward or not created or not expires or expires <= created or expires - created > MAX_REWARD_SECONDS
            or not authorized or now and (created > now + 300 or created < now - MAX_REWARD_SECONDS) then return end
        bounty = { id = id, target = target, realm = clean(fields.realm, 64), rewardCopper = reward,
            owner = owner, createdAt = created, expiresAt = expires, status = "ACTIVE", pledges = {}, claims = {}, payouts = {},
            evidence = action == "open" and "guild-reported" or "guild-snapshot" }
        K.Storage.PutBounty(bounty); K.Emit("BOUNTY_CHANGED", bounty, "remote-created")
    elseif not bounty then return
    elseif action == "pledge" then
        local amount = validCopper(fields.amount, true)
        local member = clean(fields.member, 64) or sender
        local at = tonumber(fields.at)
        if not active(bounty, now) or not amount or memberKey(member) ~= senderKey
            or not validEventTime(at, now, bounty.createdAt, bounty.expiresAt) then return end
        if storePledge(bounty, senderKey, sender, amount, at, "guild-reported") then
            changed(bounty, "remote-pledge")
        end
    elseif action == "syncpledge" then
        local amount, member = validCopper(fields.amount, true), clean(fields.member, 64)
        local key = member and memberKey(member)
        local at = tonumber(fields.at)
        if not amount or not key or not canManage(sender, bounty) or not K.Native.IsGuildMember(member)
            or not validEventTime(at, now, bounty.createdAt, bounty.expiresAt) then return end
        if storePledge(bounty, key, member, amount, at, "guild-snapshot") then
            changed(bounty, "snapshot-pledge")
        end
    elseif action == "claim" then
        local claimId, killId, at = clean(fields.claim, 96), clean(fields.kill, 96), tonumber(fields.at)
        if not active(bounty, now) or not claimId or not killId or not validEventTime(at, now, bounty.createdAt, bounty.expiresAt)
            or bounty.claimId or killAlreadyClaimed(killId, id) then return end
        bounty.claims = bounty.claims or {}
        bounty.claims[claimId] = { id = claimId, claimant = sender, killId = killId, claimedAt = at,
            status = "MEMBER_REPORTED", evidence = "guild-reported" }
        bounty.claimId, bounty.claimedAt, bounty.status = claimId, at, "CLAIM_REPORTED"
        changed(bounty, "remote-claim")
    elseif action == "syncclaim" then
        local claimId, killId, at, member = clean(fields.claim, 96), clean(fields.kill, 96), tonumber(fields.at), clean(fields.member, 64)
        if not active(bounty, now) or not canManage(sender, bounty) or not claimId or not killId or not validEventTime(at, now, bounty.createdAt, bounty.expiresAt) or not member
            or not K.Native.IsGuildMember(member) or bounty.claimId or killAlreadyClaimed(killId, id) then return end
        bounty.claims = bounty.claims or {}
        bounty.claims[claimId] = { id = claimId, claimant = member, killId = killId, claimedAt = at,
            status = "MEMBER_REPORTED", evidence = "guild-snapshot" }
        bounty.claimId, bounty.claimedAt, bounty.status = claimId, at, "CLAIM_REPORTED"
        changed(bounty, "snapshot-claim")
    elseif action == "payout" then
        local claimId, amount = clean(fields.claim, 96), validCopper(fields.amount, false)
        local claim = claimId and bounty.claims and bounty.claims[claimId]
        local at = tonumber(fields.at) or now
        if not claim or not canManage(sender, bounty) or not amount or amount > bounty.rewardCopper + totalPledged(bounty)
            or not validEventTime(at, now, claim.claimedAt, now) then return end
        bounty.payouts = bounty.payouts or {}
        if bounty.payouts[claimId] then return end
        bounty.payouts[claimId] = { claimId = claimId, copper = amount, reportedAt = at,
            reportedBy = sender, status = "REPORTED_PAID", evidence = "manual-member-report", receiptVerified = false }
        claim.payoutStatus = "REPORTED_PAID"
        changed(bounty, "remote-payout-report")
    elseif action == "syncpayout" then
        local claimId, amount = clean(fields.claim, 96), validCopper(fields.amount, false)
        local claim = claimId and bounty.claims and bounty.claims[claimId]
        local at = tonumber(fields.at) or now
        if not claim or not canManage(sender, bounty) or not amount or amount > bounty.rewardCopper + totalPledged(bounty)
            or not validEventTime(at, now, claim.claimedAt, now) then return end
        bounty.payouts = bounty.payouts or {}
        if bounty.payouts[claimId] then return end
        bounty.payouts[claimId] = { claimId = claimId, copper = amount, reportedAt = at,
            reportedBy = sender, status = "REPORTED_PAID", evidence = "manual-member-report", receiptVerified = false }
        claim.payoutStatus = "REPORTED_PAID"
        changed(bounty, "snapshot-payout-report")
    elseif action == "receipt" or action == "dispute" then
        local claimId = clean(fields.claim, 96)
        local claim = claimId and bounty.claims and bounty.claims[claimId]
        local payout = claimId and bounty.payouts and bounty.payouts[claimId]
        local at = tonumber(fields.at) or now
        if not claim or not payout or not validEventTime(at, now, payout.reportedAt, now) then return end
        if action == "receipt" and memberKey(claim.claimant) == senderKey and payout.status ~= "DISPUTED" then
            payout.status, payout.receiptVerified, payout.receiptAt = "RECIPIENT_REPORTED_RECEIVED", false, at
            claim.payoutStatus = payout.status
            changed(bounty, "remote-receipt-report")
        elseif action == "dispute" and (memberKey(claim.claimant) == senderKey or canManage(sender, bounty)) then
            payout.status, payout.receiptVerified, payout.disputedAt = "DISPUTED", false, at
            claim.payoutStatus = payout.status
            changed(bounty, "remote-payout-dispute")
        end
    elseif action == "close" then
        local state = fields.state
        local at = tonumber(fields.at) or now
        if not canManage(sender, bounty) or (state ~= "CLOSED" and state ~= "CANCELLED")
            or not validEventTime(at, now, bounty.createdAt, now) then return end
        if state == "CANCELLED" and bounty.status ~= "ACTIVE" then return end
        bounty.status, bounty.closedAt = state, at
        changed(bounty, "remote-closed")
    end
end

K.On("PACKET", function(kind, sender, fields)
    if kind == "BOUNTY_UPDATE" then receive(sender, fields)
    elseif kind == "STATE_REQUEST" and type(fields.request) == "string" then
        local cursor = fields.request == "active-bounties" and "0"
            or fields.request:match("^active%-bounties:([%w%-_%.]+)$")
        if cursor and #cursor <= 96 then sendActiveSnapshots(sender, cursor) end
    end
end)
K.On("TRANSPORT_READY", function() B.RequestSync() end)
K.On("GUILD_CONTEXT_CHANGED", function(_, newScope)
    snapshotReplies, pendingRecovery = {}, nil
    if newScope then B.RequestSync() end
end)
return B
