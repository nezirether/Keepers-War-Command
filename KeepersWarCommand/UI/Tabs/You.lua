-- You tab: your own combat record and the local preferences. Counts are what the client
-- reported; an unnamed opponent stays unnamed.
local _, ns = ...
local W, Kit, P, List = ns.WarRoom, ns.Kit, ns.Presenter, ns.List
local skin, G = W.skin, W.geometry
local T = { key = "you" }
local who = W.who
local stats, feed, prefs, snap = {}, nil, {}, nil
local LEFT_W = 316
local CTX = { WORLD = "World", BATTLEGROUND = "Battleground", ARENA = "Arena", INSTANCE = "Instance", UNKNOWN = "Unknown context" }
local STAT = {
    { "worldKills", "World kills" }, { "worldHonorKills", "World HK" }, { "currentWorldKillStreak", "Streak" },
    { "bestWorldKillStreak", "Best streak" }, { "deaths", "Deaths" }, { "battlegroundKills", "Battleground" },
}
-- scope: this client, guild-shared, or saved-but-not-applied (the engine says these three are incomplete).
local PREFS = {
    { "shareOwnLocation", "Share my location with calls", "GUILD" },
    { "shareDeathAlerts", "Share my World deaths", "GUILD" },
    { "shareEnemySightings", "Share enemy sightings (needs location)", "GUILD" },
    { "streamerMode", "Streamer Mode: hide names and zones", "LOCAL" },
    { "quietMode", "Quiet mode: no urgent pop-ups", "LOCAL" },
    { "urgentSound", "Play a sound on urgent alerts", "LOCAL" },
    { "deferNonUrgentDuringCombat", "Hold non-urgent alerts in combat", "SAVED" },
    { "allKillsAlerts", "Alert on all kills", "SAVED" },
    { "honorableKillsOnly", "Honorable kills only", "SAVED" },
}
local SCOPE = { GUILD = "SHARED WITH GUILD", LOCAL = "THIS CLIENT", SAVED = "SAVED - NOT APPLIED YET" }

local function buildFeed(row)
    row.bg = Kit.Fill(skin, row, "BACKGROUND", "row"); row.bg:SetAllPoints(row)
    row.stripe = Kit.Fill(skin, row, "OVERLAY", "good"); row.stripe:SetPoint("TOPLEFT"); row.stripe:SetPoint("BOTTOMLEFT"); row.stripe:SetWidth(3)
    row.a = Kit.Text(skin, row, 12, "text"); row.a:SetPoint("TOPLEFT", row, "TOPLEFT", 12, -6)
    row.b = Kit.Text(skin, row, 10, "muted"); row.b:SetPoint("TOPLEFT", row, "TOPLEFT", 12, -22)
end
local function fillFeed(row, c)
    Kit.Paint(row.stripe, Kit.tones[c.kind == "death" and "danger" or "good"], 1)
    local w = row:GetWidth() - 24
    Kit.Fit(row.a, (c.kind == "death" and "Fell" or "Kill") .. " - " .. (c.opponent and tostring(who(c.opponent)) or (c.kind == "death" and "killer not identified" or "opponent not named")), w)
    local age = P.AgeOf(c.observedAt)
    local bits = { CTX[c.context] or "Unknown context" }
    if c.honorObserved then bits[#bits + 1] = "honor" end
    if c.revenge then bits[#bits + 1] = "revenge" end
    if c.avengedGuildmate then bits[#bits + 1] = "avenged a guildmate" end
    if age then bits[#bits + 1] = Kit.Age(age) .. " ago" end
    Kit.Fit(row.b, table.concat(bits, "  -  "), w)
end

local function setPref(key)
    local on = snap and snap.settings[key] == true
    W.Do("set-preference", key .. "=" .. (on and "off" or "on"))
end

function T.build(p)
    for i, d in ipairs(STAT) do
        local col, rowi = (i - 1) % 3, math.floor((i - 1) / 3)
        local cw = math.floor((LEFT_W - 2 * 6) / 3)
        local box = W.Panel(p, col * (cw + 6), rowi * 58, cw, 52)
        box.n = Kit.Text(skin, box, 20, "text", "CENTER"); box.n:SetPoint("TOP", box, "TOP", 0, -8); box.n:SetWidth(cw)
        box.l = Kit.Text(skin, box, 10, "muted", "CENTER"); box.l:SetPoint("BOTTOM", box, "BOTTOM", 0, 7); box.l:SetWidth(cw); box.l:SetText(d[2]:upper())
        stats[d[1]] = box
    end
    local fp = W.Panel(p, 0, 122, LEFT_W, G.contentH - 122)
    fp.title = Kit.Text(skin, fp, 11, "accent"); fp.title:SetPoint("TOPLEFT", fp, "TOPLEFT", 10, -9); fp.title:SetText("RECENT COMBAT")
    feed = List.New(skin, fp, Kit, { rowH = 40, gap = 2, build = buildFeed, fill = fillFeed })
    feed:SetPoint("TOPLEFT", fp, "TOPLEFT", 6, -28); feed:SetWidth(LEFT_W - 12); feed:SetViewHeight(G.contentH - 122 - 34)
    T.feedPanel = fp
    local rp = W.Panel(p, LEFT_W + 10, 0, G.contentW - LEFT_W - 10, G.contentH)
    rp.title = Kit.Text(skin, rp, 11, "accent"); rp.title:SetPoint("TOPLEFT", rp, "TOPLEFT", 10, -9); rp.title:SetText("PREFERENCES")
    local rw = G.contentW - LEFT_W - 10
    for i, d in ipairs(PREFS) do
        local y = 30 + (i - 1) * 46
        local row = CreateFrame("Frame", nil, rp); row:SetSize(rw - 12, 42); row:SetPoint("TOPLEFT", rp, "TOPLEFT", 6, -y)
        row.bg = Kit.Fill(skin, row, "BACKGROUND", "row"); row.bg:SetAllPoints(row)
        row.l = Kit.Text(skin, row, 12, "text"); row.l:SetPoint("TOPLEFT", row, "TOPLEFT", 10, -7); row.l:SetText(d[2]); row.l:SetWidth(rw - 12 - 90)
        row.s = Kit.Text(skin, row, 9, "muted"); row.s:SetPoint("TOPLEFT", row, "TOPLEFT", 10, -25); row.s:SetText(SCOPE[d[3]])
        row.t = Kit.Button(skin, row, "Off", 56, 26, function() setPref(d[1]) end)
        row.t:SetPoint("RIGHT", row, "RIGHT", -8, 0)
        prefs[d[1]] = row
    end
end

function T.badge() return "" end

function T.render(s)
    snap = s
    local cs = s.combatStats
    for _, d in ipairs(STAT) do
        local v = cs and cs[d[1]]
        stats[d[1]].n:SetText(v ~= nil and tostring(v) or "-")
    end
    feed:SetItems(s.personalCombat)
    T.feedPanel.empty:SetText(#s.personalCombat > 0 and "" or (s.ready and "No combat recorded yet.\nHonor kills and deaths you take part in appear here." or (s.note or "Waiting for the engine.")))
    T.feedPanel.empty:SetShown(#s.personalCombat == 0)
    for _, d in ipairs(PREFS) do
        local on = s.settings[d[1]] == true
        local row = prefs[d[1]]
        row.t:SetLabel(on and "On" or "Off")
        row.t:SetEnabledState(s.settingsKnown == true and not s.preview, s.preview and "Preview data only." or "Settings need the engine.")
        row.t:SetSelected(on)
    end
end

W.RegisterTab(T)
