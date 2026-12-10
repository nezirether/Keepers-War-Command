-- Calls tab: live Rapid Response calls and scheduled operations (Calls to Arms).
local _, ns = ...
local W, Kit, P, List = ns.WarRoom, ns.Kit, ns.Presenter, ns.List
local skin, G = W.skin, W.geometry
local T = { key = "calls" }
local state = W.state
local pane, chips, panel, callList, opList, snap
local CALL_H, OP_H = 62, 58
local EVIDENCE_LABEL = { observed = "OBSERVED", confirmed = "CONFIRMED", inferred = "INFERRED", reported = "REPORTED" }
local who, where = W.who, W.where

local function listHeight() return G.contentH - 34 - 12 end

local function buildCall(row)
    row.bg = Kit.Fill(skin, row, "BACKGROUND", "row"); row.bg:SetAllPoints(row)
    row.sel = Kit.Fill(skin, row, "BORDER", "inset", 0.8); row.sel:SetAllPoints(row); row.sel:Hide()
    row.stripe = Kit.Fill(skin, row, "OVERLAY", "danger"); row.stripe:SetPoint("TOPLEFT"); row.stripe:SetPoint("BOTTOMLEFT"); row.stripe:SetWidth(3)
    row.title = Kit.Text(skin, row, 14, "text"); row.title:SetPoint("TOPLEFT", row, "TOPLEFT", 14, -10)
    row.line2 = Kit.Text(skin, row, 11, "muted"); row.line2:SetPoint("TOPLEFT", row, "TOPLEFT", 14, -32)
    row.tag = Kit.Text(skin, row, 10, "muted", "LEFT"); row.tag:SetPoint("TOPLEFT", row, "TOPLEFT", 14, -46)
    row.accept = Kit.Button(skin, row, "Accept", 76, 28, function()
        local c = row.item; if c then W.Do("accept", c.id) end
    end, "primary")
    row.locate = Kit.Button(skin, row, "Locate", 64, 28, function()
        local c = row.item; if not c then return end
        local ok, why = P.Act("locate", c.id)
        if not ok and why then W.Notice(why) end
    end)
    row.locate:SetPoint("RIGHT", row, "RIGHT", -10, 0)
    row.accept:SetPoint("RIGHT", row.locate, "LEFT", -6, 0)
    row:SetScript("OnClick", function(self) if self.item then state.selected = self.item.id; callList:Update() end end)
    Kit.Tip(row, function(self)
        local c = self.item; if not c then return nil end
        local t = { who(c.title) }
        if c.zone then t[#t + 1] = tostring(where(c.zone)) .. (c.coords and ("  " .. tostring(where(c.coords))) or "") end
        t[#t + 1] = "Evidence: " .. (EVIDENCE_LABEL[c.evidence] or "REPORTED"):lower()
        t[#t + 1] = c.enemyCount and (c.enemyCount .. " enemies reported") or "Enemy count unknown"
        if c.expiresIn then t[#t + 1] = "Expires in " .. Kit.Age(c.expiresIn) end
        return t
    end)
end

local function fillCall(row, c)
    local tone = c.status == "resolved" and "good" or (c.status == "expired" and "faint") or (c.urgent and "danger" or "warn")
    Kit.Paint(row.stripe, Kit.tones[tone], 1)
    row.sel:SetShown(state.selected == c.id)
    local nameW = row:GetWidth() - 14 - 160 - 10
    Kit.Fit(row.title, who(c.title), nameW)
    local bits = {}
    if c.zone then bits[#bits + 1] = tostring(where(c.zone)) .. (c.coords and ("  " .. tostring(where(c.coords))) or "") end
    if c.age then bits[#bits + 1] = Kit.Age(c.age) .. " ago" end
    if c.responders then bits[#bits + 1] = c.responders.coming .. " coming" .. (c.responders.total and (" of " .. c.responders.total) or "") end
    Kit.Fit(row.line2, table.concat(bits, "  -  "), nameW)
    local status = c.status ~= "open" and (c.status == "responding" and "RESPONDING" or c.status:upper()) or (c.urgent and "URGENT" or "")
    local enemy = c.enemyCount and (c.enemyCount .. " ENEMIES") or "ENEMY COUNT UNKNOWN"
    row.tag:SetText((status ~= "" and (status .. "  -  ") or "") .. (EVIDENCE_LABEL[c.evidence] or "REPORTED") .. "  -  " .. enemy)
    local live = c.status == "open" or c.status == "responding"
    local label = c.myStatus == "coming" and "Coming" or c.myStatus == "maybe" and "Maybe" or c.myStatus == "busy" and "Busy" or "Accept"
    row.accept:SetLabel(label)
    row.accept:SetEnabledState(live and c.canAccept, live and nil or "This call is closed.")
    row.locate:SetEnabledState(live and c.canLocate, c.canLocate and nil or "No location was shared for this call.")
end

local OPTONE = { SCHEDULED = "warn", ACTIVE = "good", CLOSED = "faint", CANCELLED = "faint", EXPIRED = "faint" }
local function buildOp(row)
    row.bg = Kit.Fill(skin, row, "BACKGROUND", "row"); row.bg:SetAllPoints(row)
    row.stripe = Kit.Fill(skin, row, "OVERLAY", "warn"); row.stripe:SetPoint("TOPLEFT"); row.stripe:SetPoint("BOTTOMLEFT"); row.stripe:SetWidth(3)
    row.title = Kit.Text(skin, row, 14, "text"); row.title:SetPoint("TOPLEFT", row, "TOPLEFT", 14, -9)
    row.line2 = Kit.Text(skin, row, 11, "muted"); row.line2:SetPoint("TOPLEFT", row, "TOPLEFT", 14, -29)
    row.tag = Kit.Text(skin, row, 10, "muted"); row.tag:SetPoint("TOPLEFT", row, "TOPLEFT", 14, -43)
    local function respond(status) local o = row.item; if o then W.Do("respond-operation", o.id .. "|" .. status) end end
    row.decline = Kit.Button(skin, row, "Decline", 60, 26, function() respond("DECLINED") end)
    row.maybe = Kit.Button(skin, row, "Maybe", 56, 26, function() respond("MAYBE") end)
    row.join = Kit.Button(skin, row, "Join", 52, 26, function() respond("JOINED") end, "primary")
    row.run = Kit.Button(skin, row, "Start", 56, 26, function()
        local o = row.item; if not o then return end
        if o.status == "SCHEDULED" then W.Do("start-operation", o.id) else W.Do("complete-operation", o.id .. "|COMPLETED") end
    end)
    row.decline:SetPoint("RIGHT", row, "RIGHT", -8, 0); row.maybe:SetPoint("RIGHT", row.decline, "LEFT", -4, 0)
    row.join:SetPoint("RIGHT", row.maybe, "LEFT", -4, 0); row.run:SetPoint("RIGHT", row.join, "LEFT", -10, 0)
end

local function fillOp(row, o)
    Kit.Paint(row.stripe, Kit.tones[OPTONE[o.status] or "faint"], 1)
    local w = row:GetWidth() - 14 - 300
    Kit.Fit(row.title, who(o.title), w)
    local when = o.status == "SCHEDULED" and o.startsIn and (o.startsIn > 0 and ("starts in " .. Kit.Age(o.startsIn)) or "starting now") or o.status:lower()
    Kit.Fit(row.line2, (o.zone and (tostring(where(o.zone)) .. "  -  ") or "") .. when, w)
    row.tag:SetText(o.kind .. "  -  " .. o.status .. "  -  " .. (o.responseCount and (o.responseCount .. " responses") or "responses unknown")
        .. (o.response and ("  -  you: " .. o.response:lower()) or "") .. (o.result and ("  -  " .. o.result:lower()) or ""))
    local open = o.status == "SCHEDULED" or o.status == "ACTIVE"
    row.join:SetEnabledState(open); row.maybe:SetEnabledState(open); row.decline:SetEnabledState(open)
    row.run:SetShown(o.mine and open)
    row.run:SetLabel(o.status == "SCHEDULED" and "Start" or "Complete")
    row.run:SetWidth(o.status == "SCHEDULED" and 56 or 72)
end

function T.build(p)
    pane = p
    chips = W.Chips(p, 0, 0, { { "calls", "Active Calls", 110 }, { "ops", "Operations", 110 } }, function(k) state.subview = k; W.Refresh() end)
    state.subview = state.subview or "calls"
    panel = W.Panel(p, 0, 34, G.contentW, G.contentH - 34)
    callList = List.New(skin, panel, Kit, { rowH = CALL_H, gap = 2, build = buildCall, fill = fillCall })
    callList:SetPoint("TOPLEFT", panel, "TOPLEFT", 6, -6); callList:SetWidth(G.contentW - 12); callList:SetViewHeight(listHeight())
    opList = List.New(skin, panel, Kit, { rowH = OP_H, gap = 2, build = buildOp, fill = fillOp })
    opList:SetPoint("TOPLEFT", panel, "TOPLEFT", 6, -6); opList:SetWidth(G.contentW - 12); opList:SetViewHeight(listHeight())
    T.calls, T.ops = callList, opList
end

function T.badge(s)
    local live = 0
    for _, c in ipairs(s.calls) do if c.status == "open" or c.status == "responding" then live = live + 1 end end
    return live > 0 and tostring(live) or ""
end

function T.render(s)
    snap = s
    local sub = state.subview or "calls"
    chips:Select(sub)
    callList:SetShown(sub == "calls"); opList:SetShown(sub == "ops")
    if sub == "calls" then
        callList:SetItems(s.calls)
        panel.empty:SetText(#s.calls > 0 and "" or (s.ready and "No active calls.\nWhen a guildmate falls or asks for backup it appears here." or (s.note or "Waiting for the engine.")))
        panel.empty:SetShown(#s.calls == 0)
    else
        opList:SetItems(s.operations)
        panel.empty:SetText(#s.operations > 0 and "" or "No scheduled operations.\nOfficers schedule them with /kwc cta schedule.")
        panel.empty:SetShown(#s.operations == 0)
    end
end

-- Up/Down move the selected call, Enter accepts it; anything else belongs to the game.
function T.onKey(key)
    if not snap or (state.subview or "calls") ~= "calls" or #snap.calls == 0 then return false end
    local idx
    for i, c in ipairs(snap.calls) do if c.id == state.selected then idx = i end end
    if key == "DOWN" then state.selected = snap.calls[math.min(#snap.calls, (idx or 0) + 1)].id
    elseif key == "UP" then state.selected = snap.calls[math.max(1, (idx or 2) - 1)].id
    elseif key == "ENTER" and state.selected then P.Act("accept", state.selected)
    else return false end
    W.Refresh()
    return true
end

W.RegisterTab(T)
