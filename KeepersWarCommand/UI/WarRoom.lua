-- The War Room: one window, three panels (Active Calls, Live Bounties, My World PvP Rank),
-- faction palettes, full and compact layouts chosen from the real viewport on every show.
local _, ns = ...
local Kit, P, List, Portrait = ns.Kit, ns.Presenter, ns.List, ns.Portrait
local W = {}
ns.WarRoom = W

local G = {
    full = { w = 960, h = 620 }, compact = { w = 700, h = 500 }, margin = 24,
    bar = 52, inset = 14, head = 30, gap = 12, tabs = 30,
    callRow = 62, bountyRow = 48, rankH = 168,
}
W.geometry = G

local state = { mode = "full", tab = "calls", selected = nil }
W.state = state
local skin = Kit.NewSkin()
local frame, panels, calls, bounties, rank, snap

-- Normal size only when both dimensions fit with a margin; an unknown viewport is compact.
function W.ResolveMode(vw, vh)
    if not vw then vw, vh = UIParent and UIParent:GetWidth() or 0, UIParent and UIParent:GetHeight() or 0 end
    if (vw or 0) >= G.full.w + 2 * G.margin and (vh or 0) >= G.full.h + 2 * G.margin then return "full" end
    return "compact"
end

-- Pure layout from constants (GetHeight is 0 before layout, so never measured).
function W.Layout(mode)
    local size = G[mode] or G.full
    local L = { mode = mode, w = size.w, h = size.h }
    L.bodyX, L.bodyY = G.inset, G.bar + G.inset
    L.bodyW = L.w - 2 * G.inset
    L.bodyH = L.h - L.bodyY - G.inset
    if mode == "full" then
        L.callsW = math.floor((L.bodyW - G.gap) * 0.58)
        L.rightW = L.bodyW - G.gap - L.callsW
        L.callsH = L.bodyH
        L.rankH = G.rankH
        L.bountiesH = L.bodyH - G.gap - G.rankH
    else
        L.tabY = L.bodyY
        L.panelY = L.bodyY + G.tabs + 8
        L.callsW, L.rightW = L.bodyW, L.bodyW
        L.callsH = L.h - L.panelY - G.inset
        L.bountiesH, L.rankH = L.callsH, L.callsH
    end
    L.callRows = math.max(1, math.floor((L.callsH - G.head + 2) / (G.callRow + 2)))
    L.bountyRows = math.max(1, math.floor((L.bountiesH - G.head + 2) / (G.bountyRow + 2)))
    return L
end

local TONE_BY_EVIDENCE = { observed = "good", confirmed = "good", inferred = "warn", reported = "info" }
local EVIDENCE_LABEL = { observed = "OBSERVED", confirmed = "CONFIRMED", inferred = "INFERRED", reported = "REPORTED" }

local function who(name) return P.Redact(name, "name") end
local function where(zone) return P.Redact(zone, "location") end

-- ------------------------------------------------------------------ panels
local function panel(parent, title)
    local f = CreateFrame("Frame", nil, parent)
    f.bg = Kit.Fill(skin, f, "BACKGROUND", "surface"); f.bg:SetAllPoints(f)
    Kit.Edge(skin, f, "trim", 1)
    f.title = Kit.Text(skin, f, 12, "accent"); f.title:SetPoint("TOPLEFT", f, "TOPLEFT", 12, -9); f.title:SetText(title)
    f.count = Kit.Text(skin, f, 11, "muted", "RIGHT"); f.count:SetPoint("TOPRIGHT", f, "TOPRIGHT", -12, -10)
    f.rule = Kit.Fill(skin, f, "ARTWORK", "trim", 0.5)
    f.rule:SetPoint("TOPLEFT", f, "TOPLEFT", 1, -G.head); f.rule:SetPoint("TOPRIGHT", f, "TOPRIGHT", -1, -G.head); f.rule:SetHeight(1)
    f.empty = Kit.Text(skin, f, 13, "muted", "CENTER"); f.empty:SetWordWrap(true)
    return f
end

local function buildCall(row)
    row.bg = Kit.Fill(skin, row, "BACKGROUND", "row"); row.bg:SetAllPoints(row)
    row.sel = Kit.Fill(skin, row, "BORDER", "inset", 0.8); row.sel:SetAllPoints(row); row.sel:Hide()
    row.stripe = Kit.Fill(skin, row, "OVERLAY", "danger"); row.stripe:SetPoint("TOPLEFT"); row.stripe:SetPoint("BOTTOMLEFT"); row.stripe:SetWidth(3)
    row.title = Kit.Text(skin, row, 14, "text"); row.title:SetPoint("TOPLEFT", row, "TOPLEFT", 14, -10)
    row.line2 = Kit.Text(skin, row, 11, "muted"); row.line2:SetPoint("TOPLEFT", row, "TOPLEFT", 14, -32)
    row.tag = Kit.Text(skin, row, 10, "muted", "LEFT"); row.tag:SetPoint("TOPLEFT", row, "TOPLEFT", 14, -46)
    row.accept = Kit.Button(skin, row, "Accept", 76, 28, function(self)
        local c = row.item; if not c then return end
        local ok, why = P.Act("accept", c.id)
        if not ok and why then W.Notice(why) end
        W.Refresh()
    end, "primary")
    row.locate = Kit.Button(skin, row, "Locate", 64, 28, function()
        local c = row.item; if not c then return end
        local ok, why = P.Act("locate", c.id)
        if not ok and why then W.Notice(why) end
    end)
    row.locate:SetPoint("RIGHT", row, "RIGHT", -10, 0)
    row.accept:SetPoint("RIGHT", row.locate, "LEFT", -6, 0)
    row:SetScript("OnClick", function(self) if self.item then state.selected = self.item.id; W.RenderCalls() end end)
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

local function buildBounty(row)
    row.bg = Kit.Fill(skin, row, "BACKGROUND", "row"); row.bg:SetAllPoints(row)
    row.face = Portrait.Build(skin, row, 34, Kit); row.face:SetPoint("LEFT", row, "LEFT", 8, 0)
    row.name = Kit.Text(skin, row, 14, "text"); row.name:SetPoint("TOPLEFT", row, "TOPLEFT", 50, -7)
    row.sub = Kit.Text(skin, row, 11, "muted"); row.sub:SetPoint("TOPLEFT", row, "TOPLEFT", 50, -27)
    row.reward = Kit.Text(skin, row, 13, "accent", "RIGHT"); row.reward:SetPoint("TOPRIGHT", row, "TOPRIGHT", -10, -8)
    row.mine = Kit.Text(skin, row, 10, "muted", "RIGHT"); row.mine:SetPoint("BOTTOMRIGHT", row, "BOTTOMRIGHT", -10, 7)
    Kit.Tip(row, function(self)
        local b = self.item; if not b then return nil end
        return { who(b.target), (EVIDENCE_LABEL[b.evidence] or "REPORTED"):lower() .. " sighting", b.zone and tostring(where(b.zone)) or "No sighting yet" }
    end)
end

local function fillBounty(row, b)
    local sw = P.HasSource and true
    row.face:Set(b.race, b.class, b.sex, b.target, P.Redact("x", "name") ~= "x")
    local nameW = row:GetWidth() - 50 - 90
    Kit.Fit(row.name, who(b.target), nameW)
    local bits = {}
    if b.level then bits[#bits + 1] = "Lv " .. b.level end
    if b.class then bits[#bits + 1] = b.class end
    if b.zone then bits[#bits + 1] = tostring(where(b.zone)) end
    if b.seenAge then bits[#bits + 1] = Kit.Age(b.seenAge) .. " ago" end
    Kit.Fit(row.sub, #bits > 0 and table.concat(bits, "  -  ") or "No sighting yet", nameW)
    row.reward:SetText(b.reward or "")
    row.mine:SetText(b.mine and "YOUR BOUNTY" or (b.status ~= "active" and b.status:upper() or ""))
end

-- ------------------------------------------------------------------ build
local function rankCard(f)
    f.badge = Kit.Fill(skin, f, "ARTWORK", "inset")
    f.badge:SetSize(72, 72); f.badge:SetPoint("TOPLEFT", f, "TOPLEFT", 14, -G.head - 14)
    f.badgeText = Kit.Text(skin, f, 22, "text", "CENTER"); f.badgeText:SetAllPoints(f.badge)
    f.badgeText:ClearAllPoints(); f.badgeText:SetPoint("CENTER", f.badge, "CENTER")
    f.big = Kit.Text(skin, f, 20, "text"); f.big:SetPoint("TOPLEFT", f, "TOPLEFT", 100, -G.head - 12)
    f.l1 = Kit.Text(skin, f, 12, "muted"); f.l1:SetPoint("TOPLEFT", f, "TOPLEFT", 100, -G.head - 40)
    f.l2 = Kit.Text(skin, f, 12, "muted"); f.l2:SetPoint("TOPLEFT", f, "TOPLEFT", 100, -G.head - 58)
    f.l3 = Kit.Text(skin, f, 11, "muted"); f.l3:SetPoint("TOPLEFT", f, "TOPLEFT", 14, -G.head - 96)
    f.l4 = Kit.Text(skin, f, 11, "muted"); f.l4:SetPoint("TOPLEFT", f, "TOPLEFT", 14, -G.head - 114)
end

local function build()
    if frame then return frame end
    frame = CreateFrame("Frame", "KWCWarRoom", UIParent)
    frame:SetFrameStrata("DIALOG"); frame:SetToplevel(true)
    frame:SetMovable(true); frame:EnableMouse(true); frame:SetClampedToScreen(true)
    frame:SetPoint("CENTER"); frame:Hide()
    if UISpecialFrames then table.insert(UISpecialFrames, "KWCWarRoom") end

    frame.shadow = Kit.Fill(skin, frame, "BACKGROUND", "shadow")
    frame.shadow:SetPoint("TOPLEFT", frame, "TOPLEFT", -3, 3); frame.shadow:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", 3, -3)
    frame.body = Kit.Fill(skin, frame, "BACKGROUND", "frame", 1); frame.body:SetAllPoints(frame)
    Kit.Edge(skin, frame, "trim", 2)

    frame.bar = CreateFrame("Frame", nil, frame)
    frame.bar:SetPoint("TOPLEFT"); frame.bar:SetPoint("TOPRIGHT"); frame.bar:SetHeight(G.bar)
    frame.bar:EnableMouse(true); frame.bar:RegisterForDrag("LeftButton")
    frame.bar:SetScript("OnDragStart", function() frame:StartMoving() end)
    frame.bar:SetScript("OnDragStop", function() frame:StopMovingOrSizing() end)
    frame.barBg = Kit.Fill(skin, frame.bar, "ARTWORK", "inset"); frame.barBg:SetAllPoints(frame.bar)
    frame.seam = Kit.Fill(skin, frame.bar, "OVERLAY", "shadow"); frame.seam:SetPoint("BOTTOMLEFT"); frame.seam:SetPoint("BOTTOMRIGHT"); frame.seam:SetHeight(2)
    frame.crest = Kit.Fill(skin, frame.bar, "OVERLAY", "accent"); frame.crest:SetSize(6, 28); frame.crest:SetPoint("LEFT", frame.bar, "LEFT", 16, 0)
    frame.name = Kit.Text(skin, frame.bar, 18, "text"); frame.name:SetPoint("LEFT", frame.bar, "LEFT", 32, 6); frame.name:SetText("KEEPERS WAR COMMAND")
    frame.tag = Kit.Text(skin, frame.bar, 11, "muted"); frame.tag:SetPoint("LEFT", frame.bar, "LEFT", 32, -11); frame.tag:SetText("NEVER FIGHT ALONE")
    frame.close = Kit.Button(skin, frame.bar, "X", 28, 28, function() W.Hide() end)
    frame.close:SetPoint("RIGHT", frame.bar, "RIGHT", -12, 0)
    frame.backup = Kit.Button(skin, frame.bar, "Request Backup", 150, 30, function()
        local ok, why = P.Act("backup")
        if not ok then W.Notice(why or "Backup is not available yet.") end
        W.Refresh()
    end, "primary")
    frame.backup:SetPoint("RIGHT", frame.close, "LEFT", -10, 0)

    frame.strip = Kit.Text(skin, frame, 12, "warn", "LEFT")
    frame.notice = Kit.Text(skin, frame, 12, "muted", "LEFT")

    panels = { calls = panel(frame, "ACTIVE CALLS"), bounties = panel(frame, "LIVE BOUNTIES"), rank = panel(frame, "MY WORLD PVP RANK") }
    rankCard(panels.rank)
    frame.tabs = {}
    for i, def in ipairs({ { "calls", "Active Calls" }, { "bounties", "Live Bounties" }, { "rank", "My Rank" } }) do
        local b = Kit.Button(skin, frame, def[2], 150, G.tabs, function() state.tab = def[1]; W.Refresh() end)
        b.key = def[1]; frame.tabs[i] = b
    end

    calls = List.New(skin, panels.calls, Kit, { rowH = G.callRow, gap = 2, build = buildCall, fill = fillCall })
    bounties = List.New(skin, panels.bounties, Kit, { rowH = G.bountyRow, gap = 2, build = buildBounty, fill = fillBounty })
    W.calls, W.bounties = calls, bounties

    -- Ages stay honest while open; engine pushes call W.Refresh through ns.UI.Refresh.
    frame.elapsed = 0
    frame:SetScript("OnUpdate", function(self, dt)
        self.elapsed = self.elapsed + (dt or 0)
        if self.elapsed >= 1 then self.elapsed = 0; W.Refresh() end
    end)
    frame:SetScript("OnShow", function() W.Refresh() end)

    -- Keyboard: Up/Down select a call, Enter accepts it. Anything else passes straight to the game
    -- so movement and abilities keep working while the window is open.
    if frame.EnableKeyboard and frame.SetPropagateKeyboardInput then
        frame:EnableKeyboard(true)
        frame:SetScript("OnKeyDown", function(self, key)
            local handled = false
            if snap and #snap.calls > 0 and state.tab ~= "rank" then
                local idx
                for i, c in ipairs(snap.calls) do if c.id == state.selected then idx = i end end
                if key == "DOWN" then state.selected = snap.calls[math.min(#snap.calls, (idx or 0) + 1)].id; handled = true
                elseif key == "UP" then state.selected = snap.calls[math.max(1, (idx or 2) - 1)].id; handled = true
                elseif key == "ENTER" and state.selected then P.Act("accept", state.selected); handled = true end
                if handled then W.RenderCalls(); W.Refresh() end
            end
            self:SetPropagateKeyboardInput(not handled)
        end)
    end
    return frame
end

-- ------------------------------------------------------------------ arrange + render
local function place(f, x, y, w, h)
    f:ClearAllPoints(); f:SetPoint("TOPLEFT", frame, "TOPLEFT", x, -y); f:SetSize(w, h)
end

local function arrange(L)
    frame:SetSize(L.w, L.h)
    frame.strip:ClearAllPoints(); frame.strip:SetPoint("TOPLEFT", frame, "TOPLEFT", G.inset, -(G.bar + 3))
    for _, b in ipairs(frame.tabs) do b:SetShown(L.mode == "compact") end
    if L.mode == "full" then
        place(panels.calls, L.bodyX, L.bodyY, L.callsW, L.callsH)
        place(panels.bounties, L.bodyX + L.callsW + G.gap, L.bodyY, L.rightW, L.bountiesH)
        place(panels.rank, L.bodyX + L.callsW + G.gap, L.bodyY + L.bountiesH + G.gap, L.rightW, L.rankH)
        for _, p in pairs(panels) do p:Show() end
    else
        local x = L.bodyX
        for i, b in ipairs(frame.tabs) do
            b:SetWidth(math.floor((L.bodyW - 12) / 3)); b:ClearAllPoints()
            b:SetPoint("TOPLEFT", frame, "TOPLEFT", x, -L.tabY); x = x + math.floor((L.bodyW - 12) / 3) + 6
        end
        for key, p in pairs(panels) do
            place(p, L.bodyX, L.panelY, L.callsW, L.callsH)
            p:SetShown(state.tab == key)
        end
    end
    calls:ClearAllPoints(); calls:SetPoint("TOPLEFT", panels.calls, "TOPLEFT", 6, -(G.head + 6))
    calls:SetWidth(L.callsW - 12); calls:SetViewHeight(L.callRows * (G.callRow + 2))
    bounties:ClearAllPoints(); bounties:SetPoint("TOPLEFT", panels.bounties, "TOPLEFT", 6, -(G.head + 6))
    bounties:SetWidth(L.rightW - 12); bounties:SetViewHeight(L.bountyRows * (G.bountyRow + 2))
    for _, p in pairs(panels) do p.empty:ClearAllPoints(); p.empty:SetPoint("CENTER", p, "CENTER", 0, -10) end
    panels.calls.empty:SetWidth(L.callsW - 60); panels.bounties.empty:SetWidth(L.rightW - 60)
end

function W.RenderCalls()
    if not (snap and calls) then return end
    calls:SetItems(snap.calls)
end

local function renderRank(r, f)
    f = panels.rank
    local pal = Kit.Faction()
    if not r or r.available == false then
        f.badgeText:SetText("-")
        f.big:SetText("Rank unavailable")
        f.l1:SetText(r and r.reason or "No World PvP stats yet.")
        f.l2:SetText(""); f.l3:SetText("Battlegrounds are never counted here."); f.l4:SetText("")
        return
    end
    local wk, lt = r.weekly, r.lifetime
    f.badgeText:SetText(wk and wk.position and ("#" .. wk.position) or "-")
    f.big:SetText(wk and wk.position and ("Weekly #" .. wk.position .. (wk.of and (" of " .. wk.of) or "")) or "Not ranked this week")
    f.l1:SetText(wk and wk.hk and (wk.hk .. " World PvP honorable kills this week") or "No weekly kills recorded")
    f.l2:SetText(lt and lt.hk and (lt.hk .. " lifetime" .. (lt.position and ("  -  #" .. lt.position .. (lt.of and (" of " .. lt.of) or "")) or "")) or "")
    f.l3:SetText("World PvP only. Battlegrounds are excluded." .. (r.stale and "  Last known values." or ""))
    f.l4:SetText(r.honorTitle and ("Game honor rank: " .. r.honorTitle .. " (separate from this standing)") or "Addon standing, not your in-game honor rank.")
end

function W.Notice(text) if frame then frame.notice:SetText(text or ""); W.noticeAt = time and time() or 0 end end

function W.Refresh()
    if not frame or not frame:IsShown() then return end
    local pal, fname = Kit.Faction()
    ns.faction = fname
    Kit.Apply(skin, pal)
    state.mode = W.ResolveMode()
    local L = W.Layout(state.mode)
    arrange(L)
    snap = P.Snapshot()
    frame.strip:SetText(snap.preview and "PREVIEW DATA - not live" or (snap.note or ""))
    frame.notice:ClearAllPoints(); frame.notice:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", G.inset, 4)
    if W.noticeAt and time and time() - W.noticeAt > 6 then frame.notice:SetText("") end
    calls:SetItems(snap.calls); bounties:SetItems(snap.bounties)
    local live = 0
    for _, c in ipairs(snap.calls) do if c.status == "open" or c.status == "responding" then live = live + 1 end end
    panels.calls.count:SetText(#snap.calls > 0 and (live .. " live") or "")
    panels.bounties.count:SetText(#snap.bounties > 0 and (#snap.bounties .. "") or "")
    panels.calls.empty:SetText(snap.ready and "No active calls.\nWhen a guildmate falls or asks for backup it appears here." or (snap.note or "Waiting for the engine."))
    panels.calls.empty:SetShown(#snap.calls == 0)
    panels.bounties.empty:SetText(snap.ready and "No live bounties.\nBounties on enemies seen in the field appear here." or "")
    panels.bounties.empty:SetShown(#snap.bounties == 0)
    renderRank(snap.rank)
    for _, b in ipairs(frame.tabs) do b.bg:SetAlpha(state.tab == b.key and 1 or 0.6) end
    local canBackup = P.HasSource() and snap.ready
    frame.backup:SetEnabledState(canBackup, canBackup and nil or "Backup needs the engine.")
    frame.faction = fname
end

function W.Show() build(); frame:Show(); W.Refresh() end
function W.Hide() if frame then frame:Hide() end end
function W.IsShown() return frame and frame:IsShown() or false end
function W.Toggle() if W.IsShown() then W.Hide() else W.Show() end end
function W.Frame() build(); return frame end
function W.Snapshot() return snap end
