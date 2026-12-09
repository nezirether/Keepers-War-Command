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
    return K.Transport.Send("STATE_REQUEST", { request = "active-recruitment" })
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
        saveRemote(fields.action, sender, fields, false)
    elseif kind == "STATE_REQUEST" and fields.request == "active-recruitment" then
        local requester, clock = key(sender), K.Native.MonotonicTime()
        if not requester or not K.Native.IsOfficer(K.Native.PlayerIdentity().name)
            or replies[requester] and clock - replies[requester] < 60 then return end
        replies[requester] = clock
        local dncSent = 0
        for _, record in ipairs(R.ListDNC(false, 500)) do
            if dncSent >= MAX_SYNC_PER_KIND then break end
            if send("sync-dnc-add", record.target, record.at, record.member) then dncSent = dncSent + 1 end
        end
        if dncSent < MAX_SYNC_PER_KIND then
            for _, record in ipairs(R.ListDNC(true, 500)) do
                if dncSent >= MAX_SYNC_PER_KIND then break end
                if record.status == "REMOVED" and send("sync-dnc-remove", record.target, record.at, record.member) then
                    dncSent = dncSent + 1
                end
            end
        end
        local now = current()
        local contactsSent = 0
        for _, record in ipairs(R.ListContacts(1000)) do
            if contactsSent >= MAX_SYNC_PER_KIND then break end
            if now and record.at >= now - COOLDOWN and send("sync-contact", record.target, record.at, record.member) then
                contactsSent = contactsSent + 1
            end
        end
    end
end)
K.On("TRANSPORT_READY", function() R.RequestSync() end)
K.On("GUILD_CONTEXT_CHANGED", function(_, newScope)
    replies, lastSyncRequest = {}, -100
    if newScope then R.RequestSync() end
end)

return R
