local checks, failures = 0, 0
local function check(name, value)
    checks = checks + 1
    if value then
        print("PASS " .. name)
    else
        failures = failures + 1
        print("FAIL " .. name)
    end
end

local sent, frames, now = {}, {}, 100
local currentGuild = "Iron Wolves"
local localRank = 1
combatState = false
local unitFixture
local messages = {}
local playedSounds = {}
SlashCmdList = {}
DEFAULT_CHAT_FRAME = { AddMessage = function(_, text) messages[#messages + 1] = text end }
function CreateFrame()
    local frame = { events = {}, scripts = {}, visible = true }
    function frame:RegisterEvent(event) self.events[event] = true end
    function frame:SetScript(name, fn) self.scripts[name] = fn end
    function frame:Show() self.visible = true end
    function frame:Hide() self.visible = false end
    frames[#frames + 1] = frame
    return frame
end
function UnitName(unit) if unit == "player" then return "Ash Ember" end; if unitFixture and unit == unitFixture.token then return unitFixture.name, "Teldrassil" end end
function GetRealmName() return "Teldrassil" end
function UnitFactionGroup(unit) if unitFixture and unit == unitFixture.token then return "Alliance", "Alliance" end; return "Horde", "Horde" end
function UnitClass(unit) if unitFixture and unit == unitFixture.token then return "Rogue", "ROGUE" end; return "Warrior", "WARRIOR" end
function UnitRace(unit) if unitFixture and unit == unitFixture.token then return "Night Elf", "NightElf" end; return "Orc", "ORC" end
function UnitLevel(unit) return 60 end
function UnitGUID(unit) if unitFixture and unit == unitFixture.token then return "Player-2-00000001" end; return "Player-1-00000001" end
function UnitPVPRank(unit) return 6 end
function UnitExists(unit) return unit == "player" or unitFixture and unit == unitFixture.token end
function UnitIsPlayer(unit) return unit == "player" or unitFixture and unit == unitFixture.token end
function UnitSex() return 3 end
function GetGuildInfo(unit) return currentGuild, localRank == 0 and "Guild Master" or "Officer", localRank end
function GetTime() return now end
function UnitAffectingCombat(unit) if unit == "player" then return combatState end end
function GetServerTime() return 1796760000 + now end
function IsInInstance() return false, "none" end
function GetRealZoneText() return "The Barrens" end
function GetPlayerMapPosition(unit) return 0.25, 0.75 end
function GetNumGuildMembers() return 2 end
function GetGuildRosterInfo(index)
    if index == 1 then return "Ash Ember", localRank == 0 and "Guild Master" or "Officer", localRank, 60, "Warrior" end
    if index == 2 then return "Grom Warcry", "Member", 2, 60, "Shaman" end
end
function GuildRoster() end
function RegisterAddonMessagePrefix() return true end
function SendAddonMessage(prefix, message, channel)
    sent[#sent + 1] = { prefix = prefix, message = message, channel = channel }
end
function PlaySound(sound) playedSounds[#playedSounds + 1] = sound; return true end
YOU_HAVE_SLAIN = "You have slain %s!"

local uiNamespace = {}
assert(loadfile("KeepersWarCommand/Core.lua"))("KeepersWarCommand", uiNamespace)
local function loadEngine(name)
    assert(loadfile("KeepersWarCommand/" .. name .. ".lua"))("KeepersWarCommand", uiNamespace)
end
loadEngine("Runtime")
loadEngine("Storage")
loadEngine("Transport")
loadEngine("Combat")
loadEngine("EnemyIntel")
loadEngine("RapidResponse")
loadEngine("Bounties")
loadEngine("Rankings")
loadEngine("DeathBoard")
loadEngine("Operations")
loadEngine("Allied")
loadEngine("Recruitment")
loadEngine("TacticalMap")
local KWCNext = uiNamespace.Engine
local presented, notifications = nil, {}
assert(loadfile("KeepersWarCommand/UI/Presenter.lua"))("KeepersWarCommand", uiNamespace)
local setPresenterSource = uiNamespace.Presenter.SetSource
uiNamespace.Presenter.SetSource = function(source)
    presented = source
    return setPresenterSource(source)
end
uiNamespace.Alert = { muted = false, Hide = function() end }
uiNamespace.UI = { Refresh = function() end, Toggle = function() end,
    Notify = function(call) notifications[#notifications + 1] = call; return true end }
assert(loadfile("KeepersWarCommand/UIBridge.lua"))("KeepersWarCommand", uiNamespace)

local function fire(event, ...)
    local core = frames[1]
    if core.scripts.OnEvent then core.scripts.OnEvent(core, event, ...) end
end

fire("PLAYER_LOGIN")
fire("GUILD_ROSTER_UPDATE")
check("fresh profile initializes without legacy SavedVariables", KWCNext.state.ready and KWCNextDB.schema == 8 and KeepersWarCommandDB == nil)
check("verified native identity uses 1.60.1 API adapter", KWCNext.Native.PlayerIdentity().name == "Ash Ember"
    and KWCNext.Native.PlayerIdentity().faction == "Horde" and KWCNext.Native.PlayerIdentity().class == "WARRIOR"
    and KWCNext.Native.PlayerIdentity().race == "ORC" and KWCNext.Native.PlayerIdentity().pvpRank == 6)
check("guild partition keyed by realm and guild", KWCNext.Storage.GetGuildScope() == "teldrassil|iron wolves")
check("only supported native events registered", KWCNext.state.events.PLAYER_LOGIN and KWCNext.state.events.CHAT_MSG_ADDON
    and KWCNext.state.events.PLAYER_REGEN_ENABLED and KWCNext.state.events.PLAYER_REGEN_DISABLED
    and KWCNext.state.events.PLAYER_LEAVING_WORLD
    and not KWCNext.state.events.PLAYER_FACTION_CHANGED)
check("location sharing defaults off", KWCNext.Native.OwnLocation() == nil)
check("enemy sighting sharing also defaults off", KWCNext.Storage.GetPreferences().shareEnemySightings == false)
check("engine installs Claude's one-way presenter contract", presented ~= nil and presented.Snapshot ~= nil
    and presented.Act ~= nil and presented.Redact ~= nil)
check("rank and bounty placeholders stay explicitly unavailable", presented
    and presented.Snapshot().rank.available == false and #presented.Snapshot().bounties == 0)
check("UI contract exposes persisted settings with privacy-safe defaults", presented
    and presented.Snapshot().settings.shareOwnLocation == false and presented.Snapshot().settings.streamerMode == false
    and presented.Snapshot().settings.quietMode == false)
local settingApplied = presented and presented.Act("set-preference", "streamerMode=on")
local settingRejected = presented and presented.Act("set-preference", "unknownToggle=on")
check("named settings action persists allowed values and rejects unknown names", settingApplied
    and presented.Snapshot().settings.streamerMode == true and not settingRejected)
presented.Act("set-preference", "streamerMode=off")
preWorldMessages = #messages
preWorldUrgent = #notifications
KWCNext.Emit("COMBAT_DEATH", { id = "pre-world-death", kind = "death", context = "WORLD" })
KWCNext.Emit("CALL_CHANGED", { id = "pre-world-call", kind = "backup", urgent = true,
    state = "OPEN", openedBy = "Grom Warcry", responders = {} }, "remote-create")
check("automatic notices stay suppressed before entering the world", #messages == preWorldMessages
    and #notifications == preWorldUrgent)
fire("PLAYER_ENTERING_WORLD")
fire("PLAYER_LEAVING_WORLD")
preWorldMessages = #messages
KWCNext.Emit("COMBAT_DEATH", { id = "leaving-world-death", kind = "death", context = "WORLD" })
check("world-exit/loading transition suppresses automatic notices", #messages == preWorldMessages)
fire("PLAYER_ENTERING_WORLD")
local urgentTestCall = { id = "policy-call", kind = "backup", reason = "Urgent test", urgent = true,
    state = "OPEN", openedBy = "Grom Warcry", createdAt = KWCNext.Native.EpochTime(), responders = {} }
KWCNext.Storage.SetPreference("urgentSound", true)
local notifyBeforeUrgent, soundBeforeUrgent = #notifications, #playedSounds
KWCNext.Emit("CALL_CHANGED", urgentTestCall, "remote-create")
check("urgent sound preference plays only after an urgent alert is shown",
    #notifications == notifyBeforeUrgent + 1 and #playedSounds == soundBeforeUrgent + 1
        and playedSounds[#playedSounds] == "RaidWarning")
KWCNext.Storage.SetPreference("quietMode", true)
local notifyBeforeQuiet, soundBeforeQuiet = #notifications, #playedSounds
KWCNext.Emit("CALL_CHANGED", urgentTestCall, "remote-create")
check("quiet mode suppresses the urgent alert and sound",
    #notifications == notifyBeforeQuiet and #playedSounds == soundBeforeQuiet
        and urgentTestCall.reason == "Urgent test")
KWCNext.Storage.SetPreference("quietMode", false)
KWCNext.Storage.SetPreference("urgentSound", false)
notifications, playedSounds = {}, {}
function IsInInstance() return true, "pvp" end
preWorldUrgent = #notifications
KWCNext.Emit("CALL_CHANGED", { id = "instance-call", kind = "backup", urgent = true,
    state = "OPEN", openedBy = "Grom Warcry", responders = {} }, "remote-create")
check("automatic urgent popups are suppressed in battlegrounds", #notifications == preWorldUrgent)
function IsInInstance() return false, "none" end
local peerHello = "N1|HELLO|teldrassil%7Ciron%20wolves|peer-hello-v1|1796760000|build=0.0.2-dev&faction=Horde"
check("guild HELLO persists sender-bound addon build and accepted wire protocol",
    KWCNext.Transport.Receive("KWCNEXT", peerHello, "GUILD", "Ash Ember")
        and KWCNext.Transport.GuildPeers(10)[1].member == "Ash Ember"
        and KWCNext.Transport.GuildPeers(10)[1].build == "0.0.2-dev"
        and KWCNext.Transport.GuildPeers(10)[1].protocol == 1)
local guildSnapshot = KWCNext.Transport.GuildSnapshot(10)
local unknownPeer = guildSnapshot.members[2]
check("guild roster reports native ranks and honestly marks unseen addon peers",
    guildSnapshot.count == 2 and unknownPeer.name == "Grom Warcry" and unknownPeer.rank == 2
        and unknownPeer.addon.status == "not-observed" and guildSnapshot.note:find("does not mean", 1, true) ~= nil)
local ctaStart = KWCNext.Native.EpochTime() + 1200
local scheduledCTA = KWCNext.Operations.Schedule("Ashenvale Rally", "Ashenvale", ctaStart, 1800)
check("officer can schedule a bounded guild Call to Arms", scheduledCTA
    and scheduledCTA.status == "SCHEDULED" and scheduledCTA.startAt == ctaStart)
bridgeSchedule = presented.Act("schedule-operation", "Bridge Rally|Ashenvale|" .. tostring(ctaStart + 3600) .. "|900|CTA")
bridgeOperationFound = false
for _, bridgeOperationRow in ipairs(KWCNext.Operations.Snapshot(25)) do
    if bridgeOperationRow.title == "Bridge Rally" then bridgeOperationFound = true end
end
check("validated Presenter action reaches the officer-checked operation scheduler", bridgeSchedule and bridgeOperationFound)
local scheduledPatrol = KWCNext.Operations.Schedule("Northwatch Patrol", "Ashenvale", ctaStart, 1800, "PATROL")
local rejectedOperationKind = KWCNext.Operations.Schedule("Invalid", "Ashenvale", ctaStart, 1800, "RAID")
check("scheduled patrol retains its typed operation kind and rejects unsupported kinds",
    scheduledPatrol and scheduledPatrol.kind == "PATROL" and not rejectedOperationKind)
local ctaResponded = scheduledCTA and KWCNext.Operations.Respond(scheduledCTA.id, "JOINED")
local ctaStarted = scheduledCTA and KWCNext.Operations.Start(scheduledCTA.id)
local ctaCompleted = scheduledCTA and KWCNext.Operations.Complete(scheduledCTA.id, "NO_CONTACT", "No target observed")
check("Call to Arms records self-reported response and explicit after-action result", ctaResponded
    and ctaStarted and ctaCompleted and scheduledCTA.status == "CLOSED"
    and scheduledCTA.result == "NO_CONTACT" and scheduledCTA.outcomeEvidence == "guild-player-confirmed")
check("CTA summary never manufactures victory or attendee evidence", scheduledCTA and scheduledCTA.responses["ash ember"]
    and scheduledCTA.responses["ash ember"].status == "JOINED" and scheduledCTA.outcomeEvidence == "guild-player-confirmed")
local candidateAllowed = KWCNext.Recruitment.CanContact("Test Candidate")
local contactLogged = KWCNext.Recruitment.RecordContact("Test Candidate")
local cooldownAllowed, cooldownReason, contactReadyAt = KWCNext.Recruitment.CanContact("Test Candidate")
check("guild recruitment applies a 72-hour contact cooldown", candidateAllowed and contactLogged
    and not cooldownAllowed and cooldownReason == "guild contact cooldown is active"
    and contactReadyAt == KWCNext.Native.EpochTime() + 72 * 60 * 60)
local dncAdded = KWCNext.Recruitment.AddDNC("Do Not Contact Candidate")
local dncAllowed, dncReason = KWCNext.Recruitment.CanContact("Do Not Contact Candidate")
check("permanent guild DNC blocks contact independently of cooldown", dncAdded and not dncAllowed
    and dncReason == "candidate is on the guild Do Not Contact list")
check("officer cannot remove permanent DNC without guild leader authority",
    not KWCNext.Recruitment.RemoveDNC("Do Not Contact Candidate"))
for index = 1, 5 do
    KWCNext.Storage.RecordRecruitContact({ target = "Paging Contact " .. index, at = KWCNext.Native.EpochTime() - index,
        member = "Ash Ember", evidence = "officer-reported" })
    KWCNext.Storage.SetRecruitDNC({ target = "Paging DNC " .. index, at = KWCNext.Native.EpochTime() - index,
        member = "Ash Ember", status = "ACTIVE", evidence = "officer-reported" })
end
local recruitmentPage1 = uiNamespace.EngineBridge.Snapshot({ recruitmentLimit = 2 }).recruitment
local recruitmentPage2 = uiNamespace.EngineBridge.Snapshot({ recruitmentLimit = 2,
    contactOffset = 2.8, dncOffset = 2.8 }).recruitment
check("recruitment snapshots page all bounded contacts and DNC with stable totals",
    recruitmentPage1.contactsPage.total == 6 and recruitmentPage1.contactsPage.hasMore
        and #recruitmentPage1.contacts == 2 and recruitmentPage2.contactsPage.offset == 2
        and recruitmentPage2.contactsPage.total == recruitmentPage1.contactsPage.total
        and recruitmentPage1.contacts[1].target ~= recruitmentPage2.contacts[1].target
        and recruitmentPage1.dncPage.total == 6 and recruitmentPage2.dncPage.offset == 2
        and #recruitmentPage2.dnc == 2 and recruitmentPage2.dnc[1].target ~= recruitmentPage1.dnc[1].target)

local call = KWCNext.Response.CreateCall("Rival spotted|need help")
check("player emergency creates a guild call without private location", call and call.state == "OPEN"
    and call.zone == nil and #sent > 0 and sent[1].prefix == "KWCNEXT" and sent[1].channel == "GUILD")
check("tactical bridge is receive-only and exposes no coordinates without call consent",
    uiNamespace.EngineBridge.Snapshot().tactical.mode == "receive-only"
        and #uiNamespace.EngineBridge.Snapshot().tactical.callPins == 0)
for i = 1, 40 do
    now = now + 1
    frames[2].scripts.OnUpdate(frames[2], 1)
end
local openPacket
for i = 1, #sent do
    if sent[i].message:find("|CALL_OPEN|", 1, true) then openPacket = sent[i].message end
end
check("queued call delivery stays within the throttle and carries no location by default", openPacket ~= nil
    and not openPacket:find("zone=", 1, true) and not openPacket:find("x=", 1, true))
local wire = "N1|CALL_OPEN|" .. "teldrassil%7Ciron%20wolves" .. "|peer-open-1|1796760100|created=1796760100&id=peer-call-1&reason=Member%20down"
check("guild roster sender can open a validated call", KWCNext.Transport.Receive("KWCNEXT", wire, "GUILD", "Grom Warcry")
    and KWCNext.Response.GetCall("peer-call-1") ~= nil)
check("new guild call produces one urgent presentation alert", #notifications == 1
    and notifications[1].kind == "backup" and notifications[1].urgent == true)
local uiSnapshot = uiNamespace.Presenter.Snapshot()
local uiCall
for _, item in ipairs(uiSnapshot.calls) do if item.id == "peer-call-1" then uiCall = item end end
check("UI presenter exposes backend call data and honest unavailable rank", uiSnapshot.ready
    and uiCall ~= nil and uiCall.kind == "backup" and uiSnapshot.rank.available == false)
check("replayed packet is dropped", not KWCNext.Transport.Receive("KWCNEXT", wire, "GUILD", "Grom Warcry"))
check("foreign channel and unknown sender are rejected", not KWCNext.Transport.Receive("KWCNEXT", wire, "WHISPER", "Grom Warcry")
    and not KWCNext.Transport.Receive("KWCNEXT", wire, "GUILD", "Stranger"))
local syncRequest = "N1|STATE_REQUEST|teldrassil%7Ciron%20wolves|peer-sync-1|1796760100|request=active-calls"
check("validated guild recovery request returns a bounded active-call snapshot", KWCNext.Transport.Receive("KWCNEXT", syncRequest, "GUILD", "Grom Warcry"))
for i = 1, 40 do
    now = now + 1
    frames[2].scripts.OnUpdate(frames[2], 1)
end
local snapshotPacket
for i = 1, #sent do
    if sent[i].message:find("|CALL_SNAPSHOT|", 1, true) then snapshotPacket = sent[i].message end
end
check("offline recovery snapshot contains an active call", snapshotPacket ~= nil
    and (snapshotPacket:find("state=OPEN", 1, true) or snapshotPacket:find("state=ACTIVE", 1, true)))

local accepted = KWCNext.Response.AcceptCall("peer-call-1")
local advanced = KWCNext.Response.SetResponderStatus("peer-call-1", "ON_SCENE")
check("response lifecycle accepts then advances status", accepted and advanced
    and KWCNext.Response.GetCall("peer-call-1").responders["ash ember"].status == "ON_SCENE")
local closed = KWCNext.Response.CloseCall("peer-call-1", "NO_CONTACT", "Target not located")
check("owner/officer closes only with explicit outcome", closed and KWCNext.Response.GetCall("peer-call-1").state == "CLOSED"
    and KWCNext.Response.GetCall("peer-call-1").outcome == "NO_CONTACT")
local afterAction
for _, item in ipairs(uiNamespace.Presenter.Snapshot().calls) do if item.id == "peer-call-1" then afterAction = item end end
check("UI history retains the explicit after-action result", afterAction and afterAction.status == "resolved"
    and afterAction.title:find("NO_CONTACT", 1, true) ~= nil and afterAction.evidence == "confirmed")

local maybeWire = "N1|CALL_OPEN|teldrassil%7Ciron%20wolves|peer-maybe-1|1796760100|created=1796760100&id=peer-maybe-1&kind=backup&reason=Need%20support"
KWCNext.Transport.Receive("KWCNEXT", maybeWire, "GUILD", "Grom Warcry")
local maybeOk = uiNamespace.Presenter.Act("maybe", "peer-maybe-1")
local maybeSnapshot
for _, item in ipairs(uiNamespace.Presenter.Snapshot().calls) do if item.id == "peer-maybe-1" then maybeSnapshot = item end end
local busyOk = uiNamespace.Presenter.Act("busy", "peer-maybe-1")
local busySnapshot
for _, item in ipairs(uiNamespace.Presenter.Snapshot().calls) do if item.id == "peer-maybe-1" then busySnapshot = item end end
local reaccepted = uiNamespace.Presenter.Act("accept", "peer-maybe-1")
check("maybe and busy actions preserve explicit responder states", maybeOk and busyOk
    and maybeSnapshot and maybeSnapshot.myStatus == "maybe"
    and busySnapshot and busySnapshot.myStatus == "busy" and reaccepted)

local changed = 0
KWCNext.On("GUILD_CONTEXT_CHANGED", function() changed = changed + 1 end)
KWCNext.Response.CreateCall("Transport throttle warmup")
KWCNext.Response.CreateCall("Old guild queued secret")
currentGuild = "New Guild"
fire("GUILD_ROSTER_UPDATE")
check("guild switch selects a clean isolated partition", changed == 1 and KWCNext.Response.ListActiveCalls()[1] == nil)
for i = 1, 3 do now = now + 1; frames[2].scripts.OnUpdate(frames[2], 1) end
local leakedOldGuildPacket = false
for _, packet in ipairs(sent) do
    if packet.message:find("Old%%20guild%%20queued%%20secret") then leakedOldGuildPacket = true end
end
check("pending messages from a previous guild are dropped on guild switch", not leakedOldGuildPacket)
currentGuild = "Iron Wolves"
fire("GUILD_ROSTER_UPDATE")
check("returning to prior guild restores only its own history", KWCNext.Response.GetCall("peer-call-1") ~= nil)

check("streamer redaction is opt-in and preserves canonical values", presented.Redact("Grom Warcry", "name") == "Grom Warcry")
KWCNext.Storage.SetPreference("streamerMode", true)
check("streamer mode conceals names and locations only in presentation", presented.Redact("Grom Warcry", "name") == "Hidden player"
    and presented.Redact("The Barrens", "location") == "Hidden location"
    and KWCNext.Response.GetCall("peer-call-1").openedBy == "Grom Warcry")
privateNoticeBase = #messages
KWCNext.Emit("COMBAT_KILL", { id = "streamer-notice", kind = "kill", context = "WORLD",
    honorObserved = true, opponent = "Streamer Protected Name" })
check("streamer mode redacts noninterrupting combat notices without mutating records", #messages == privateNoticeBase + 1
    and messages[#messages]:find("Hidden player", 1, true)
    and not messages[#messages]:find("Streamer Protected Name", 1, true))
KWCNext.Storage.SetPreference("streamerMode", false)

now = math.floor(now / 4) * 4 + 3
local first = KWCNext.Combat.OnHonorMessage("You have slain Rival Rogue!")
now = now + 1
local duplicate = KWCNext.Combat.OnHonorMessage("You have slain Rival Rogue!")
check("localized honor evidence deduplicates across fixed time-bucket boundaries", first ~= nil and duplicate == nil)
check("verified World kill produces one noninterrupting local notice", first ~= nil
    and messages[#messages]:find("World honorable kill recorded", 1, true)
    and messages[#messages]:find("Rival Rogue", 1, true))
noticeCountAfterKill = #messages
KWCNext.Emit("COMBAT_KILL", first)
check("replayed combat record does not repeat its local notice", #messages == noticeCountAfterKill)
preferenceReplayCount = #messages
KWCNext.Emit("READY", true)
check("reinstalling the bridge does not replay historical combat notices", #messages == preferenceReplayCount)
KWCNext.Storage.SetPreference("allKillsAlerts", false)
KWCNext.Storage.SetPreference("honorableKillsOnly", false)
KWCNext.Emit("COMBAT_KILL", { id = "alerts-off", kind = "kill", context = "WORLD", honorObserved = true, opponent = "Alerts Off" })
KWCNext.Storage.SetPreference("honorableKillsOnly", true)
KWCNext.Emit("COMBAT_KILL", { id = "hk-only-nonhk", kind = "kill", context = "WORLD", honorObserved = false, opponent = "Uncredited Rival" })
policyBase = #messages
KWCNext.Emit("COMBAT_KILL", { id = "hk-only-hk", kind = "kill", context = "WORLD", honorObserved = true, opponent = "HK Rival" })
check("all-kills and honorable-only preferences filter accepted records", #messages == policyBase + 1
    and messages[#messages]:find("HK Rival", 1, true))
KWCNext.Storage.SetPreference("allKillsAlerts", true)
KWCNext.Storage.SetPreference("honorableKillsOnly", false)
check("eligible World honorable kill advances a persistent streak once", first and KWCNext.Combat.Statistics().currentWorldKillStreak == 1
    and KWCNext.Combat.Statistics().bestWorldKillStreak == 1)
check("KWC weekly boundaries are deterministic UTC Mondays", KWCNext.Rankings.WeekKey(345600) == 0
    and KWCNext.Rankings.WeekKey(345599) == -1)
local ownRankRows = KWCNext.Rankings.Leaderboard("lifetime", 10)
check("guild World honorable-kill ranking records the local member", #ownRankRows == 1
    and ownRankRows[1].member == "Ash Ember" and ownRankRows[1].hk == 1)
function IsInInstance() return true, "pvp" end
now = now + 5
messagesBeforeBG = #messages
local bg = KWCNext.Combat.OnHonorMessage("You have slain Battleground Rival!")
check("battleground totals remain separate", bg and bg.context == "BATTLEGROUND"
    and KWCNext.Combat.Statistics().battlegroundKills == 1 and KWCNext.Combat.Statistics().currentWorldKillStreak == 1)
check("battleground kill does not trigger an automatic KWC notice", #messages == messagesBeforeBG)
check("all-context and battleground honor counters remain separate from World totals",
    KWCNext.Storage.GetLocalWorldRank().allTimeHonor == KWCNext.Combat.Statistics().honorKills
        and KWCNext.Storage.GetLocalWorldRank().battlegroundHonor == 1
        and KWCNext.Storage.GetLocalWorldRank().lifetime == KWCNext.Combat.Statistics().worldHonorKills)
function IsInInstance() return nil end
GetInstanceInfo = nil
now = now + 5
messagesBeforeUnknown = #messages
local unknown = KWCNext.Combat.OnHonorMessage("You have slain Unknown Context Rival!")
check("unverifiable instance context stays unknown", unknown and unknown.context == "UNKNOWN"
    and KWCNext.Combat.Statistics().unknownContextKills == 1)
check("unknown context fails closed for automatic combat notices", #messages == messagesBeforeUnknown)
local personalCombat = KWCNext.Combat.GetRecent(10)
check("personal combat query exposes observed evidence without inventing an opponent", #personalCombat >= 3
    and personalCombat[1].kind == "kill" and personalCombat[1].opponent == "Unknown Context Rival"
    and personalCombat[1].context == "UNKNOWN" and personalCombat[1].evidence == "CHAT_MSG_COMBAT_HONOR_GAIN")

function IsInInstance() return false, "none" end
now = now + 10
combatState = true
fire("PLAYER_REGEN_DISABLED")
deferredMessages = #messages
KWCNext.Emit("COMBAT_KILL", { id = "deferred-kill", kind = "kill", context = "WORLD",
    honorObserved = true, opponent = "Deferred Rival" })
KWCNext.Emit("COMBAT_DEATH", { id = "deferred-death", kind = "death", context = "WORLD" })
check("nonurgent kill/death notices defer during combat without identifying a killer", #messages == deferredMessages)
combatState = false
fire("PLAYER_REGEN_ENABLED")
check("combat deferral emits one bounded privacy-safe digest after combat", #messages == deferredMessages + 1
    and messages[#messages]:find("After combat: 1 World PvP kill(s), 1 World PvP death(s)", 1, true)
    and not messages[#messages]:find("Deferred Rival", 1, true)
    and not messages[#messages]:find("killer", 1, true))
combatState = true
fire("PLAYER_REGEN_DISABLED")
boundedDigestBase = #messages
for alertIndex = 1, 105 do
    KWCNext.Emit("COMBAT_KILL", { id = "bounded-digest-" .. alertIndex, kind = "kill", context = "WORLD", honorObserved = true })
end
check("deferred combat alert storage is capped and remains noninterrupting", #messages == boundedDigestBase)
combatState = false
fire("PLAYER_REGEN_ENABLED")
check("bounded post-combat digest reports at most the configured 100 events", #messages == boundedDigestBase + 1
    and messages[#messages]:find("After combat: 100 World PvP kill(s), 0 World PvP death(s)", 1, true))
combatState = true
fire("PLAYER_REGEN_DISABLED")
KWCNext.Storage.SetPreference("deferNonUrgentDuringCombat", false)
immediateDuringCombat = #messages
KWCNext.Emit("COMBAT_KILL", { id = "immediate-kill", kind = "kill", context = "WORLD",
    honorObserved = true, opponent = "Immediate Rival" })
check("disabling combat deferral allows only the noninterrupting chat notice", #messages == immediateDuringCombat + 1
    and messages[#messages]:find("Immediate Rival", 1, true))
KWCNext.Storage.SetPreference("deferNonUrgentDuringCombat", true)
combatState = false
fire("PLAYER_REGEN_ENABLED")
noticesBeforeQuietCombat = #messages
KWCNext.Storage.SetPreference("quietMode", true)
KWCNext.Emit("COMBAT_KILL", { id = "quiet-kill", kind = "kill", context = "WORLD",
    honorObserved = true, opponent = "Quiet Rival" })
check("quiet mode suppresses local kill/death notices", #messages == noticesBeforeQuietCombat)
KWCNext.Storage.SetPreference("quietMode", false)
noticesBeforeInstance = #messages
function IsInInstance() return true, "raid" end
KWCNext.Emit("COMBAT_KILL", { id = "instance-kill", kind = "kill", context = "WORLD",
    honorObserved = true, opponent = "Instance Rival" })
check("raid/dungeon instance context suppresses automatic notices", #messages == noticesBeforeInstance)
function IsInInstance() return false, "none" end
local deathObservedAt = KWCNext.Native.EpochTime() - 30
local verifiedDeath = { id = "fixture-verified-death", kind = "death", opponent = "Revenge Target",
    opponentEvidence = "combat-log-final-blow", opponentGUID = "Player-2-00000001",
    observedAt = deathObservedAt, context = "WORLD", evidence = "COMBAT_LOG_EVENT_UNFILTERED", status = "observed" }
KWCNext.Storage.AddCombatRecord("death", verifiedDeath)
local unverifiedDeath = { id = "fixture-unverified-death", kind = "death", opponent = "Unknown Attacker",
    observedAt = deathObservedAt, context = "WORLD", evidence = "PLAYER_DEAD", status = "observed" }
KWCNext.Storage.AddCombatRecord("death", unverifiedDeath)
KWCNext.Storage.AppendGuildDeath({ sender = "Grom Warcry", event = "fixture-guild-death",
    kind = "death", opponent = "Revenge Target", opponentEvidence = "combat-log-final-blow",
    observedAt = deathObservedAt, context = "WORLD" })
check("revenge matcher rejects unverified attacker evidence", not KWCNext.Combat.Relation("Unknown Attacker", KWCNext.Native.EpochTime()).revenge)
local revengeKill = KWCNext.Combat.OnHonorMessage("You have slain Revenge Target!")
check("eligible world honor kill can claim one verified personal revenge and guild avenge", revengeKill
    and revengeKill.revenge and revengeKill.avengedGuildmate and verifiedDeath.revengeKillId == revengeKill.id
    and KWCNext.Storage.GetGuildData(false).deaths[1].avengedBy[KWCNext.Storage.GetProfileKey()] == revengeKill.id)
now = now + 5
local repeatedRevenge = KWCNext.Combat.OnHonorMessage("You have slain Revenge Target!")
check("one prior death cannot award repeated revenge or avenge credit", repeatedRevenge
    and not repeatedRevenge.revenge and not repeatedRevenge.avengedGuildmate)
check("World kill streak counts only honor events and keeps a best record", KWCNext.Combat.Statistics().currentWorldKillStreak == 3
    and KWCNext.Combat.Statistics().bestWorldKillStreak == 3 and KWCNext.Combat.Statistics().worldHonorKills >= 3)

local before = #KWCNext.Storage.GetCombatRecords("death")
fire("PLAYER_DEAD")
now = now + 1
fire("PLAYER_DEAD")
check("death events persist locally and deduplicate", #KWCNext.Storage.GetCombatRecords("death") == before + 1)
check("World death resets current but preserves best kill streak", KWCNext.Combat.Statistics().currentWorldKillStreak == 0
    and KWCNext.Combat.Statistics().bestWorldKillStreak == 3)

KWCNext.Storage.SetPreference("shareDeathAlerts", true)
now = now + 10
fire("PLAYER_DEAD")
for i = 1, 40 do
    now = now + 1
    frames[2].scripts.OnUpdate(frames[2], 1)
end
local deathAlerts = 0
for i = 1, #sent do
    if sent[i].message:find("|DEATH_ALERT|", 1, true) then deathAlerts = deathAlerts + 1 end
end
check("opted-in death alert is transmitted once", deathAlerts == 1)
local worldDeathPackets = 0
local worldDeathPacket
for i = 1, #sent do
    if sent[i].message:find("|WORLD_DEATH|", 1, true) then worldDeathPackets = worldDeathPackets + 1; worldDeathPacket = sent[i].message end
end
check("consented World death publishes a guild death-board event without location", worldDeathPackets == 1
    and worldDeathPacket:find("|WORLD_DEATH|", 1, true) ~= nil
    and not worldDeathPacket:find("zone=", 1, true) and not worldDeathPacket:find("opponent=", 1, true))
local worldDeathAt = tostring(KWCNext.Native.EpochTime())
local peerDeathAccepted = KWCNext.DeathBoard.ReceivePacket("Grom Warcry", { id = "grom-death-1",
    member = "Grom Warcry", faction = "Horde", at = worldDeathAt })
local peerDeathReplay = KWCNext.DeathBoard.ReceivePacket("Grom Warcry", { id = "grom-death-1",
    member = "Grom Warcry", faction = "Horde", at = worldDeathAt })
check("guild World death board accepts sender-bound records once", peerDeathAccepted and not peerDeathReplay
    and KWCNext.DeathBoard.List(10)[1].sender == "Grom Warcry"
    and KWCNext.DeathBoard.List(10)[1].opponent == nil and KWCNext.DeathBoard.List(10)[1].zone == nil)
local spoofDeathAccepted = KWCNext.DeathBoard.ReceivePacket("Grom Warcry", { id = "spoof-death-1",
    member = "Ash Ember", faction = "Horde", at = worldDeathAt })
check("guild death board refuses a packet assigning another member as victim", not spoofDeathAccepted)
local deathWireAt = tostring(KWCNext.Native.EpochTime())
local deathWire = "N1|WORLD_DEATH|teldrassil%7Ciron%20wolves|ash-world-death-wire-1|1796760000|at="
    .. deathWireAt .. "&faction=Horde&id=ash-wire-death&member=Ash%20Ember"
check("World death protocol packet passes guild scope and sender validation", KWCNext.Transport.Receive(
    "KWCNEXT", deathWire, "GUILD", "Ash Ember")
    and KWCNext.Storage.GetWorldDeaths(10)[1].id == "ash-wire-death")

local previousGuild = currentGuild
currentGuild = nil
fire("GUILD_ROSTER_UPDATE")
now = now + 5
local unguildedKill = KWCNext.Combat.OnHonorMessage("You have slain Solo Rival!")
local unguildedDeathCount = #KWCNext.Storage.GetCombatRecords("death")
fire("PLAYER_DEAD")
check("personal combat history remains available without guild membership", not KWCNext.Storage.GetGuildScope()
    and unguildedKill ~= nil and #KWCNext.Storage.GetCombatRecords("death") == unguildedDeathCount + 1)
currentGuild = previousGuild
fire("GUILD_ROSTER_UPDATE")

unitFixture = { token = "target", name = "Silverleaf" }
fire("PLAYER_TARGET_CHANGED")
local dossier = KWCNext.EnemyIntel.Search("silverleaf")[1]
check("target observation captures verified opposing player dossier and native class/race", dossier
    and dossier.guid == "Player-2-00000001" and dossier.class == "ROGUE" and dossier.race == "NightElf"
    and dossier.lastEvidence == "native-unit-api")
check("watchlist and private notes persist in the character profile", KWCNext.EnemyIntel.AddWatch("Silverleaf")
    and KWCNext.EnemyIntel.SetPrivateNote("Silverleaf", "Met near the road")
    and KWCNext.EnemyIntel.Search("silverleaf", { watchlisted = true })[1].privateNote == "Met near the road")
local enemyPage = uiNamespace.EngineBridge.Snapshot({ enemyQuery = "silverleaf", limit = 1, offset = 0 }).enemies
local enemyOverflow = uiNamespace.EngineBridge.Snapshot({ enemyQuery = "silverleaf", limit = 1, offset = 1 }).enemies
local enemyFraction = uiNamespace.EngineBridge.Snapshot({ enemyQuery = "silverleaf", limit = 1.8, offset = 0.6 }).enemies
check("Enemies snapshot is searchable, paginated, and omits private GUIDs", #enemyPage.enemies == 1
    and enemyPage.total == 1 and enemyPage.enemies[1].privateNote == "Met near the road"
    and enemyPage.enemies[1].guid == nil and enemyPage.enemies[1].nativeIdentity
    and enemyPage.enemies[1].nativeIdentity.evidence == "native-unit-api"
    and #enemyOverflow.enemies == 0 and enemyOverflow.total == 1
    and #enemyFraction.enemies == 1 and enemyFraction.offset == 0 and enemyFraction.limit == 1)
local presentedSnapshot = uiNamespace.Presenter.Snapshot({ enemyQuery = "silverleaf", limit = 1, offset = 0 })
check("Presenter forwards the real engine pages for all six tabs and never exposes a GUID",
    #presentedSnapshot.enemies.rows == 1 and presentedSnapshot.enemies.rows[1].guid == nil and presentedSnapshot.enemies.rows[1].privateNote == "Met near the road"
    and presentedSnapshot.enemies.total == 1 and presentedSnapshot.settingsKnown == true and type(presentedSnapshot.settings.streamerMode) == "boolean"
    and type(presentedSnapshot.bountyPage.total) == "number" and type(presentedSnapshot.rankings.total) == "number"
    and type(presentedSnapshot.guild.members) == "table" and type(presentedSnapshot.operations) == "table"
    and type(presentedSnapshot.recruitment.contacts) == "table" and type(presentedSnapshot.personalCombat) == "table"
    and presentedSnapshot.combatStats ~= nil and presentedSnapshot.allied.status ~= nil)
local updatedNote = presented.Act("set-enemy-note", "Silverleaf|Private follow-up")
local clearedNote = presented.Act("clear-enemy-note", "Silverleaf")
check("Enemy tab actions update and clear local notes without changing shared sighting policy",
    updatedNote and clearedNote and KWCNext.EnemyIntel.Search("silverleaf")[1].privateNote == nil
        and KWCNext.Storage.GetPreferences().shareEnemySightings == false)
check("enemy sharing requires both explicit sighting and own-location consent", not KWCNext.EnemyIntel.ShareSight(dossier,
    { at = KWCNext.Native.EpochTime(), zone = "The Barrens" }))
KWCNext.Storage.SetPreference("shareEnemySightings", true)
check("sighting opt-in alone still cannot transmit scout location", not KWCNext.EnemyIntel.ShareSight(dossier,
    { at = KWCNext.Native.EpochTime(), zone = "The Barrens" }))
KWCNext.Storage.SetPreference("shareOwnLocation", true)
local sharedSight = KWCNext.EnemyIntel.ShareSight(dossier, { at = KWCNext.Native.EpochTime(), zone = "The Barrens" })
for i = 1, 40 do now = now + 1; frames[2].scripts.OnUpdate(frames[2], 1) end
local sightPacket
for i = #sent, 1, -1 do
    if sent[i].message:find("|ENEMY_SIGHTING|", 1, true) then sightPacket = sent[i].message; break end
end
check("opted-in sighting sync sends approved fields and excludes private note", sharedSight and sightPacket ~= nil
    and sightPacket:find("Silverleaf", 1, true) and sightPacket:find("The%%20Barrens")
    and not sightPacket:find("Met near the road", 1, true))
local sightAt = tostring(KWCNext.Native.EpochTime())
local receivedSight = "N1|ENEMY_SIGHTING|teldrassil%7Ciron%20wolves|peer-sight-1|1796760000|class=ROGUE&faction=Alliance&id=peer-sight-1&name=Scout&race=NightElf&seen="
    .. sightAt .. "&zone=Ashenvale"
check("guild member sighting is stored in the current guild partition", KWCNext.Transport.Receive("KWCNEXT", receivedSight, "GUILD", "Grom Warcry")
    and KWCNext.Storage.GetGuildEnemySightings()[1].sender == "Grom Warcry")
local zoneIntel = KWCNext.TacticalMap.GetZoneSightings("Ashenvale", 10)
check("tactical sighting feed preserves age and source without inventing map coordinates", #zoneIntel == 1
    and zoneIntel[1].name == "Scout" and zoneIntel[1].source == "Grom Warcry"
    and zoneIntel[1].coordinates == nil and zoneIntel[1].age ~= nil)
local ownPositionCall = KWCNext.Response.CreateCall("Consented location test")
local callPins = KWCNext.TacticalMap.GetCallPins("The Barrens", 10)
check("consented guild call exposes only its own zone-relative coordinate pin", ownPositionCall
    and ownPositionCall.locationConsent == true and #callPins == 1
    and callPins[1].x == 0.25 and callPins[1].y == 0.75 and callPins[1].zone == "The Barrens")
unitFixture = nil

local identityBounty = KWCNext.Bounties.Create("Silverleaf", 25000, 3600)
local identityBountyRow
for _, item in ipairs(KWCNext.Bounties.Snapshot(25)) do
    if identityBounty and item.id == identityBounty.id then identityBountyRow = item end
end
check("bounty identity backfill uses the unique native-API enemy dossier", identityBountyRow
    and identityBountyRow.targetIdentity and identityBountyRow.targetIdentity.race == "NightElf"
    and identityBountyRow.targetIdentity.class == "ROGUE"
    and identityBountyRow.targetIdentity.evidence == "native-unit-api")
local duplicateNameDossier = KWCNext.EnemyIntel.Observe({ name = "Silverleaf", realm = "OtherRealm",
    faction = "Alliance", class = "MAGE", race = "Orc", guid = "Player-2-00000002", evidence = "native-unit-api" },
    "native-unit-api", "Ashenvale", "target", KWCNext.Native.EpochTime())
local ambiguousBountyRow
for _, item in ipairs(KWCNext.Bounties.Snapshot(25)) do
    if identityBounty and item.id == identityBounty.id then ambiguousBountyRow = item end
end
check("ambiguous same-name bounty targets retain unknown identity", duplicateNameDossier
    and ambiguousBountyRow and ambiguousBountyRow.targetIdentity == nil)

local bounty = KWCNext.Bounties.Create("Warden", 60000, 3600)
local duplicateBounty = KWCNext.Bounties.Create("Warden", 40000, 3600)
local bridgePledge = presented.Act("pledge-bounty", bounty.id .. "|1000")
local bridgeWithdrawal = presented.Act("pledge-bounty", bounty.id .. "|0")
check("bounty pledge and withdrawal actions use the validated engine ledger", bridgePledge and bridgeWithdrawal
    and (bounty.pledges["ash ember"] or 0) == 0)
now = now + 1
KWCNext.Bounties.Pledge(bounty.id, 5000)
now = now + 2
local bountyKill = KWCNext.Combat.OnHonorMessage("You have slain Warden!")
local bountyClaimed = bountyKill and KWCNext.Bounties.Claim(bounty.id, bountyKill.id)
check("bounty claims require a matching post-dated World honorable-kill record", bounty and duplicateBounty and bountyClaimed
    and bounty.status == "CLAIM_REPORTED" and bounty.claimId ~= nil)
local bountyPageSnapshot = uiNamespace.EngineBridge.Snapshot({ bountyView = "all", bountyQuery = "ward",
    bountyLimit = 1, bountyOffset = 1.8 })
local bountyHistorySnapshot = uiNamespace.EngineBridge.Snapshot({ bountyView = "history", bountyQuery = "ward",
    bountyLimit = 10, bountyOffset = 0 })
local malformedBountyQuery = uiNamespace.EngineBridge.Snapshot({ bountyQuery = {}, bountyStatus = {} }).bountyPage
local bountyContributorRow
for _, row in ipairs(uiNamespace.EngineBridge.Snapshot({ bountyView = "all", bountyLimit = 25 }).bounties) do
    if row.id == bounty.id then bountyContributorRow = row end
end
check("Bounties bridge supports target search, history filtering, and stable pages",
    bountyPageSnapshot.bountyPage.total == 2 and bountyPageSnapshot.bountyPage.offset == 1
        and #bountyPageSnapshot.bounties == 1 and not bountyPageSnapshot.bountyPage.hasMore
        and bountyHistorySnapshot.bountyPage.total == 1 and bountyHistorySnapshot.bounties[1].status == "claim_reported"
        and malformedBountyQuery.query == "" and malformedBountyQuery.status == nil)
check("bounty snapshots expose capped member-reported contribution balances",
    bountyContributorRow and bountyContributorRow.totalPledgedCopper == 5000
        and #bountyContributorRow.contributors == 1
        and bountyContributorRow.contributors[1].member == "Ash Ember"
        and bountyContributorRow.contributors[1].copper == 5000
        and bountyContributorRow.contributors[1].evidence == "member-pledged")
check("one World kill record cannot be claimed against two bounties", not KWCNext.Bounties.Claim(duplicateBounty.id, bountyKill.id))
local payoutClaim = bounty.claims[bounty.claimId]
local tooMuch = KWCNext.Bounties.ReportPayout(bounty.id, payoutClaim.id, 65001)
local reportedPayout = presented.Act("payout-bounty", bounty.id .. "|" .. payoutClaim.id .. "|65000")
local duplicatePayout = KWCNext.Bounties.ReportPayout(bounty.id, payoutClaim.id, 65000)
local receipt = presented.Act("receipt-bounty", bounty.id .. "|" .. payoutClaim.id)
check("payout ledger caps amounts, blocks duplicate payment records and labels receipt as reported", not tooMuch
    and reportedPayout and not duplicatePayout and receipt
    and bounty.payouts[payoutClaim.id].status == "RECIPIENT_REPORTED_RECEIVED"
    and bounty.payouts[payoutClaim.id].receiptVerified == false)
bridgeDispute = presented.Act("dispute-bounty", bounty.id .. "|" .. payoutClaim.id)
check("validated Presenter action reaches dispute tracking without verifying payment", bridgeDispute
    and bounty.payouts[payoutClaim.id].status == "DISPUTED"
    and bounty.payouts[payoutClaim.id].receiptVerified == false)
local bountyPresented
for _, item in ipairs(presented.Snapshot().bounties) do if item.id == bounty.id then bountyPresented = item end end
check("bounty snapshot reaches the presenter with exact money formatting", bountyPresented
    and bountyPresented.target == "Warden" and bountyPresented.reward == "6g 00s 00c")

local bountyScope = "teldrassil%7Ciron%20wolves"
local peerBountyAt = tostring(KWCNext.Native.EpochTime())
local peerOpen = "N1|BOUNTY_UPDATE|" .. bountyScope .. "|peer-bounty-open-1|1796760000|action=open&created=" .. peerBountyAt
    .. "&expires=" .. tostring(tonumber(peerBountyAt) + 3600) .. "&id=peer-bounty-1&owner=Grom%20Warcry&realm=Teldrassil&reward=50000&target=Scout"
local peerPledge = "N1|BOUNTY_UPDATE|" .. bountyScope .. "|peer-bounty-pledge-1|1796760000|action=pledge&amount=15000&at=" .. peerBountyAt .. "&id=peer-bounty-1&member=Grom%20Warcry"
local peerClaim = "N1|BOUNTY_UPDATE|" .. bountyScope .. "|peer-bounty-claim-1|1796760000|action=claim&at=" .. peerBountyAt .. "&claim=peer-claim-1&id=peer-bounty-1&kill=peer-kill-1"
check("guild bounty open, pledge and claim converge as member-reported records", KWCNext.Transport.Receive("KWCNEXT", peerOpen, "GUILD", "Grom Warcry")
    and KWCNext.Transport.Receive("KWCNEXT", peerPledge, "GUILD", "Grom Warcry")
    and KWCNext.Transport.Receive("KWCNEXT", peerClaim, "GUILD", "Grom Warcry")
    and KWCNext.Storage.FindBounty("peer-bounty-1").claims["peer-claim-1"].evidence == "guild-reported")
local peerPayout = "N1|BOUNTY_UPDATE|" .. bountyScope .. "|peer-bounty-payout-1|1796760000|action=payout&amount=65000&at=" .. peerBountyAt .. "&claim=peer-claim-1&id=peer-bounty-1"
check("bounty owner payout sync remains explicitly unverified", KWCNext.Transport.Receive("KWCNEXT", peerPayout, "GUILD", "Grom Warcry")
    and KWCNext.Storage.FindBounty("peer-bounty-1").payouts["peer-claim-1"].status == "REPORTED_PAID"
    and not KWCNext.Storage.FindBounty("peer-bounty-1").payouts["peer-claim-1"].receiptVerified)
local rankWeek = tostring(KWCNext.Rankings.WeekKey(KWCNext.Native.EpochTime()))
local rankAt = tostring(KWCNext.Native.EpochTime())
local peerRankKill = "N1|WORLD_HK|" .. bountyScope .. "|peer-rank-event-1|1796760000|at=" .. rankAt
    .. "&faction=Horde&id=peer-kill-2&member=Grom%20Warcry"
local firstPeerRank = KWCNext.Transport.Receive("KWCNEXT", peerRankKill, "GUILD", "Grom Warcry")
local gromCount = 0
for _, row in ipairs(KWCNext.Rankings.Leaderboard("lifetime", 10)) do if row.member == "Grom Warcry" then gromCount = row.hk end end
local replayPeerRank = KWCNext.Transport.Receive("KWCNEXT", peerRankKill:gsub("peer%-rank%-event%-1", "peer-rank-event-2"), "GUILD", "Grom Warcry")
local afterReplayRows = KWCNext.Rankings.Leaderboard("lifetime", 10)
local afterReplay = 0
for _, row in ipairs(afterReplayRows) do if row.member == "Grom Warcry" then afterReplay = row.hk end end
check("guild World HK events are sender-bound and deduplicated across packet sessions", firstPeerRank and replayPeerRank
    and gromCount == 1 and afterReplay == 1)
local peerRankSnapshot = "N1|WORLD_RANK_SNAPSHOT|" .. bountyScope .. "|peer-rank-snapshot-1|1796760000|alltime=14&bghk=4&faction=Horde&highwater=99&lifetime=10&member=Grom%20Warcry&updated="
    .. rankAt .. "&week=" .. rankWeek .. "&weekly=4"
local peerRankSnapReceived = KWCNext.Transport.Receive("KWCNEXT", peerRankSnapshot, "GUILD", "Grom Warcry")
check("peer rank snapshots merge monotonically under their own identity", peerRankSnapReceived
    and KWCNext.Rankings.Leaderboard("lifetime", 10)[1].member == "Grom Warcry"
    and KWCNext.Rankings.Leaderboard("lifetime", 10)[1].hk == 10
    and KWCNext.Rankings.Leaderboard("lifetime", 10)[1].prestigeTier == "R14"
    and KWCNext.Rankings.Leaderboard("alltime", 10)[1].hk == 14
    and KWCNext.Rankings.Leaderboard("battleground", 10)[1].hk == 4)
local spoofRank = peerRankSnapshot:gsub("peer%-rank%-snapshot%-1", "peer-rank-snapshot-spoof"):gsub("Grom%%20Warcry", "Ash%%20Ember")
local ownLifetimeBeforeSpoof = KWCNext.Storage.GetGuildWorldRanks()["ash ember"].lifetime
local spoofTransportAccepted = KWCNext.Transport.Receive("KWCNEXT", spoofRank, "GUILD", "Grom Warcry")
check("peer rank snapshot cannot assign totals to another guild member", spoofTransportAccepted
    and spoofRank:find("member=Ash%20Ember", 1, true)
    and KWCNext.Storage.GetGuildWorldRanks()["ash ember"].lifetime == ownLifetimeBeforeSpoof)
check("personal rank keeps KWC weekly/lifetime totals separate from native honor rank", presented.Snapshot().rank.available
    and presented.Snapshot().rank.honorRank == 6 and presented.Snapshot().rank.lifetime.hk >= 1
    and presented.Snapshot().rank.prestige.lifetimeTier == "R13"
    and presented.Snapshot().rank.nativeHonorBanner.faction == "Horde"
    and presented.Snapshot().rank.nativeHonorBanner.rank == 6)
local ashStats = KWCNext.Storage.GetGuildWorldRanks()["ash ember"]
KWCNext.Storage.MergeGuildWorldRank("Zug Zog", "Horde", ashStats.lifetime, tonumber(rankWeek),
    ashStats.weekly[rankWeek] or 0, 100, tonumber(rankAt))
local tiedRows = KWCNext.Rankings.Leaderboard("lifetime", 20)
local ashPosition, zugPosition
for _, row in ipairs(tiedRows) do
    if row.member == "Ash Ember" then ashPosition = row.position end
    if row.member == "Zug Zog" then zugPosition = row.position end
end
check("equal World HK totals use deterministic alphabetical tie order", ashPosition and zugPosition and ashPosition < zugPosition)
local rankPage, rankTotal = KWCNext.Rankings.Leaderboard("lifetime", 1, nil, 1)
local rankBridgePage = uiNamespace.EngineBridge.Snapshot({ rankPeriod = "lifetime", rankLimit = 1, rankOffset = 1.5 }).rankings
check("Ranks bridge exposes deterministic paged standings with absolute positions",
    rankTotal == #tiedRows and rankPage[1] and rankPage[1].position == 2
        and rankBridgePage.total == rankTotal and rankBridgePage.rows[1].position == 2)
local bountyRequest = "N1|STATE_REQUEST|" .. bountyScope .. "|peer-bounty-sync-request|1796760000|request=active-bounties"
KWCNext.Transport.Receive("KWCNEXT", bountyRequest, "GUILD", "Grom Warcry")
for i = 1, 40 do now = now + 1; frames[2].scripts.OnUpdate(frames[2], 1) end
local bountySnapshotPacket
for i = #sent, 1, -1 do
    if sent[i].message:find("action=syncopen", 1, true) then bountySnapshotPacket = sent[i].message; break end
end
check("active bounty recovery snapshots retain the original owner identity", bountySnapshotPacket
    and bountySnapshotPacket:find("owner=Ash%20Ember", 1, true) ~= nil)

local unauthorized = KWCNext.Storage.SetOfficerRankMax(2)
check("non-leader cannot change the guild's officer mapping", not unauthorized
    and KWCNext.Storage.GetGuildData(false).permissions.officerRankMax == 1)
localRank = 0
fire("GUILD_ROSTER_UPDATE")
KWCNext.Native.RefreshIdentity()
local configured = KWCNext.Storage.SetOfficerRankMax(2)
check("verified guild leader can configure and sync officer mapping", configured
    and KWCNext.Storage.GetGuildData(false).permissions.officerRankMax == 2)
local scope = "teldrassil%7Ciron%20wolves"
local memberPolicy = "N1|GUILD_POLICY|" .. scope .. "|member-policy-1|1796760000|officerRankMax=0"
local leaderPolicy = "N1|GUILD_POLICY|" .. scope .. "|leader-policy-1|1796760000|officerRankMax=0"
KWCNext.Transport.Receive("KWCNEXT", memberPolicy, "GUILD", "Grom Warcry")
check("guild member cannot override leader policy", KWCNext.Storage.GetGuildData(false).permissions.officerRankMax == 2)
KWCNext.Transport.Receive("KWCNEXT", leaderPolicy, "GUILD", "Ash Ember")
check("verified guild leader policy converges by guild", KWCNext.Storage.GetGuildData(false).permissions.officerRankMax == 0)
local remoteDNCAt = KWCNext.Native.EpochTime()
local unauthorizedDNC = "N1|RECRUITMENT_UPDATE|" .. scope .. "|peer-recruitment-noofficer-1|1796760000|action=dnc-add&at="
    .. remoteDNCAt .. "&member=Ash%20Ember&target=Restricted%20Candidate"
localRank = 2
fire("GUILD_ROSTER_UPDATE")
local unauthorizedDNCReceived = KWCNext.Transport.Receive("KWCNEXT", unauthorizedDNC, "GUILD", "Ash Ember")
check("ordinary guild member cannot edit recruitment DNC", unauthorizedDNCReceived
    and KWCNext.Recruitment.CanContact("Restricted Candidate"))
localRank = 0
fire("GUILD_ROSTER_UPDATE")
local unauthorizedCTAAt = KWCNext.Native.EpochTime()
local unauthorizedCTA = "N1|CTA_UPDATE|" .. scope .. "|peer-cta-unauthorized-1|1796760000|action=open&at=" .. unauthorizedCTAAt
    .. "&ends=" .. tostring(unauthorizedCTAAt + 3600) .. "&id=peer-cta-unauthorized&owner=Grom%20Warcry&start="
    .. tostring(unauthorizedCTAAt + 900) .. "&status=SCHEDULED&title=Unauthorized&zone=Ashenvale"
KWCNext.Transport.Receive("KWCNEXT", unauthorizedCTA, "GUILD", "Grom Warcry")
check("ordinary guild member cannot schedule a Call to Arms", KWCNext.Operations.Find("peer-cta-unauthorized") == nil)
KWCNext.Storage.SetOfficerRankMax(2)
local authorizedDNC = unauthorizedDNC:gsub("peer%-recruitment%-noofficer%-1", "peer-recruitment-officer-1"):gsub("Ash%%20Ember", "Grom%%20Warcry")
    :gsub("member=Ash%%20Ember", "member=Grom%%20Warcry")
KWCNext.Transport.Receive("KWCNEXT", authorizedDNC, "GUILD", "Grom Warcry")
local authorizedDNCOk = KWCNext.Recruitment.CanContact("Restricted Candidate")
check("configured guild officer can sync a permanent DNC entry", not authorizedDNCOk)
now = now + 20
local sentBeforeRecruitmentRecovery = #sent
local recruitmentRecoveryRequest = "N1|STATE_REQUEST|" .. scope .. "|peer-recruitment-page-1|1796760000|request=active-recruitment"
KWCNext.Transport.Receive("KWCNEXT", recruitmentRecoveryRequest, "GUILD", "Grom Warcry")
for i = 1, 12 do now = now + 1; frames[2].scripts.OnUpdate(frames[2], 1) end
local dncSyncCount, contactSyncCount, recruitmentMoreMarker = 0, 0, nil
for i = sentBeforeRecruitmentRecovery + 1, #sent do
    local message = sent[i].message
    if message:find("|RECRUITMENT_UPDATE|", 1, true) then
        if message:find("action=sync%-dnc%-", 1) then dncSyncCount = dncSyncCount + 1 end
        if message:find("action=sync%-contact", 1) then contactSyncCount = contactSyncCount + 1 end
        if message:find("action=syncdone%-more", 1) then recruitmentMoreMarker = message end
    end
end
check("recruitment recovery preserves its legacy first page and reports continuation", dncSyncCount == 4
    and contactSyncCount == 4 and recruitmentMoreMarker
    and recruitmentMoreMarker:find("member=active%-recruitment", 1))
local sentBeforeRecruitmentPage2 = #sent
local recruitmentPageRequest = "N1|STATE_REQUEST|" .. scope .. "|peer-recruitment-page-2|1796760000|request=active-recruitment:4:4"
KWCNext.Transport.Receive("KWCNEXT", recruitmentPageRequest, "GUILD", "Grom Warcry")
for i = 1, 12 do now = now + 1; frames[2].scripts.OnUpdate(frames[2], 1) end
local dncPage2Count, contactPage2Count, recruitmentEndMarker = 0, 0, nil
for i = sentBeforeRecruitmentPage2 + 1, #sent do
    local message = sent[i].message
    if message:find("|RECRUITMENT_UPDATE|", 1, true) then
        if message:find("action=sync%-dnc%-", 1) then dncPage2Count = dncPage2Count + 1 end
        if message:find("action=sync%-contact", 1) then contactPage2Count = contactPage2Count + 1 end
        if message:find("action=syncdone%-end", 1) then recruitmentEndMarker = message end
    end
end
check("recruitment recovery sends the remaining records and an end marker", dncPage2Count >= 1
    and contactPage2Count >= 1 and recruitmentEndMarker)
now = now + 31
KWCNext.Recruitment.RequestSync()
for i = 1, 2 do now = now + 1; frames[2].scripts.OnUpdate(frames[2], 1) end
local sentBeforeRecruitmentMarker = #sent
KWCNext.Emit("PACKET", "RECRUITMENT_UPDATE", "Grom Warcry", { action = "syncdone-more",
    target = "both", member = "active-recruitment", at = "4:4" })
local recruitmentRequesterAdvanced = false
for i = sentBeforeRecruitmentMarker + 1, #sent do
    if sent[i].message:find("request=active%-recruitment%%3A4%%3A4", 1) then recruitmentRequesterAdvanced = true end
end
check("recruitment requester automatically advances after a trusted page marker", recruitmentRequesterAdvanced)
local remoteCTANow = KWCNext.Native.EpochTime()
local remoteCTA = "N1|CTA_UPDATE|" .. scope .. "|peer-cta-open-1|1796760000|action=open&at=" .. remoteCTANow
    .. "&ends=" .. tostring(remoteCTANow + 3600) .. "&id=peer-cta-1&owner=Grom%20Warcry&start="
    .. tostring(remoteCTANow + 900) .. "&status=SCHEDULED&title=Ashenvale%20Defense&zone=Ashenvale"
check("guild receives a scheduled CTA only from its configured officer", KWCNext.Transport.Receive(
    "KWCNEXT", remoteCTA, "GUILD", "Grom Warcry")
    and KWCNext.Operations.Find("peer-cta-1").owner == "Grom Warcry")
local remotePatrol = "N1|CTA_UPDATE|" .. scope .. "|peer-patrol-open-1|1796760000|action=open-patrol&at=" .. remoteCTANow
    .. "&ends=" .. tostring(remoteCTANow + 3600) .. "&id=peer-patrol-1&owner=Grom%20Warcry&start="
    .. tostring(remoteCTANow + 900) .. "&title=Northwatch&zone=Ashenvale"
check("guild receives typed patrol operations without extending packet fields", KWCNext.Transport.Receive(
    "KWCNEXT", remotePatrol, "GUILD", "Grom Warcry")
    and KWCNext.Operations.Find("peer-patrol-1").kind == "PATROL")
for index = 1, 5 do
    KWCNext.Storage.PutOperation({ id = "recovery-ops-" .. string.format("%02d", index), kind = "CTA",
        title = "Recovery " .. index, zone = "Ashenvale", owner = "Grom Warcry", createdAt = remoteCTANow,
        startAt = remoteCTANow + 5000, endsAt = remoteCTANow + 9000, status = "SCHEDULED", responses = {} })
end
local recoveryRows = {}
for _, item in ipairs(KWCNext.Operations.List()) do
    if item.status == "SCHEDULED" or item.status == "ACTIVE" then recoveryRows[#recoveryRows + 1] = item end
end
table.sort(recoveryRows, function(a, b)
    if a.startAt ~= b.startAt then return a.startAt < b.startAt end
    return a.id < b.id
end)
local firstRecoveryExpected = recoveryRows[1]
local fifthRecoveryExpected = recoveryRows[5]
local sentBeforeRecovery = #sent
local operationSyncRequest = "N1|STATE_REQUEST|" .. scope .. "|peer-cta-sync-1|1796760000|request=active-operations"
KWCNext.Transport.Receive("KWCNEXT", operationSyncRequest, "GUILD", "Grom Warcry")
for i = 1, 8 do now = now + 1; frames[2].scripts.OnUpdate(frames[2], 1) end
local firstPageCount, firstMarker = 0, nil
for i = sentBeforeRecovery + 1, #sent do
    local message = sent[i].message
    if message:find("|CTA_UPDATE|", 1, true) and message:find("action=syncopen", 1, true) then firstPageCount = firstPageCount + 1 end
    if message:find("|CTA_UPDATE|", 1, true) and message:find("action=syncdone", 1, true) then firstMarker = message end
end
check("CTA recovery sends a bounded first page and a cursor marker", firstPageCount == 4 and firstMarker
    and firstMarker:find("status=MORE", 1, true) and firstMarker:find("member=0", 1, true)
    and firstRecoveryExpected ~= nil and fifthRecoveryExpected ~= nil)
local laterRecoveryRequest = "N1|STATE_REQUEST|" .. scope .. "|peer-cta-sync-2|1796760000|request=active-operations:"
    .. tostring(recoveryRows[4].startAt) .. ":" .. recoveryRows[4].id
local sentBeforeNextRecovery = #sent
KWCNext.Transport.Receive("KWCNEXT", laterRecoveryRequest, "GUILD", "Grom Warcry")
for i = 1, 8 do now = now + 1; frames[2].scripts.OnUpdate(frames[2], 1) end
local fifthOperationRecovered = false
for i = sentBeforeNextRecovery + 1, #sent do
    local message = sent[i].message
    if message:find("|CTA_UPDATE|", 1, true) and message:find("action=syncopen", 1, true)
        and message:find("id=" .. fifthRecoveryExpected.id, 1, true) then fifthOperationRecovered = true end
end
check("CTA recovery cursor advances beyond the initial four-record limit", fifthOperationRecovered)
KWCNext.Operations.RequestSync()
for i = 1, 2 do now = now + 1; frames[2].scripts.OnUpdate(frames[2], 1) end
local sentBeforeRecoveryMarker = #sent
KWCNext.Emit("PACKET", "CTA_UPDATE", "Grom Warcry", { action = "syncdone", member = "0",
    id = recoveryRows[4].id, at = tostring(recoveryRows[4].startAt), status = "MORE" })
local requesterAdvancedRecovery = false
for i = sentBeforeRecoveryMarker + 1, #sent do
    local expectedRequest = "request=active-operations%3A" .. tostring(recoveryRows[4].startAt)
        .. "%3A" .. recoveryRows[4].id
    if sent[i].message:find(expectedRequest, 1, true) then
        requesterAdvancedRecovery = true
    end
end
check("CTA recovery requester automatically asks for the next cursor page", requesterAdvancedRecovery)
local leaderRemovedDNC = KWCNext.Recruitment.RemoveDNC("Restricted Candidate")
local afterDNCRemoval = KWCNext.Recruitment.CanContact("Restricted Candidate")
check("guild leader can remove a permanent DNC using a retained tombstone", leaderRemovedDNC and afterDNCRemoval
    and #KWCNext.Recruitment.ListDNC(false) == 6)

local function integrationRegressions()
    local token = {}
    issecretvalue = function(value) return value == token end
    local originalUnitClass = UnitClass
    UnitClass = function() return token, "WARRIOR" end
    local protectedIdentity = KWCNext.Native.Identity()
    check("protected native return does not shift later result positions", protectedIdentity.class == "WARRIOR")
    check("restricted honor and addon arguments are rejected", KWCNext.Combat.OnHonorMessage(token) == nil
        and not KWCNext.Transport.Receive(token, "none", "GUILD", "Grom Warcry")
        and not KWCNext.Transport.Receive("KWCNEXT", token, "GUILD", "Grom Warcry"))
    UnitClass, issecretvalue = originalUnitClass, nil

    local operation = KWCNext.Operations.Find("recovery-ops-01")
    local responseAt = KWCNext.Native.EpochTime()
    local response = { action = "syncresponse", id = operation.id, member = "Grom Warcry",
        response = "JOINED", at = tostring(responseAt) }
    KWCNext.Emit("PACKET", "CTA_UPDATE", "Grom Warcry", response)
    check("unsolicited CTA response recovery is ignored", operation.responses["grom warcry"] == nil)
    local recoverySent = presented.Act("recover-operation-responses", operation.id)
    KWCNext.Emit("PACKET", "CTA_UPDATE", "Ash Ember", response)
    check("CTA recovery requires the actual member sender", recoverySent and operation.responses["grom warcry"] == nil)
    KWCNext.Emit("PACKET", "CTA_UPDATE", "Grom Warcry", response)
    KWCNext.Emit("PACKET", "CTA_UPDATE", "Grom Warcry", { action = "response", id = operation.id, member = "Grom Warcry",
        response = "DECLINED", at = tostring(responseAt - 1) })
    check("recovered CTA response resists an older ordinary response",
        operation.responses["grom warcry"] and operation.responses["grom warcry"].status == "JOINED")
    now = now + 1
    local ownResponse = KWCNext.Operations.Respond(operation.id, "MAYBE")
    local beforeReply = #sent
    KWCNext.Emit("PACKET", "STATE_REQUEST", "Grom Warcry", { request = "operation-response:" .. operation.id })
    for i = 1, 5 do now = now + 1; frames[2].scripts.OnUpdate(frames[2], 1) end
    local ownSeen, foreignSeen = false, false
    for i = beforeReply + 1, #sent do
        local message = sent[i].message
        if message:find("action=syncresponse", 1, true) then
            ownSeen = ownSeen or message:find("member=Ash%20Ember", 1, true)
            foreignSeen = foreignSeen or message:find("member=Grom%20Warcry", 1, true)
        end
    end
    check("CTA recovery sends only the replying character's own report", ownResponse and ownSeen and not foreignSeen)

    local endedAt = KWCNext.Native.EpochTime() - 1
    local expiredOperation = { id = "expired-active-operation", title = "Ended rally", zone = "Ashenvale",
        owner = "Ash Ember", createdAt = endedAt - 3600, startAt = endedAt - 1800, endsAt = endedAt,
        startedAt = endedAt - 1700, status = "ACTIVE", responses = {} }
    KWCNext.Storage.PutOperation(expiredOperation)
    KWCNext.Emit("PACKET", "CTA_UPDATE", "Ash Ember", { action = "complete", id = expiredOperation.id,
        at = tostring(endedAt), result = "COMPLETED", summary = "At-end delayed packet" })
    local lateClosureRejected = expiredOperation.status == "ACTIVE" and expiredOperation.result == nil
    local expirationFound = false
    for _, item in ipairs(KWCNext.Operations.List()) do
        if item.id == expiredOperation.id and item.status == "EXPIRED" then expirationFound = true end
    end
    local localLateClosure = KWCNext.Operations.Complete(expiredOperation.id, "COMPLETED", "Late report")
    check("expired active CTA rejects late closure and expires without an outcome",
        lateClosureRejected and expirationFound and not localLateClosure and expiredOperation.result == nil
            and expiredOperation.outcomeEvidence == nil)

    local withdrawn = KWCNext.Bounties.Create("Replay Rival", 1000, 3600)
    local pledgeAt = KWCNext.Native.EpochTime()
    KWCNext.Emit("PACKET", "BOUNTY_UPDATE", "Grom Warcry", { action = "pledge", id = withdrawn.id,
        member = "Grom Warcry", at = tostring(pledgeAt), amount = "500" })
    now = now + 1
    KWCNext.Emit("PACKET", "BOUNTY_UPDATE", "Grom Warcry", { action = "pledge", id = withdrawn.id,
        member = "Grom Warcry", at = tostring(pledgeAt + 1), amount = "0" })
    KWCNext.Emit("PACKET", "BOUNTY_UPDATE", "Ash Ember", { action = "syncpledge", id = withdrawn.id,
        member = "Grom Warcry", at = tostring(pledgeAt), amount = "500" })
    check("persisted withdrawal wins over old officer pledge recovery",
        not withdrawn.pledges["grom warcry"] and withdrawn.pledgeRevisions["grom warcry"] == pledgeAt + 1)

    for i = 1, 6 do
        assert(KWCNext.Storage.PutBounty({ id = "zz-paged-" .. i, target = "Paging Rival",
            owner = "Ash Ember", status = "ACTIVE", rewardCopper = 100,
            createdAt = pledgeAt, expiresAt = pledgeAt + 3600, pledges = {} }))
    end
    local beforeBounty = #sent
    KWCNext.Emit("PACKET", "STATE_REQUEST", "Grom Warcry",
        { request = "active-bounties:zz-paged-4" })
    for i = 1, 6 do now = now + 1; frames[2].scripts.OnUpdate(frames[2], 1) end
    local laterRows, done = 0, false
    for i = beforeBounty + 1, #sent do
        local message = sent[i].message
        if message:find("action=syncopen", 1, true) and message:find("id=zz-paged-", 1, true) then
            laterRows = laterRows + 1
        end
        if message:find("action=syncdone", 1, true) and message:find("state=DONE", 1, true) then
            done = true
        end
    end
    check("authorized bounty recovery can request later bounded pages", laterRows == 2 and done)

    local beforeAllied = #sent
    local approved = presented.Act("allied-approve-intent", "River Guard|calls|3600")
    local allied = presented.Snapshot().allied
    check("allied officer intent is isolated and leaves cross-guild transport disabled",
        approved and allied.status == "transport-unavailable" and allied.intents[1].status == "pending-remote-approval"
        and not KWCNext.Transport.Send("ALLIED", {}) and #sent == beforeAllied)
    local revoked = presented.Act("allied-revoke-intent", "River Guard|calls")
    check("allied intent revocation persists in the existing guild partition", revoked
        and presented.Snapshot().allied.intents[1].status == "revoked"
        and KWCNext.Storage.GetGuildData(false).alliedIntents["river guard|calls"].revokedAt)

end
integrationRegressions()

local legacyHKAt = KWCNext.Native.EpochTime() - 10
local migrated = { schema = 1, profiles = {
    ["guid:Player-1-00000001"] = { identity = { name = "Ash Ember", realm = "Teldrassil" }, preferences = {},
        combat = { kills = { { id = "old-kill", opponent = "Old Rival" },
            { id = "legacy-world-hk", opponent = "Verified Rival", honorObserved = true, context = "WORLD", observedAt = legacyHKAt } }, deaths = {} }, metadata = { nextId = 9 } }
}, guilds = { ["teldrassil|iron wolves"] = { scope = "teldrassil|iron wolves", calls = {},
    deaths = { { id = "legacy-revenge-death", sender = "Grom Warcry", opponent = "Rival", context = "WORLD" } },
    permissions = { officerRankMax = 2 }, metadata = { nextCallId = 3 } } }, metadata = { nextId = 1 } }
KWCNextDB = migrated
KWCNext.state.readOnly = false
local migrationReady = KWCNext.Storage.Initialize()
check("schema-1 upgrade adds dossier stores without dropping historical combat or guild data", migrationReady
    and migrated.schema == 8 and KWCNext.Storage.GetCombatRecords("kill")[1].id == "old-kill"
    and KWCNext.Storage.GetGuildData(false).permissions.officerRankMax == 2
    and KWCNext.Storage.GetEnemyStores() ~= nil and KWCNext.Storage.GetLocalWorldRank().lifetime == 1
    and KWCNext.Storage.GetLocalWorldRank().allTimeHonor == 1
    and #KWCNext.Storage.GetGuildData(false).deaths == 1 and #KWCNext.Storage.GetWorldDeaths() == 0
    and #KWCNext.Storage.GetPeerVersions() == 0)

local futureData = { schema = 99, keep = "untouched" }
KWCNextDB = futureData
check("newer saved schema fails closed without rewriting data", not KWCNext.Storage.Initialize()
    and KWCNextDB == futureData and futureData.keep == "untouched")

print(string.format("m0_m1: %d checks, %d failures", checks, failures))
os.exit(failures == 0 and 0 or 1)
