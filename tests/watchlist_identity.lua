local H=dofile('tests/harness/wow.lua')
local w=H.World()
w:AddMember({name='Nez Dankdabs',rank=3,guid='Player-1-0000000A'})
local c=w:Client('Nez Dankdabs')
w:LoadAddon(c,'KeepersWarCommand');w:Login(c);w:Advance(5)
local K=c.env.KWC;local P=K.PersonalPvP;local E=K.EnemyIdentity
local guid='Player-9-0000AAAA'
local characterGUID=c.env.UnitGUID('player')
local name='Old Rival'
c.env.GetPlayerInfoByGUID=function(g)
 if g~=guid then return end
 return 'Rogue','ROGUE','Orc','Orc',3,name
end
local sent=0;K.Net.Send=function() sent=sent+1;return true end

H.Check('watchlist accepts a local name before identity is known',P.SetWatched(name,true) and P.IsWatched(name))
H.Check('first verified native identity binds the old name locally',E.RememberGUID(guid,{broadcast=false}) and P.IsWatched(name) and c.env.KWCDB.personalPvPCareer[characterGUID].watchlistGUIDs['old rival']==guid)
name='New Rival';E.RememberGUID(guid,{broadcast=false})
H.Check('verified rename keeps the enemy watched by GUID',E.Get('Old Rival').name=='New Rival' and P.IsWatched('New Rival'))
local list=P.Watchlist()
H.Check('watchlist exposes the verified canonical name without adding a duplicate',#list==1 and list[1].name=='New Rival' and list[1].guid==guid)
H.Check('enabling the canonical alias does not consume another slot',P.SetWatched('New Rival',true) and #P.Watchlist()==1)
local saved=w:Saved(c,{'KWCDB'});w:Drop(c)
local reload=w:Client('Nez Dankdabs',{saved=saved});w:LoadAddon(reload,'KeepersWarCommand');w:Login(reload);w:Advance(5)
local RP=reload.env.KWC.PersonalPvP
H.Check('verified watchlist identity and alias survive reload',RP.IsWatched('New Rival') and #RP.Watchlist()==1 and RP.Watchlist()[1].guid==guid)
H.Check('unwatching the new alias removes the old verified entry',RP.SetWatched('New Rival',false) and #RP.Watchlist()==0 and not RP.IsWatched('Old Rival'))
H.Check('name-only enemies retain the legacy local watch behavior',RP.SetWatched('Unverified Rival',true) and RP.IsWatched('Unverified Rival') and RP.Watchlist()[1].guid==nil)
H.Check('identity-aware watchlist matching sends no addon messages',sent==0)
H.Check('watchlist remains in per-character career storage',reload.env.KWCDB.personalPvPCareer[characterGUID].watchlist['unverified rival']=='Unverified Rival' and reload.env.KWCDB.personalPvPCareer[characterGUID].watchlistGUIDs['unverified rival']==nil)
local guildBook=reload.env.KWC.Identity.Book(false)
H.Check('watchlist aliases are not copied into shared guild identity data',guildBook and guildBook.enemyIntelligence and guildBook.enemyIntelligence.watchlist==nil and guildBook.watchlist==nil)
H.Check('watchlist behavior adds no Lua errors',#c.errors==0 and #reload.errors==0,tostring(c.errors[1] or reload.errors[1]))

os.exit(H.Summary('watchlist_identity') and 0 or 1)
