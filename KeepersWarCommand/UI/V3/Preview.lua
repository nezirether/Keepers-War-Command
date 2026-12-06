-- /kt visual: development-only preview of the PRODUCTION Leaderboards page.
-- It swaps the data adapter for deterministic sample rows and overrides the
-- presentation faction/scale; it never changes the real faction, identity or
-- SavedVariables, sends nothing over the network, and disables live actions
-- (refresh, post bounty, other pages) while it is open.
local K=KWC
local V=K.V3
local D=K.Design
local Sh=V.Shell
local Pg=V.Pages
local W=D.Widgets
local P={};V.Preview=P

P.active=false
P.state={faction='Horde',scale='normal',empty=false,skin='neutral',art=true}
P.scales={normal=1,compact=0.82}

-- Dev builds only. A release build ships this file but the command refuses.
function P.Available() return tostring(K.build or ''):lower():find('dev',1,true)~=nil end

local CAST={
 Horde={
  {'Brakka','Orc','WARRIOR','male',60,13,12480,142},
  {'Ashkara','Tauren','SHAMAN','female',60,11,9731,88},
  {'Volssa','Troll','PRIEST','female',60,10,8210,61},
  {'Mordaine','Undead','WARLOCK','male',58,9,6502,40},
  {'Grashnak','Orc','HUNTER','male',60,8,5120,33},
  {'Kharn','Tauren','DRUID','male',57,7,4017,21},
  {'Sylvanes','Undead','MAGE','female',60,6,3340,12},
  {'Rexxar the Unbroken Deathbringer of Ashenvale','Troll','ROGUE','male',60,5,2987,9},
  {'Nameless',nil,nil,nil,nil,nil,1540,3},
  {'Dusk','Orc','ROGUE',nil,52,3,1210,0},
  {'Ægir','Tauren','WARRIOR','male',49,2,880,0},
  {'Pip','Undead','PRIEST','female',31,nil,4,0},
  {'Quiet','Troll','MAGE','female',44,1,nil,nil},
  {'Rowan','Orc','SHAMAN','male',60,nil,nil,nil},
 },
 Alliance={
  {'Aldric','Human','PALADIN','male',60,13,12480,142},
  {'Thornwyn','NightElf','DRUID','female',60,11,9731,88},
  {'Brunhild','Dwarf','HUNTER','female',60,10,8210,61},
  {'Fizzwick','Gnome','MAGE','male',58,9,6502,40},
  {'Garrick','Human','WARRIOR','male',60,8,5120,33},
  {'Elarine','NightElf','ROGUE','female',57,7,4017,21},
  {'Durgan','Dwarf','PRIEST','male',60,6,3340,12},
  {'Sir Percival of the Silver Hand and Lordaeron','Human','PALADIN','male',60,5,2987,9},
  {'Nameless',nil,nil,nil,nil,nil,1540,3},
  {'Dawn','Gnome','WARLOCK',nil,52,3,1210,0},
  {'Ægir','Dwarf','WARRIOR','male',49,2,880,0},
  {'Pip','Human','PRIEST','female',31,nil,4,0},
  {'Quiet','NightElf','HUNTER','female',44,1,nil,nil},
  {'Rowan','Gnome','MAGE','male',60,nil,nil,nil},
 },
}
local BOARD_SCALE={world=1,weekly=0.012,battleground=0.6,lifetime=2.4}

local panel,watermarkTop,watermarkBottom

function P.Cast()
 return CAST[P.state.faction=='Alliance' and 'Alliance' or 'Horde']
end

-- Same entry shape as V3.Data.Leaders.
function P.Leaders(board,query)
 local out={}
 if P.state.empty then return out end
 local q=query and query~='' and tostring(query):lower() or nil
 local mult=BOARD_SCALE[board] or 1
 local faction=P.state.faction~='Shared' and P.state.faction or nil
 for _,r in ipairs(P.Cast()) do
  if not q or r[1]:lower():find(q,1,true) then
   local value=r[7] and math.floor(r[7]*mult) or nil
   local delta=board=='world' and r[8] or nil
   out[#out+1]={name=r[1],race=r[2],class=r[3],sex=r[4],level=r[5],rank=r[6],
    faction=faction,value=value,delta=delta,status=value and 'Available' or 'Awaiting Stats',online=(#out%3==0)}
  end
 end
 return out
end
function P.Me() return P.Cast()[2][1] end
function P.WatermarkShown() return watermarkTop~=nil and watermarkTop:IsShown() and watermarkBottom:IsShown() end

--------------------------------------------------------------- panel
local RACES={'Human','Dwarf','Gnome','NightElf','Orc','Tauren','Troll','Undead'}
local CLASSES={'WARRIOR','PALADIN','HUNTER','ROGUE','PRIEST','SHAMAN','MAGE','WARLOCK','DRUID'}

local function cell(parent,x,y,size)
 local t=parent:CreateTexture(nil,'ARTWORK');t:SetSize(size or 24,size or 24);t:SetPoint('TOPLEFT',parent,'TOPLEFT',x,y);return t
end
local function line(parent,x,y,w,size,role)
 local fs=W.text(parent,size or D.type.small,role or 'muted','narrow');fs:SetPoint('TOPLEFT',parent,'TOPLEFT',x,y);fs:SetWidth(w or 300);fs:SetJustifyH('LEFT')
 return fs
end

local function build()
 if panel then return end
 local host=Sh.Frame()
 -- Separate dev window on the screen's right edge (never clipped by, or part of, the production frame).
 panel=CreateFrame('Frame','KWC3_VisualPreview',UIParent)
 panel:SetSize(340,640);panel:SetPoint('TOPRIGHT',UIParent,'TOPRIGHT',-8,-8)
 panel:SetFrameStrata('DIALOG');panel:SetMovable(true);panel:EnableMouse(true);panel:RegisterForDrag('LeftButton')
 panel:SetScript('OnDragStart',function(f) f:StartMoving() end);panel:SetScript('OnDragStop',function(f) f:StopMovingOrSizing() end)
 do local h=UIParent:GetHeight() or 768;panel:SetScale(math.max(0.5,math.min(0.9,(h-16)/640))) end
 panel.bg=W.fill(panel,'panel','BACKGROUND');panel.bg:SetAllPoints(panel)
 panel.edge=W.fill(panel,'warn','BORDER');panel.edge:SetPoint('TOPLEFT');panel.edge:SetPoint('TOPRIGHT');panel.edge:SetHeight(2)
 panel.title=W.text(panel,D.type.section,'warn','body');panel.title:SetPoint('TOPLEFT',panel,'TOPLEFT',12,-10);panel.title:SetText('DEV PREVIEW')
 panel.info=line(panel,12,-28,316,11,'text');panel.info:SetHeight(58);panel.info:SetJustifyV('TOP')
 panel.buttons={}
 local function add(label,x,y,w,fn,key)
  local b=Pg.button(panel,label,w,nil,fn);b:SetPoint('TOPLEFT',panel,'TOPLEFT',x,y);panel.buttons[key or label]=b;return b
 end
 add('Horde',12,-122,98,function() P.Set({faction='Horde'}) end,'Horde')
 add('Alliance',116,-122,98,function() P.Set({faction='Alliance'}) end,'Alliance')
 add('Shared',220,-122,98,function() P.Set({faction='Shared'}) end,'Shared')
 add('Normal scale',12,-152,98,function() P.Set({scale='normal'}) end,'normal')
 add('Compact',116,-152,98,function() P.Set({scale='compact'}) end,'compact')
 add('Empty state',220,-152,98,function() P.Set({empty=not P.state.empty}) end,'empty')
 add('Portrait source',12,-182,150,function() P.CycleSource() end,'source')
 add('Rank badges',168,-182,100,function() D.Ranks.badgeArt=not D.Ranks.badgeArt;Sh.Update();P.Refresh() end,'badges')
 add('Close',274,-182,54,function() P.Close() end,'close')
 add('Library art',116,-90,98,function() P.Set({art=not P.state.art}) end,'art')
 add('Guild skin',12,-90,98,function() P.Set({skin=P.state.skin=='neutral' and 'guild' or 'neutral'}) end,'skin')

 -- Portrait capability grid: every source for every race, so a missing source is visible.
 panel.gridTitle=line(panel,12,-214,316,10,'faint');panel.gridTitle:SetText('RACE FACES: atlas M/F | temporary M/F | sheet  (green or blank = missing)')
 panel.grid={}
 for i,race in ipairs(RACES) do
  local y=-228-(i-1)*24
  local row={race=race,label=line(panel,12,y-6,56,11,'text')}
  row.label:SetText(D.Portrait.races[race].label)
  row.atlasM=cell(panel,72,y,22);row.atlasF=cell(panel,98,y,22)
  row.tempM=cell(panel,150,y,22);row.tempF=cell(panel,176,y,22)
  row.sheet=cell(panel,228,y,22)
  row.note=line(panel,258,y-5,70,10,'faint')
  panel.grid[i]=row
 end
 panel.classTitle=line(panel,12,-426,316,10,'faint');panel.classTitle:SetText('CLASS ICONS (client sheet)')
 panel.classes={}
 for i,class in ipairs(CLASSES) do panel.classes[i]=cell(panel,12+(i-1)*34,-440,28) end
 panel.rankTitle=line(panel,12,-472,316,10,'faint');panel.rankTitle:SetText('PVP RANK BADGES 1-14 (native PvPRankBadges)')
 panel.ranks={}
 for i=1,14 do panel.ranks[i]=cell(panel,12+(i-1)*22,-486,20) end
 panel.fontTitle=line(panel,12,-514,316,10,'faint');panel.fontTitle:SetText('TYPOGRAPHY (client fonts)')
 panel.fonts={}
 for i,face in ipairs({'body','narrow','display'}) do
  local fs=panel:CreateFontString(nil,'OVERLAY');fs:SetPoint('TOPLEFT',panel,'TOPLEFT',12,-528-(i-1)*18);fs:SetWidth(316);fs:SetJustifyH('LEFT')
  K.Kit.SetFont(fs,face,13,'OUTLINE');fs:SetTextColor(0.92,0.88,0.8,1);panel.fonts[i]={fs=fs,face=face}
 end
 panel.navTitle=line(panel,12,-588,316,10,'faint');panel.navTitle:SetText('NAV ICONS (native)')
 panel.nav={}
 for i,key in ipairs({'dashboard','leaderboards','pvp','rivalries','bounties','cta','records','alerts','settings'}) do panel.nav[i]={key=key,tex=cell(panel,12+(i-1)*32,-602,26)} end
 panel:Hide()

 watermarkTop=host:CreateFontString(nil,'OVERLAY');watermarkTop:SetPoint('TOP',host,'TOP',60,-4);watermarkTop:SetWidth(520)
 K.Kit.SetFont(watermarkTop,'body',11,'OUTLINE');watermarkTop:SetTextColor(1,0.35,0.3,1);watermarkTop:SetText('DEV PREVIEW  -  SAMPLE DATA  -  NOT LIVE')
 watermarkBottom=host:CreateFontString(nil,'OVERLAY');watermarkBottom:SetPoint('BOTTOM',host,'BOTTOM',60,4);watermarkBottom:SetWidth(520)
 K.Kit.SetFont(watermarkBottom,'body',11,'OUTLINE');watermarkBottom:SetTextColor(1,0.35,0.3,1);watermarkBottom:SetText('DEV PREVIEW  -  nothing here is saved or sent')
 watermarkTop:Hide();watermarkBottom:Hide()
 host:HookScript('OnHide',function() if P.active then P.Close(true) end end)
end

local function api(name,ok) return name..': '..(ok and 'yes' or 'NO') end

function P.Diagnostics()
 local TL=K.TextureLibrary
 local real
 if UnitFactionGroup then local okf,f=pcall(UnitFactionGroup,'player');real=okf and f or nil end
 local ver,buildNo,_,toc=GetBuildInfo and GetBuildInfo() or '?','?',nil,'?'
 local hasAtlas=_G.C_Texture and _G.C_Texture.GetAtlasInfo and true or false
 local probe=CreateFrame('Frame'):CreateTexture()
 local lines={
  'KWC '..tostring(K.version)..'  client '..tostring(ver)..' ('..tostring(buildNo)..') toc '..tostring(toc),
  'Presenting: '..P.state.faction..'  (real faction: '..tostring(real or 'unknown')..')  scale '..P.state.scale,
  'Skin: '..P.state.skin..'   library art: '..(P.state.art and 'on' or 'OFF (native/flat fallback)')..'   portrait source: '..tostring(D.Portrait.source)..'   rank badges: '..(D.Ranks.badgeArt and 'on' or 'off'),
  api('GetAtlasInfo',hasAtlas)..'  '..api('SetAtlas',probe and probe.SetAtlas~=nil)..'  '..api('CLASS_ICON_TCOORDS',_G.CLASS_ICON_TCOORDS~=nil)..'  '..api('textures',TL~=nil),
 }
 return lines
end

function P.Refresh()
 if not (panel and P.active) then return end
 panel.info:SetText(table.concat(P.Diagnostics(),'\n'))
 for key,b in pairs(panel.buttons) do
  if b.bg and b.bg.SetAlpha then
   local on=(key==P.state.faction) or (key==P.state.scale) or (key=='empty' and P.state.empty)
   b.bg:SetAlpha(on and 1 or 0.7)
  end
 end
 for _,row in ipairs(panel.grid) do
  local function atlas(t,sex)
   local name=D.Portrait.RaceAtlas(row.race,sex)
   if name and t.SetAtlas then t:SetAtlas(name);t:SetTexCoord(0,1,0,1);t:Show() else t:Hide() end
   return name~=nil
  end
  local a=atlas(row.atlasM,'male');atlas(row.atlasF,'female')
  row.tempM:SetTexture(D.Portrait.TempPath(row.race,'male'));row.tempM:SetTexCoord(0.08,0.92,0.08,0.92);row.tempM:Show()
  row.tempF:SetTexture(D.Portrait.TempPath(row.race,'female'));row.tempF:SetTexCoord(0.08,0.92,0.08,0.92);row.tempF:Show()
  local c=D.Portrait.races[row.race].coords
  row.sheet:SetTexture(D.Portrait.raceTexture);row.sheet:SetTexCoord(c[1],c[2],c[3],c[4]);row.sheet:Show()
  row.note:SetText(a and 'atlas ok' or 'no atlas')
 end
 for i,class in ipairs(CLASSES) do
  local info=D.Portrait.classes[class];local tc=_G.CLASS_ICON_TCOORDS and _G.CLASS_ICON_TCOORDS[class]
  local co=tc or info.coords
  panel.classes[i]:SetTexture(D.Portrait.classTexture);panel.classes[i]:SetTexCoord(co[1],co[2],co[3],co[4]);panel.classes[i]:Show()
 end
 for i=1,14 do panel.ranks[i]:SetTexture(string.format(D.Ranks.badgePath,i));panel.ranks[i]:Show() end
 for _,n in ipairs(panel.nav) do n.tex:SetTexture(D.Nav.Icons[n.key]);n.tex:SetTexCoord(0.08,0.92,0.08,0.92);n.tex:Show() end
 for _,f in ipairs(panel.fonts) do
  local path=f.fs:GetFont()
  f.fs:SetText('Brakka  Ægir  12,480  ('..f.face..': '..tostring(path):match('[^\\]+$')..')')
 end
end

function P.Apply()
 local TL=K.TextureLibrary
 if TL then TL.forced=P.state.faction;TL.disabled=not P.state.art end
 local frame=Sh.Frame()
 frame:SetScale(P.scales[P.state.scale] or 1)
 Sh.ApplyBrand();D.Repaint()
 local lb=Pg.Leaderboards
 lb.offset=0;lb.selected=nil;lb.query=''
 if lb.search and lb.search.SetText then lb.search:SetText('') end
 Sh.Update()
 P.Refresh()
end

function P.Set(change)
 for k,v in pairs(change) do P.state[k]=v end
 P.Apply()
end

function P.CycleSource()
 local list=D.Portrait.sources;local idx=1
 for i,s in ipairs(list) do if s==D.Portrait.source then idx=i end end
 D.Portrait.source=list[idx%#list+1]
 Sh.Update();P.Refresh()
end

function P.Open(change)
 if not P.Available() then K.Say('/kt visual is a development preview and is not available in this build.');return false end
 build()
 if change then for k,v in pairs(change) do P.state[k]=v end end
 P.savedSource=P.savedSource or D.Portrait.source
 if P.savedBadges==nil then P.savedBadges=D.Ranks.badgeArt end
 P.active=true
 Sh.Show('leaderboards')
 panel:Show();watermarkTop:Show();watermarkBottom:Show()
 P.Apply()
 return true
end

function P.Close(fromHide)
 if not P.active then return end
 P.active=false
 local TL=K.TextureLibrary;if TL then TL.forced=nil;TL.disabled=nil end
 if panel then panel:Hide() end
 if watermarkTop then watermarkTop:Hide();watermarkBottom:Hide() end
 D.Portrait.source=P.savedSource or 'auto';P.savedSource=nil
 if P.savedBadges~=nil then D.Ranks.badgeArt=P.savedBadges;P.savedBadges=nil end
 local frame=Sh.Frame();frame:SetScale(1)
 Sh.ApplyBrand();D.Repaint()
 local lb=Pg.Leaderboards;lb.offset=0;lb.selected=nil
 if not fromHide then Sh.Update() end
end

-- /kt visual [horde|alliance|shared|normal|compact|empty|source|badges|close]
function P.Command(arg)
 arg=tostring(arg or ''):lower()
 if arg=='close' or arg=='off' then P.Close();return end
 local change
 if arg=='horde' then change={faction='Horde'} elseif arg=='alliance' then change={faction='Alliance'}
 elseif arg=='shared' then change={faction='Shared'}
 elseif arg=='normal' or arg=='compact' then change={scale=arg}
 elseif arg=='empty' then change={empty=not P.state.empty}
 elseif arg=='art' then change={art=not P.state.art}
 elseif arg=='guild' or arg=='neutral' then change={skin=arg=='guild' and 'guild' or 'neutral'} end
 if not P.Open(change) then return end
 if arg=='source' then P.CycleSource()
 elseif arg=='badges' then D.Ranks.badgeArt=not D.Ranks.badgeArt;Sh.Update();P.Refresh() end
end
