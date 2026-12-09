-- Guild World PvP death board. Entries are explicit member reports; no killer
-- or location is inferred. Sharing follows the existing opt-in death setting.
local _, ns = ...
local K = ns.Engine
local D = {}
K.DeathBoard = D

local function clean(value, limit)
    if type(value) ~= "string" then return nil end
    value = value:gsub("[%c|]", " "):gsub("%s+", " "):match("^%s*(.-)%s*$")
    if value == "" or #value > limit then return nil end
    return value
end

local function memberKey(name) return K.Native.NormalizeName(name) end

function D.List(limit)
    local stored = K.Storage.GetWorldDeaths(limit)
    local rows = {}
    local identity = K.Native.PlayerIdentity()
    for index, record in ipairs(stored) do
        local row = {}
        for key, value in pairs(record) do row[key] = value end
        row.mine = memberKey(row.sender) == memberKey(identity.name)
        row.evidence = "guild-member-reported"
        rows[index] = row
    end
    return rows
end

local function publish(record)
    local prefs = K.Storage.GetPreferences()
    local identity = K.Native.PlayerIdentity()
    if record.context ~= "WORLD" or not prefs or prefs.shareDeathAlerts ~= true
        or not K.Storage.GetGuildScope() or not identity.name or not identity.faction then return false end
    local fields = { id = record.id, member = identity.name, faction = identity.faction,
        at = tostring(record.observedAt or 0) }
    local saved = { id = record.id, event = record.id, sender = identity.name,
        member = identity.name, faction = identity.faction, kind = "death", context = "WORLD",
        observedAt = record.observedAt, evidence = "guild-member-reported" }
    if K.Storage.AppendWorldDeath(saved) then K.Emit("DEATH_BOARD_CHANGED") end
    local sent = K.Transport.Send("WORLD_DEATH", fields)
    return sent == true
end

local function receive(sender, fields)
    local identity = K.Native.PlayerIdentity()
    local member, eventId = clean(fields.member, 64), clean(fields.id, 96)
    local at, now = tonumber(fields.at), K.Native.EpochTime()
    if not (member and eventId and memberKey(member) == memberKey(sender)
        and fields.faction == identity.faction and at and at == math.floor(at)
        and now and at > 0 and at <= now + 300 and at >= now - 315360000) then return false end
    local row = { id = eventId, event = eventId, sender = member, member = member,
        faction = fields.faction, kind = "death", context = "WORLD", observedAt = at,
        evidence = "guild-member-reported" }
    if K.Storage.AppendWorldDeath(row) then K.Emit("DEATH_BOARD_CHANGED"); return true end
    return false
end

function D.ReceivePacket(sender, fields) return receive(sender, fields) end

K.On("COMBAT_DEATH", publish)
K.On("PACKET", function(kind, sender, fields)
    if kind == "WORLD_DEATH" then receive(sender, fields) end
end)

return D
