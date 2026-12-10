-- Scheduled guild Calls to Arms. These are voluntary PvP operations, separate
-- from urgent backup calls; attendance and outcomes remain member-reported.
local _, ns = ...
local K = ns.Engine
local O = {}
K.Operations = O

local MAX_DURATION = 24 * 60 * 60
local MAX_FUTURE = 30 * 24 * 60 * 60
local VALID_KIND = { CTA = true, PATROL = true, ESCORT = true }
local recoveryReplies = {}
local responseRequested, responseSent = {}, {}
local RESPONSE_LIMIT = 500
local RESPONSE_WINDOW = 45
local pendingRecovery

local function clean(value, limit)
    if type(value) ~= "string" then return nil end
    value = value:gsub("[%c|]", " "):gsub("%s+", " "):match("^%s*(.-)%s*$")
    if value == "" or #value > limit then return nil end
    return value
end

local function memberKey(name) return K.Native.NormalizeName(name) end
local function now() return K.Native.EpochTime() end
local function send(fields) return K.Transport.Send("CTA_UPDATE", fields) end
local function canManage(name, operation)
    return memberKey(name) == memberKey(operation.owner) or K.Native.IsOfficer(name)
end
local function changed(operation, action)
    K.Storage.PutOperation(operation)
    K.Emit("OPERATION_CHANGED", operation, action)
end

local function validWindow(startAt, endsAt, createdAt, current)
    return startAt and endsAt and createdAt and current
        and startAt == math.floor(startAt) and endsAt == math.floor(endsAt) and createdAt == math.floor(createdAt)
        and startAt >= createdAt - 300 and startAt <= createdAt + MAX_FUTURE
        and endsAt > startAt and endsAt - startAt <= MAX_DURATION
        and createdAt <= current + 300 and current - createdAt <= MAX_FUTURE
end

local function openFields(operation, action)
    local kind = operation.kind or "CTA"
    if kind ~= "CTA" then action = action .. "-" .. string.lower(kind) end
    return { action = action, id = operation.id, title = operation.title, zone = operation.zone,
        owner = operation.owner, start = tostring(operation.startAt), ends = tostring(operation.endsAt),
        at = tostring(operation.createdAt),
        started = operation.startedAt and tostring(operation.startedAt) or nil }
end

function O.Schedule(title, zone, startAt, durationSeconds, operationKind)
    if not K.Storage.IsReady() or not K.Storage.GetGuildScope() then return nil, "guild storage is unavailable" end
    local identity, current = K.Native.PlayerIdentity(), now()
    if not identity.name or not K.Native.IsOfficer(identity.name) then return nil, "only a configured guild officer can schedule a Call to Arms" end
    title, zone = clean(title, 32), clean(zone, 32)
    operationKind = type(operationKind) == "string" and string.upper(operationKind) or "CTA"
    if not VALID_KIND[operationKind] then return nil, "operation kind must be CTA, PATROL, or ESCORT" end
    startAt, durationSeconds = tonumber(startAt), tonumber(durationSeconds)
    if not title or not zone or not startAt or not durationSeconds or startAt ~= math.floor(startAt)
        or durationSeconds ~= math.floor(durationSeconds) or durationSeconds < 900 or durationSeconds > MAX_DURATION
        or not current or startAt < current - 300 or startAt > current + MAX_FUTURE then
        return nil, "title, zone, supported start time, and 15-minute to 24-hour duration are required"
    end
    local operation = { id = K.Storage.NextId("cta"), kind = operationKind, title = title, zone = zone, owner = identity.name,
        createdAt = current, startAt = startAt, endsAt = startAt + durationSeconds,
        status = "SCHEDULED", responses = {}, evidence = "guild-officer-scheduled" }
    if not operation.id or not K.Storage.PutOperation(operation) then return nil, "operation history is full" end
    local sentOk, detail = send(openFields(operation, "open"))
    operation.syncState = sentOk and (detail == "queued" and "queued" or "sent") or "local"
    changed(operation, "scheduled")
    return operation, sentOk and nil or ("saved locally; guild sync failed: " .. tostring(detail))
end

function O.List()
    local current = now()
    local result = K.Storage.GetOperations()
    for _, operation in ipairs(result) do
        if (operation.status == "SCHEDULED" or operation.status == "ACTIVE")
            and current and current > (operation.endsAt or 0) then
            operation.status = "EXPIRED"
            changed(operation, "expired")
        end
    end
    return result
end

function O.Find(id) return K.Storage.FindOperation(id) end

local function recentRecovery(cache, id, clock)
    for key, at in pairs(cache) do
        if clock - at >= RESPONSE_WINDOW then cache[key] = nil end
    end
    return cache[id] ~= nil
end

local function storeResponse(operation, member, response, at)
    local key = memberKey(member)
    local previous = operation.responses[key]
    if previous and at <= previous.at then return false, "response is unchanged or older" end
    if not previous then
        local count = 0
        for _ in pairs(operation.responses) do count = count + 1 end
        if count >= RESPONSE_LIMIT then return false, "participant response limit reached" end
    end
    operation.responses[key] = { member = member, status = response, at = at, evidence = "member-reported" }
    return true
end

function O.RequestResponses(id)
    local operation = O.Find(id)
    if not operation or (operation.status ~= "SCHEDULED" and operation.status ~= "ACTIVE") then
        return false, "open guild operation required"
    end
    local clock = K.Native.MonotonicTime()
    if recentRecovery(responseRequested, id, clock) then
        return false, "response recovery already in progress"
    end
    local sent, reason = K.Transport.Send("STATE_REQUEST", { request = "operation-response:" .. id })
    if sent then responseRequested[id] = clock end
    return sent, reason
end

function O.Respond(id, response)
    local operation, identity, current = O.Find(id), K.Native.PlayerIdentity(), now()
    response = type(response) == "string" and string.upper(response) or nil
    if not operation or (operation.status ~= "SCHEDULED" and operation.status ~= "ACTIVE") then return false, "scheduled operation is unavailable" end
    if not current or current > operation.endsAt then return false, "operation response window has ended" end
    if response ~= "JOINED" and response ~= "MAYBE" and response ~= "DECLINED" then return false, "response must be JOINED, MAYBE, or DECLINED" end
    if not identity.name or not K.Native.IsGuildMember(identity.name) then return false, "current guild membership is required" end
    local stored, reason = storeResponse(operation, identity.name, response, current)
    if not stored then return false, reason end
    changed(operation, "response")
    local sentOk, detail = send({ action = "response", id = id, member = identity.name,
        response = response, at = tostring(current) })
    return true, sentOk and nil or ("saved locally; guild sync failed: " .. tostring(detail))
end

function O.Start(id)
    local operation, identity, current = O.Find(id), K.Native.PlayerIdentity(), now()
    if not operation or operation.status ~= "SCHEDULED" then return false, "scheduled operation not found" end
    if not canManage(identity.name, operation) then return false, "owner or configured officer permission required" end
    if not current or current < operation.startAt - 3600 or current > operation.endsAt then return false, "operation is outside its start window" end
    operation.status, operation.startedAt = "ACTIVE", current
    changed(operation, "started")
    local sentOk, detail = send({ action = "start", id = id, at = tostring(current) })
    return true, sentOk and nil or ("started locally; guild sync failed: " .. tostring(detail))
end

function O.Complete(id, result, summary)
    local operation, identity, current = O.Find(id), K.Native.PlayerIdentity(), now()
    result = type(result) == "string" and string.upper(result) or nil
    summary = clean(summary or "", 40) or ""
    if not operation or operation.status ~= "ACTIVE" and operation.status ~= "SCHEDULED" then return false, "open operation not found" end
    if not canManage(identity.name, operation) then return false, "owner or configured officer permission required" end
    if result ~= "COMPLETED" and result ~= "NO_CONTACT" and result ~= "CANCELLED" then
        return false, "result must be COMPLETED, NO_CONTACT, or CANCELLED"
    end
    if operation.status == "SCHEDULED" and result ~= "CANCELLED" then return false, "a scheduled operation can only be cancelled before it starts" end
    if not current then return false, "server time is unavailable" end
    if current > operation.endsAt then return false, "operation response window has ended" end
    operation.status = result == "CANCELLED" and "CANCELLED" or "CLOSED"
    operation.result, operation.summary, operation.closedAt = result, summary, current
    operation.outcomeEvidence = "guild-player-confirmed"
    changed(operation, "completed")
    local sentOk, detail = send({ action = "complete", id = id, result = result,
        summary = summary, at = tostring(current) })
    return true, sentOk and nil or ("result saved locally; guild sync failed: " .. tostring(detail))
end

function O.Snapshot(limit)
    local result, identity, current = {}, K.Native.PlayerIdentity(), now()
    for _, operation in ipairs(O.List()) do
        local key = memberKey(identity.name)
        local response = key and operation.responses and operation.responses[key]
        result[#result + 1] = { id = operation.id, title = operation.title, zone = operation.zone,
            kind = operation.kind or "CTA", startAt = operation.startAt, endsAt = operation.endsAt,
            startsIn = current and math.max(0, operation.startAt - current) or nil,
            status = operation.status, result = operation.result, summary = operation.summary,
            owner = operation.owner, mine = key == memberKey(operation.owner),
            response = response and response.status or nil, responseCount = operation.responses and (function()
                local count = 0; for _ in pairs(operation.responses) do count = count + 1 end; return count
            end)() or 0,
            evidence = operation.evidence or "guild-reported", outcomeEvidence = operation.outcomeEvidence }
    end
    limit = math.max(0, math.min(tonumber(limit) or 25, 100))
    while #result > limit do result[#result] = nil end
    return result
end

local function sendRecoveryRequest(cursorAt, cursorId)
    if not K.Storage.GetGuildScope() then return false, "guild unavailable" end
    local request = "active-operations"
    if cursorAt and cursorId then request = request .. ":" .. tostring(cursorAt) .. ":" .. cursorId end
    local sent, reason = K.Transport.Send("STATE_REQUEST", { request = request })
    if not sent and pendingRecovery then pendingRecovery = nil end
    return sent, reason
end

function O.RequestSync()
    if not K.Storage.GetGuildScope() then return false, "guild unavailable" end
    pendingRecovery = { cursor = "0", pages = 0, scope = K.Storage.GetGuildScope(), at = K.Native.MonotonicTime() }
    return sendRecoveryRequest()
end

local function receive(sender, fields)
    local action, id = fields.action, clean(fields.id, 96)
    if action == "syncdone" then
        local pending, clock = pendingRecovery, K.Native.MonotonicTime()
        local inputCursor = clean(fields.member, 128)
        if not pending or pending.scope ~= K.Storage.GetGuildScope() or not inputCursor
            or inputCursor ~= pending.cursor or not clock or clock - pending.at > 120
            or not K.Native.IsOfficer(sender) then return end
        if fields.status == "DONE" then pendingRecovery = nil; return end
        local cursorAt = tonumber(fields.at)
        local cursorId = clean(id, 96)
        if fields.status ~= "MORE" or not cursorAt or cursorAt ~= math.floor(cursorAt)
            or not cursorId or cursorId == "none" or pending.pages >= 25 then
            pendingRecovery = nil
            return
        end
        if pending.cursor ~= "0" then
            local previousAt, previousId = pending.cursor:match("^(%d+):([%w%-_%.]+)$")
            previousAt = tonumber(previousAt)
            if not previousAt or cursorAt < previousAt or cursorAt == previousAt and cursorId <= previousId then
                pendingRecovery = nil
                return
            end
        end
        pending.pages = pending.pages + 1
        pending.cursor = tostring(cursorAt) .. ":" .. cursorId
        pending.at = clock
        sendRecoveryRequest(cursorAt, cursorId)
        return
    end
    if not id then return end
    local current, operation = now(), K.Storage.FindOperation(id)
    local operationKind = "CTA"
    if action == "open-patrol" or action == "syncopen-patrol" or action == "syncactive-patrol" then
        operationKind, action = "PATROL", action:gsub("%-patrol$", "")
    elseif action == "open-escort" or action == "syncopen-escort" or action == "syncactive-escort" then
        operationKind, action = "ESCORT", action:gsub("%-escort$", "")
    end
    if action == "open" or action == "syncopen" or action == "syncactive" then
        if operation then return end
        local title, zone, owner = clean(fields.title, 32), clean(fields.zone, 32), clean(fields.owner, 64)
        local startAt, endsAt, createdAt = tonumber(fields.start), tonumber(fields.ends), tonumber(fields.at)
        local status = (action == "syncactive" or action == "syncopen" and fields.status == "ACTIVE")
            and "ACTIVE" or "SCHEDULED"
        local authorized = action == "open" and owner and memberKey(owner) == memberKey(sender)
            and K.Native.IsOfficer(sender)
            or (action == "syncopen" or action == "syncactive") and owner and K.Native.IsGuildMember(owner) and K.Native.IsOfficer(sender)
        if not (authorized and title and zone
            and validWindow(startAt, endsAt, createdAt, current)) then return end
        local startedAt = tonumber(fields.started)
        if status == "ACTIVE" and (not startedAt or startedAt < startAt - 3600 or startedAt > current + 300) then return end
        operation = { id = id, kind = operationKind, title = title, zone = zone, owner = owner, createdAt = createdAt,
            startAt = startAt, endsAt = endsAt, status = status, startedAt = startedAt, responses = {},
            evidence = action == "open" and "guild-officer-scheduled" or "guild-snapshot" }
        if K.Storage.PutOperation(operation) then K.Emit("OPERATION_CHANGED", operation, "received") end
    elseif not operation then return
    elseif action == "response" or action == "syncresponse" then
        if action == "syncresponse" and not recentRecovery(responseRequested, id, K.Native.MonotonicTime()) then return end
        local member, response, at = clean(fields.member, 64), fields.response, tonumber(fields.at)
        if not member or memberKey(member) ~= memberKey(sender) or not K.Native.IsGuildMember(member)
            or not current or not at or at ~= math.floor(at) or at < operation.createdAt or at > current + 300 or at > operation.endsAt
            or current > operation.endsAt
            or response ~= "JOINED" and response ~= "MAYBE" and response ~= "DECLINED"
            or operation.status ~= "SCHEDULED" and operation.status ~= "ACTIVE" then return end
        if storeResponse(operation, member, response, at) then changed(operation, "remote-response") end
    elseif action == "start" then
        local at = tonumber(fields.at)
        if not canManage(sender, operation) or operation.status ~= "SCHEDULED" or not current
            or not at or at < operation.startAt - 3600 or at > current + 300 or at > operation.endsAt then return end
        operation.status, operation.startedAt = "ACTIVE", at
        changed(operation, "remote-start")
    elseif action == "complete" then
        local result, at = fields.result, tonumber(fields.at)
        local summary = clean(fields.summary or "", 40) or ""
        local scheduledCancel = operation.status == "SCHEDULED" and result == "CANCELLED"
        if not canManage(sender, operation) or operation.status ~= "ACTIVE" and not scheduledCancel or not current
            or not at or at < (scheduledCancel and operation.createdAt or operation.startAt) or at > current + 300
            or current > operation.endsAt or at > operation.endsAt
            or result ~= "COMPLETED" and result ~= "NO_CONTACT" and result ~= "CANCELLED" then return end
        operation.status = result == "CANCELLED" and "CANCELLED" or "CLOSED"
        operation.result, operation.summary, operation.closedAt = result, summary, at
        operation.outcomeEvidence = "guild-player-confirmed"
        changed(operation, "remote-complete")
    end
end

K.On("PACKET", function(kind, sender, fields)
    if kind == "CTA_UPDATE" then receive(sender, fields)
    elseif kind == "STATE_REQUEST" and type(fields.request) == "string" then
        local responseID = fields.request:match("^operation%-response:([%w%-_%.]+)$")
        if responseID then
            local operation, clock = O.Find(responseID), K.Native.MonotonicTime()
            local identity, current = K.Native.PlayerIdentity(), now()
            local own = operation and operation.responses[memberKey(identity.name)]
            if own and current and current <= operation.endsAt
                and (operation.status == "ACTIVE" or operation.status == "SCHEDULED")
                and not recentRecovery(responseSent, responseID, clock)
                and send({ action = "syncresponse", id = responseID, member = identity.name,
                    response = own.status, at = tostring(own.at) }) then
                responseSent[responseID] = clock
            end
            return
        end
        local cursorAt, cursorId
        if fields.request == "active-operations" then
            cursorAt, cursorId = 0, ""
        else
            local at, id = fields.request:match("^active%-operations:(%d+):([%w%-_%.]+)$")
            cursorAt, cursorId = tonumber(at), id
            if not cursorAt or cursorAt ~= math.floor(cursorAt) or cursorAt > 9999999999 then return end
        end
        local key, clock = memberKey(sender), K.Native.MonotonicTime()
        local previousReply = key and recoveryReplies[key]
        if not key or not clock or not K.Native.IsOfficer(K.Native.PlayerIdentity().name)
            or previousReply and previousReply.cursor == fields.request and clock - previousReply.at < 120 then return end
        local activeRows = {}
        for _, operation in ipairs(O.List()) do
            if (operation.status == "SCHEDULED" or operation.status == "ACTIVE")
                and ((operation.startAt or 0) > cursorAt
                    or (operation.startAt or 0) == cursorAt and operation.id > cursorId) then
                activeRows[#activeRows + 1] = operation
            end
        end
        table.sort(activeRows, function(a, b)
            if a.startAt ~= b.startAt then return a.startAt < b.startAt end
            return a.id < b.id
        end)
        local count = math.min(#activeRows, 4)
        local allSent, last = true, nil
        for index = 1, count do
            local operation = activeRows[index]
            local snapshotAction = operation.status == "ACTIVE" and "syncactive" or "syncopen"
            if not send(openFields(operation, snapshotAction)) then allSent = false; break end
            last = operation
        end
        if allSent then
            local more = #activeRows > count
            local marker = { action = "syncdone", member = cursorAt == 0 and cursorId == "" and "0"
                    or tostring(cursorAt) .. ":" .. cursorId,
                id = last and last.id or "none", at = tostring(last and last.startAt or cursorAt),
                status = more and "MORE" or "DONE" }
            if send(marker) then recoveryReplies[key] = { cursor = fields.request, at = clock } end
        end
    end
end)
K.On("TRANSPORT_READY", function() O.RequestSync() end)
K.On("GUILD_CONTEXT_CHANGED", function(_, newScope)
    recoveryReplies, pendingRecovery = {}, nil
    responseRequested, responseSent = {}, {}
    if newScope then O.RequestSync() end
end)

return O
