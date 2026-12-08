-- War Room page: PvP leaderboards. World PvP is the flagship board, ordered by world honorable
-- kills and guild-neutral; ranks and insignia are each player's verified PvP rank. Battlegrounds and lifetime honorable kills are
-- plain ranking tables. Values come only from each member's own game
-- Statistics, shared by their client; nothing is estimated or inferred.
local K=KWC
local Kit,S,P,W=K.Kit,K.WarRoomSkin,K.WarRoomPages,K.WarRoom2
local OWNER=S.OWNER
local ART=Kit.MEDIA..'WarRoomClassic\\WorldPvP\\'

local page={id='leaderboards',title='Leaderboards',subtitle='Honorable kills by guildmate - world PvP first.',group='ops'}
local state={board='world',query='',week=nil} -- week: nil = lifetime flagship, else a UTC week key such as 2026-W49
local BOARDS={
 world={label='World PvP',icon='Icon_WorldPvP',heading='World PvP honorable kills',
  title='World PvP Leaderboard',note='Open-world honorable kills. Rank titles are KWC-earned from this board.'},
 battleground={label='Battlegrounds',icon='Icon_Battlegrounds',heading='Battleground honorable kills',
  title='Battleground Kills',note='Honorable kills earned in battlegrounds, kept separate from the world.'},
 lifetime={label='Lifetime HKs',icon='Icon_Lifetime',heading='Lifetime honorable kills',
  title='Lifetime Honorable Kills',note='All-time honorable kills from each character.'},
}
local ORDER={'world','battleground','lifetime'}

-- Row banner tiers follow the player's VERIFIED Warcraft PvP rank and faction, never the HK order (the
-- board is still sorted by world honorable kills). v is the used part of the row art.
local LEGENDARY={row='Row_Legendary',emblem='Emblem_Legendary',v=1,name={1,0.92,0.62},accent={1,0.78,0.25}}
local EPIC={row='Row_Epic',emblem='Emblem_Epic',v=63/64,name={0.96,0.86,1},accent={0.86,0.62,1}}
local ELITE={row='Row_Elite',emblem='Emblem_Elite',v=59/64,name={0.88,0.95,1},accent={0.58,0.82,1}}
local STANDARD={row='Row_Standard',v=1,name={0.93,0.89,0.82},accent={0.76,0.62,0.42}}

local WORLD_ROW,PLAIN_ROW,TAB_W,TAB_H=40,28,170,34
local hostFrame,tabs,hero,bar,boards,sel

-- 1234567 -> "1,234,567"
local function commas(n)
 local text=tostring(math.floor(n))
 while true do
  local replaced,count=text:gsub('^(%-?%d+)(%d%d%d)','%1,%2')
  text=replaced
  if count==0 then return text end
 end
end

-- Row banners: every one of the 14 Warcraft PvP ranks has its own appearance, built from the faction's own
-- plates (Horde copper trim, Alliance gold trim): plate material by rank band (R1-3 plain, R4-6 bronze, R7-9
-- silver, R10-14 gold), a brightness ramp within the band, a per-rank accent colour, and a thin crown rule from
-- R12. The client's rank insignia and the faction title sit on the row. A verified R0 is "Unranked"; an
-- unknown rank looks like R0 and shows no label. The HK position is shown separately.
local WR3='Interface\\AddOns\\KeepersWarCommand\\Media\\WarRoom3\\'
local PLATE={[0]='row_normal','row_normal','row_normal','row_normal','rank_bronze','rank_bronze','rank_bronze','rank_silver','rank_silver','rank_silver','rank_gold','rank_gold','rank_gold','rank_gold','rank_gold'}
local BAND={[0]={0,3},{0,3},{0,3},{0,3},{4,6},{4,6},{4,6},{7,9},{7,9},{7,9},{10,14},{10,14},{10,14},{10,14},{10,14}}
local ACCENT={[0]={0.7,0.68,0.64},{0.72,0.74,0.68},{0.78,0.78,0.66},{0.86,0.8,0.6},{0.84,0.58,0.36},{0.9,0.6,0.34},{0.95,0.64,0.3},
 {0.7,0.76,0.86},{0.78,0.84,0.94},{0.86,0.92,1},{0.95,0.78,0.36},{1,0.82,0.34},{1,0.86,0.42},{1,0.62,0.3},{1,0.45,0.25}}
local NAME_COLOR={Horde={1,0.93,0.85},Alliance={0.92,0.95,1}}
local tierCache={}
local function tierFor(rank,faction)
 local n=(type(rank)=='number' and rank>=0 and rank<=14 and rank%1==0) and rank or nil
 local f=(faction=='Horde' or faction=='Alliance') and faction or 'Shared'
 local id=f..(n and tostring(n) or 'u')
 if not tierCache[id] then
  local r=n or 0
  local lo,hi=BAND[r][1],BAND[r][2]
  local pos=hi>lo and (r-lo)/(hi-lo) or 1
  local b=0.8+0.2*pos
  tierCache[id]={rank=n,key=PLATE[r],row=WR3..f..'\\'..PLATE[r],v=1,tint={b,b,b},name=NAME_COLOR[f] or {0.93,0.9,0.84},accent=ACCENT[r],crown=r>=12}
 end
 return tierCache[id]
end
page.TierFor=tierFor

-- Development fixture: /kt ranks horde|alliance shows every rank 0-14 plus an unknown, as clearly marked
-- demo rows. Never stored, never sent, never mixed with live data.
local FIXTURE_RACE={Horde={'Orc','Tauren','Undead','Troll'},Alliance={'Human','Dwarf','NightElf','Gnome'}}
local FIXTURE_CLASS={'WARRIOR','ROGUE','MAGE','PRIEST','HUNTER','PALADIN','DRUID','WARLOCK','SHAMAN'}
local function fixtureRows()
 local out={}
 local races=FIXTURE_RACE[state.fixture] or FIXTURE_RACE.Horde
 for r=14,-1,-1 do
  local n=r>=0 and r or nil
  out[#out+1]={rank=15-r,name=n and ('Demo Rank '..n) or 'Demo Unknown',value=100000-(14-r)*1000,fixture=true,
   kwc={rank=n and n>=1 and n or nil,status=(n and n>=1) and 'ranked' or n==0 and 'unranked' or 'unknown'},
   identity={race=races[(r%4)+1],class=FIXTURE_CLASS[(r%9)+1],sex=2,rank=n,level=60}}
 end
 return out
end
local function weeklyActive() return state.board=='world' and state.week~=nil and not state.fixture end
local function rows()
 if state.fixture then return fixtureRows() end
 local out={}
 local data=weeklyActive() and (K.PvP.WeeklyRankings(state.week) or {}) or K.PvP.Rankings(state.board) or {}
 for i,r in ipairs(data) do
  if P.Matches(r.name,state.query) then out[#out+1]={rank=r.value~=nil and i or nil,name=r.name,value=r.value,at=r.snapshot and r.snapshot.at,status=r.status,weekly=weeklyActive() or nil} end
 end
 -- World board: attach each member's KWC-earned rank (capped ladder from world honorable-kill position).
 if state.board=='world' and not weeklyActive() and K.PvP.CompetitiveRanks then
  local _,byName=K.PvP.CompetitiveRanks()
  for _,r in ipairs(out) do local c=byName and byName[tostring(r.name):lower()];if c then r.kwc={rank=c.rank,status=c.rankStatus,position=c.position} end end
 end
 return out
end
-- Weekly archive selector: retained weekly observations are partial by nature (no backfill, no census).
local function weekList()
 local out={}
 local seen={}
 local info=K.PvP.WeeklyInfo and K.PvP.WeeklyInfo()
 if info then out[1]={week=info.week,current=true};seen[info.week]=true end
 for _,p in ipairs(K.PvP.AvailableWeeklyPeriods and K.PvP.AvailableWeeklyPeriods() or {}) do
  if not seen[p.week] then out[#out+1]={week=p.week,current=p.current};seen[p.week]=true end
 end
 table.sort(out,function(a,b) return a.week>b.week end)
 return out
end
local function weekIndex(list) for i,p in ipairs(list) do if p.week==state.week then return i end end end
local function weekLabel()
 if not state.week then return '' end
 local info=K.PvP.WeeklyInfo and K.PvP.WeeklyInfo(state.week)
 if info and info.archived then return state.week..'   ARCHIVED  -  PARTIAL RETAINED DATA' end
 return state.week..'   THIS WEEK  -  PARTIAL (FROM FIRST SAMPLE SEEN)'
end
local function isMe(name)
 local me=K.PvP.PlayerName and K.PvP.PlayerName()
 return me and P.Lower(name)==P.Lower(me)
end
local function mineIndex(data)
 for i,r in ipairs(data or {}) do if isMe(r.name) then return i end end
end
local function color(fs,c) fs:SetTextColor(c[1],c[2],c[3],1) end
local function shadow(fs) if fs.SetShadowOffset then fs:SetShadowOffset(1,-1);fs:SetShadowColor(0,0,0,1) end end
-- Shared portrait component: race face + class badge when both are verified, class or race alone
-- when only one is, an initial tile when neither is. Identity is verified data only.
local FACE=30
local function buildFace(row,x)
 row.portrait=K.Design.Portrait.Build(row,FACE);row.portrait:SetPoint('LEFT',row,'LEFT',x,0)
end
local function fillFace(row,name,identity)
 local PT=K.Design.Portrait
 row.identity=identity or PT.AnyIdentity(name)
 row.portrait:Set(row.identity,name)
end

-- Three horizontal slices of one texture: end caps keep their proportions and
-- only the plain middle stretches. capL/capR are source pixels.
local function slices(frame,layer,sub)
 local t={}
 for i=1,3 do t[i]=frame:CreateTexture(nil,layer,nil,sub) end
 t[1]:SetPoint('TOPLEFT');t[1]:SetPoint('BOTTOMLEFT')
 t[3]:SetPoint('TOPRIGHT');t[3]:SetPoint('BOTTOMRIGHT')
 t[2]:SetPoint('TOPLEFT',t[1],'TOPRIGHT');t[2]:SetPoint('BOTTOMRIGHT',t[3],'BOTTOMLEFT')
 return t
end
local function fitSlices(t,file,capL,capR,srcW,srcH,width,height,v)
 local scale=height/srcH
 local left=math.max(1,capL*scale)
 local right=math.max(1,math.min(capR*scale,width*0.45))
 -- A narrow frame shows less of the right cap rather than squashing it.
 local u2=1-(right/scale)/srcW
 local u1=capL/srcW
 local middleEnd=1-capR/srcW
 if t.file~=file then
  local full=file:find('^Interface') and file or ART..file
  for i=1,3 do t[i]:SetTexture(full) end
  t.file=file
 end
 t[1]:SetWidth(left);t[3]:SetWidth(right)
 t[1]:SetTexCoord(0,u1,0,v);t[2]:SetTexCoord(u1,middleEnd,0,v);t[3]:SetTexCoord(u2,1,0,v)
end

local function rowTooltip(row)
 Kit.Tooltip(row,function(self) return self.item and P.Who(self.item.name) end,function(self)
  local r=self.item
  if not r then return end
  local lines={}
  if self.rankTitle then lines[#lines+1]='KWC rank: '..self.rankTitle..(self.kwcInfo and self.kwcInfo.position and ('  (world HK position #'..self.kwcInfo.position..')') or '') end
  if self.honorTitle then lines[#lines+1]='Honor rank (game): '..self.honorTitle end
  if r.rank then lines[#lines+1]='Rank #'..r.rank end
  local idLines=K.Design.Portrait.Lines(self.identity)
  for _,l in ipairs(idLines) do lines[#lines+1]=l end
  lines[#lines+1]=r.value~=nil and (commas(r.value)..' '..BOARDS[state.board].heading) or 'Awaiting Stats'
  if r.at and r.at>0 then lines[#lines+1]='Shared '..Kit.Age(r.at)..(r.status=='Stale' and ' (stale)' or '') end
  return table.concat(lines,'\n')
 end)
end

-- The standard (rank 6+) row art, shared with the Dashboard activity feed.
function P.StandardRowArt(row,width,height)
 row.art=row.art or slices(row,'BACKGROUND',1)
 fitSlices(row.art,STANDARD.row,48,364,1024,64,width,height,STANDARD.v)
end

-- World PvP flagship row.
local function buildWorld(row)
 row.art=slices(row,'BACKGROUND',1)
 row.glow=row:CreateTexture(nil,'BORDER');row.glow:SetPoint('TOPLEFT',5,-4);row.glow:SetPoint('BOTTOMRIGHT',-5,4)
 row.glow:SetColorTexture(1,0.9,0.7,0.10);row.glow:Hide()
 row.emblem=row:CreateTexture(nil,'ARTWORK');row.emblem:SetSize(34,34);row.emblem:SetPoint('LEFT',8,0)
 row.rank=Kit.Text(row,OWNER,'display',17,'text');row.rank:SetPoint('LEFT',46,0);row.rank:SetWidth(48);row.rank:SetJustifyH('CENTER');shadow(row.rank)
 row.name=Kit.Text(row,OWNER,'display',15,'text');row.name:SetJustifyH('LEFT');shadow(row.name)
 row.sub=Kit.Text(row,OWNER,'narrow',11,'muted');row.sub:SetJustifyH('LEFT');shadow(row.sub)
 buildFace(row,98)
 -- PvP rank title: its own column between the name and the HK count, vertically centred.
 row.title=Kit.Text(row,OWNER,'narrow',14,'muted');row.title:SetJustifyH('LEFT');shadow(row.title)
 row.crownTop=row:CreateTexture(nil,'OVERLAY');row.crownTop:SetPoint('TOPLEFT',row,'TOPLEFT',6,-3);row.crownTop:SetPoint('TOPRIGHT',row,'TOPRIGHT',-6,-3);row.crownTop:SetHeight(1);row.crownTop:Hide()
 row.crownBottom=row:CreateTexture(nil,'OVERLAY');row.crownBottom:SetPoint('BOTTOMLEFT',row,'BOTTOMLEFT',6,3);row.crownBottom:SetPoint('BOTTOMRIGHT',row,'BOTTOMRIGHT',-6,3);row.crownBottom:SetHeight(1);row.crownBottom:Hide()
 row.val=Kit.Text(row,OWNER,'narrow',20,'text');row.val:SetJustifyH('RIGHT');shadow(row.val)
 function row:FitColumns()
  local width=self:GetWidth()
  if width<=0 then width=620 end
  local tier=self.tier or STANDARD
  fitSlices(self.art,tier.row,20,20,512,64,width,WORLD_ROW,tier.v)
  local valueW=math.floor(Kit.Clamp(width*0.22,84,130))
  local titleW=width>=560 and math.min(170,math.floor(width*0.2)) or 0
  self.titleW=titleW
  local textW=math.max(24,width-136-valueW-30-(titleW>0 and titleW+10 or 0))
  self.title:ClearAllPoints();self.title:SetShown(titleW>0)
  if titleW>0 then self.title:SetPoint('RIGHT',self,'RIGHT',-(18+valueW+12),0);self.title:SetWidth(titleW) end
  self.val:ClearAllPoints();self.val:SetPoint('RIGHT',self,'RIGHT',-18,0);self.val:SetWidth(valueW)
  local twoLines=self.sub:IsShown()
  self.name:ClearAllPoints();self.name:SetPoint('LEFT',self,'LEFT',136,twoLines and 7 or 0);self.name:SetWidth(textW)
  self.sub:ClearAllPoints();self.sub:SetPoint('LEFT',self,'LEFT',136,-9);self.sub:SetWidth(textW)
 end
 row:HookScript('OnSizeChanged',row.FitColumns)
 row:SetScript('OnEnter',function(self) self.glow:Show() end)
 row:SetScript('OnLeave',function(self) self.glow:Hide() end)
 rowTooltip(row)
 P.RightClickName(row,function(self) return self.item and self.item.name end)
end
local function fillWorld(row,r)
  -- Official PvP rank insignia and title: only from a verified rank (guild profile or the local player), never from HK order.
 local PT,Rk=K.Design.Portrait,K.Design.Ranks
 local ident=r.identity or PT.AnyIdentity(r.name)
 -- Banner, insignia and title come from the KWC-earned rank; the game's own honor rank stays separate (tooltip).
 local kwc=r.kwc
 local rank=kwc and (kwc.status=='ranked' and kwc.rank or kwc.status=='unranked' and 0 or nil) or nil
 row.honorRank=ident and Rk.Normalize(ident.rank)
 row.kwcInfo=kwc
 local faction=Rk.Faction(PT.Resolve(ident and ident.race,nil).faction) or Rk.Faction(UnitFactionGroup and UnitFactionGroup('player'))
 local tier=tierFor(rank,faction)
 row.tier=tier
 local badge=rank and Rk.BadgeTexture(rank)
 if badge then row.emblem:SetTexture(badge);row.emblem:SetSize(30,30);row.emblem:Show() else row.emblem:Hide() end
 row.rankTitle=rank and rank>=1 and Rk.Title(rank,faction) or nil
 row.honorTitle=row.honorRank and row.honorRank>=1 and Rk.Title(row.honorRank,faction) or nil
 -- banner appearance: rank tint, crown rule from R12
 for i=1,3 do row.art[i]:SetVertexColor(tier.tint[1],tier.tint[2],tier.tint[3],1) end
 row.crownTop:SetShown(tier.crown);row.crownBottom:SetShown(tier.crown)
 if tier.crown then for _,t in ipairs({row.crownTop,row.crownBottom}) do t:SetColorTexture(tier.accent[1],tier.accent[2],tier.accent[3],0.9) end end
 row.rank:SetText(r.rank and ('#'..r.rank) or '-')
 fillFace(row,r.name,ident)
 row.name:SetText(P.Who(r.name)..(isMe(r.name) and '  (you)' or ''))
 local rankText=row.rankTitle or (rank==0 and 'Unranked' or '')
 row.title:SetText(rankText)
 local rw0=row:GetWidth();local compactTitle=rw0>0 and rw0<560
 local note=compactTitle and rankText:upper() or ''
 if r.fixture then note='DEMO'..(note~='' and ('  '..note) or '') end
 if r.status=='Stale' then note=note..(note~='' and '  -  ' or '')..'STALE' end
 row.sub:SetText(note);row.sub:SetShown(note~='')
 row.val:SetText(r.value~=nil and commas(r.value) or 'Awaiting Stats')
 Kit.SetFont(row.val,S.theme.fonts and S.theme.fonts.narrow or 'narrow',r.value~=nil and 20 or 12)
 color(row.rank,tier.accent);color(row.name,tier.name);color(row.sub,tier.accent);color(row.title,rank and rank>=1 and tier.accent or {0.62,0.58,0.52})
 color(row.val,r.value~=nil and tier.name or STANDARD.accent)
 row:FitColumns()
end

-- Secondary boards: a plain ranking table.
local function buildPlain(row)
 row.bg=Kit.Fill(row,OWNER,'surface')
 row.rank=S.Text(row,'body','faint');row.rank:SetPoint('LEFT',10,0);row.rank:SetWidth(46)
 buildFace(row,62)
 row.name=S.Text(row,'body','text');row.name:SetJustifyH('LEFT');row.name:SetPoint('LEFT',100,0)
 row.val=Kit.Text(row,OWNER,'narrow',15,'text');row.val:SetPoint('RIGHT',-14,0);row.val:SetJustifyH('RIGHT')
 row.stale=S.Text(row,'small','faint');row.stale:SetPoint('RIGHT',row.val,'LEFT',-10,0);row.stale:SetWidth(64);row.stale:SetJustifyH('RIGHT');row.stale:SetText('stale')
 local rule=Kit.Rule(row,OWNER,'lineSoft',true,1,0.6);rule:SetPoint('BOTTOMLEFT');rule:SetPoint('BOTTOMRIGHT')
 function row:FitColumns()
  local width=self:GetWidth()
  if width<=0 then width=620 end
  local valueW=math.floor(Kit.Clamp(width*0.22,84,130))
  self.val:SetWidth(valueW)
  self.name:SetWidth(math.max(24,width-100-valueW-76))
 end
 row:HookScript('OnSizeChanged',row.FitColumns)
 function row:UpdateClassicStyle(index)
  self.index=index
  Kit.Paint(self.bg,OWNER,self.hovered and 'hover' or index and index%2==0 and 'raised' or 'surface','fill')
 end
 row:SetScript('OnEnter',function(self) self.hovered=true;self:UpdateClassicStyle(self.index) end)
 row:SetScript('OnLeave',function(self) self.hovered=nil;self:UpdateClassicStyle(self.index) end)
 rowTooltip(row)
 P.RightClickName(row,function(self) return self.item and self.item.name end)
end
local function fillPlain(row,r)
 row.designated=false
 local mine=isMe(r.name)
 row.rank:SetText(r.rank and ('#'..r.rank) or '-')
 fillFace(row,r.name)
 row.name:SetText(P.Who(r.name)..(mine and '  (you)' or ''))
 row.val:SetText(r.value~=nil and commas(r.value) or 'Awaiting Stats')
 if r.weekly then row.stale:SetText(r.status=='Baseline unknown' and 'no baseline' or 'partial');row.stale:SetShown(true)
 else row.stale:SetText('stale');row.stale:SetShown(r.status=='Stale') end
 Kit.Paint(row.name,OWNER,mine and 'accentText' or 'text','text')
 Kit.Paint(row.val,OWNER,r.value~=nil and 'text' or 'faint','text')
 row:FitColumns()
end

-- Textured board tabs. Same segs/Update shape as S.Segmented.
local function buildTabs(parent)
 local f=CreateFrame('Frame',nil,parent)
 f:SetHeight(TAB_H);f.segs={}
 for i,value in ipairs(ORDER) do
  local b=CreateFrame('Button',nil,f)
  b:SetSize(TAB_W,TAB_H);b:SetPoint('TOPLEFT',f,'TOPLEFT',(i-1)*(TAB_W+6),0)
  b.value=value
  b.art=slices(b,'BACKGROUND',1)
  b.icon=b:CreateTexture(nil,'ARTWORK');b.icon:SetSize(24,24);b.icon:SetPoint('LEFT',14,0);b.icon:SetTexture(ART..BOARDS[value].icon)
  b.text=Kit.Text(b,OWNER,'display',13,'text');b.text:SetPoint('LEFT',b,'LEFT',44,0);b.text:SetWidth(TAB_W-54);b.text:SetText(BOARDS[value].label);shadow(b.text)
  b:SetScript('OnClick',function()
   if state.board~=value then Kit.ClickSound('tab');state.board=value;page:Update() end
  end)
  b:SetScript('OnEnter',function(self) self.hovered=true;f:Update() end)
  b:SetScript('OnLeave',function(self) self.hovered=nil;self.pressed=nil;f:Update() end)
  b:SetScript('OnMouseDown',function(self) self.pressed=true;f:Update() end)
  b:SetScript('OnMouseUp',function(self) self.pressed=nil;f:Update() end)
  f.segs[i]=b
 end
 function f:Update()
  for _,b in ipairs(self.segs) do
   local on=state.board==b.value
   b.state=on and 'Tab_Selected' or b.pressed and 'Tab_Active' or b.hovered and 'Tab_Hover' or 'Tab_Inactive'
   fitSlices(b.art,b.state,32,32,256,64,TAB_W,TAB_H,62/64)
   color(b.text,on and {1,0.92,0.66} or b.hovered and STANDARD.name or {0.72,0.68,0.61})
   b.icon:SetAlpha(on and 1 or 0.7)
  end
 end
 return f
end

-- Hero strip: baked-title art on World PvP (never both pieces, no live title on
-- top of it); a small crest and live heading elsewhere. Art keeps its aspect.
local function buildHero(parent)
 local f=CreateFrame('Frame',nil,parent)
 f.plate=slices(f,'BACKGROUND',1)
 f.art=f:CreateTexture(nil,'BACKGROUND',nil,2);f.art:SetPoint('TOPRIGHT',f,'TOPRIGHT',-2,0)
 f.title=Kit.Text(f,OWNER,'display',22,'text');f.title:SetJustifyH('LEFT');shadow(f.title)
 f.note=S.Text(f,'small','muted');f.note:SetJustifyH('LEFT');shadow(f.note)
 return f
end
-- Faction-appropriate header: the faction's own plate with the existing textless Horde or Alliance scene
-- fading in from the right. Title and subtitle are live text (the actual guild name, never a baked one).
local function guildName()
 local ok,name
 if GetGuildInfo then ok,name=pcall(GetGuildInfo,'player') end
 if ok and type(name)=='string' and name~='' and not (issecretvalue and issecretvalue(name)) then return name end
end
local HERO_H=56
local function layout()
 if not hero then return end
 local width=hostFrame:GetWidth()
 if width<=0 then width=660 end
 local board=BOARDS[state.board]
 hero:SetHeight(HERO_H)
 local faction=UnitFactionGroup and UnitFactionGroup('player')
 local f=(faction=='Horde' or faction=='Alliance') and faction or 'Shared'
 fitSlices(hero.plate,WR3..f..'\\leaderboards_header',20,20,512,64,width,HERO_H,1)
 local scene=(faction=='Alliance' and 'AllianceHeader') or (faction=='Horde' and 'HordeHeader') or nil
 hero.art:SetShown(scene~=nil and width>=560)
 if scene then hero.art:SetTexture(Kit.MEDIA..scene);hero.art:SetSize(512,HERO_H) end
 local g=guildName()
 hero.title:ClearAllPoints();hero.title:SetPoint('TOPLEFT',hero,'TOPLEFT',22,-8);hero.title:SetWidth(math.max(1,width-60));hero.title:SetText(board.title)
 hero.note:ClearAllPoints();hero.note:SetPoint('TOPLEFT',hero,'TOPLEFT',22,-34);hero.note:SetWidth(math.max(1,width-60))
 hero.note:SetText(weeklyActive() and 'Weekly honorable kills observed by KWC (UTC Monday to Sunday). Not a complete guild census and not backfilled; the lifetime ranking is the flagship.' or state.fixture and ('DEMO FIXTURE ('..state.fixture..'): ranks 0-14, not live data') or (((state.board=='world' and g) and (g..'  -  ') or '')..board.note))
end

local function buildBoard(host,anchor,id,rowHeight,gap,build,fill)
 local list=Kit.List(host,rowHeight,gap,build,fill)
 local heading=P.ListHeading(host,list,anchor,id=='weekly' and 'Weekly honorable kills' or BOARDS[id].heading)
 Kit.Paint(list.thumb,OWNER,'line','fill')
 list.empty=P.Hero(list,{art='heroTrophy',headline='No scores shared yet',body='Guildmates appear after their client shares a valid honor total.'})
 list.empty:SetAllPoints(list)
 list.heading=heading
 return list
end

-- Development fixture switch: nil/'off' returns to live data.
function page.Fixture(faction)
 if faction=='Horde' or faction=='Alliance' then state.fixture=faction else state.fixture=nil end
 state.board='world'
 if page.ready~=false and boards then page:Update() end
end
function page.Build(self,host)
 hostFrame=host
 tabs=buildTabs(host);tabs:SetPoint('TOPLEFT');tabs:SetPoint('TOPRIGHT')
 hero=buildHero(host);hero:SetPoint('TOPLEFT',tabs,'BOTTOMLEFT',0,-6);hero:SetPoint('RIGHT',host,'RIGHT',0,0);hero:SetHeight(56)
 bar=P.Toolbar(host,{search=function(t) state.query=t;if boards then for _,list in pairs(boards) do list.offset=0 end;self:Update() end end,searchHint='Search guildmates',
  action='Refresh my stats',onAction=function() K.PvP.RefreshMyStats();self:Update() end,actionWidth=160,
  secondary='Show my rank',onSecondary=function() page.ShowMine() end,secondaryWidth=130})
 -- Period selector (World PvP tab only): Lifetime (flagship) or the weekly archive with week navigation.
 sel=CreateFrame('Frame',nil,host);sel:SetHeight(30)
 sel:SetPoint('TOPLEFT',hero,'BOTTOMLEFT',0,-6);sel:SetPoint('TOPRIGHT',hero,'BOTTOMRIGHT',0,-6)
 sel.lifetime=S.Button(sel,'Lifetime','secondary',function() if state.week then state.week=nil;page:Update() end end,96,28,true);sel.lifetime:SetPoint('LEFT',0,0)
 sel.weekly=S.Button(sel,'Weekly','secondary',function() if not state.week then local l=weekList();state.week=l[1] and l[1].week or nil;page:Update() end end,96,28,true);sel.weekly:SetPoint('LEFT',sel.lifetime,'RIGHT',6,0)
 sel.older=S.Button(sel,'<','secondary',function() local l=weekList();local i=weekIndex(l);if i and l[i+1] then state.week=l[i+1].week;page:Update() end end,32,28);sel.older:SetPoint('LEFT',sel.weekly,'RIGHT',14,0)
 sel.newer=S.Button(sel,'>','secondary',function() local l=weekList();local i=weekIndex(l);if i and l[i-1] then state.week=l[i-1].week;page:Update() end end,32,28);sel.newer:SetPoint('LEFT',sel.older,'RIGHT',4,0)
 sel.label=S.Text(sel,'kicker','warn');sel.label:SetPoint('LEFT',sel.newer,'RIGHT',12,0);sel.label:SetPoint('RIGHT',sel,'RIGHT',0,0);sel.label:SetJustifyH('LEFT')
 sel.older.tipBody='Older retained week';sel.newer.tipBody='Newer week'
 bar:ClearAllPoints();bar:SetPoint('TOPLEFT',sel,'BOTTOMLEFT',0,-6);bar:SetPoint('TOPRIGHT',sel,'BOTTOMRIGHT',0,-6)
 boards={
  world=buildBoard(host,bar,'world',WORLD_ROW,2,buildWorld,fillWorld),
  battleground=buildBoard(host,bar,'battleground',PLAIN_ROW,1,buildPlain,fillPlain),
  lifetime=buildBoard(host,bar,'lifetime',PLAIN_ROW,1,buildPlain,fillPlain),
  weekly=buildBoard(host,bar,'weekly',PLAIN_ROW,1,buildPlain,fillPlain),
 }
 self.tabs,self.hero,self.bar,self.boards,self.selector=tabs,hero,bar,boards,sel
 host:HookScript('OnSizeChanged',layout)
end
function page.Update(self)
 if not boards then return end
 tabs:Update()
 layout()
 local weekly=weeklyActive()
 local isWorld=state.board=='world' and not state.fixture
 sel:SetShown(isWorld)
 bar:ClearAllPoints()
 if isWorld then bar:SetPoint('TOPLEFT',sel,'BOTTOMLEFT',0,-6);bar:SetPoint('TOPRIGHT',sel,'BOTTOMRIGHT',0,-6)
 else bar:SetPoint('TOPLEFT',hero,'BOTTOMLEFT',0,-8);bar:SetPoint('TOPRIGHT',hero,'BOTTOMRIGHT',0,-8) end
 if isWorld then
  sel.lifetime:SetSelected(not weekly);sel.weekly:SetSelected(weekly)
  local l=weekList();local i=weekly and weekIndex(l)
  sel.older:SetShown(weekly);sel.newer:SetShown(weekly);sel.label:SetShown(weekly)
  if weekly then
   sel.older:SetEnabledState(i~=nil and l[i+1]~=nil,'No older retained week');sel.newer:SetEnabledState(i~=nil and l[i-1]~=nil,'Already the newest week')
   sel.label:SetText(weekLabel())
  end
 end
 for id,list in pairs(boards) do
  local on=(id=='weekly' and weekly) or (id==state.board and not (id=='world' and weekly))
  list:SetShown(on);list.heading:SetShown(on)
 end
 local list=weekly and boards.weekly or boards[state.board]
 if state.query~='' then list.empty:Set('No guildmate matches that search','Clear the search box to see the whole board.')
 elseif weekly then list.empty:Set('No retained observations for '..tostring(state.week),'KWC keeps weekly honorable-kill deltas only from native counter samples it observed. Nothing is backfilled, so earlier weeks can be empty or partial.')
 else list.empty:Set('No scores shared yet','Guildmates appear after their client shares a valid honor total.') end
 list:SetData(rows())
 local mine=mineIndex(list.data)
 bar.secondary:SetEnabledState(mine~=nil,state.query~='' and 'Your row is hidden by the search.' or 'You have no row on this board yet.')
 local row=mine and list.data[mine]
 bar.secondary.tipBody=row and (row.rank and ('You are #'..row.rank..' of '..#list.data..'.') or 'Your score has not arrived yet.') or nil
end
-- Scroll the current board so your own row is in view.
function page.ShowMine()
 local list=boards and ((weeklyActive() and boards.weekly) or boards[state.board])
 local index=list and mineIndex(list.data)
 if index then list:ScrollTo(math.max(1,index-2)) end
end
W.Register(page)
