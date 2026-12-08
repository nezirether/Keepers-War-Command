-- Rapid response state machine shared with Claude's future UI. Location is
-- attached only after explicit own-location consent; outcomes are manual.
local _, ns = ...
local K = ns.Engine
local R = {}
K.Response = R

local VALID_RESPONDER = {
    EN_ROUTE = true, ON_SCENE = true, ENGAGED = true,
    SAFE = true, WITHDRAWN = true, MAYBE = true
}
local RESPONDER_TRANSITIONS = {
    EN_ROUTE = { ON_SCENE = true, SAFE = true, WITHDRAWN = true, MAYBE = true },
    ON_SCENE = { ENGAGED = true, SAFE = true, WITHDRAWN = true },
    ENGAGED = { SAFE = true, WITHDRAWN = true },
    SAFE = { EN_ROUTE = true },
    WITHDRAWN = { EN_ROUTE = true, MAYBE = true },
    MAYBE = { EN_ROUTE = true, WITHDRAWN = true }
}
local VALID_OUTCOME = {
    RESOLVED = true, ESCAPED = true, NO_CONTACT = true, CANCELLED = true
}
local VALID_CALL_STATE = { OPEN = true, ACTIVE = true }
local snapshotReplies = {}

local function clean(value, max)
    if type(value) ~= "string" then return nil end
    value = value:gsub("[%c|]", " "):gsub("%s+", " "):match("^%s*(.-)%s*$")
    if value == "" then return nil end
    if string.len(value) > max then value = string.sub(value, 1, max) end
    return value
end

local function callTable()
    return K.Storage.GetGuildData()
end

local function canManage(sender, call)
    if sender and call.openedBy and K.Native.NormalizeName(sender) == K.Native.NormalizeName(call.openedBy) then
        return true
    end
    return sender and K.Native.IsOfficer(sender) or false
end

local function emitChanged(call, reason)
    K.Emit("CALL_CHANGED", call, reason)
end

function R.CreateCall(reason)
    if not K.Storage.IsReady() then return nil, "saved data is not ready" end
    if not K.Storage.GetGuildScope() then return nil, "join a guild before opening a guild response call" end
    local identity = K.Native.PlayerIdentity()
    local cleanReason = clean(reason or "Guild assistance requested", 80)
    if not cleanReason then return nil, "call reason is empty" end
    local id = K.Storage.NextId("call")
    if not id then return nil, "could not allocate a call id" end
    local now = K.Native.EpochTime()
    local call = {
        id = id,
        openedBy = identity.name,
        reason = cleanReason,
        state = "OPEN",
        createdAt = now,
        expiresAt = now and now + 1800 or nil,
        responders = {},
        evidence = "player-requested",
        kind = "backup",
        urgent = true
    }
    local location = K.Native.OwnLocation()
    if location then
        call.zone = location.zone
        call.x = location.x
        call.y = location.y
        call.locationConsent = true
    end
    if not K.Storage.PutCall(call) then return nil, "could not save response call" end
    local fields = { id = id, kind = "backup", reason = cleanReason, created = tostring(now or 0) }
    if location then
        fields.zone = location.zone
        if location.x and location.y then fields.x = tostring(location.x); fields.y = tostring(location.y) end
    end
    local sent, sendErr = K.Transport.Send("CALL_OPEN", fields)
    call.syncState = sent and (sendErr == "queued" and "queued" or "sent") or "local"
    emitChanged(call, "created")
    if sent then return call end
    return call, sendErr
end

function R.AcceptCall(id)
    local call = K.Storage.FindCall(id)
    if not call then return false, "call not found" end
    if call.state ~= "OPEN" and call.state ~= "ACTIVE" then return false, "call is already closed" end
    local identity = K.Native.PlayerIdentity()
    if not identity.name then return false, "player identity unavailable" end
    local responderKey = K.Native.NormalizeName(identity.name)
    local existing = call.responders and call.responders[responderKey]
    if existing and existing.status ~= "WITHDRAWN" and existing.status ~= "MAYBE" then return true, "already responding" end
    call.responders = call.responders or {}
    call.responders[responderKey] = { name = identity.name, status = "EN_ROUTE", updatedAt = K.Native.EpochTime() }
    call.state = "ACTIVE"
    K.Storage.PutCall(call)
    local sent, err = K.Transport.Send("CALL_RESPONSE", { callId = id, status = "EN_ROUTE" })
    emitChanged(call, "accepted")
    if sent then return true end
    return false, err
end

function R.SetResponderStatus(id, status)
    status = string.upper(tostring(status or ""))
    if not VALID_RESPONDER[status] then return false, "response status is not allowed" end
    local call = K.Storage.FindCall(id)
    if not call or (call.state ~= "OPEN" and call.state ~= "ACTIVE") then return false, "active call not found" end
    local identity = K.Native.PlayerIdentity()
    local key = K.Native.NormalizeName(identity.name)
    if not key then return false, "player identity unavailable" end
    local responder = key and call.responders and call.responders[key]
    if not responder and status ~= "MAYBE" and status ~= "WITHDRAWN" then
        return false, "accept the call before changing your status"
    end
    if responder and responder.status == status then return true end
    if responder and not (RESPONDER_TRANSITIONS[responder.status] and RESPONDER_TRANSITIONS[responder.status][status]) then
        return false, "response status transition is not allowed"
    end
    call.responders = call.responders or {}
    responder = responder or { name = identity.name }
    call.responders[key] = responder
    responder.status = status
    responder.updatedAt = K.Native.EpochTime()
    if status ~= "WITHDRAWN" and status ~= "MAYBE" then call.state = "ACTIVE" end
    K.Storage.PutCall(call)
    local sent, err = K.Transport.Send("CALL_RESPONSE", { callId = id, status = status })
    emitChanged(call, "responder-status")
    if sent then return true end
    return false, err
end

function R.CloseCall(id, outcome, report)
    outcome = string.upper(tostring(outcome or ""))
    if not VALID_OUTCOME[outcome] then return false, "outcome must be explicitly reported" end
    local call = K.Storage.FindCall(id)
    if not call then return false, "call not found" end
    local identity = K.Native.PlayerIdentity()
    if not canManage(identity.name, call) then return false, "only the call owner or configured officer can close it" end
    local closedAt = K.Native.EpochTime()
    call.state = "CLOSED"
    call.outcome = outcome
    call.report = clean(report, 120)
    call.closedAt = closedAt
    call.outcomeEvidence = "player-confirmed"
    K.Storage.PutCall(call)
    local fields = { callId = id, outcome = outcome, closed = tostring(closedAt or 0) }
    if call.report then fields.report = call.report end
    local sent, err = K.Transport.Send("CALL_CLOSE", fields)
    emitChanged(call, "closed")
    if sent then return true end
    return false, err
end

function R.GetCall(id)
    return K.Storage.FindCall(id)
end

function R.OpenCall(id)
    local call = K.Storage.FindCall(id)
    if not call then return false, "call not found" end
    K.Emit("OPEN_CALL", call)
    return true, call
end

function R.ListActiveCalls()
    local data = callTable()
    local result = {}
    if not data then return result end
    local now = K.Native.EpochTime()
    for _, call in pairs(data.calls) do
        if (call.state == "OPEN" or call.state == "ACTIVE") and (not now or not call.expiresAt or call.expiresAt > now) then
            result[#result + 1] = call
        end
    end
    table.sort(result, function(a, b)
        return (a.createdAt or 0) > (b.createdAt or 0)
    end)
    return result
end

function R.ListRecentCalls(limit)
    local data = callTable()
    local result = {}
    if not data then return result end
    for _, call in pairs(data.calls) do result[#result + 1] = call end
    table.sort(result, function(a, b)
        return (a.createdAt or 0) > (b.createdAt or 0)
    end)
    limit = math.max(0, math.min(tonumber(limit) or 25, 200))
    while #result > limit do result[#result] = nil end
    return result
end

local function onPacket(kind, sender, fields)
    if not K.Storage.IsReady() then return end
    if kind == "STATE_REQUEST" then
        if fields.request ~= "active-calls" then return end
        local now = K.Native.MonotonicTime()
        for name, timestamp in pairs(snapshotReplies) do
            if now - timestamp > 60 then snapshotReplies[name] = nil end
        end
        local senderKey = K.Native.NormalizeName(sender)
        if not senderKey or snapshotReplies[senderKey] and now - snapshotReplies[senderKey] < 30 then return end
        snapshotReplies[senderKey] = now
        local calls = R.ListActiveCalls()
        -- Keep join/reload recovery bounded while allowing several simultaneous
        -- active calls to restore, not just the most recently opened one.
        for index = 1, math.min(#calls, 5) do
            local call = calls[index]
            local snapshot = {
                id = call.id, kind = call.kind or "backup", creator = call.openedBy, reason = call.reason,
                state = call.state, created = tostring(call.createdAt or 0)
            }
            if call.locationConsent and call.zone then
                snapshot.zone = call.zone
                if call.x and call.y then snapshot.x = tostring(call.x); snapshot.y = tostring(call.y) end
            end
            K.Transport.Send("CALL_SNAPSHOT", snapshot)
        end
    elseif kind == "CALL_OPEN" or kind == "CALL_SNAPSHOT" then
        if not fields.id or not fields.id:match("^[%w%-_%.]+$") or not fields.reason then return end
        if fields.kind and fields.kind ~= "backup" and fields.kind ~= "death" then return end
        if K.Storage.FindCall(fields.id) then return end
        local createdAt = tonumber(fields.created)
        local creator = kind == "CALL_SNAPSHOT" and clean(fields.creator, 96) or sender
        if not creator or not K.Native.IsGuildMember(creator) then return end
        local state = kind == "CALL_SNAPSHOT" and string.upper(fields.state or "OPEN") or "OPEN"
        if not VALID_CALL_STATE[state] then state = "OPEN" end
        local call = {
            id = fields.id,
            openedBy = creator,
            reason = clean(fields.reason, 80),
            state = state,
            createdAt = createdAt and createdAt > 0 and createdAt or nil,
            expiresAt = createdAt and createdAt > 0 and createdAt + 1800 or nil,
            responders = {}, kind = fields.kind == "death" and "death" or "backup", urgent = true,
            evidence = kind == "CALL_SNAPSHOT" and "peer-snapshot" or "guild-received",
            sharedBy = kind == "CALL_SNAPSHOT" and sender or nil
        }
        local zone = clean(fields.zone, 80)
        if zone then call.zone = zone; call.locationConsent = true end
        local x, y = tonumber(fields.x), tonumber(fields.y)
        if x and y and x >= 0 and x <= 10000 and y >= 0 and y <= 10000 then call.x, call.y = x, y end
        if not call.reason then return end
        K.Storage.PutCall(call)
        emitChanged(call, kind == "CALL_SNAPSHOT" and "recovered" or "remote-create")
    elseif kind == "CALL_RESPONSE" then
        local call = fields.callId and K.Storage.FindCall(fields.callId)
        local status = fields.status and string.upper(fields.status)
        if not call or not VALID_RESPONDER[status] or call.state == "CLOSED" then return end
        call.responders = call.responders or {}
        local responderKey = K.Native.NormalizeName(sender)
        local responder = call.responders[responderKey]
        if not responder then
            if status ~= "EN_ROUTE" and status ~= "MAYBE" and status ~= "WITHDRAWN" then return end
            responder = { name = sender }
            call.responders[responderKey] = responder
        elseif responder.status ~= status and not (RESPONDER_TRANSITIONS[responder.status] and RESPONDER_TRANSITIONS[responder.status][status]) then
            return
        end
        responder.status = status
        responder.updatedAt = K.Native.EpochTime()
        if status ~= "WITHDRAWN" and status ~= "MAYBE" then call.state = "ACTIVE" end
        K.Storage.PutCall(call)
        emitChanged(call, "remote-response")
    elseif kind == "CALL_CLOSE" then
        local call = fields.callId and K.Storage.FindCall(fields.callId)
        local outcome = fields.outcome and string.upper(fields.outcome)
        if not call or not VALID_OUTCOME[outcome] or not canManage(sender, call) then return end
        call.state = "CLOSED"
        call.outcome = outcome
        call.report = clean(fields.report, 120)
        call.closedAt = tonumber(fields.closed)
        call.outcomeEvidence = "guild-player-confirmed"
        K.Storage.PutCall(call)
        emitChanged(call, "remote-close")
    elseif kind == "GUILD_POLICY" then
        K.Storage.ApplyGuildPolicy(fields.officerRankMax, sender)
    elseif kind == "DEATH_ALERT" then
        local eventId = clean(fields.event, 80)
        if not eventId then return end
        local hash = 5381
        for index = 1, string.len(sender) do
            hash = (hash * 33 + string.byte(sender, index)) % 4294967296
        end
        local suffix = eventId:gsub("[^%w%-_%.]", ""):sub(1, 40)
        local id = "death-" .. string.format("%08x", hash) .. "-" .. suffix
        if K.Storage.FindCall(id) then return end
        local now = K.Native.EpochTime()
        local call = {
            id = id, openedBy = sender, reason = sender .. " was reported defeated",
            kind = "death", urgent = true, state = "OPEN", createdAt = now,
            expiresAt = now and now + 1800 or nil, responders = {}, evidence = "guild-message"
        }
        K.Storage.PutCall(call)
        emitChanged(call, "remote-create")
        K.Emit("GUILD_DEATH_ALERT", { sender = sender, event = eventId, evidence = "guild-message" })
    end
end

K.On("PACKET", onPacket)
