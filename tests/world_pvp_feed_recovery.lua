-- Offline recovery for World PvP feeds uses the existing officer-attested sync path.
local H=dofile('tests/harness/wow.lua')
local w=H.World({now=1795000000,guildName='Keepers of Trogdor'})
w:AddMember({name='Ash Ember',rank=1,guid='Player-1-0000000A'})
w:AddMember({name='Grom Warcry',rank=3,guid='Player-1-0000000B'})
local function boot(name,seed)
 local c=w:Client(name);w:LoadAddon(c,'KeepersWarCommand');if seed then seed(c) end
 -- This suite explicitly drives both recovery requests. Keep scheduled login
 -- reconciliation from resetting Sync.Request's shared 30-second cooldown.
 c.env.KWCDB.settings=c.env.KWCDB.settings or {};c.env.KWCDB.settings.autoGuildSync=false
 w:Login(c);return c
end
local epoch=w.now-90
local killID='Player-1-0000000B:'..tostring(w.now-100)..'-0:1'
local deathID='Player-1-0000000B:'..tostring(w.now-100)..'-0:2'
local officer,returning=boot('Ash Ember',function(c)
 c.env.KWCDB.worldPvPKills={
  {killer='Grom Warcry',victim='Aurelius',count=1,zone='Hillsbrad Foothills',at='2026-12-07 12:00',epoch=epoch,syncID=killID,method='Honor',victimGUID='Player-9-0000000C'},
  {killer='Grom Warcry',victim='Legacy Foe',count=1,zone='Durotar',at='2026-12-07 11:00',epoch=epoch-60,method='Legacy report'},
  {killer='Grom Warcry',victim='Forged Author Foe',count=1,zone='Durotar',at='2026-12-07 11:01',epoch=epoch-59,syncID='Player-1-0000000A:'..tostring(w.now-101)..'-0:1'},
 }
 c.env.KWCDB.worldPvPDeaths={{victim='Grom Warcry',killer='Killed by: Aurelius',zone='Ashenvale',at='2026-12-07 12:01',epoch=epoch+1,syncID=deathID,method='Death recap: confirmed',map='Eastern Kingdoms',x=0.4,y=0.5,evidence={private=true},killerGUID='Player-9-0000000C'}}
end),boot('Grom Warcry')
w:Advance(4)
-- Grom misses the event; the officer retains its guild-scoped history.
returning.offline=true;w:Advance(1)
local officerDeath=officer.env.KWCDB.worldPvPDeaths[1]
-- Local-only map and recap fields must not enter the officer's recovery snapshot.
officerDeath.map='Eastern Kingdoms';officerDeath.x=0.4;officerDeath.y=0.5;officerDeath.evidence={private=true}
returning.offline=false
returning.env.KWCDB.worldPvPKills={};returning.env.KWCDB.worldPvPDeaths={}
returning.env.KWC.Sync.Request(true)
w:Advance(8)
local recoveredKill=returning.env.KWCDB.worldPvPKills[1]
local recoveredDeath=returning.env.KWCDB.worldPvPDeaths[1]
H.Check('offline guild member recovers officer-held World PvP rows',recoveredKill and recoveredDeath and recoveredKill.victim=='Aurelius' and recoveredDeath.killer=='Killed by: Aurelius' and recoveredDeath.victim=='Grom Warcry')
H.Check('recovery preserves event identity and order timestamps',recoveredKill and recoveredKill.syncID==killID and recoveredKill.epoch==epoch and recoveredDeath and recoveredDeath.syncID==deathID and recoveredDeath.epoch==epoch+1)
H.Check('unattributed legacy and reporter-mismatched rows are not replayed',#returning.env.KWCDB.worldPvPKills==1 and returning.env.KWCDB.worldPvPKills[1].victim~='Legacy Foe' and returning.env.KWCDB.worldPvPKills[1].victim~='Forged Author Foe')
H.Check('recovery does not transmit local death coordinates or recap evidence',recoveredDeath and recoveredDeath.map==nil and recoveredDeath.x==nil and recoveredDeath.y==nil and recoveredDeath.evidence==nil)
H.Check('recovered rows are scoped to the active guild partition',returning.env.KWCDB.guildPartitionBound=='4242' and #returning.env.KWCDB.worldPvPKills==1 and #returning.env.KWCDB.worldPvPDeaths==1)
-- A later recovery request replays the same rows and must be idempotent.
w:Advance(31) -- strictly past the manual request cooldown; automatic sync is disabled above.
local lastRequest=returning.env.KWC.Sync.Health().lastRequest
H.Check('replay fixture waits beyond the sync cooldown',lastRequest and w.now-lastRequest>=30,tostring(w.now)..'/'..tostring(lastRequest))
local askedAgain=returning.env.KWC.Sync.Request(true);w:Advance(8)
H.Check('replayed recovery rows are deduplicated by stable event ID',askedAgain and #returning.env.KWCDB.worldPvPKills==1 and #returning.env.KWCDB.worldPvPDeaths==1,
 'requested='..tostring(askedAgain)..' kills='..#returning.env.KWCDB.worldPvPKills..' deaths='..#returning.env.KWCDB.worldPvPDeaths)
H.Check('recovery creates no Lua errors',#officer.errors==0 and #returning.errors==0,tostring(officer.errors[1] or returning.errors[1]))
local localWorld=H.World({now=1795000500,guildName='Keepers of Trogdor'})
localWorld:AddMember({name='Thorn Iron',rank=3,guid='Player-1-0000000C'})
local reporter=localWorld:Client('Thorn Iron');localWorld:LoadAddon(reporter,'KeepersWarCommand');localWorld:Login(reporter);localWorld:Advance(4)
reporter.dead=true;reporter.env.KWC.WorldPvPDeaths.Report('Killed by: Aurelius')
local localDeath=reporter.env.KWCDB.worldPvPDeaths and reporter.env.KWCDB.worldPvPDeaths[1]
H.Check('new local death reports also carry stable recovery identity',localDeath and localDeath.syncID and localDeath.epoch and localDeath.epoch>0 and #reporter.errors==0,tostring(reporter.errors[1]))
os.exit(H.Summary('world_pvp_feed_recovery') and 0 or 1)
