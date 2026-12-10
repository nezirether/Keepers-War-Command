-- Ranks tab: your World PvP standing and the guild leaderboard. World PvP only by default;
-- battleground and all-context counts are separate views, never summed into World standing.
local _, ns = ...
local W, Kit, P, List = ns.WarRoom, ns.Kit, ns.Presenter, ns.List
local skin, G = W.skin, W.geometry
local T = { key = "ranks" }
local who = W.who
local q = { period = "weekly", faction = nil, offset = 0 }
local card, chips, fchips, panel, list, pager, snap
local ROW_H, CARD_H = 30, 116
local PERIOD_NOTE = {
    weekly = "World PvP honorable kills this week (KWC Monday UTC week).",
    lifetime = "World PvP honorable kills KWC has observed.",
    alltime = "Honor messages in every context. Not World standing.",
    battleground = "Verified battleground kills only. Not World standing.",
}

local function build(row)
    row.bg = Kit.Fill(skin, row, "BACKGROUND", "row"); row.bg:SetAllPoints(row)
    row.pos = Kit.Text(skin, row, 13, "accent", "CENTER"); row.pos:SetPoint("LEFT", row, "LEFT", 6, 0); row.pos:SetWidth(40)
    row.name = Kit.Text(skin, row, 13, "text"); row.name:SetPoint("LEFT", row, "LEFT", 54, 0)
    row.tier = Kit.Text(skin, row, 11, "accent", "RIGHT"); row.tier:SetPoint("RIGHT", row, "RIGHT", -120, 0)
    row.hk = Kit.Text(skin, row, 13, "text", "RIGHT"); row.hk:SetPoint("RIGHT", row, "RIGHT", -12, 0); row.hk:SetWidth(100)
end

local function fill(row, r)
    row.pos:SetText(r.position and ("#" .. r.position) or "-")
    Kit.Fit(row.name, who(r.member) .. (r.faction and ("  (" .. r.faction .. ")") or ""), row:GetWidth() - 54 - 230)
    row.tier:SetText(r.prestigeTier or "")
    row.hk:SetText(r.hk .. " HK")
end

function T.build(p)
    card = W.Panel(p, 0, 0, G.contentW, CARD_H)
    card.badge = Kit.Fill(skin, card, "ARTWORK", "inset"); card.badge:SetSize(76, 76); card.badge:SetPoint("TOPLEFT", card, "TOPLEFT", 14, -14)
    card.badgeText = Kit.Text(skin, card, 22, "text", "CENTER"); card.badgeText:SetPoint("CENTER", card.badge, "CENTER")
    card.big = Kit.Text(skin, card, 20, "text"); card.big:SetPoint("TOPLEFT", card, "TOPLEFT", 106, -14)
    card.l1 = Kit.Text(skin, card, 12, "muted"); card.l1:SetPoint("TOPLEFT", card, "TOPLEFT", 106, -42)
    card.l2 = Kit.Text(skin, card, 12, "muted"); card.l2:SetPoint("TOPLEFT", card, "TOPLEFT", 106, -60)
    card.l3 = Kit.Text(skin, card, 11, "muted"); card.l3:SetPoint("TOPLEFT", card, "TOPLEFT", 106, -80)
    card.l4 = Kit.Text(skin, card, 11, "muted"); card.l4:SetPoint("TOPLEFT", card, "TOPLEFT", 106, -96)
    for _, f in ipairs({ card.l1, card.l2, card.l3, card.l4, card.big }) do f:SetWidth(G.contentW - 120) end

    chips = W.Chips(p, 0, CARD_H + 8, { { "weekly", "Weekly" }, { "lifetime", "Lifetime" }, { "alltime", "All contexts", 100 }, { "battleground", "Battlegrounds", 104 } }, function(k)
        q.period = k; q.offset = 0; W.Refresh()
    end)
    fchips = W.Chips(p, G.contentW - 3 * 84 - 8, CARD_H + 8, { { "any", "Both" }, { "Horde", "Horde" }, { "Alliance", "Alliance" } }, function(k)
        q.faction = k ~= "any" and k or nil; q.offset = 0; W.Refresh()
    end)
    local top = CARD_H + 8 + 34
    panel = W.Panel(p, 0, top, G.contentW, G.contentH - top)
    list = List.New(skin, panel, Kit, { rowH = ROW_H, gap = 2, build = build, fill = fill })
    list:SetPoint("TOPLEFT", panel, "TOPLEFT", 6, -6); list:SetWidth(G.contentW - 12); list:SetViewHeight(G.contentH - top - 12 - 28)
    pager = W.Pager(panel, 0, 0, function(o) q.offset = o; W.Refresh() end)
    panel.note = Kit.Text(skin, panel, 10, "muted"); panel.note:SetPoint("BOTTOMLEFT", panel, "BOTTOMLEFT", 10, 9)
end

function T.query() return { rankPeriod = q.period, rankFaction = q.faction, rankOffset = q.offset, rankLimit = 25 } end
function T.badge(s)
    local r = s.rank
    return r and r.weekly and r.weekly.position and ("#" .. r.weekly.position) or ""
end

local function renderCard(r)
    if not r or r.available == false then
        card.badgeText:SetText("-"); card.big:SetText("Rank unavailable")
        card.l1:SetText(r and r.reason or "No World PvP stats yet.")
        card.l2:SetText(""); card.l3:SetText("Battlegrounds are never counted in World standing."); card.l4:SetText("")
        return
    end
    local wk, lt = r.weekly, r.lifetime
    card.badgeText:SetText(wk and wk.position and ("#" .. wk.position) or "-")
    card.big:SetText(wk and wk.position and ("Weekly #" .. wk.position .. (wk.of and (" of " .. wk.of) or "")) or "Not ranked this week")
    card.l1:SetText(wk and wk.hk and (wk.hk .. " World PvP honorable kills this week" .. (r.weeklyTier and ("  -  " .. r.weeklyTier) or "")) or "No weekly kills recorded")
    card.l2:SetText(lt and lt.hk and (lt.hk .. " lifetime" .. (lt.position and ("  -  #" .. lt.position .. (lt.of and (" of " .. lt.of) or "")) or "") .. (r.lifetimeTier and ("  -  " .. r.lifetimeTier) or "")) or "")
    local bg, ac = r.battleground, r.allContext
    card.l3:SetText("Separate, not World standing:  battlegrounds " .. (bg and bg.honorKills or "?") .. " HK  -  all contexts " .. (ac and ac.honorKills or "?") .. " HK")
    card.l4:SetText((r.honorTitle and ("Game honor rank: " .. r.honorTitle) or (r.honorRank and ("Game honor rank " .. r.honorRank) or "Game honor rank not reported"))
        .. "  -  addon standing, not your in-game rank" .. (r.stale and "  -  last known values" or ""))
end

function T.render(s)
    snap = s
    renderCard(s.rank)
    chips:Select(q.period); fchips:Select(q.faction or "any")
    list:SetItems(s.rankings.rows)
    pager:Set(s.rankings, #s.rankings.rows)
    panel.note:SetText(PERIOD_NOTE[q.period] or "")
    panel.empty:SetText(#s.rankings.rows > 0 and "" or (s.ready and "No standings yet.\nGuildmates share their own World PvP totals as they earn them." or (s.note or "Waiting for the engine.")))
    panel.empty:SetShown(#s.rankings.rows == 0)
end

W.RegisterTab(T)
