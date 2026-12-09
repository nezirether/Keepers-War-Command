-- Versioned, guild-isolated persistence. KWCNextDB is new and never aliases
-- any historical KWC or Raid Tools SavedVariables.
local _, ns = ...
local K = ns.Engine
local S = {}
K.Storage = S

local PROFILE_DEFAULTS = {
    shareOwnLocation = false,
    shareDeathAlerts = false,
    shareEnemySightings = false,
    streamerMode = false,
    quietMode = false,
    urgentSound = false,
    deferNonUrgentDuringCombat = true,
    allKillsAlerts = true,
    honorableKillsOnly = false
}
local MAX_COMBAT_RECORDS = 2000
local MAX_GUILD_CALLS = 200
local MAX_GUILD_BOUNTIES = 200
local MAX_GUILD_RANK_EVENTS = 5000
local MAX_ENEMY_DOSSIERS = 1500
local MAX_GUILD_SIGHTINGS = 500
local CURRENT_SCHEMA = 8
local MAX_PEER_VERSIONS = 500

local function weekKey(epoch)
    -- KWC uses a deterministic UTC Monday week; this is not Blizzard's reset clock.
    return math.floor((epoch - 345600) / 604800)
end

local function trimWeekly(weekly, currentKey)
    local oldest = currentKey - 51
    for key in pairs(weekly) do if tonumber(key) and tonumber(key) < oldest then weekly[key] = nil end end
end

local function cleanRankStats(stats, at)
    if type(stats) ~= "table" then stats = { lifetime = 0, weekly = {}, highwater = 0 } end
    if type(stats.weekly) ~= "table" then stats.weekly = {} end
    stats.lifetime = math.max(0, math.floor(tonumber(stats.lifetime) or 0))
    stats.allTimeHonor = math.max(0, math.floor(tonumber(stats.allTimeHonor) or 0))
    stats.battlegroundHonor = math.max(0, math.floor(tonumber(stats.battlegroundHonor) or 0))
    stats.battlegroundHonor = math.min(stats.battlegroundHonor, stats.allTimeHonor)
    stats.highwater = math.max(0, math.floor(tonumber(stats.highwater) or 0))
    trimWeekly(stats.weekly, weekKey(at))
    return stats
end

local profile
local activeProfileKey
local guildScope
local guildPartition
local initialized = false

local function newDatabase()
    return { schema = CURRENT_SCHEMA, profiles = {}, guilds = {}, metadata = { nextId = 0 } }
end

local function validContainer(parent, key)
    if parent[key] == nil then parent[key] = {} end
    return type(parent[key]) == "table"
end

local function profileKey(identity)
    if identity.guid and identity.guid ~= "" then return "guid:" .. identity.guid end
    if identity.name and identity.realm then
        return "name:" .. string.lower(identity.name) .. "@" .. string.lower(identity.realm)
    end
    return nil
end

function S.Initialize()
    if type(KWCNextDB) ~= "table" then
        if KWCNextDB ~= nil then
            K.state.readOnly = true
            K.state.diagnostics[#K.state.diagnostics + 1] = "KWCNextDB has an unsupported value; preserved without modification."
            return false
        end
        KWCNextDB = newDatabase()
    end
    local db = KWCNextDB
    local storedSchema = db.schema == nil and 1 or db.schema
    if type(storedSchema) ~= "number" or storedSchema < 1 or storedSchema > CURRENT_SCHEMA
        or storedSchema ~= math.floor(storedSchema) then
        K.state.readOnly = true
        K.state.diagnostics[#K.state.diagnostics + 1] = "Saved data has an unsupported schema; opened read-only."
        return false
    end
    if not validContainer(db, "profiles") or not validContainer(db, "guilds") then
        K.state.readOnly = true
        K.state.diagnostics[#K.state.diagnostics + 1] = "Saved data schema is not usable; data was preserved."
        return false
    end
    if not validContainer(db, "metadata") then
        K.state.readOnly = true
        K.state.diagnostics[#K.state.diagnostics + 1] = "Saved metadata is not usable; data was preserved."
        return false
    end
    if type(db.metadata.nextId) ~= "number" then db.metadata.nextId = 0 end
    local identity = K.Native and K.Native.Identity() or {}
    local key = profileKey(identity)
    if not key then
        K.state.diagnostics[#K.state.diagnostics + 1] = "Character identity unavailable; records are not being written."
        return false
    end
    activeProfileKey = key
    if db.profiles[key] == nil then
        db.profiles[key] = {
            identity = { name = identity.name, realm = identity.realm, faction = identity.faction },
            preferences = {},
            combat = { kills = {}, deaths = {}, worldStreak = { current = 0, best = 0 },
                worldRankStats = { lifetime = 0, weekly = {}, highwater = 0, allTimeHonor = 0, battlegroundHonor = 0 } },
            enemies = {},
            enemyAliases = {},
            watchlist = {},
            metadata = { nextId = 0 }
        }
    end
    profile = db.profiles[key]
    if type(profile) ~= "table" then
        K.state.readOnly = true
        K.state.diagnostics[#K.state.diagnostics + 1] = "Character profile is malformed; data was preserved."
        return false
    end
    if not validContainer(profile, "preferences") or not validContainer(profile, "combat")
        or not validContainer(profile, "metadata") or not validContainer(profile, "enemies")
        or not validContainer(profile, "enemyAliases") or not validContainer(profile, "watchlist") then
        K.state.readOnly = true
        K.state.diagnostics[#K.state.diagnostics + 1] = "Character profile is malformed; data was preserved."
        return false
    end
    if not validContainer(profile.combat, "kills") or not validContainer(profile.combat, "deaths") then
        K.state.readOnly = true
        K.state.diagnostics[#K.state.diagnostics + 1] = "Combat history is malformed; data was preserved."
        return false
    end
    if profile.combat.worldStreak == nil then profile.combat.worldStreak = { current = 0, best = 0 } end
    if type(profile.combat.worldStreak) ~= "table" then
        K.state.readOnly = true
        K.state.diagnostics[#K.state.diagnostics + 1] = "Combat streak data is malformed; data was preserved."
        return false
    end
    if type(profile.combat.worldStreak.current) ~= "number" or profile.combat.worldStreak.current < 0 then profile.combat.worldStreak.current = 0 end
    if type(profile.combat.worldStreak.best) ~= "number" or profile.combat.worldStreak.best < 0 then profile.combat.worldStreak.best = 0 end
    if type(profile.metadata.nextId) ~= "number" then profile.metadata.nextId = 0 end
    if profile.combat.worldRankStats == nil then
        profile.combat.worldRankStats = { lifetime = 0, weekly = {}, highwater = 0, allTimeHonor = 0, battlegroundHonor = 0 }
        for _, kill in ipairs(profile.combat.kills) do
            if type(kill) == "table" and kill.honorObserved == true then
                profile.combat.worldRankStats.allTimeHonor = profile.combat.worldRankStats.allTimeHonor + 1
                if kill.context == "BATTLEGROUND" then
                    profile.combat.worldRankStats.battlegroundHonor = profile.combat.worldRankStats.battlegroundHonor + 1
                elseif kill.context == "WORLD" and type(kill.observedAt) == "number" then
                    profile.combat.worldRankStats.lifetime = profile.combat.worldRankStats.lifetime + 1
                    local key = tostring(weekKey(kill.observedAt))
                    profile.combat.worldRankStats.weekly[key] = (profile.combat.worldRankStats.weekly[key] or 0) + 1
                end
            end
        end
    end
    if profile.combat.worldRankStats.allTimeHonor == nil or profile.combat.worldRankStats.battlegroundHonor == nil then
        local allTime, battleground = 0, 0
        for _, kill in ipairs(profile.combat.kills) do
            if type(kill) == "table" and kill.honorObserved == true then
                allTime = allTime + 1
                if kill.context == "BATTLEGROUND" then battleground = battleground + 1 end
            end
        end
        if profile.combat.worldRankStats.allTimeHonor == nil then profile.combat.worldRankStats.allTimeHonor = allTime end
        if profile.combat.worldRankStats.battlegroundHonor == nil then profile.combat.worldRankStats.battlegroundHonor = battleground end
    end
    if type(profile.combat.worldRankStats) ~= "table" then
        K.state.readOnly = true
        K.state.diagnostics[#K.state.diagnostics + 1] = "World PvP rank data is malformed; data was preserved."
        return false
    end
    profile.combat.worldRankStats = cleanRankStats(profile.combat.worldRankStats, K.Native.EpochTime() or 0)
    profile.combat.worldRankStats.highwater = math.max(profile.combat.worldRankStats.highwater, profile.metadata.nextId)
    for name, value in pairs(PROFILE_DEFAULTS) do
        if profile.preferences[name] == nil then profile.preferences[name] = value end
    end
    if profile.identity == nil then profile.identity = {} end
    if type(profile.identity) ~= "table" then
        K.state.readOnly = true
        K.state.diagnostics[#K.state.diagnostics + 1] = "Character identity data is malformed; data was preserved."
        return false
    end
    profile.identity.name = identity.name or profile.identity.name
    profile.identity.realm = identity.realm or profile.identity.realm
    profile.identity.faction = identity.faction or profile.identity.faction
    if db.schema == nil or db.schema < CURRENT_SCHEMA then db.schema = CURRENT_SCHEMA end
    initialized = true
    S.SelectGuild(identity.guildScope)
    return true
end

function S.IsReady()
    return initialized and not K.state.readOnly
end

function S.GetProfile()
    if not S.IsReady() then return nil end
    return profile
end

function S.GetProfileKey()
    if not S.IsReady() then return nil end
    return activeProfileKey
end

function S.GetPreferences()
    return profile and profile.preferences or nil
end

function S.SetPreference(name, value)
    if not S.IsReady() or PROFILE_DEFAULTS[name] == nil or type(value) ~= "boolean" then return false end
    profile.preferences[name] = value
    K.Emit("PREFERENCES_CHANGED", name, value)
    return true
end

function S.GetGuildScope()
    return guildScope
end

function S.SelectGuild(scope)
    guildScope = type(scope) == "string" and scope ~= "" and scope or nil
    guildPartition = nil
    if not initialized or not guildScope or K.state.readOnly then return nil end
    if KWCNextDB.guilds[guildScope] == nil then
        KWCNextDB.guilds[guildScope] = {
            scope = guildScope,
            calls = {},
            deaths = {},
            worldDeaths = {},
            enemySightings = {},
            bounties = {},
            rankEvents = {},
            rankSeen = {},
            rankStats = {},
            peerVersions = {},
            operations = {},
            recruitment = { contacts = {}, dnc = {} },
            standings = {},
            permissions = { officerRankMax = 1 },
            metadata = { nextCallId = 0 }
        }
    end
    local partition = KWCNextDB.guilds[guildScope]
    if type(partition) ~= "table" then
        K.state.diagnostics[#K.state.diagnostics + 1] = "Guild partition is malformed; it was left untouched."
        return nil
    end
    if partition.worldDeaths == nil then partition.worldDeaths = {} end
    if partition.peerVersions == nil then partition.peerVersions = {} end
    if partition.operations == nil then partition.operations = {} end
    if partition.recruitment == nil then partition.recruitment = { contacts = {}, dnc = {} } end
    if not validContainer(partition, "calls") or not validContainer(partition, "deaths")
        or not validContainer(partition, "worldDeaths")
        or not validContainer(partition, "enemySightings") or not validContainer(partition, "bounties")
        or not validContainer(partition, "rankEvents") or not validContainer(partition, "rankSeen")
        or not validContainer(partition, "rankStats") or not validContainer(partition, "peerVersions")
        or not validContainer(partition, "operations") or not validContainer(partition, "recruitment")
        or not validContainer(partition.recruitment, "contacts") or not validContainer(partition.recruitment, "dnc")
        or not validContainer(partition, "standings") or not validContainer(partition, "permissions")
        or not validContainer(partition, "metadata") then
        K.state.diagnostics[#K.state.diagnostics + 1] = "Guild partition is malformed; it was left untouched."
        return nil
    end
    if type(partition.metadata.nextCallId) ~= "number" then partition.metadata.nextCallId = 0 end
    if type(partition.permissions.officerRankMax) ~= "number" then partition.permissions.officerRankMax = 1 end
    guildPartition = partition
    return guildPartition
end

function S.GetGuildData(create)
    if not initialized or not guildScope then return nil end
    if create == false then return guildPartition end
    return guildPartition or S.SelectGuild(guildScope)
end

function S.ApplyGuildPolicy(officerRankMax, sender)
    local data = S.GetGuildData()
    if not data or not K.Native.IsGuildLeader(sender) then return false end
    officerRankMax = tonumber(officerRankMax)
    if not officerRankMax or officerRankMax < 0 or officerRankMax > 9 or officerRankMax ~= math.floor(officerRankMax) then return false end
    data.permissions.officerRankMax = officerRankMax
    K.Emit("GUILD_POLICY_CHANGED", data.permissions)
    return true
end

function S.SetOfficerRankMax(officerRankMax)
    local data = S.GetGuildData()
    local identity = K.Native.PlayerIdentity()
    if not data or identity.guildRank ~= 0 or not K.Native.IsGuildLeader(identity.name) then
        return false, "only the verified guild leader can change officer rank mapping"
    end
    officerRankMax = tonumber(officerRankMax)
    if not officerRankMax or officerRankMax < 0 or officerRankMax > 9 or officerRankMax ~= math.floor(officerRankMax) then
        return false, "rank mapping must be an integer from 0 through 9"
    end
    local previous = data.permissions.officerRankMax
    data.permissions.officerRankMax = officerRankMax
    local sent, err = K.Transport.Send("GUILD_POLICY", { officerRankMax = tostring(officerRankMax) })
    if not sent then data.permissions.officerRankMax = previous; return false, err end
    K.Emit("GUILD_POLICY_CHANGED", data.permissions)
    return true
end

function S.NextId(kind)
    if not S.IsReady() then return nil end
    local meta = profile.metadata
    meta.nextId = meta.nextId + 1
    local now = K.Native and K.Native.EpochTime()
    local identity = K.Native and K.Native.PlayerIdentity() or {}
    local seed = identity.guid or (identity.name or "player") .. "@" .. (identity.realm or "realm")
    local hash = 5381
    for index = 1, string.len(seed) do hash = (hash * 33 + string.byte(seed, index)) % 4294967296 end
    return tostring(kind or "event") .. "-" .. string.format("%08x", hash)
        .. "-" .. tostring(now or "local") .. "-" .. tostring(meta.nextId)
end

local function trim(list, limit)
    while #list > limit do table.remove(list, 1) end
end

function S.GetEnemyStores()
    if not S.IsReady() then return nil end
    return profile.enemies, profile.enemyAliases, profile.watchlist
end

function S.GetEnemies()
    if not S.IsReady() then return {} end
    local result = {}
    for _, enemy in pairs(profile.enemies) do result[#result + 1] = enemy end
    table.sort(result, function(a, b)
        return (a.lastSeenAt or 0) > (b.lastSeenAt or 0)
    end)
    return result
end

function S.GetGuildEnemySightings()
    local data = S.GetGuildData(false)
    return data and data.enemySightings or nil
end

function S.UpsertEnemy(record)
    if not S.IsReady() or type(record) ~= "table" or type(record.key) ~= "string" then return false end
    if profile.enemies[record.key] == nil then
        local count, oldestKey, oldestAt = 0, nil, nil
        for key, existing in pairs(profile.enemies) do
            count = count + 1
            if type(existing) == "table" and not existing.privateNote and not existing.watchlisted
                and (oldestAt == nil or (existing.lastSeenAt or 0) < oldestAt) then
                oldestKey, oldestAt = key, existing.lastSeenAt or 0
            end
        end
        if count >= MAX_ENEMY_DOSSIERS then
            if not oldestKey then return false end
            profile.enemies[oldestKey] = nil
        end
    end
    profile.enemies[record.key] = record
    return true
end

function S.AddGuildEnemySighting(sighting)
    local data = S.GetGuildData()
    if not data or type(sighting) ~= "table" or type(sighting.id) ~= "string" then return false end
    for index = #data.enemySightings, 1, -1 do
        if data.enemySightings[index].id == sighting.id then return false end
    end
    data.enemySightings[#data.enemySightings + 1] = sighting
    trim(data.enemySightings, MAX_GUILD_SIGHTINGS)
    return true
end

function S.AddCombatRecord(kind, record)
    if not S.IsReady() or type(record) ~= "table" then return false end
    local list = kind == "kill" and profile.combat.kills or kind == "death" and profile.combat.deaths
    if not list then return false end
    list[#list + 1] = record
    trim(list, MAX_COMBAT_RECORDS)
    return true
end

function S.GetCombatRecords(kind)
    if not profile then return { kills = {}, deaths = {} } end
    if kind == "kill" then return profile.combat.kills end
    if kind == "death" then return profile.combat.deaths end
    return { kills = profile.combat.kills, deaths = profile.combat.deaths }
end

function S.GetWorldStreak()
    return profile and profile.combat and profile.combat.worldStreak or { current = 0, best = 0 }
end

function S.ApplyWorldStreakEvent(kind, context, honorObserved)
    if not S.IsReady() then return nil end
    local streak = profile.combat.worldStreak
    if kind == "death" and context == "WORLD" then
        streak.current = 0
    elseif kind == "kill" and honorObserved == true then
        local stats = profile.combat.worldRankStats
        stats.allTimeHonor = stats.allTimeHonor + 1
        if context == "BATTLEGROUND" then stats.battlegroundHonor = stats.battlegroundHonor + 1 end
        if context == "WORLD" then
            streak.current = streak.current + 1
            if streak.current > streak.best then streak.best = streak.current end
            local at = K.Native.EpochTime()
            stats.lifetime = stats.lifetime + 1
            if type(at) == "number" then
                local key = tostring(weekKey(at))
                stats.weekly[key] = (tonumber(stats.weekly[key]) or 0) + 1
                trimWeekly(stats.weekly, weekKey(at))
            end
        end
    end
    return streak
end

function S.GetLocalWorldRank()
    if not S.IsReady() then return { lifetime = 0, weekly = {}, highwater = 0 } end
    return profile.combat.worldRankStats
end

function S.AddGuildWorldKill(event)
    local data = S.GetGuildData()
    if not data or type(event) ~= "table" or type(event.id) ~= "string" or #event.id > 96
        or type(event.member) ~= "string" or type(event.faction) ~= "string" or type(event.at) ~= "number" then return false end
    local member = K.Native.NormalizeName(event.member)
    if not member then return false end
    local seenKey = member .. "|" .. event.id
    if data.rankSeen[seenKey] then return false end
    data.rankSeen[seenKey] = true
    data.rankEvents[#data.rankEvents + 1] = { id = event.id, member = event.member, faction = event.faction,
        at = event.at, evidence = event.evidence or "honor-message" }
    if #data.rankEvents > MAX_GUILD_RANK_EVENTS then
        local removed = table.remove(data.rankEvents, 1)
        if removed then data.rankSeen[K.Native.NormalizeName(removed.member) .. "|" .. removed.id] = nil end
    end
    local stats = cleanRankStats(data.rankStats[member], event.at)
    stats.name = event.member
    local counter = tonumber(event.counter) or 0
    if counter > stats.highwater then
        stats.lifetime = stats.lifetime + 1
        stats.allTimeHonor = stats.allTimeHonor + 1
        local key = tostring(weekKey(event.at))
        stats.weekly[key] = (tonumber(stats.weekly[key]) or 0) + 1
        trimWeekly(stats.weekly, weekKey(event.at))
    end
    stats.faction = event.faction
    stats.updatedAt = event.at
    data.rankStats[member] = stats
    return true
end

function S.MergeGuildWorldRank(memberName, faction, lifetime, week, weekly, highwater, updatedAt, allTimeHonor, battlegroundHonor)
    local data = S.GetGuildData()
    local member = K.Native.NormalizeName(memberName)
    lifetime, week, weekly, highwater = tonumber(lifetime), tonumber(week), tonumber(weekly), tonumber(highwater)
    updatedAt = tonumber(updatedAt)
    allTimeHonor = allTimeHonor ~= nil and tonumber(allTimeHonor) or nil
    battlegroundHonor = battlegroundHonor ~= nil and tonumber(battlegroundHonor) or nil
    local now = K.Native.EpochTime()
    local currentWeek = now and weekKey(now)
    if not data or not member or type(faction) ~= "string" or not lifetime or not week or not weekly or not highwater
        or faction ~= "Horde" and faction ~= "Alliance"
        or lifetime < 0 or lifetime > 1000000000 or week ~= math.floor(week) or weekly < 0 or weekly > lifetime
        or highwater < 0 or highwater > 1000000000 or updatedAt and (not now or updatedAt > now + 300 or updatedAt < now - 315360000)
        or allTimeHonor and (allTimeHonor < lifetime or allTimeHonor > 1000000000 or allTimeHonor ~= math.floor(allTimeHonor))
        or battlegroundHonor and (battlegroundHonor < 0 or battlegroundHonor > (allTimeHonor or lifetime) or battlegroundHonor ~= math.floor(battlegroundHonor))
        or currentWeek and (week < currentWeek - 52 or week > currentWeek) then return false end
    local stats = cleanRankStats(data.rankStats[member], updatedAt or now or 0)
    stats.name = memberName
    stats.lifetime = math.max(stats.lifetime, math.floor(lifetime))
    local key = tostring(math.floor(week))
    stats.weekly[key] = math.max(tonumber(stats.weekly[key]) or 0, math.floor(weekly))
    stats.highwater = math.max(stats.highwater, math.floor(highwater))
    if allTimeHonor then stats.allTimeHonor = math.max(stats.allTimeHonor, math.floor(allTimeHonor)) end
    if battlegroundHonor then stats.battlegroundHonor = math.max(stats.battlegroundHonor, math.floor(battlegroundHonor)) end
    stats.faction = faction
    stats.updatedAt = updatedAt or now
    data.rankStats[member] = stats
    return true
end

function S.GetGuildWorldRanks()
    local data = S.GetGuildData(false)
    return data and data.rankStats or {}
end

function S.PutCall(call)
    local data = S.GetGuildData()
    if not data or type(call) ~= "table" or type(call.id) ~= "string" then return false end
    if data.calls[call.id] == nil then
        data.calls[call.id] = call
        data.metadata.nextCallId = data.metadata.nextCallId + 1
    else
        data.calls[call.id] = call
    end
    local count, oldestId, oldestTime = 0, nil, nil
    for id, saved in pairs(data.calls) do
        count = count + 1
        local timestamp = type(saved.createdAt) == "number" and saved.createdAt or 0
        if oldestTime == nil or timestamp < oldestTime then oldestId, oldestTime = id, timestamp end
    end
    if count > MAX_GUILD_CALLS and oldestId then data.calls[oldestId] = nil end
    return true
end

function S.FindCall(id)
    local data = S.GetGuildData(false)
    return data and data.calls[id] or nil
end

function S.GetBounties()
    local data = S.GetGuildData(false)
    local result = {}
    if not data then return result end
    for _, bounty in pairs(data.bounties) do if type(bounty) == "table" then result[#result + 1] = bounty end end
    table.sort(result, function(a, b) return (a.createdAt or 0) > (b.createdAt or 0) end)
    return result
end

function S.FindBounty(id)
    local data = S.GetGuildData(false)
    return data and data.bounties[id] or nil
end

function S.PutBounty(bounty)
    local data = S.GetGuildData()
    if not data or type(bounty) ~= "table" or type(bounty.id) ~= "string" or #bounty.id > 96 then return false end
    if data.bounties[bounty.id] == nil then
        local count, oldestId, oldestAt = 0, nil, nil
        for id, existing in pairs(data.bounties) do
            count = count + 1
            if type(existing) == "table" and (existing.status == "CLOSED" or existing.status == "CANCELLED")
                and (oldestAt == nil or (existing.createdAt or 0) < oldestAt) then
                oldestId, oldestAt = id, existing.createdAt or 0
            end
        end
        if count >= MAX_GUILD_BOUNTIES then
            if not oldestId then return false end
            data.bounties[oldestId] = nil
        end
    end
    data.bounties[bounty.id] = bounty
    return true
end

function S.AppendGuildDeath(record)
    local data = S.GetGuildData()
    if not data or type(record) ~= "table" then return false end
    if record.sender and record.event then
        local senderKey = K.Native.NormalizeName(record.sender)
        for i = #data.deaths, 1, -1 do
            local existing = data.deaths[i]
            if existing.event == record.event and K.Native.NormalizeName(existing.sender) == senderKey then return false end
        end
    end
    data.deaths[#data.deaths + 1] = record
    trim(data.deaths, 500)
    return true
end

function S.GetGuildDeaths(limit)
    local data = S.GetGuildData(false)
    local rows = {}
    if not data then return rows end
    for _, record in ipairs(data.deaths) do
        if type(record) == "table" and record.kind == "death" and record.context == "WORLD" then
            rows[#rows + 1] = record
        end
    end
    table.sort(rows, function(a, b) return (a.observedAt or 0) > (b.observedAt or 0) end)
    limit = math.max(0, math.min(tonumber(limit) or 25, 100))
    while #rows > limit do rows[#rows] = nil end
    return rows
end

function S.AppendWorldDeath(record)
    local data = S.GetGuildData()
    if not data or type(record) ~= "table" or type(record.id) ~= "string"
        or type(record.sender) ~= "string" or type(record.observedAt) ~= "number" then return false end
    local senderKey = K.Native.NormalizeName(record.sender)
    if not senderKey then return false end
    for _, existing in ipairs(data.worldDeaths) do
        if existing.id == record.id and K.Native.NormalizeName(existing.sender) == senderKey then return false end
    end
    data.worldDeaths[#data.worldDeaths + 1] = record
    trim(data.worldDeaths, 500)
    return true
end

function S.GetWorldDeaths(limit)
    local data = S.GetGuildData(false)
    local rows = {}
    if not data then return rows end
    for _, record in ipairs(data.worldDeaths or {}) do rows[#rows + 1] = record end
    table.sort(rows, function(a, b) return (a.observedAt or 0) > (b.observedAt or 0) end)
    limit = math.max(0, math.min(tonumber(limit) or 25, 100))
    while #rows > limit do rows[#rows] = nil end
    return rows
end

function S.SavePeerVersion(memberName, build, protocol, faction, seenAt)
    local data = S.GetGuildData()
    local member = K.Native.NormalizeName(memberName)
    build, protocol, seenAt = type(build) == "string" and build or nil, tonumber(protocol), tonumber(seenAt)
    local identity, now = K.Native.PlayerIdentity(), K.Native.EpochTime()
    if not data or not member or not build or #build == 0 or #build > 32 or build:find("[%c|&=]")
        or not protocol or protocol ~= math.floor(protocol) or protocol < 1 or protocol > 99
        or faction ~= identity.faction or not now or not seenAt or seenAt ~= math.floor(seenAt)
        or seenAt > now + 300 or seenAt < now - 315360000 then return false end
    local current = data.peerVersions[member]
    if current and tonumber(current.seenAt) and current.seenAt > seenAt then return false end
    data.peerVersions[member] = { member = memberName, build = build, protocol = protocol,
        faction = faction, seenAt = seenAt, evidence = "guild-hello-reported" }
    local count, oldestKey, oldestAt = 0, nil, nil
    for key, value in pairs(data.peerVersions) do
        count = count + 1
        if type(value) == "table" and (oldestAt == nil or (value.seenAt or 0) < oldestAt) then
            oldestKey, oldestAt = key, value.seenAt or 0
        end
    end
    if count > MAX_PEER_VERSIONS and oldestKey then data.peerVersions[oldestKey] = nil end
    return true
end

function S.GetPeerVersions(limit)
    local data = S.GetGuildData(false)
    local rows = {}
    if not data then return rows end
    for _, row in pairs(data.peerVersions or {}) do if type(row) == "table" then rows[#rows + 1] = row end end
    table.sort(rows, function(a, b) return (a.seenAt or 0) > (b.seenAt or 0) end)
    limit = math.max(0, math.min(tonumber(limit) or 100, MAX_PEER_VERSIONS))
    while #rows > limit do rows[#rows] = nil end
    return rows
end

function S.PutOperation(operation)
    local data = S.GetGuildData()
    if not data or type(operation) ~= "table" or type(operation.id) ~= "string" or #operation.id > 96 then return false end
    if data.operations[operation.id] == nil then
        local count, oldestId, oldestAt = 0, nil, nil
        for id, existing in pairs(data.operations) do
            count = count + 1
            if type(existing) == "table" and (existing.status == "CLOSED" or existing.status == "CANCELLED" or existing.status == "EXPIRED")
                and (oldestAt == nil or (existing.createdAt or 0) < oldestAt) then
                oldestId, oldestAt = id, existing.createdAt or 0
            end
        end
        if count >= 100 then
            if not oldestId then return false end
            data.operations[oldestId] = nil
        end
    end
    data.operations[operation.id] = operation
    return true
end

function S.GetOperations()
    local data = S.GetGuildData(false)
    local rows = {}
    if not data then return rows end
    for _, operation in pairs(data.operations or {}) do if type(operation) == "table" then rows[#rows + 1] = operation end end
    table.sort(rows, function(a, b) return (a.startAt or 0) < (b.startAt or 0) end)
    return rows
end

function S.FindOperation(id)
    local data = S.GetGuildData(false)
    return data and data.operations[id] or nil
end

local function recruitmentKey(target)
    target = type(target) == "string" and target:gsub("[%c|]", " "):gsub("%s+", " "):match("^%s*(.-)%s*$") or nil
    if not target or target == "" or #target > 64 then return nil end
    return string.lower(target)
end

function S.GetRecruitmentData()
    local data = S.GetGuildData()
    return data and data.recruitment or nil
end

function S.RecordRecruitContact(record)
    local data, key = S.GetRecruitmentData(), type(record) == "table" and recruitmentKey(record.target) or nil
    if not data or not key or type(record.at) ~= "number" then return false end
    local previous = data.contacts[key]
    if type(previous) == "table" and (previous.at or 0) > record.at then return false end
    data.contacts[key] = record
    local count, oldestKey, oldestAt = 0, nil, nil
    for itemKey, value in pairs(data.contacts) do
        count = count + 1
        local at = type(value) == "table" and (value.at or 0) or 0
        if oldestAt == nil or at < oldestAt then oldestKey, oldestAt = itemKey, at end
    end
    if count > 1000 and oldestKey then data.contacts[oldestKey] = nil end
    return true
end

function S.SetRecruitDNC(record)
    local data, key = S.GetRecruitmentData(), type(record) == "table" and recruitmentKey(record.target) or nil
    if not data or not key or type(record.at) ~= "number" then return false end
    local count = 0; for _ in pairs(data.dnc) do count = count + 1 end
    if count >= 1000 then return false end
    local previous = data.dnc[key]
    if type(previous) == "table" and (previous.at or 0) >= record.at then return false end
    data.dnc[key] = record
    return true
end

function S.RemoveRecruitDNC(record)
    local data, key = S.GetRecruitmentData(), type(record) == "table" and recruitmentKey(record.target) or nil
    if not data or not key then return false end
    local previous = data.dnc[key]
    if type(previous) == "table" and (previous.at or 0) >= (record.at or 0) then return false end
    data.dnc[key] = record
    return true
end
