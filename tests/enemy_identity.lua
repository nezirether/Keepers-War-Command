local H=dofile('tests/harness/wow.lua')
local w=H.World()
w:AddMember({name='Nez Dankdabs',rank=3,guid='Player-1-0000000A'})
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
for i=1,E.MAX+20 do E.Remember('Enemy'..i,'Human','WARRIOR',2) end
local n=0;for _ in pairs(db) do n=n+1 end
H.Check('cache is bounded',n<=E.MAX)
H.Check('a guildmate is never cached as an enemy',not E.Remember('Nez Dankdabs','Undead','ROGUE',2))
print('enemy_identity: done')
