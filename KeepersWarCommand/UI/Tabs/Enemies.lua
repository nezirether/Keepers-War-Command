-- Enemies tab: local enemy dossiers and the watchlist. Private notes never leave this client.
local _, ns = ...
local W, Kit, P, List, Portrait = ns.WarRoom, ns.Kit, ns.Presenter, ns.List, ns.Portrait
local skin, G = W.skin, W.geometry
local T = { key = "enemies" }
local who, where = W.who, W.where
local q = { query = "", watchlisted = false, offset = 0 }
local selected
local pane, chips, panel, list, pager, foot, snap
local ROW_H, FOOT_H = 44, 150
local EVID = { ["native-unit-api"] = "seen directly", ["honor-kill-message"] = "from a kill message", ["guild-reported"] = "guild reported" }

local function build(row)
    row.bg = Kit.Fill(skin, row, "BACKGROUND", "row"); row.bg:SetAllPoints(row)
    row.sel = Kit.Fill(skin, row, "BORDER", "inset", 0.8); row.sel:SetAllPoints(row); row.sel:Hide()
    row.face = Portrait.Build(skin, row, 32, Kit); row.face:SetPoint("LEFT", row, "LEFT", 8, 0)
    row.name = Kit.Text(skin, row, 14, "text"); row.name:SetPoint("TOPLEFT", row, "TOPLEFT", 48, -6)
    row.sub = Kit.Text(skin, row, 11, "muted"); row.sub:SetPoint("TOPLEFT", row, "TOPLEFT", 48, -25)
    row.watch = Kit.Text(skin, row, 11, "accent", "RIGHT"); row.watch:SetPoint("TOPRIGHT", row, "TOPRIGHT", -10, -8)
    row.age = Kit.Text(skin, row, 10, "muted", "RIGHT"); row.age:SetPoint("BOTTOMRIGHT", row, "BOTTOMRIGHT", -10, 6)
    row:SetScript("OnClick", function(self) if self.item then selected = self.item.id; W.Refresh() end end)
end

local function fill(row, e)
    row.sel:SetShown(selected == e.id)
    row.face:Set(e.race, e.class, e.sex, e.name, P.Redacting())
    local w = row:GetWidth() - 48 - 110
    Kit.Fit(row.name, who(e.name), w)
    local bits = {}
    if e.level then bits[#bits + 1] = "Lv " .. e.level end
    if e.class then bits[#bits + 1] = e.class end
    if e.race then bits[#bits + 1] = e.race end
    if e.lastZone then bits[#bits + 1] = tostring(where(e.lastZone)) end
    Kit.Fit(row.sub, #bits > 0 and table.concat(bits, "  -  ") or "Identity not observed", w)
    row.watch:SetText(e.watchlisted and "WATCHING" or "")
    local age = e.age or P.AgeOf(e.lastSeenAt)
    row.age:SetText(age and (Kit.Age(age) .. " ago") or "")
end

local function current()
    if not snap then return nil end
    for _, e in ipairs(snap.enemies.rows) do if e.id == selected then return e end end
end

local function renderFoot()
    local e = current()
    if not e then
        foot.l1:SetText("Select a player to see their dossier."); foot.l2:SetText(""); foot.l3:SetText(""); foot.l4:SetText("")
    else
        foot.l1:SetText(tostring(who(e.name)) .. (e.realm and ("  -  " .. e.realm) or "") .. (e.faction and ("  -  " .. e.faction) or ""))
        foot.l2:SetText((e.lastZone and ("Last seen in " .. tostring(where(e.lastZone))) or "Last seen: unknown")
            .. (e.lastEvidence and ("  (" .. (EVID[e.lastEvidence] or e.lastEvidence) .. ")") or ""))
        local enc = {}
        for i, x in ipairs(e.encounters) do
            if i <= 3 then enc[#enc + 1] = (x.zone and tostring(where(x.zone)) or "unknown zone") .. (x.at and P.AgeOf(x.at) and (" " .. Kit.Age(P.AgeOf(x.at)) .. " ago") or "") end
        end
        foot.l3:SetText(#enc > 0 and ("Encounters: " .. table.concat(enc, "; ")) or "No encounters recorded.")
        foot.l4:SetText(e.privateNote and ("Private note: " .. tostring(P.Redact(e.privateNote, "name"))) or "No private note. Notes stay on this client.")
    end
    foot.watch:SetLabel(e and e.watchlisted and "Unwatch" or "Watch")
    foot.watch:SetEnabledState(e ~= nil, "Select a player first.")
    foot.save:SetEnabledState(e ~= nil, "Select a player first.")
    foot.clear:SetEnabledState(e and e.privateNote ~= nil, "No note to clear.")
end

function T.build(p)
    pane = p
    chips = W.Chips(p, 0, 0, { { "all", "All seen" }, { "watch", "Watchlist" } }, function(k)
        q.watchlisted = k == "watch"; q.offset = 0; selected = nil; W.Refresh()
    end)
    local search = Kit.Input(skin, p, 240, 26, "Search name, class, race or zone", nil, 40)
    search:SetPoint("TOPRIGHT", p, "TOPRIGHT", 0, 0)
    search.onChange = function(t) q.query = t; q.offset = 0; W.Refresh() end
    panel = W.Panel(p, 0, 34, G.contentW, G.contentH - 34 - FOOT_H - 8)
    local listH = G.contentH - 34 - FOOT_H - 8 - 12 - 28
    list = List.New(skin, panel, Kit, { rowH = ROW_H, gap = 2, build = build, fill = fill })
    list:SetPoint("TOPLEFT", panel, "TOPLEFT", 6, -6); list:SetWidth(G.contentW - 12); list:SetViewHeight(listH)
    pager = W.Pager(panel, 0, 0, function(o) q.offset = o; W.Refresh() end)

    foot = W.Panel(p, 0, G.contentH - FOOT_H, G.contentW, FOOT_H)
    foot.l1 = Kit.Text(skin, foot, 13, "text"); foot.l1:SetPoint("TOPLEFT", foot, "TOPLEFT", 12, -8); foot.l1:SetWidth(G.contentW - 24)
    foot.l2 = Kit.Text(skin, foot, 11, "muted"); foot.l2:SetPoint("TOPLEFT", foot, "TOPLEFT", 12, -28); foot.l2:SetWidth(G.contentW - 24)
    foot.l3 = Kit.Text(skin, foot, 11, "muted"); foot.l3:SetPoint("TOPLEFT", foot, "TOPLEFT", 12, -46); foot.l3:SetWidth(G.contentW - 24)
    foot.l4 = Kit.Text(skin, foot, 11, "muted"); foot.l4:SetPoint("TOPLEFT", foot, "TOPLEFT", 12, -64); foot.l4:SetWidth(G.contentW - 24)
    foot.watch = Kit.Button(skin, foot, "Watch", 80, 26, function()
        local e = current(); if e then W.Do(e.watchlisted and "unwatch-enemy" or "watch-enemy", e.name) end
    end, "primary")
    foot.watch:SetPoint("BOTTOMLEFT", foot, "BOTTOMLEFT", 12, 12)
    foot.note = Kit.Input(skin, foot, 300, 26, "Private note (this client only)", nil, 120); foot.note:SetPoint("LEFT", foot.watch, "RIGHT", 14, 0)
    foot.save = Kit.Button(skin, foot, "Save note", 80, 26, function()
        local e, t = current(), foot.note:GetText() or ""
        if not e then return end
        if t == "" then W.Notice("Type a note first."); return end
        if W.Do("set-enemy-note", e.name .. "|" .. t, "Note saved on this client.") then foot.note:Reset() end
    end)
    foot.save:SetPoint("LEFT", foot.note, "RIGHT", 6, 0)
    foot.clear = Kit.Button(skin, foot, "Clear", 60, 26, function()
        local e = current(); if e then W.Do("clear-enemy-note", e.name, "Note cleared.") end
    end)
    foot.clear:SetPoint("LEFT", foot.save, "RIGHT", 6, 0)
end

function T.query() return { enemyQuery = q.query, watchlisted = q.watchlisted, offset = q.offset, limit = 25 } end
function T.badge(s) return s.enemies.total > 0 and tostring(s.enemies.total) or "" end

function T.render(s)
    snap = s
    chips:Select(q.watchlisted and "watch" or "all")
    list:SetItems(s.enemies.rows)
    pager:Set(s.enemies, #s.enemies.rows)
    panel.empty:SetText(#s.enemies.rows > 0 and "" or (s.ready and (q.query ~= "" and "No player matches that search." or q.watchlisted and "Your watchlist is empty." or "No enemies recorded yet.\nPlayers you target or fight appear here.") or (s.note or "Waiting for the engine.")))
    panel.empty:SetShown(#s.enemies.rows == 0)
    renderFoot()
end

W.RegisterTab(T)
