-- Guild tab: roster with addon status, guild-reported deaths, recruitment records (manual, 72h
-- cooldown) and local allied intent. Absence of an addon sighting never means "not using KWC".
local _, ns = ...
local W, Kit, P, List = ns.WarRoom, ns.Kit, ns.Presenter, ns.List
local skin, G = W.skin, W.geometry
local T = { key = "guild" }
local who = W.who
local sub = "roster"
local panel, chips, lists, foot, snap
local FOOT_H = 40
local STATUS = { ["seen-recently"] = "KWC seen recently", ["seen-stale"] = "KWC seen earlier", ["not-observed"] = "not observed" }

local function rowBase(row)
    row.bg = Kit.Fill(skin, row, "BACKGROUND", "row"); row.bg:SetAllPoints(row)
    row.a = Kit.Text(skin, row, 13, "text"); row.a:SetPoint("LEFT", row, "LEFT", 12, 0)
    row.b = Kit.Text(skin, row, 11, "muted", "RIGHT"); row.b:SetPoint("RIGHT", row, "RIGHT", -12, 0)
end

local function fillRoster(row, m)
    Kit.Fit(row.a, who(m.name) .. "   " .. (m.level and ("Lv " .. m.level .. " ") or "") .. (m.class or "") .. (m.rankName and ("  -  " .. m.rankName) or ""), row:GetWidth() - 200)
    row.b:SetText(STATUS[m.addonStatus] or "no addon sighting")
end

local function fillDeath(row, d)
    Kit.Fit(row.a, who(d.member) .. " reported a World death", row:GetWidth() - 120)
    local age = P.AgeOf(d.observedAt)
    row.b:SetText((d.mine and "YOU  -  " or "") .. (age and (Kit.Age(age) .. " ago") or ""))
end

local function buildRecruit(row)
    rowBase(row)
    row.remove = Kit.Button(skin, row, "Remove", 66, 24, function()
        local r = row.item; if r and r.dnc then W.Do("recruit-dnc-remove", r.target, "DNC entry removed.") end
    end)
    row.remove:SetPoint("RIGHT", row, "RIGHT", -8, 0)
    row.b:ClearAllPoints(); row.b:SetPoint("RIGHT", row.remove, "LEFT", -10, 0)
end
local function fillRecruit(row, r)
    Kit.Fit(row.a, who(r.target), row:GetWidth() - 260)
    local age = P.AgeOf(r.at)
    row.b:SetText((r.dnc and "DO NOT CONTACT" or "CONTACTED") .. (r.member and ("  -  by " .. tostring(who(r.member))) or "") .. (age and ("  -  " .. Kit.Age(age) .. " ago") or ""))
    row.remove:SetShown(r.dnc == true)
end

local function fillAllied(row, i)
    Kit.Fit(row.a, (i.guild and tostring(who(i.guild)) or "Guild") .. "  -  " .. (i.scope or "scope unknown"), row:GetWidth() - 220)
    row.b:SetText((i.status or "unavailable"):gsub("%-", " "))
end

function T.build(p)
    chips = W.Chips(p, 0, 0, { { "roster", "Roster" }, { "deaths", "Deaths" }, { "recruit", "Recruitment", 100 }, { "allied", "Allied" } }, function(k) sub = k; W.Refresh() end)
    panel = W.Panel(p, 0, 34, G.contentW, G.contentH - 34 - FOOT_H - 8)
    local h = G.contentH - 34 - FOOT_H - 8 - 12
    panel.note = Kit.Text(skin, panel, 11, "muted"); panel.note:SetPoint("TOPLEFT", panel, "TOPLEFT", 12, -8); panel.note:SetWidth(G.contentW - 24)
    lists = {}
    local defs = { roster = { 34, rowBase, fillRoster }, deaths = { 34, rowBase, fillDeath }, recruit = { 34, buildRecruit, fillRecruit }, allied = { 34, rowBase, fillAllied } }
    for key, d in pairs(defs) do
        local l = List.New(skin, panel, Kit, { rowH = d[1], gap = 2, build = d[2], fill = d[3] })
        l:SetPoint("TOPLEFT", panel, "TOPLEFT", 6, -28); l:SetWidth(G.contentW - 12); l:SetViewHeight(h - 22)
        lists[key] = l
    end
    foot = W.Panel(p, 0, G.contentH - FOOT_H, G.contentW, FOOT_H)
    foot.input = Kit.Input(skin, foot, 220, 26, "Player name", nil, 40); foot.input:SetPoint("LEFT", foot, "LEFT", 12, 0)
    foot.contact = Kit.Button(skin, foot, "Log contact", 96, 26, function()
        local t = foot.input:GetText() or ""; if t == "" then W.Notice("Type a player name first."); return end
        if W.Do("recruit-contact", t, "Contact logged. Recruiting stays manual.") then foot.input:Reset() end
    end, "primary")
    foot.contact:SetPoint("LEFT", foot.input, "RIGHT", 8, 0)
    foot.dnc = Kit.Button(skin, foot, "Add DNC", 84, 26, function()
        local t = foot.input:GetText() or ""; if t == "" then W.Notice("Type a player name first."); return end
        if W.Do("recruit-dnc-add", t, "Added to the guild do-not-contact list.") then foot.input:Reset() end
    end)
    foot.dnc:SetPoint("LEFT", foot.contact, "RIGHT", 6, 0)
    foot.note = Kit.Text(skin, foot, 10, "muted", "RIGHT"); foot.note:SetPoint("RIGHT", foot, "RIGHT", -12, 0)
    foot.note:SetText("Officers only. 72-hour cooldown. Nothing is sent to the player.")
end

function T.badge(s) return s.guild.count > 0 and tostring(s.guild.count) or "" end

function T.render(s)
    snap = s
    chips:Select(sub)
    for key, l in pairs(lists) do l:SetShown(key == sub) end
    foot:SetShown(sub == "recruit")
    local items, empty, note
    if sub == "roster" then
        items = s.guild.members
        note = (s.guild.count > 0 and (s.guild.count .. " members. ") or "") .. "Addon status comes from sightings; 'not observed' does not mean the member lacks KWC."
        empty = "No guild roster available.\nJoin a guild or wait for the roster to load."
    elseif sub == "deaths" then
        items = s.deathBoard
        note = "Guild-member reported World deaths. A report is not proof of an enemy kill."
        empty = "No reported World deaths.\nMembers who share death alerts appear here."
    elseif sub == "recruit" then
        items = {}
        for _, c in ipairs(s.recruitment.contacts) do items[#items + 1] = { target = c.target, at = c.at, member = c.member } end
        for _, d in ipairs(s.recruitment.dnc) do items[#items + 1] = { target = d.target, at = d.at, member = d.member, dnc = true } end
        note = "Shared guild records. Contact is always manual; KWC never whispers or invites."
        empty = "No contact or do-not-contact records."
    else
        items = s.allied.intents
        note = "Local officer approvals only. Live allied operations are " .. ((s.allied.status == "transport-unavailable" or s.allied.status == "unavailable") and "unavailable" or "not verified") .. "."
        empty = s.allied.reason or "No allied intent recorded."
    end
    panel.note:SetText(note)
    lists[sub]:SetItems(items)
    panel.empty:SetText(#items > 0 and "" or (s.ready and empty or (s.note or "Waiting for the engine.")))
    panel.empty:SetShown(#items == 0)
end

W.RegisterTab(T)
