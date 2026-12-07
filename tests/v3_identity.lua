-- Local player identity for the 3.0 leaderboard: supported APIs only, honest unknowns.
local H=dofile('tests/harness/wow.lua')
local w=H.World()
w:AddMember({name='Ash Ember',rank=3,guid='Player-1-0000000A'})
local c=w:Client('Ash Ember')
w:LoadAddon(c,'KeepersWarCommand');w:Login(c);w:Advance(1)
local K=c.env.KWC;local D=K.V3.Data;local e=c.env
e.UnitRace=function() return 'Blood Elf','BloodElf' end;e.UnitClass=function() return 'Rogue','ROGUE' end;e.UnitSex=function() return 3 end;e.UnitPVPRank=function() return 9 end
local id=D.LocalIdentity()
H.Check('race, class, sex and Forever rank map from native client APIs',id.race=='BloodElf' and id.class=='ROGUE' and id.sex==3 and id.rank==5)
K.Identity.CaptureLocalProfile()
local selfProfile=K.Identity.Profile('Ash Ember')
H.Check('native local identity is saved in the active guild partition',selfProfile and selfProfile.race=='BloodElf' and selfProfile.class=='ROGUE' and selfProfile.sex==3 and selfProfile.rank==5)
e.UnitPVPRank=function() return 0 end
local unranked=D.LocalIdentity()
H.Check('native rank zero is a verified unranked identity without a badge',unranked.rank==0 and K.Design.Ranks.Title(0)==K.Design.Ranks.unranked and K.Design.Ranks.BadgeTexture(0)==nil)
e.UnitRace=function() return nil end;e.UnitSex=function() return 1 end;e.UnitPVPRank=nil
id=D.LocalIdentity()
H.Check('missing or unsupported values stay nil',id.race==nil and id.sex==nil and id.rank==nil)
e.UnitRace=function() error('boom') end
H.Check('an API error is contained',pcall(D.LocalIdentity)==true)
-- Metadata is stored only for the authenticated current guild sender and is
-- exposed through the read-only roster adapter.
w:AddMember({name='Other Member',rank=4,guid='Player-1-0000000B'})
K.Identity._onMessage('KWID1','P|Tauren|WARRIOR|2|9','GUILD','Other Member')
local p=K.Identity.Profile('Other Member')
H.Check('guildmate identity metadata is received and guild scoped',p and p.race=='Tauren' and p.class=='WARRIOR' and p.sex==2 and p.rank==9)
K.Identity._onMessage('KWID1','P|Draenei|PALADIN|3|18','GUILD','Not A Member')
H.Check('unknown senders cannot write profile metadata',K.Identity.Profile('Not A Member')==nil)
K.Identity._onMessage('KWID1','E|Enemy One|Orc|HUNTER|2|10','GUILD','Other Member')
local enemy=K.Identity.EnemyProfile('Enemy One')
H.Check('observed enemy metadata is guild scoped and sourced from a member report',enemy and enemy.race=='Orc' and enemy.class=='HUNTER' and enemy.sex==2 and enemy.rank==10)
H.Check('no Lua errors',#c.errors==0,tostring(c.errors[1]))
os.exit(H.Summary('v3_identity') and 0 or 1)
