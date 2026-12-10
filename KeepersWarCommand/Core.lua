-- Keepers War Command, clean-slate runtime foundation.
-- This addon intentionally owns a new SavedVariables root and wire protocol.
local _, ns = ...
if type(ns) ~= "table" then ns = {} end
local K = {}
ns.Engine = K
K.version = "0.0.2-dev"
K.protocol = 1
K.state = { ready = false, readOnly = false, worldReady = false, inCombat = nil, events = {}, diagnostics = {} }
K.handlers = {}

function K.On(name, callback)
    if type(name) ~= "string" or type(callback) ~= "function" then return false end
    local list = K.handlers[name]
    if not list then list = {}; K.handlers[name] = list end
    list[#list + 1] = callback
    return true
end

function K.Emit(name, ...)
    local list = K.handlers[name]
    if not list then return end
    for i = 1, #list do
        local ok, err = pcall(list[i], ...)
        if not ok then
            K.state.diagnostics[#K.state.diagnostics + 1] = tostring(err)
            while #K.state.diagnostics > 50 do table.remove(K.state.diagnostics, 1) end
        end
    end
end

local function report(message)
    if DEFAULT_CHAT_FRAME and type(DEFAULT_CHAT_FRAME.AddMessage) == "function" then
        DEFAULT_CHAT_FRAME:AddMessage("KWC: " .. tostring(message))
    end
end

local function command(message)
    if not K.state.ready then report("The War Room is still initializing."); return end
    message = tostring(message or "")
    local action, rest = message:match("^%s*(%S*)%s*(.-)%s*$")
    action = string.lower(action or "")
    if action == "" or action == "home" then
        K.Emit("OPEN_HOME")
    elseif action == "emergency" or action == "call" then
        local call, err
        if K.Response then call, err = K.Response.CreateCall(rest ~= "" and rest or "Guild assistance requested") end
        if call and err then report("Call saved locally; guild send failed: " .. err)
        elseif call and call.syncState == "queued" then report("Emergency call queued for guild delivery: " .. call.id)
        elseif call then report("Emergency call opened: " .. call.id)
        else report(err or "Could not open an emergency call.") end
    elseif action == "accept" then
        local id = rest:match("^(%S+)")
        local ok, err = id and K.Response.AcceptCall(id)
        report(ok and "You are marked en route." or (err or "Call not found."))
    elseif action == "status" then
        local id, status = rest:match("^(%S+)%s+(%S+)")
        local ok, err = id and status and K.Response.SetResponderStatus(id, string.upper(status))
        report(ok and "Response status updated." or (err or "Use /kwc status <call-id> <EN_ROUTE|ON_SCENE|ENGAGED|SAFE|WITHDRAWN>."))
    elseif action == "close" then
        local id, outcome = rest:match("^(%S+)%s+(%S+)")
        local ok, err = id and outcome and K.Response.CloseCall(id, string.upper(outcome))
        report(ok and "Call closed with the supplied outcome." or (err or "Use /kwc close <call-id> <RESOLVED|ESCAPED|NO_CONTACT|CANCELLED>."))
    elseif action == "share-location" then
        local value = string.lower(rest)
        if value ~= "on" and value ~= "off" then report("Use /kwc share-location on|off."); return end
        local ok = K.Storage.SetPreference("shareOwnLocation", value == "on")
        report(ok and ("Guild location sharing " .. (value == "on" and "enabled." or "disabled.")) or "Preference unavailable.")
    elseif action == "share-deaths" then
        local value = string.lower(rest)
        if value ~= "on" and value ~= "off" then report("Use /kwc share-deaths on|off."); return end
        local ok = K.Storage.SetPreference("shareDeathAlerts", value == "on")
        report(ok and ("Guild death alerts " .. (value == "on" and "enabled." or "disabled.")) or "Preference unavailable.")
    elseif action == "share-enemy-sightings" then
        local value = string.lower(rest)
        if value ~= "on" and value ~= "off" then report("Use /kwc share-enemy-sightings on|off."); return end
        local ok = K.Storage.SetPreference("shareEnemySightings", value == "on")
        report(ok and ("Guild enemy sightings " .. (value == "on" and "enabled." or "disabled. Always requires own-location consent too.")) or "Preference unavailable.")
    elseif action == "streamer" then
        local value = string.lower(rest)
        if value ~= "on" and value ~= "off" then report("Use /kwc streamer on|off."); return end
        local ok = K.Storage.SetPreference("streamerMode", value == "on")
        report(ok and ("Streamer privacy " .. (value == "on" and "enabled." or "disabled.")) or "Preference unavailable.")
    elseif action == "quiet" then
        local value = string.lower(rest)
        if value ~= "on" and value ~= "off" then report("Use /kwc quiet on|off."); return end
        local ok = K.Storage.SetPreference("quietMode", value == "on")
        report(ok and ("Quiet mode " .. (value == "on" and "enabled." or "disabled.")) or "Preference unavailable.")
    elseif action == "bounty" then
        local operation, args = rest:match("^(%S+)%s*(.-)%s*$")
        operation = string.lower(operation or "")
        local ok, detail, bounty
        if operation == "post" then
            local target, copper = args:match("^(.-)%s+(%d+)$")
            bounty, detail = K.Bounties.Create(target, tonumber(copper))
            ok = bounty ~= nil
        elseif operation == "pledge" then
            local id, copper = args:match("^(%S+)%s+(%d+)$")
            ok, detail = K.Bounties.Pledge(id, tonumber(copper))
        elseif operation == "claim" then
            ok, detail = K.Bounties.Claim(args:match("^(%S+)"))
        elseif operation == "payout" then
            local id, claim, copper = args:match("^(%S+)%s+(%S+)%s+(%d+)$")
            ok, detail = K.Bounties.ReportPayout(id, claim, tonumber(copper))
        elseif operation == "received" or operation == "dispute" then
            local id, claim = args:match("^(%S+)%s+(%S+)$")
            if operation == "received" then ok, detail = K.Bounties.AcknowledgeReceipt(id, claim)
            else ok, detail = K.Bounties.DisputePayout(id, claim) end
        elseif operation == "close" then
            local id, state = args:match("^(%S+)%s+(%S+)$")
            ok, detail = K.Bounties.Close(id, string.upper(state or ""))
        else
            report("Use /kwc bounty post <target> <reward-copper>, pledge <id> <copper>, claim <id>, payout <id> <claim-id> <copper>, received|dispute <id> <claim-id>, or close <id> CLOSED|CANCELLED.")
            return
        end
        if ok then report(detail or (bounty and "Bounty posted to guild." or "Bounty ledger updated."))
        else report(detail or "Bounty action could not be completed.") end
    elseif action == "cta" then
        if not K.Operations then report("Calls to Arms are unavailable."); return end
        local operation, args = rest:match("^(%S+)%s*(.-)%s*$")
        operation = string.lower(operation or "")
        local ok, detail, cta
        if operation == "schedule" then
            local startAt, duration, zone, title = args:match("^(%d+)%s+(%d+)%s+([^|]+)|(.+)$")
            cta, detail = K.Operations.Schedule(title, zone, tonumber(startAt), tonumber(duration))
            ok = cta ~= nil
        elseif operation == "respond" then
            local id, status = args:match("^(%S+)%s+(%S+)$")
            ok, detail = K.Operations.Respond(id, status)
        elseif operation == "start" then
            ok, detail = K.Operations.Start(args:match("^(%S+)"))
        elseif operation == "complete" then
            local id, result, summary = args:match("^(%S+)%s+(%S+)%s*(.-)%s*$")
            ok, detail = K.Operations.Complete(id, result, summary)
        elseif operation == "list" then
            local rows = K.Operations.Snapshot(10)
            report(#rows == 0 and "No scheduled Calls to Arms." or ("Calls to Arms: " .. #rows .. " stored operation(s)."))
            for _, row in ipairs(rows) do report(row.id .. " " .. row.status .. " " .. row.title .. " — " .. row.zone) end
            return
        else
            report("Use /kwc cta schedule <start-epoch> <duration-seconds> <zone>|<title>, respond <id> <JOINED|MAYBE|DECLINED>, start <id>, complete <id> <COMPLETED|NO_CONTACT|CANCELLED> [summary], or list.")
            return
        end
        report(ok and (detail or (cta and "Call to Arms scheduled." or "Call to Arms updated."))
            or (detail or "Call to Arms action failed."))
    elseif action == "recruit" then
        if not K.Recruitment then report("Recruitment safeguards are unavailable."); return end
        local operation, target = rest:match("^(%S+)%s*(.-)%s*$")
        operation, target = string.lower(operation or ""), target ~= "" and target or nil
        if operation == "check" then
            local allowed, detail, readyAt = K.Recruitment.CanContact(target)
            report(allowed and "No DNC or recent-contact block is recorded. Contact is still manual."
                or (detail .. (readyAt and ("; available at " .. tostring(readyAt) .. " server time.") or ".")))
        elseif operation == "contact" then
            local ok, detail = K.Recruitment.RecordContact(target)
            report(ok and (detail or "Guild contact cooldown recorded.") or detail or "Contact could not be recorded.")
        elseif operation == "dnc-add" then
            local ok, detail = K.Recruitment.AddDNC(target)
            report(ok and (detail or "Permanent guild DNC protection added.") or detail or "DNC entry could not be added.")
        elseif operation == "dnc-remove" then
            local ok, detail = K.Recruitment.RemoveDNC(target)
            report(ok and (detail or "Guild DNC entry removed by leader.") or detail or "DNC entry could not be removed.")
        elseif operation == "list" then
            local snapshot = K.Recruitment.Snapshot()
            report("Recruitment records: " .. #snapshot.contacts .. " recent contacts, " .. #snapshot.dnc .. " active DNC entries.")
        else
            report("Use /kwc recruit check|contact|dnc-add|dnc-remove <candidate>, or list.")
        end
    elseif action == "help" then
        report("/kwc home, emergency [reason], accept <id>, status <id> <status>, close <id> <outcome>, cta <schedule|respond|start|complete|list>, recruit <check|contact|dnc-add|dnc-remove|list>, bounty <post|pledge|claim|payout|received|dispute|close>, share-location on|off, share-deaths on|off, share-enemy-sightings on|off, streamer on|off, quiet on|off")
    else
        report("Unknown command. Use /kwc help.")
    end
end

SLASH_KWCNEXT1 = "/kwc"
SLASH_KWCNEXT2 = "/kt"
SlashCmdList = SlashCmdList or {}
SlashCmdList.KWCNEXT = command

local events = {
    "PLAYER_LOGIN", "PLAYER_LOGOUT", "PLAYER_ENTERING_WORLD",
    "PLAYER_DEAD", "PLAYER_ALIVE", "PLAYER_UNGHOST",
    "CHAT_MSG_COMBAT_HONOR_GAIN", "CHAT_MSG_ADDON", "GUILD_ROSTER_UPDATE",
    "ZONE_CHANGED", "ZONE_CHANGED_INDOORS", "ZONE_CHANGED_NEW_AREA",
    "PLAYER_TARGET_CHANGED", "UPDATE_MOUSEOVER_UNIT", "NAME_PLATE_UNIT_ADDED", "PLAYER_LEAVING_WORLD",
    "PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED"
}

local frame = CreateFrame("Frame")
for i = 1, #events do
    local event = events[i]
    local ok = pcall(frame.RegisterEvent, frame, event)
    if ok then K.state.events[event] = true end
end

frame:SetScript("OnEvent", function(_, event, ...)
    if event == "PLAYER_LOGIN" then
        if K.Storage then K.Storage.Initialize() end
        if K.Native then K.Native.RefreshIdentity() end
        K.state.ready = K.Storage and K.Storage.IsReady() or false
        K.Emit("READY", K.state.ready)
        if K.Native and K.Native.RequestGuildRoster then K.Native.RequestGuildRoster() end
        if K.Transport then K.Transport.Initialize() end
    elseif event == "GUILD_ROSTER_UPDATE" then
        if K.Native then
            -- Roster updates also arrive when guild membership changes. Refresh
            -- identity first so persistence and transport switch partitions
            -- before handling the new roster.
            K.Native.RefreshIdentity()
            K.Native.RefreshGuildRoster()
        end
        if K.Transport then K.Transport.RequestState() end
    elseif event == "PLAYER_ENTERING_WORLD" or event == "ZONE_CHANGED" or event == "ZONE_CHANGED_INDOORS" or event == "ZONE_CHANGED_NEW_AREA" then
        if K.Native then K.Native.RefreshIdentity() end
        if event == "PLAYER_ENTERING_WORLD" then K.state.worldReady = true end
        K.Emit("CONTEXT_CHANGED", event)
    elseif event == "PLAYER_REGEN_DISABLED" then
        K.state.inCombat = true
    elseif event == "PLAYER_REGEN_ENABLED" then
        K.state.inCombat = false
    elseif event == "PLAYER_LEAVING_WORLD" or event == "PLAYER_LOGOUT" then
        K.state.worldReady = false
        if event == "PLAYER_LOGOUT" then K.Emit("LOGOUT") end
    end
    K.Emit("NATIVE_EVENT", event, ...)
end)

K.Frame = frame
