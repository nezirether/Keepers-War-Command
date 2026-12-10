-- New, bounded guild-only wire protocol. It never listens on or speaks the
-- retired KWC3/KWC4 prefixes.
local _, ns = ...
local K = ns.Engine
local T = {}
K.Transport = T
T.PREFIX = "KWCNEXT"
T.VERSION = 1
T.MAX_PACKET = 235
T.MAX_SEEN = 256

local kinds = {
    HELLO = true, STATE_REQUEST = true, CALL_OPEN = true, CALL_SNAPSHOT = true, CALL_RESPONSE = true,
    CALL_CLOSE = true, DEATH_ALERT = true, GUILD_POLICY = true, ENEMY_SIGHTING = true,
    BOUNTY_UPDATE = true, WORLD_HK = true, WORLD_RANK_SNAPSHOT = true, WORLD_DEATH = true,
    CTA_UPDATE = true, RECRUITMENT_UPDATE = true
}
local fieldsByKind = {
    HELLO = { build = true, faction = true },
    STATE_REQUEST = { request = true },
    CALL_OPEN = { id = true, kind = true, reason = true, created = true, zone = true, x = true, y = true },
    CALL_SNAPSHOT = { id = true, kind = true, creator = true, reason = true, created = true, state = true, zone = true, x = true, y = true },
    CALL_RESPONSE = { callId = true, status = true },
    CALL_CLOSE = { callId = true, outcome = true, report = true, closed = true },
    DEATH_ALERT = { event = true },
    GUILD_POLICY = { officerRankMax = true },
    ENEMY_SIGHTING = { id = true, name = true, realm = true, faction = true, class = true, race = true, zone = true, seen = true },
    BOUNTY_UPDATE = { action = true, id = true, target = true, realm = true, reward = true,
        created = true, expires = true, amount = true, at = true, claim = true, kill = true,
        state = true, member = true, owner = true },
    WORLD_HK = { id = true, member = true, faction = true, at = true },
    WORLD_RANK_SNAPSHOT = { member = true, faction = true, lifetime = true, week = true,
        weekly = true, highwater = true, updated = true, alltime = true, bghk = true },
    WORLD_DEATH = { id = true, member = true, faction = true, at = true },
    CTA_UPDATE = { action = true, id = true, title = true, zone = true, owner = true, start = true,
        ends = true, member = true, response = true, result = true, summary = true, at = true,
        status = true, started = true },
    RECRUITMENT_UPDATE = { action = true, target = true, at = true, member = true }
}

local sequence = 0
local session
local lastSendAt = -1
local pending = {}
local seen, seenOrder = {}, {}
local senderRates = {}
local initialized = false
local pendingStateRequest = false
local lastStateRequestAt = -100
local activeScope
T.peerVersions = {}

function T.GuildPeers(limit)
    local rows, now = K.Storage.GetPeerVersions(limit), K.Native.EpochTime()
    local result = {}
    for index, row in ipairs(rows) do
        result[index] = { member = row.member, build = row.build, protocol = row.protocol,
            faction = row.faction, seenAt = row.seenAt,
            age = now and math.max(0, now - row.seenAt) or nil,
            freshness = now and now - row.seenAt <= 604800 and "recent" or "stale",
            evidence = "guild-hello-reported" }
    end
    return result
end

function T.GuildSnapshot(limit)
    local members, peerByName = K.Native.GuildRoster(500), {}
    for _, peer in ipairs(T.GuildPeers(500)) do
        peerByName[K.Native.NormalizeName(peer.member)] = peer
    end
    for _, member in ipairs(members) do
        local peer = peerByName[K.Native.NormalizeName(member.name)]
        if peer then
            member.addon = { status = peer.freshness == "recent" and "seen-recently" or "seen-stale",
                build = peer.build, protocol = peer.protocol, faction = peer.faction, age = peer.age,
                lastSeenAt = peer.seenAt, evidence = peer.evidence }
        else
            member.addon = { status = "not-observed", evidence = "no-hello-seen" }
        end
    end
    limit = math.max(0, math.min(tonumber(limit) or 100, 500))
    while #members > limit do members[#members] = nil end
    return { scope = K.Storage.GetGuildScope(), members = members, count = #members,
        evidence = "native-guild-roster", note = "Not observed does not mean the member lacks the addon." }
end

local function escape(value)
    return tostring(value):gsub("([^%w%-%._~])", function(char)
        return string.format("%%%02X", string.byte(char))
    end)
end

local function unescape(value)
    if type(value) ~= "string" then return nil end
    local index = 1
    while index <= string.len(value) do
        if string.sub(value, index, index) == "%" then
            local pair = string.sub(value, index + 1, index + 2)
            if string.len(pair) ~= 2 or not pair:match("^%x%x$") then return nil end
            index = index + 3
        else
            index = index + 1
        end
    end
    return (value:gsub("%%(%x%x)", function(hex) return string.char(tonumber(hex, 16)) end))
end

local function validId(value)
    return type(value) == "string" and string.len(value) >= 1 and string.len(value) <= 64
        and value:match("^[%w%-_%.]+$") ~= nil
end

local function encodeFields(kind, fields)
    local allowed = fieldsByKind[kind]
    if not allowed or type(fields) ~= "table" then return nil end
    local keys = {}
    for key, value in pairs(fields) do
        if not allowed[key] or type(value) ~= "string" and type(value) ~= "number" then return nil end
        if string.len(tostring(value)) > 120 then return nil end
        keys[#keys + 1] = key
    end
    if #keys > 10 then return nil end
    table.sort(keys)
    local pairsOut = {}
    for i = 1, #keys do
        local key = keys[i]
        pairsOut[#pairsOut + 1] = key .. "=" .. escape(fields[key])
    end
    return table.concat(pairsOut, "&")
end

local function decodeFields(kind, payload)
    local allowed = fieldsByKind[kind]
    if not allowed or type(payload) ~= "string" or string.len(payload) > 180 then return nil end
    if payload:find("&&", 1, true) or payload:sub(1, 1) == "&" or payload:sub(-1) == "&" then return nil end
    local result, count = {}, 0
    if payload == "" then return result end
    for piece in payload:gmatch("[^&]+") do
        local key, value = piece:match("^([%w_]+)=(.*)$")
        value = unescape(value)
        if not key or not allowed[key] or value == nil or string.len(value) > 120 then return nil end
        if result[key] ~= nil then return nil end
        result[key] = value
        count = count + 1
        if count > 10 then return nil end
    end
    return result
end

local function buildPacket(kind, fields)
    local payload = encodeFields(kind, fields)
    if not payload then return nil end
    sequence = sequence + 1
    local id = session .. "-" .. tostring(sequence)
    local epoch = K.Native.EpochTime() or 0
    local packet = "N1|" .. kind .. "|" .. escape(K.Storage.GetGuildScope()) .. "|" .. id
        .. "|" .. tostring(epoch) .. "|" .. payload
    if string.len(packet) > T.MAX_PACKET then return nil end
    return packet, id
end

local function sendNow(packet)
    local ok, err = pcall(_G.SendAddonMessage, T.PREFIX, packet, "GUILD")
    if not ok or not K.Native.IsReadable(err) or err == false then return false, "guild transport rejected the send" end
    lastSendAt = K.Native.MonotonicTime()
    return true
end

local pump = CreateFrame("Frame")
pump:Hide()
pump:SetScript("OnUpdate", function(_, elapsed)
    if #pending == 0 then pump:Hide(); return end
    if lastSendAt >= 0 and K.Native.MonotonicTime() - lastSendAt < 0.9 then return end
    local packet = table.remove(pending, 1)
    local ok, err = sendNow(packet)
    if not ok then K.state.diagnostics[#K.state.diagnostics + 1] = err end
    if #pending == 0 then pump:Hide() end
end)

function T.Send(kind, fields)
    if not initialized or not kinds[kind] or not K.Storage.IsReady() or not K.Storage.GetGuildScope() then
        return false, "guild transport unavailable"
    end
    if type(_G.SendAddonMessage) ~= "function" then return false, "addon messaging API unavailable" end
    local now = K.Native.MonotonicTime()
    local packet, id = buildPacket(kind, fields)
    if not packet then return false, "message fields or packet length rejected" end
    if lastSendAt >= 0 and now - lastSendAt < 0.9 then
        if #pending >= 32 then return false, "guild transport queue is full" end
        pending[#pending + 1] = packet
        pump:Show()
        return true, "queued"
    end
    local ok, err = sendNow(packet)
    if not ok then return false, err end
    return true, id
end

function T.RequestState()
    if not K.Storage.IsReady() or not K.Storage.GetGuildScope() then return false end
    if not initialized then pendingStateRequest = true; return true end
    local scope = K.Storage.GetGuildScope()
    local now = K.Native.MonotonicTime()
    if lastStateRequestAt > 0 and now - lastStateRequestAt < 8 then return false end
    lastStateRequestAt = now
    pendingStateRequest = false
    return T.Send("STATE_REQUEST", { request = "active-calls" })
end

local function allowSender(sender, now)
    for name, window in pairs(senderRates) do
        if now - window.started > 60 then senderRates[name] = nil end
    end
    local key = K.Native.NormalizeName(sender)
    if not key then return false end
    local window = senderRates[key]
    if not window or now - window.started >= 10 then
        window = { started = now, count = 0 }
        senderRates[key] = window
    end
    window.count = window.count + 1
    return window.count <= 12
end

local function remember(key, now)
    if seen[key] then return false end
    seen[key] = now
    seenOrder[#seenOrder + 1] = key
    while #seenOrder > T.MAX_SEEN do
        local oldest = table.remove(seenOrder, 1)
        seen[oldest] = nil
    end
    return true
end

function T.Receive(prefix, packet, distribution, sender)
    if not K.Native.IsReadable(prefix) or not K.Native.IsReadable(packet)
        or not K.Native.IsReadable(distribution) or not K.Native.IsReadable(sender) then return false end
    if prefix ~= T.PREFIX or type(packet) ~= "string" or string.len(packet) > T.MAX_PACKET then return false end
    if distribution ~= "GUILD" or not K.Storage.GetGuildScope() or not K.Native.IsGuildMember(sender) then return false end
    local version, kind, scope, id, timestamp, payload = packet:match("^N(%d+)|([^|]+)|([^|]+)|([^|]+)|(%d+)|(.*)$")
    version = tonumber(version)
    if version ~= T.VERSION or not kinds[kind] or not validId(id) then return false end
    scope = unescape(scope)
    if scope ~= K.Storage.GetGuildScope() then return false end
    timestamp = tonumber(timestamp)
    local epoch = K.Native.EpochTime()
    if timestamp and timestamp > 0 and epoch and math.abs(epoch - timestamp) > 86400 then return false end
    local fields = decodeFields(kind, payload)
    if not fields then return false end
    -- Packet ids are already session-unique, so payload kinds do not need to
    -- spend scarce addon-message bytes on a second identifier.
    fields.transportId = id
    local monotonic = K.Native.MonotonicTime()
    if not allowSender(sender, monotonic) then return false end
    local key = K.Native.NormalizeName(sender) .. "|" .. tostring(version) .. "|" .. id
    if not remember(key, monotonic) then return false end
    if kind == "HELLO" then
        local senderKey = K.Native.NormalizeName(sender)
        if senderKey then
            local record = { version = version, build = fields.build, faction = fields.faction, seenAt = epoch }
            T.peerVersions[senderKey] = record
            if K.Storage.SavePeerVersion(sender, fields.build, version, fields.faction, epoch) then
                K.Emit("PEER_VERSION_CHANGED", record)
            end
        end
    end
    K.Emit("PACKET", kind, sender, fields, version)
    return true
end

function T.Initialize()
    local identity = K.Native.PlayerIdentity()
    session = tostring(K.Native.EpochTime() or "local") .. "-" .. tostring(math.random(100000, 999999))
    initialized = true
    activeScope = identity.guildScope
    if type(_G.RegisterAddonMessagePrefix) == "function" then
        pcall(_G.RegisterAddonMessagePrefix, T.PREFIX)
    end
    if identity.guildScope then
        T.Send("HELLO", { build = K.version, faction = identity.faction or "unknown" })
        if pendingStateRequest then T.RequestState() end
    end
    K.Emit("TRANSPORT_READY")
end

K.On("NATIVE_EVENT", function(event, ...)
    if event == "CHAT_MSG_ADDON" then T.Receive(...) end
end)

K.On("GUILD_CONTEXT_CHANGED", function()
    if not initialized then return end
    local identity = K.Native.PlayerIdentity()
    if activeScope ~= identity.guildScope then
        activeScope = identity.guildScope
        -- Pending packets carry the old guild scope but are sent on the live
        -- GUILD channel. Drop them before a guild switch to prevent disclosure.
        pending = {}
        pump:Hide()
        lastSendAt = -1
        lastStateRequestAt = -100
        senderRates = {}
        T.peerVersions = {}
        if K.Native.RequestGuildRoster then K.Native.RequestGuildRoster() end
    end
    if identity.guildScope then
        T.Send("HELLO", { build = K.version, faction = identity.faction or "unknown" })
    end
end)
