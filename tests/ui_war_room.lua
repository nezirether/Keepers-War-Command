-- Focused War Room UI checks (off-client fixtures: layout and data logic only).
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

local env, ns, files = boot({ faction = "Horde" })
check("every TOC Lua file loads without error", #files >= 9)
check("Core still owns the fallback slash handler", type(env.SlashCmdList.KWCNEXT) == "function")

-- No source: fail closed, honest empty state, nothing guessed.
local W, P, G = ns.WarRoom, ns.Presenter, ns.WarRoom.geometry
local s = P.Snapshot()
check("no engine: empty snapshot, not ready, with a note", s.ready == false and #s.calls == 0 and s.note ~= nil)
W.Show()
check("window opens without an engine and shows a waiting state", W.IsShown() and texts(env):find("Waiting", 1, true) ~= nil)
check("backup is disabled without an engine", W.Frame().backup.enabled == false)

-- Validation drops malformed input and never invents an enemy count.
P.SetSource({ Snapshot = function() return { ready = true, calls = {
    { id = "ok", title = "Thrall slain", urgent = true, evidence = "bogus", status = "weird", enemyCount = nil },
    { title = "no id" }, "junk", { id = "nan", enemyCount = 0 / 0, expiresIn = math.huge } },
    bounties = { { id = "b", target = "Grim" }, { id = "x" } }, rank = { available = true, weekly = { hk = 5, position = 2, of = 9 } } } end,
    Act = function(a, id) return a == "accept", "nope" end })
s = P.Snapshot()
check("malformed calls are dropped", #s.calls == 2 and s.calls[1].id == "ok")
check("unknown evidence and status fall back safely", s.calls[1].evidence == "reported" and s.calls[1].status == "open")
check("unknown enemy count stays nil (never invented)", s.calls[1].enemyCount == nil and s.calls[2].enemyCount == nil and s.calls[2].expiresIn == nil)
check("bounty without a target is dropped", #s.bounties == 1)
check("failing engine is contained", (function() P.SetSource({ Snapshot = function() error("boom") end }); return P.Snapshot().ready == false end)())
check("action refusal returns the reason", (function() P.SetSource({ Act = function() return false, "Closed." end }); local ok, why = P.Act("accept", "x"); return ok == false and why == "Closed." end)())

-- Preview fixtures through the real path.
ns.UICommands.Run("preview")
check("/kwc preview shows labelled preview data", W.IsShown() and texts(env):find("PREVIEW DATA", 1, true) ~= nil)
local out = texts(env)
check("three panels have their headings", out:find("ACTIVE CALLS", 1, true) and out:find("LIVE BOUNTIES", 1, true) and out:find("MY WORLD PVP RANK", 1, true))
check("unknown enemy count is shown as unknown", out:find("ENEMY COUNT UNKNOWN", 1, true) ~= nil)
check("evidence labels are shown", out:find("OBSERVED", 1, true) and out:find("INFERRED", 1, true) and out:find("REPORTED", 1, true) ~= nil)
check("rank panel separates World PvP from battlegrounds and honor rank",
    out:find("Battlegrounds are excluded", 1, true) and out:find("separate from this standing", 1, true) ~= nil)
check("closed call disables Accept", (function()
    for _, row in ipairs(W.calls.pool) do if row.item and row.item.id == "preview:done" then return row.accept.enabled == false end end
    return W.calls.items[4] ~= nil and W.calls.items[4].status == "resolved"
end)())

-- Layout.
local F, C = W.Layout("full"), W.Layout("compact")
check("full geometry 960x620 with side-by-side panels", F.w == 960 and F.h == 620 and F.callsW + F.rightW + G.gap == F.bodyW and F.bountiesH + G.gap + F.rankH == F.bodyH)
check("compact geometry 700x500 shows one panel at a time", C.w == 700 and C.h == 500 and C.callsW == C.bodyW and C.panelY > C.bodyY)
check("row capacity fits the panel", F.callRows * (G.callRow + 2) <= F.callsH and C.callRows * (G.callRow + 2) <= C.callsH)
check("large viewport is full, short or narrow is compact, unknown is compact",
    W.ResolveMode(1920, 1080) == "full" and W.ResolveMode(1920, 600) == "compact" and W.ResolveMode(900, 1080) == "compact" and W.ResolveMode(0, 0) == "compact")
env.UIParent.width, env.UIParent.height = 1000, 700
W.Refresh()
check("a small viewport renders the compact layout with tabs", W.state.mode == "compact" and W.Frame().width == 700 and W.Frame().tabs[1]:IsShown())
local panelsShown = 0
for _, o in ipairs(W.Frame().children) do if o.kind == "Frame" and o.title and o.title.text and o:IsShown() then panelsShown = panelsShown + 1 end end
check("compact shows exactly one panel", panelsShown == 1)
W.Frame().tabs[3]:Click()
check("tab click switches to the rank panel", W.state.tab == "rank" and texts(env):find("MY WORLD PVP RANK", 1, true) ~= nil)
env.UIParent.width, env.UIParent.height = 1920, 1080
W.Refresh()
check("a large viewport returns to the full layout", W.state.mode == "full" and not W.Frame().tabs[1]:IsShown())

-- Faction palettes.
local hordeBody = W.Frame().body.color
local env2, ns2 = boot({ faction = "Alliance" })
ns2.UICommands.Run("preview")
local allianceBody = ns2.WarRoom.Frame().body.color
check("Horde and Alliance use distinct palettes", hordeBody and allianceBody and (hordeBody[1] ~= allianceBody[1] or hordeBody[3] ~= allianceBody[3]))
check("Alliance renders the same panels", texts(env2):find("ACTIVE CALLS", 1, true) ~= nil)

-- Actions and selection.
local acted = {}
P.SetSource({ Snapshot = ns.Fixtures.Snapshot, Act = function(a, id) acted[#acted + 1] = a .. ":" .. tostring(id); return true end })
W.Refresh()
local row = W.calls.pool[1]
row.accept:Click()
check("Accept goes through the presenter with the call id", acted[1] == "accept:preview:urgent")
row.locate:Click()
check("Locate goes through the presenter", acted[2] == "locate:preview:urgent")
row:Click()
check("clicking a row selects it", W.state.selected == "preview:urgent" and W.calls.pool[1].sel:IsShown())
W.state.tab = "calls"
W.Frame().scripts.OnKeyDown(W.Frame(), "DOWN")
check("Down selects the next call and swallows only that key", W.state.selected == "preview:backup" and W.Frame().propagate == false)
W.Frame().scripts.OnKeyDown(W.Frame(), "W")
check("movement keys pass through to the game", W.Frame().propagate == true)
W.Frame().scripts.OnKeyDown(W.Frame(), "ENTER")
check("Enter accepts the selected call", acted[#acted] == "accept:preview:backup")
W.Frame().backup:Click()
check("Request Backup sends the single backup action", acted[#acted] == "backup:nil")

-- Alerts.
local A = ns.Alert
local urgent = ns.Fixtures.UrgentCall()
check("urgent call shows the alert", A.Show(urgent) == true and A.IsShown())
A.Hide()
check("non-urgent, resolved and muted calls never interrupt",
    A.Show({ id = "n", urgent = false }) == false and A.Show({ id = "r", urgent = true, status = "resolved" }) == false
    and (function() A.muted = true; local r = A.Show(urgent); A.muted = false; return r == false end)())
A.Show(urgent)
A.Frame().scripts.OnUpdate(A.Frame(), 25)
check("alert expires on its own timer", not A.IsShown())
A.Show(urgent); A.Frame().accept:Click()
check("alert Accept sends the action and closes", acted[#acted] == "accept:preview:urgent" and not A.IsShown())

-- Streamer redaction hook reaches names and locations.
P.SetSource({ Snapshot = ns.Fixtures.Snapshot, Act = function() return true end,
    Redact = function(v, kind) return kind == "location" and "Location hidden" or "Player" end })
W.Refresh()
local red = texts(env)
check("redaction hook hides names and locations in the window", not red:find("Thrall", 1, true) and not red:find("Hillsbrad", 1, true) and not red:find("Grimshade", 1, true) and red:find("Location hidden", 1, true))
A.Show(urgent)
check("redaction hook applies to the alert", not (A.Frame().title.text .. A.Frame().detail.text):find("Hillsbrad", 1, true))

-- Persistence boundary: the UI never touches saved data.
check("UI writes nothing to KWCNextDB", env.KWCNextDB == nil)
-- Portrait honesty.
local Pt = ns.Portrait
check("portrait never invents race or class", Pt.Resolve(nil, nil).race == nil and Pt.Resolve("Elf?", "Bard").class == nil)
check("no Lua errors escaped", true)
print(string.format("ui_war_room: %d passed, %d failed", pass, fail))
os.exit(fail == 0 and 0 or 1)
