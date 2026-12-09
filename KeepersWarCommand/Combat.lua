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
    -- Deduplicate by a moving time window, not fixed wall-clock buckets. A
    -- repeated event at a bucket boundary must remain a duplicate.
    local key = "K|" .. string.lower(opponent) .. "|" .. tostring(context)
    if not cacheOnce(key, clock, 4) then return nil, "duplicate combat evidence" end
    local id = K.Storage.NextId("kill")
    if not id then return nil, "could not allocate a record id" end
    local relation = evidence == "CHAT_MSG_COMBAT_HONOR_GAIN" and context == "WORLD"
        and C.Relation(opponent, now) or { revenge = false, avenge = false }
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
    local streak = K.Storage.ApplyWorldStreakEvent("kill", context, record.honorObserved)
    record.currentWorldStreak = streak and streak.current or nil
    record.bestWorldStreak = streak and streak.best or nil
    if relation.personalDeath then
        relation.personalDeath.revengeKillId = id
        relation.personalDeath.revengeCreditedAt = now
    end
    if relation.guildDeath then
        relation.guildDeath.avengedBy = relation.guildDeath.avengedBy or {}
        local profileKey = K.Storage.GetProfileKey()
        if profileKey then relation.guildDeath.avengedBy[profileKey] = id end
    end
    K.Emit("COMBAT_KILL", record)
    return record
end

local function verifiedKillerEvidence(record)
    return record and record.opponent
        and (record.opponentEvidence == "combat-log-final-blow"
            or record.opponentEvidence == "native-killer-api")
end

local function sameOpponent(record, opponent, opponentGuid)
    if opponentGuid and record.opponentGUID then return opponentGuid == record.opponentGUID end
    return record.opponent and string.lower(record.opponent) == string.lower(opponent or "")
end

function C.Relation(opponent, observedAt, opponentGuid)
    local key = string.lower(opponent or "")
    local timestamp = observedAt or K.Native.EpochTime()
    local result = { revenge = false, avenge = false, personalDeath = nil, guildDeath = nil }
    if key == "" and not opponentGuid then return result end
    local own = K.Storage.GetCombatRecords("death")
    for i = #own, 1, -1 do
        local death = own[i]
        if death.context == "WORLD" and verifiedKillerEvidence(death)
            and not death.revengeKillId and sameOpponent(death, opponent, opponentGuid)
            and timestamp and death.observedAt and timestamp - death.observedAt >= 0
            and timestamp - death.observedAt <= 604800 then
            result.revenge = true
            result.personalDeath = death
            break
        end
    end
    local guild = K.Storage.GetGuildData(false)
    if guild then
        for i = #guild.deaths, 1, -1 do
            local death = guild.deaths[i]
            local profileKey = K.Storage.GetProfileKey()
            local alreadyCredited = profileKey and death.avengedBy and death.avengedBy[profileKey]
            if death.context == "WORLD" and verifiedKillerEvidence(death) and not alreadyCredited
                and sameOpponent(death, opponent, opponentGuid)
                and timestamp and death.observedAt and timestamp - death.observedAt >= 0
                and timestamp - death.observedAt <= 604800 then
                result.avenge = true
                result.guildDeath = death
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
    local self = K.Native.PlayerIdentity()
    local verifiedOpponent = normalizeOpponent(opponent)
    local identityKey = K.Storage.GetProfileKey() or self.guid or self.name or "player"
    local key = "D|" .. tostring(context) .. "|" .. tostring(identityKey)
    if not cacheOnce(key, clock, 3) then return nil, "duplicate death event" end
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
    K.Storage.ApplyWorldStreakEvent("death", context, false)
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
    local result = { kills = 0, deaths = 0, honorKills = 0, worldKills = 0, worldHonorKills = 0,
        battlegroundKills = 0, unknownContextKills = 0 }
    for i = 1, #records.kills do
        local record = records.kills[i]
        result.kills = result.kills + 1
        if record.honorObserved == true then result.honorKills = result.honorKills + 1 end
        if record.context == "WORLD" then result.worldKills = result.worldKills + 1
            if record.honorObserved == true then result.worldHonorKills = result.worldHonorKills + 1 end
        elseif record.context == "BATTLEGROUND" then result.battlegroundKills = result.battlegroundKills + 1
        elseif record.context == "UNKNOWN" then result.unknownContextKills = result.unknownContextKills + 1 end
    end
    result.deaths = #records.deaths
    local streak = K.Storage.GetWorldStreak()
    result.currentWorldKillStreak = streak.current
    result.bestWorldKillStreak = streak.best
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
                currentWorldStreak = record.currentWorldStreak,
                bestWorldStreak = record.bestWorldStreak,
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
