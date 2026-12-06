-- War Room Dispatch Board: the World PvP leaderboard window.
-- Read-only presentation: reads K.Dispatch.Data, writes no SavedVariables, sends
-- no addon messages and owns no permissions. Normal 1040x680 and compact 760x560
-- are chosen from the effective viewport on every show; nothing about the mode is saved.
local K=KWC
local B=K.Dispatch or {};K.Dispatch=B
local T,D,G=B.Theme,B.Data,B.Theme.geometry
local Board={};B.Board=Board

local state={scope='all',page=1,selected=nil,menu=false,mode='normal'}
Board.state=state
local frame,L,reg,rows,measurer,digitW,commaW
local ROW_COUNT=12
local READOUT_W,NOTE_W,NUMERAL_W=118,112,44

-- ---------------------------------------------------------------- layout (pure)
function Board.Viewport()
 if Board.viewportOverride then return Board.viewportOverride[1],Board.viewportOverride[2] end
 local p=UIParent
 return p and p:GetWidth() or 0,p and p:GetHeight() or 0
end

-- Normal only when BOTH dimensions fit with margin; unknown viewport is compact.
function Board.ResolveMode(vw,vh)
 if not vw or not vh then vw,vh=Board.Viewport() end
 local n=G.normal
 if (vw or 0)>=n.w+2*G.margin and (vh or 0)>=n.h+2*G.margin then return 'normal' end
 return 'compact'
end

function Board.Layout(mode)
 local size=G[mode] or G.normal
 local out={mode=mode,w=size.w,h=size.h}
 out.railW=mode=='normal' and G.rail or 0
 out.contentX=out.railW+G.inset
 out.contentW=out.w-out.railW-2*G.inset
 out.listTop=G.bar+G.inset+G.header+G.colHeader
 out.listH=out.h-out.listTop-G.footer-G.inset
 out.capacity=math.min(ROW_COUNT,math.max(1,math.floor(out.listH/G.row)))
 out.inlineDossier=mode=='normal' and (out.contentW-G.dossier-G.gap>=560)
 out.rowW=out.contentW-(out.inlineDossier and (G.dossier+G.gap) or 0)
 out.detail=mode=='normal'
 out.nameW=out.rowW-NUMERAL_W-(G.portrait+10)-READOUT_W-NOTE_W-28
 return out
end

-- ---------------------------------------------------------------- palette registry
local function R(obj,kind,key,alpha) reg[#reg+1]={obj=obj,kind=kind,key=key,alpha=alpha};return obj end
local function applyPalette(pal)
 for _,r in ipairs(reg) do
  local c=pal[r.key]
  if c then
   if r.kind=='tex' then T.Paint(r.obj,c,r.alpha) else r.obj:SetTextColor(c[1],c[2],c[3],1) end
  end
 end
end

local function fill(parent,layer,key,alpha) local t=T.Fill(parent,layer);return R(t,'tex',key,alpha) end
local function text(parent,size,key,justify) local fs=T.Text(parent,size,nil,justify);return R(fs,'fs',key) end

-- ---------------------------------------------------------------- helpers
local function tip(owner,lines)
 if not (GameTooltip and GameTooltip.SetOwner) then return end
 GameTooltip:SetOwner(owner,'ANCHOR_RIGHT')
 for i,line in ipairs(lines) do if i==1 then GameTooltip:SetText(line) else GameTooltip:AddLine(line,0.8,0.8,0.8) end end
 GameTooltip:Show()
end
local function untip() if GameTooltip and GameTooltip.Hide then GameTooltip:Hide() end end

local function button(parent,label,w,h,onClick)
 local b=CreateFrame('Button',nil,parent)
 b:SetSize(w,h)
 b.bg=fill(b,'BACKGROUND','row')
 b.bg:SetAllPoints(b)
 b.edge=fill(b,'BORDER','trim');b.edge:SetPoint('BOTTOMLEFT');b.edge:SetPoint('BOTTOMRIGHT');b.edge:SetHeight(1)
 b.label=text(b,13,'text','CENTER');b.label:SetAllPoints(b);b.label:SetText(label)
 b:SetScript('OnClick',function(self) if self.enabled~=false and onClick then onClick(self) end end)
 function b:SetEnabledState(on)
  self.enabled=on and true or false
  self.label:SetAlpha(self.enabled and 1 or 0.4)
 end
 b.enabled=true
 return b
end

-- Row portrait: native atlas, else class sheet crop, else matte tile with initials.
local function setPortrait(row,e)
 local P=K.Design and K.Design.Portrait
 local tex=row.face
 tex:SetTexCoord(0,1,0,1)
 if P and P.Resolve then
  local r=P.Resolve(e.race,e.class,e.sex)
  if r.raceAtlas and tex.SetAtlas then tex:SetAtlas(r.raceAtlas);row.faceKind='atlas';return end
  if r.classCoords then
   tex:SetTexture(P.classTexture);tex:SetTexCoord(r.classCoords[1],r.classCoords[2],r.classCoords[3],r.classCoords[4])
   row.faceKind='class';return
  end
 end
 row.faceKind='unknown'
 T.Paint(tex,{0.12,0.12,0.12},1)
end

-- Segmented HK readout: fixed digit cells, narrower punctuation slots, right-anchored.
local function setReadout(row,str)
 for _,c in ipairs(row.cells) do c:Hide() end
 if str==D.dash or not str:match('^%d') then
  local c=row.cells[1];c:ClearAllPoints();c:SetPoint('RIGHT',row,'RIGHT',-12,0);c:SetWidth(READOUT_W);c:SetJustifyH('RIGHT');c:SetText(str);c:Show()
  return
 end
 local grouped=T.Group(str:gsub('%D',''))
 local x,i=12,0
 for k=#grouped,1,-1 do
  i=i+1
  local ch=grouped:sub(k,k)
  local w=ch==',' and commaW or digitW
  local c=row.cells[i]
  if c then
   c:ClearAllPoints();c:SetWidth(w);c:SetJustifyH('CENTER');c:SetText(ch)
   c:SetPoint('RIGHT',row,'RIGHT',-x,0);c:Show()
  end
  x=x+w
 end
end

-- ---------------------------------------------------------------- build
local NAV={
 {label='Leaderboard',route=nil,current=true},
 {group='OPERATIONS'},
 {label='Bounty Board',route='Bounty Board'},
 {label='Calls to Arms',route='Calls to Arms'},
 {label='Field Intel',route='World PvP Deaths'},
 {label='Guild Records',route='Guild Records'},
 {group='SYSTEM'},
 {label='Alerts',route='Alerts'},
 {label='Settings',route='Settings'},
}
Board.nav=NAV

local function navigate(route)
 Board.Hide()
 if route and K.UI and K.UI.Open then K.UI.Open(route) end
end

local notchArt={}
local function buildNav(parent,width,tops)
 local y=tops
 local items={}
 for _,item in ipairs(NAV) do
  if item.group then
   local fs=text(parent,10,'muted');fs:SetPoint('TOPLEFT',parent,'TOPLEFT',14,-y-6);fs:SetText(item.group)
   y=y+24;items[#items+1]=fs
  else
   local b=button(parent,item.label,width-16,30,function() if not item.current then navigate(item.route) end end)
   b:SetPoint('TOPLEFT',parent,'TOPLEFT',8,-y)
   b.label:SetJustifyH('LEFT');b.label:ClearAllPoints();b.label:SetPoint('LEFT',b,'LEFT',14,0)
   if item.current then
    local notch=fill(b,'ARTWORK','accent');notch:SetPoint('TOPLEFT');notch:SetPoint('BOTTOMLEFT');notch:SetWidth(4)
    b.notch=notch
    local art=b:CreateTexture(nil,'OVERLAY');art:SetSize(16,16);art:SetPoint('LEFT',b,'LEFT',-2,0)
    notchArt[#notchArt+1]={art=art,fill=notch}
   end
   y=y+34;items[#items+1]=b
  end
 end
 return items
end

local function buildRow(i)
 local row=CreateFrame('Button',nil,frame.list)
 row:SetHeight(G.row)
 row.bg=fill(row,'BACKGROUND','row');row.bg:SetAllPoints(row)
 row.sel=fill(row,'ARTWORK','inset',0.9);row.sel:SetAllPoints(row);row.sel:Hide()
 row.medal=fill(row,'OVERLAY','accent');row.medal:SetPoint('TOPLEFT');row.medal:SetPoint('BOTTOMLEFT');row.medal:SetWidth(2)
 row.numeral=text(row,16,'text','CENTER');row.numeral:SetPoint('LEFT',row,'LEFT',8,0);row.numeral:SetWidth(NUMERAL_W-12)
 row.faceFrame=fill(row,'ARTWORK','trim');row.faceFrame:SetSize(G.portrait+2,G.portrait+2);row.faceFrame:SetPoint('LEFT',row,'LEFT',NUMERAL_W+6,0)
 row.face=row:CreateTexture(nil,'OVERLAY');row.face:SetSize(G.portrait,G.portrait);row.face:SetPoint('CENTER',row.faceFrame,'CENTER')
 local nameX=NUMERAL_W+6+G.portrait+10
 row.name=text(row,15,'text');row.name:SetPoint('TOPLEFT',row,'TOPLEFT',nameX,-5)
 row.line2=text(row,11,'muted');row.line2:SetPoint('TOPLEFT',row,'TOPLEFT',nameX,-24)
 row.note=text(row,11,'muted','RIGHT');row.note:SetWidth(NOTE_W);row.note:SetPoint('RIGHT',row,'RIGHT',-(READOUT_W+16),0)
 row.cells={}
 for c=1,9 do local fs=text(row,18,'text','CENTER');fs:SetHeight(G.row);row.cells[c]=fs end
 row:SetScript('OnClick',function(self) if self.entry then Board.Select(self.entry.name) end end)
 row:SetScript('OnEnter',function(self)
  if not self.entry then return end
  local e=self.entry
  local lines={e.name,e.display.note or 'World PvP honorable kills'}
  if e.display.detail then lines[#lines+1]=e.display.detail end
  tip(self,lines)
 end)
 row:SetScript('OnLeave',untip)
 return row
end

local function buildDossier()
 local d=CreateFrame('Frame',nil,frame)
 d:SetSize(G.dossier,300)
 d.bg=fill(d,'BACKGROUND','rail');d.bg:SetAllPoints(d)
 local e=fill(d,'BORDER','trim');e:SetPoint('TOPLEFT');e:SetPoint('BOTTOMLEFT');e:SetWidth(2)
 d.faceFrame=fill(d,'ARTWORK','trim');d.faceFrame:SetSize(62,62);d.faceFrame:SetPoint('TOPLEFT',d,'TOPLEFT',16,-16)
 d.face=d:CreateTexture(nil,'OVERLAY');d.face:SetSize(58,58);d.face:SetPoint('CENTER',d.faceFrame,'CENTER')
 d.name=text(d,16,'text');d.name:SetPoint('TOPLEFT',d,'TOPLEFT',86,-20);d.name:SetWidth(G.dossier-100)
 d.sub=text(d,12,'muted');d.sub:SetPoint('TOPLEFT',d,'TOPLEFT',86,-42);d.sub:SetWidth(G.dossier-100)
 d.hk=text(d,26,'accent');d.hk:SetPoint('TOPLEFT',d,'TOPLEFT',16,-96);d.hk:SetWidth(G.dossier-32)
 d.hkLabel=text(d,11,'muted');d.hkLabel:SetPoint('TOPLEFT',d,'TOPLEFT',16,-130);d.hkLabel:SetWidth(G.dossier-32)
 d.lines={}
 for i=1,5 do local fs=text(d,12,'text');fs:SetPoint('TOPLEFT',d,'TOPLEFT',16,-152-(i-1)*20);fs:SetWidth(G.dossier-32);d.lines[i]=fs end
 d.close=button(d,'Close',64,22,function() Board.Select(nil) end)
 d.close:SetPoint('BOTTOMRIGHT',d,'BOTTOMRIGHT',-12,12)
 d.face.SetPortrait=nil
 d:Hide()
 return d
end

local function build()
 if frame then return frame end
 reg={}
 frame=CreateFrame('Frame','KWCDispatchBoard',UIParent)
 frame:SetFrameStrata('DIALOG');frame:SetToplevel(true)
 frame:SetMovable(true);frame:EnableMouse(true);frame:SetClampedToScreen(true)
 frame:SetPoint('CENTER')
 frame:Hide()
 if UISpecialFrames then table.insert(UISpecialFrames,'KWCDispatchBoard') end

 frame.shadow=fill(frame,'BACKGROUND','shadow');frame.shadow:SetPoint('TOPLEFT',frame,'TOPLEFT',-3,3);frame.shadow:SetPoint('BOTTOMRIGHT',frame,'BOTTOMRIGHT',3,-3)
 frame.body=fill(frame,'BACKGROUND','frame');frame.body:SetAllPoints(frame)
 -- registered bezel (palette-aware)
 local e=G.edge
 local function edge(p1,p2,w,h)
  local t=fill(frame,'BORDER','trim');t:SetPoint(p1);t:SetPoint(p2);if w then t:SetWidth(w) end if h then t:SetHeight(h) end
 end
 edge('TOPLEFT','TOPRIGHT',nil,e);edge('BOTTOMLEFT','BOTTOMRIGHT',nil,e);edge('TOPLEFT','BOTTOMLEFT',e,nil);edge('TOPRIGHT','BOTTOMRIGHT',e,nil)

 -- faction art: rails 16px deep, 32px caps; sits above the matte bezel, below content overlays
 frame.art=CreateFrame('Frame',nil,frame);frame.art:SetAllPoints(frame);frame.art:SetFrameLevel(frame:GetFrameLevel()+5)
 frame.art:EnableMouse(false)
 local function piece(name,layer,w,h)
  local t=frame.art:CreateTexture(nil,layer or 'ARTWORK');if w then t:SetSize(w,h) end
  frame.artPieces[name]=t;return t
 end
 frame.artPieces={}
 local rt,rb,rl,rr=piece('frame_top'),piece('frame_bottom'),piece('frame_left'),piece('frame_right')
 rt:SetPoint('TOPLEFT',frame.art,'TOPLEFT',32,0);rt:SetPoint('TOPRIGHT',frame.art,'TOPRIGHT',-32,0);rt:SetHeight(16)
 rb:SetPoint('BOTTOMLEFT',frame.art,'BOTTOMLEFT',32,0);rb:SetPoint('BOTTOMRIGHT',frame.art,'BOTTOMRIGHT',-32,0);rb:SetHeight(16)
 rl:SetPoint('TOPLEFT',frame.art,'TOPLEFT',0,-32);rl:SetPoint('BOTTOMLEFT',frame.art,'BOTTOMLEFT',0,32);rl:SetWidth(16)
 rr:SetPoint('TOPRIGHT',frame.art,'TOPRIGHT',0,-32);rr:SetPoint('BOTTOMRIGHT',frame.art,'BOTTOMRIGHT',0,32);rr:SetWidth(16)
 local ctl,ctr,cbr,cbl=piece('cap_tl','OVERLAY',32,32),piece('cap_tr','OVERLAY',32,32),piece('cap_br','OVERLAY',32,32),piece('cap_bl','OVERLAY',32,32)
 ctl:SetPoint('TOPLEFT');ctr:SetPoint('TOPRIGHT');cbr:SetPoint('BOTTOMRIGHT');cbl:SetPoint('BOTTOMLEFT')

 -- identity bar (drag handle)
 frame.bar=CreateFrame('Frame',nil,frame)
 frame.bar:SetPoint('TOPLEFT',frame,'TOPLEFT',0,0);frame.bar:SetPoint('TOPRIGHT',frame,'TOPRIGHT',0,0);frame.bar:SetHeight(G.bar)
 frame.bar:EnableMouse(true);frame.bar:RegisterForDrag('LeftButton')
 frame.bar:SetScript('OnDragStart',function() frame:StartMoving() end)
 frame.bar:SetScript('OnDragStop',function() frame:StopMovingOrSizing() end)
 frame.barBg=fill(frame.bar,'ARTWORK','inset');frame.barBg:SetAllPoints(frame.bar)
 frame.seam=fill(frame.bar,'OVERLAY','shadow');frame.seam:SetPoint('BOTTOMLEFT');frame.seam:SetPoint('BOTTOMRIGHT');frame.seam:SetHeight(G.seam)
 frame.crest=fill(frame.bar,'OVERLAY','accent');frame.crest:SetSize(6,24);frame.crest:SetPoint('LEFT',frame.bar,'LEFT',16,0)
 frame.crestArt=frame.art:CreateTexture(nil,'OVERLAY');frame.crestArt:SetSize(28,28);frame.crestArt:SetPoint('LEFT',frame.bar,'LEFT',22,0)
 frame.artPieces.standard_inset=frame.crestArt
 frame.brand=text(frame.bar,14,'text');frame.brand:SetPoint('LEFT',frame.bar,'LEFT',58,0);frame.brand:SetText('KEEPERS WAR COMMAND')
 frame.faction=text(frame.bar,11,'muted','RIGHT');frame.faction:SetPoint('RIGHT',frame.bar,'RIGHT',-96,0)
 frame.menuBtn=button(frame.bar,'Menu',64,26,function() state.menu=not state.menu;Board.Render() end)
 frame.menuBtn:SetPoint('RIGHT',frame.bar,'RIGHT',-84,0)
 frame.closeBtn=button(frame.bar,'Close',60,26,function() Board.Hide() end)
 frame.closeBtn:SetPoint('RIGHT',frame.bar,'RIGHT',-12,0)

 -- rail (normal) and in-frame menu (compact) share the nav definition
 frame.rail=CreateFrame('Frame',nil,frame)
 frame.rail:SetPoint('TOPLEFT',frame,'TOPLEFT',0,-G.bar);frame.rail:SetPoint('BOTTOMLEFT',frame,'BOTTOMLEFT',0,0);frame.rail:SetWidth(G.rail)
 frame.railBg=fill(frame.rail,'ARTWORK','rail');frame.railBg:SetAllPoints(frame.rail)
 frame.railEdge=fill(frame.rail,'OVERLAY','trim');frame.railEdge:SetPoint('TOPRIGHT');frame.railEdge:SetPoint('BOTTOMRIGHT');frame.railEdge:SetWidth(1)
 buildNav(frame.rail,G.rail,16)
 frame.menu=CreateFrame('Frame',nil,frame)
 frame.menu:SetFrameLevel(frame:GetFrameLevel()+20)
 frame.menu:SetSize(G.rail+24,330);frame.menu:SetPoint('TOPRIGHT',frame,'TOPRIGHT',-84,-G.bar)
 frame.menuBg=fill(frame.menu,'BACKGROUND','rail');frame.menuBg:SetAllPoints(frame.menu)
 local me=fill(frame.menu,'BORDER','trim');me:SetPoint('BOTTOMLEFT');me:SetPoint('BOTTOMRIGHT');me:SetHeight(1)
 buildNav(frame.menu,G.rail+24,10)
 frame.menu:Hide()

 -- content
 frame.title=text(frame,26,'text');frame.title:SetText(D.title)
 frame.subtitle=text(frame,13,'muted');frame.subtitle:SetText(D.subtitle)
 frame.scopeAll=button(frame,'Guild',70,24,function() Board.SetScope('all') end)
 frame.scopeOnline=button(frame,'Online',70,24,function() Board.SetScope('online') end)
 frame.hdr={}
 for k,label in ipairs({'#','Keeper','Status','World PvP HKs'}) do frame.hdr[k]=text(frame,11,'muted',k==4 and 'RIGHT' or (k==1 and 'CENTER' or 'LEFT'));frame.hdr[k]:SetText(label) end
 frame.hdrRule=fill(frame,'ARTWORK','trim')
 frame.list=CreateFrame('Frame',nil,frame)
 frame.empty=text(frame.list,14,'muted','CENTER')
 rows={}
 for i=1,ROW_COUNT do rows[i]=buildRow(i) end
 frame.dossier=buildDossier()

 -- fixed footer
 frame.footerBg=fill(frame,'ARTWORK','rail');frame.footerBg:SetPoint('BOTTOMLEFT',frame,'BOTTOMLEFT',0,0);frame.footerBg:SetPoint('BOTTOMRIGHT',frame,'BOTTOMRIGHT',0,0);frame.footerBg:SetHeight(G.footer)
 frame.footerRule=fill(frame,'OVERLAY','trim');frame.footerRule:SetPoint('BOTTOMLEFT',frame,'BOTTOMLEFT',0,G.footer);frame.footerRule:SetPoint('BOTTOMRIGHT',frame,'BOTTOMRIGHT',0,G.footer);frame.footerRule:SetHeight(1)
 frame.count=text(frame,12,'muted')
 frame.prev=button(frame,'<',28,24,function() Board.SetPage(state.page-1) end)
 frame.next=button(frame,'>',28,24,function() Board.SetPage(state.page+1) end)
 frame.pageText=text(frame,12,'text','CENTER');frame.pageText:SetWidth(90)
 frame.refresh=button(frame,'Refresh',76,24,function() Board.Refresh() end)

 measurer=frame:CreateFontString(nil,'OVERLAY');measurer:Hide()
 digitW,commaW=T.MeasureDigit(measurer,18)

 frame:RegisterEvent('PLAYER_GUILD_UPDATE');frame:RegisterEvent('PLAYER_ENTERING_WORLD')
 frame:SetScript('OnEvent',function() if frame:IsShown() then Board.QueueRefresh() end end)
 frame:SetScript('OnHide',function() untip() end)
 return frame
end

-- Points every art piece at the active faction's TGA, or hides them (matte fallback).
function Board.ApplyArt(fname)
 local on=T.art and true or false
 for name,tex in pairs(frame.artPieces) do
  if on then tex:SetTexture(T.ArtPath(fname,name));tex:Show() else tex:Hide() end
 end
 frame.crest:SetShown(not on)
 for _,n in ipairs(notchArt) do
  if on then n.art:SetTexture(T.ArtPath(fname,'nav_notch'));n.art:Show();n.fill:Hide() else n.art:Hide();n.fill:Show() end
 end
end

-- ---------------------------------------------------------------- arrange + render
local function arrange()
 local c=L
 frame:SetSize(c.w,c.h)
 frame.rail:SetShown(c.mode=='normal')
 frame.menuBtn:SetShown(c.mode=='compact')
 frame.menu:SetShown(c.mode=='compact' and state.menu)
 local x=c.contentX
 frame.title:ClearAllPoints();frame.title:SetPoint('TOPLEFT',frame,'TOPLEFT',x,-(G.bar+G.inset-2))
 frame.subtitle:ClearAllPoints();frame.subtitle:SetPoint('TOPLEFT',frame,'TOPLEFT',x,-(G.bar+G.inset+34))
 frame.scopeOnline:ClearAllPoints();frame.scopeOnline:SetPoint('TOPLEFT',frame,'TOPLEFT',x+c.rowW-70,-(G.bar+G.inset+4))
 frame.scopeAll:ClearAllPoints();frame.scopeAll:SetPoint('RIGHT',frame.scopeOnline,'LEFT',-6,0)
 local hy=-(G.bar+G.inset+G.header+4)
 local nameX=x+NUMERAL_W+6+G.portrait+10
 frame.hdr[1]:ClearAllPoints();frame.hdr[1]:SetPoint('TOPLEFT',frame,'TOPLEFT',x+8,hy);frame.hdr[1]:SetWidth(NUMERAL_W-12)
 frame.hdr[2]:ClearAllPoints();frame.hdr[2]:SetPoint('TOPLEFT',frame,'TOPLEFT',nameX,hy)
 frame.hdr[3]:ClearAllPoints();frame.hdr[3]:SetPoint('TOPLEFT',frame,'TOPLEFT',x+c.rowW-READOUT_W-NOTE_W-16,hy);frame.hdr[3]:SetWidth(NOTE_W);frame.hdr[3]:SetJustifyH('RIGHT')
 frame.hdr[4]:ClearAllPoints();frame.hdr[4]:SetPoint('TOPRIGHT',frame,'TOPLEFT',x+c.rowW-12,hy);frame.hdr[4]:SetWidth(READOUT_W)
 frame.hdrRule:ClearAllPoints();frame.hdrRule:SetPoint('TOPLEFT',frame,'TOPLEFT',x,-(c.listTop-2));frame.hdrRule:SetSize(c.rowW,1)
 frame.list:ClearAllPoints();frame.list:SetPoint('TOPLEFT',frame,'TOPLEFT',x,-c.listTop);frame.list:SetSize(c.rowW,c.capacity*G.row)
 frame.empty:ClearAllPoints();frame.empty:SetPoint('CENTER',frame.list,'CENTER');frame.empty:SetWidth(c.rowW)
 for i,row in ipairs(rows) do
  row:ClearAllPoints();row:SetPoint('TOPLEFT',frame.list,'TOPLEFT',0,-(i-1)*G.row);row:SetWidth(c.rowW)
  row.name:SetWidth(c.nameW);row.line2:SetWidth(c.nameW)
 end
 frame.dossier:ClearAllPoints()
 if c.inlineDossier then frame.dossier:SetPoint('TOPLEFT',frame,'TOPLEFT',x+c.rowW+G.gap,-c.listTop)
 else frame.dossier:SetPoint('TOPRIGHT',frame,'TOPRIGHT',-G.inset,-c.listTop) end
 frame.dossier:SetFrameLevel(frame:GetFrameLevel()+10)
 frame.count:ClearAllPoints();frame.count:SetPoint('BOTTOMLEFT',frame,'BOTTOMLEFT',x,12)
 frame.refresh:ClearAllPoints();frame.refresh:SetPoint('BOTTOMRIGHT',frame,'BOTTOMRIGHT',-G.inset,8)
 frame.next:ClearAllPoints();frame.next:SetPoint('RIGHT',frame.refresh,'LEFT',-16,0)
 frame.pageText:ClearAllPoints();frame.pageText:SetPoint('RIGHT',frame.next,'LEFT',-4,0)
 frame.prev:ClearAllPoints();frame.prev:SetPoint('RIGHT',frame.pageText,'LEFT',-4,0)
end

local function fillDossier(e,list)
 local d=frame.dossier
 setPortrait({face=d.face},e)
 T.Fit(d.name,e.name,G.dossier-100)
 local P=K.Design and K.Design.Portrait
 d.sub:SetText(P and P.Describe and P.Describe(e.race,e.class) or 'Unknown')
 d.hk:SetText(e.display.text=='' and D.dash or (e.display.ranked and T.Group(e.value) or e.display.text))
 d.hkLabel:SetText('World PvP honorable kills')
 local Ranks=K.Design and K.Design.Ranks
 local i=0
 local function line(s) i=i+1;if d.lines[i] then d.lines[i]:SetText(s);d.lines[i]:Show() end end
 for _,fs in ipairs(d.lines) do fs:SetText('');fs:Hide() end
 if e.position then line('Board position: #'..e.position..' of '..tostring(list.ranked)) else line('Unranked') end
 local title=Ranks and Ranks.Title and e.rank and Ranks.Title(e.rank,K.Dispatch.faction)
 line('Honor rank: '..(title or 'Unknown'))
 if e.class then line('Class: '..tostring(e.class):sub(1,1):upper()..tostring(e.class):sub(2):lower()) end
 if e.display.note then line(e.display.note..(e.display.detail and (' \194\183 '..e.display.detail) or '')) end
 if e.zone and e.zone~='' then line('Zone: '..e.zone) end
end

function Board.Render()
 if not frame then return end
 local pal,fname=T.Faction()
 K.Dispatch.faction=fname
 applyPalette(pal)
 frame.faction:SetText(fname:upper())
 Board.ApplyArt(fname)
 state.mode=Board.ResolveMode()
 L=Board.Layout(state.mode)
 arrange()

 local all=D.Rows(state.scope)
 local ranked=0
 for _,e in ipairs(all) do if e.position then ranked=ranked+1 end end
 local cap=L.capacity
 local pages=math.max(1,math.ceil(#all/cap))
 if state.page>pages then state.page=pages end
 if state.page<1 then state.page=1 end

 local selectedEntry
 for i,row in ipairs(rows) do
  local e=all[(state.page-1)*cap+i]
  if i>cap or not e then row.entry=nil;row:Hide()
  else
   row.entry=e;row:Show()
   T.Paint(row.bg,(i%2==0) and pal.rowAlt or pal.row,1)
   row.numeral:SetText(e.position and tostring(e.position) or D.dash)
   local medal=e.position and e.position<=3 and T.medal[e.position]
   if medal then T.Paint(row.medal,medal,1);row.medal:Show() else row.medal:Hide() end
   setPortrait(row,e)
   T.Fit(row.name,e.name..(e.me and ' (you)' or ''),L.nameW)
   local Ranks=K.Design and K.Design.Ranks
   local P=K.Design and K.Design.Portrait
   local detail
   if L.detail then
    local d1=P and P.Describe and P.Describe(e.race,e.class) or 'Unknown'
    local t=Ranks and Ranks.Title and e.rank and Ranks.Title(e.rank,fname)
    detail=d1..(t and (' \194\183 '..t) or '')
   end
   row.line2:SetText(detail or '');T.Fit(row.line2,detail or '',L.nameW)
   row.note:SetText(e.display.note or '')
   if e.display.note then
    local c=e.display.ranked and pal.muted or T.warn
    row.note:SetTextColor(c[1],c[2],c[3],1)
   end
   setReadout(row,e.display.text)
   local sel=state.selected and state.selected==e.name
   if sel then row.sel:Show();selectedEntry=e else row.sel:Hide() end
  end
 end
 if state.selected and not selectedEntry then state.selected=nil end

 frame.empty:SetText(#all==0 and (state.scope=='online' and 'No guildmates online with World PvP stats.' or D.emptyText) or '')
 frame.pageText:SetText('Page '..state.page..' / '..pages)
 frame.prev:SetEnabledState(state.page>1);frame.next:SetEnabledState(state.page<pages)
 local when=D.LastUpdate(all)
 frame.count:SetText(#all..' keepers \194\183 '..ranked..' ranked'..(when and (' \194\183 updated '..date('%Y-%m-%d %H:%M',when)) or ''))
 frame.scopeAll.label:SetAlpha(state.scope=='all' and 1 or 0.55)
 frame.scopeOnline.label:SetAlpha(state.scope=='online' and 1 or 0.55)

 if selectedEntry then fillDossier(selectedEntry,{ranked=ranked});frame.dossier:Show() else frame.dossier:Hide() end
 Board.last={all=all,pages=pages,ranked=ranked,rows=rows}
end

-- ---------------------------------------------------------------- public api
function Board.Select(name)
 if state.selected==name then name=nil end
 state.selected=name
 Board.Render()
end
function Board.SetScope(scope)
 if scope~='all' and scope~='online' then return end
 if state.scope==scope then return end
 state.scope=scope;state.page=1;state.selected=nil
 Board.Render()
end
function Board.SetPage(n)
 n=math.floor(tonumber(n) or 1)
 if n==state.page then return end
 state.page=n;state.selected=nil
 Board.Render()
end
function Board.QueueRefresh()
 if state.queued then return end
 if C_Timer and C_Timer.After then
  state.queued=true
  C_Timer.After(0.25,function() state.queued=false;if frame and frame:IsShown() then Board.Render() end end)
 else Board.Render() end
end
-- One guarded refresh: ask the engine for a local re-read, then redraw once.
function Board.Refresh()
 if K.PvP and K.PvP.RefreshMyStats then pcall(K.PvP.RefreshMyStats) end
 Board.Render()
 return true
end
function Board.Show()
 build()
 state.menu=false
 Board.Render()
 frame:Show()
end
function Board.Hide() if frame then frame:Hide() end end
function Board.IsShown() return frame and frame:IsShown() or false end
function Board.Toggle() if Board.IsShown() then Board.Hide() else Board.Show() end end
function Board.Frame() build();return frame end
Board.Rows=function() return rows end
