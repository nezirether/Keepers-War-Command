-- War Command window shell: one compact frame, a rail of six tabs (Bounties, Enemies, Calls,
-- Ranks, Guild, You) and a permanent Blood Trials companion tab. Same geometry for both
-- factions; only the palette changes. Tabs live in UI/Tabs and register themselves here.
local _, ns = ...
local Kit, P, List, Companion = ns.Kit, ns.Presenter, ns.List, ns.Companion
local W = {}
ns.WarRoom = W

local G = {
    w = 820, h = 560, margin = 24, bar = 52, inset = 14, rail = 112, gap = 12,
    railTab = 38, railGap = 4, companionH = 54, footer = 22,
}
G.contentX = G.inset + G.rail + G.gap
G.contentY = G.bar + G.inset
G.contentW = G.w - G.contentX - G.inset
G.contentH = G.h - G.contentY - G.footer - 8
W.geometry = G

W.order = { "bounties", "enemies", "calls", "ranks", "guild", "you" }
local LABELS = { bounties = "Bounties", enemies = "Enemies", calls = "Calls", ranks = "Ranks", guild = "Guild", you = "You" }
W.labels = LABELS

local state = { tab = "calls", selected = nil }
W.state = state
local skin = Kit.NewSkin()
W.skin = skin
W.tabs = {}
local frame, snap, rail = nil, nil, {}

-- Scale to fit the real viewport (margin each side); never enlarges; unknown viewport is a safe 0.85.
function W.Scale(vw, vh)
    if not vw then vw, vh = UIParent and UIParent:GetWidth() or 0, UIParent and UIParent:GetHeight() or 0 end
    if (vw or 0) <= 0 or (vh or 0) <= 0 then return 0.85 end
    local s = math.min(1, (vw - 2 * G.margin) / G.w, (vh - 2 * G.margin) / G.h)
    return math.max(0.6, math.floor(s * 100) / 100)
end

function W.RegisterTab(def) W.tabs[def.key] = def end

local function who(v) return P.Redact(v, "name") end
local function where(v) return P.Redact(v, "location") end
W.who, W.where = who, where

-- ------------------------------------------------------------------ shared widgets for tabs
function W.Panel(parent, x, y, w, h)
    local f = CreateFrame("Frame", nil, parent)
    f:SetSize(w, h); f:SetPoint("TOPLEFT", parent, "TOPLEFT", x, -y)
    f.bg = Kit.Fill(skin, f, "BACKGROUND", "surface"); f.bg:SetAllPoints(f)
    Kit.Edge(skin, f, "trim", 1)
    f.empty = Kit.Text(skin, f, 13, "muted", "CENTER"); f.empty:SetWordWrap(true)
    f.empty:SetPoint("CENTER", f, "CENTER", 0, 0); f.empty:SetWidth(w - 60)
    return f
end

-- A row of toggle chips. defs = { {key,label,width?}, ... }; returns { Select(key), buttons }.
function W.Chips(parent, x, y, defs, onPick)
    local c = { buttons = {} }
    local cx = x
    for _, d in ipairs(defs) do
        local b = Kit.Button(skin, parent, d[2], d[3] or 84, 26, function() c:Select(d[1]); if onPick then onPick(d[1]) end end)
        b:SetPoint("TOPLEFT", parent, "TOPLEFT", cx, -y); b.key = d[1]
        c.buttons[#c.buttons + 1] = b; cx = cx + (d[3] or 84) + 4
    end
    function c:Select(key) self.value = key; for _, b in ipairs(self.buttons) do b:SetSelected(b.key == key) end end
    return c
end

-- Prev/Next pager bound to a { offset, limit, total, hasMore } page.
function W.Pager(parent, x, y, onPage)
    local p = CreateFrame("Frame", nil, parent)
    p:SetSize(200, 24); p:SetPoint("BOTTOMRIGHT", parent, "BOTTOMRIGHT", -8, 5)
    p.prev = Kit.Button(skin, p, "<", 28, 22, function() if p.page then onPage(math.max(0, p.page.offset - p.page.limit)) end end)
    p.next = Kit.Button(skin, p, ">", 28, 22, function() if p.page then onPage(p.page.offset + p.page.limit) end end)
    p.next:SetPoint("RIGHT", p, "RIGHT", 0, 0); p.prev:SetPoint("RIGHT", p.next, "LEFT", -4, 0)
    p.label = Kit.Text(skin, p, 11, "muted", "RIGHT"); p.label:SetPoint("RIGHT", p.prev, "LEFT", -8, 0)
    function p:Set(page, shown)
        self.page = page
        local from = page.total > 0 and (page.offset + 1) or 0
        self.label:SetText(page.total > 0 and (from .. "-" .. math.min(page.total, page.offset + (shown or page.limit)) .. " of " .. page.total) or "")
        self.prev:SetEnabledState(page.offset > 0); self.next:SetEnabledState(page.hasMore)
    end
    return p
end

-- Runs a named action, surfaces the player-facing reason on refusal, and redraws.
function W.Do(action, id, okMessage)
    local ok, why = P.Act(action, id)
    if ok then if okMessage then W.Notice(okMessage) end
    else W.Notice(why or "That did not work.") end
    W.Refresh()
    return ok
end

function W.Notice(text) if frame then frame.notice:SetText(text or ""); W.noticeAt = time and time() or 0 end end

-- ------------------------------------------------------------------ build
local function buildRail()
    local y = G.contentY
    for i, key in ipairs(W.order) do
        local b = Kit.Button(skin, frame, LABELS[key], G.rail, G.railTab, function() W.OpenTab(key) end)
        b:SetPoint("TOPLEFT", frame, "TOPLEFT", G.inset, -(y + (i - 1) * (G.railTab + G.railGap)))
        b.label:ClearAllPoints(); b.label:SetPoint("LEFT", b, "LEFT", 14, 0); b.label:SetJustifyH("LEFT")
        b.mark = Kit.Fill(skin, b, "OVERLAY", "accent"); b.mark:SetPoint("TOPLEFT"); b.mark:SetPoint("BOTTOMLEFT"); b.mark:SetWidth(3)
        b.badge = Kit.Text(skin, b, 11, "accent", "RIGHT"); b.badge:SetPoint("RIGHT", b, "RIGHT", -8, 0)
        b.key = key; rail[key] = b
    end
    -- Permanent companion tab: its own block under a rule, same visual language as the rail.
    local top = G.h - G.footer - 8 - G.companionH
    frame.rule = Kit.Fill(skin, frame, "ARTWORK", "trim", 0.6)
    frame.rule:SetPoint("TOPLEFT", frame, "TOPLEFT", G.inset, -(top - 8)); frame.rule:SetSize(G.rail, 1)
    local c = Kit.Button(skin, frame, "", G.rail, G.companionH, function()
        local ok, why = Companion.Open()
        if ok then W.Hide() else W.Notice(why or "Blood Trials did not open.") end
    end)
    c:SetPoint("TOPLEFT", frame, "TOPLEFT", G.inset, -top)
    c.icon = c:CreateTexture(nil, "ARTWORK"); c.icon:SetSize(30, 30); c.icon:SetPoint("LEFT", c, "LEFT", 10, 0)
    c.icon:SetTexture(Companion.fallbackIcon); c.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
    c.label:ClearAllPoints(); c.label:SetPoint("LEFT", c, "LEFT", 48, 7); c.label:SetJustifyH("LEFT"); c.label:SetText("Blood")
    c.sub = Kit.Text(skin, c, 13, "text", "LEFT"); c.sub:SetPoint("LEFT", c, "LEFT", 48, -8); c.sub:SetText("Trials")
    c.frameIcon = Kit.Fill(skin, c, "OVERLAY", "trim", 0.9)
    c.frameIcon:SetPoint("TOPLEFT", c.icon, "TOPLEFT", -1, 1); c.frameIcon:SetPoint("BOTTOMRIGHT", c.icon, "BOTTOMRIGHT", 1, -1)
    c.frameIcon:Hide()
    Kit.Tip(c, function()
        local s = Companion.Status()
        return { "Blood Trials", s.reason or "", s.enabled and "Closes War Command after it opens." or "Companion navigation is off. Both addons work on their own." }
    end)
    frame.companion = c
end

local function refreshCompanion()
    local c = frame.companion
    local s = Companion.Status()
    c.status = s
    c.icon:SetTexture(s.icon or Companion.fallbackIcon)
    if c.icon.SetDesaturated then c.icon:SetDesaturated(not s.enabled) end
    c.icon:SetAlpha(s.enabled and 1 or 0.45)
    c.label:SetAlpha(s.enabled and 1 or 0.5); c.sub:SetAlpha(s.enabled and 1 or 0.5)
    c:SetEnabledState(s.enabled, s.reason)
    c.label:SetAlpha(s.enabled and 1 or 0.5)
end

local function build()
    if frame then return frame end
    frame = CreateFrame("Frame", "KWCWarRoom", UIParent)
    frame:SetFrameStrata("DIALOG"); frame:SetToplevel(true)
    frame:SetMovable(true); frame:EnableMouse(true); frame:SetClampedToScreen(true)
    frame:SetSize(G.w, G.h); frame:SetPoint("CENTER"); frame:Hide()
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
    frame.preview = Kit.Text(skin, frame.bar, 12, "warn", "RIGHT"); frame.preview:SetPoint("RIGHT", frame.backup, "LEFT", -14, 0)

    frame.notice = Kit.Text(skin, frame, 12, "muted", "LEFT")
    frame.notice:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", G.inset, 6); frame.notice:SetWidth(G.w - 2 * G.inset)

    buildRail()
    frame.panes = {}
    for _, key in ipairs(W.order) do
        local pane = CreateFrame("Frame", nil, frame)
        pane:SetSize(G.contentW, G.contentH); pane:SetPoint("TOPLEFT", frame, "TOPLEFT", G.contentX, -G.contentY)
        pane:Hide(); frame.panes[key] = pane
        local def = W.tabs[key]
        if def and def.build then def.build(pane, W) end
    end

    frame.elapsed = 0
    frame:SetScript("OnUpdate", function(self, dt)
        self.elapsed = self.elapsed + (dt or 0)
        if self.elapsed >= 1 then self.elapsed = 0; W.Refresh() end
    end)
    frame:SetScript("OnShow", function() W.Refresh() end)

    -- Keyboard: Up/Down/Enter on Calls; Tab cycles tabs. Everything else passes straight to the
    -- game so movement and abilities keep working while the window is open.
    if frame.EnableKeyboard and frame.SetPropagateKeyboardInput then
        frame:EnableKeyboard(true)
        frame:SetScript("OnKeyDown", function(self, key)
            local handled = false
            local def = W.tabs[state.tab]
            if def and def.key and def.onKey then handled = def.onKey(key) == true end
            self:SetPropagateKeyboardInput(not handled)
        end)
    end
    return frame
end

-- ------------------------------------------------------------------ query + render
function W.Query()
    local q = {}
    for _, key in ipairs(W.order) do
        local def = W.tabs[key]
        if def and def.query then for k, v in pairs(def.query()) do q[k] = v end end
    end
    return q
end

function W.Refresh()
    if not frame or not frame:IsShown() then return end
    local pal, fname = Kit.Faction()
    ns.faction = fname
    Kit.Apply(skin, pal)
    frame:SetScale(W.Scale())
    snap = P.Snapshot(W.Query())
    frame.preview:SetText(snap.preview and "PREVIEW DATA - not live" or (snap.note or ""))
    if W.noticeAt and time and time() - W.noticeAt > 6 then frame.notice:SetText("") end
    for _, key in ipairs(W.order) do
        local def, pane = W.tabs[key], frame.panes[key]
        pane:SetShown(key == state.tab)
        local b = rail[key]
        b:SetSelected(key == state.tab)
        b.badge:SetText(def and def.badge and def.badge(snap) or "")
        if key == state.tab and def and def.render then def.render(snap) end
    end
    local canBackup = P.HasSource() and snap.ready and not snap.preview
    frame.backup:SetEnabledState(canBackup, canBackup and nil or (snap.preview and "Preview data only." or "Backup needs the engine."))
    refreshCompanion()
    frame.faction = fname
end

function W.OpenTab(key)
    if not W.tabs[key] then key = "calls" end
    state.tab = key
    if frame and frame:IsShown() then W.Refresh() end
end

function W.Show(key) build(); if key then state.tab = W.tabs[key] and key or state.tab end; frame:Show(); W.Refresh() end
-- Direct navigation from an alert: opens Calls with that call selected.
function W.OpenCall(id) build(); state.tab = "calls"; state.selected = id; state.subview = "calls"; frame:Show(); W.Refresh() end
function W.Hide() if frame then frame:Hide() end end
function W.IsShown() return frame and frame:IsShown() or false end
function W.Toggle() if W.IsShown() then W.Hide() else W.Show() end end
function W.Frame() build(); return frame end
function W.Snapshot() return snap end
function W.Rail() return rail end
