-- Optional Blood Trials companion navigation. Presentation only and fully independent:
-- no shared data, no dependency, no import. The only coupling is one versioned, optional
-- local capability that Blood Trials may publish (see docs/COMPANION_NAV.md):
--   _G.BloodTrialsNavigation = { apiVersion = 1, Open = function(from) -> true|false, reason, IsAvailable = function() -> true|false, reason, icon = "texture path" (optional) }
-- Absent, disabled, not loaded, wrong major version or refusing: the tab stays visible, greyed, explained.
local _, ns = ...
local N = {
    addon = "BloodTrials",          -- folder name probed with the native add-on APIs
    supportedMajor = 1,
    fallbackIcon = "Interface\\Icons\\INV_Misc_Bone_HumanSkull_01", -- native Blizzard icon
}
ns.Companion = N

local function addonApi()
    local api = _G.C_AddOns
    local info = api and api.GetAddOnInfo or _G.GetAddOnInfo
    local loaded = api and api.IsAddOnLoaded or _G.IsAddOnLoaded
    local enable = api and api.GetAddOnEnableState or _G.GetAddOnEnableState
    return info, loaded, enable
end

-- Returns { state, enabled, reason, icon } where state is one of:
-- ready | absent | disabled | notloaded | incompatible | unavailable
function N.Status()
    local out = { state = "absent", enabled = false, icon = N.fallbackIcon }
    local info, loaded, enable = addonApi()
    local nav = _G.BloodTrialsNavigation
    if type(info) == "function" then
        local ok, name, _, _, installable, reason = pcall(info, N.addon)
        if not ok or not name then
            out.reason = "Blood Trials is not installed."
            return out
        end
        if installable == false and reason == "MISSING" then
            out.reason = "Blood Trials is not installed."
            return out
        end
    end
    if type(enable) == "function" then
        local ok, state = pcall(enable, N.addon, UnitName and UnitName("player") or nil)
        if ok and state == 0 then
            out.state, out.reason = "disabled", "Blood Trials is installed but disabled. Enable it at the character select screen."
            return out
        end
    end
    if type(loaded) == "function" then
        local ok, isLoaded = pcall(loaded, N.addon)
        if ok and not isLoaded then
            out.state, out.reason = "notloaded", "Blood Trials is installed but not loaded. Reload the interface after enabling it."
            return out
        end
    end
    if type(nav) ~= "table" or type(nav.Open) ~= "function" then
        if type(info) ~= "function" then out.reason = "Blood Trials is not installed."; return out end
        out.state = "incompatible"
        out.reason = "This Blood Trials version does not offer suite navigation. Update Blood Trials."
        return out
    end
    local major = type(nav.apiVersion) == "number" and math.floor(nav.apiVersion) or nil
    if major ~= N.supportedMajor then
        out.state = "incompatible"
        out.reason = "Blood Trials uses a navigation version this War Command does not understand."
        return out
    end
    if type(nav.icon) == "string" and nav.icon ~= "" and #nav.icon < 200 then out.icon = nav.icon end
    if type(nav.IsAvailable) == "function" then
        local ok, available, why = pcall(nav.IsAvailable)
        if not ok or available ~= true then
            out.state = "unavailable"
            out.reason = (ok and type(why) == "string" and why ~= "") and why or "Blood Trials cannot open right now."
            return out
        end
    end
    out.state, out.enabled, out.reason = "ready", true, "Open Blood Trials."
    return out
end

-- Opens Blood Trials; the caller closes War Command only when this returns true.
function N.Open()
    local status = N.Status()
    if not status.enabled then return false, status.reason end
    local ok, opened, why = pcall(_G.BloodTrialsNavigation.Open, "KeepersWarCommand")
    if ok and opened == true then return true end
    return false, (ok and type(why) == "string" and why ~= "") and why or "Blood Trials did not open."
end
