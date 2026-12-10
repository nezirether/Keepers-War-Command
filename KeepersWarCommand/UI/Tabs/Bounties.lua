-- Bounties tab: guild bounty ledger. Pledges are promises and payouts are player-reported;
-- the screen never claims a verified gold transfer.
local _, ns = ...
local W, Kit, P, List, Portrait = ns.WarRoom, ns.Kit, ns.Presenter, ns.List, ns.Portrait
local skin, G = W.skin, W.geometry
local T = { key = "bounties" }
local who, where = W.who, W.where
local q = { view = "active", query = "", offset = 0 }
local selected
local pane, chips, panel, list, pager, foot, snap
local ROW_H, FOOT_H = 50, 124
local EVIDENCE_LABEL = { observed = "observed", confirmed = "confirmed", inferred = "inferred", reported = "reported" }
local STATUS_LABEL = { active = "", claim_reported = "CLAIM REPORTED", closed = "CLOSED", cancelled = "CANCELLED", expired = "EXPIRED" }

local function gold(text)
    local n = tonumber((text or ""):match("^%s*(%d+)%s*$"))
    return n and n * 10000 or nil
end

local function build(row)
    row.bg = Kit.Fill(skin, row, "BACKGROUND", "row"); row.bg:SetAllPoints(row)
    row.sel = Kit.Fill(skin, row, "BORDER", "inset", 0.8); row.sel:SetAllPoints(row); row.sel:Hide()
    row.face = Portrait.Build(skin, row, 36, Kit); row.face:SetPoint("LEFT", row, "LEFT", 8, 0)
    row.name = Kit.Text(skin, row, 14, "text"); row.name:SetPoint("TOPLEFT", row, "TOPLEFT", 52, -8)
    row.sub = Kit.Text(skin, row, 11, "muted"); row.sub:SetPoint("TOPLEFT", row, "TOPLEFT", 52, -28)
    row.reward = Kit.Text(skin, row, 13, "accent", "RIGHT"); row.reward:SetPoint("TOPRIGHT", row, "TOPRIGHT", -10, -8)
    row.tag = Kit.Text(skin, row, 10, "muted", "RIGHT"); row.tag:SetPoint("BOTTOMRIGHT", row, "BOTTOMRIGHT", -10, 8)
    row:SetScript("OnClick", function(self) if self.item then selected = self.item.id; W.Refresh() end end)
    Kit.Tip(row, function(self)
        local b = self.item; if not b then return nil end
        return { who(b.target), (EVIDENCE_LABEL[b.evidence] or "reported") .. " sighting", b.zone and tostring(where(b.zone)) or "No sighting yet",
            "Pledges are promises. Payouts are reported by players, not verified." }
    end)
end

local function fill(row, b)
    row.sel:SetShown(selected == b.id)
    row.face:Set(b.race, b.class, b.sex, b.target, P.Redacting())
    local w = row:GetWidth() - 52 - 150
    Kit.Fit(row.name, who(b.target), w)
    local bits = {}
    if b.level then bits[#bits + 1] = "Lv " .. b.level end
    if b.class then bits[#bits + 1] = b.class end
    if b.zone then bits[#bits + 1] = tostring(where(b.zone)) end
    if b.seenAge then bits[#bits + 1] = Kit.Age(b.seenAge) .. " ago" end
    Kit.Fit(row.sub, #bits > 0 and table.concat(bits, "  -  ") or "No sighting yet", w)
    row.reward:SetText(b.reward or "")
    local pledged = Kit.Money(b.totalPledgedCopper)
    local tag = (b.mine and "YOUR BOUNTY" or STATUS_LABEL[b.status] or b.status:upper())
    if pledged and b.totalPledgedCopper and b.totalPledgedCopper > 0 then tag = (tag ~= "" and (tag .. "  -  ") or "") .. pledged .. " pledged" end
    row.tag:SetText(tag)
end

local function selectedBounty()
    if not snap then return nil end
    for _, b in ipairs(snap.bounties) do if b.id == selected then return b end end
end

local function renderFoot()
    local b = selectedBounty()
    local active = b and b.status == "active"
    if not b then
        foot.l1:SetText("Select a bounty."); foot.l2:SetText(""); foot.l3:SetText("Pledges are promises; no payment is sent or verified by this addon.")
    else
        foot.l1:SetText(tostring(who(b.target)) .. (b.reward and ("  -  reward " .. b.reward) or ""))
        local c = {}
        for i = 1, math.min(3, #b.contributors) do c[#c + 1] = tostring(who(b.contributors[i].member)) .. " " .. (Kit.Money(b.contributors[i].copper) or "") end
        foot.l2:SetText(#c > 0 and ("Pledged by: " .. table.concat(c, ", ") .. (#b.contributors > 3 and (" +" .. (#b.contributors - 3)) or "")) or "No pledges recorded.")
        local s = {}
        if b.claimant then s[#s + 1] = "claimed by " .. tostring(who(b.claimant)) end
        if b.claimStatus then s[#s + 1] = "claim " .. b.claimStatus:lower():gsub("_", " ") end
        if b.payoutStatus then s[#s + 1] = "payout " .. b.payoutStatus:lower():gsub("_", " ") end
        foot.l3:SetText(#s > 0 and (table.concat(s, "  -  ") .. "  (player-reported)") or "Pledges are promises; no payment is sent or verified by this addon.")
    end
    foot.claim:SetEnabledState(active, active and nil or "Select an active bounty.")
    foot.pledge:SetEnabledState(active, active and nil or "Select an active bounty.")
    foot.close:SetEnabledState(b and b.mine and active, "Only the bounty owner can close it.")
end

function T.build(p)
    pane = p
    chips = W.Chips(p, 0, 0, { { "active", "Active" }, { "mine", "Mine" }, { "history", "History" } }, function(k)
        q.view = k; q.offset = 0; selected = nil; W.Refresh()
    end)
    local search = Kit.Input(skin, p, 220, 26, "Search target", nil, 40)
    search:SetPoint("TOPRIGHT", p, "TOPRIGHT", 0, 0)
    search.onChange = function(t) q.query = t; q.offset = 0; W.Refresh() end
    panel = W.Panel(p, 0, 34, G.contentW, G.contentH - 34 - FOOT_H - 8)
    local listH = G.contentH - 34 - FOOT_H - 8 - 12 - 28
    list = List.New(skin, panel, Kit, { rowH = ROW_H, gap = 2, build = build, fill = fill })
    list:SetPoint("TOPLEFT", panel, "TOPLEFT", 6, -6); list:SetWidth(G.contentW - 12); list:SetViewHeight(listH)
    pager = W.Pager(panel, 0, 0, function(o) q.offset = o; W.Refresh() end)

    foot = W.Panel(p, 0, G.contentH - FOOT_H, G.contentW, FOOT_H)
    foot.l1 = Kit.Text(skin, foot, 13, "text"); foot.l1:SetPoint("TOPLEFT", foot, "TOPLEFT", 12, -8); foot.l1:SetWidth(G.contentW - 24)
    foot.l2 = Kit.Text(skin, foot, 11, "muted"); foot.l2:SetPoint("TOPLEFT", foot, "TOPLEFT", 12, -26); foot.l2:SetWidth(G.contentW - 24)
    foot.l3 = Kit.Text(skin, foot, 11, "muted"); foot.l3:SetPoint("TOPLEFT", foot, "TOPLEFT", 12, -42); foot.l3:SetWidth(G.contentW - 24)
    foot.claim = Kit.Button(skin, foot, "Claim kill", 90, 26, function()
        local b = selectedBounty(); if b then W.Do("claim-bounty", b.id, "Claim reported.") end
    end, "primary")
    foot.claim:SetPoint("TOPLEFT", foot, "TOPLEFT", 12, -62)
    foot.amount = Kit.Input(skin, foot, 70, 26, "gold", nil, 6); foot.amount:SetPoint("LEFT", foot.claim, "RIGHT", 14, 0)
    foot.pledge = Kit.Button(skin, foot, "Pledge", 70, 26, function()
        local b, c = selectedBounty(), gold(foot.amount:GetText())
        if not c and (foot.amount:GetText() or "") ~= "0" then W.Notice("Enter whole gold to pledge. 0 withdraws your pledge."); return end
        if b then W.Do("pledge-bounty", b.id .. "|" .. (c or 0), "Pledge recorded."); foot.amount:Reset() end
    end)
    foot.pledge:SetPoint("LEFT", foot.amount, "RIGHT", 4, 0)
    foot.close = Kit.Button(skin, foot, "Close bounty", 100, 26, function()
        local b = selectedBounty(); if b then W.Do("close-bounty", b.id .. "|CLOSED", "Bounty closed.") end
    end)
    foot.close:SetPoint("TOPRIGHT", foot, "TOPRIGHT", -12, -62)
    foot.newLabel = Kit.Text(skin, foot, 11, "muted"); foot.newLabel:SetPoint("TOPLEFT", foot, "TOPLEFT", 12, -96); foot.newLabel:SetText("NEW BOUNTY")
    foot.target = Kit.Input(skin, foot, 170, 22, "Target name", nil, 40); foot.target:SetPoint("LEFT", foot.newLabel, "RIGHT", 12, 0)
    foot.reward = Kit.Input(skin, foot, 70, 22, "gold", nil, 6); foot.reward:SetPoint("LEFT", foot.target, "RIGHT", 6, 0)
    foot.post = Kit.Button(skin, foot, "Post", 60, 22, function()
        local c, name = gold(foot.reward:GetText()), foot.target:GetText() or ""
        if name == "" or not c then W.Notice("Enter a target name and a whole-gold reward."); return end
        if W.Do("post-bounty", name .. "|" .. c, "Bounty posted.") then foot.target:Reset(); foot.reward:Reset() end
    end)
    foot.post:SetPoint("LEFT", foot.reward, "RIGHT", 6, 0)
end

function T.query() return { bountyView = q.view, bountyQuery = q.query, bountyOffset = q.offset, bountyLimit = 25 } end
function T.badge(s) return s.bountyPage.total > 0 and tostring(s.bountyPage.total) or "" end

function T.render(s)
    snap = s
    chips:Select(q.view)
    list:SetItems(s.bounties)
    pager:Set(s.bountyPage, #s.bounties)
    panel.empty:SetText(#s.bounties > 0 and "" or (s.ready and (q.query ~= "" and "No bounty matches that name." or "No bounties here.\nPost one on an enemy the guild should hunt.") or (s.note or "Waiting for the engine.")))
    panel.empty:SetShown(#s.bounties == 0)
    renderFoot()
end

W.RegisterTab(T)
