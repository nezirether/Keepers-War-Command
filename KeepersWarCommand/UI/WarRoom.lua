-- KWC 2.0 public interface: The War Room.
-- Structure: left rail (brand + grouped navigation + officer launch), top status
-- strip (page title, guild/sync/instance chips), and a content host where pages
-- are built lazily and refreshed in place (no full rebuild per sync message).
local K=KWC
local Kit,S=K.Kit,K.WarRoomSkin
local OWNER=S.OWNER
local W={pages={},order={},groups={},PrivatePageSupported=true};K.WarRoom2=W

W.GROUPS={
 {id='ops',label='War Room'},
 {id='guild',label='Guild Support'},
 {id='system',label='Advanced'},
}
-- page={id,title,subtitle,group,Build(page,host),Update(page),Badge()->n,OnShow(page,arg)}
function W.Register(page)
 for _,group in ipairs(W.GROUPS) do if page.group==group.id then page.groupLabel=group.label;break end end
 W.pages[page.id]=page
 W.order[#W.order+1]=page
 return page
end

local frame,rail,strip,content,current
local embeddedHost -- the native window this War Room is currently embedded in (nil = standalone)
local navButtons={}
local navScroll
local navRows,navContent={},nil
local function pageAllowed(page)
 if not page or not page.CanShow then return page~=nil end
 local ok,allowed=pcall(page.CanShow);return ok and allowed==true
end
local RAIL_W,STRIP_H=212,72
-- Guild Services was removed from KWC 3.0 (engine data and protocol stay for compatibility).
local HALL={}
local inHall={}
local hallLast,hallTabs='services',nil
local function badgeCount(page)
 local n=page and page.Badge and select(2,pcall(page.Badge))
 return type(n)=='number' and n>0 and n or 0
end
local function badgeText(n) return n>99 and '99+' or tostring(n) end
local function updateHallTabs()
 if not hallTabs then return end
 local shown=current and inHall[current.id] and true or false
 hallTabs:SetShown(shown);W.pageSub:SetShown(not shown)
 for i,s in ipairs(hallTabs.segs) do
  local n=badgeCount(W.pages[HALL[i][1]])
  s.text:SetText(HALL[i][2]..(n>0 and ' ('..badgeText(n)..')' or ''))
 end
 hallTabs:Update()
end
local NAV_ORDER={dashboard=1,leaderboards=2,pvp=3,bounties=4,rivalries=5,cta=6,records=7,
 services=8,['officer-command']=9,alerts=10,settings=11}
local CLASSIC_ICON={dashboard='iconShield',bounties='iconScroll',cta='iconSword',leaderboards='iconTrophy',
 pvp='iconSkull',rivalries='iconSword',['officer-command']='iconCrown',records='iconFlag',
 services='iconAnvil',alerts='iconFlag',settings='iconGear'}
local V3_NAV_ICON={dashboard='navDashboard',bounties='navBounty',cta='navCta',leaderboards='navLeaderboards',
 ['officer-command']='navWarCouncil',services='navServices',alerts='navAlerts',settings='navSettings',
 pvp='navPvP',records='navRecords'}
local V3_PAGE_HEADER={dashboard='headerDashboard',bounties='headerBounty',cta='headerCta',
 leaderboards='headerLeaderboards',settings='headerSettings',['officer-command']='headerWarCouncil',
 pvp='headerCta',rivalries='headerLeaderboards',records='headerDashboard',alerts='headerSettings'} -- every page wears an ornate page header, like Settings

local function settings() return KWCDB and KWCDB.settings or {} end
-- Illustrations beside the title on pages without their own header artwork.
local PAGE_CREST={pvp='heroCall',records='heroRecords',services='heroGroup',alerts='navAlerts'}

local function saveGeometry()
 if not frame or not KWCDB or embeddedHost then return end
 local point,_,rel,x,y=frame:GetPoint(1)
 KWCDB.settings.ui2Window={point=point,rel=rel,x=x,y=y,w=frame:GetWidth(),h=frame:GetHeight()}
end
local function availableSize()
 local sw,sh=UIParent:GetWidth(),UIParent:GetHeight()
 return math.max(1,sw-32),math.max(1,sh-48)
end

function W.FitWindow()
 if not frame then return end
 if embeddedHost then return W.LayoutEmbedded() end
 local sw,sh=availableSize()
 local requested=Kit.Clamp(settings().ui2Scale or 1,0.75,1.35)
 local scale=math.min(requested,sw/900,sh/560)
 frame:SetScale(scale)
 local maxW=Kit.Clamp(sw/scale,900,1700)
 local maxH=Kit.Clamp(sh/scale,560,1100)
 if frame.SetResizeBounds then frame:SetResizeBounds(900,560,maxW,maxH)
 elseif frame.SetMaxResize then frame:SetMaxResize(maxW,maxH) end
 frame:SetSize(Kit.Clamp(frame:GetWidth(),900,maxW),Kit.Clamp(frame:GetHeight(),560,maxH))
end

local function restoreGeometry()
 local g=settings().ui2Window
 frame:ClearAllPoints()
 frame:SetSize(Kit.Clamp(g and g.w or 1180,900,1700),Kit.Clamp(g and g.h or 760,560,1100))
 W.FitWindow()
 if g and g.point and type(g.x)=='number' then frame:SetPoint(g.point,UIParent,g.rel or g.point,g.x,g.y)
 else frame:SetPoint('CENTER',UIParent,'CENTER',0,20) end
end

-- Officer launch: visible only when the officer add-on is loaded and the live
-- roster says this character is War Council or Warchief. The officer add-on
-- performs its own fail-closed authorization when opened.
local function officerAvailable()
 return K.Officer and type(K.Officer.Open)=='function' and K.IsOfficer and K.IsOfficer()
end

local function buildRail()
 rail=CreateFrame('Frame',nil,frame)
 rail:SetPoint('TOPLEFT');rail:SetPoint('BOTTOMLEFT');rail:SetWidth(RAIL_W)
 Kit.Fill(rail,OWNER,'rail');S.Art(rail,'rail')
 local edge=Kit.Rule(rail,OWNER,'lineSoft',false,1);edge:SetPoint('TOPRIGHT');edge:SetPoint('BOTTOMRIGHT')
 -- brand block
 local crest=CreateFrame('Frame',nil,rail)
 crest:SetSize(46,46);crest:SetPoint('TOPLEFT',rail,'TOPLEFT',16,-16);crest:EnableMouse(false)
 local heraldry=S.ThemedTexture(crest,'crestBanner',44,'ARTWORK');heraldry:SetPoint('CENTER')
 local guild=S.Text(rail,'kicker','accentText')
 guild:SetPoint('TOPLEFT',rail,'TOPLEFT',70,-19);guild:SetPoint('RIGHT',rail,'RIGHT',-8,0)
 -- The label is the player's actual guild (never a baked-in name); unguilded players see a neutral line.
 local function guildLabel()
  local ok,name
  if GetGuildInfo then ok,name=pcall(GetGuildInfo,'player') end
  if ok and type(name)=='string' and name~='' and not (issecretvalue and issecretvalue(name)) then return name:upper() end
  return 'NO GUILD'
 end
 guild:SetText(guildLabel())
 if guild.SetWordWrap then guild:SetWordWrap(false) end
 rail:RegisterEvent('PLAYER_GUILD_UPDATE');rail:RegisterEvent('PLAYER_ENTERING_WORLD')
 rail:SetScript('OnEvent',function() guild:SetText(guildLabel()) end)
 rail:HookScript('OnShow',function() guild:SetText(guildLabel()) end)
 local title=Kit.Text(rail,OWNER,'display',21,'text')
 title:SetPoint('TOPLEFT',rail,'TOPLEFT',70,-34);title:SetPoint('RIGHT',rail,'RIGHT',-8,0);title:SetText('War Room')
 local nav
 navScroll,nav=Kit.Scroll(rail);navContent=nav
 navScroll:SetPoint('TOPLEFT',0,-72);navScroll:SetPoint('BOTTOMRIGHT',0,78)
 local divider=Kit.Rule(rail,OWNER,'lineSoft',true,1)
 divider:SetPoint('TOPLEFT',12,-65);divider:SetPoint('TOPRIGHT',-12,-65)
 local y=0
 for _,group in ipairs(W.GROUPS) do
  local items={}
  for _,p in ipairs(W.order) do
   if p.group==group.id and (p.id=='services' or not inHall[p.id]) then items[#items+1]=p end
  end
  table.sort(items,function(a,b) return (NAV_ORDER[a.id] or 100)<(NAV_ORDER[b.id] or 100) end)
  if #items>0 then
   local label=S.Text(nav,'kicker','accentText');label:SetPoint('TOPLEFT',18,y-11);label:SetText(group.label:upper())
   navRows[#navRows+1]={frame=label,header=true,group=group.id}
   y=y-26
   for _,p in ipairs(items) do
    local b=CreateFrame('Button',nil,nav)
    b:SetPoint('TOPLEFT',8,y);b:SetPoint('RIGHT',nav,'RIGHT',-12,0);b:SetHeight(28)
    b.contentTop=-y
    b.bg=Kit.Fill(b,OWNER,'rail')
    b.bar=Kit.Rule(b,OWNER,'accent',false,3);b.bar:SetPoint('TOPLEFT');b.bar:SetPoint('BOTTOMLEFT');b.bar:Hide()
    b.iconKey=V3_NAV_ICON[p.id] or CLASSIC_ICON[p.id] or 'iconFlag'
    b.icon=S.ThemedTexture(b,b.iconKey,20,'ARTWORK',2);b.icon:SetPoint('LEFT',8,0)
    b.text=S.Text(b,'body','muted');b.text:SetPoint('LEFT',b.icon,'RIGHT',8,0);b.text:SetPoint('RIGHT',b,'RIGHT',-34,0);b.text:SetText(p.id=='records' and 'Guild Records' or p.id=='services' and 'Guild Hall' or p.title);b.text:SetJustifyH('LEFT')
    b.hall=p.id=='services'
    if b.hall then Kit.Tooltip(b,'Guild Hall','Guild Services and guild management.')
    else Kit.Tooltip(b,p.title,p.subtitle) end
    b.badge=Kit.Text(b,OWNER,'narrow',13,'accentText');b.badge:SetPoint('RIGHT',-10,0)
    b.page=p
    b:SetScript('OnClick',function(self) W.Show(self.hall and hallLast or self.page.id) end)
    b.classicSlice=S.SliceAsset(b,'navSelected',8,256,'BORDER',2,nil,16)
    b.hovered=false
    b:SetScript('OnEnter',function(self)
     self.hovered=true;if not self.selected then Kit.Paint(self.bg,OWNER,'hover','fill') end
     self.classicSlice:SetAsset(self.selected and 'navSelected' or 'navHover')
    end)
    b:SetScript('OnLeave',function(self)
     self.hovered=false;Kit.Paint(self.bg,OWNER,self.selected and 'accentSoft' or 'rail','fill')
     self.classicSlice:SetAsset(self.selected and 'navSelected' or nil)
    end)
    navButtons[#navButtons+1]=b
    navRows[#navRows+1]={frame=b,page=p,group=group.id}
    y=y-33
   end
  end
 end
 nav:SetHeight(-y+5)
 -- officer launch (separate experience, never a War Room page)
 local off=CreateFrame('Button',nil,rail)
 off:SetPoint('BOTTOMLEFT',10,78);off:SetPoint('BOTTOMRIGHT',-10,78);off:SetHeight(44)
 off.bg=Kit.Fill(off,OWNER,'dangerSoft')
 Kit.Border(off,OWNER,'danger',1,0.6)
 off.t=S.Text(off,'body','text');off.t:SetPoint('TOPLEFT',12,-8);off.t:SetPoint('RIGHT',off,'RIGHT',-10,0);off.t:SetText('War Council')
 off.s=S.Text(off,'small','muted');off.s:SetPoint('TOPLEFT',off.t,'BOTTOMLEFT',0,-2);off.s:SetPoint('RIGHT',off,'RIGHT',-10,0);off.s:SetText('Private officer workspace')
 off:SetScript('OnClick',function() if officerAvailable() then Kit.Safe(K.Officer.Open) end end)
 W.officerButton=off
 -- Quick actions on every page: the two things a PvP guild does most are one click from anywhere.
 local quick=CreateFrame('Frame',nil,rail);quick:SetPoint('BOTTOMLEFT',10,40);quick:SetPoint('BOTTOMRIGHT',-10,40);quick:SetHeight(28)
 local qb=S.Button(quick,'Post bounty','secondary',function() W.Show('bounties',{compose=true}) end,92,28);qb:SetPoint('LEFT')
 local qc=S.Button(quick,'New call','secondary',function() W.Show('cta',{compose=true}) end,92,28);qc:SetPoint('RIGHT')
 qb.tipBody='Mark an enemy for the guild. Opens the bounty form.';qc.tipBody='Rally guildmates for World PvP. Opens the call form.'
 W.quickActions=quick
 local foot=S.Text(rail,'small','muted');foot:SetPoint('BOTTOMLEFT',16,18)
 foot:SetText('/kt help')
end

local function buildStrip()
 strip=CreateFrame('Frame',nil,frame)
 strip:SetPoint('TOPLEFT',frame,'TOPLEFT',RAIL_W,0)
 strip:SetPoint('TOPRIGHT',frame,'TOPRIGHT',0,0)
 strip:SetHeight(STRIP_H)
 S.Art(strip,'panel','BACKGROUND')
 local rule=Kit.Rule(strip,OWNER,'lineSoft',true,1);rule:SetPoint('BOTTOMLEFT');rule:SetPoint('BOTTOMRIGHT')
 strip:EnableMouse(true);strip:RegisterForDrag('LeftButton')
 strip:SetScript('OnDragStart',function() frame:StartMoving() end)
 strip:SetScript('OnDragStop',function() frame:StopMovingOrSizing();saveGeometry() end)
 local function line(style,role,offset,height)
  local text=S.Text(strip,style,role)
  text:SetPoint('TOPLEFT',strip,'TOPLEFT',24,-offset)
  text:SetPoint('TOPRIGHT',strip,'TOPRIGHT',-58,-offset)
  text:SetHeight(height)
  return text
 end
 W.pageGroup=line('kicker','accentText',4,13)
 W.pageTitle=line('display','text',17,27)
 W.pageSub=line('small','muted',40,16)
 hallTabs=S.Segmented(strip,HALL,function() return current and current.id end,function(id) W.Show(id) end,112)
 hallTabs:SetPoint('TOPLEFT',strip,'TOPLEFT',24,-43);hallTabs:Hide()
 W.headerArt=S.AssetOverlay(strip,'crestBanner','ARTWORK',2);W.headerArt:SetPoint('LEFT',strip,'LEFT',14,0)
 W.headerCrest=W.headerArt.texture
 W.hallTabs=hallTabs
 local function updateHeraldryStrip()
  local key=current and V3_PAGE_HEADER[current.id]
  local use=key and S.AssetPath(key) and strip:GetWidth()>=590
  if use then
   W.v3Heraldry:SetAsset(key);W.v3Heraldry:ClearAllPoints();W.v3Heraldry:SetAspectHeight(strip:GetHeight());W.v3Heraldry:SetPoint('LEFT',strip,'LEFT',0,0);W.v3Heraldry:SetShown(true)
   W.headerTextInset=112
  else
   -- Pages without page artwork carry the guild banner, so every header matches.
   W.v3Heraldry:SetShown(false);W.headerTextInset=current and W.headerCrest and 84 or 24
  end
  if W.headerArt then
   W.headerArt:SetAsset(current and PAGE_CREST[current.id] or 'crestBanner');W.headerArt:SetSize(62,62)
   W.headerArt:SetShown(current~=nil and not use)
  end
  if W.hallTabs then W.hallTabs:ClearAllPoints();W.hallTabs:SetPoint('TOPLEFT',strip,'TOPLEFT',W.headerTextInset,-43) end
  if W.pageGroup then
   W.pageGroup:SetShown(not use)
   local parchment=use and key=='headerBounty'
   Kit.Paint(W.pageGroup,OWNER,parchment and 'paperText' or 'accentText','text')
   Kit.Paint(W.pageTitle,OWNER,parchment and 'paperText' or 'text','text')
   Kit.Paint(W.pageSub,OWNER,parchment and 'paperText' or 'muted','text')
   for _,text in ipairs({W.pageGroup,W.pageTitle,W.pageSub}) do
    local offset=text==W.pageGroup and 4 or text==W.pageTitle and (use and 10 or 17) or (use and 35 or 44)
    if not use and text==W.pageSub then offset=46 end
    text:ClearAllPoints();text:SetPoint('TOPLEFT',strip,'TOPLEFT',W.headerTextInset,-offset)
    text:SetWidth(use and 355 or math.max(40,strip:GetWidth()-W.headerTextInset-58))
   end
  end
  -- Seasonal banner (Winter Veil); the title text stops before it.
  if K.WinterVeil then
   local width=strip:GetWidth()
   if width<=0 then width=frame:GetWidth()-RAIL_W end
   local edge=K.WinterVeil.Header(strip,use and true or false,width)
   if edge and W.pageGroup then
    for _,text in ipairs({W.pageGroup,W.pageTitle,W.pageSub}) do
     text:SetWidth(math.min(text:GetWidth(),math.max(40,edge-W.headerTextInset-8)))
    end
   end
   K.WinterVeil.Window(frame)
  end
 end
 W.UpdateHeaderArtwork=updateHeraldryStrip
 W.v3Heraldry=S.AssetOverlay(strip,'headerDashboard','BACKGROUND',3)
 strip:HookScript('OnSizeChanged',updateHeraldryStrip)
 S.OnThemeChange(strip,updateHeraldryStrip)
 local seam=Kit.Rule(strip,OWNER,'accentSoft',true,2);seam:SetPoint('TOPLEFT');seam:SetPoint('TOPRIGHT')
 local close=CreateFrame('Button',nil,strip);close:SetSize(32,32);close:SetPoint('TOPRIGHT',-12,-14)
 S.ControlIcon(close,'Close')
 W.closeButton=close
 close:SetScript('OnClick',function() if embeddedHost then W.Unembed(false) else frame:Hide() end end)
 -- Pop out: leave the guild window and become the standalone War Room (only shown while embedded).
 local pop=S.Button(strip,'Pop out','ghost',function() W.Unembed(true) end,78,26)
 pop:SetPoint('RIGHT',close,'LEFT',-8,0);pop:Hide();W.popOutButton=pop
 Kit.Tooltip(pop,'Pop out','Move the War Room into its own window. The minimap button and /kt open it there as well.')
 Kit.Tooltip(close,'Close the War Room','Esc also closes it. /kt opens it again.')
end

local function updateNav()
 if W.UpdateHeaderArtwork then W.UpdateHeaderArtwork() end
 local groups={}
 for _,row in ipairs(navRows) do if row.page and pageAllowed(row.page) then groups[row.group]=true end end
 local y=0
 for _,row in ipairs(navRows) do
  local visible=row.header and groups[row.group] or (row.page and pageAllowed(row.page))
  row.frame:SetShown(visible and true or false)
  if visible then
   row.frame:ClearAllPoints()
   if row.header then row.frame:SetPoint('TOPLEFT',18,y-10);y=y-23
   else row.frame:SetPoint('TOPLEFT',8,y);row.frame:SetPoint('RIGHT',navContent,'RIGHT',-8,0);row.frame.contentTop=-y;y=y-28 end
  end
 end
 if navContent then navContent:SetHeight(-y+5) end
 for _,b in ipairs(navButtons) do
  local on=current==b.page or (b.hall and current and inHall[current.id]) or false
  b.selected=on
  b.classicSlice:SetAsset(on and 'navSelected' or b.hovered and 'navHover' or nil)
  b.bar:SetShown(on)
  Kit.Paint(b.bg,OWNER,on and 'accentSoft' or 'rail','fill')
  Kit.Paint(b.text,OWNER,on and 'text' or 'muted','text')
  if b.icon.SetVertexColor then b.icon:SetVertexColor(on and 1 or 0.82,on and 0.88 or 0.82,on and 0.68 or 0.82) end
  local n=0
  if b.hall then for _,entry in ipairs(HALL) do n=n+badgeCount(W.pages[entry[1]]) end
  else n=badgeCount(b.page) end
  b.badge:SetText(n>0 and badgeText(n) or '')
 end
 updateHallTabs()
 if W.officerButton then
  local visible=not W.pages['officer-command'] and officerAvailable() and true or false
  if visible~=W.officerButton:IsShown() then W.officerButton:SetShown(visible) end
  local bottom=visible and 128 or 78
  if navScroll.footer~=bottom then
   navScroll.footer=bottom
   navScroll:SetPoint('BOTTOMRIGHT',rail,'BOTTOMRIGHT',0,bottom)
  end
 end
end

local function build()
 if frame then return end
 frame=CreateFrame('Frame','KWC2_WarRoom',UIParent)
 frame:SetFrameStrata('HIGH');frame:SetToplevel(true);frame:SetClampedToScreen(true)
 frame:SetMovable(true);frame:SetResizable(true);frame:EnableMouse(true)
 if frame.SetResizeBounds then frame:SetResizeBounds(900,560,1700,1100)
 elseif frame.SetMinResize then frame:SetMinResize(900,560);if frame.SetMaxResize then frame:SetMaxResize(1700,1100) end end
 frame:RegisterEvent('DISPLAY_SIZE_CHANGED')
 frame:RegisterEvent('UI_SCALE_CHANGED')
 frame:SetScript('OnEvent',function() W.FitWindow() end)
 local shadow=frame:CreateTexture(nil,'BACKGROUND',nil,-3);shadow:SetPoint('TOPLEFT',-6,6);shadow:SetPoint('BOTTOMRIGHT',6,-6)
 Kit.Paint(shadow,OWNER,'shadow','fill')
 Kit.Fill(frame,OWNER,'base');S.Art(frame,'material','BACKGROUND')
 local frameBorder=Kit.Border(frame,OWNER,'line',2,0.95)
 S.FrameChrome(frame,frameBorder,'window')
 tinsert(UISpecialFrames,'KWC2_WarRoom')
 buildRail();buildStrip()
 content=CreateFrame('Frame',nil,frame)
 content:SetPoint('TOPLEFT',RAIL_W+22,-STRIP_H-14);content:SetPoint('BOTTOMRIGHT',-18,18)
 W.content=content
 -- resize grip
 local grip=CreateFrame('Button',nil,frame);grip:SetSize(16,16);grip:SetPoint('BOTTOMRIGHT',-3,3)
 S.ControlIcon(grip,'ResizeGrip');W.grip=grip
 grip:SetScript('OnMouseDown',function() frame:StartSizing('BOTTOMRIGHT') end)
 grip:SetScript('OnMouseUp',function() frame:StopMovingOrSizing();W.FitWindow();saveGeometry();W.Refresh(true) end)
 frame:SetScript('OnShow',function() updateNav();if K.Sync and K.Sync.OnWindowOpened then Kit.Safe(K.Sync.OnWindowOpened) end end)
 frame:SetScript('OnHide',function() saveGeometry() end)
 frame:Hide()
 restoreGeometry()
 S.Restore()
end
W.Build=build

function W.Frame() return frame end

-- ---------------------------------------------------------------- embedded mode
-- The War Room can live inside a native window (Guild & Communities): it becomes a child of that window,
-- drawn over its page area only, so the window's title bar, portrait and side tabs stay native. The scale is
-- chosen so the War Room's minimum layout fits the page area; if that would be unreadably small, embedding
-- is refused and the caller opens the standalone War Room instead.
local EMBED_MIN_W,EMBED_MIN_H,EMBED_MIN_SCALE=760,480,0.62
local EMBED_INSET={left=6,top=22,right=5,bottom=5} -- the native page area inside the window's border
local hookedHosts=setmetatable({},{__mode='k'})
function W.Embedded() return embeddedHost end
function W.LayoutEmbedded()
 if not (frame and embeddedHost) then return false end
 local hw,hh=embeddedHost:GetWidth(),embeddedHost:GetHeight()
 if not hw or not hh or hw<=0 or hh<=0 then return false end
 local availW,availH=hw-EMBED_INSET.left-EMBED_INSET.right,hh-EMBED_INSET.top-EMBED_INSET.bottom
 local scale=math.min(1,availW/EMBED_MIN_W,availH/EMBED_MIN_H)
 if scale<EMBED_MIN_SCALE then return false end
 frame:SetScale(scale)
 frame:SetSize(availW/scale,availH/scale)
 frame:ClearAllPoints()
 frame:SetPoint('TOPLEFT',embeddedHost,'TOPLEFT',EMBED_INSET.left/scale,-EMBED_INSET.top/scale)
 return true
end
-- Returns true when the War Room is now inside host; false (and nothing changed) when it cannot be.
function W.Embed(host)
 build()
 if type(host)~='table' or not host.GetWidth then return false end
 if embeddedHost==host then return W.LayoutEmbedded() end
 local ok,res=pcall(function()
  local was=embeddedHost
  embeddedHost=host
  frame:SetParent(host)
  frame:SetFrameStrata(host:GetFrameStrata() or 'HIGH')
  frame:SetFrameLevel(1300)
  frame:SetToplevel(false);frame:SetMovable(false);frame:SetResizable(false);frame:SetClampedToScreen(false)
  if W.grip then W.grip:Hide() end
  if W.popOutButton then W.popOutButton:Show() end
  if not W.LayoutEmbedded() then error('page area too small') end
  -- Maximizing or resizing the native window re-fits the War Room to its new page area.
  if not hookedHosts[host] and host.HookScript then
   hookedHosts[host]=true
   host:HookScript('OnSizeChanged',function() if embeddedHost==host then W.LayoutEmbedded();W.Refresh(true) end end)
  end
  return true
 end)
 if not ok or not res then
  embeddedHost=nil
  pcall(function() frame:SetParent(UIParent);W.RestoreStandalone() end)
  return false
 end
 return true
end
function W.RestoreStandalone()
 frame:SetParent(UIParent)
 frame:SetFrameStrata('HIGH');frame:SetToplevel(true);frame:SetMovable(true);frame:SetResizable(true);frame:SetClampedToScreen(true)
 if W.grip then W.grip:Show() end
 if W.popOutButton then W.popOutButton:Hide() end
 restoreGeometry()
end
-- Leaves the native window. popOut=true keeps the War Room open as the standalone window; false just closes it.
function W.Unembed(popOut)
 if not (frame and embeddedHost) then return false end
 local host=embeddedHost
 embeddedHost=nil
 local wasShown=frame:IsShown()
 frame:Hide()
 W.RestoreStandalone()
 if popOut and wasShown then frame:Show() end
 if W.OnUnembedded then pcall(W.OnUnembedded,host,popOut) end
 return true
end
function W.IsShown() return frame and frame:IsShown() end
function W.Current() return current end

function W.Show(id,arg)
 build()
 local page=W.pages[id] or W.pages.dashboard
 if not pageAllowed(page) then page=W.pages.dashboard end
 if current and current~=page and current.host then current.host:Hide() end
 current=page
 if not page._built then
  local host=CreateFrame('Frame',nil,content);host:SetAllPoints(content)
  page.host=host
  local ok=Kit.Safe(page.Build,page,host)
  if not ok then
   -- A failed build can leave only some page fields initialized. Never run
   -- OnShow, Layout, or Update on that partial page; sync refreshes wait for
   -- the successful-build flag below.
   host:Hide();page.host=nil
   current=nil
   if frame:IsShown() then frame:Hide() end
   return false
  end
  page._built=true
 end
 page.host:Show()
 if page.Layout then Kit.Safe(page.Layout,page) end
 if W.UpdateHeaderArtwork then W.UpdateHeaderArtwork() end
 W.pageGroup:SetText((page.groupLabel or page.group):upper())
 if inHall[page.id] then hallLast=page.id end
 W.pageTitle:SetText(inHall[page.id] and 'Guild Hall' or page.title);W.pageSub:SetText(page.subtitle or '')
 frame:Show()
 if page.OnShow then Kit.Safe(page.OnShow,page,arg) end
 for _,button in ipairs(navButtons) do
  if button.page==page or (button.hall and inHall[page.id]) then
   local top=navScroll:GetVerticalScroll() or 0
   local height=navScroll:GetHeight() or 0
   if height>0 and (button.contentTop<top or button.contentTop+27>top+height) then
    navScroll:SetVerticalScroll(Kit.Clamp(button.contentTop-12,0,navScroll:GetVerticalScrollRange() or 0))
   end
   break
  end
 end
 if page.Update then Kit.Safe(page.Update,page) end
 updateNav()
 if KWCDB then KWCDB.settings.ui2LastPage=page.id end
end
function W.Toggle(id,arg)
 build()
 -- Embedded in a window that is closed: a minimap or slash toggle opens the standalone War Room instead.
 if embeddedHost then W.Unembed(true);return end
 if frame:IsShown() and (not id or (current and current.id==id)) then frame:Hide();return end
 W.Show(id or (KWCDB and KWCDB.settings.ui2LastPage) or 'dashboard',arg)
end

-- Coalesced refresh: sync traffic can call Refresh many times per second; the
-- visible page updates at most four times a second and only while shown.
local dirty,ticker=false,CreateFrame('Frame')
local since=0
ticker:SetScript('OnUpdate',function(_,dt)
 since=since+dt
 if not dirty or since<0.25 then return end
 since=0;dirty=false
 if frame and frame:IsShown() and current then
  if not pageAllowed(current) then W.Show('dashboard');return end
  if current._built and current.Update then Kit.Safe(current.Update,current) end
  updateNav()
 end
end)
function W.Refresh(now)
 dirty=true
 if now then since=1 end
end
