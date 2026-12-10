-- Narrow adapter for the 1.60.1 client API. Optional APIs are queried only
-- when present; gameplay code never assumes modern unit or map APIs exist.
local _, ns = ...
local K = ns.Engine
local N = {}
K.Native = N

local roster = {}
local player = {}

function N.IsReadable(value)
    local secret = _G.issecretvalue
    if type(secret) ~= "function" then return true end
    local ok, protected = pcall(secret, value)
    return ok and protected == false
end

local function checked(ok, ...)
    if not ok then return nil end
    local values = {}
    local count = select("#", ...)
    for i = 1, count do
        local value = select(i, ...)
        if N.IsReadable(value) then values[i] = value end
    end
    return unpack(values, 1, count)
end

local function call(name, ...)
    local fn = _G and _G[name]
    if type(fn) ~= "function" then return nil end
    return checked(pcall(fn, ...))
end

local function safeText(value, max)
    if not N.IsReadable(value) or type(value) ~= "string" then return nil end
    value = value:gsub("[%c|]", " "):gsub("%s+", " ")
    value = value:match("^%s*(.-)%s*$")
    if value == "" then return nil end
    if max and string.len(value) > max then value = string.sub(value, 1, max) end
    return value
end

function N.NormalizeName(name)
    name = safeText(name, 64)
    if not name then return nil end
    -- Guild scope is realm-local; the transport may report either "Name" or
    -- "Name-Realm" while the roster normally contains the short name.
    local short = name:match("^([^%-]+)%-")
    return string.lower(short or name)
end

function N.Identity()
    local name, unitRealm = call("UnitName", "player")
    local realm = safeText(unitRealm, 64)
    if not realm or realm == "" then realm = safeText(call("GetRealmName"), 64) end
    local factionLocalized, faction = call("UnitFactionGroup", "player")
    local classLocalized, class = call("UnitClass", "player")
    local raceLocalized, race = call("UnitRace", "player")
    local guild, rankName, rankIndex = call("GetGuildInfo", "player")
    local level = call("UnitLevel", "player")
    local guid = safeText(call("UnitGUID", "player"), 96)
    if not faction then faction = factionLocalized end
    if not class then class = classLocalized end
    if not race then race = raceLocalized end
    local identity = {
        name = safeText(name, 64),
        realm = realm,
        faction = safeText(faction, 24),
        class = safeText(class, 32),
        race = safeText(race, 32),
        level = type(level) == "number" and level or nil,
        guid = guid,
        pvpRank = nil,
        guild = safeText(guild, 96),
        guildRank = type(rankIndex) == "number" and rankIndex or nil,
        guildRankName = safeText(rankName, 48)
    }
    local pvpRank = call("UnitPVPRank", "player")
    if type(pvpRank) == "number" and pvpRank >= 0 and pvpRank <= 14 then identity.pvpRank = pvpRank end
    if identity.name and identity.realm then
        identity.key = string.lower(identity.name .. "@" .. identity.realm)
    elseif identity.name then
        identity.key = string.lower(identity.name)
    end
    if identity.guild and identity.realm then
        identity.guildScope = string.lower(identity.realm .. "|" .. identity.guild)
    end
    player = identity
    return identity
end

function N.RefreshIdentity()
    local previousScope = player.guildScope
    local now = N.Identity()
    if K.Storage and K.Storage.IsReady() then K.Storage.SelectGuild(now.guildScope) end
    if previousScope ~= now.guildScope then K.Emit("GUILD_CONTEXT_CHANGED", previousScope, now.guildScope) end
    return now
end

function N.PlayerIdentity()
    return player
end

function N.UnitIdentity(unit)
    unit = safeText(unit, 64)
    if not unit then return nil, "invalid unit token" end
    if type(_G.UnitExists) == "function" then
        local exists = call("UnitExists", unit)
        if exists == false or exists == nil or exists == 0 then return nil, "unit unavailable" end
    end
    if type(_G.UnitIsPlayer) ~= "function" then return nil, "player identity API unavailable" end
    local isPlayer = call("UnitIsPlayer", unit)
    if isPlayer ~= true and isPlayer ~= 1 then return nil, "unit is not verified as a player" end
    local name, unitRealm = call("UnitName", unit)
    name = safeText(name, 64)
    if not name then return nil, "player name unavailable" end
    local localizedFaction, faction = call("UnitFactionGroup", unit)
    faction = safeText(faction or localizedFaction, 24)
    local ownFaction = player.faction and string.lower(player.faction)
    if not faction or not ownFaction or string.lower(faction) == ownFaction then
        return nil, "opposing faction is not verified"
    end
    local localizedRace, race = call("UnitRace", unit)
    local localizedClass, class = call("UnitClass", unit)
    local level = call("UnitLevel", unit)
    local sex = call("UnitSex", unit)
    local rank = call("UnitPVPRank", unit)
    local guild = call("GetGuildInfo", unit)
    local identity = {
        name = name,
        realm = safeText(unitRealm, 64),
        guid = safeText(call("UnitGUID", unit), 96),
        faction = faction,
        race = safeText(race or localizedRace, 32),
        class = safeText(class or localizedClass, 32),
        level = type(level) == "number" and level > 0 and level <= 100 and level or nil,
        sex = (sex == 2 or sex == 3) and sex or nil,
        guild = safeText(guild, 96),
        pvpRank = type(rank) == "number" and rank >= 0 and rank <= 14 and rank or nil,
        evidence = "native-unit-api"
    }
    identity.key = identity.guid and "guid:" .. identity.guid
        or "name:" .. string.lower(name) .. "@" .. string.lower(identity.realm or player.realm or "unknown")
    return identity
end

function N.EpochTime()
    local value = call("GetServerTime")
    if type(value) ~= "number" or value <= 0 then value = call("time") end
    if type(value) ~= "number" or value <= 0 then return nil end
    return math.floor(value)
end

function N.MonotonicTime()
    local value = call("GetTime")
    return type(value) == "number" and value or 0
end

function N.InCombat()
    local value = call("UnitAffectingCombat", "player")
    if value == true or value == 1 then return true end
    if value == false or value == 0 then return false end
    return nil
end

function N.Context()
    local isInstance, instanceType = call("IsInInstance")
    if type(isInstance) ~= "boolean" then
        local name, kind = call("GetInstanceInfo")
        if type(kind) == "string" then instanceType = kind; isInstance = kind ~= "none" end
    end
    if type(isInstance) ~= "boolean" then return "UNKNOWN" end
    if not isInstance then return "WORLD" end
    instanceType = string.lower(tostring(instanceType or ""))
    if instanceType == "pvp" or instanceType == "battleground" then return "BATTLEGROUND" end
    if instanceType == "arena" then return "ARENA" end
    return "INSTANCE"
end

function N.Zone()
    return safeText(call("GetRealZoneText"), 80) or safeText(call("GetZoneText"), 80)
end

function N.OwnLocation()
    local preferences = K.Storage and K.Storage.GetPreferences()
    if not preferences or preferences.shareOwnLocation ~= true then return nil end
    local zone = N.Zone()
    if not zone then return nil end
    local x, y = call("GetPlayerMapPosition", "player")
    if type(x) ~= "number" or type(y) ~= "number" or x <= 0 or y <= 0 or x > 1 or y > 1 then
        return { zone = zone }
    end
    return { zone = zone, x = math.floor(x * 10000 + 0.5), y = math.floor(y * 10000 + 0.5) }
end

function N.RefreshGuildRoster()
    roster = {}
    local total = call("GetNumGuildMembers")
    if type(total) ~= "number" then total = 0 end
    for index = 1, math.min(total, 500) do
        local name, rankName, rankIndex, level, class = call("GetGuildRosterInfo", index)
        name = safeText(name, 96)
        if name then
            roster[N.NormalizeName(name)] = {
                name = name,
                rankName = safeText(rankName, 48),
                rank = type(rankIndex) == "number" and rankIndex or nil,
                level = type(level) == "number" and level or nil,
                class = safeText(class, 32)
            }
        end
    end
    K.Emit("GUILD_ROSTER_CHANGED", total)
end

function N.RequestGuildRoster()
    if player.guild and type(_G.GuildRoster) == "function" then call("GuildRoster") end
end

function N.GuildMember(name)
    if not player.guildScope or not name then return nil end
    local normalized = N.NormalizeName(name)
    if not normalized then return nil end
    if roster[normalized] then return roster[normalized] end
    local shortName = normalized:match("^([^%-]+)%-")
    if shortName and roster[shortName] then return roster[shortName] end
    return nil
end

function N.GuildRoster(limit)
    if not player.guildScope then return {} end
    local rows = {}
    for _, member in pairs(roster) do
        rows[#rows + 1] = { name = member.name, rankName = member.rankName,
            rank = member.rank, level = member.level, class = member.class }
    end
    table.sort(rows, function(a, b) return string.lower(a.name) < string.lower(b.name) end)
    limit = math.max(0, math.min(tonumber(limit) or 100, 500))
    while #rows > limit do rows[#rows] = nil end
    return rows
end

function N.IsGuildMember(name)
    return N.GuildMember(name) ~= nil
end

function N.IsGuildLeader(name)
    local member = N.GuildMember(name)
    return member ~= nil and member.rank == 0
end

function N.IsOfficer(name)
    local member = N.GuildMember(name)
    if not member then return false end
    if not member or type(member.rank) ~= "number" then return false end
    local guildData = K.Storage and K.Storage.GetGuildData(false)
    local maxRank = guildData and guildData.permissions and guildData.permissions.officerRankMax
    if type(maxRank) ~= "number" then maxRank = 1 end
    return member.rank <= maxRank
end

function N.ParseHonorKill(message)
    if not N.IsReadable(message) or type(message) ~= "string" then return nil end
    local template = _G and _G.YOU_HAVE_SLAIN
    if not N.IsReadable(template) or type(template) ~= "string" or not template:find("%%s") then return nil end
    local out, i, captures = {}, 1, 0
    while i <= string.len(template) do
        local char = string.sub(template, i, i)
        if char == "%" then
            local nextChar = string.sub(template, i + 1, i + 1)
            if nextChar == "s" then
                captures = captures + 1
                out[#out + 1] = "(.+)"
                i = i + 2
            elseif nextChar == "%" then
                out[#out + 1] = "%%"
                i = i + 2
            else
                return nil
            end
        else
            if char == "^" or char == "$" or char == "(" or char == ")" or char == "."
                or char == "[" or char == "]" or char == "*" or char == "+"
                or char == "-" or char == "?" then out[#out + 1] = "%" end
            out[#out + 1] = char
            i = i + 1
        end
    end
    if captures ~= 1 then return nil end
    local victim = message:match("^" .. table.concat(out) .. "$")
    victim = safeText(victim, 96)
    if victim and victim ~= "" then return victim end
    return nil
end

function N.GetPvPRank()
    local rank = call("UnitPVPRank", "player")
    if type(rank) == "number" and rank >= 0 and rank <= 14 then return rank end
    return nil
end

function N.PlayUrgentSound()
    local play = _G and _G.PlaySound
    if type(play) ~= "function" then return false end
    local ok, result = pcall(play, "RaidWarning")
    return ok and result ~= false
end

function N.APIAvailability()
    local result = {}
    local names = { "UnitName", "GetRealmName", "UnitFactionGroup", "UnitClass", "UnitRace",
        "UnitLevel", "UnitGUID", "UnitSex", "UnitIsPlayer", "UnitExists", "GetGuildInfo", "UnitPVPRank", "GetServerTime",
        "GetTime", "GetInstanceInfo", "IsInInstance", "GetRealZoneText",
        "GetPlayerMapPosition", "UnitAffectingCombat", "GetNumGuildMembers", "GetGuildRosterInfo", "GuildRoster",
        "RegisterAddonMessagePrefix", "SendAddonMessage", "PlaySound" }
    for i = 1, #names do result[names[i]] = type(_G[names[i]]) == "function" end
    return result
end
