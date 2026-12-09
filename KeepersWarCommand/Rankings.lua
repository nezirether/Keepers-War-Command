-- Guild rankings count only locally observed World honorable-kill messages.
-- Network rows are member-reported aggregates and are never presented as Blizzard rank.
local _, ns = ...
local K = ns.Engine
local R = {}
K.Rankings = R
local snapshotReplies = {}
local MAX_RANK_ROWS = 500
local function boundedInteger(value, default, minimum, maximum)
    value = tonumber(value)
    if not value or value ~= value or value == math.huge or value == -math.huge then return default end
    return math.max(minimum, math.min(math.floor(value), maximum))
end

local function weekKey(epoch)
    -- KWC's deterministic period begins Monday 00:00 UTC; not Blizzard reset time.
    return math.floor((epoch - 345600) / 604800)
end
R.WeekKey = weekKey
local function counter(id) return tonumber(type(id) == "string" and id:match("%-(%d+)$") or nil) end
local function memberKey(name) return K.Native.NormalizeName(name) end
local function cleanName(name) return type(name) == "string" and #name <= 64 and name:gsub("[%c|]", " ") or nil end

local function myStats()
    local identity = K.Native.PlayerIdentity()
    local stats = K.Storage.GetLocalWorldRank()
    if not identity.name or not identity.faction or not K.Storage.GetGuildScope() then return false end
    local now = K.Native.EpochTime()
    if not now then return false end
    local currentWeek = weekKey(now)
    local weekly = stats.weekly and stats.weekly[tostring(currentWeek)] or 0
    local profile = K.Storage.GetProfile()
    local highwater = profile and profile.metadata and profile.metadata.nextId or stats.highwater or 0
    return K.Storage.MergeGuildWorldRank(identity.name, identity.faction, stats.lifetime or 0,
        currentWeek, weekly or 0, highwater, now, stats.allTimeHonor or 0, stats.battlegroundHonor or 0)
end

function R.PublishOwn()
    if not K.Storage.IsReady() or not K.Storage.GetGuildScope() then return false end
    local identity = K.Native.PlayerIdentity()
    local stats = K.Storage.GetLocalWorldRank()
    local now = K.Native.EpochTime()
    if not (identity.name and identity.faction and now and myStats()) then return false end
    local currentWeek = weekKey(now)
    local profile = K.Storage.GetProfile()
    local highwater = profile and profile.metadata and profile.metadata.nextId or 0
    local weekly = stats.weekly and stats.weekly[tostring(currentWeek)] or 0
    return K.Transport.Send("WORLD_RANK_SNAPSHOT", {
        member = identity.name, faction = identity.faction, lifetime = tostring(stats.lifetime or 0),
        week = tostring(currentWeek), weekly = tostring(weekly or 0), highwater = tostring(highwater), updated = tostring(now),
        alltime = tostring(stats.allTimeHonor or 0), bghk = tostring(stats.battlegroundHonor or 0)
    })
end

function R.RequestSync()
    if not K.Storage.GetGuildScope() then return false, "guild unavailable" end
    return K.Transport.Send("STATE_REQUEST", { request = "world-ranks" })
end

function R.Leaderboard(period, limit, faction, offset)
    if period ~= "weekly" and period ~= "lifetime" and period ~= "alltime" and period ~= "battleground" then return {}, 0 end
    local rows, currentWeek = {}, weekKey(K.Native.EpochTime() or 0)
    local stats = K.Storage.GetGuildWorldRanks()
    for key, entry in pairs(stats) do
        if type(entry) == "table" and (not faction or entry.faction == faction) then
            local weekly = type(entry.weekly) == "table" and entry.weekly or {}
            local hk = period == "weekly" and tonumber(weekly[tostring(currentWeek)])
                or period == "lifetime" and entry.lifetime
                or period == "alltime" and entry.allTimeHonor
                or entry.battlegroundHonor
            hk = tonumber(hk) or 0
            local name = type(entry.name) == "string" and entry.name or key
            if hk > 0 then rows[#rows + 1] = { member = name, faction = entry.faction,
                hk = hk, updatedAt = entry.updatedAt, evidence = "guild-reported" } end
        end
    end
    table.sort(rows, function(a, b)
        if a.hk ~= b.hk then return a.hk > b.hk end
        return string.lower(a.member) < string.lower(b.member)
    end)
    local total = #rows
    limit = boundedInteger(limit, 25, 0, MAX_RANK_ROWS)
    offset = boundedInteger(offset, 0, 0, MAX_RANK_ROWS)
    local page = {}
    for index = offset + 1, math.min(total, offset + limit) do page[#page + 1] = rows[index] end
    for index, row in ipairs(page) do
        local position = offset + index
        row.position = position
        if period == "weekly" or period == "lifetime" then
            row.prestigeTier = position <= 5 and ("R" .. tostring(15 - position)) or nil
        end
    end
    return page, total
end

local function ownPosition(rows, ownName)
    for _, row in ipairs(rows) do if memberKey(row.member) == memberKey(ownName) then return row end end
end

function R.Snapshot()
    local identity = K.Native.PlayerIdentity()
    local weeklyRows = R.Leaderboard("weekly", MAX_RANK_ROWS)
    local lifetimeRows = R.Leaderboard("lifetime", MAX_RANK_ROWS)
    local weekly, lifetime = ownPosition(weeklyRows, identity.name), ownPosition(lifetimeRows, identity.name)
    local allTimeRows = R.Leaderboard("alltime", MAX_RANK_ROWS)
    local battlegroundRows = R.Leaderboard("battleground", MAX_RANK_ROWS)
    local allTime = ownPosition(allTimeRows, identity.name)
    local battleground = ownPosition(battlegroundRows, identity.name)
    local profile = K.Storage.GetProfile()
    local rankStats = profile and profile.combat and profile.combat.worldRankStats or {}
    local currentWeek = weekKey(K.Native.EpochTime() or 0)
    local weeklyCount = rankStats.weekly and rankStats.weekly[tostring(currentWeek)] or 0
    local available = weekly ~= nil or lifetime ~= nil
    local guildStats = K.Storage.GetGuildWorldRanks()[memberKey(identity.name)]
    local now = K.Native.EpochTime()
    local stale = guildStats and guildStats.updatedAt and now and now - guildStats.updatedAt > 1209600 or false
    return {
        available = available,
        reason = available and nil or "No synchronized World honorable-kill rank is available yet.",
        weekly = { hk = weeklyCount, position = weekly and weekly.position or nil, of = #weeklyRows },
        lifetime = { hk = rankStats.lifetime or 0, position = lifetime and lifetime.position or nil, of = #lifetimeRows },
        allContext = { honorKills = rankStats.allTimeHonor or 0, position = allTime and allTime.position or nil, of = #allTimeRows },
        battleground = { honorKills = rankStats.battlegroundHonor or 0,
            position = battleground and battleground.position or nil, of = #battlegroundRows },
        prestige = { system = "KWC World HK leaderboard top five",
            weeklyTier = weekly and weekly.prestigeTier or nil, lifetimeTier = lifetime and lifetime.prestigeTier or nil },
        nativeHonorBanner = identity.faction and K.Native.GetPvPRank() ~= nil
            and { faction = identity.faction, rank = K.Native.GetPvPRank() } or nil,
        honorRank = K.Native.GetPvPRank(), stale = stale,
        period = "KWC Monday UTC week; lifetime counts are observed by KWC"
    }
end

local function addWorldKill(record)
    local identity = K.Native.PlayerIdentity()
    if not K.Storage.GetGuildScope() or not identity.name or not identity.faction then return end
    local eventCounter = counter(record.id)
    if not eventCounter then return end
    local event = { id = record.id, member = identity.name, faction = identity.faction,
        at = record.observedAt, counter = eventCounter, evidence = "honor-message" }
    if K.Storage.AddGuildWorldKill(event) then
        K.Transport.Send("WORLD_HK", { id = event.id, member = event.member, faction = event.faction, at = tostring(event.at or 0) })
        K.Emit("RANKINGS_CHANGED")
    end
end

local function onPacket(kind, sender, fields)
    if kind == "STATE_REQUEST" and fields.request == "world-ranks" then
        local key, now = memberKey(sender), K.Native.MonotonicTime()
        if not key or snapshotReplies[key] and now - snapshotReplies[key] < 20 then return end
        snapshotReplies[key] = now
        R.PublishOwn()
    elseif kind == "WORLD_HK" then
        local identity = K.Native.PlayerIdentity()
        local eventId, member, faction = fields.id, cleanName(fields.member), fields.faction
        local at, now = tonumber(fields.at), K.Native.EpochTime()
        local eventCounter = eventId and counter(eventId)
        if not (eventId and #eventId <= 96 and member and memberKey(member) == memberKey(sender)
            and faction == identity.faction and at and now and at <= now + 300 and at >= now - 315360000 and eventCounter) then return end
        if K.Storage.AddGuildWorldKill({ id = eventId, member = member, faction = faction, at = at,
            counter = eventCounter, evidence = "guild-reported" }) then K.Emit("RANKINGS_CHANGED") end
    elseif kind == "WORLD_RANK_SNAPSHOT" then
        local identity = K.Native.PlayerIdentity()
        local member = cleanName(fields.member)
        local faction, now = fields.faction, K.Native.EpochTime()
        local updated = tonumber(fields.updated)
        if not (member and memberKey(member) == memberKey(sender) and faction == identity.faction
            and updated and now and updated <= now + 300 and updated >= now - 315360000) then return end
        if K.Storage.MergeGuildWorldRank(member, faction, fields.lifetime, fields.week,
            fields.weekly, fields.highwater, updated, fields.alltime, fields.bghk) then K.Emit("RANKINGS_CHANGED") end
    end
end

K.On("COMBAT_KILL", function(record)
    if record and record.honorObserved == true then
        if record.context == "WORLD" then addWorldKill(record)
        elseif K.Storage.GetGuildScope() then R.PublishOwn(); K.Emit("RANKINGS_CHANGED") end
    end
end)
K.On("PACKET", onPacket)
K.On("TRANSPORT_READY", function() R.PublishOwn(); R.RequestSync() end)
K.On("GUILD_CONTEXT_CHANGED", function(_, newScope)
    snapshotReplies = {}
    if newScope then R.PublishOwn(); R.RequestSync() end
end)
return R
