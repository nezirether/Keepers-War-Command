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

-- Three-slice art (end caps keep their aspect, the middle stretches), used for original title/nav/button plates.
-- spec={ends=<source px>,srcW=,srcH=}. Shows only when D.Texture(key) returns art; the flat plate in
-- owner.flat (if any) is hidden while art is up. Source slice margins follow the delivery manifest.
function W.SliceArt(owner,key,spec,layer,flat)
 local s={owner=owner,key=key,spec=spec}
 s.l=owner:CreateTexture(nil,layer or 'ARTWORK');s.m=owner:CreateTexture(nil,layer or 'ARTWORK');s.r=owner:CreateTexture(nil,layer or 'ARTWORK')
 function s:Apply()
  local path=D.ArtPath(self.key) -- original art only; never the provisional pack
  if not path then self.l:Hide();self.m:Hide();self.r:Hide();if flat then flat:Show() end;self.active=false;return false end
  local e=self.spec.ends/self.spec.srcW
  local h=owner:GetHeight() or 0;if h<=0 then h=self.spec.srcH end
  local cap=math.max(4,math.floor(h*self.spec.ends/self.spec.srcH+0.5))
  for _,t in ipairs({self.l,self.m,self.r}) do t:SetTexture(path);t:ClearAllPoints() end
  self.l:SetPoint('TOPLEFT',owner,'TOPLEFT',0,0);self.l:SetPoint('BOTTOMLEFT',owner,'BOTTOMLEFT',0,0);self.l:SetWidth(cap);self.l:SetTexCoord(0,e,0,1)
  self.r:SetPoint('TOPRIGHT',owner,'TOPRIGHT',0,0);self.r:SetPoint('BOTTOMRIGHT',owner,'BOTTOMRIGHT',0,0);self.r:SetWidth(cap);self.r:SetTexCoord(1-e,1,0,1)
  self.m:SetPoint('TOPLEFT',self.l,'TOPRIGHT',0,0);self.m:SetPoint('BOTTOMRIGHT',self.r,'BOTTOMLEFT',0,0);self.m:SetTexCoord(e,1-e,0,1)
  self.l:Show();self.m:Show();self.r:Show();if flat then flat:Hide() end;self.active=true
  return true
 end
 if owner.HookScript then owner:HookScript('OnSizeChanged',function() s:Apply() end) end
 D.OnSkinChange(s,function() s:Apply() end)
 s:Apply()
 return s
end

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
 {key='advanced',label='Advanced',items={{key='alerts',label='Alerts'},{key='settings',label='Settings'}}},
}
-- Native client icons per page (verified in the dev preview strip).
D.Nav.Icons={dashboard='Interface\\Icons\\INV_Misc_Map_01',leaderboards='Interface\\Icons\\INV_BannerPVP_02',
 pvp='Interface\\Icons\\INV_Sword_27',rivalries='Interface\\Icons\\INV_Shield_05',bounties='Interface\\Icons\\INV_Misc_Coin_01',
 cta='Interface\\Icons\\Ability_Warrior_BattleShout',records='Interface\\Icons\\INV_Misc_Book_09', alerts='Interface\\Icons\\INV_Misc_Bell_01',settings='Interface\\Icons\\Trade_Engineering'}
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
    h:ClearAllPoints();h:SetPoint('TOPLEFT',self,'TOPLEFT',8,-y-8);h:SetText(row.label);h:Show()
    local rl=h.rule or fill(self,'goldDim','ARTWORK');h.rule=rl
    rl:ClearAllPoints();rl:SetPoint('TOPLEFT',self,'TOPLEFT',6,-y-24);rl:SetPoint('TOPRIGHT',self,'TOPRIGHT',-6,-y-24);rl:SetHeight(1);rl:SetAlpha(0.7);rl:Show()
    y=y+30
   else
    bi=bi+1
    local b=self.buttons[bi]
    if not b then
     b=CreateFrame('Button',nil,self);b:SetSize(self:GetWidth(),34)
     -- Structured rail: every entry is a dark slab with a rim and an icon socket; the active entry lights up.
     b.slab=fill(b,'row','BACKGROUND');b.slab:SetPoint('TOPLEFT',b,'TOPLEFT',2,-1);b.slab:SetPoint('BOTTOMRIGHT',b,'BOTTOMRIGHT',-2,1);b.slab:SetAlpha(0.75)
     b.slabEdge=fill(b,'rowEdge','BACKGROUND');b.slabEdge:SetPoint('BOTTOMLEFT',b,'BOTTOMLEFT',2,0);b.slabEdge:SetPoint('BOTTOMRIGHT',b,'BOTTOMRIGHT',-2,0);b.slabEdge:SetHeight(1)
     b.sockRim=fill(b,'goldDim','BORDER');b.sockRim:SetSize(26,26);b.sockRim:SetPoint('LEFT',b,'LEFT',9,0)
     b.sock=fill(b,'base','BORDER');b.sock:SetSize(24,24);b.sock:SetPoint('CENTER',b.sockRim,'CENTER',0,0)
     b.bg=skinned(b,'navActive','selected','BACKGROUND');b.slice=W.SliceArt(b,'navActive',{ends=20,srcW=256,srcH=64},'ARTWORK',nil);b.label=text(b,D.type.body,'text','body');b.badge=text(b,D.type.small,'gold','body')
     b.glow=fill(b,'gold','BORDER');b.glow:SetAllPoints(b);b.glow:SetAlpha(0.16);b.glow:Hide()
     b.lineT=fill(b,'gold','ARTWORK');b.lineT:SetPoint('TOPLEFT');b.lineT:SetPoint('TOPRIGHT');b.lineT:SetHeight(1);b.lineT:SetAlpha(0.6);b.lineT:Hide()
     b.lineB=fill(b,'goldDim','ARTWORK');b.lineB:SetPoint('BOTTOMLEFT');b.lineB:SetPoint('BOTTOMRIGHT');b.lineB:SetHeight(1);b.lineB:Hide()
     b.bar=fill(b,'gold','ARTWORK');b.bar:SetPoint('TOPLEFT');b.bar:SetPoint('BOTTOMLEFT');b.bar:SetWidth(4);b.bar:Hide()
     b.hover=fill(b,'selected','BORDER');b.hover:SetAllPoints(b);b.hover:SetAlpha(0.35);b.hover:Hide()
     b.icon=b:CreateTexture(nil,'ARTWORK');b.icon:SetSize(20,20);b.icon:SetPoint('CENTER',b.sockRim,'CENTER',0,0);b.icon:SetTexCoord(0.08,0.92,0.08,0.92)
     b.label:SetPoint('LEFT',b.sockRim,'RIGHT',9,0);b.badge:SetPoint('RIGHT',b,'RIGHT',-10,0)
     b:SetScript('OnEnter',function(x) if not x.kwcActive then x.hover:Show() end end)
     b:SetScript('OnLeave',function(x) x.hover:Hide() end)
     b:SetScript('OnClick',function() if onSelect then onSelect(b.key) end end)
     self.buttons[bi]=b
    end
    b.key=row.key;b:ClearAllPoints();b:SetPoint('TOPLEFT',self,'TOPLEFT',0,-y);b:Show()
    b.label:SetText(row.label);b.badge:SetText(row.badge and tostring(row.badge) or '')
    -- Original nav plate (when registered) replaces the flat active plate and only shows for the active page.
    if b.slice and b.slice.active then
     if row.active then b.slice.l:Show();b.slice.m:Show();b.slice.r:Show() else b.slice.l:Hide();b.slice.m:Hide();b.slice.r:Hide() end
     b.bg:Hide()
    end
    if row.active then b.slab:Hide();b.slabEdge:Hide() else b.slab:Show();b.slabEdge:Show() end
    if row.active then if not (b.slice and b.slice.active) then b.bg:Show() end;b.bar:Show();b.glow:Show();b.lineT:Show();b.lineB:Show();b.hover:Hide() else b.bg:Hide();b.bar:Hide();b.glow:Hide();b.lineT:Hide();b.lineB:Hide() end
    local ic=D.Nav.Icons[row.key];if ic then b.icon:SetTexture(ic);b.icon:Show() else b.icon:Hide() end
    local lc=color(row.active and 'gold' or 'text');if b.label.SetTextColor then b.label:SetTextColor(lc[1],lc[2],lc[3],1) end
    b.kwcActive=row.active
    y=y+38
   end
  end
  for i=bi+1,#self.buttons do self.buttons[i]:Hide() end
  for i=hi+1,#self.headers do self.headers[i]:Hide();if self.headers[i].rule then self.headers[i].rule:Hide() end end
  self.state={active=active,count=bi,height=y}
  self:SetHeight(y)
 end
 return f
end

---------------------------------------------------------------- components
-- Shared button: variants primary | secondary | danger | ghost, hover and pressed feedback, an explicit
-- enabled flag (no protected SetEnabled call), and one place to attach button art later (buttonPrimary/buttonSecondary).
local BUTTON={primary={'buttonPrimary','button'},secondary={'buttonSecondary','row'},danger={'buttonSecondary','selected'},ghost={'buttonSecondary','panel'}}
function W.Button(parent,label,width,variant,onClick,height)
 variant=BUTTON[variant] and variant or 'secondary'
 local b=CreateFrame('Button',nil,parent);b:SetSize(width or 120,height or 28)
 b:SetFrameLevel((parent.GetFrameLevel and parent:GetFrameLevel() or 1)+6);b:EnableMouse(true)
 if b.RegisterForClicks then b:RegisterForClicks('LeftButtonUp') end
 b.variant=variant;b.enabled=true
 b.bg=skinned(b,BUTTON[variant][1],BUTTON[variant][2],'BACKGROUND');b.bg:SetAllPoints(b)
 b.slice=W.SliceArt(b,BUTTON[variant][1],{ends=16,srcW=256,srcH=64},'ARTWORK',b.bg)
 b.edge=fill(b,'trim','BORDER');b.edge:SetPoint('BOTTOMLEFT');b.edge:SetPoint('BOTTOMRIGHT');b.edge:SetHeight(1)
 b.hover=fill(b,'gold','HIGHLIGHT');b.hover:SetAllPoints(b);b.hover:SetAlpha(0.14);b.hover:Hide()
 b.press=fill(b,'base','OVERLAY');b.press:SetAllPoints(b);b.press:SetAlpha(0.35);b.press:Hide()
 b.label=text(b,D.type.body,'text','body');b.label:SetPoint('CENTER');b.label:SetText(label or '')
 -- Hierarchy: primary is the lit action (gold label and rim); secondary stays quiet; ghost recedes.
 if variant=='primary' then
  b.rimT=fill(b,'gold','ARTWORK');b.rimT:SetPoint('TOPLEFT');b.rimT:SetPoint('TOPRIGHT');b.rimT:SetHeight(1);b.rimT:SetAlpha(0.85)
  b.rimB=fill(b,'goldDim','ARTWORK');b.rimB:SetPoint('BOTTOMLEFT');b.rimB:SetPoint('BOTTOMRIGHT');b.rimB:SetHeight(1)
  b.label.kwcRole='gold';local gc=color('gold');if b.label.SetTextColor then b.label:SetTextColor(gc[1],gc[2],gc[3],1) end
 elseif variant=='ghost' then b.label.kwcRole='muted';local mc=color('muted');if b.label.SetTextColor then b.label:SetTextColor(mc[1],mc[2],mc[3],1) end end
 b:SetScript('OnEnter',function(x) if x.enabled then x.hover:Show() end end)
 b:SetScript('OnLeave',function(x) x.hover:Hide();x.press:Hide() end)
 b:SetScript('OnMouseDown',function(x) if x.enabled then x.press:Show() end end)
 b:SetScript('OnMouseUp',function(x) x.press:Hide() end)
 b:SetScript('OnClick',function(x) if x.enabled and onClick then if K.Kit and K.Kit.Safe then K.Kit.Safe(onClick,x) else onClick(x) end end end)
 function b:SetLabel(t) self.label:SetText(t or '') end
 function b:SetActive(on) self.enabled=on and true or false;self.bg:SetAlpha(self.enabled and 1 or 0.4);self.label:SetAlpha(self.enabled and 1 or 0.5) end
 return b
end

-- Shared panel: flat or skinned surface with a 1px trim. Callers add content; art attaches via 'panelBg'.
function W.Panel(parent,width,height,opts)
 opts=opts or {}
 local f=frame(parent,width,height)
 f.bg=skinned(f,opts.key or 'panelBg',opts.role or 'panel','BACKGROUND');f.bg:SetAllPoints(f)
 f.trim={}
 if opts.trim~=false then
  for i,pt in ipairs({{'TOPLEFT','TOPRIGHT',true},{'BOTTOMLEFT','BOTTOMRIGHT',true},{'TOPLEFT','BOTTOMLEFT',false},{'TOPRIGHT','BOTTOMRIGHT',false}}) do
   local e=fill(f,'trim','BORDER');e:SetPoint(pt[1]);e:SetPoint(pt[2]);if pt[3] then e:SetHeight(1) else e:SetWidth(1) end;f.trim[i]=e
  end
 end
 return f
end

-- Window chrome for the shell: metallic frame (flat trim, bevel, studs, lit title strip) with an art path.
-- Original art attaches through D.Texture keys frameEdge (256x32 tiling strip) and frameCorner (32x32);
-- without them the flat chrome stays, so the window is complete with or without artwork.
function W.WindowFrame(frame)
 frame.trim={}
 for i,pt in ipairs({{'TOPLEFT','TOPRIGHT',true},{'BOTTOMLEFT','BOTTOMRIGHT',true},{'TOPLEFT','BOTTOMLEFT',false},{'TOPRIGHT','BOTTOMRIGHT',false}}) do
  local e=fill(frame,'goldDim','OVERLAY');e:SetPoint(pt[1]);e:SetPoint(pt[2]);if pt[3] then e:SetHeight(4) else e:SetWidth(4) end;frame.trim[i]=e
 end
 -- Dimensional bezel inside the outer band: bright lip, deep shadow channel, then a fine inner rule.
 frame.bezel={}
 local function ring(inset,th,role,alpha)
  local L,R,T,B=inset,-inset,-inset,inset
  local defs={{'TOPLEFT',L,T,'TOPRIGHT',R,T,true},{'BOTTOMLEFT',L,B,'BOTTOMRIGHT',R,B,true},{'TOPLEFT',L,T,'BOTTOMLEFT',L,B,false},{'TOPRIGHT',R,T,'BOTTOMRIGHT',R,B,false}}
  for _,d in ipairs(defs) do
   local e=fill(frame,role,'OVERLAY');e:SetAlpha(alpha or 1)
   e:SetPoint(d[1],frame,d[1],d[2],d[3]);e:SetPoint(d[4],frame,d[4],d[5],d[6])
   if d[7] then e:SetHeight(th) else e:SetWidth(th) end
   frame.bezel[#frame.bezel+1]=e
  end
 end
 ring(4,1,'gold',0.75);ring(5,3,'base',1);ring(8,1,'trim',0.9)
 frame.titleBar=skinned(frame,'titleBar','panel','BORDER');frame.titleBar:SetPoint('TOPLEFT',frame,'TOPLEFT',2,-2);frame.titleBar:SetPoint('TOPRIGHT',frame,'TOPRIGHT',-2,-2);frame.titleBar:SetHeight(28)
 frame.titleHost=CreateFrame('Frame',nil,frame);frame.titleHost:SetPoint('TOPLEFT',frame,'TOPLEFT',2,-2);frame.titleHost:SetPoint('TOPRIGHT',frame,'TOPRIGHT',-2,-2);frame.titleHost:SetHeight(28)
 frame.titleSlice=W.SliceArt(frame.titleHost,'titleBar',{ends=32,srcW=512,srcH=64},'ARTWORK',nil)
 frame.titleRule=fill(frame,'trim','OVERLAY');frame.titleRule:SetPoint('TOPLEFT',frame,'TOPLEFT',2,-30);frame.titleRule:SetPoint('TOPRIGHT',frame,'TOPRIGHT',-2,-30);frame.titleRule:SetHeight(1)
 frame.bevel={}
 for _,pt in ipairs({{'TOPLEFT','TOPRIGHT',true},{'BOTTOMLEFT','BOTTOMRIGHT',true},{'TOPLEFT','BOTTOMLEFT',false},{'TOPRIGHT','BOTTOMRIGHT',false}}) do
  local e=fill(frame,'gold','OVERLAY');e:SetAlpha(0.55);e:SetPoint(pt[1],frame,pt[1],0,0);e:SetPoint(pt[2],frame,pt[2],0,0)
  if pt[3] then e:SetHeight(1) else e:SetWidth(1) end
  frame.bevel[#frame.bevel+1]=e
 end
 frame.studs={}
 for i,pt in ipairs({{'TOPLEFT',1,-1},{'TOPRIGHT',-1,-1},{'BOTTOMLEFT',1,1},{'BOTTOMRIGHT',-1,1}}) do
  local e=fill(frame,'gold','OVERLAY');e:SetSize(11,11);e:SetPoint(pt[1],frame,pt[1],pt[2],pt[3]);frame.studs[i]=e
 end
 frame.titleGlow=fill(frame,'gold','BORDER');frame.titleGlow:SetPoint('TOPLEFT',frame,'TOPLEFT',2,-2);frame.titleGlow:SetPoint('TOPRIGHT',frame,'TOPRIGHT',-2,-2);frame.titleGlow:SetHeight(28);frame.titleGlow:SetAlpha(0.10)
 -- Art layer (hidden until the library supplies frameEdge/frameCorner).
 frame.art={edges={},corners={}}
 for i=1,4 do
  local e=frame:CreateTexture(nil,'OVERLAY');e:Hide();frame.art.edges[i]=e
  local c=frame:CreateTexture(nil,'OVERLAY');c:SetSize(32,32);c:Hide();frame.art.corners[i]=c
 end
 function frame:ApplyFrameArt()
  -- Edge strip (256x32, long axis repeats) and NW corner (32x32, mirrored) are used TOGETHER or not at all:
  -- with either missing the whole flat trim/bevel/stud fallback stays.
  local edge,corner=D.Texture('frameEdge'),D.Texture('frameCorner')
  local on=(edge and corner) and true or false
  for _,t in ipairs(self.trim) do t:SetShown(not on) end
  for _,t in ipairs(self.bevel) do t:SetShown(not on) end
  for _,t in ipairs(self.bezel) do t:SetShown(not on) end
  for _,t in ipairs(self.studs) do t:SetShown(not on) end
  for _,e in ipairs(self.art.edges) do e:SetShown(on) end
  for _,c in ipairs(self.art.corners) do c:SetShown(on) end
  self.artApplied=on
  if not on then return end
  local C,T=32,16 -- corner size, edge thickness (strip is drawn at half scale, so one repeat is 128 UI units)
  local P=128
  local w=(self:GetWidth() or 0);if w<=0 then w=900 end
  local h=(self:GetHeight() or 0);if h<=0 then h=600 end
  local nx,ny=math.max(1,(w-2*C)/P),math.max(1,(h-2*C)/P)
  local E=self.art.edges
  for _,e in ipairs(E) do e:SetTexture(edge);e:ClearAllPoints();if e.SetHorizTile then e:SetHorizTile(true) end;if e.SetVertTile then e:SetVertTile(true) end end
  E[1]:SetPoint('TOPLEFT',self,'TOPLEFT',C,0);E[1]:SetPoint('TOPRIGHT',self,'TOPRIGHT',-C,0);E[1]:SetHeight(T);E[1]:SetTexCoord(0,nx,0,1)
  E[2]:SetPoint('BOTTOMLEFT',self,'BOTTOMLEFT',C,0);E[2]:SetPoint('BOTTOMRIGHT',self,'BOTTOMRIGHT',-C,0);E[2]:SetHeight(T);E[2]:SetTexCoord(0,nx,1,0)
  -- Side edges: the strip is rotated a quarter turn; its outer lip (v=0) faces away from the window.
  E[3]:SetPoint('TOPLEFT',self,'TOPLEFT',0,-C);E[3]:SetPoint('BOTTOMLEFT',self,'BOTTOMLEFT',0,C);E[3]:SetWidth(T);E[3]:SetTexCoord(0,0,ny,0,0,1,ny,1)
  E[4]:SetPoint('TOPRIGHT',self,'TOPRIGHT',0,-C);E[4]:SetPoint('BOTTOMRIGHT',self,'BOTTOMRIGHT',0,C);E[4]:SetWidth(T);E[4]:SetTexCoord(0,1,ny,1,0,0,ny,0)
  local pts,tc=({'TOPLEFT','TOPRIGHT','BOTTOMLEFT','BOTTOMRIGHT'}),{{0,1,0,1},{1,0,0,1},{0,1,1,0},{1,0,1,0}}
  for i,c in ipairs(self.art.corners) do c:SetTexture(corner);c:ClearAllPoints();c:SetPoint(pts[i],self,pts[i],0,0);c:SetSize(C,C);c:SetTexCoord(tc[i][1],tc[i][2],tc[i][3],tc[i][4]) end
 end
 if frame.HookScript then frame:HookScript('OnSizeChanged',function() frame:ApplyFrameArt() end) end
 frame:ApplyFrameArt()
 return frame
end

------------------------------------------------------------------- branding
function W.Crest(parent,size)
 size=size or 44
 local f=frame(parent,size,size)
 f.bg=fill(f,'panel','BACKGROUND');f.bg:SetAllPoints(f)
 f.art=f:CreateTexture(nil,'ARTWORK');f.art:SetAllPoints(f)
 f.border=f:CreateTexture(nil,'OVERLAY');f.border:SetAllPoints(f)
 f.trim={}
 for i,pt in ipairs({{'TOPLEFT','TOPRIGHT',true},{'BOTTOMLEFT','BOTTOMRIGHT',true},{'TOPLEFT','BOTTOMLEFT',false},{'TOPRIGHT','BOTTOMRIGHT',false}}) do
  local e=fill(f,'goldDim','OVERLAY');e:SetPoint(pt[1]);e:SetPoint(pt[2]);if pt[3] then e:SetHeight(1) else e:SetWidth(1) end;f.trim[i]=e
 end
 function f:SetBrand(brand)
  self.art:SetTexCoord(0,1,0,1)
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
   -- Native banner/shield icon instead of a solid colour block.
   local path=crest.faction=='Horde' and 'Interface\\Icons\\INV_BannerPVP_01' or crest.faction=='Alliance' and 'Interface\\Icons\\INV_BannerPVP_02' or 'Interface\\Icons\\INV_Shield_05'
   self.art:SetTexture(path);self.art:SetTexCoord(0.08,0.92,0.08,0.92);self.art.kwcPath=path
   self.state.rendered=true;self.state.icon=path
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
function W.Portrait(parent,sizeKey,opts)
 local px=D.size.portrait[sizeKey or 'm'] or D.size.portrait.m
 local f=frame(parent,px,px)
 f.ring=fill(f,'gold','BACKGROUND');f.ring:SetAllPoints(f)
 f.face=fill(f,'row','BORDER');f.face:SetPoint('TOPLEFT',f,'TOPLEFT',2,-2);f.face:SetPoint('BOTTOMRIGHT',f,'BOTTOMRIGHT',-2,2)
 f.race=f:CreateTexture(nil,'ARTWORK');f.race:SetAllPoints(f.face)
 f.abbr=text(f,math.max(9,math.floor(px*0.32)),'text','body');f.abbr:SetPoint('CENTER',f,'CENTER',0,0)
 f.unk=f:CreateTexture(nil,'ARTWORK');f.unk:SetPoint('TOPLEFT',f.face,'TOPLEFT',4,-4);f.unk:SetPoint('BOTTOMRIGHT',f.face,'BOTTOMRIGHT',-4,4);f.unk:SetTexture('Interface\\Icons\\INV_Misc_QuestionMark');f.unk:SetTexCoord(0.08,0.92,0.08,0.92);if f.unk.SetVertexColor then f.unk:SetVertexColor(0.55,0.5,0.42,1) end;f.unk:Hide()
 -- Decorative ring (original art only): sits above the native portrait, never replaces it or the class badge.
 f.artRing=f:CreateTexture(nil,'OVERLAY');f.artRing:SetPoint('TOPLEFT',f,'TOPLEFT',-3,3);f.artRing:SetPoint('BOTTOMRIGHT',f,'BOTTOMRIGHT',3,-3);f.artRing:Hide()
 function f:ApplyRingArt()
  local path=D.Texture('portraitRing')
  if path then self.artRing:SetTexture(path);self.artRing:Show() else self.artRing:Hide() end
 end
 f:ApplyRingArt()
 local bp=math.max(10,math.floor(px*0.4))
 f.badge=frame(f,bp,bp)
 if opts and opts.badgeBelow then f.badge:SetSize(22,22);f.badge:SetPoint('TOPLEFT',f,'BOTTOMLEFT',0,-3) else f.badge:SetPoint('BOTTOMRIGHT',f,'BOTTOMRIGHT',2,-2) end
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
   -- Unobserved race: a muted native question-mark seal in the socket instead of a bare letter.
   self.race:Hide()
   if r.raceAbbr=='?' then self.abbr:Hide();self.unk:Show() else self.abbr:SetText(r.raceAbbr);self.abbr:Show() end
  end
  if r.raceAbbr~='?' or r.raceAtlas or r.raceTemp or r.raceCoords then self.unk:Hide() end
  if opts and opts.noBadge then self.badge:Hide();return end
  self.badge:Show()
  if r.classColor then paintTex(self.badge.bg,r.classColor) else paintTex(self.badge.bg,color('faint')) end
  if r.classCoords then
   self.badge.icon:SetTexture(D.Portrait.classTexture);self.badge.icon:SetTexCoord(r.classCoords[1],r.classCoords[2],r.classCoords[3],r.classCoords[4])
   self.badge.icon:Show();self.badge.letter:Hide()
  else
   if r.classAbbr=='?' then self.badge.icon:SetTexture('Interface\\Icons\\INV_Misc_QuestionMark');self.badge.icon:SetTexCoord(0.08,0.92,0.08,0.92);self.badge.icon:Show();self.badge.letter:Hide()
   else self.badge.icon:Hide();self.badge.letter:SetText(r.classAbbr);self.badge.letter:Show() end
  end
 end
 f:Set(nil,nil)
 return f
end

function W.RankBadge(parent,opts)
 local compact=opts and opts.compact
 local f=frame(parent,compact and 112 or 120,compact and 30 or 16)
 f.chip=fill(f,'frame','BACKGROUND');f.chip:SetPoint('TOPLEFT',f,'TOPLEFT',0,0);f.chip:SetSize(26,16)
 f.label=text(f,compact and 12 or D.type.rank,'gold',compact and 'body' or 'narrow')
 f.icon=f:CreateTexture(nil,'ARTWORK');f.icon:SetSize(compact and 26 or 16,compact and 26 or 16);f.icon:Hide()
 f.title=text(f,compact and 11 or D.type.rank,compact and 'text' or 'muted','narrow')
 if compact then
  f.chip:Hide()
  if K.Kit and K.Kit.SetFont then K.Kit.SetFont(f.label,'body',12,'OUTLINE') end
  f.title:SetWidth(84);f.title:SetJustifyH('LEFT');if f.title.SetWordWrap then f.title:SetWordWrap(false) end
 else f.label:SetPoint('CENTER',f.chip,'CENTER',0,0) end
 -- faction nil falls back to the race's faction, then to "Rank N".
 function f:Set(rank,faction,race)
  local n=D.Ranks.Normalize(rank)
  faction=D.Ranks.Faction(faction) or (race and (D.Portrait.Resolve(race,nil).faction)) or nil
  local title=D.Ranks.Title(n,faction)
  self.label:SetText(D.Ranks.Label(n));self.title:SetText(title or '')
  local badge=D.Ranks.BadgeTexture(n)
  self.title:ClearAllPoints()
  if compact then
   self.label:ClearAllPoints()
   if badge then
    self.icon:SetTexture(badge);self.icon:ClearAllPoints();self.icon:SetPoint('LEFT',self,'LEFT',0,0);self.icon:Show()
    self.label:SetPoint('TOPLEFT',self.icon,'TOPRIGHT',5,0)
   else self.icon:Hide();self.label:SetPoint('TOPLEFT',self,'TOPLEFT',0,0) end
   self.title:SetPoint('TOPLEFT',self.label,'BOTTOMLEFT',0,-1)
  else
   self.label:ClearAllPoints();self.label:SetPoint('CENTER',self.chip,'CENTER',0,0)
   self.icon:ClearAllPoints();self.icon:SetPoint('LEFT',self.chip,'RIGHT',4,0)
   if badge then self.icon:SetTexture(badge);self.icon:Show();self.title:SetPoint('LEFT',self.icon,'RIGHT',4,0)
   else self.icon:Hide();self.title:SetPoint('LEFT',self.chip,'RIGHT',6,0) end
  end
  self.state={rank=n,label=D.Ranks.Label(n),title=title,faction=faction,badge=badge}
 end
 return f
end

--------------------------------------------------------------- leaderboard
-- Column x offsets (from the row's left edge) for a row of this width. The header
-- strip on the page and the rows share this so columns always line up.
function D.Layout.LeaderColumns(width)
 width=width or 520
 return {mark=4,player=96,rank=width-296,class=width-176,value=width-98,width=width}
end

-- entry: {name,race,class,sex,level,rank,faction,value,delta}
function W.LeaderRow(parent,width)
 local top=D.size.rowHeight
 width=width or 520
 local f=frame(parent,width,top)
 local C=D.Layout.LeaderColumns(width)
 f.bg=skinned(f,'rowStandard','row','BACKGROUND');f.bg:SetAllPoints(f)
 f.edge=fill(f,'rowEdge','BORDER');f.edge:SetPoint('BOTTOMLEFT',f,'BOTTOMLEFT',6,0);f.edge:SetPoint('BOTTOMRIGHT',f,'BOTTOMRIGHT',-6,0);f.edge:SetHeight(1)
 -- Thin placement trim (1px, scales with the row); only shown for the top three.
 f.trimTop=fill(f,'gold','ARTWORK');f.trimTop:SetPoint('TOPLEFT');f.trimTop:SetPoint('TOPRIGHT');f.trimTop:SetHeight(1);f.trimTop:Hide()
 f.trimBottom=fill(f,'gold','ARTWORK');f.trimBottom:SetPoint('BOTTOMLEFT');f.trimBottom:SetPoint('BOTTOMRIGHT');f.trimBottom:SetHeight(1);f.trimBottom:Hide()
 f.sel=fill(f,'selected','ARTWORK');f.sel:SetAllPoints(f);f.sel:SetAlpha(0.28);f.sel:Hide()
 f.mark=text(f,D.type.number,'muted','body');f.mark:SetPoint('LEFT',f,'LEFT',C.mark,0);f.mark:SetWidth(40);f.mark:SetJustifyH('CENTER')
 f.portrait=W.Portrait(f,'r',{noBadge=true});f.portrait:SetPoint('LEFT',f,'LEFT',48,0)
 -- Names use the client's body face (readable at small sizes, full glyph set); the
 -- calligraphic display face is reserved for page titles.
 local nameW=math.max(110,C.rank-C.player-10)
 f.name=text(f,D.type.body+2,'text','body');f.name:SetPoint('TOPLEFT',f.portrait,'TOPRIGHT',9,-3)
 f.name:SetWidth(nameW);f.name:SetJustifyH('LEFT');if f.name.SetWordWrap then f.name:SetWordWrap(false) end;if f.name.SetMaxLines then f.name:SetMaxLines(1) end
 if K.Kit and K.Kit.SetFont then K.Kit.SetFont(f.name,'body',D.type.body+2,'OUTLINE') end
 f.sub=text(f,D.type.small,'muted','narrow');f.sub:SetPoint('TOPLEFT',f.name,'BOTTOMLEFT',0,-2);f.sub:SetWidth(nameW);f.sub:SetJustifyH('LEFT')
 if f.sub.SetWordWrap then f.sub:SetWordWrap(false) end
 f.rank=W.RankBadge(f,{compact=true});f.rank:SetPoint('LEFT',f,'LEFT',C.rank,0)
 f.classIcon=f:CreateTexture(nil,'ARTWORK');f.classIcon:SetSize(22,22);f.classIcon:SetPoint('LEFT',f,'LEFT',C.class,0)
 f.classText=text(f,D.type.small,'text','narrow');f.classText:SetPoint('LEFT',f.classIcon,'RIGHT',4,0);f.classText:SetWidth(48);f.classText:SetJustifyH('LEFT')
 if f.classText.SetWordWrap then f.classText:SetWordWrap(false) end
 f.value=text(f,D.type.number+3,'text','narrow');f.value:SetPoint('RIGHT',f,'RIGHT',-14,5);f.value:SetJustifyH('RIGHT');f.value:SetWidth(84)
 if K.Kit and K.Kit.SetFont then K.Kit.SetFont(f.value,'narrow',D.type.number+3,'OUTLINE') end
 f.delta=text(f,D.type.kicker,'muted','narrow');f.delta:SetPoint('TOPRIGHT',f.value,'BOTTOMRIGHT',0,-1);f.delta:SetJustifyH('RIGHT');f.delta:SetWidth(84)
 function f:Set(entry,position,selected)
  entry=entry or {}
  local tier=D.PositionTier(position)
  local style=D.Tier(position==3 and 'bronze' or tier)
  local key='row'..tier:sub(1,1):upper()..tier:sub(2)
  if position==3 and D.Texture('rowBronze') then key='rowBronze' end
  self.bg.kwcKey=key
  -- Only the podium (1-3) gets plate art; ordinary rows stay flat with a thin divider.
  local path=(position and position<=3) and D.Texture(key) or nil
  if path then self.bg:SetTexture(path);self.bg.kwcPath=path;self.bg.kwcFlat=nil
   if D.ArtPath(key) then
    -- Original podium material repeats along X; silver is toned down so light row text stays readable.
    if self.bg.SetHorizTile then self.bg:SetHorizTile(true) end
    self.bg:SetTexCoord(0,math.max(1,(self:GetWidth() or 256)/256),0,1)
    if self.bg.SetVertexColor then if key=='rowEpic' then self.bg:SetVertexColor(0.30,0.32,0.36,1) else self.bg:SetVertexColor(0.8,0.8,0.8,1) end end
   end
  else paintTex(self.bg,style.bg);self.bg.kwcPath=nil;self.bg.kwcFlat=tier end
  local top1=tier=='legendary'
  self:SetHeight(top1 and D.size.rowHeightTop or D.size.rowHeight)
  self.mark:SetText('#'..tostring(position or '?'))
  local medal=position and position<=3
  local c=style.accent
  if self.mark.SetTextColor then self.mark:SetTextColor(c[1],c[2],c[3],1) end
  if K.Kit and K.Kit.SetFont then K.Kit.SetFont(self.mark,'body',medal and D.type.number+3 or D.type.body+1,'OUTLINE') end
  self.trimTop:SetShown(medal and true or false);self.trimBottom:SetShown(medal and true or false)
  if medal then paintTex(self.trimTop,{c[1],c[2],c[3],0.85});paintTex(self.trimBottom,{c[1],c[2],c[3],0.85}) end
  self.portrait:Set(entry.race,entry.class,entry.sex)
  self.name:SetText(entry.name or 'Unknown')
  local pr=D.Portrait.Resolve(entry.race,entry.class,entry.sex)
  local nc=pr.classColor or color('text');if self.name.SetTextColor then self.name:SetTextColor(nc[1],nc[2],nc[3],1) end
  local level=tonumber(entry.level)
  self.sub:SetText((pr.raceLabel or 'Unknown race')..(level and ('  -  Lv '..level) or ''))
  self.rank:Set(entry.rank,entry.faction,entry.race)
  if pr.classCoords then
   self.classIcon:SetTexture(D.Portrait.classTexture);self.classIcon:SetTexCoord(pr.classCoords[1],pr.classCoords[2],pr.classCoords[3],pr.classCoords[4]);self.classIcon:Show()
  else self.classIcon:Hide() end
  self.classText:SetText(pr.classLabel or '?')
  self.value:SetText(D.Number(entry.value))
  local dv=tonumber(entry.delta)
  self.delta:SetText(dv and ((dv>=0 and '+' or '')..D.Number(dv)..' wk') or '')
  self.state={tier=tier,position=position,name=entry.name,value=entry.value,selected=selected and true or false,
   textured=path~=nil,height=self:GetHeight(),medal=medal and true or false,delta=dv,class=pr.class}
  self.selected=selected and true or false
  if selected then self.sel:Show() else self.sel:Hide() end
  -- Full text for anything the columns clip (name, race/class, rank title).
  self.tip={name=entry.name or 'Unknown',who=(pr.raceLabel or 'Unknown race')..' '..(pr.classLabel or '')..(level and ('  -  Lv '..level) or ''),
   rank=D.Ranks.Title(tonumber(entry.rank),entry.faction),value=D.Number(entry.value)}
 end
 f:EnableMouse(true)
 f:HookScript('OnEnter',function(self)
  local t=self.tip;if not t or not GameTooltip then return end
  GameTooltip:SetOwner(self,'ANCHOR_RIGHT');GameTooltip:SetText(t.name,1,1,1)
  GameTooltip:AddLine(t.who,0.8,0.8,0.8);if t.rank and t.rank~='' then GameTooltip:AddLine(t.rank,1,0.82,0.2) end
  GameTooltip:AddLine(t.value,0.9,0.9,0.9);GameTooltip:Show()
 end)
 f:HookScript('OnLeave',function() if GameTooltip then GameTooltip:Hide() end end)
 return f
end

-- Detail pane for the selected leaderboard player.
function W.PlayerDetail(parent,width,handlers)
 handlers=handlers or {}
 local f=W.Panel(parent,width or D.size.detailMin,296)
 f.portrait=W.Portrait(f,'l',{badgeBelow=true});f.portrait:SetPoint('TOPLEFT',f,'TOPLEFT',14,-12)
 f.name=text(f,D.type.section,'gold','body');f.name:SetPoint('TOPLEFT',f.portrait,'TOPRIGHT',12,-1);f.name:SetWidth((width or D.size.detailMin)-100)
 f.name:SetJustifyH('LEFT');if f.name.SetWordWrap then f.name:SetWordWrap(false) end
 if K.Kit and K.Kit.SetFont then K.Kit.SetFont(f.name,'body',D.type.section,'OUTLINE') end
 f.who=text(f,D.type.small,'muted','narrow');f.who:SetPoint('TOPLEFT',f.name,'BOTTOMLEFT',0,-3);f.who:SetWidth((width or D.size.detailMin)-100);f.who:SetJustifyH('LEFT')
 f.rank=W.RankBadge(f,{compact=true});f.rank:SetPoint('TOPLEFT',f.who,'BOTTOMLEFT',0,-6)
 f.stats={}
 for i,label in ipairs({'WORLD HK','THIS WEEK','POSITION'}) do
  local y=-96-(i-1)*32
  local s={value=text(f,D.type.number+1,'text','narrow'),label=text(f,D.type.kicker,'faint','narrow'),rule=fill(f,'rowEdge','BORDER')}
  s.rule:SetPoint('TOPLEFT',f,'TOPLEFT',14,y+2);s.rule:SetPoint('TOPRIGHT',f,'TOPRIGHT',-14,y+2);s.rule:SetHeight(1)
  s.label:SetPoint('TOPLEFT',f,'TOPLEFT',14,y-9);s.label:SetText(label)
  s.value:SetPoint('TOPRIGHT',f,'TOPRIGHT',-14,y-6);s.value:SetJustifyH('RIGHT')
  f.stats[i]=s
 end
 f.post=CreateFrame('Button',nil,f);f.post:SetSize((width or D.size.detailMin)-28,28);f.post:SetPoint('TOPLEFT',f,'TOPLEFT',14,-206)
 f.post.bg=skinned(f.post,'buttonPrimary','button','BACKGROUND');f.post.bg:SetAllPoints(f.post)
 f.post.label=text(f.post,D.type.body,'text','body');f.post.label:SetPoint('CENTER');f.post.label:SetText('Post bounty')
 f.post:SetScript('OnClick',function() if handlers.onPostBounty and f.entry then handlers.onPostBounty(f.entry) end end)
 f.empty=text(f,D.type.body,'muted','body');f.empty:SetPoint('CENTER');f.empty:SetWidth((width or D.size.detailMin)-30);f.empty:SetText('Select a guildmate to see their record.')
 function f:Set(entry,position,total,delta,scope)
  self.entry=entry
  scope=scope or {hk='WORLD HK',week='THIS WEEK'}
  self.stats[1].label:SetText(scope.hk);self.stats[2].label:SetText(scope.week)
  if not entry then
   self.state={empty=true};self.empty:Show();self.post:Hide()
   for _,s in ipairs(self.stats) do s.value:SetText('');s.label:Hide();s.rule:Hide() end
   self.name:SetText('');self.who:SetText('')
   -- Nothing selected: drop the previous player's portrait and rank so no stale identity stays on screen.
   self.portrait:Hide();self.rank:Hide();return
  end
  self.empty:Hide();self.post:Show();self.portrait:Show();self.rank:Show()
  self.portrait:Set(entry.race,entry.class,entry.sex)
  self.name:SetText(entry.name or 'Unknown')
  local pr=D.Portrait.Resolve(entry.race,entry.class,entry.sex)
  local nc=pr.classColor or color('gold');if self.name.SetTextColor then self.name:SetTextColor(nc[1],nc[2],nc[3],1) end
  local level=tonumber(entry.level)
  self.who:SetText(D.Portrait.Describe(entry.race,entry.class)..(level and (' · '..level) or ''))
  self.rank:Set(entry.rank,entry.faction,entry.race)
  self.stats[1].value:SetText(D.Number(entry.value))
  self.stats[2].value:SetText(delta~=nil and ((tonumber(delta) or 0)>=0 and '+' or '')..D.Number(delta) or '—')
  self.stats[3].value:SetText(position and ('#'..position..(total and ('/'..total) or '')) or '—')
  for _,s in ipairs(self.stats) do s.label:Show();s.rule:Show() end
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
 local W_,H_=D.size.posterW,D.size.posterH
 -- A pinned parchment WANTED sheet: ink on aged paper, a framed portrait, the reward in a ruled panel and
 -- a status ribbon across the foot. Colours are fixed paper/ink values so it reads the same under every skin.
 local INK,INK2,RED,BROWN={0.20,0.10,0.05,1},{0.34,0.23,0.12,1},{0.52,0.10,0.07,1},{0.40,0.25,0.04,1}
 local function ink(fs,c) if fs.SetTextColor then fs:SetTextColor(c[1],c[2],c[3],1) end end
 local function solid(layer,c,a) local t=f:CreateTexture(nil,layer);paintTex(t,{c[1],c[2],c[3],a or 1});return t end
 f.shadow=solid('BACKGROUND',{0,0,0},0.55);f.shadow:SetPoint('TOPLEFT',f,'TOPLEFT',3,-3);f.shadow:SetPoint('BOTTOMRIGHT',f,'BOTTOMRIGHT',3,-3)
 f.paper=fill(f,'parchment','BACKGROUND');f.paper:SetAllPoints(f)
 f.foot=solid('BACKGROUND',{0.35,0.22,0.08},0.22);f.foot:SetPoint('BOTTOMLEFT',f,'BOTTOMLEFT',0,0);f.foot:SetPoint('BOTTOMRIGHT',f,'BOTTOMRIGHT',0,0);f.foot:SetHeight(96)
 f.trim={}
 for i,pt in ipairs({{'TOPLEFT','TOPRIGHT',true},{'BOTTOMLEFT','BOTTOMRIGHT',true},{'TOPLEFT','BOTTOMLEFT'},{'TOPRIGHT','BOTTOMRIGHT'}}) do
  local e=solid('BORDER',INK2,1);e:SetPoint(pt[1]);e:SetPoint(pt[2]);if pt[3] then e:SetHeight(2) else e:SetWidth(2) end;f.trim[i]=e
 end
 f.inner={}
 for i,pt in ipairs({{'TOPLEFT','TOPRIGHT',true},{'BOTTOMLEFT','BOTTOMRIGHT',true},{'TOPLEFT','BOTTOMLEFT'},{'TOPRIGHT','BOTTOMRIGHT'}}) do
  local e=solid('BORDER',INK2,0.55);e:SetPoint(pt[1],f,pt[1],pt[1]:find('LEFT') and 5 or -5,pt[1]:find('TOP') and -5 or 5);e:SetPoint(pt[2],f,pt[2],pt[2]:find('LEFT') and 5 or -5,pt[2]:find('TOP') and -5 or 5)
  if pt[3] then e:SetHeight(1) else e:SetWidth(1) end;f.inner[i]=e
 end
 f.select={}
 for i,pt in ipairs({{'TOPLEFT','TOPRIGHT',true},{'BOTTOMLEFT','BOTTOMRIGHT',true},{'TOPLEFT','BOTTOMLEFT'},{'TOPRIGHT','BOTTOMRIGHT'}}) do
  local e=fill(f,'gold','OVERLAY');e:SetPoint(pt[1],f,pt[1],pt[1]:find('LEFT') and -2 or 2,pt[1]:find('TOP') and 2 or -2);e:SetPoint(pt[2],f,pt[2],pt[2]:find('LEFT') and -2 or 2,pt[2]:find('TOP') and 2 or -2)
  if pt[3] then e:SetHeight(2) else e:SetWidth(2) end;e:Hide();f.select[i]=e
 end
 f.pin=solid('OVERLAY',{0.45,0.33,0.12},1);f.pin:SetSize(9,9);f.pin:SetPoint('TOP',f,'TOP',0,-3)
 f.pinGlint=solid('OVERLAY',{0.95,0.85,0.55},1);f.pinGlint:SetSize(3,3);f.pinGlint:SetPoint('TOPLEFT',f.pin,'TOPLEFT',2,-2)
 f.head=text(f,D.type.section+3,'text','display');f.head:SetPoint('TOP',f,'TOP',0,-15);f.head:SetText('WANTED');ink(f.head,RED)
 f.rule1=solid('ARTWORK',INK2,0.8);f.rule1:SetPoint('TOP',f,'TOP',0,-38);f.rule1:SetSize(W_-30,1)
 f.frameArt=skinned(f,'frameStandard','goldDim','BORDER');f.frameArt:SetSize(78,78);f.frameArt:SetPoint('TOP',f,'TOP',0,-44)
 f.socket=solid('ARTWORK',{0.07,0.05,0.04},1);f.socket:SetSize(68,68);f.socket:SetPoint('CENTER',f.frameArt,'CENTER',0,0)
 f.portrait=W.Portrait(f,'l');f.portrait:SetPoint('CENTER',f.frameArt,'CENTER',0,0)
 f.name=text(f,D.type.body+2,'text','display');f.name:SetPoint('TOP',f.frameArt,'BOTTOM',0,-7);f.name:SetWidth(W_-18);f.name:SetWordWrap(false);ink(f.name,INK)
 f.who=text(f,D.type.small,'muted','body');f.who:SetPoint('TOP',f.name,'BOTTOM',0,-2);f.who:SetWidth(W_-18);f.who:SetWordWrap(false);ink(f.who,INK2)
 f.where=text(f,D.type.small,'muted','body');f.where:SetPoint('TOP',f.who,'BOTTOM',0,-1);f.where:SetWidth(W_-18);f.where:SetWordWrap(false);ink(f.where,INK2)
 f.rewardLabel=text(f,D.type.kicker,'muted','narrow');f.rewardLabel:SetPoint('BOTTOM',f,'BOTTOM',0,60);f.rewardLabel:SetText('REWARD');ink(f.rewardLabel,INK2)
 f.reward=text(f,D.type.numberLarge-3,'gold','display');f.reward:SetPoint('BOTTOM',f,'BOTTOM',0,36);ink(f.reward,BROWN)
 f.ribbon=solid('ARTWORK',RED,1);f.ribbon:SetPoint('BOTTOMLEFT',f,'BOTTOMLEFT',5,5);f.ribbon:SetPoint('BOTTOMRIGHT',f,'BOTTOMRIGHT',-5,5);f.ribbon:SetHeight(20)
 f.stamp=text(f,D.type.small,'success','narrow');f.stamp:SetPoint('CENTER',f.ribbon,'CENTER',0,0);f.stamp:SetWidth(W_-20);f.stamp:SetJustifyH('CENTER');f.stamp:SetTextColor(0.96,0.92,0.80,1)
 function f:Set(b,selected)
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
  -- Honest unknowns: say what has not been observed instead of printing a bare "Unknown".
  local who=D.Portrait.Describe(b.race,b.class)
  if who=='Unknown' then who='Identity unknown' end
  self.who:SetText(who..(level and (' · '..level) or ''))
  local where=b.zone or ''
  if b.seenAge then where=(where~='' and (where..' · ') or '')..D.Age(b.seenAge) end
  if where=='' then where='Last seen: unknown' end
  self.where:SetText(where)
  local reward=tostring(b.reward or '');if reward=='' then reward='—' end
  self.reward:SetText(reward)
  local stamp=stampFor(b.status)
  self.stamp:SetText(stamp)
  -- Ribbon colour follows the outcome: green while active, deep red once closed or withdrawn.
  if stamp=='' then self.ribbon:Hide() else
   self.ribbon:Show()
   if (b.status or ''):lower()=='active' then paintTex(self.ribbon,{0.18,0.36,0.17,1}) else paintTex(self.ribbon,RED) end
  end
  for _,e in ipairs(self.select) do e:SetShown(selected and true or false) end
  self.state={tier=tier,target=b.target,reward=reward,stamp=stamp,textured=path~=nil,portrait=self.portrait.state,selected=selected and true or false}
 end
 return f
end

function W.BountyListRow(parent,width)
 local f=frame(parent,width or 520,D.size.rowHeight)
 f.bg=fill(f,'row','BACKGROUND');f.bg:SetAllPoints(f)
 f.portrait=W.Portrait(f,'m');f.portrait:SetPoint('LEFT',f,'LEFT',10,0)
 f.name=text(f,D.type.body+1,'text','display');f.name:SetPoint('TOPLEFT',f.portrait,'TOPRIGHT',10,-2)
 f.where=text(f,D.type.small,'muted','body');f.where:SetPoint('TOPLEFT',f.name,'BOTTOMLEFT',0,-2)
 f.reward=text(f,D.type.number,'gold','display');f.reward:SetPoint('RIGHT',f,'RIGHT',-104,0);f.reward:SetJustifyH('RIGHT');f.reward:SetWidth(88)
 f.stamp=text(f,D.type.small,'success','narrow');f.stamp:SetPoint('RIGHT',f,'RIGHT',-14,0);f.stamp:SetWidth(84);f.stamp:SetJustifyH('RIGHT')
 local textW=math.max(120,(width or 520)-10-D.size.portrait.m-10-104-88-12)
 f.name:SetWidth(textW);f.name:SetJustifyH('LEFT');if f.name.SetWordWrap then f.name:SetWordWrap(false) end
 f.where:SetWidth(textW);f.where:SetJustifyH('LEFT');if f.where.SetWordWrap then f.where:SetWordWrap(false) end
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
