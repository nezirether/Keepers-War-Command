-- Urgent call alert. Only calls the engine marks urgent interrupt; everything else waits in
-- the War Room. One alert at a time, same visual language as the window, never steals keys.
local _, ns = ...
local Kit, P = ns.Kit, ns.Presenter
local A = {}
ns.Alert = A

local skin = Kit.NewSkin()
local frame
local SIZE = { w = 380, h = 112 }
A.duration = 20
A.muted = false -- session mute; persistent settings belong to the engine

local function build()
    if frame then return frame end
    frame = CreateFrame("Frame", "KWCUrgentAlert", UIParent)
    frame:SetSize(SIZE.w, SIZE.h)
    frame:SetFrameStrata("FULLSCREEN_DIALOG"); frame:SetClampedToScreen(true)
    frame:SetPoint("TOP", UIParent, "TOP", 0, -140)
    frame:EnableMouse(true); frame:Hide()
    frame.shadow = Kit.Fill(skin, frame, "BACKGROUND", "shadow")
    frame.shadow:SetPoint("TOPLEFT", -3, 3); frame.shadow:SetPoint("BOTTOMRIGHT", 3, -3)
    frame.bg = Kit.Fill(skin, frame, "BACKGROUND", "frame"); frame.bg:SetAllPoints(frame)
    Kit.Edge(skin, frame, "trim", 2)
    frame.stripe = Kit.Fill(skin, frame, "OVERLAY", "danger"); frame.stripe:SetPoint("TOPLEFT"); frame.stripe:SetPoint("BOTTOMLEFT"); frame.stripe:SetWidth(5)
    frame.kicker = Kit.Text(skin, frame, 11, "danger"); frame.kicker:SetPoint("TOPLEFT", 18, -12)
    frame.title = Kit.Text(skin, frame, 16, "text"); frame.title:SetPoint("TOPLEFT", 18, -28)
    frame.detail = Kit.Text(skin, frame, 12, "muted"); frame.detail:SetPoint("TOPLEFT", 18, -50)
    frame.timer = Kit.Fill(skin, frame, "ARTWORK", "danger"); frame.timer:SetPoint("BOTTOMLEFT", 5, 0); frame.timer:SetHeight(3)
    frame.accept = Kit.Button(skin, frame, "Accept", 76, 28, function()
        local c = frame.call; if c then P.Act("accept", c.id) end
        A.Hide()
    end, "primary")
    frame.locate = Kit.Button(skin, frame, "Locate", 68, 28, function()
        local c = frame.call; if c then P.Act("locate", c.id) end
    end)
    frame.view = Kit.Button(skin, frame, "View", 60, 28, function()
        local c = frame.call
        A.Hide()
        if c and ns.WarRoom and ns.WarRoom.OpenCall then ns.WarRoom.OpenCall(c.id) end
    end)
    frame.dismiss = Kit.Button(skin, frame, "Dismiss", 72, 28, function()
        local c = frame.call; if c then P.Act("dismiss", c.id) end
        A.Hide()
    end)
    frame.dismiss:SetPoint("BOTTOMRIGHT", -12, 12)
    frame.locate:SetPoint("RIGHT", frame.dismiss, "LEFT", -6, 0)
    frame.accept:SetPoint("RIGHT", frame.locate, "LEFT", -6, 0)
    frame.view:SetPoint("RIGHT", frame.accept, "LEFT", -6, 0)
    frame:SetScript("OnUpdate", function(self, dt)
        if not self.left then return end
        self.left = self.left - (dt or 0)
        if self.left <= 0 then A.Hide(); return end
        self.timer:SetWidth(math.max(1, (SIZE.w - 5) * self.left / A.duration))
    end)
    return frame
end

-- Returns true when an alert was shown. Non-urgent, closed or muted calls never interrupt.
function A.Show(call)
    if A.muted or type(call) ~= "table" or not call.urgent then return false end
    if call.status == "resolved" or call.status == "expired" then return false end
    build()
    local pal = Kit.Faction()
    Kit.Apply(skin, pal)
    frame.call = call
    local redact = P.Redact
    frame.kicker:SetText(call.kind == "death" and "GUILDMATE DOWN" or call.kind == "sighting" and "ENEMY SIGHTED" or "BACKUP REQUESTED")
    Kit.Fit(frame.title, redact(call.title, "name"), SIZE.w - 36)
    local bits = {}
    if call.zone then bits[#bits + 1] = tostring(redact(call.zone, "location")) end
    bits[#bits + 1] = call.enemyCount and (call.enemyCount .. " enemies") or "enemy count unknown"
    Kit.Fit(frame.detail, table.concat(bits, "  -  "), SIZE.w - 36)
    frame.accept:SetEnabledState(call.canAccept)
    frame.locate:SetEnabledState(call.canLocate, call.canLocate and nil or "No location was shared.")
    frame.left = A.duration
    frame.timer:SetWidth(SIZE.w - 5)
    frame:Show()
    return true
end

function A.Hide() if frame then frame:Hide(); frame.left = nil; frame.call = nil end end
function A.IsShown() return frame and frame:IsShown() or false end
function A.Frame() build(); return frame end
