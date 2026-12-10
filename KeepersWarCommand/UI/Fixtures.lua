-- Preview data for /kwc preview. Clearly labelled in the window; never mixed with live data
-- and never written anywhere. Every control answers "Preview data only."
local _, ns = ...
local F = { active = false }
ns.Fixtures = F

function F.UrgentCall()
    return { id = "preview:urgent", kind = "death", title = "Thrall was slain", zone = "Hillsbrad Foothills", coords = "52.1, 47.8",
        age = 12, expiresIn = 280, urgent = true, status = "open", evidence = "observed", enemyCount = nil,
        responders = { coming = 1, total = 4 }, canAccept = true, canLocate = true }
end

local function snapshot()
    local now = (GetServerTime and GetServerTime()) or (time and time()) or 0
    return {
        ready = true, preview = true,
        calls = {
            F.UrgentCall(),
            { id = "preview:backup", kind = "backup", title = "Backup requested by Jaina", zone = "Alterac Mountains", age = 95, expiresIn = 480,
              urgent = true, status = "responding", evidence = "reported", enemyCount = 3, responders = { coming = 4, total = 9 }, myStatus = "coming",
              canAccept = true, canLocate = true },
            { id = "preview:sight", kind = "sighting", title = "Enemy rogue sighted", zone = "Arathi Highlands", age = 410, expiresIn = 900,
              status = "open", evidence = "inferred", enemyCount = nil, responders = { coming = 0 }, canAccept = true, canLocate = false },
            { id = "preview:done", kind = "death", title = "Sylvanas was slain", zone = "Tarren Mill", age = 3000, status = "resolved",
              evidence = "confirmed", enemyCount = 2, responders = { coming = 5, total = 6 }, canAccept = false, canLocate = false },
        },
        operations = {
            { id = "op1", kind = "CTA", title = "Tarren Mill defense", zone = "Hillsbrad Foothills", startsIn = 1800, status = "SCHEDULED", responseCount = 7, mine = true },
            { id = "op2", kind = "PATROL", title = "Southshore patrol", zone = "Hillsbrad Foothills", status = "ACTIVE", responseCount = 4, response = "JOINED" },
        },
        bounties = {
            { id = "b1", target = "Grimshade", race = "Undead", class = "Rogue", level = 60, reward = "50g", zone = "Silverpine Forest", seenAge = 300, status = "active", evidence = "observed",
              totalPledgedCopper = 300000, contributors = { { member = "Jaina", copper = 200000 }, { member = "Thrall", copper = 100000 } } },
            { id = "b2", target = "Thornbrook", race = "Night Elf", class = "Druid", level = 58, reward = "20g", status = "active", mine = true, evidence = "reported" },
            { id = "b3", target = "Zuljin", race = "Troll", class = "Hunter", level = 55, reward = "10g", zone = "Stranglethorn", seenAge = 7200, status = "active", evidence = "inferred" },
        },
        bountyPage = { view = "active", limit = 25, offset = 0, total = 3, hasMore = false },
        enemies = { offset = 0, limit = 25, total = 2, hasMore = false, enemies = {
            { id = "e1", name = "Grimshade", race = "Undead", class = "Rogue", level = 60, faction = "Horde", lastZone = "Silverpine Forest", age = 300, lastEvidence = "native-unit-api", watchlisted = true,
              privateNote = "Opens with a stun. Fights near the tower.", encounters = { { at = now - 300, zone = "Silverpine Forest", evidence = "native-unit-api" } } },
            { id = "e2", name = "Thornbrook", race = "Night Elf", class = "Druid", level = 58, faction = "Alliance", lastZone = "Ashenvale", age = 5400, lastEvidence = "honor-kill-message", encounters = {} },
        } },
        rank = { available = true, weekly = { hk = 142, position = 3, of = 24 }, lifetime = { hk = 1980, position = 5, of = 24 }, honorRank = 8, honorTitle = "Knight-Captain",
            battleground = { honorKills = 310 }, allContext = { honorKills = 2290 }, prestige = { weeklyTier = "R12" } },
        rankings = { period = "weekly", offset = 0, limit = 25, total = 4, hasMore = false, rows = {
            { member = "Sylvanas", faction = "Horde", hk = 201, position = 1, prestigeTier = "R14" },
            { member = "Thrall", faction = "Horde", hk = 168, position = 2, prestigeTier = "R13" },
            { member = "Jaina", faction = "Horde", hk = 142, position = 3, prestigeTier = "R12" },
            { member = "Voljin", faction = "Horde", hk = 97, position = 4 },
        } },
        guild = { count = 3, members = {
            { name = "Thrall", rankName = "Warchief", level = 60, class = "Shaman", addon = { status = "seen-recently" } },
            { name = "Jaina", rankName = "Officer", level = 60, class = "Mage", addon = { status = "seen-stale" } },
            { name = "Voljin", rankName = "Member", level = 58, class = "Hunter", addon = { status = "not-observed" } },
        } },
        deathBoard = { { id = "d1", member = "Sylvanas", observedAt = now - 3000, context = "WORLD" } },
        recruitment = { contacts = { { target = "Gromdar", at = now - 86400, member = "Thrall" } }, dnc = { { target = "Spammer", at = now - 7200, member = "Jaina", status = "ACTIVE" } } },
        allied = { status = "transport-unavailable", reason = "Live allied operations are not available yet.", intents = {} },
        personalCombat = {
            { id = "c1", kind = "kill", opponent = "Grimshade", observedAt = now - 600, context = "WORLD", honorObserved = true },
            { id = "c2", kind = "death", observedAt = now - 5000, context = "WORLD" },
        },
        combatStats = { kills = 41, deaths = 12, honorKills = 38, worldKills = 30, worldHonorKills = 28, battlegroundKills = 8, unknownContextKills = 3, currentWorldKillStreak = 4, bestWorldKillStreak = 9 },
        settings = { shareOwnLocation = false, shareDeathAlerts = true, shareEnemySightings = false, streamerMode = false, quietMode = false,
            urgentSound = false, deferNonUrgentDuringCombat = true, allKillsAlerts = true, honorableKillsOnly = false },
    }
end

local saved
function F.Enable()
    if not F.active then saved = ns.Presenter.source end
    ns.Presenter.SetSource({ Snapshot = snapshot, Act = function() return false, "Preview data only." end })
    F.active = true
end
function F.Disable()
    ns.Presenter.SetSource(saved); saved = nil; F.active = false
end
function F.Snapshot() return snapshot() end
