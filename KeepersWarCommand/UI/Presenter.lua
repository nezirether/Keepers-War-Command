-- Presentation boundary. The UI never reads engine internals or saved data: it asks
-- ns.Presenter for a snapshot and sends named actions. The engine installs a source
-- (see docs/UI_CONTRACT.md). Every field is validated here; unknown or malformed input
-- is dropped, never guessed, so the interface fails closed.
local _, ns = ...
local P = { source = nil }
ns.Presenter = P

local EVIDENCE = { observed = true, inferred = true, reported = true, confirmed = true }
local STATUS = { open = true, responding = true, resolved = true, expired = true }
local MY = { coming = true, maybe = true, busy = true }

local function str(v, max)
    if type(v) ~= "string" or v == "" then return nil end
    if issecretvalue and issecretvalue(v) then return nil end
    return #v > (max or 80) and v:sub(1, max or 80) or v
end
local function num(v)
    if type(v) ~= "number" or v ~= v or v == math.huge or v == -math.huge then return nil end
    return v
end

local function call(c)
    if type(c) ~= "table" then return nil end
    local id = str(c.id, 96)
    if not id then return nil end
    local kind = c.kind
    if kind ~= "backup" and kind ~= "death" and kind ~= "sighting" then kind = "backup" end
    local out = {
        id = id, kind = kind, title = str(c.title, 90) or "Call to arms", zone = str(c.zone, 60),
        coords = str(c.coords, 24), age = num(c.age), expiresIn = num(c.expiresIn),
        urgent = c.urgent == true, mine = c.mine == true,
        status = STATUS[c.status] and c.status or "open",
        evidence = EVIDENCE[c.evidence] and c.evidence or "reported",
        enemyCount = num(c.enemyCount), -- nil stays nil: an unknown count is never invented
        responders = type(c.responders) == "table" and { coming = num(c.responders.coming) or 0, total = num(c.responders.total) } or nil,
        myStatus = MY[c.myStatus] and c.myStatus or nil,
        canAccept = c.canAccept ~= false, canLocate = c.canLocate == true,
        author = str(c.author, 40), names = type(c.names) == "table" and c.names or nil,
    }
    return out
end

local function lower(v, max) v = str(v, max); return v and v:lower() or nil end
local function list(t, max) if type(t) ~= "table" then return {} end return t, max end
local function integer(v) v = num(v); return v and math.floor(v) or nil end

-- Native identity block: only tokens the engine marked as native; nothing is inferred here.
local function identity(t)
    if type(t) ~= "table" then return nil end
    return { race = str(t.race, 24), class = str(t.class, 24), level = integer(t.level), sex = integer(t.sex),
        zone = str(t.zone, 60), observedAt = num(t.observedAt) }
end

local function bounty(b)
    if type(b) ~= "table" then return nil end
    local id = str(b.id, 96)
    local target = str(b.target, 40)
    if not (id and target) then return nil end
    local ti = identity(b.targetIdentity)
    local contributors = {}
    for _, c in ipairs(list(b.contributors)) do
        local member = type(c) == "table" and str(c.member, 40)
        if member and #contributors < 50 then contributors[#contributors + 1] = { member = member, copper = integer(c.copper) or 0 } end
    end
    return {
        id = id, target = target, race = str(b.race, 24) or (ti and ti.race), class = str(b.class, 24) or (ti and ti.class),
        sex = integer(b.sex) or (ti and ti.sex), level = integer(b.level) or (ti and ti.level),
        reward = str(b.reward, 40), zone = str(b.zone, 60) or (ti and ti.zone), seenAge = num(b.seenAge),
        status = lower(b.status, 20) or "active", mine = b.mine == true,
        evidence = EVIDENCE[b.evidence] and b.evidence or "reported",
        totalPledgedCopper = integer(b.totalPledgedCopper), contributors = contributors,
        owner = str(b.owner, 40), claimant = str(b.claimant, 40),
        claimStatus = lower(b.claimStatus, 32), payoutStatus = lower(b.payoutStatus, 32),
    }
end

local function page(t, fallbackLimit)
    t = type(t) == "table" and t or {}
    return { offset = integer(t.offset) or 0, limit = integer(t.limit) or fallbackLimit or 25,
        total = integer(t.total) or 0, hasMore = t.hasMore == true }
end

local function enemy(e)
    if type(e) ~= "table" then return nil end
    local name = str(e.name, 40)
    local id = str(e.id, 96) or str(e.key, 96) or name
    if not (id and name) then return nil end
    local ni = identity(e.nativeIdentity)
    local encounters = {}
    for _, x in ipairs(list(e.encounters)) do
        if type(x) == "table" and #encounters < 5 then
            encounters[#encounters + 1] = { at = num(x.at), zone = str(x.zone, 60), evidence = str(x.evidence, 32) }
        end
    end
    -- guid is deliberately never copied across this boundary.
    return { id = id, name = name, realm = str(e.realm, 40), faction = str(e.faction, 12),
        race = str(e.race, 24) or (ni and ni.race), class = str(e.class, 24) or (ni and ni.class),
        level = integer(e.level) or (ni and ni.level), sex = integer(e.sex) or (ni and ni.sex),
        pvpRank = integer(e.pvpRank), age = num(e.age), lastSeenAt = num(e.lastSeenAt),
        lastZone = str(e.lastZone, 60), lastEvidence = str(e.lastEvidence, 32),
        watchlisted = e.watchlisted == true, privateNote = str(e.privateNote, 200), encounters = encounters }
end

local OPSTATUS = { SCHEDULED = true, ACTIVE = true, CLOSED = true, CANCELLED = true, EXPIRED = true }
local function operation(o)
    if type(o) ~= "table" then return nil end
    local id = str(o.id, 96)
    if not id then return nil end
    return { id = id, kind = str(o.kind, 12) or "CTA", title = str(o.title, 40) or "Operation", zone = str(o.zone, 40),
        startAt = num(o.startAt), endsAt = num(o.endsAt), startsIn = num(o.startsIn),
        status = OPSTATUS[o.status] and o.status or "SCHEDULED", result = str(o.result, 20), summary = str(o.summary, 120),
        owner = str(o.owner, 40), mine = o.mine == true, response = str(o.response, 12),
        responseCount = integer(o.responseCount), evidence = str(o.evidence, 32) }
end

local function rankRow(r)
    if type(r) ~= "table" then return nil end
    local member = str(r.member, 40)
    if not member then return nil end
    return { member = member, faction = str(r.faction, 12), hk = integer(r.hk) or 0, position = integer(r.position),
        updatedAt = num(r.updatedAt), prestigeTier = str(r.prestigeTier, 12), evidence = str(r.evidence, 32) }
end

local function rankBlock(r)
    if type(r) ~= "table" then return nil end
    local function board(t)
        if type(t) ~= "table" then return nil end
        return { hk = num(t.hk), position = num(t.position), of = num(t.of) }
    end
    local function counts(t)
        if type(t) ~= "table" then return nil end
        return { honorKills = num(t.honorKills), position = num(t.position), of = num(t.of) }
    end
    local pr = type(r.prestige) == "table" and r.prestige or {}
    return {
        available = r.available ~= false, reason = str(r.reason, 120),
        weekly = board(r.weekly), lifetime = board(r.lifetime),
        allContext = counts(r.allContext), battleground = counts(r.battleground),
        weeklyTier = str(pr.weeklyTier, 12), lifetimeTier = str(pr.lifetimeTier, 12),
        honorRank = num(r.honorRank), honorTitle = str(r.honorTitle, 40), -- the game's own rank, never addon prestige
        stale = r.stale == true,
    }
end

local CONTEXT = { WORLD = true, BATTLEGROUND = true, ARENA = true, INSTANCE = true, UNKNOWN = true }
local function combat(c)
    if type(c) ~= "table" then return nil end
    local id = str(c.id, 96)
    if not id then return nil end
    return { id = id, kind = c.kind == "death" and "death" or "kill", opponent = str(c.opponent, 40),
        observedAt = num(c.observedAt), context = CONTEXT[c.context] and c.context or "UNKNOWN",
        honorObserved = c.honorObserved == true, revenge = c.revenge == true, avengedGuildmate = c.avengedGuildmate == true }
end

local STATKEYS = { "kills", "deaths", "honorKills", "worldKills", "worldHonorKills", "battlegroundKills",
    "unknownContextKills", "currentWorldKillStreak", "bestWorldKillStreak" }

local SETTINGS = { "shareOwnLocation", "shareDeathAlerts", "shareEnemySightings", "streamerMode", "quietMode",
    "urgentSound", "deferNonUrgentDuringCombat", "allKillsAlerts", "honorableKillsOnly" }
P.settingKeys = SETTINGS

local function member(m)
    if type(m) ~= "table" then return nil end
    local name = str(m.name, 40)
    if not name then return nil end
    local a = type(m.addon) == "table" and m.addon or {}
    return { name = name, rankName = str(m.rankName, 24), rank = integer(m.rank), level = integer(m.level), class = str(m.class, 24),
        addonStatus = str(a.status, 20), addonBuild = str(a.build, 24), addonAge = num(a.age) }
end

local function deathRow(d)
    if type(d) ~= "table" then return nil end
    local who = str(d.member, 40) or str(d.sender, 40)
    if not who then return nil end
    return { id = str(d.id, 96) or who, member = who, observedAt = num(d.observedAt), mine = d.mine == true,
        context = str(d.context, 16) }
end

local function contactRow(c)
    if type(c) ~= "table" then return nil end
    local target = str(c.target, 40)
    if not target then return nil end
    return { target = target, at = num(c.at), member = str(c.member, 40), status = str(c.status, 12) }
end

local function collect(src, fn, max)
    local out = {}
    for _, v in ipairs(list(src)) do
        local r = fn(v)
        if r then out[#out + 1] = r; if max and #out >= max then break end end
    end
    return out
end

function P.SetSource(source) P.source = type(source) == "table" and source or nil end
function P.HasSource() return P.source ~= nil end

-- Seconds since an epoch value; nil when no clock is available. Client clock only decorates display.
function P.Now() return (GetServerTime and GetServerTime()) or (time and time()) or nil end
function P.AgeOf(at)
    local now = P.Now()
    if not (now and type(at) == "number") then return nil end
    return math.max(0, now - at)
end

-- Returns a clean snapshot; with no source (or a failing one) every list is empty and ready=false.
function P.Snapshot(options)
    local out = { ready = false, calls = {}, bounties = {}, rank = nil, preview = false, note = nil,
        enemies = { rows = {}, offset = 0, limit = 25, total = 0, hasMore = false },
        bountyPage = page(nil, 25), operations = {}, rankings = { rows = {}, offset = 0, limit = 25, total = 0, hasMore = false },
        guild = { members = {}, count = 0 }, deathBoard = {}, recruitment = { contacts = {}, dnc = {} },
        allied = { status = "unavailable", intents = {} }, personalCombat = {}, combatStats = nil, settings = {} }
    local src = P.source
    if not (src and type(src.Snapshot) == "function") then
        out.note = "Waiting for the War Command engine."
        return out
    end
    local ok, raw = pcall(src.Snapshot, type(options) == "table" and options or nil)
    if not ok or type(raw) ~= "table" then
        out.note = "The engine could not provide data."
        return out
    end
    out.ready = raw.ready ~= false
    out.preview = raw.preview == true
    out.note = str(raw.note, 120)
    out.calls = collect(raw.calls, call, 50)
    out.bounties = collect(raw.bounties, bounty, 100)
    out.bountyPage = page(raw.bountyPage, 25)
    out.bountyPage.view = lower(type(raw.bountyPage) == "table" and raw.bountyPage.view, 12) or "active"
    out.rank = rankBlock(raw.rank)
    local e = type(raw.enemies) == "table" and raw.enemies or {}
    out.enemies = page(e, 25); out.enemies.rows = collect(e.enemies, enemy, 100)
    out.operations = collect(raw.operations, operation, 50)
    local rk = type(raw.rankings) == "table" and raw.rankings or {}
    out.rankings = page(rk, 25); out.rankings.rows = collect(rk.rows, rankRow, 100)
    out.rankings.period = lower(rk.period, 14) or "weekly"; out.rankings.faction = str(rk.faction, 12)
    local g = type(raw.guild) == "table" and raw.guild or {}
    out.guild = { members = collect(g.members, member, 500), count = integer(g.count) or 0,
        note = str(g.note, 120), scope = str(g.scope, 80) }
    out.deathBoard = collect(raw.deathBoard, deathRow, 25)
    local rc = type(raw.recruitment) == "table" and raw.recruitment or {}
    out.recruitment = { contacts = collect(rc.contacts, contactRow, 100), dnc = collect(rc.dnc, contactRow, 100),
        cooldownSeconds = num(rc.cooldownSeconds) }
    local al = type(raw.allied) == "table" and raw.allied or {}
    out.allied = { status = str(al.status, 32) or "unavailable", reason = str(al.reason, 120),
        intents = collect(al.intents, function(i)
            if type(i) ~= "table" then return nil end
            return { id = str(i.id, 96), guild = str(i.guild, 40), scope = str(i.scope, 16), status = str(i.status, 32),
                expiresAt = num(i.expiresAt) }
        end, 25) }
    out.personalCombat = collect(raw.personalCombat, combat, 100)
    if type(raw.combatStats) == "table" then
        out.combatStats = {}
        for _, k in ipairs(STATKEYS) do out.combatStats[k] = integer(raw.combatStats[k]) or 0 end
    end
    if type(raw.settings) == "table" then
        for _, k in ipairs(SETTINGS) do out.settings[k] = raw.settings[k] == true end
        out.settingsKnown = true
    end
    return out
end

-- Named actions (see docs/UI_CONTRACT.md): accept | maybe | busy | locate | resolve | backup | dismiss | mute |
-- claim-bounty | pledge-bounty | post-bounty | close-bounty | watch-enemy | unwatch-enemy | set-enemy-note |
-- clear-enemy-note | respond-operation | start-operation | complete-operation | recruit-* | set-preference.
-- Returns ok, reason. An engine without the action is a clean refusal, not an error.
function P.Act(action, id)
    local src = P.source
    if not (src and type(src.Act) == "function") then return false, "Not available yet." end
    local ok, result, reason = pcall(src.Act, action, id)
    if not ok then return false, "That action failed." end
    if result == true then return true end
    return false, str(reason, 120) or "Not available."
end

-- Streamer redaction hook; the engine may replace it. kind: "name" | "location".
function P.Redact(value, kind)
    local src = P.source
    if src and type(src.Redact) == "function" then
        local ok, shown = pcall(src.Redact, value, kind)
        if ok and type(shown) == "string" then return shown end
    end
    return value
end

-- True when streamer redaction is changing displayed names.
function P.Redacting() return P.Redact("x", "name") ~= "x" end
