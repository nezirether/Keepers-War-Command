local H=dofile('tests/harness/wow.lua')
local w=H.World()
w:AddMember({name='Nez Dankdabs',rank=3,guid='Player-1-0000000A'})
local c=w:Client('Nez Dankdabs')
w:LoadAddon(c,'KeepersWarCommand');w:Login(c);w:Advance(10)
local K=c.env.KWC
local N=K.PersonalEnemyNotes
local E=K.EnemyIdentity
local packets={};K.Net.Send=function(...) packets[#packets+1]={...};return true end

H.Check('notes require a clean name and bounded text',not N.Set('', 'note') and not N.Set('Enemy',string.rep('x',241)))
H.Check('notes accept local exact-name records and return copies',N.Set('Known Enemy','Marked near Hillsbrad') and N.Get('known enemy').note=='Marked near Hillsbrad')
local view=N.Get('Known Enemy');view.note='mutated'
H.Check('returned notes cannot mutate SavedVariables',N.Get('Known Enemy').note=='Marked near Hillsbrad')

local enemyGUID='Player-9-0000AAAA'
c.env.GetPlayerInfoByGUID=function(g) if g==enemyGUID then return 'Rogue','ROGUE','Orc','Orc',3,'Skarn' end end
E.RememberGUID(enemyGUID,{broadcast=false})
H.Check('verified GUID records bind notes to the enemy GUID',N.Set('Skarn','Avoid; flagged',enemyGUID) and N.Get('Skarn',enemyGUID).guid==enemyGUID)
H.Check('GUID notes follow a verified rename',E.Remember('Skarn Renamed','Orc','ROGUE',3,nil,nil,enemyGUID) and N.Get('Skarn Renamed',enemyGUID).note=='Avoid; flagged')
H.Check('unverified GUID is never persisted or used to join identity',N.Set('Unverified','local note','Player-9-0000BBBB') and N.Get('Unverified','Player-9-0000BBBB').guid==nil)

local saved=w:Saved(c,{'KWCDB'})
local localGuid=c.env.UnitGUID('player')
local notesRoot=c.env.KWCDB.personalEnemyNotes
H.Check('notes are stored under this character GUID only',notesRoot.characters[localGuid]~=nil and notesRoot.characters[enemyGUID]==nil)
local guildIntelligence=K.Identity.Book(false).enemyIntelligence
local leaked=false
for _,record in pairs(guildIntelligence and guildIntelligence.records or {}) do if record.note then leaked=true end end
H.Check('notes never send network packets or enter guild intelligence',#packets==0 and not leaked and K.Identity.Book(false).personalEnemyNotes==nil)
H.Check('search returns filtered private note copies',#N.List('flagged')==1 and N.List('missing')[1]==nil)
H.Check('remove deletes only the requested note',N.Remove('Skarn',enemyGUID) and N.Get('Skarn',enemyGUID)==nil and N.Get('Known Enemy')~=nil)

w:Drop(c)
local reload=w:Client('Nez Dankdabs',{saved=saved});w:LoadAddon(reload,'KeepersWarCommand');w:Login(reload);w:Advance(5)
H.Check('notes survive reload in the same character scope',reload.env.KWC.PersonalEnemyNotes.Get('Known Enemy').note=='Marked near Hillsbrad')
reload.env.UnitGUID=function() return 'Player-1-0000000B' end
H.Check('another character cannot access private notes',reload.env.KWC.PersonalEnemyNotes.Get('Known Enemy')==nil)
H.Check('personal notes schema remains additive and bounded',notesRoot.version==1 and notesRoot.characters[localGuid].notes['n:known enemy']~=nil)

print('personal_enemy_notes: done')
