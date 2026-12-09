-- Read-only tactical feed for the presentation layer. This module does not
-- create map pins, navigate, or relay another member's location.
local _, ns = ...
local K = ns.Engine
local M = {}
K.TacticalMap = M

local function age(at)
    local now = K.Native.EpochTime()
    return type(at) == "number" and now and math.max(0, now - at) or nil
end

function M.GetCallPins(zone, limit)
    local rows, targetZone = {}, type(zone) == "string" and string.lower(zone) or nil
    if not K.Storage.GetGuildScope() then return rows end
    for _, call in ipairs(K.Response.ListActiveCalls(200)) do
        if call.locationConsent == true and call.zone and type(call.x) == "number" and type(call.y) == "number"
            and (not targetZone or string.lower(call.zone) == targetZone) then
            rows[#rows + 1] = { id = call.id, kind = "call", zone = call.zone, x = call.x / 10000,
                y = call.y / 10000, author = call.openedBy, observedAt = call.createdAt,
                age = age(call.createdAt), status = call.state, evidence = call.evidence or "guild-reported",
                source = "guild-call", consented = true }
        end
    end
    table.sort(rows, function(a, b) return (a.observedAt or 0) > (b.observedAt or 0) end)
    limit = math.max(0, math.min(tonumber(limit) or 50, 100))
    while #rows > limit do rows[#rows] = nil end
    return rows
end

function M.GetZoneSightings(zone, limit)
    local rows, targetZone = {}, type(zone) == "string" and string.lower(zone) or nil
    if not K.Storage.GetGuildScope() then return rows end
    for _, sighting in ipairs(K.Storage.GetGuildEnemySightings()) do
        if sighting.zone and (not targetZone or string.lower(sighting.zone) == targetZone) then
            rows[#rows + 1] = { id = sighting.id, kind = "sighting", name = sighting.name,
                realm = sighting.realm, zone = sighting.zone, faction = sighting.faction,
                class = sighting.class, race = sighting.race, observedAt = sighting.seenAt,
                age = age(sighting.seenAt), source = sighting.sender,
                evidence = sighting.evidence or "guild-reported", coordinates = nil }
        end
    end
    table.sort(rows, function(a, b) return (a.observedAt or 0) > (b.observedAt or 0) end)
    limit = math.max(0, math.min(tonumber(limit) or 50, 100))
    while #rows > limit do rows[#rows] = nil end
    return rows
end

function M.Snapshot(zone)
    local prefs = K.Storage.GetPreferences()
    return { mode = "receive-only", zone = zone or K.Native.Zone(),
        ownPositionSharing = prefs and prefs.shareOwnLocation == true or false,
        callPins = M.GetCallPins(zone, 50), sightings = M.GetZoneSightings(zone, 50),
        note = "Sightings are zone-level only; exact position is shown only for a consented guild call." }
end

K.On("CALL_CHANGED", function() K.Emit("TACTICAL_DATA_CHANGED") end)
K.On("ENEMY_SIGHTING_RECEIVED", function() K.Emit("TACTICAL_DATA_CHANGED") end)
return M
