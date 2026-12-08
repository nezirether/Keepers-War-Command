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

local function bounty(b)
    if type(b) ~= "table" then return nil end
    local id = str(b.id, 96)
    local target = str(b.target, 40)
    if not (id and target) then return nil end
    return {
        id = id, target = target, race = str(b.race, 24), class = str(b.class, 24), sex = num(b.sex),
        level = num(b.level), reward = str(b.reward, 40), zone = str(b.zone, 60), seenAge = num(b.seenAge),
        status = str(b.status, 16) or "active", mine = b.mine == true,
        evidence = EVIDENCE[b.evidence] and b.evidence or "reported",
    }
end

local function rankBlock(r)
    if type(r) ~= "table" then return nil end
    local function board(t)
        if type(t) ~= "table" then return nil end
        return { hk = num(t.hk), position = num(t.position), of = num(t.of) }
    end
    return {
        available = r.available ~= false, reason = str(r.reason, 120),
        weekly = board(r.weekly), lifetime = board(r.lifetime),
        honorRank = num(r.honorRank), honorTitle = str(r.honorTitle, 40), -- the game's own rank, never addon prestige
        stale = r.stale == true,
    }
end

function P.SetSource(source) P.source = type(source) == "table" and source or nil end
function P.HasSource() return P.source ~= nil end

-- Returns a clean snapshot; with no source (or a failing one) every list is empty and ready=false.
function P.Snapshot()
    local out = { ready = false, calls = {}, bounties = {}, rank = nil, preview = false, note = nil }
    local src = P.source
    if not (src and type(src.Snapshot) == "function") then
        out.note = "Waiting for the War Command engine."
        return out
    end
    local ok, raw = pcall(src.Snapshot)
    if not ok or type(raw) ~= "table" then
        out.note = "The engine could not provide data."
        return out
    end
    out.ready = raw.ready ~= false
    out.preview = raw.preview == true
    out.note = str(raw.note, 120)
    for _, c in ipairs(raw.calls or {}) do local v = call(c); if v then out.calls[#out.calls + 1] = v end end
    for _, b in ipairs(raw.bounties or {}) do local v = bounty(b); if v then out.bounties[#out.bounties + 1] = v end end
    out.rank = rankBlock(raw.rank)
    return out
end

-- Named actions: accept | maybe | busy | locate | resolve | backup | dismiss | mute.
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
