-- New implementation. No legacy code.
local state = { ready = false }
local function report(message)
    if DEFAULT_CHAT_FRAME then
        DEFAULT_CHAT_FRAME:AddMessage("KWC: " .. message)
    end
end
local frame = CreateFrame("Frame")
frame:RegisterEvent("PLAYER_LOGIN")
frame:SetScript("OnEvent", function()
    if state.ready then return end
    if type(KWCNextDB) ~= "table" then KWCNextDB = {} end
    if KWCNextDB.schema == nil then KWCNextDB.schema = 1 end
    state.ready = KWCNextDB.schema == 1
end)
SLASH_KWCNEXT1 = "/kwc"
SlashCmdList["KWCNEXT"] = function()
    if state.ready then report("Clean-slate foundation ready.")
    else report("Not ready; check data schema or login.") end
end
