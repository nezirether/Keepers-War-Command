local H=dofile('tests/harness/wow.lua')
local w=H.World()
w:AddMember({name='Nez Dankdabs',rank=3,guid='Player-1-0000000A'})
w:AddMember({name='Guild Scout',rank=3,guid='Player-1-0000000B'})
local c=w:Client('Nez Dankdabs')
w:LoadAddon(c,'KeepersWarCommand');w:Login(c);w:Advance(15)
local K=c.env.KWC
local E=K.EnemyIdentity
local info={['Player-9-0000AAAA']={'Rogue','ROGUE','Orc','Orc',3,'Skarn'}}
c.env.GetPlayerInfoByGUID=function(g) local r=info[g];if r then return unpack(r) end end
H.Check('verified GUID evidence records race, class and sex',E.RememberGUID('Player-9-0000AAAA') and E.Get('Skarn').race=='Orc' and E.Get('skarn-Realm').class=='ROGUE' and E.Get('Skarn').sex==3)
H.Check('unknown GUID and non-player GUIDs record nothing',not E.RememberGUID('Player-9-0000BBBB') and not E.RememberGUID('Creature-0-1') and E.Get('Nobody')==nil)
local db=c.env.KWCDB.enemyIdentity
H.Check('record lives at KWCDB.enemyIdentity',db and db.skarn and db.skarn.race=='Orc')
local guildBook=K.Identity.Book(false)
H.Check('enemy evidence is also persisted inside the active guild identity partition',guildBook and guildBook.enemyIntelligence.records['g:Player-9-0000AAAA']~=nil)

-- Live unit metadata uses Forever native unit APIs and tolerates partial values.
local u=c.env
u.UnitIsPlayer=function(unit) return unit=='nameplate1' end
u.UnitIsEnemy=function(_,unit) return unit=='nameplate1' end
u.UnitName=function(unit) if unit=='nameplate1' then return 'Mira','Silvermoon' end end
u.UnitGUID=function(unit) if unit=='nameplate1' then return 'Player-9-0000BBBB' end end
local nativeUnitGUID=u.UnitGUID
u.UnitIsPlayer=function(unit) return unit=='nameplate1' end
u.UnitIsEnemy=function(_,unit) return unit=='nameplate1' end
u.UnitName=function(unit) if unit=='nameplate1' then return 'Mira','Silvermoon' end end
u.UnitGUID=function(unit) if unit=='nameplate1' then return 'Player-9-0000BBBB' end;return nativeUnitGUID(unit) end
u.UnitRace=function() return 'Blood Elf','BloodElf' end
u.UnitClass=function() return 'Mage','MAGE' end
u.UnitSex=function() return 3 end
u.UnitLevel=function() return -1 end
u.UnitFactionGroup=function(unit) if unit=='nameplate1' then return 'Horde','Horde' end;return 'Alliance','Alliance' end
u.UnitPVPRank=function() return 9 end
local sends={};K.Net.Send=function(prefix,msg,channel) sends[#sends+1]={prefix=prefix,msg=msg,channel=channel};return true end
w:Advance(3) -- allow the global guild sync throttle to elapse after the earlier GUID capture
H.Check('native target metadata resolves partial-safe race class faction rank and GUID',E.RememberUnit('nameplate1') and E.Get('Mira-Silvermoon').race=='BloodElf' and E.Get('Mira').class=='MAGE' and E.Get('Mira').level==nil and E.Get('Mira').faction=='Horde' and E.GetGUID('Player-9-0000BBBB').class=='MAGE' and E.Get('Mira').rank==5)
H.Check('verified observations use the compatible guild identity prefix and bounded packet',#sends==1 and sends[1].prefix=='KWID1' and sends[1].channel=='GUILD' and sends[1].msg:match('^E2|Player%-9%-0000BBBB|Mira%-Silvermoon|'))

-- Guild peer packets are accepted only from current members and remain in this guild scope.
local peer='E2|Player-9-0000CCCC|Skarn-Realm|Undead|ROGUE|2|60|Horde|5'
E._onMessage('KWID1',peer,'GUILD','Guild Scout')
H.Check('guild-shared identity is available through GUID and name lookup',E.Get('Skarn-Realm').class=='ROGUE' and E.Get('Skarn-Realm').rank==5 and E.Get('PlayerX')==nil and guildBook.enemyIntelligence.records['g:Player-9-0000CCCC'].reporter=='Guild Scout')
E._onMessage('KWID1','E2|Player-9-0000DDDD|Forged|Orc|HUNTER|2|60|Horde|3','GUILD','Not A Member')
H.Check('nonmember enemy packets are rejected',E.Get('Forged')==nil)

K.Identity._onMessage('KWID1','E|Ancient|Orc|WARRIOR|2|5','GUILD','Guild Scout')
E.Backfill()
H.Check('previously shared enemy profiles and PvP rank migrate into persistent intelligence',E.Get('Ancient').race=='Orc' and E.Get('Ancient').rank==5)

E.Remember('Twin','Human','WARRIOR',2)
info['Player-9-0000EEEE']={'Mage','MAGE','Undead','Scourge',2,'Twin'}
E.RememberGUID('Player-9-0000EEEE')
H.Check('a same-name record without GUID is never attached to a different GUID identity',E.GetGUID('Player-9-0000EEEE').class=='MAGE' and E.Get('Twin')==nil)

-- A historical bounty with a verified name resolves its portrait through the existing identity API.
c.env.KWCDB.bounties={{id='legacy-target',status='ACTIVE',details={target='Mira'}}}
E.Backfill()
H.Check('legacy bounty target resolves verified partial identity without mutating contract fields',E.Get(c.env.KWCDB.bounties[1].details.target).class=='MAGE' and c.env.KWCDB.bounties[1].details.enemyIdentity==nil)
info['Player-9-0000BBBB']={'Mage','MAGE','Blood Elf','BloodElf',3,'Mira Renamed','Silvermoon'}
E.RememberGUID('Player-9-0000BBBB')
H.Check('GUID is canonical across a verified enemy rename while old bounty aliases still resolve',E.GetGUID('Player-9-0000BBBB').name=='Mira Renamed-Silvermoon' and E.Get('Mira').class=='MAGE')

-- The opt-in recommendation must not silently change the current broad sync default.
H.Check('automatic synchronization remains backward-compatible pending owner approval',E.SyncScope()=='all' and E.RECOMMENDED_SYNC_SCOPE=='bounty-watch')
H.Check('bounty-watch scope matches exact or GUID-verified identities only',E.SetSyncScope('bounty-watch') and not E.ShouldShare('Twin-Realm') and E.ShouldShare('Mira Renamed-Silvermoon'))
info['Player-9-0000FFFF']={'Warrior','WARRIOR','Human','Human',2,'Unwatched'}
w:Advance(3)
local beforeUnwatched=#sends
E.RememberGUID('Player-9-0000FFFF')
H.Check('bounty-watch scope retains local observations without broadcasting unrelated enemies',E.Get('Unwatched').guid=='Player-9-0000FFFF' and #sends==beforeUnwatched)
info['Player-9-0000FFFE']={'Mage','MAGE','Orc','Orc',3,'Watched'}
K.PersonalPvP.SetWatched('Watched',true);w:Advance(3)
E.RememberGUID('Player-9-0000FFFE')
H.Check('bounty-watch scope broadcasts a watched identity',#sends==beforeUnwatched+1 and sends[#sends].msg:find('Player%-9%-0000FFFE'))
E.SetSyncScope('all')

local contract={id='guid-target',status='ACTIVE',details={target='Old Name'},enemyGUID='Player-9-0000BBBB'}
local contractFields=contract.details.target
local resolved=E.BountyIdentity(contract)
H.Check('bounty identity resolves and persists a verified direct GUID link without contract mutation',resolved and resolved.guid=='Player-9-0000BBBB' and guildBook.enemyIntelligence.bountyLinks['guid-target'].guid=='Player-9-0000BBBB' and contract.details.target==contractFields and contract.details.enemyIdentity==nil)
local oldKills={{victim='Mira',victimGUID='Creature-invalid',enemyGUID='Player-9-0000BBBB'},{victim='No Evidence'}}
local oldDeaths={{killer='Unidentified attacker',killerGUID='Creature-invalid',evidence={guid='Player-9-0000BBBB'}},{killer='Unknown'}}
c.env.KWCDB.worldPvPKills=oldKills;c.env.KWCDB.worldPvPDeaths=oldDeaths
E.Backfill()
H.Check('historical bounty backfill uses a verified GUID contract field',guildBook.enemyIntelligence.bountyLinks['guid-target'].guid=='Player-9-0000BBBB')
H.Check('history backfill repairs invalid optional GUID fields only from verified evidence',oldKills[1].victimGUID=='Player-9-0000BBBB' and oldDeaths[1].killerGUID=='Player-9-0000BBBB' and oldKills[2].victimGUID==nil and oldDeaths[2].killerGUID==nil)

local saved=w:Saved(c,{'KWCDB'});w:Drop(c)
local reload=w:Client('Nez Dankdabs',{saved=saved});w:LoadAddon(reload,'KeepersWarCommand');w:Login(reload);w:Advance(8)
H.Check('shared enemy records survive reload in the same guild partition',reload.env.KWC.EnemyIdentity.Get('Mira-Silvermoon').class=='MAGE' and reload.env.KWC.EnemyIdentity.Get('Skarn-Realm').race=='Undead')

local K=reload.env.KWC;local E=K.EnemyIdentity;local db=reload.env.KWCDB.enemyIdentity
for i=1,E.MAX+20 do E.Remember('Enemy'..i,'Human','WARRIOR',2) end
local n=0;for _ in pairs(db) do n=n+1 end
local guildRecords=K.Identity.Book(false).enemyIntelligence.records;local gn=0;for _ in pairs(guildRecords) do gn=gn+1 end
H.Check('personal and guild caches stay bounded',n<=E.MAX and gn<=E.MAX)
H.Check('a guildmate is never cached as an enemy',not E.Remember('Nez Dankdabs','Undead','ROGUE',2))
print('enemy_identity: done')
