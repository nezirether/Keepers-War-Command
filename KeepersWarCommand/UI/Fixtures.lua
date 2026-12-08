-- Preview data for /kwc preview. Clearly labelled in the window; never mixed with live data
-- and never written anywhere.
local _, ns = ...
local F = { active = false }
ns.Fixtures = F

function F.UrgentCall()
    return { id = "preview:urgent", kind = "death", title = "Thrall was slain", zone = "Hillsbrad Foothills", coords = "52.1, 47.8",
        age = 12, expiresIn = 280, urgent = true, status = "open", evidence = "observed", enemyCount = nil,
        responders = { coming = 1, total = 4 }, canAccept = true, canLocate = true }
end

local function snapshot()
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
        bounties = {
            { id = "b1", target = "Grimshade", race = "Undead", class = "Rogue", level = 60, reward = "50g", zone = "Silverpine Forest", seenAge = 300, status = "active", evidence = "observed" },
            { id = "b2", target = "Thornbrook", race = "Night Elf", class = "Druid", level = 58, reward = "20g", seenAge = nil, status = "active", mine = true, evidence = "reported" },
            { id = "b3", target = "Zuljin", race = "Troll", class = "Hunter", level = 55, reward = "10g", zone = "Stranglethorn", seenAge = 7200, status = "active", evidence = "inferred" },
        },
        rank = { available = true, weekly = { hk = 142, position = 3, of = 24 }, lifetime = { hk = 1980, position = 5, of = 24 }, honorRank = 8, honorTitle = "Knight-Captain" },
    }
end

local saved
function F.Enable()
    saved = ns.Presenter.source
    ns.Presenter.SetSource({ Snapshot = snapshot, Act = function() return false, "Preview data only." end })
    F.active = true
end
function F.Disable()
    ns.Presenter.SetSource(saved); saved = nil; F.active = false
end
function F.Snapshot() return snapshot() end
