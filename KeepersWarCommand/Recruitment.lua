-- Guild recruitment guardrails. Contact logging and DNC are manual and guild
-- scoped; KWC never opens a chat, sends an invite, or contacts a candidate.
local _, ns = ...
local K = ns.Engine
local R = {}
K.Recruitment = R

local COOLDOWN = 72 * 60 * 60
local MAX_SYNC_PER_KIND = 4
local MAX_RECORDS = 1000
local replies = {}
local lastSyncRequest = -100
local pendingSync

local function clean(value, limit)
    if type(value) ~= "string" then return nil end
    value = value:gsub("[%c|&=]", " "):gsub("%s+", " "):match("^%s*(.-)%s*$")
    if value == "" or #value > limit then return nil end
    return value
end
local function key(name) return K.Native.NormalizeName(name) end
local function current() return K.Native.EpochTime() end
local function recruitmentData() return K.Storage.GetRecruitmentData() end
local function boundedInteger(value, default, minimum, maximum)
    value = tonumber(value)
    if not value or value ~= value or value == math.huge or value == -math.huge then return default end
    return math.max(minimum, math.min(math.floor(value), maximum))
end
local function send(action, target, at, member)
    return K.Transport.Send("RECRUITMENT_UPDATE", { action = action, target = target,
        at = tostring(at), member = member })
end
local function changed(action, record)
    K.Emit("RECRUITMENT_CHANGED", action, record)
end
local function permission()
    local identity = K.Native.PlayerIdentity()
    if not K.Storage.GetGuildScope() or not identity.name then return false, "guild membership is required" end
    if not K.Native.IsOfficer(identity.name) then return false, "configured guild officer permission is required" end
    return true, identity
end

function R.CanContact(target, at)
    target, at = clean(target, 64), tonumber(at) or current()
    if not target or not at then return false, "candidate name or server time is unavailable" end
    if not K.Storage.GetGuildScope() then return false, "join a guild to use shared recruitment records" end
    local data, candidateKey = recruitmentData(), key(target)
    local dnc = data and data.dnc[candidateKey]
    if dnc ~= nil and (type(dnc) ~= "table" or dnc.status ~= "REMOVED") then
        return false, "candidate is on the guild Do Not Contact list", nil, "DNC"
    end
    local contact = data and data.contacts[candidateKey]
    if type(contact) == "table" and contact.at and at < contact.at + COOLDOWN then
        return false, "guild contact cooldown is active", contact.at + COOLDOWN, "COOLDOWN"
    end
    return true, nil, nil, "AVAILABLE"
end

function R.RecordContact(target)
    local allowed, reason = R.CanContact(target)
    if not allowed then return false, reason end
    local ok, identity = permission()
    if not ok then return false, identity end
    target = clean(target, 64)
    local at = current()
    local record = { target = target, at = at, member = identity.name, evidence = "officer-reported" }
    if not K.Storage.RecordRecruitContact(record) then return false, "could not save guild contact record" end
    changed("contact", record)
    local sent, detail = send("contact", target, at, identity.name)
    return true, sent and nil or ("saved locally; guild sync failed: " .. tostring(detail))
end

function R.AddDNC(target)
    local ok, identity = permission()
    if not ok then return false, identity end
    target = clean(target, 64)
    local at = current()
    if not target or not at then return false, "candidate and server time are required" end
    local record = { target = target, at = at, member = identity.name, status = "ACTIVE", evidence = "officer-reported" }
    if not K.Storage.SetRecruitDNC(record) then return false, "candidate is already listed or the DNC list is full" end
    changed("dnc-added", record)
    local sent, detail = send("dnc-add", target, at, identity.name)
    return true, sent and nil or ("saved locally; guild sync failed: " .. tostring(detail))
end

function R.RemoveDNC(target)
    local identity = K.Native.PlayerIdentity()
    if not K.Storage.GetGuildScope() or not identity.name or not K.Native.IsGuildLeader(identity.name) then
        return false, "only the verified guild leader can remove a permanent DNC entry"
    end
    target = clean(target, 64)
    local at, data = current(), recruitmentData()
    local existing = target and data and data.dnc[key(target)]
    if not target or not at or type(existing) ~= "table" or existing.status == "REMOVED" then return false, "active DNC entry not found" end
    local record = { target = target, at = at, member = identity.name, status = "REMOVED", evidence = "leader-removed" }
    if not K.Storage.RemoveRecruitDNC(record) then return false, "could not save DNC removal" end
    changed("dnc-removed", record)
    local sent, detail = send("dnc-remove", target, at, identity.name)
    return true, sent and nil or ("removal saved locally; guild sync failed: " .. tostring(detail))
end

function R.ListContacts(limit, offset)
    local data, rows = recruitmentData(), {}
    for _, record in pairs(data and data.contacts or {}) do if type(record) == "table" then rows[#rows + 1] = record end end
    table.sort(rows, function(a, b)
        if (a.at or 0) ~= (b.at or 0) then return (a.at or 0) > (b.at or 0) end
        return string.lower(a.target or "") < string.lower(b.target or "")
    end)
    local total = #rows
    limit, offset = boundedInteger(limit, 100, 0, MAX_RECORDS), boundedInteger(offset, 0, 0, MAX_RECORDS)
    local page = {}
    for index = offset + 1, math.min(total, offset + limit) do page[#page + 1] = rows[index] end
    return page, total
end

function R.ListDNC(includeRemoved, limit, offset)
    local data, rows = recruitmentData(), {}
    for _, record in pairs(data and data.dnc or {}) do
        if type(record) == "table" and (includeRemoved or record.status ~= "REMOVED") then rows[#rows + 1] = record end
    end
    table.sort(rows, function(a, b)
        if (a.at or 0) ~= (b.at or 0) then return (a.at or 0) > (b.at or 0) end
        return string.lower(a.target or "") < string.lower(b.target or "")
    end)
    local total = #rows
    limit, offset = boundedInteger(limit, 100, 0, MAX_RECORDS), boundedInteger(offset, 0, 0, MAX_RECORDS)
    local page = {}
    for index = offset + 1, math.min(total, offset + limit) do page[#page + 1] = rows[index] end
    return page, total
end

function R.Snapshot(options)
    options = type(options) == "table" and options or {}
    local limit = boundedInteger(options.limit, 100, 1, 100)
    local contactOffset = boundedInteger(options.contactOffset, 0, 0, MAX_RECORDS)
    local dncOffset = boundedInteger(options.dncOffset, 0, 0, MAX_RECORDS)
    local contacts, contactTotal = R.ListContacts(limit, contactOffset)
    local dnc, dncTotal = R.ListDNC(false, limit, dncOffset)
    return { cooldownSeconds = COOLDOWN, contacts = contacts, dnc = dnc,
        contactsPage = { limit = limit, offset = contactOffset, total = contactTotal,
            hasMore = contactOffset + #contacts < contactTotal },
        dncPage = { limit = limit, offset = dncOffset, total = dncTotal,
            hasMore = dncOffset + #dnc < dncTotal },
        evidence = "guild-member-reported" }
end

function R.RequestSync()
    local clock = K.Native.MonotonicTime()
    if not K.Storage.GetGuildScope() then return false, "guild unavailable" end
    if clock - lastSyncRequest < 30 then return false, "recruitment sync is already recent" end
    lastSyncRequest = clock
    pendingSync = { scope = K.Storage.GetGuildScope(), contactOffset = 0, dncOffset = 0,
        pages = 0, request = "active-recruitment", at = clock }
    local sent, detail = K.Transport.Send("STATE_REQUEST", { request = pendingSync.request })
    if not sent then pendingSync = nil end
    return sent, detail
end

local function requestSyncPage()
    if not pendingSync or pendingSync.scope ~= K.Storage.GetGuildScope() then pendingSync = nil; return false end
    pendingSync.request = "active-recruitment:" .. tostring(pendingSync.dncOffset)
        .. ":" .. tostring(pendingSync.contactOffset)
    pendingSync.at = K.Native.MonotonicTime()
    local sent = K.Transport.Send("STATE_REQUEST", { request = pendingSync.request })
    if not sent then pendingSync = nil end
    return sent
end

local function receiveSyncMarker(sender, fields)
    local pending, clock = pendingSync, K.Native.MonotonicTime()
    if not pending or pending.scope ~= K.Storage.GetGuildScope() or not clock
        or clock - pending.at > 120 or fields.member ~= pending.request or fields.target ~= "both"
        or not K.Native.IsOfficer(sender) then return end
    if fields.action == "syncdone-end" then pendingSync = nil; return end
    if type(fields.at) ~= "string" then pendingSync = nil; return end
    local nextDNC, nextContacts = fields.at:match("^(%d+):(%d+)$")
    nextDNC, nextContacts = tonumber(nextDNC), tonumber(nextContacts)
    if fields.action ~= "syncdone-more" or not nextDNC or not nextContacts
        or nextDNC > MAX_RECORDS or nextContacts > MAX_RECORDS
        or nextDNC < pending.dncOffset or nextContacts < pending.contactOffset
        or nextDNC == pending.dncOffset and nextContacts == pending.contactOffset or pending.pages >= 250 then
        pendingSync = nil
        return
    end
    pending.dncOffset, pending.contactOffset = nextDNC, nextContacts
    pending.pages, pending.at = pending.pages + 1, clock
    requestSyncPage()
end

local function recoveryPage(request)
    if request == "active-recruitment" then return 0, 0 end
    if type(request) ~= "string" then return nil end
    local dncOffset, contactOffset = request:match("^active%-recruitment:(%d+):(%d+)$")
    dncOffset, contactOffset = tonumber(dncOffset), tonumber(contactOffset)
    if not dncOffset or not contactOffset or dncOffset > MAX_RECORDS or contactOffset > MAX_RECORDS then return nil end
    return dncOffset, contactOffset
end

local function saveRemote(action, sender, fields, snapshot)
    local identity, at = K.Native.PlayerIdentity(), tonumber(fields.at)
    local target, member = clean(fields.target, 64), clean(fields.member, 64)
    local now = current()
    if not target or not member or not at or at ~= math.floor(at) or not now or at > now + 300 or at < now - 315360000 then return end
    local isSync = action == "sync-contact" or action == "sync-dnc-add" or action == "sync-dnc-remove"
    if isSync then
        if not K.Native.IsOfficer(sender) then return end
    end
    if not isSync and key(member) ~= key(sender) then return end
    if action == "contact" or action == "sync-contact" then
        if not isSync and (not K.Native.IsOfficer(sender) or at < now - COOLDOWN) then return end
        local record = { target = target, at = at, member = member,
            evidence = snapshot and "guild-officer-snapshot" or "officer-reported" }
        if K.Storage.RecordRecruitContact(record) then changed("contact", record) end
    elseif action == "dnc-add" or action == "sync-dnc-add" then
        if not isSync and not K.Native.IsOfficer(sender) then return end
        local record = { target = target, at = at, member = member, status = "ACTIVE",
            evidence = snapshot and "guild-officer-snapshot" or "officer-reported" }
        if K.Storage.SetRecruitDNC(record) then changed("dnc-added", record) end
    elseif action == "dnc-remove" or action == "sync-dnc-remove" then
        if not isSync and not K.Native.IsGuildLeader(sender) then return end
        local record = { target = target, at = at, member = member, status = "REMOVED",
            evidence = snapshot and "guild-officer-snapshot" or "leader-removed" }
        if K.Storage.RemoveRecruitDNC(record) then changed("dnc-removed", record) end
    end
end

K.On("PACKET", function(kind, sender, fields)
    if kind == "RECRUITMENT_UPDATE" then
        if fields.action == "syncdone-more" or fields.action == "syncdone-end" then
            receiveSyncMarker(sender, fields)
        else
            saveRemote(fields.action, sender, fields, false)
        end
    elseif kind == "STATE_REQUEST" then
        local dncOffset, contactOffset = recoveryPage(fields.request)
        local requester, clock = key(sender), K.Native.MonotonicTime()
        if dncOffset == nil or contactOffset == nil or not requester or not clock
            or not K.Native.IsOfficer(K.Native.PlayerIdentity().name) then return end
        local requestToken = fields.request == "active-recruitment" and fields.request
            or "active-recruitment:" .. tostring(dncOffset) .. ":" .. tostring(contactOffset)
        local previous = replies[requester]
        if previous and (clock - previous.at < 5
            or previous.request == requestToken and clock - previous.at < 120) then return end
        local dncRows = R.ListDNC(true, MAX_RECORDS)
        local allContacts, recentContacts = R.ListContacts(MAX_RECORDS), {}
        local serverNow = current()
        for _, record in ipairs(allContacts) do
            if serverNow and record.at >= serverNow - COOLDOWN then recentContacts[#recentContacts + 1] = record end
        end
        local dncPage, contactPage = {}, {}
        for index = dncOffset + 1, math.min(#dncRows, dncOffset + MAX_SYNC_PER_KIND) do
            dncPage[#dncPage + 1] = dncRows[index]
        end
        for index = contactOffset + 1, math.min(#recentContacts, contactOffset + MAX_SYNC_PER_KIND) do
            contactPage[#contactPage + 1] = recentContacts[index]
        end
        local allSent = true
        for _, record in ipairs(dncPage) do
            local action = record.status == "REMOVED" and "sync-dnc-remove" or "sync-dnc-add"
            if not send(action, record.target, record.at, record.member) then allSent = false; break end
        end
        if allSent then
            for _, record in ipairs(contactPage) do
                if not send("sync-contact", record.target, record.at, record.member) then allSent = false; break end
            end
        end
        if allSent then
            local nextDNC, nextContacts = dncOffset + #dncPage, contactOffset + #contactPage
            local more = nextDNC < #dncRows or nextContacts < #recentContacts
            local action = more and "syncdone-more" or "syncdone-end"
            local markerSent = send(action, "both", nextDNC .. ":" .. nextContacts, requestToken)
            if markerSent then replies[requester] = { request = requestToken, at = clock } end
        end
    end
end)
K.On("TRANSPORT_READY", function() R.RequestSync() end)
K.On("GUILD_CONTEXT_CHANGED", function(_, newScope)
    replies, lastSyncRequest, pendingSync = {}, -100, nil
    if newScope then R.RequestSync() end
end)

return R
