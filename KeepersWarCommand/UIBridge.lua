-- Maps the stable engine API to Claude's presentation contract. The UI only
-- receives snapshots and named actions; it never reads persistence directly.
local _, ns = ...
if type(ns) ~= "table" then ns = {} end
local K = ns.Engine
local B = {}
ns.EngineBridge = B

local function responderStatus(status)
    if status == "EN_ROUTE" or status == "ON_SCENE" or status == "ENGAGED" then return "coming" end
    if status == "MAYBE" then return "maybe" end
    if status == "WITHDRAWN" then return "busy" end
    return nil
end

local function isMine(call)
    local identity = K.Native.PlayerIdentity()
    return identity.name and call.openedBy
        and string.lower(identity.name) == string.lower(call.openedBy) or false
end

local settingsKeys = {
    shareOwnLocation = true, shareDeathAlerts = true, shareEnemySightings = true,
    streamerMode = true, quietMode = true, urgentSound = true,
    deferNonUrgentDuringCombat = true, allKillsAlerts = true, honorableKillsOnly = true
}

local function settingsSnapshot()
    local preferences, result = K.Storage.GetPreferences() or {}, {}
    for name in pairs(settingsKeys) do result[name] = preferences[name] == true end
    return result
end

local function actionFields(value, minimum, maximum)
    if type(value) ~= "string" or #value > 512 then return nil end
    local fields, startAt = {}, 1
    while true do
        local separator = value:find("|", startAt, true)
        if not separator then fields[#fields + 1] = value:sub(startAt); break end
        fields[#fields + 1] = value:sub(startAt, separator - 1)
        startAt = separator + 1
    end
    if #fields < minimum or #fields > maximum then return nil end
    return fields
end

local function boundedInteger(value, default, minimum, maximum)
    value = tonumber(value)
    if not value or value ~= value or value == math.huge or value == -math.huge then return default end
    return math.max(minimum, math.min(math.floor(value), maximum))
end

function B.CallSnapshot(call)
    local now = K.Native.EpochTime()
    local identity = K.Native.PlayerIdentity()
    local responders, coming, ownStatus = call.responders or {}, 0, nil
    local total = 0
    for key, responder in pairs(responders) do
        total = total + 1
        if responder.status == "EN_ROUTE" or responder.status == "ON_SCENE" or responder.status == "ENGAGED" then
            coming = coming + 1
        end
        if identity.name and key == K.Native.NormalizeName(identity.name) then ownStatus = responderStatus(responder.status) end
    end
    local expiresIn = call.expiresAt and now and math.max(0, call.expiresAt - now) or nil
    local age = call.createdAt and now and math.max(0, now - call.createdAt) or nil
    local coords
    if type(call.x) == "number" and type(call.y) == "number" then
        coords = string.format("%.1f, %.1f", call.x / 100, call.y / 100)
    end
    local key = K.Native.NormalizeName(identity.name)
    local currentResponder = key and responders[key]
    local canAccept = (call.state == "OPEN" or call.state == "ACTIVE")
        and not isMine(call) and (not currentResponder or currentResponder.status == "WITHDRAWN" or currentResponder.status == "MAYBE")
    local status = call.state == "CLOSED" and "resolved"
        or expiresIn == 0 and "expired"
        or call.state == "ACTIVE" and "responding" or "open"
    local title = call.reason or "Guild assistance requested"
    if call.state == "CLOSED" and call.outcome then title = title .. " — " .. call.outcome end
    return {
        id = call.id,
        kind = call.kind == "death" and "death" or call.kind == "sighting" and "sighting" or "backup",
        title = title,
        zone = call.zone,
        coords = coords,
        age = age,
        expiresIn = expiresIn,
        urgent = call.urgent == true,
        mine = isMine(call),
        status = status,
        evidence = (call.evidence == "player-confirmed" or call.outcomeEvidence == "player-confirmed"
            or call.outcomeEvidence == "guild-player-confirmed") and "confirmed"
            or call.evidence == "observed" and "observed" or "reported",
        enemyCount = nil,
        responders = { coming = coming, total = total },
        myStatus = ownStatus,
        canAccept = canAccept,
        canLocate = call.locationConsent == true and call.zone ~= nil,
        author = call.openedBy,
        names = nil
    }
end

function B.Snapshot(options)
    options = type(options) == "table" and options or {}
    local enemyQuery = type(options.enemyQuery) == "string" and options.enemyQuery or ""
    local enemyPage = K.EnemyIntel and K.EnemyIntel.Snapshot(enemyQuery, {
        watchlisted = options.watchlisted == true, limit = options.limit, offset = options.offset })
    local rankPeriod = options.rankPeriod
    if rankPeriod ~= "weekly" and rankPeriod ~= "lifetime" and rankPeriod ~= "alltime" and rankPeriod ~= "battleground" then
        rankPeriod = "weekly"
    end
    local rankLimit = boundedInteger(options.rankLimit, 25, 1, 100)
    local rankOffset = boundedInteger(options.rankOffset, 0, 0, 500)
    local rankFaction
    if options.rankFaction == "Horde" or options.rankFaction == "Alliance" then rankFaction = options.rankFaction end
    local rankRows, rankTotal = K.Rankings.Leaderboard(rankPeriod, rankLimit, rankFaction, rankOffset)
    local bountyView = options.bountyView
    if bountyView ~= "mine" and bountyView ~= "history" and bountyView ~= "all" then bountyView = "active" end
    local bountyLimit = boundedInteger(options.bountyLimit, 25, 1, 100)
    local bountyOffset = boundedInteger(options.bountyOffset, 0, 0, 200)
    local bountyQuery = type(options.bountyQuery) == "string"
        and options.bountyQuery:gsub("[%c|]", " "):sub(1, 64) or ""
    local bountyStatus = type(options.bountyStatus) == "string" and string.upper(options.bountyStatus) or nil
    local bountyStatuses = { ACTIVE = true, CLAIM_REPORTED = true, CLOSED = true, CANCELLED = true, EXPIRED = true }
    if bountyStatus and not bountyStatuses[bountyStatus] then bountyStatus = nil end
    local bountyRows, bountyTotal = {}, 0
    if K.Bounties then
        bountyRows, bountyTotal = K.Bounties.Snapshot(bountyLimit, { view = bountyView,
            query = bountyQuery, status = bountyStatus,
            mineOnly = options.bountyMineOnly == true, offset = bountyOffset })
    end
    local recruitmentLimit = boundedInteger(options.recruitmentLimit, 100, 1, 100)
    local contactOffset = boundedInteger(options.contactOffset, 0, 0, 1000)
    local dncOffset = boundedInteger(options.dncOffset, 0, 0, 1000)
    local recruitment = K.Recruitment and K.Recruitment.Snapshot({ limit = recruitmentLimit,
        contactOffset = contactOffset, dncOffset = dncOffset })
        or { cooldownSeconds = 259200, contacts = {}, dnc = {} }
    local active = K.Response.ListRecentCalls(25)
    local calls = {}
    for index = 1, math.min(#active, 25) do calls[#calls + 1] = B.CallSnapshot(active[index]) end
    return {
        ready = K.state.ready and K.Storage.IsReady(),
        preview = false,
        note = K.state.readOnly and "Saved data is read-only." or nil,
        settings = settingsSnapshot(),
        enemies = enemyPage or { query = enemyQuery, offset = 0, limit = 25, total = 0, hasMore = false, enemies = {} },
        calls = calls,
        personalCombat = K.Combat.GetRecent(30),
        combatStats = K.Combat.Statistics(),
        bounties = bountyRows,
        bountyPage = { view = bountyView, query = bountyQuery,
            status = bountyStatus, limit = bountyLimit, offset = bountyOffset,
            total = bountyTotal, hasMore = bountyOffset + #bountyRows < bountyTotal, rows = bountyRows },
        deathBoard = K.DeathBoard and K.DeathBoard.List(25) or {},
        guildAddonPeers = K.Transport and K.Transport.GuildPeers(100) or {},
        guild = K.Transport and K.Transport.GuildSnapshot(100) or { members = {}, count = 0, evidence = "unavailable" },
        operations = K.Operations and K.Operations.Snapshot(25) or {},
        recruitment = recruitment,
        allied = K.Allied and K.Allied.Snapshot() or { version = 1, status = "unavailable", intents = {} },
        tactical = K.TacticalMap and K.TacticalMap.Snapshot() or { mode = "receive-only", callPins = {}, sightings = {} },
        rank = K.Rankings and K.Rankings.Snapshot() or { available = false, reason = "World PvP rankings are not available yet." },
        rankings = { period = rankPeriod, faction = rankFaction, limit = rankLimit,
            offset = rankOffset, total = rankTotal, hasMore = rankOffset + #rankRows < rankTotal, rows = rankRows }
    }
end

local function locate(call)
    if not call or call.locationConsent ~= true or not call.zone then return false, "No location was shared for this call." end
    local label = "KWC shared location: " .. call.zone
    if type(call.x) == "number" and type(call.y) == "number" then
        label = label .. string.format(" (%.1f, %.1f)", call.x / 100, call.y / 100)
    end
    if DEFAULT_CHAT_FRAME and type(DEFAULT_CHAT_FRAME.AddMessage) == "function" then
        DEFAULT_CHAT_FRAME:AddMessage(label)
        return true
    end
    return false, "The chat frame is unavailable to show the shared location."
end

function B.Act(action, id)
    if type(action) ~= "string" then return false, "Unknown action." end
    if action == "set-preference" then
        if type(id) ~= "string" then return false, "Use a named preference with on or off." end
        local name, value = id:match("^([%a][%w]*)=(%a+)$")
        if not name or not settingsKeys[name] then return false, "Unknown preference." end
        if value ~= "on" and value ~= "off" then return false, "Preference value must be on or off." end
        local ok = K.Storage.SetPreference(name, value == "on")
        return ok, ok and nil or "Preference is unavailable."
    elseif action == "watch-enemy" then
        return K.EnemyIntel.AddWatch(id)
    elseif action == "unwatch-enemy" then
        return K.EnemyIntel.RemoveWatch(id), "Player is not on your watchlist."
    elseif action == "set-enemy-note" then
        if type(id) ~= "string" then return false, "Use player name|private note." end
        local name, note = id:match("^([^|]+)|(.+)$")
        if not name or not note then return false, "Use player name|private note." end
        return K.EnemyIntel.SetPrivateNote(name, note)
    elseif action == "clear-enemy-note" then
        return K.EnemyIntel.ClearPrivateNote(id)
    elseif action == "post-bounty" then
        local values = actionFields(id, 2, 3)
        if not values then return false, "Use target|reward-copper|duration-seconds." end
        local bounty, reason = K.Bounties.Create(values[1], tonumber(values[2]), tonumber(values[3]))
        return bounty ~= nil, reason
    elseif action == "pledge-bounty" then
        local values = actionFields(id, 2, 2)
        if not values then return false, "Use bounty-id|copper (zero withdraws)." end
        return K.Bounties.Pledge(values[1], tonumber(values[2]))
    elseif action == "payout-bounty" then
        local values = actionFields(id, 3, 3)
        if not values then return false, "Use bounty-id|claim-id|copper." end
        return K.Bounties.ReportPayout(values[1], values[2], tonumber(values[3]))
    elseif action == "receipt-bounty" or action == "dispute-bounty" then
        local values = actionFields(id, 2, 2)
        if not values then return false, "Use bounty-id|claim-id." end
        if action == "receipt-bounty" then return K.Bounties.AcknowledgeReceipt(values[1], values[2]) end
        return K.Bounties.DisputePayout(values[1], values[2])
    elseif action == "close-bounty" then
        local values = actionFields(id, 2, 2)
        if not values then return false, "Use bounty-id|CLOSED or CANCELLED." end
        return K.Bounties.Close(values[1], string.upper(values[2]))
    elseif action == "schedule-operation" then
        local values = actionFields(id, 4, 5)
        if not values then return false, "Use title|zone|start-epoch|duration-seconds|kind." end
        local operation, reason = K.Operations.Schedule(values[1], values[2], tonumber(values[3]),
            tonumber(values[4]), values[5])
        return operation ~= nil, reason
    elseif action == "respond-operation" then
        local values = actionFields(id, 2, 2)
        if not values then return false, "Use operation-id|JOINED, MAYBE, or DECLINED." end
        return K.Operations.Respond(values[1], values[2])
    elseif action == "recover-operation-responses" then
        return K.Operations.RequestResponses(id)
    elseif action == "start-operation" then
        return K.Operations.Start(id)
    elseif action == "complete-operation" then
        local values = actionFields(id, 2, 3)
        if not values then return false, "Use operation-id|result|summary." end
        return K.Operations.Complete(values[1], values[2], values[3])
    elseif action == "allied-approve-intent" then
        local values = actionFields(id, 3, 3)
        if not values or not K.Allied then return false, "Use guild|scope|duration-seconds." end
        return K.Allied.ApproveIntent(values[1], values[2], tonumber(values[3]))
    elseif action == "allied-revoke-intent" then
        local values = actionFields(id, 2, 2)
        if not values or not K.Allied then return false, "Use guild|scope." end
        return K.Allied.RevokeIntent(values[1], values[2])
    elseif action == "recruit-contact" then
        return K.Recruitment.RecordContact(id)
    elseif action == "recruit-dnc-add" then
        return K.Recruitment.AddDNC(id)
    elseif action == "recruit-dnc-remove" then
        return K.Recruitment.RemoveDNC(id)
    elseif action == "backup" then
        local call, err = K.Response.CreateCall("Guild assistance requested")
        if not call then return false, err end
        if call.syncState == "local" then return false, "Call saved locally; guild delivery is unavailable." end
        return true
    elseif action == "accept" then
        return K.Response.AcceptCall(id)
    elseif action == "maybe" then
        return K.Response.SetResponderStatus(id, "MAYBE")
    elseif action == "busy" then
        return K.Response.SetResponderStatus(id, "WITHDRAWN")
    elseif action == "claim-bounty" then
        if not K.Bounties then return false, "Bounty ledger is unavailable." end
        local ok, err = K.Bounties.Claim(id)
        return ok == true, ok and nil or err
    elseif action == "locate" then
        return locate(K.Response.GetCall(id))
    elseif action == "resolve" then
        return K.Response.CloseCall(id, "RESOLVED")
    elseif action == "dismiss" then
        if ns.Alert and ns.Alert.Hide then ns.Alert.Hide(); return true end
        return false, "No alert is open."
    elseif action == "mute" then
        local ok = K.Storage.SetPreference("quietMode", true)
        if ok and ns.Alert then ns.Alert.muted = true end
        return ok, ok and nil or "Quiet mode is unavailable."
    end
    return false, "Unknown action."
end

function B.Redact(value, kind)
    if type(value) ~= "string" then return "" end
    local preferences = K.Storage.GetPreferences()
    if not preferences or preferences.streamerMode ~= true then return value end
    return kind == "location" and "Hidden location" or "Hidden player"
end

function B.Install()
    local presenter = ns.Presenter
    if not presenter or type(presenter.SetSource) ~= "function" then
        K.state.diagnostics[#K.state.diagnostics + 1] = "UI presenter is unavailable; engine remains usable without presentation."
        return false
    end
    presenter.SetSource({ Snapshot = B.Snapshot, Act = B.Act, Redact = B.Redact })
    local preferences = K.Storage.GetPreferences() or {}
    if ns.Alert then ns.Alert.muted = preferences.quietMode == true end
    if ns.UICommands then
        -- UI commands keep ownership of the visual home/preview verbs.
        ns.UICommands.engineReady = true
    end
    if ns.UI and ns.UI.Refresh then ns.UI.Refresh() end
    return true
end

K.On("READY", B.Install)
local function showUrgent(call)
    local preferences = K.Storage.GetPreferences() or {}
    if not K.state.worldReady or K.Native.Context() ~= "WORLD"
        or preferences.quietMode == true or not call or call.urgent ~= true
        or not ns.UI or type(ns.UI.Notify) ~= "function" then return false end
    local shown = ns.UI.Notify(B.CallSnapshot(call)) == true
    if shown and preferences.urgentSound == true and K.Native.PlayUrgentSound then
        K.Native.PlayUrgentSound()
    end
    return shown
end

K.On("CALL_CHANGED", function(call, reason)
    if ns.UI and ns.UI.Refresh then ns.UI.Refresh() end
    if reason == "remote-create" and call and call.urgent then showUrgent(call) end
end)

-- Personal combat notices use the ordinary chat frame: they never create a popup,
-- steal focus, or replace the urgent-call alert. Only persisted observations reach
-- this listener, so unknown killers and unobserved non-honor kills stay unknown.
local seenNoticeIds, seenNoticeOrder = {}, {}
local MAX_SEEN_NOTICES, MAX_DEFERRED_EVENTS = 128, 100
local deferred = { kills = 0, deaths = 0 }

local function rememberNotice(record)
    if type(record) ~= "table" or (record.kind ~= "kill" and record.kind ~= "death")
        or type(record.id) ~= "string" or record.id == "" then return false end
    local key = record.kind .. ":" .. record.id
    if seenNoticeIds[key] then return false end
    seenNoticeIds[key] = true
    seenNoticeOrder[#seenNoticeOrder + 1] = key
    if #seenNoticeOrder > MAX_SEEN_NOTICES then
        local old = table.remove(seenNoticeOrder, 1)
        seenNoticeIds[old] = nil
    end
    return true
end

local function addNotice(message)
    if DEFAULT_CHAT_FRAME and type(DEFAULT_CHAT_FRAME.AddMessage) == "function" then
        DEFAULT_CHAT_FRAME:AddMessage("KWC: " .. message)
        return true
    end
    return false
end

local function canNotify()
    local prefs = K.Storage.GetPreferences() or {}
    return K.state.ready and K.state.worldReady and K.Native.Context() == "WORLD"
        and prefs.quietMode ~= true, prefs
end

local function deliverDigest()
    local ok, prefs = canNotify()
    if not ok then deferred.kills, deferred.deaths = 0, 0; return false end
    if deferred.kills == 0 and deferred.deaths == 0 then return false end
    local combat = K.state.inCombat
    if combat == nil and K.Native.InCombat then combat = K.Native.InCombat() end
    if prefs.deferNonUrgentDuringCombat == true and combat ~= false then return false end
    local message = "After combat: " .. tostring(deferred.kills) .. " World PvP kill(s), "
        .. tostring(deferred.deaths) .. " World PvP death(s) recorded; see You > Recent Combat."
    deferred.kills, deferred.deaths = 0, 0
    return addNotice(message)
end

local function queueOrDeliver(record)
    if not rememberNotice(record) then return false end
    local allowed, prefs = canNotify()
    if not allowed then return false end
    if record.kind == "kill" then
        if prefs.honorableKillsOnly == true and record.honorObserved ~= true then return false end
        if prefs.allKillsAlerts ~= true and prefs.honorableKillsOnly ~= true then return false end
    elseif record.kind ~= "death" then
        return false
    end
    local combat = K.state.inCombat
    if combat == nil and K.Native.InCombat then combat = K.Native.InCombat() end
    if prefs.deferNonUrgentDuringCombat == true and combat ~= false then
        local count = deferred.kills + deferred.deaths
        if count < MAX_DEFERRED_EVENTS then
            if record.kind == "death" then deferred.deaths = deferred.deaths + 1
            else deferred.kills = deferred.kills + 1 end
        end
        return false
    end
    if deferred.kills > 0 or deferred.deaths > 0 then deliverDigest() end
    if record.kind == "kill" then
        local victim = type(record.opponent) == "string" and record.opponent or nil
        local label = victim and B.Redact(victim, "name") or "opponent unavailable"
        return addNotice((record.honorObserved and "World honorable kill recorded: "
            or "World PvP kill recorded: ") .. label .. ".")
    end
    if record.kind == "death" then
        local killer = type(record.opponent) == "string" and record.opponent or nil
        local label = killer and B.Redact(killer, "name") or "killer unavailable"
        return addNotice("World PvP death recorded; " .. label .. ".")
    end
    return false
end

K.On("COMBAT_KILL", function(record)
    if type(record) == "table" and record.context == "WORLD" then queueOrDeliver(record) end
end)
K.On("COMBAT_DEATH", function(record)
    if type(record) == "table" and record.context == "WORLD" then queueOrDeliver(record) end
end)
K.On("NATIVE_EVENT", function(event)
    if event == "PLAYER_REGEN_ENABLED" then deliverDigest()
    elseif event == "PLAYER_ENTERING_WORLD" then
        -- Pending digests are session-local and are discarded by a context change
        -- or if quiet mode is enabled before delivery.
        deliverDigest()
    elseif event == "PLAYER_ALIVE" or event == "PLAYER_UNGHOST" then
        if K.Native.Context() ~= "WORLD" then deferred.kills, deferred.deaths = 0, 0 end
    end
end)
K.On("BOUNTY_CHANGED", function()
    if ns.UI and ns.UI.Refresh then ns.UI.Refresh() end
end)
K.On("RANKINGS_CHANGED", function()
    if ns.UI and ns.UI.Refresh then ns.UI.Refresh() end
end)
K.On("DEATH_BOARD_CHANGED", function()
    if ns.UI and ns.UI.Refresh then ns.UI.Refresh() end
end)
K.On("PEER_VERSION_CHANGED", function()
    if ns.UI and ns.UI.Refresh then ns.UI.Refresh() end
end)
K.On("OPERATION_CHANGED", function()
    if ns.UI and ns.UI.Refresh then ns.UI.Refresh() end
end)
K.On("ALLIED_INTENT_CHANGED", function()
    if ns.UI and ns.UI.Refresh then ns.UI.Refresh() end
end)
K.On("RECRUITMENT_CHANGED", function()
    if ns.UI and ns.UI.Refresh then ns.UI.Refresh() end
end)
K.On("TACTICAL_DATA_CHANGED", function()
    if ns.UI and ns.UI.Refresh then ns.UI.Refresh() end
end)
K.On("ENEMY_CHANGED", function()
    if ns.UI and ns.UI.Refresh then ns.UI.Refresh() end
end)
K.On("WATCHLIST_CHANGED", function()
    if ns.UI and ns.UI.Refresh then ns.UI.Refresh() end
end)
K.On("COMBAT_KILL", function()
    if ns.UI and ns.UI.Refresh then ns.UI.Refresh() end
end)
K.On("COMBAT_DEATH", function()
    if ns.UI and ns.UI.Refresh then ns.UI.Refresh() end
end)
K.On("OPEN_HOME", function()
    if ns.UI and ns.UI.Toggle then ns.UI.Toggle() end
end)
K.On("PREFERENCES_CHANGED", function(name, value)
    if name == "quietMode" and ns.Alert then ns.Alert.muted = value == true end
    if ns.UI and ns.UI.Refresh then ns.UI.Refresh() end
end)

return B
