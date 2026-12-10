-- Focused War Command UI checks. Off-client fixtures: they prove layout, data handling,
-- routing and state logic only. They are NOT native Forever rendering evidence.
local Stub = dofile("tests/ui_stub.lua")
local pass, fail = 0, 0
local function check(name, ok, detail)
    if ok then pass = pass + 1; print("PASS " .. name) else fail = fail + 1; print("FAIL " .. name .. (detail and ("  -- " .. tostring(detail)) or "")) end
end
local function boot(opts)
    local env = Stub.New(opts)
    local ns, files = Stub.Load(env)
    return env, ns, files
end
local function visible(o) while o do if not o.shown then return false end o = o.parent end return true end
local function texts(env)
    local out = {}
    for _, o in ipairs(env.all) do if o.kind == "FontString" and visible(o) and o.text ~= "" then out[#out + 1] = o.text end end
    return table.concat(out, "\n")
end
local function has(env, s) return texts(env):find(s, 1, true) ~= nil end
local function button(env, label)
    for _, o in ipairs(env.all) do
        if o.kind == "Button" and o.label and o.label.text == label and visible(o) then return o end
    end
end
local function input(env, hint)
    for _, o in ipairs(env.all) do
        if o.kind == "EditBox" and o.hint and o.hint.text == hint and visible(o) then return o end
    end
end
local function click(b) assert(b, "button missing"); b.scripts.OnClick(b) end
local function type_(e, text) e:SetText(text); e.scripts.OnTextChanged(e, true) end

-- A scripted engine source: records every action and the last query, serves fixture-shaped data as live.
local function liveSource(ns, extra)
    local src = { acts = {}, queries = {} }
    function src.Snapshot(options)
        src.queries[#src.queries + 1] = options
        local s = ns.Fixtures.Snapshot()
        s.preview = false
        if extra then extra(s) end
        return s
    end
    function src.Act(a, id) src.acts[#src.acts + 1] = { a, id }; return true end
    function src.Redact(v) return v end
    return src
end
local function last(src) return src.acts[#src.acts] end

-- ===================================================================== load + no engine
local env, ns, files = boot({ faction = "Horde" })
local W, P, G, K = ns.WarRoom, ns.Presenter, ns.WarRoom.geometry, ns.Kit
local want = { "UI/Companion.lua", "UI/Tabs/Bounties.lua", "UI/Tabs/Enemies.lua", "UI/Tabs/Calls.lua", "UI/Tabs/Ranks.lua", "UI/Tabs/Guild.lua", "UI/Tabs/You.lua" }
local inToc = {}
for _, f in ipairs(files) do inToc[f] = true end
local allIn = true
for _, f in ipairs(want) do if not inToc[f] then allIn = false end end
check("every TOC Lua file loads and the new UI files are listed", allIn)
check("Core still owns the fallback slash handler", type(env.SlashCmdList.KWCNEXT) == "function")
check("six functional tabs are registered in the approved order",
    table.concat(W.order, ",") == "bounties,enemies,calls,ranks,guild,you" and #W.order == 6)
for _, key in ipairs(W.order) do
    if not W.tabs[key] then check("tab registered: " .. key, false) end
end
check("every ordered tab has a module", (function() for _, k in ipairs(W.order) do if not W.tabs[k] then return false end end return true end)())

local s0 = P.Snapshot()
check("no engine: empty snapshot, not ready, with a note", s0.ready == false and #s0.calls == 0 and s0.note ~= nil)
W.Show()
check("window opens without an engine and shows a waiting state", W.IsShown() and has(env, "Waiting"))
check("backup is disabled without an engine", W.Frame().backup.enabled == false)
for _, key in ipairs(W.order) do
    W.OpenTab(key)
    local shown = 0
    for k, pane in pairs(W.Frame().panes) do if pane.shown then shown = shown + 1 end end
    check("tab opens without an engine and exactly one pane is visible: " .. key, W.state.tab == key and shown == 1)
end
W.Hide()

-- ===================================================================== presenter validation
local bad = { Snapshot = function() return {
    ready = true,
    calls = { { id = "c1", title = "A", enemyCount = nil, status = "weird", evidence = "weird" }, "junk", { title = "no id" } },
    bounties = { { id = "b", target = "T", status = "ACTIVE", targetIdentity = { race = "Orc", class = "Rogue", level = 60 } }, { id = "x" } },
    enemies = { total = 2, hasMore = false, enemies = {
        { id = "e", name = "Foe", guid = "Player-1-SECRET", watchlisted = true, nativeIdentity = { race = "Human", class = "Mage", level = 59 } }, { name = nil } } },
    operations = { { id = "o", status = "BOGUS", title = "Op" }, "junk" },
    guild = { count = 1, members = { { name = "G", addon = { status = "not-observed" } }, {} } },
    settings = { quietMode = true, evilKey = true },
    personalCombat = { { id = "k", kind = "death", opponent = nil, context = "WORLD" }, { id = "z", kind = "x", context = "NOPE" } },
    combatStats = { kills = 3, deaths = "x" },
} end }
P.SetSource(bad)
local ps = P.Snapshot({ enemyQuery = "z" })
check("malformed calls are dropped, unknown evidence and status fall back", #ps.calls == 1 and ps.calls[1].status == "open" and ps.calls[1].evidence == "reported")
check("unknown enemy count stays nil (never invented)", ps.calls[1].enemyCount == nil)
check("bounty without a target is dropped; status lower-cased; native identity fills race and class",
    #ps.bounties == 1 and ps.bounties[1].status == "active" and ps.bounties[1].race == "Orc" and ps.bounties[1].level == 60)
check("enemy GUID never crosses the presenter boundary", #ps.enemies.rows == 1 and ps.enemies.rows[1].guid == nil and not tostring(ps.enemies.rows[1].id):find("SECRET"))
check("enemy identity comes only from the native block", ps.enemies.rows[1].race == "Human" and ps.enemies.rows[1].level == 59)
check("unknown operation status falls back and junk is dropped", #ps.operations == 1 and ps.operations[1].status == "SCHEDULED")
check("settings forward only known keys", ps.settings.quietMode == true and ps.settings.evilKey == nil and ps.settingsKnown == true)
check("unnamed opponent stays nil; unknown context stays unknown", ps.personalCombat[1].opponent == nil and ps.personalCombat[2].context == "UNKNOWN")
check("combat stats clamp bad values to zero", ps.combatStats.kills == 3 and ps.combatStats.deaths == 0)
check("roster keeps 'not observed' as a status, not an absence claim", ps.guild.members[1].addonStatus == "not-observed")
check("failing engine is contained", (function() P.SetSource({ Snapshot = function() error("boom") end }); local s = P.Snapshot(); return s.ready == false and s.note ~= nil end)())
check("action refusal returns the reason", (function() P.SetSource({ Act = function() return false, "Nope." end }); local ok, why = P.Act("accept", "x"); return ok == false and why == "Nope." end)())
check("a throwing action is contained", (function() P.SetSource({ Act = function() error("x") end }); local ok = P.Act("accept", "x"); return ok == false end)())
P.SetSource(nil)

-- ===================================================================== slash aliases
local C = ns.UICommands
local aliasesOk = true
for i, a in ipairs({ "/btwc", "/kt", "/kwc", "/wc" }) do if env["SLASH_KWCNEXT" .. i] ~= a then aliasesOk = false end end
check("all four aliases are registered on the one command", aliasesOk)
for _, alias in ipairs({ "btwc", "kt", "kwc", "wc" }) do
    W.Hide()
    env.SlashCmdList.KWCNEXT("")
    check("/" .. alias .. " opens the same War Command window", W.IsShown() and W.Frame() == env.KWCWarRoom)
end
env.SlashCmdList.KWCNEXT("")
check("the command toggles the window closed", not W.IsShown())
env.SlashCmdList.KWCNEXT("bounties"); check("/kwc bounties opens that tab", W.IsShown() and W.state.tab == "bounties")
env.SlashCmdList.KWCNEXT("you"); check("/kwc you switches tabs without a second window", W.state.tab == "you" and W.Frame() == env.KWCWarRoom)
W.Hide()
local before = #env.DEFAULT_CHAT_FRAME.messages
local okHelp = pcall(env.SlashCmdList.KWCNEXT, "help")
check("engine subcommands still reach Core (help)", okHelp and not W.IsShown())
check("no alias collisions in a clean client", #C.Collisions() == 0)
env.SlashCmdList.OTHER = function() end; env.SLASH_OTHER1 = "/wc"
local clash = C.Collisions()
check("an alias claimed by another command is detected", #clash == 1 and clash[1].alias == "/wc" and clash[1].owner == "OTHER")
env.SlashCmdList.OTHER = nil; env.SLASH_OTHER1 = nil

-- ===================================================================== scale + geometry
check("scale: roomy screen is 1, never enlarged", W.Scale(1920, 1080) == 1 and W.Scale(4000, 3000) == 1)
check("scale: small screen shrinks to fit with a margin", (function() local s = W.Scale(800, 600); return s < 1 and s >= 0.6 and G.w * s + 2 * G.margin <= 800 + 0.5 end)())
check("scale: unknown viewport is a safe fixed value", W.Scale(0, 0) == 0.85)
check("scale: tiny screen floors at 0.6", W.Scale(500, 300) == 0.6)
check("content area fits inside the window", G.contentX + G.contentW <= G.w and G.contentY + G.contentH <= G.h)

-- ===================================================================== live data on every tab
local src = liveSource(ns)
P.SetSource(src)
W.Show("bounties")
check("Bounties: rows, reward, pledged total and honesty note", has(env, "Grimshade") and has(env, "50g") and has(env, "pledged") and has(env, "Pledges are promises"))
check("Bounties: query is forwarded to the engine", (function() local q = src.queries[#src.queries]; return q and q.bountyView == "active" and q.bountyLimit == 25 end)())
W.OpenTab("enemies")
check("Enemies: dossier rows with watch state", has(env, "Grimshade") and has(env, "WATCHING") and has(env, "Silverpine Forest"))
W.OpenTab("calls")
check("Calls: active calls with evidence and unknown enemy count", has(env, "Thrall was slain") and has(env, "ENEMY COUNT UNKNOWN") and has(env, "OBSERVED"))
W.state.subview = "ops"; W.Refresh()
check("Calls: operations list shows kind, status and responses", has(env, "Tarren Mill defense") and has(env, "SCHEDULED") and has(env, "7 responses"))
W.state.subview = "calls"
W.OpenTab("ranks")
check("Ranks: World standing card is separate from battlegrounds and game honor rank", has(env, "Weekly #3 of 24") and has(env, "Separate, not World standing") and has(env, "Game honor rank: Knight-Captain"))
check("Ranks: leaderboard rows with prestige tier", has(env, "Sylvanas") and has(env, "R14") and has(env, "201 HK"))
W.OpenTab("guild")
check("Guild roster: members with addon status and honest caveat", has(env, "Thrall") and has(env, "not observed") and has(env, "does not mean the member lacks KWC"))
W.OpenTab("you")
check("You: combat stats, feed and preferences with scope labels", has(env, "RECENT COMBAT") and has(env, "SHARED WITH GUILD") and has(env, "THIS CLIENT") and has(env, "SAVED - NOT APPLIED YET"))
check("You: unnamed killer is shown as not identified", has(env, "killer not identified"))
check("every tab pane exists and only the active one is visible", (function()
    local n = 0
    for _, pane in pairs(W.Frame().panes) do if pane.shown then n = n + 1 end end
    return n == 1 end)())

-- guild sub-views
W.OpenTab("guild")
local gs = W.tabs.guild
for _, def in ipairs({ { "Deaths", "not proof of an enemy kill" }, { "Recruitment", "never whispers or invites" }, { "Allied", "unavailable" } }) do
    click(button(env, def[1]))
    check("Guild " .. def[1] .. ": explains its limits", has(env, def[2]))
end
check("Guild Recruitment shows contact and DNC records", (function() click(button(env, "Recruitment")); return has(env, "Gromdar") and has(env, "DO NOT CONTACT") end)())
click(button(env, "Roster"))

-- ===================================================================== actions route through named actions
W.OpenTab("calls")
click(button(env, "Accept"))
check("Calls: Accept sends accept with the call id", last(src)[1] == "accept" and last(src)[2] == "preview:urgent")
click(button(env, "Locate"))
check("Calls: Locate sends locate", last(src)[1] == "locate")
W.state.subview = "ops"; W.Refresh()
click(button(env, "Join"))
check("Calls: Join sends respond-operation id|JOINED", last(src)[1] == "respond-operation" and last(src)[2] == "op1|JOINED")
click(button(env, "Maybe"))
check("Calls: Maybe sends MAYBE", last(src)[2] == "op1|MAYBE")
click(button(env, "Start"))
check("Calls: owner Start sends start-operation", last(src)[1] == "start-operation")
W.state.subview = "calls"

W.OpenTab("bounties")
click(button(env, "Claim kill")); check("Bounties: Claim sends claim-bounty only after selecting", #src.acts > 0 and last(src)[1] ~= "claim-bounty")
for _, o in ipairs(env.all) do if o.kind == "Button" and o.item and o.item.id == "b1" and visible(o) then o.scripts.OnClick(o) end end
click(button(env, "Claim kill"))
check("Bounties: Claim sends claim-bounty with the id", last(src)[1] == "claim-bounty" and last(src)[2] == "b1")
local amount = input(env, "gold")
type_(amount, "5"); click(button(env, "Pledge"))
check("Bounties: pledge converts whole gold to copper", last(src)[1] == "pledge-bounty" and last(src)[2] == "b1|50000")
local n = #src.acts
type_(amount, "abc"); click(button(env, "Pledge"))
check("Bounties: an invalid pledge sends nothing and explains", #src.acts == n and has(env, "Enter whole gold"))
type_(input(env, "Target name"), "Newfoe")
local gold = nil
for _, o in ipairs(env.all) do if o.kind == "EditBox" and o.hint and o.hint.text == "gold" and o ~= amount and visible(o) then gold = o end end
type_(gold, "12"); click(button(env, "Post"))
check("Bounties: post sends target|copper", last(src)[1] == "post-bounty" and last(src)[2] == "Newfoe|120000")
type_(input(env, "Search target"), "grim")
check("Bounties: search is forwarded as bountyQuery", src.queries[#src.queries].bountyQuery == "grim")
type_(input(env, "Search target"), "")

W.OpenTab("enemies")
for _, o in ipairs(env.all) do if o.kind == "Button" and o.item and o.item.id == "e1" and visible(o) then o.scripts.OnClick(o) end end
click(button(env, "Unwatch"))
check("Enemies: Unwatch sends unwatch-enemy by name", last(src)[1] == "unwatch-enemy" and last(src)[2] == "Grimshade")
type_(input(env, "Private note (this client only)"), "careful")
click(button(env, "Save note"))
check("Enemies: note saves as name|note", last(src)[1] == "set-enemy-note" and last(src)[2] == "Grimshade|careful")
click(button(env, "Clear")); check("Enemies: Clear sends clear-enemy-note", last(src)[1] == "clear-enemy-note")
type_(input(env, "Search name, class, race or zone"), "rog")
check("Enemies: search is forwarded as enemyQuery", src.queries[#src.queries].enemyQuery == "rog")
click(button(env, "Watchlist"))
check("Enemies: watchlist filter is forwarded", src.queries[#src.queries].watchlisted == true)
click(button(env, "All seen"))

W.OpenTab("ranks")
click(button(env, "Lifetime")); check("Ranks: period chip is forwarded", src.queries[#src.queries].rankPeriod == "lifetime")
click(button(env, "Alliance")); check("Ranks: faction chip is forwarded", src.queries[#src.queries].rankFaction == "Alliance")
click(button(env, "Both")); check("Ranks: faction filter clears", src.queries[#src.queries].rankFaction == nil)
click(button(env, "Weekly"))

W.OpenTab("guild")
click(button(env, "Recruitment"))
type_(input(env, "Player name"), "Candidate"); click(button(env, "Log contact"))
check("Guild: Log contact sends recruit-contact", last(src)[1] == "recruit-contact" and last(src)[2] == "Candidate")
type_(input(env, "Player name"), "Pest"); click(button(env, "Add DNC"))
check("Guild: Add DNC sends recruit-dnc-add", last(src)[1] == "recruit-dnc-add" and last(src)[2] == "Pest")
click(button(env, "Roster"))

W.OpenTab("you")
for _, o in ipairs(env.all) do if o.kind == "Button" and o.label and o.label.text == "Off" and visible(o) then o.scripts.OnClick(o); break end end
check("You: toggling a preference sends set-preference key=on", last(src)[1] == "set-preference" and last(src)[2]:match("^%a+=on$") ~= nil)
check("You: engine refusal is shown to the player", (function()
    src.Act = function() return false, "Officers only." end
    for _, o in ipairs(env.all) do if o.kind == "Button" and o.label and o.label.text == "Off" and visible(o) then o.scripts.OnClick(o); break end end
    return has(env, "Officers only.") end)())
src.Act = function(a, id) src.acts[#src.acts + 1] = { a, id }; return true end

-- ===================================================================== keyboard pass-through
W.OpenTab("calls"); W.state.selected = nil
local f = W.Frame()
f.scripts.OnKeyDown(f, "DOWN")
check("Calls: Down selects a call and consumes the key", f.propagate == false and W.state.selected == "preview:urgent")
f.scripts.OnKeyDown(f, "W")
check("movement and ability keys always pass through to the game", f.propagate == true)
f.scripts.OnKeyDown(f, "ENTER")
check("Calls: Enter accepts the selected call", last(src)[1] == "accept")
W.OpenTab("bounties"); f.scripts.OnKeyDown(f, "DOWN")
check("other tabs never consume keys", f.propagate == true)

-- ===================================================================== scrolling
W.OpenTab("calls")
local many = {}
for i = 1, 40 do many[i] = { id = "m" .. i, kind = "backup", title = "Call " .. i, status = "open", evidence = "reported", canAccept = true } end
P.SetSource(liveSource(ns, function(s) s.calls = many end))
W.Refresh()
local cl = W.tabs.calls.calls
check("scrolling: pool is bounded by capacity, not item count", #cl.pool <= cl:Capacity() and #cl.pool < 40)
local o0 = cl.offset
cl:Scroll(1); cl:Scroll(1)
check("scrolling: wheel moves the window and stays in range", cl.offset == o0 + 2 and cl.offset <= #many - cl:Capacity())
for i = 1, 100 do cl:Scroll(1) end
check("scrolling: stops at the end", cl.offset == #many - cl:Capacity())
for i = 1, 100 do cl:Scroll(-1) end
check("scrolling: stops at the start", cl.offset == 0)
local scrolledText = (function() cl:Scroll(5); return has(env, "Call 6") end)()
check("scrolling: rows re-fill with later items", scrolledText)
P.SetSource(src)

-- ===================================================================== Blood Trials companion
local function companion(setup)
    local e, n = boot({ faction = "Horde" })
    if setup then setup(e) end
    n.WarRoom.Show("calls")
    return e, n, n.WarRoom.Frame().companion
end
local e1, n1, c1 = companion(function(e) e.GetAddOnInfo = function() return nil end end)
check("companion absent: tab stays visible but disabled with an explanation", c1.shown and c1.enabled == false and c1.status.state == "absent" and c1.status.reason:find("not installed", 1, true) ~= nil)
check("companion absent: icon is greyed", c1.icon.alpha < 1)
click(c1)
check("companion absent: clicking does nothing and War Command stays open", n1.WarRoom.IsShown())

local e2, n2, c2 = companion(function(e) e.GetAddOnInfo = function() return "BloodTrials", "Blood Trials", "", true end; e.GetAddOnEnableState = function() return 0 end end)
check("companion disabled in the add-on list: greyed with a specific reason", c2.status.state == "disabled" and c2.enabled == false and c2.status.reason:find("disabled", 1, true) ~= nil)
local e3, n3, c3 = companion(function(e) e.GetAddOnInfo = function() return "BloodTrials", "Blood Trials", "", true end; e.GetAddOnEnableState = function() return 2 end; e.IsAddOnLoaded = function() return false end end)
check("companion enabled but not loaded: greyed", c3.status.state == "notloaded" and c3.enabled == false)
local e4, n4, c4 = companion(function(e) e.GetAddOnInfo = function() return "BloodTrials", "Blood Trials", "", true end; e.GetAddOnEnableState = function() return 2 end; e.IsAddOnLoaded = function() return true end end)
check("companion loaded without the navigation interface: incompatible", c4.status.state == "incompatible" and c4.enabled == false)
local e5, n5, c5 = companion(function(e)
    e.GetAddOnInfo = function() return "BloodTrials", "Blood Trials", "", true end; e.GetAddOnEnableState = function() return 2 end; e.IsAddOnLoaded = function() return true end
    e.BloodTrialsNavigation = { apiVersion = 2, Open = function() return true end }
end)
check("companion with a different major version: incompatible", c5.status.state == "incompatible" and c5.enabled == false)

local opened = {}
local function readyEnv(e, openResult, available)
    e.GetAddOnInfo = function() return "BloodTrials", "Blood Trials", "", true end; e.GetAddOnEnableState = function() return 2 end; e.IsAddOnLoaded = function() return true end
    e.BloodTrialsNavigation = { apiVersion = 1, icon = "Interface\\Icons\\Custom", Open = function(from) opened[#opened + 1] = from; return openResult end,
        IsAvailable = function() return available ~= false, "Not now." end }
end
local e6, n6, c6 = companion(function(e) readyEnv(e, true) end)
check("companion ready: full colour, enabled, uses the companion's own icon", c6.status.state == "ready" and c6.enabled and c6.icon.alpha == 1 and c6.icon.texture == "Interface\\Icons\\Custom")
check("companion ready: tooltip explains the behaviour", (function() local t = {}; local gt = e6.GameTooltip; return c6.status.reason == "Open Blood Trials." end)())
click(c6)
check("companion ready: click opens Blood Trials once, identifying this addon, then closes War Command", #opened == 1 and opened[1] == "KeepersWarCommand" and not n6.WarRoom.IsShown())
local e7, n7, c7 = companion(function(e) readyEnv(e, false) end)
click(c7)
check("companion refuses to open: War Command stays open and says so", n7.WarRoom.IsShown() and has(e7, "did not open"))
local e8, n8, c8 = companion(function(e) readyEnv(e, true, false) end)
check("companion reports itself unavailable: greyed with its own reason", c8.status.state == "unavailable" and c8.enabled == false and c8.status.reason == "Not now.")
local e9, n9, c9 = companion(function(e) readyEnv(e, true); e.BloodTrialsNavigation.Open = function() error("boom") end end)
click(c9)
check("a throwing companion cannot break War Command", n9.WarRoom.IsShown())

-- repeated switching + reload: state follows the client every refresh; nothing is cached across loads
local e10, n10 = boot({ faction = "Horde" })
n10.WarRoom.Show("calls")
local cc = n10.WarRoom.Frame().companion
local seq = {}
for i = 1, 4 do
    if i % 2 == 1 then readyEnv(e10, true) else e10.BloodTrialsNavigation = nil; e10.GetAddOnInfo = function() return nil end end
    n10.WarRoom.Refresh()
    seq[#seq + 1] = cc.enabled
    n10.WarRoom.OpenTab(n10.WarRoom.order[i])
end
check("companion state follows installs and removals across repeated switching", seq[1] == true and seq[2] == false and seq[3] == true and seq[4] == false)
local e11, n11 = boot({ faction = "Alliance" })
check("after a reload the window starts closed and the companion is re-probed", not n11.WarRoom.IsShown() and n11.Companion.Status().state == "absent")
check("the companion module reads no saved data and defines no saved variables", (function()
    local src = io.open("KeepersWarCommand/UI/Companion.lua"):read("*a")
    return not src:find("KWCNextDB", 1, true) and not src:find("SavedVariables", 1, true) end)())

-- ===================================================================== faction parity
local function census(faction)
    local e, n = boot({ faction = faction })
    n.Presenter.SetSource(liveSource(n))
    n.WarRoom.Show()
    local f = n.WarRoom.Frame()
    local count, sizes = 0, {}
    for _, key in ipairs(n.WarRoom.order) do n.WarRoom.OpenTab(key); sizes[#sizes + 1] = f.panes[key].width .. "x" .. f.panes[key].height end
    for _ in ipairs(e.all) do count = count + 1 end
    return { frameW = f.width, frameH = f.height, count = count, sizes = table.concat(sizes, ","), color = f.body.color, name = n.faction, e = e, n = n }
end
local H, A = census("Horde"), census("Alliance")
check("faction parity: identical window geometry", H.frameW == A.frameW and H.frameH == A.frameH and H.sizes == A.sizes)
check("faction parity: identical widget structure", H.count == A.count)
check("faction parity: each faction gets its own palette", H.color and A.color and (H.color[1] ~= A.color[1] or H.color[3] ~= A.color[3]) and H.name == "Horde" and A.name == "Alliance")
check("faction parity: every tab renders text for both factions", (function()
    for _, c in ipairs({ H, A }) do
        for _, key in ipairs(c.n.WarRoom.order) do
            c.n.WarRoom.OpenTab(key)
            if #texts(c.e) < 40 then return false end
        end
    end
    return true end)())
check("unknown faction fails to a valid palette, not an error", (function() local e, n = boot({ faction = "Neutral" }); n.WarRoom.Show(); return n.WarRoom.IsShown() end)())

-- ===================================================================== redaction (Streamer Mode)
local rsrc = liveSource(ns)
rsrc.Redact = function(v, kind) return kind == "location" and "Hidden location" or "Hidden player" end
P.SetSource(rsrc)
W.Show()
local secrets = { "Grimshade", "Thornbrook", "Sylvanas", "Jaina", "Thrall", "Gromdar", "Voljin", "Hillsbrad", "Silverpine", "Tarren" }
local leaked = {}
for _, key in ipairs(W.order) do
    W.OpenTab(key)
    if key == "calls" then W.state.subview = "ops"; W.Refresh() end
    if key == "guild" then
        for _, sub in ipairs({ "Roster", "Deaths", "Recruitment", "Allied" }) do
            click(button(env, sub))
            for _, s in ipairs(secrets) do if has(env, s) then leaked[#leaked + 1] = key .. "/" .. sub .. ":" .. s end end
        end
    end
    if key == "enemies" then
        for _, o in ipairs(env.all) do if o.kind == "Button" and o.item and o.item.id == "e1" and visible(o) then o.scripts.OnClick(o) end end
    end
    for _, s in ipairs(secrets) do if has(env, s) then leaked[#leaked + 1] = key .. ":" .. s end end
end
W.state.subview = "calls"
check("Streamer Mode: no name or zone leaks on any tab or guild sub-view", #leaked == 0, table.concat(leaked, ", "))
check("Streamer Mode: private notes are hidden too", (function() W.OpenTab("enemies"); return not has(env, "Opens with a stun") end)())
check("Streamer Mode: redaction is display-only, canonical data is untouched", (function()
    local s = P.Snapshot(); return s.bounties[1].target == "Grimshade" end)())
P.SetSource(src)

-- ===================================================================== alerts + direct navigation
local A_ = ns.Alert
W.Hide()
check("a non-urgent call never interrupts", A_.Show({ id = "n", title = "x", urgent = false, status = "open" }) == false)
check("a closed call never interrupts", A_.Show({ id = "n", title = "x", urgent = true, status = "resolved" }) == false)
check("an urgent call shows the alert", A_.Show(ns.Fixtures.UrgentCall()) == true and A_.IsShown())
click(button(env, "View"))
check("Alert View opens War Command on Calls with that call selected", W.IsShown() and W.state.tab == "calls" and W.state.selected == "preview:urgent" and not A_.IsShown())
A_.muted = true
check("a muted client suppresses the alert", A_.Show(ns.Fixtures.UrgentCall()) == false)
A_.muted = false
W.Hide()
A_.Show(ns.Fixtures.UrgentCall())
click(A_.Frame().accept)
check("Alert Accept routes the call id", last(src)[1] == "accept" and not A_.IsShown())
A_.Show(ns.Fixtures.UrgentCall())
A_.Frame().scripts.OnUpdate(A_.Frame(), A_.duration + 1)
check("an alert expires on its own", not A_.IsShown())
rsrc.Redact = function(v) return "Hidden player" end
W.Hide(); P.SetSource(rsrc); A_.Show(ns.Fixtures.UrgentCall())
check("alerts are redacted in Streamer Mode", not has(env, "Thrall") and has(env, "Hidden player"))
A_.Hide(); P.SetSource(src)

-- ===================================================================== preview + honesty
P.SetSource(nil)
env.SlashCmdList.KWCNEXT("preview")
check("preview is labelled and uses fixture data", has(env, "PREVIEW DATA") and has(env, "Thrall was slain"))
check("preview controls refuse to act", (function() local ok, why = P.Act("accept", "x"); return ok == false and why == "Preview data only." end)())
check("preview disables Request Backup", W.Frame().backup.enabled == false)
env.SlashCmdList.KWCNEXT("preview off")
check("preview off restores the previous (empty) source", P.HasSource() == false and not has(env, "PREVIEW DATA"))
check("portrait: unknown race and class render an initial, never a guess", (function()
    local r = ns.Portrait.Resolve("Nonexistent", "Nothing", 0); return r.atlas == nil and r.coords == nil end)())
check("the UI never writes SavedVariables", rawget(env, "KWCNextDB") == nil)

print(string.format("\n%d passed, %d failed", pass, fail))
os.exit(fail == 0 and 0 or 1)
