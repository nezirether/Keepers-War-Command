-- Local officer intent only. Guild packets are never sent to another guild.
local _, ns = ...
local K = ns.Engine
local A = {}
K.Allied = A

local MAX_INTENTS, MAX_DURATION = 40, 30 * 86400
local scopes = { calls = true, sightings = true, operations = true }

local function targetKey(guild)
    if not K.Native.IsReadable(guild) or type(guild) ~= "string" or #guild > 64 then return nil end
    guild = guild:match("^%s*(.-)%s*$")
    if guild == "" or guild:find("[%c|]") then return nil end
    return string.lower(guild), guild
end

local function officerStore()
    local player, data = K.Native.PlayerIdentity(), K.Storage.GetGuildData(false)
    if not data or not player.name or not K.Native.IsOfficer(player.name)
        or (player.faction ~= "Horde" and player.faction ~= "Alliance") then
        return nil, "verified guild officer and local faction required"
    end
    if data.alliedIntents == nil then data.alliedIntents = {} end
    if type(data.alliedIntents) ~= "table" then return nil, "allied intent storage is unavailable" end
    return data.alliedIntents, player
end

function A.ApproveIntent(guild, scope, duration)
    local key, label = targetKey(guild)
    local now = K.Native.EpochTime()
    if not key or not scopes[scope] or not now or type(duration) ~= "number"
        or duration < 3600 or duration > MAX_DURATION or duration ~= math.floor(duration) then
        return false, "guild, one supported scope, and a one-hour to 30-day duration are required"
    end
    local store, player = officerStore()
    if not store then return false, player end
    if key == targetKey(player.guild) then return false, "destination must be a different guild" end
    local count = 0
    key = key .. "|" .. scope
    for _ in pairs(store) do count = count + 1 end
    if store[key] == nil and count >= MAX_INTENTS then return false, "allied intent store is full" end
    store[key] = { guild = label, scope = scope, faction = player.faction, approvedBy = player.name,
        approvedAt = now, expiresAt = now + duration }
    K.Emit("ALLIED_INTENT_CHANGED", key)
    return true, "local approval only; cross-guild transport unavailable"
end

function A.RevokeIntent(guild, scope)
    local key = targetKey(guild)
    local now = K.Native.EpochTime()
    if not key or not scopes[scope] or not now then return false, "guild, scope, and server time required" end
    local store, reason = officerStore()
    if not store then return false, reason end
    key = key .. "|" .. scope
    local intent = store[key]
    if type(intent) ~= "table" or intent.revokedAt then return false, "active local approval not found" end
    intent.revokedAt = now
    K.Emit("ALLIED_INTENT_CHANGED", key)
    return true
end

function A.Snapshot()
    local data, now = K.Storage.GetGuildData(false), K.Native.EpochTime()
    local result = { version = 1, status = "transport-unavailable", intents = {},
        reason = "Remote officer identity and scoped cross-guild transport are unverified." }
    if not data or type(data.alliedIntents) ~= "table" then return result end
    for key, intent in pairs(data.alliedIntents) do
        if type(intent) == "table" and type(intent.expiresAt) == "number" then
            result.intents[#result.intents + 1] = { id = key, guild = intent.guild, scope = intent.scope,
                faction = intent.faction, approvedBy = intent.approvedBy, approvedAt = intent.approvedAt,
                expiresAt = intent.expiresAt, revokedAt = intent.revokedAt,
                status = intent.revokedAt and "revoked" or (not now and "unavailable")
                    or (now >= intent.expiresAt and "expired") or "pending-remote-approval" }
        end
    end
    table.sort(result.intents, function(a, b) return a.id < b.id end)
    return result
end
