-- Slash commands and the keybinding entry points. All four aliases (/btwc /kt /kwc /wc) open
-- the same War Command window. Core.lua keeps every engine subcommand; this layer only adds the
-- interface verbs and hands anything else to the previous handler.
local _, ns = ...
local C = {}
ns.UICommands = C

C.aliases = { "/btwc", "/kt", "/kwc", "/wc" }
local KEY = "KWCNEXT"

local function trim(s) return (tostring(s or ""):match("^%s*(.-)%s*$")) end
local function say(text) if DEFAULT_CHAT_FRAME then DEFAULT_CHAT_FRAME:AddMessage("KWC: " .. tostring(text)) end end

-- Lists any alias that another registered command also claims (does not touch other addons).
function C.Collisions()
    local found = {}
    if type(SlashCmdList) ~= "table" then return found end
    local mine = {}
    for _, a in ipairs(C.aliases) do mine[a] = true end
    for key in pairs(SlashCmdList) do
        if key ~= KEY then
            local i = 1
            while true do
                local alias = _G["SLASH_" .. key .. i]
                if alias == nil then break end
                if type(alias) == "string" and mine[alias:lower()] then found[#found + 1] = { alias = alias:lower(), owner = key } end
                i = i + 1
            end
        end
    end
    return found
end

function C.Run(input)
    local cmd = trim(input):lower()
    if cmd == "" or cmd == "home" or cmd == "room" or cmd == "war" then ns.WarRoom.Toggle(); return true end
    if ns.WarRoom.tabs[cmd] then ns.WarRoom.Show(cmd); return true end
    if cmd == "preview" then
        if ns.Fixtures then ns.Fixtures.Enable(); ns.WarRoom.Show() end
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
        if not ok then say(why or "Backup is not available yet.") end
        return true
    end
    return false
end

local previous = SlashCmdList and SlashCmdList[KEY]
if SlashCmdList then
    SlashCmdList[KEY] = function(msg)
        if C.Run(msg) then return end
        if previous then previous(msg) end
    end
end
-- Register every alias on the one command. Core registers /kwc and /kt; the rest are added here.
for i, alias in ipairs(C.aliases) do _G["SLASH_" .. KEY .. i] = alias end

-- One-time, quiet-unless-needed notice if another addon claims one of our aliases.
local watcher = CreateFrame("Frame")
watcher:RegisterEvent("PLAYER_LOGIN")
watcher:SetScript("OnEvent", function()
    local clash = C.Collisions()
    for _, c in ipairs(clash) do say(c.alias .. " is also registered by " .. c.owner .. "; the other command may take precedence.") end
end)

-- Bound to the single player-initiated backup key (Bindings.xml).
function KWC_RequestBackup() C.Run("backup") end
BINDING_HEADER_KWC = "Keepers War Command"
BINDING_NAME_KWC_BACKUP = "Request Backup"
BINDING_NAME_KWC_TOGGLE = "Open War Command"
function KWC_ToggleWarRoom() ns.WarRoom.Toggle() end

-- Public entry points for the engine.
ns.UI = {
    Open = function() ns.WarRoom.Show() end,
    Toggle = function() ns.WarRoom.Toggle() end,
    Refresh = function() if ns.WarRoom.IsShown() then ns.WarRoom.Refresh() end end,
    Notify = function(call) return ns.Alert.Show(call) end,
}
