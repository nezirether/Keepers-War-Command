-- Slash commands and the keybinding entry point. Core.lua owns /kwc; this file only adds the
-- interface verbs (home, preview, backup) and passes everything else to the previous handler.
local _, ns = ...
local C = {}
ns.UICommands = C

local function trim(s) return (tostring(s or ""):match("^%s*(.-)%s*$")) end

function C.Run(input)
    local cmd = trim(input):lower()
    if cmd == "" or cmd == "home" or cmd == "room" or cmd == "war" then ns.WarRoom.Toggle(); return true end
    if cmd == "preview" then
        if ns.Fixtures then ns.Fixtures.Enable() ; ns.WarRoom.Show() end
        return true
    end
    if cmd == "preview off" then
        if ns.Fixtures then ns.Fixtures.Disable() end
        ns.WarRoom.Refresh(); return true
    end
    if cmd == "alert" or cmd == "preview alert" then
        if ns.Fixtures then ns.Alert.Show(ns.Fixtures.UrgentCall()) end
        return true
    end
    if cmd == "backup" then
        local ok, why = ns.Presenter.Act("backup")
        if not ok and DEFAULT_CHAT_FRAME then DEFAULT_CHAT_FRAME:AddMessage("KWC: " .. tostring(why or "Backup is not available yet.")) end
        return true
    end
    return false
end

local previous = SlashCmdList and SlashCmdList["KWCNEXT"]
if SlashCmdList then
    SlashCmdList["KWCNEXT"] = function(msg)
        if C.Run(msg) then return end
        if previous then previous(msg) end
    end
end
SLASH_KWCNEXT1 = SLASH_KWCNEXT1 or "/kwc"

-- Bound to the single player-initiated backup key (Bindings.xml).
function KWC_RequestBackup() C.Run("backup") end
BINDING_HEADER_KWC = "Keepers War Command"
BINDING_NAME_KWC_BACKUP = "Request Backup"
BINDING_NAME_KWC_TOGGLE = "Open War Room"
function KWC_ToggleWarRoom() ns.WarRoom.Toggle() end

-- Public entry points for the engine.
ns.UI = {
    Open = function() ns.WarRoom.Show() end,
    Toggle = function() ns.WarRoom.Toggle() end,
    Refresh = function() if ns.WarRoom.IsShown() then ns.WarRoom.Refresh() end end,
    Notify = function(call) return ns.Alert.Show(call) end,
}
