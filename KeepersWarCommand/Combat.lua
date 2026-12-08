-- Personal combat ledger. Records distinguish the evidence source and only
-- assign a context when the client API can actually establish it.
local _, ns = ...
local K = ns.Engine
local C = {}
K.Combat = C

local recent = {}
local MAX_RECENT = 128

local function cacheOnce(key, now, window)
    for oldKey, timestamp in pairs(recent) do
        if now - timestamp > 60 then recent[oldKey] = nil end
    end
    if recent[key] and now - recent[key] < window then return false end
    recent[key] = now
    local count = 0
    for _ in pairs(recent) do count = count + 1 end
    if count > MAX_RECENT then
        local oldestKey, oldestTime
        for oldKey, timestamp in pairs(recent) do
            if oldestTime == nil or timestamp < oldestTime then oldestKey, oldestTime = oldKey, timestamp end
        end
        if oldestKey then recent[oldestKey] = nil end
    end
    return true
end

local function normalizeOpponent(name)
    if type(name) ~= "string" then return nil end
    name = name:gsub("[%c|]", " "):gsub("%s+", " "):match("^%s*(.-)%s*$")
    if name == "" or string.len(name) > 96 then return nil end
    local own = K.Native.PlayerIdentity()
    if own.name and string.lower(name) == string.lower(own.name) then return nil end
    return name
end

local function recordKill(opponent, evidence)
    if not K.Storage.IsReady() then return nil, "personal storage is unavailable" end
    opponent = normalizeOpponent(opponent)
    if not opponent then return nil, "opponent identity is unavailable or invalid" end
    local now = K.Native.EpochTime()
    local clock = K.Native.MonotonicTime()
    local context = K.Native.Context()
    local key = "K|" .. string.lower(opponent) .. "|" .. tostring(context) .. "|" .. tostring(now and math.floor(now / 4) or math.floor(clock / 4))
    if not cacheOnce(key, clock, 4) then return nil, "duplicate combat evidence" end
    local id = K.Storage.NextId("kill")
    if not id then return nil, "could not allocate a record id" end
    local relation = C.Relation(opponent, now)
    local record = {
        id = id,
        kind = "kill",
        opponent = opponent,
        observedAt = now,
        context = context,
        evidence = evidence or "manual-verified",
        honorObserved = evidence == "CHAT_MSG_COMBAT_HONOR_GAIN",
        revenge = context == "WORLD" and relation.revenge or false,
        avengedGuildmate = context == "WORLD" and relation.avenge or false,
        status = "observed"
    }
    if not K.Storage.AddCombatRecord("kill", record) then return nil, "could not persist combat record" end
    K.Emit("COMBAT_KILL", record)
    return record
end

function C.Relation(opponent, observedAt)
    local key = string.lower(opponent or "")
    local timestamp = observedAt or K.Native.EpochTime()
    local result = { revenge = false, avenge = false }
    if key == "" then return result end
    local own = K.Storage.GetCombatRecords("death")
    for i = #own, 1, -1 do
        local death = own[i]
        if death.opponent and string.lower(death.opponent) == key
            and timestamp and death.observedAt and timestamp - death.observedAt >= 0
            and timestamp - death.observedAt <= 604800 then
            result.revenge = true
            break
        end
    end
    local guild = K.Storage.GetGuildData(false)
    if guild then
        for i = #guild.deaths, 1, -1 do
            local death = guild.deaths[i]
            if death.opponent and string.lower(death.opponent) == key
                and timestamp and death.observedAt and timestamp - death.observedAt >= 0
                and timestamp - death.observedAt <= 604800 then
                result.avenge = true
                break
            end
        end
    end
    return result
end

local function recordDeath(opponent, evidence)
    if not K.Storage.IsReady() then return nil, "personal storage is unavailable" end
    local now = K.Native.EpochTime()
    local clock = K.Native.MonotonicTime()
    local context = K.Native.Context()
    local verifiedOpponent = normalizeOpponent(opponent)
    local key = "D|" .. tostring(context) .. "|" .. tostring(now and math.floor(now / 3) or math.floor(clock / 3))
    if not cacheOnce(key, clock, 3) then return nil, "duplicate death event" end
    local self = K.Native.PlayerIdentity()
    local id = K.Storage.NextId("death")
    if not id then return nil, "could not allocate a record id" end
    local record = {
        id = id,
        kind = "death",
        player = self.name,
        opponent = verifiedOpponent,
        opponentEvidence = verifiedOpponent and (evidence or "verified-api") or nil,
        observedAt = now,
        context = context,
        evidence = "PLAYER_DEAD",
        status = "observed"
    }
    if not K.Storage.AddCombatRecord("death", record) then return nil, "could not persist combat record" end
    K.Emit("COMBAT_DEATH", record)
    return record
end

function C.OnHonorMessage(message)
    local victim = K.Native.ParseHonorKill(message)
    if not victim then return nil, "localized player-kill pattern unavailable" end
    return recordKill(victim, "CHAT_MSG_COMBAT_HONOR_GAIN")
end

function C.Statistics()
    local records = K.Storage.GetCombatRecords()
    local result = { kills = 0, deaths = 0, worldKills = 0, battlegroundKills = 0, unknownContextKills = 0 }
    for i = 1, #records.kills do
        local record = records.kills[i]
        result.kills = result.kills + 1
        if record.context == "WORLD" then result.worldKills = result.worldKills + 1
        elseif record.context == "BATTLEGROUND" then result.battlegroundKills = result.battlegroundKills + 1
        elseif record.context == "UNKNOWN" then result.unknownContextKills = result.unknownContextKills + 1 end
    end
    result.deaths = #records.deaths
    return result
end

function C.GetRecent(limit)
    local records = K.Storage.GetCombatRecords()
    local recentRecords = {}
    local function append(source)
        for index = 1, #source do
            local record = source[index]
            recentRecords[#recentRecords + 1] = {
                id = record.id,
                kind = record.kind,
                opponent = record.opponent,
                observedAt = record.observedAt,
                context = record.context,
                evidence = record.evidence,
                honorObserved = record.honorObserved == true,
                revenge = record.revenge == true,
                avengedGuildmate = record.avengedGuildmate == true,
                status = record.status
            }
        end
    end
    append(records.kills)
    append(records.deaths)
    table.sort(recentRecords, function(a, b)
        return (a.observedAt or 0) > (b.observedAt or 0)
    end)
    limit = math.max(0, math.min(tonumber(limit) or 25, 100))
    while #recentRecords > limit do recentRecords[#recentRecords] = nil end
    return recentRecords
end

K.On("NATIVE_EVENT", function(event, ...)
    if event == "CHAT_MSG_COMBAT_HONOR_GAIN" then
        local message = ...
        C.OnHonorMessage(message)
    elseif event == "PLAYER_DEAD" then
        local record = recordDeath()
        local preferences = K.Storage.GetPreferences()
        if record and preferences and preferences.shareDeathAlerts and K.Transport then
            K.Transport.Send("DEATH_ALERT", { event = record.id })
        end
    end
end)
