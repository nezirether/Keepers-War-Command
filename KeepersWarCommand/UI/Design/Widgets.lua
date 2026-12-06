-- Reusable KWC 3.0 widgets built on K.Design tokens. Each widget exposes a
-- `state` table describing what it currently shows, so layouts and tests can
-- verify behaviour without a game client. Widgets never touch SavedVariables
-- and take plain data tables (see docs/kwc3/UI_FRAMEWORK.md for the shapes).
local K=KWC
local D=K.Design or {};K.Design=D
local W={}
D.Widgets=W
D.Nav={}
D.Layout={}

local function color(role) return D.Color(role) end
local function paintTex(tex,c)
 if tex and tex.SetColorTexture then tex:SetColorTexture(c[1],c[2],c[3],c[4] or 1) end
 tex.kwcColor=c
end
local function setFont(fs,size,face)
 if K.Kit and K.Kit.SetFont then K.Kit.SetFont(fs,face or 'body',size)
 elseif fs.SetFont then fs:SetFont(_G.STANDARD_TEXT_FONT or 'Fonts\\FRIZQT__.TTF',size,'') end
end
local function text(parent,size,role,face,layer)
 local fs=parent:CreateFontString(nil,layer or 'OVERLAY')
 setFont(fs,size,face)
 fs.kwcRole=role or 'text'
 local c=color(fs.kwcRole);if fs.SetTextColor then fs:SetTextColor(c[1],c[2],c[3],c[4] or 1) end
 D.OnSkinChange(fs,function()
  local n=color(fs.kwcRole);if fs.SetTextColor then fs:SetTextColor(n[1],n[2],n[3],n[4] or 1) end
 end)
 return fs
end
local function fill(parent,role,layer)
 local t=parent:CreateTexture(nil,layer or 'BACKGROUND')
 t.kwcRole=role
 paintTex(t,color(role))
 D.OnSkinChange(t,function() paintTex(t,color(t.kwcRole)) end)
 return t
end
-- Show a skin texture if the active skin has one, otherwise a flat colour.
local function skinned(parent,key,flatRole,layer)
 local t=parent:CreateTexture(nil,layer or 'BACKGROUND')
 local function paint()
  local path=D.Texture(key)
  t.kwcPath=path;t.kwcKey=key
  if path and t.SetTexture then t:SetTexture(path);if t.SetVertexColor then t:SetVertexColor(1,1,1,1) end;t.kwcFlat=nil
  else paintTex(t,color(flatRole));t.kwcFlat=flatRole end
 end
 paint();D.OnSkinChange(t,paint)
 return t
end
W.text,W.fill,W.skinned=text,fill,skinned

local function frame(parent,w,h)
 local f=CreateFrame('Frame',nil,parent)
 f:SetSize(w,h)
 f.state={}
 return f
end

---------------------------------------------------------------- navigation
-- Page keys match the existing War Room pages so the shell can adopt this
-- model directly. Raid Tools and Guild LFG are retired (E12) and absent.
D.Nav.Groups={
 {key='warroom',label='War Room',items={
  {key='dashboard',label='Dashboard'},{key='leaderboards',label='Leaderboards'},{key='pvp',label='World PvP'},{key='rivalries',label='Guild Rivalries'},
  {key='bounties',label='Bounty Board'},{key='cta',label='Calls to Arms'},{key='records',label='Guild Records'}}},
 {key='support',label='Guild Support',items={{key='services',label='Guild Services'}}},
 {key='advanced',label='Advanced',items={{key='alerts',label='Alerts'},{key='settings',label='Settings'}}},
}
function D.Nav.Find(key)
 for _,g in ipairs(D.Nav.Groups) do for _,item in ipairs(g.items) do if item.key==key then return item,g end end end
end
-- badges: {bounties=21}. Returns a flat row list with headers for layout and tests.
function D.Nav.Rows(active,badges)
 local rows={}
 for _,g in ipairs(D.Nav.Groups) do
  rows[#rows+1]={header=true,label=g.label:upper()}
  for _,item in ipairs(g.items) do
   rows[#rows+1]={key=item.key,label=item.label,active=(item.key==active),badge=badges and tonumber(badges[item.key]) or nil}
  end
 end
 return rows
end

function W.NavList(parent,onSelect,width)
 local f=frame(parent,width or D.size.navWidth,320)
 f.buttons={};f.headers={}
 function f:Refresh(active,badges)
  local rows=D.Nav.Rows(active,badges)
  local y=0;local bi,hi=0,0
  for _,row in ipairs(rows) do
   if row.header then
    hi=hi+1
    local h=self.headers[hi] or text(self,D.type.kicker,'faint','narrow');self.headers[hi]=h
    h:ClearAllPoints();h:SetPoint('TOPLEFT',self,'TOPLEFT',8,-y-6);h:SetText(row.label);h:Show()
    y=y+26
   else
    bi=bi+1
    local b=self.buttons[bi]
    if not b then
     b=CreateFrame('Button',nil,self);b:SetSize(self:GetWidth(),34)
     b.bg=skinned(b,'navActive','selected','BACKGROUND');b.label=text(b,D.type.body,'text','body');b.badge=text(b,D.type.small,'gold','body')
     b.label:SetPoint('LEFT',b,'LEFT',12,0);b.badge:SetPoint('RIGHT',b,'RIGHT',-10,0)
     b:SetScript('OnClick',function() if onSelect then onSelect(b.key) end end)
     self.buttons[bi]=b
    end
    b.key=row.key;b:ClearAllPoints();b:SetPoint('TOPLEFT',self,'TOPLEFT',0,-y);b:Show()
    b.label:SetText(row.label);b.badge:SetText(row.badge and tostring(row.badge) or '')
    if row.active then b.bg:Show() else b.bg:Hide() end
    b.kwcActive=row.active
    y=y+36
   end
  end
  for i=bi+1,#self.buttons do self.buttons[i]:Hide() end
  for i=hi+1,#self.headers do self.headers[i]:Hide() end
  self.state={active=active,count=bi,height=y}
  self:SetHeight(y)
 end
 return f
end

------------------------------------------------------------------- branding
function W.Crest(parent,size)
 size=size or 44
 local f=frame(parent,size,size)
 f.bg=fill(f,'panel','BACKGROUND');f.bg:SetAllPoints(f)
 f.art=f:CreateTexture(nil,'ARTWORK');f.art:SetAllPoints(f)
 f.border=f:CreateTexture(nil,'OVERLAY');f.border:SetAllPoints(f)
 function f:SetBrand(brand)
  local crest=brand and brand.crest or {kind='shield'}
  local kind=crest.kind
  self.state={kind=kind}
  if kind=='tabard' and type(_G.SetLargeGuildTabardTextures)=='function' then
   -- Blizzard fills the three layers from the player's own guild tabard.
   local ok=pcall(_G.SetLargeGuildTabardTextures,'player',self.art,self.bg,self.border)
   if ok then self.state.rendered=true;return end
   kind='shield';self.state.kind='shield';self.state.fallback='tabard call failed'
  elseif kind=='tabard' then
   kind='shield';self.state.kind='shield';self.state.fallback='tabard API unavailable'
  end
  if kind=='pack' and D.Texture('crest') then
   self.art:SetTexture(D.Texture('crest'));self.art.kwcPath=D.Texture('crest');self.state.rendered=true
  else
   if kind=='pack' then self.state.kind='shield';self.state.fallback='pack art unavailable' end
   paintTex(self.art,color(crest.faction=='Horde' and 'danger' or 'gold'))
   self.state.rendered=true
  end
 end
 return f
end

-- Title area: "<Guild> War Room" plus crest, bound to the resolved brand.
function W.ShellHeader(parent,width)
 local f=frame(parent,width or 420,60)
 f.crest=W.Crest(f,44);f.crest:SetPoint('LEFT',f,'LEFT',8,0)
 f.kicker=text(f,D.type.kicker,'faint','narrow');f.kicker:SetPoint('TOPLEFT',f.crest,'TOPRIGHT',10,-4)
 f.title=text(f,D.type.title,'text','display');f.title:SetPoint('TOPLEFT',f.kicker,'BOTTOMLEFT',0,-2)
 function f:SetBrand(brand)
  self.crest:SetBrand(brand)
  self.kicker:SetText(brand.guild and brand.guild:upper() or 'KEEPERS WAR COMMAND')
  self.title:SetText(brand.guild and 'War Room' or brand.title)
  self.state={title=brand.title,guild=brand.guild,skin=brand.skin,crest=self.crest.state.kind}
 end
 return f
end

--------------------------------------------------------------------- portrait
function W.Portrait(parent,sizeKey)
 local px=D.size.portrait[sizeKey or 'm'] or D.size.portrait.m
 local f=frame(parent,px,px)
 f.ring=fill(f,'gold','BACKGROUND');f.ring:SetAllPoints(f)
 f.face=fill(f,'row','BORDER');f.face:SetPoint('TOPLEFT',f,'TOPLEFT',2,-2);f.face:SetPoint('BOTTOMRIGHT',f,'BOTTOMRIGHT',-2,2)
 f.race=f:CreateTexture(nil,'ARTWORK');f.race:SetAllPoints(f.face)
 f.abbr=text(f,math.max(9,math.floor(px*0.32)),'text','body');f.abbr:SetPoint('CENTER',f,'CENTER',0,0)
 local bp=math.max(10,math.floor(px*0.4))
 f.badge=frame(f,bp,bp);f.badge:SetPoint('BOTTOMRIGHT',f,'BOTTOMRIGHT',2,-2)
 f.badge.bg=fill(f.badge,'row','BACKGROUND');f.badge.bg:SetAllPoints(f.badge)
 f.badge.icon=f.badge:CreateTexture(nil,'ARTWORK');f.badge.icon:SetAllPoints(f.badge)
 f.badge.letter=text(f.badge,math.max(8,math.floor(bp*0.62)),'ink','body');f.badge.letter:SetPoint('CENTER')
 function f:Set(race,class,sex)
  local r=D.Portrait.Resolve(race,class,sex)
  self.state={race=r.race,class=r.class,abbr=r.raceAbbr,classAbbr=r.classAbbr,complete=r.complete,
   raceAtlas=r.raceAtlas,raceTemp=r.raceTemp,sexKnown=r.sexKnown,raceArt=(r.raceCoords~=nil or r.raceAtlas~=nil or r.raceTemp~=nil),classArt=r.classCoords~=nil,classColor=r.classColor,describe=D.Portrait.Describe(race,class)}
  if r.raceAtlas then
   self.race:SetAtlas(r.raceAtlas);self.race:SetTexCoord(0,1,0,1)
   self.race:Show();self.abbr:Hide()
  elseif r.raceTemp then
   self.race:SetTexture(r.raceTemp);self.race:SetTexCoord(0.08,0.92,0.08,0.92)
   self.race:Show();self.abbr:Hide()
  elseif r.raceCoords then
   self.race:SetTexture(D.Portrait.raceTexture);self.race:SetTexCoord(r.raceCoords[1],r.raceCoords[2],r.raceCoords[3],r.raceCoords[4])
   self.race:Show();self.abbr:Hide()
  else
   self.race:Hide();self.abbr:SetText(r.raceAbbr);self.abbr:Show()
  end
  if r.classColor then paintTex(self.badge.bg,r.classColor) else paintTex(self.badge.bg,color('faint')) end
  if r.classCoords then
   self.badge.icon:SetTexture(D.Portrait.classTexture);self.badge.icon:SetTexCoord(r.classCoords[1],r.classCoords[2],r.classCoords[3],r.classCoords[4])
   self.badge.icon:Show();self.badge.letter:Hide()
  else
   self.badge.icon:Hide();self.badge.letter:SetText(r.classAbbr);self.badge.letter:Show()
  end
 end
 f:Set(nil,nil)
 return f
end

function W.RankBadge(parent)
 local f=frame(parent,120,16)
 f.chip=fill(f,'frame','BACKGROUND');f.chip:SetPoint('TOPLEFT',f,'TOPLEFT',0,0);f.chip:SetSize(26,16)
 f.label=text(f,D.type.rank,'gold','narrow');f.label:SetPoint('CENTER',f.chip,'CENTER',0,0)
 f.icon=f:CreateTexture(nil,'ARTWORK');f.icon:SetSize(16,16);f.icon:SetPoint('LEFT',f.chip,'RIGHT',4,0);f.icon:Hide()
 f.title=text(f,D.type.rank,'muted','narrow');f.title:SetPoint('LEFT',f.chip,'RIGHT',6,0)
 -- faction nil falls back to the race's faction, then to "Rank N".
 function f:Set(rank,faction,race)
  local n=D.Ranks.Normalize(rank)
  faction=D.Ranks.Faction(faction) or (race and (D.Portrait.Resolve(race,nil).faction)) or nil
  local title=D.Ranks.Title(n,faction)
  self.label:SetText(D.Ranks.Label(n));self.title:SetText(title or '')
  local badge=D.Ranks.BadgeTexture(n)
  self.title:ClearAllPoints()
  if badge then self.icon:SetTexture(badge);self.icon:Show();self.title:SetPoint('LEFT',self.icon,'RIGHT',4,0)
  else self.icon:Hide();self.title:SetPoint('LEFT',self.chip,'RIGHT',6,0) end
  self.state={rank=n,label=D.Ranks.Label(n),title=title,faction=faction,badge=badge}
 end
 return f
end

--------------------------------------------------------------- leaderboard
-- entry: {name,race,class,rank,faction,value,delta,total}
function W.LeaderRow(parent,width)
 local top=D.size.rowHeight
 local f=frame(parent,width or 520,top)
 f.bg=skinned(f,'rowStandard','row','BACKGROUND');f.bg:SetAllPoints(f)
 f.edge=fill(f,'rowEdge','BORDER');f.edge:SetPoint('BOTTOMLEFT');f.edge:SetPoint('BOTTOMRIGHT');f.edge:SetHeight(1)
 -- Thin placement trim (1px, scales with the row); only shown for the top three.
 f.trimTop=fill(f,'gold','ARTWORK');f.trimTop:SetPoint('TOPLEFT');f.trimTop:SetPoint('TOPRIGHT');f.trimTop:SetHeight(1);f.trimTop:Hide()
 f.trimBottom=fill(f,'gold','ARTWORK');f.trimBottom:SetPoint('BOTTOMLEFT');f.trimBottom:SetPoint('BOTTOMRIGHT');f.trimBottom:SetHeight(1);f.trimBottom:Hide()
 f.sel=fill(f,'selected','ARTWORK');f.sel:SetAllPoints(f);f.sel:SetAlpha(0.28);f.sel:Hide()
 f.mark=text(f,D.type.number,'muted','body');f.mark:SetPoint('LEFT',f,'LEFT',6,0);f.mark:SetWidth(40);f.mark:SetJustifyH('CENTER')
 f.portrait=W.Portrait(f,'m');f.portrait:SetPoint('LEFT',f,'LEFT',52,0)
 -- Names use the client's body face (readable at small sizes, full glyph set); the
 -- calligraphic display face is reserved for page titles.
 f.name=text(f,D.type.body+1,'text','body');f.name:SetPoint('TOPLEFT',f.portrait,'TOPRIGHT',10,0)
 f.name:SetWidth(230);f.name:SetJustifyH('LEFT');if f.name.SetWordWrap then f.name:SetWordWrap(false) end;if f.name.SetMaxLines then f.name:SetMaxLines(1) end
 if K.Kit and K.Kit.SetFont then K.Kit.SetFont(f.name,'body',D.type.body+1,'OUTLINE') end
 f.rank=W.RankBadge(f);f.rank:SetPoint('TOPLEFT',f.name,'BOTTOMLEFT',0,-3)
 f.value=text(f,D.type.number+2,'text','narrow');f.value:SetPoint('RIGHT',f,'RIGHT',-14,4);f.value:SetJustifyH('RIGHT');f.value:SetWidth(120)
 if K.Kit and K.Kit.SetFont then K.Kit.SetFont(f.value,'narrow',D.type.number+2,'OUTLINE') end
 f.delta=text(f,D.type.kicker,'faint','narrow');f.delta:SetPoint('TOPRIGHT',f.value,'BOTTOMRIGHT',0,-1);f.delta:SetJustifyH('RIGHT');f.delta:SetWidth(120)
 function f:Set(entry,position,selected)
  entry=entry or {}
  local tier=D.PositionTier(position)
  local style=D.Tier(tier)
  local key='row'..tier:sub(1,1):upper()..tier:sub(2)
  if position==3 and D.Texture('rowBronze') then key='rowBronze' end
  self.bg.kwcKey=key
  local path=D.Texture(key)
  if path then self.bg:SetTexture(path);self.bg.kwcPath=path;self.bg.kwcFlat=nil
  else paintTex(self.bg,style.bg);self.bg.kwcPath=nil;self.bg.kwcFlat=tier end
  local top1=tier=='legendary'
  self:SetHeight(top1 and D.size.rowHeightTop or D.size.rowHeight)
  self.mark:SetText('#'..tostring(position or '?'))
  local medal=position and position<=3
  local c=style.accent
  if position==2 then c={0.82,0.85,0.9,1} elseif position==3 then c={0.86,0.55,0.3,1} end
  if self.mark.SetTextColor then self.mark:SetTextColor(c[1],c[2],c[3],1) end
  if K.Kit and K.Kit.SetFont then K.Kit.SetFont(self.mark,'body',medal and D.type.number+3 or D.type.body+1,'OUTLINE') end
  self.trimTop:SetShown(medal and true or false);self.trimBottom:SetShown(medal and true or false)
  if medal then paintTex(self.trimTop,{c[1],c[2],c[3],0.85});paintTex(self.trimBottom,{c[1],c[2],c[3],0.85}) end
  self.portrait:Set(entry.race,entry.class,entry.sex)
  self.name:SetText(entry.name or 'Unknown')
  local pr=D.Portrait.Resolve(entry.race,entry.class,entry.sex)
  local nc=pr.classColor or color('text');if self.name.SetTextColor then self.name:SetTextColor(nc[1],nc[2],nc[3],1) end
  self.rank:Set(entry.rank,entry.faction,entry.race)
  self.value:SetText(D.Number(entry.value))
  local dv=tonumber(entry.delta)
  self.delta:SetText(dv and ((dv>=0 and '+' or '')..D.Number(dv)..' this week') or '')
  self.state={tier=tier,position=position,name=entry.name,value=entry.value,selected=selected and true or false,
   textured=path~=nil,height=self:GetHeight(),medal=medal and true or false,delta=dv}
  self.selected=selected and true or false
  if selected then self.sel:Show() else self.sel:Hide() end
 end
 return f
end

-- Detail pane for the selected leaderboard player.
function W.PlayerDetail(parent,width,handlers)
 handlers=handlers or {}
 local f=frame(parent,width or D.size.detailMin,330)
 f.bg=fill(f,'panel','BACKGROUND');f.bg:SetAllPoints(f)
 f.portrait=W.Portrait(f,'l');f.portrait:SetPoint('TOPLEFT',f,'TOPLEFT',14,-14)
 f.name=text(f,D.type.section,'gold','display');f.name:SetPoint('TOPLEFT',f.portrait,'TOPRIGHT',12,-2)
 f.who=text(f,D.type.body,'text','body');f.who:SetPoint('TOPLEFT',f.name,'BOTTOMLEFT',0,-4)
 f.rank=W.RankBadge(f);f.rank:SetPoint('TOPLEFT',f.who,'BOTTOMLEFT',0,-5)
 f.stats={}
 for i,label in ipairs({'WORLD HK','THIS WEEK','POSITION'}) do
  local s={value=text(f,D.type.numberLarge-4,'text','display'),label=text(f,D.type.kicker,'faint','narrow')}
  s.value:SetPoint('TOPLEFT',f,'TOPLEFT',14+(i-1)*84,-96);s.label:SetPoint('TOPLEFT',s.value,'BOTTOMLEFT',0,-2);s.label:SetText(label)
  f.stats[i]=s
 end
 f.post=CreateFrame('Button',nil,f);f.post:SetSize(110,28);f.post:SetPoint('TOPLEFT',f,'TOPLEFT',14,-170)
 f.post.bg=skinned(f.post,'buttonPrimary','button','BACKGROUND');f.post.bg:SetAllPoints(f.post)
 f.post.label=text(f.post,D.type.body,'text','body');f.post.label:SetPoint('CENTER');f.post.label:SetText('Post bounty')
 f.post:SetScript('OnClick',function() if handlers.onPostBounty and f.entry then handlers.onPostBounty(f.entry) end end)
 f.empty=text(f,D.type.body,'muted','body');f.empty:SetPoint('CENTER');f.empty:SetText('Select a guildmate to see their record.')
 function f:Set(entry,position,total,delta)
  self.entry=entry
  if not entry then
   self.state={empty=true};self.empty:Show();self.post:Hide()
   for _,s in ipairs(self.stats) do s.value:SetText('');s.label:Hide() end
   self.name:SetText('');self.who:SetText('');return
  end
  self.empty:Hide();self.post:Show()
  self.portrait:Set(entry.race,entry.class,entry.sex)
  self.name:SetText(entry.name or 'Unknown')
  local level=tonumber(entry.level)
  self.who:SetText(D.Portrait.Describe(entry.race,entry.class)..(level and (' · '..level) or ''))
  self.rank:Set(entry.rank,entry.faction,entry.race)
  self.stats[1].value:SetText(D.Number(entry.value))
  self.stats[2].value:SetText(delta~=nil and ((tonumber(delta) or 0)>=0 and '+' or '')..D.Number(delta) or '—')
  self.stats[3].value:SetText(position and ('#'..position..(total and ('/'..total) or '')) or '—')
  for _,s in ipairs(self.stats) do s.label:Show() end
  self.state={name=entry.name,hk=entry.value,delta=delta,position=position,total=total,portrait=self.portrait.state,rank=self.rank.state}
 end
 f:Set(nil)
 return f
end

--------------------------------------------------------------------- bounties
local STAMP={active='ACTIVE',completed='COMPLETED',cancelled='WITHDRAWN',claimed='CLAIMED',confirmed='CONFIRMED',paid='PAID',expired='EXPIRED',closed='CLOSED'}
local function stampFor(status) return STAMP[tostring(status or ''):lower()] or '' end

-- bounty: {target,race,class,level,rank,faction,zone,seenAge,reward,status,poster}
function W.BountyPoster(parent)
 local f=frame(parent,D.size.posterW,D.size.posterH)
 f.paper=fill(f,'parchment','BACKGROUND');f.paper:SetAllPoints(f)
 f.head=text(f,D.type.section,'danger','display');f.head:SetPoint('TOP',f,'TOP',0,-8);f.head:SetText('WANTED')
 f.frameArt=skinned(f,'frameStandard','goldDim','BORDER');f.frameArt:SetSize(96,96);f.frameArt:SetPoint('TOP',f,'TOP',0,-30)
 f.portrait=W.Portrait(f,'l');f.portrait:SetPoint('CENTER',f.frameArt,'CENTER',0,0)
 f.name=text(f,D.type.body+2,'ink','display');f.name:SetPoint('TOP',f.frameArt,'BOTTOM',0,-6)
 f.who=text(f,D.type.small,'ink','body');f.who:SetPoint('TOP',f.name,'BOTTOM',0,-2)
 f.where=text(f,D.type.small,'ink','body');f.where:SetPoint('TOP',f.who,'BOTTOM',0,-1)
 f.reward=text(f,D.type.numberLarge-5,'danger','display');f.reward:SetPoint('BOTTOM',f,'BOTTOM',0,10)
 f.stamp=text(f,D.type.kicker,'success','narrow');f.stamp:SetPoint('BOTTOMRIGHT',f,'BOTTOMRIGHT',-6,38)
 function f:Set(b)
  b=b or {}
  local tier=D.PotTier(b.reward)
  local key='frame'..tier:sub(1,1):upper()..tier:sub(2)
  local path=D.Texture(key)
  self.frameArt.kwcKey=key
  if path then self.frameArt:SetTexture(path);self.frameArt.kwcPath=path;self.frameArt.kwcFlat=nil
  else paintTex(self.frameArt,D.Tier(tier).edge);self.frameArt.kwcPath=nil;self.frameArt.kwcFlat=tier end
  self.portrait:Set(b.race,b.class,b.sex)
  self.name:SetText(b.target or 'Unknown')
  local level=tonumber(b.level)
  self.who:SetText(D.Portrait.Describe(b.race,b.class)..(level and (' · '..level) or ''))
  local where=b.zone or ''
  if b.seenAge then where=(where~='' and (where..' · ') or '')..D.Age(b.seenAge) end
  self.where:SetText(where)
  local reward=tostring(b.reward or '');if reward=='' then reward='—' end
  self.reward:SetText(reward)
  self.stamp:SetText(stampFor(b.status))
  self.state={tier=tier,target=b.target,reward=reward,stamp=stampFor(b.status),textured=path~=nil,portrait=self.portrait.state}
 end
 return f
end

function W.BountyListRow(parent,width)
 local f=frame(parent,width or 520,D.size.rowHeight)
 f.bg=fill(f,'row','BACKGROUND');f.bg:SetAllPoints(f)
 f.portrait=W.Portrait(f,'m');f.portrait:SetPoint('LEFT',f,'LEFT',10,0)
 f.name=text(f,D.type.body+1,'text','display');f.name:SetPoint('TOPLEFT',f.portrait,'TOPRIGHT',10,-2)
 f.where=text(f,D.type.small,'muted','body');f.where:SetPoint('TOPLEFT',f.name,'BOTTOMLEFT',0,-2)
 f.reward=text(f,D.type.number,'gold','display');f.reward:SetPoint('RIGHT',f,'RIGHT',-90,0);f.reward:SetJustifyH('RIGHT')
 f.stamp=text(f,D.type.kicker,'success','narrow');f.stamp:SetPoint('RIGHT',f,'RIGHT',-12,0)
 function f:Set(b,selected)
  b=b or {}
  self.portrait:Set(b.race,b.class,b.sex)
  self.name:SetText(b.target or 'Unknown')
  local level=tonumber(b.level)
  local where=D.Portrait.Describe(b.race,b.class)..(level and (' · '..level) or '')
  if b.zone and b.zone~='' then where=where..' · '..b.zone end
  if b.seenAge then where=where..' · '..D.Age(b.seenAge) end
  self.where:SetText(where)
  local reward=tostring(b.reward or '');if reward=='' then reward='—' end
  self.reward:SetText(reward);self.stamp:SetText(stampFor(b.status))
  paintTex(self.bg,color(selected and 'selected' or 'row'))
  self.state={target=b.target,reward=reward,tier=D.PotTier(b.reward),stamp=stampFor(b.status),selected=selected and true or false}
 end
 return f
end

------------------------------------------------------------------------ layout
-- Poster board geometry: how many poster columns fit and where each one goes.
function D.Layout.Grid(width,itemW,itemH,gap,count)
 itemW=itemW or D.size.posterW;itemH=itemH or D.size.posterH;gap=gap or D.space.md
 width=tonumber(width) or 0
 local cols=math.max(1,math.floor((width+gap)/(itemW+gap)))
 local slots={}
 for i=1,(count or 0) do
  local c=(i-1)%cols;local r=math.floor((i-1)/cols)
  slots[i]={x=c*(itemW+gap),y=r*(itemH+gap),col=c+1,row=r+1}
 end
 local rows=count and math.ceil(count/cols) or 0
 return {columns=cols,rows=rows,slots=slots,width=cols*itemW+(cols-1)*gap,height=rows>0 and (rows*itemH+(rows-1)*gap) or 0}
end
