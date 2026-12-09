-- Bounded enemy dossier and watchlist engine. It observes only native player
-- identity or explicit honor-kill chat evidence; it never scans or targets.
local _, ns = ...
local K = ns.Engine
local E = {}
K.EnemyIntel = E

local MAX_WATCHLIST = 100
local MAX_ENCOUNTERS = 20
local MAX_SEARCH = 100
local lastShared = {}
local function boundedInteger(value, default, minimum, maximum)
    value = tonumber(value)
    if not value or value ~= value or value == math.huge or value == -math.huge then return default end
    return math.max(minimum, math.min(math.floor(value), maximum))
end
local function clean(value, limit)
    if type(value) ~= "string" then return nil end
    value = value:gsub("[%c|]", " "):gsub("%s+", " "):match("^%s*(.-)%s*$")
    if value == "" then return nil end
    if #value > limit then value = value:sub(1, limit) end
    return value
end
local function now() return K.Native.EpochTime() end
local function stores() return K.Storage.GetEnemyStores() end
local function hashText(value)
    local hash = 5381
    for index = 1, #value do hash = (hash * 33 + string.byte(value, index)) % 4294967296 end
    return string.format("%08x", hash)
end
local function keyFor(identity)
    if identity.guid then return "guid:" .. identity.guid end
    if identity.name then
        local realm = identity.realm or K.Native.PlayerIdentity().realm or "unknown"
        return "name:" .. string.lower(identity.name) .. "@" .. string.lower(realm)
    end
end
local function exactAlias(name, realm)
    local effectiveRealm = realm or K.Native.PlayerIdentity().realm or "unknown"
    return string.lower(name) .. "@" .. string.lower(effectiveRealm)
end
local function findEnemy(enemies, aliases, identity)
    local key = identity.guid and "guid:" .. identity.guid
    if key and enemies[key] then return enemies[key] end
    local alias = identity.name and exactAlias(identity.name, identity.realm)
    local mapped = alias and aliases[alias]
    if not mapped and identity.name and not identity.realm then mapped = aliases[string.lower(identity.name)] end
    if mapped and enemies[mapped] then return enemies[mapped] end
end
local function addEncounter(record, encounter)
    record.encounters = record.encounters or {}
    local newest = record.encounters[#record.encounters]
    if newest and newest.evidence == encounter.evidence and newest.at == encounter.at
        and newest.zone == encounter.zone then return false end
    record.encounters[#record.encounters + 1] = encounter
    while #record.encounters > MAX_ENCOUNTERS do table.remove(record.encounters, 1) end
    return true
end

function E.Observe(identity, evidence, zone, source, observedAt)
    if not K.Storage.IsReady() or type(identity) ~= "table" then return nil, "identity unavailable" end
    if evidence ~= "native-unit-api" and evidence ~= "honor-kill-message" and evidence ~= "guild-reported" then
        return nil, "unsupported identity evidence"
    end
    if evidence == "native-unit-api" and identity.evidence ~= "native-unit-api" then return nil, "native identity proof missing" end
    if evidence == "honor-kill-message" and identity.honorObserved ~= true then return nil, "honor message proof missing" end
    if evidence == "guild-reported" and source ~= "guild" then return nil, "guild report source missing" end
    local name = clean(identity.name, 64)
    local faction = clean(identity.faction, 24)
    if not name or not faction then return nil, "verified name and faction required" end
    local ownFaction = K.Native.PlayerIdentity().faction
    if not ownFaction or string.lower(ownFaction) == string.lower(faction) then return nil, "opposing faction not verified" end
    local current = now()
    local stamp = tonumber(observedAt) or current
    if not stamp or not current or stamp > current + 300 or current - stamp > 86400 then
        return nil, "observation timestamp is invalid or stale"
    end
    local enemies, aliases = stores()
    if not enemies then return nil, "enemy store unavailable" end
    local key = keyFor({ guid = clean(identity.guid, 96), name = name, realm = clean(identity.realm, 64) })
    if not key then return nil, "identity key unavailable" end
    local record = findEnemy(enemies, aliases, { guid = identity.guid, name = name, realm = clean(identity.realm, 64) })
    if record then key = record.key end
    record = record or { key = key, name = name, encounters = {} }
    -- GUID is the stable key when available; retain name aliases for later observations.
    if identity.guid and record.key ~= key then enemies[record.key] = nil; record.key = key end
    record.name = name
    record.guid = clean(identity.guid, 96) or record.guid
    record.realm = clean(identity.realm, 64) or record.realm
    record.faction = faction
    record.race = clean(identity.race, 32) or record.race
    record.class = clean(identity.class, 32) or record.class
    record.level = type(identity.level) == "number" and identity.level >= 1 and identity.level <= 100 and identity.level or record.level
    record.sex = (identity.sex == 2 or identity.sex == 3) and identity.sex or record.sex
    record.pvpRank = type(identity.pvpRank) == "number" and identity.pvpRank >= 0 and identity.pvpRank <= 14 and identity.pvpRank or record.pvpRank
    if evidence == "native-unit-api" then
        local native = type(record.nativeIdentity) == "table" and record.nativeIdentity or {}
        native.race = clean(identity.race, 32) or native.race
        native.class = clean(identity.class, 32) or native.class
        native.level = type(identity.level) == "number" and identity.level >= 1 and identity.level <= 100 and identity.level or native.level
        native.sex = (identity.sex == 2 or identity.sex == 3) and identity.sex or native.sex
        native.evidence = "native-unit-api"
        native.observedAt = stamp
        native.zone = clean(zone, 80) or native.zone
        record.nativeIdentity = native
    end
    record.lastSeenAt = stamp or record.lastSeenAt
    record.lastZone = clean(zone, 80) or record.lastZone
    record.lastEvidence = evidence
    record.updatedBy = source or "local"
    local watch = select(3, stores())
    record.watchlisted = watch[string.lower(name)] ~= nil or record.watchlisted == true
    local encounter = { at = stamp, zone = clean(zone, 80), evidence = evidence }
    addEncounter(record, encounter)
    enemies[key] = record
    local realmAlias = exactAlias(name, record.realm)
    aliases[realmAlias] = key
    local shortAlias = string.lower(name)
    if aliases[shortAlias] == nil or aliases[shortAlias] == key then
        aliases[shortAlias] = key
    else
        aliases[shortAlias] = false
    end
    if not K.Storage.UpsertEnemy(record) then return nil, "dossier capacity is protected" end
    K.Emit("ENEMY_CHANGED", record)
    if source ~= "guild" then E.ShareSight(record, encounter) end
    return record
end

function E.ShareSight(record, encounter)
    local prefs = K.Storage.GetPreferences()
    if not prefs or prefs.shareEnemySightings ~= true or prefs.shareOwnLocation ~= true then
        return false, "enemy sighting sharing requires both sighting and location consent"
    end
    if not K.Storage.GetGuildScope() or not record or not encounter then return false, "guild unavailable" end
    local zone = encounter.zone or K.Native.Zone()
    if not zone then return false, "zone unavailable" end
    local dedupKey = tostring(K.Storage.GetGuildScope()) .. "|" .. string.lower(record.guid or record.name) .. "|" .. string.lower(zone)
    local clock = K.Native.MonotonicTime()
    local cacheCount, oldestKey, oldestAt = 0, nil, nil
    for key, timestamp in pairs(lastShared) do
        if clock - timestamp > 1800 then lastShared[key] = nil
        else
            cacheCount = cacheCount + 1
            if oldestAt == nil or timestamp < oldestAt then oldestKey, oldestAt = key, timestamp end
        end
    end
    if cacheCount >= 256 and oldestKey ~= dedupKey then lastShared[oldestKey] = nil end
    if lastShared[dedupKey] and clock - lastShared[dedupKey] < 300 then return false, "recent sighting already shared" end
    local sent, status = K.Transport.Send("ENEMY_SIGHTING", {
        name = record.name, realm = record.realm or "", faction = record.faction,
        class = record.class or "", race = record.race or "",
        zone = zone, seen = tostring(encounter.at or now() or 0)
    })
    if sent then lastShared[dedupKey] = clock end
    return sent, status
end

function E.ReceiveSight(sender, fields)
    if type(fields) ~= "table" or not clean(fields.transportId or fields.id, 64) then return false end
    local name, faction, zone = clean(fields.name, 64), clean(fields.faction, 24), clean(fields.zone, 80)
    local seen, current = tonumber(fields.seen), now()
    if not name or not faction or not zone or not seen or not current
        or seen <= 0 or seen > current + 300 or current - seen > 86400 then return false end
    if string.lower(faction) == string.lower(K.Native.PlayerIdentity().faction or "") then return false end
    local senderName = clean(sender, 64)
    if not senderName then return false end
    local sight = {
        id = "wire-" .. hashText(string.lower(senderName)) .. "-" .. clean(fields.transportId or fields.id, 64),
        sender = senderName, name = name, realm = clean(fields.realm, 64), faction = faction,
        class = clean(fields.class, 32), race = clean(fields.race, 32), zone = zone,
        seenAt = seen, receivedAt = current, evidence = "guild-reported"
    }
    if not K.Storage.AddGuildEnemySighting(sight) then return false end
    E.Observe({ name = name, realm = sight.realm, faction = faction, class = sight.class, race = sight.race }, "guild-reported", zone, "guild", seen)
    K.Emit("ENEMY_SIGHTING_RECEIVED", sight)
    return true
end

function E.ObserveUnit(unit)
    local identity, err = K.Native.UnitIdentity(unit)
    if not identity then return nil, err end
    return E.Observe(identity, "native-unit-api", K.Native.Zone(), "local")
end

function E.AddWatch(name)
    name = clean(name, 64)
    if not name or not K.Storage.IsReady() then return false, "valid player name required" end
    local enemies, aliases, watch = stores()
    local normalized = string.lower(name)
    if watch[normalized] then return true end
    local count = 0
    for _ in pairs(watch) do count = count + 1 end
    if count >= MAX_WATCHLIST then return false, "watchlist is full" end
    watch[normalized] = { name = name, addedAt = now() }
    local key = aliases[normalized] or aliases[exactAlias(name)]
    if key and enemies[key] then enemies[key].watchlisted = true end
    K.Emit("WATCHLIST_CHANGED")
    return true
end

function E.RemoveWatch(name)
    name = clean(name, 64)
    if not name then return false end
    local enemies, aliases, watch = stores()
    local normalized = string.lower(name)
    if not watch[normalized] then return false end
    watch[normalized] = nil
    local key = aliases[normalized] or aliases[exactAlias(name)]
    if key and enemies[key] then enemies[key].watchlisted = false end
    K.Emit("WATCHLIST_CHANGED")
    return true
end

function E.SetPrivateNote(name, note)
    name, note = clean(name, 64), clean(note, 240)
    if not name or not note then return false, "player name and note required" end
    local enemies, aliases = stores()
    local key = aliases[string.lower(name)] or aliases[exactAlias(name)]
    local record = key and enemies[key]
    if not record then return false, "observe the player before adding a note" end
    record.privateNote = note
    K.Emit("ENEMY_CHANGED", record)
    return true
end

function E.ClearPrivateNote(name)
    name = clean(name, 64)
    if not name then return false, "player name required" end
    local enemies, aliases = stores()
    local key = aliases[string.lower(name)] or aliases[exactAlias(name)]
    local record = key and enemies[key]
    if not record then return false, "observe the player before clearing a note" end
    record.privateNote = nil
    K.Emit("ENEMY_CHANGED", record)
    return true
end

function E.Search(query, options)
    query = string.lower(clean(query or "", 64) or "")
    options = type(options) == "table" and options or {}
    local enemies, _, watch = stores()
    if not enemies then return {} end
    local result = {}
    for _, record in pairs(enemies) do
        local matches = query == "" or string.lower(record.name or ""):find(query, 1, true)
            or string.lower(record.class or ""):find(query, 1, true)
            or string.lower(record.race or ""):find(query, 1, true)
            or string.lower(record.lastZone or ""):find(query, 1, true)
        if matches and (not options.watchlisted or record.watchlisted or watch[string.lower(record.name or "")]) then
            result[#result + 1] = record
        end
    end
    table.sort(result, function(a, b)
        local atA, atB = a.lastSeenAt or 0, b.lastSeenAt or 0
        if atA ~= atB then return atA > atB end
        local nameA, nameB = string.lower(a.name or ""), string.lower(b.name or "")
        if nameA ~= nameB then return nameA < nameB end
        local realmA, realmB = string.lower(a.realm or ""), string.lower(b.realm or "")
        if realmA ~= realmB then return realmA < realmB end
        return tostring(a.key or "") < tostring(b.key or "")
    end)
    local limit = boundedInteger(options.limit, MAX_SEARCH, 1, MAX_SEARCH)
    local total = #result
    local offset = boundedInteger(options.offset, 0, 0, 1500)
    local page = {}
    for index = offset + 1, math.min(total, offset + limit) do page[#page + 1] = result[index] end
    return page, total
end

function E.Snapshot(query, options)
    options = type(options) == "table" and options or {}
    local rows, total = E.Search(query, { watchlisted = options.watchlisted == true,
        limit = options.limit, offset = options.offset })
    local current, result = now(), {}
    for _, record in ipairs(rows) do
        local name, realm = record.name or "Unknown", record.realm
        local encounters = type(record.encounters) == "table" and record.encounters or {}
        local encounterRows = {}
        for index = math.max(1, #encounters - MAX_ENCOUNTERS + 1), #encounters do
            local encounter = encounters[index]
            if type(encounter) == "table" then encounterRows[#encounterRows + 1] = {
                at = encounter.at, zone = encounter.zone, evidence = encounter.evidence }
            end
        end
        local nativeIdentity
        if type(record.nativeIdentity) == "table" and record.nativeIdentity.evidence == "native-unit-api" then
            local native = record.nativeIdentity
            nativeIdentity = { race = clean(native.race, 32), class = clean(native.class, 32),
                level = type(native.level) == "number" and native.level >= 1 and native.level <= 100 and native.level or nil,
                sex = (native.sex == 2 or native.sex == 3) and native.sex or nil,
                zone = clean(native.zone, 80),
                observedAt = type(native.observedAt) == "number" and native.observedAt == math.floor(native.observedAt)
                    and native.observedAt > 0 and native.observedAt or nil,
                evidence = "native-unit-api" }
        end
        result[#result + 1] = {
            id = string.lower(name .. "@" .. (realm or "unknown")), name = name, realm = realm,
            faction = record.faction, race = record.race, class = record.class, level = record.level,
            sex = record.sex, pvpRank = record.pvpRank, lastSeenAt = record.lastSeenAt,
            age = record.lastSeenAt and current and math.max(0, current - record.lastSeenAt) or nil,
            lastZone = record.lastZone, lastEvidence = record.lastEvidence,
            watchlisted = record.watchlisted == true, privateNote = record.privateNote,
            encounters = encounterRows, nativeIdentity = nativeIdentity,
            evidence = record.lastEvidence or "unknown"
        }
    end
    local limit = boundedInteger(options.limit, 25, 1, MAX_SEARCH)
    local offset = boundedInteger(options.offset, 0, 0, 1500)
    return { query = clean(query or "", 64) or "", offset = offset, limit = limit,
        total = total, hasMore = offset + #result < total, enemies = result }
end

function E.GetWatchlist()
    local _, _, watch = stores()
    local result = {}
    if watch then for _, item in pairs(watch) do result[#result + 1] = item end end
    table.sort(result, function(a, b) return string.lower(a.name) < string.lower(b.name) end)
    return result
end

K.On("NATIVE_EVENT", function(event, ...)
    local unit = ...
    if event == "PLAYER_TARGET_CHANGED" then E.ObserveUnit("target")
    elseif event == "UPDATE_MOUSEOVER_UNIT" then E.ObserveUnit("mouseover")
    elseif event == "NAME_PLATE_UNIT_ADDED" and type(unit) == "string" then E.ObserveUnit(unit)
    elseif event == "CHAT_MSG_COMBAT_HONOR_GAIN" then
        local message = ...
        local victim = K.Native.ParseHonorKill(message)
        local faction = K.Native.PlayerIdentity().faction
        if victim and (faction == "Horde" or faction == "Alliance") then
            E.Observe({ name = victim, faction = faction == "Horde" and "Alliance" or "Horde", honorObserved = true },
                "honor-kill-message", K.Native.Zone(), "local")
        end
    end
end)
K.On("PACKET", function(kind, sender, fields)
    if kind == "ENEMY_SIGHTING" then E.ReceiveSight(sender, fields) end
end)

return E
