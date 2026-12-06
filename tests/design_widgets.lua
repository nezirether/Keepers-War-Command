-- KWC 3.0 design widgets: leaderboard rows and detail, bounty posters and rows,
-- portraits, rank badges, navigation, branding header and skin switching.
local H=dofile('tests/harness/wow.lua')
local F=dofile('tests/fixtures/design_fixtures.lua')
local w=H.World()
w:AddMember({name='Ash Ember',rank=3,guid='Player-1-0000000A'})
local c=w:Client('Ash Ember')
w:LoadAddon(c,'KeepersWarCommand');w:Login(c);w:Advance(1)
local K=c.env.KWC;local D=K.Design;local W=D.Widgets
local root=c.env.CreateFrame('Frame',nil,c.env.UIParent)
root:SetSize(900,600)
local function snapshot(v,seen)
 seen=seen or {}
 if type(v)~='table' then return tostring(v) end
 if seen[v] then return '<cycle>' end
 seen[v]=true
 local keys={};for k in pairs(v) do keys[#keys+1]=k end
 table.sort(keys,function(a,b) return tostring(a)<tostring(b) end)
 local out={};for _,k in ipairs(keys) do out[#out+1]=tostring(k)..'='..snapshot(v[k],seen) end
 return '{'..table.concat(out,',')..'}'
end
local savedBefore=snapshot(c.env.KWCDB)

-- portraits
local p=W.Portrait(root,'m')
p:Set('Orc','WARRIOR')
H.Check('portrait shows race abbreviation and class badge (no race art yet)',p.state.race=='Orc' and p.state.abbr=='Or' and p.state.raceTemp~=nil and p.state.classArt==true and p.state.class=='WARRIOR' and p.state.complete)
p:Set(nil,nil)
H.Check('without mask support the portrait stays square and reports it',p.circular==false and p.state.circular==false)
H.Check('unknown portrait shows ? and no guessed class',p.state.race==nil and p.state.abbr=='?' and p.state.class==nil and p.state.complete==false)
D.Portrait.raceArt=true;p:Set('Troll','MAGE')
H.Check('race art path used when enabled',p.state.raceArt==true and p.race.shown~=false);D.Portrait.raceArt=false
c.env.C_Texture={GetAtlasInfo=function(n) if n=='raceicon128-orc-female' then return {} end end}
p:Set('Orc','WARRIOR','female')
H.Check('portrait uses client race atlas, hides letters',p.state.raceAtlas=='raceicon128-orc-female' and p.state.sexKnown==true and p.race.atlas=='raceicon128-orc-female' and p.abbr.shown==false)
p:Set('Troll','MAGE','female')
H.Check('missing atlas falls back to the client TemporaryPortrait, unknown race to letters',p.state.raceAtlas==nil and p.state.raceTemp~=nil and p.state.raceArt==true and (function() p:Set(nil,'MAGE');return p.state.raceTemp==nil and p.state.raceArt==false and p.abbr.shown~=false end)())
c.env.C_Texture=nil
local sizes={}
for _,k in ipairs({'s','m','l'}) do sizes[k]=W.Portrait(root,k):GetWidth() end
H.Check('portrait sizes 20/34/56',sizes.s==20 and sizes.m==34 and sizes.l==56)

-- rank badge
local rb=W.RankBadge(root)
rb:Set(14,'Horde');H.Check('rank badge R14 High Warlord',rb.state.label=='R14' and rb.state.title=='High Warlord')
rb:Set(14,nil,'Human');H.Check('faction derives from race when not supplied',rb.state.title=='Grand Marshal')
rb:Set(0,nil,nil);H.Check('R0 renders Unranked',rb.state.label=='R0' and rb.state.title=='Unranked')
rb:Set(nil);H.Check('missing rank renders R? and no title',rb.state.label=='R?' and rb.state.title==nil)

-- leaderboard rows
local row=W.LeaderRow(root,520)
local expectTier={'legendary','epic','epic','elite','elite','standard','standard','standard'}
local okTier=true
for i,entry in ipairs(F.leaders) do
 row:Set(entry,i,i==1)
 if row.state.tier~=expectTier[i] then okTier=false end
end
H.Check('rows take tier by position',okTier)
row:Set(F.leaders[1],1,true)
H.Check('top row is taller and selected',row.state.height==D.size.rowHeightTop and row.state.selected and row.state.value==12480)
H.Check('selected leaderboard row shows its highlight and clears it',row.sel.shown==true and (function() row:Set(F.leaders[1],1,false);local off=row.sel.shown==false;row:Set(F.leaders[1],1,true);return off end)())
H.Check('neutral rows use the faction library art, never Trogdor heraldry',row.state.textured==true and tostring(row.bg.kwcPath):find('WarRoom3',1,true)~=nil and tostring(row.bg.kwcPath):find('WarRoomClassic',1,true)==nil)
row:Set(F.leaders[7],7)
H.Check('scourge/lowercase fixture resolves; R0 is Unranked',row.portrait.state.race=='Undead' and row.portrait.state.class=='WARLOCK' and row.rank.state.title=='Unranked' and row.state.height==D.size.rowHeight)
row:Set(F.leaders[8],8)
H.Check('entirely unknown member renders safely',row.name.text=='Mystery' and row.value.text=='—' and row.rank.state.label=='R?' and row.portrait.state.complete==false)
row:Set(nil,nil)
H.Check('nil entry renders safely',row.name.text=='Unknown' and row.mark.text=='#?')

-- player detail
local posted
local detail=W.PlayerDetail(root,280,{onPostBounty=function(e) posted=e end})
H.Check('detail starts empty',detail.state.empty==true and detail.empty.shown~=false)
detail:Set(F.leaders[1],1,111,210)
H.Check('detail shows name, race/class, rank and stats',detail.name.text=='Gorehowl' and detail.who.text=='Orc Warrior · 60' and detail.rank.state.title=='High Warlord' and detail.stats[1].value.text=='12,480' and detail.stats[2].value.text=='+210' and detail.stats[3].value.text=='#1/111')
detail:Set(F.leaders[8],8,111,nil)
H.Check('detail handles unknown member and missing delta',detail.stats[1].value.text=='—' and detail.stats[2].value.text=='—' and detail.who.text=='Unknown')
detail:Set(F.leaders[2],2,111,-5)
H.Check('negative delta has a sign',detail.stats[2].value.text=='-5')
detail.post.scripts.OnClick(detail.post)
H.Check('post bounty hands the selected entry to the caller',posted and posted.name=='Frostwyrm')
detail:Set(nil)
H.Check('detail can be cleared',detail.state.empty==true and detail.name.text=='')

-- bounties
local poster=W.BountyPoster(root)
local expectPot={'legendary','epic','epic','standard','standard','standard'}
local okPot=true
for i,b in ipairs(F.bounties) do poster:Set(b);if poster.state.tier~=expectPot[i] then okPot=false end end
H.Check('poster frame tier follows the pot, free text stays standard',okPot)
poster:Set(F.bounties[1])
H.Check('poster shows race+class portrait, reward and status',poster.portrait.state.race=='Human' and poster.portrait.state.class=='WARRIOR' and poster.reward.text=='500g' and poster.stamp.text=='ACTIVE' and poster.who.text=='Human Warrior · 60' and poster.where.text=='Hillsbrad Foothills · 4m')
poster:Set(F.bounties[5])
H.Check('unknown status has no stamp; empty reward is a dash',poster.stamp.text=='' and poster.reward.text=='—')
poster:Set(F.bounties[6])
H.Check('bounty with no data renders safely',poster.name.text=='Unknown Enemy' and poster.who.text=='Identity unknown' and poster.where.text=='Last seen: unknown' and poster.portrait.state.complete==false)
local brow=W.BountyListRow(root,520)
brow:Set(F.bounties[3],true)
H.Check('list row mirrors the poster data and selection',brow.name.text=='Jainax' and brow.reward.text=='120g' and brow.stamp.text=='CLAIMED' and brow.state.selected and brow.state.tier=='epic' and brow.where.text:find('Human Mage',1,true) and brow.where.text:find('3h',1,true))

-- navigation
local picked
local nav=W.NavList(root,function(key) picked=key end,190)
nav:Refresh('bounties',{bounties=21})
H.Check('nav lists every approved page with the active one marked',nav.state.active=='bounties' and nav.state.count==9 and nav.buttons[5].key=='bounties' and nav.buttons[5].kwcActive==true and nav.buttons[5].badge.text=='21' and nav.buttons[1].kwcActive==false)
nav.buttons[2].scripts.OnClick(nav.buttons[2])
H.Check('nav click reports the page key',picked=='leaderboards')
local keys={};for _,g in ipairs(D.Nav.Groups) do for _,item in ipairs(g.items) do keys[item.key]=true end end
H.Check('raid pages are not part of the 3.0 nav model',not keys.raids and not keys.spoils and not keys.lfg and keys.dashboard and keys.leaderboards and keys.pvp and keys.bounties and keys.cta and keys.alerts and keys.settings)
H.Check('every nav key is an existing registered War Room page',(function() for k in pairs(keys) do if not ((K.WarRoom2 and K.WarRoom2.pages[k]) or (K.V3 and K.V3.Shell.pages[k])) then return false,k end end return true end)())
nav:Refresh('alerts',nil)
H.Check('nav refresh reuses buttons',nav.state.count==9 and nav.buttons[8].kwcActive==true and nav.buttons[5].badge.text=='')

-- brand header
local hdr=W.ShellHeader(root,420)
hdr:SetBrand(D.Brand.Resolve({guild='Olympus'}))
H.Check('header shows a dynamic guild title with a neutral shield',hdr.state.title=='Olympus War Room' and hdr.state.crest=='shield' and hdr.kicker.text=='OLYMPUS' and hdr.title.text=='War Room')
hdr:SetBrand(D.Brand.Resolve({guild='Keepers of Trogdor'}))
D.SetSkin('trogdor');hdr:SetBrand(D.Brand.Resolve({guild='Keepers of Trogdor'}))
H.Check('Trogdor header uses the pack crest',hdr.state.crest=='pack' and hdr.crest.art.kwcPath==D.skins.trogdor.textures.crest)
D.SetSkin('neutral')
hdr:SetBrand(D.Brand.Resolve({guild='Olympus',tabard={'a','b','c','d','e','f'}}))
H.Check('tabard crest falls back to a shield when the API is missing',hdr.state.crest=='shield' and hdr.crest.state.fallback=='tabard API unavailable')
local called
c.env.SetLargeGuildTabardTextures=function(unit,a,b2,border) called={unit,a,b2,border} end
hdr:SetBrand(D.Brand.Resolve({guild='Olympus',tabard={'a','b','c','d','e','f'}}))
H.Check('tabard crest calls Blizzard with the player and its three layers',hdr.state.crest=='tabard' and called and called[1]=='player' and called[2]==hdr.crest.art and called[3]==hdr.crest.bg and called[4]==hdr.crest.border)
c.env.SetLargeGuildTabardTextures=function() error('boom') end
hdr:SetBrand(D.Brand.Resolve({guild='Olympus',tabard={'a','b','c','d','e','f'}}))
H.Check('a failing tabard call degrades to the shield',hdr.state.crest=='shield' and hdr.crest.state.fallback=='tabard call failed')
c.env.SetLargeGuildTabardTextures=nil

-- skin switching repaints existing widgets
row:Set(F.leaders[1],1)
poster:Set(F.bounties[1])
H.Check('neutral: library row art only, no Trogdor poster frame art',tostring(row.bg.kwcPath):find('WarRoom3',1,true)~=nil and poster.frameArt.kwcPath==nil)
D.SetSkin('trogdor')
row:Set(F.leaders[1],1);poster:Set(F.bounties[1])
H.Check('trogdor: row and poster frame use the shipped art',row.bg.kwcPath==D.skins.trogdor.textures.rowLegendary and poster.frameArt.kwcPath==D.skins.trogdor.textures.frameLegendary and row.state.textured and poster.state.textured)
nav:Refresh('dashboard',nil)
H.Check('trogdor: active nav uses the nav plate',nav.buttons[1].bg.kwcPath==D.skins.trogdor.textures.navActive)
D.SetSkin('neutral')
H.Check('switching back repaints existing widgets without rebuilding',tostring(nav.buttons[1].bg.kwcPath):find('WarRoom3',1,true)~=nil and tostring(nav.buttons[1].bg.kwcPath):find('WarRoomClassic',1,true)==nil)

-- layout
local g=D.Layout.Grid(500,142,196,12,6)
H.Check('poster grid: 3 columns fit 500px, two rows',g.columns==3 and g.rows==2 and g.slots[4].col==1 and g.slots[4].row==2 and g.slots[3].x==2*(142+12) and g.width==3*142+2*12)
H.Check('poster grid never returns zero columns',D.Layout.Grid(10,142,196,12,3).columns==1 and D.Layout.Grid(nil,142,196,12,0).rows==0)

do
 local r=W.LeaderRow(root,560)
 r:Set({name='Longnamedcharacter',race='Orc',class='WARRIOR',sex='Male',rank=10,faction='Horde',level=60,value=1234},5,false)
 H.Check('leader row keeps full name, class and rank text for its tooltip',r.tip and r.tip.name=='Longnamedcharacter' and r.tip.who:find('Lv 60') and r.tip.value~=nil)
end
-- preservation
H.Check('no SavedVariables were changed by any widget',snapshot(c.env.KWCDB)==savedBefore)
H.Check('no Lua errors',#c.errors==0,tostring(c.errors[1]))
os.exit(H.Summary('design_widgets') and 0 or 1)
