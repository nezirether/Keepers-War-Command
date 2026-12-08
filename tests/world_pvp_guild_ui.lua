-- Interface pages read the active guild's World PvP history; personal career stays independent.
local H=dofile('tests/harness/wow.lua')
local w=H.World({now=1795000000,guildName='Iron Pact'})
w:AddMember({name='Ash Ember',rank=3,guid='Player-1-0000000A'})
local t=1795000000-600
local saved={KWCDB={schemaVersion=2,migrations={rootSchema=1,factionBoardStore=1},guildPartitionInitialized=true,guildPartitionBound='4242',
 guildPartitions={
  ['4242']={worldPvPKills={{killer='Ash Ember',victim='Alpha Foe',count=1,zone='Ashenvale',at=t,method='Honor'}},worldPvPDeaths={}},
  ['9002']={worldPvPKills={{killer='Other Hero',victim='Bravo Foe',count=1,zone='Duskwood',at=t,method='Honor'}},worldPvPDeaths={}}},
 personalPvPCareer={['Player-1-0000000A']={honor=9,deaths=2,enemies={}}}}}
local c=w:Client('Ash Ember',{saved=saved});c.guildID=4242
w:LoadAddon(c,'KeepersWarCommand');w:Login(c);w:Advance(4)
local K=c.env.KWC;K.V3.Shell.SetEnabled(false)
local W=K.WarRoom2;local db=c.env.KWCDB
local function titles()
 W.Show('pvp');w:Advance(1)
 local page=W.Page and W.Page('pvp') or nil
 local out={}
 for _,o in ipairs(c.allWidgets) do if o.GetText and o:IsVisible() then local s=o:GetText();if type(s)=='string' and (s:find('Foe',1,true)) then out[#out+1]=s end end end
 return table.concat(out,'|')
end
local a=titles()
H.Check('World PvP shows the active guild history',a:find('Alpha Foe',1,true) and not a:find('Bravo Foe',1,true),a)
c.guildID=9002;K.RefreshGuildScope();W.Refresh();w:Advance(1)
local b=titles()
H.Check('after a guild switch the feed shows only the new guild',b:find('Bravo Foe',1,true) and not b:find('Alpha Foe',1,true),b)
local ok=pcall(function() for _,id in ipairs({'dashboard','records','alerts','leaderboards','pvp'}) do W.Show(id);w:Advance(0.5) end end)
H.Check('every history-reading page opens in the new guild',ok and #c.errors==0,tostring(c.errors[1]))
c.inGuild=false;K.RefreshGuildScope()
local ok2=pcall(function() for _,id in ipairs({'dashboard','records','pvp'}) do W.Show(id);w:Advance(0.5) end end)
H.Check('pages tolerate having no guild history at all',ok2 and #c.errors==0,tostring(c.errors[1]))
db.unscopedGuildArchive=db.unscopedGuildArchive or {};db.unscopedGuildArchive.worldPvPHistoryBeforeGuildScope={{guildAttribution='unknown',worldPvPKills={{victim='Old Foe',count=1}}}}
db.worldPvPKills,db.worldPvPDeaths={},{}
W.Show('pvp');W.Refresh();w:Advance(1)
local explained
for _,o in ipairs(c.allWidgets) do if o:IsVisible() and o.GetText then local s2=o:GetText();if type(s2)=='string' and s2:find('archived safely',1,true) then explained=true end end end
H.Check('an empty feed explains archived pre-guild history without restoring it',explained and #db.worldPvPKills==0)
H.Check('personal career is untouched by guild switches',db.personalPvPCareer['Player-1-0000000A'].honor==9)
H.Check('the other guild feed stays stored in its partition',db.guildPartitions['4242'].worldPvPKills[1].victim=='Alpha Foe')
print('world_pvp_guild_ui: done')
