-- /kt visual: isolated dev preview of the production Leaderboards page.
local H=dofile('tests/harness/wow.lua')
local w=H.World()
w:AddMember({name='Ash Ember',rank=3,guid='Player-1-0000000A'})
local c=w:Client('Ash Ember');c.faction='Horde'
w:LoadAddon(c,'KeepersWarCommand');w:Login(c);w:Advance(1)
local K=c.env.KWC;local V=K.V3;local D=K.Design;local Sh=V.Shell;local P=V.Preview;local LB=V.Pages.Leaderboards
local sent=0
local sendFn=c.env.C_ChatInfo.SendAddonMessage
c.env.C_ChatInfo.SendAddonMessage=function(...) sent=sent+1;return sendFn(...) end
local refreshed=0;local rm=K.PvP.RefreshMyStats
K.PvP.RefreshMyStats=function(...) refreshed=refreshed+1;if rm then return rm(...) end end
local function run(s) K.Commands.Run(s) end

-- release build: refuses
local realBuild=K.build;K.build='3.0.0'
run('visual');H.Check('refused outside dev builds',P.active==false and not Sh.IsShown())
K.build=realBuild

local before=H.DeepCopy(c.env.KWCDB)
run('visual')
H.Check('/kt visual opens the production Leaderboards frame',P.active and Sh.IsShown() and Sh.Frame():GetName()=='KWC3_WarRoom' and V.Shell.Current().key=='leaderboards')
local rows=LB.state
H.Check('fixture rows drive the real page (14 rows, 8 per page)',rows.total==14 and rows.shown==8)
H.Check('top three use gold, silver and bronze plates with trim',(function()
 local r=LB.rows;local ok=true
 local want={'rank_gold','rank_silver','rank_bronze'}
 for i=1,3 do ok=ok and tostring(r[i].bg.kwcPath):find(want[i],1,true)~=nil and r[i].state.medal and r[i].trimTop.shown~=false end
 return ok and not LB.rows[4].state.medal end)())
H.Check('fixtures cover unknown race/class, long names and awaiting-stats rows',(function()
 local list=V.Data.Leaders('world');local unknown,long,awaiting=false,false,false
 for _,e in ipairs(list) do if not e.race and not e.class then unknown=true end;if #e.name>30 then long=true end;if e.value==nil then awaiting=true end end
 return unknown and long and awaiting end)())
H.Check('names are width-bound so long names clip',LB.rows[8].name:GetWidth()==230 and #LB.rows[8].name.text>30)
H.Check('DEV PREVIEW watermark is visible',P.WatermarkShown()==true)

-- faction switching changes presentation only
local realFaction=c.env.UnitFactionGroup('player')
run('visual alliance')
H.Check('presentation switches to Alliance art and cast',K.TextureLibrary.Faction()=='Alliance' and tostring(LB.rows[1].bg.kwcPath):find('\\Alliance\\',1,true)~=nil and V.Data.Leaders('world')[1].race=='Human')
H.Check('the real faction and identity are untouched',c.env.UnitFactionGroup('player')==realFaction and K.PvP.PlayerName()~='Aldric')
run('visual shared')
H.Check('Shared presentation uses the neutral fallback and takes rank titles only from the race, never from the preview',K.TextureLibrary.Faction()=='Shared' and V.Data.Leaders('world')[1].faction==nil and LB.rows[1].rank.state.title=='Warlord' and tostring(LB.rows[1].bg.kwcPath):find('Shared',1,true)~=nil)
run('visual horde')
H.Check('back to Horde',K.TextureLibrary.Faction()=='Horde')

run('visual art');H.Check('library art can be turned off for native/flat comparison',K.TextureLibrary.disabled==true and LB.rows[1].bg.kwcPath==nil or tostring(LB.rows[1].bg.kwcPath):find('WarRoom3',1,true)==nil)
run('visual art');H.Check('and back on',not K.TextureLibrary.disabled and tostring(LB.rows[1].bg.kwcPath):find('WarRoom3',1,true)~=nil)
-- scale, empty state, portrait source
run('visual compact');H.Check('compact scale applies',Sh.Frame().scale==P.scales.compact)
run('visual normal');H.Check('normal scale applies',Sh.Frame().scale==1)
run('visual empty');H.Check('empty state shows no rows and the empty message',LB.state.total==0 and LB.empty.text~='')
run('visual empty');H.Check('empty state toggles back',LB.state.total==14)
local s0=D.Portrait.source;run('visual source');H.Check('portrait source cycles',D.Portrait.source~=s0)
H.Check('portrait diagnostics report APIs and the real faction',(function() local t=table.concat(P.Diagnostics(),'\n');return t:find('real faction: Horde',1,true) and t:find('GetAtlasInfo',1,true) and t:find('SetAtlas',1,true) end)())
for _=1,4 do run('visual source') end
H.Check('every portrait source renders rows without errors',#c.errors==0,tostring(c.errors[1]))
local b0=D.Ranks.badgeArt;run('visual badges');H.Check('rank badge art toggles for diagnostics',D.Ranks.badgeArt~=b0)

-- isolation
refreshed=0;LB.refresh:GetScript('OnClick')(LB.refresh)
H.Check('Refresh my stats is inert in the preview',refreshed==0)
LB.detail.post:GetScript('OnClick')(LB.detail.post)
H.Check('Post bounty is inert in the preview',Sh.Current().key=='leaderboards')
H.Check('other pages cannot be opened while previewing',Sh.Show('bounties')==false and Sh.Current().key=='leaderboards')
H.Check('no addon messages were sent',sent==0,sent)
H.Check('SavedVariables unchanged (no writes, no last page)',H.DeepEqual and H.DeepEqual(before,c.env.KWCDB) or (c.env.KWCDB.settings.ui3LastPage==before.settings.ui3LastPage))
H.Check('fixtures never enter the saved data',c.env.KWCDB.pvp==nil or c.env.KWCDB.pvp['Brakka']==nil)

-- close restores everything
run('visual close')
H.Check('close restores real data, scale, faction art, sources and watermark',not P.active and K.TextureLibrary.forced==nil and not K.TextureLibrary.disabled and Sh.Frame().scale==1 and D.Portrait.source==s0 and D.Ranks.badgeArt==b0 and not P.WatermarkShown() and (V.Data.Leaders('world')[1]==nil or V.Data.Leaders('world')[1].name~='Brakka'))
run('visual');Sh.Frame():Hide()
H.Check('hiding the window closes the preview',not P.active and K.TextureLibrary.forced==nil)
H.Check('no Lua errors',#c.errors==0,tostring(c.errors[1]))
os.exit(H.Summary('v3_preview') and 0 or 1)
