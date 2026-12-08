-- Tactical Map markers on the world map and minimap. Pins are pooled and reused;
-- unsupported or unreadable map information hides a marker instead of guessing.
local K=KWC;local T=K.TacticalMap
local ROOT='Interface\\AddOns\\KeepersWarCommand\\Media\\TacticalMap\\'
local NEUTRAL={r=0.95,g=0.78,b=0.36}
local DEATH_LIMIT,DEATH_AGE=25,7*86400
local pools={world={},mini={},death={}}
local roster
local function readable(v) return not (issecretvalue and issecretvalue(v)) end
local function number(v) return readable(v) and type(v)=='number' and v==v and math.abs(v)<math.huge end

-- Roster details for tooltips, rebuilt only after the roster changes.
local function rosterInfo()
 if roster then return roster end
 roster={}
 for i=1,(GetNumGuildMembers and GetNumGuildMembers() or 0) do
  local name,rank,_,level,class,_,_,_,_,_,classFile=GetGuildRosterInfo(i)
  if readable(name) and type(name)=='string' then
   local id=K.CurrentGuildMember(name)
   if id then roster[id]={rank=rank,level=level,class=class,classFile=classFile} end
  end
 end
 return roster
end
K.On('GUILD_ROSTER_UPDATE',function() roster=nil end)
-- Guild identities currently in your party or raid.
local function groupSet()
 local out={}
 local n=GetNumGroupMembers and GetNumGroupMembers() or 0
 if not number(n) or n<1 then return out end
 local raid=IsInRaid and IsInRaid()
 for i=1,math.min(n,40) do
  local unit=(raid and 'raid' or 'party')..i
  if UnitExists(unit) then
   local name,realm=UnitFullName(unit)
   if readable(name) and readable(realm) and type(name)=='string' then
    if type(realm)=='string' and realm~='' then name=name..'-'..realm end
    local id=K.CurrentGuildMember(name)
    if id then out[id]=true end
   end
  end
 end
 return out
end
local function tooltip(self)
 local v=self.record;if not v or not GameTooltip then return end
 local PD=K.PrivacyDisplay;local hide=PD and PD.Concealed()
 GameTooltip:SetOwner(self,'ANCHOR_RIGHT');GameTooltip:SetText(v.death and v.name or (hide and PD.Who(v.name) or v.name))
 if v.detail then GameTooltip:AddLine(hide and 'Killer hidden' or v.detail,1,.75,.6) end
 local info=self.info
 if info then
  if readable(info.level) and readable(info.class) and type(info.level)=='number' and type(info.class)=='string' then GameTooltip:AddLine('Level '..info.level..' '..info.class,1,1,1) end
  if readable(info.rank) and type(info.rank)=='string' then GameTooltip:AddLine(info.rank,1,.8,.4) end
 end
 local map=C_Map and C_Map.GetMapInfo and C_Map.GetMapInfo(v.map)
 if map and readable(map.name) and type(map.name)=='string' then GameTooltip:AddLine(hide and PD.Where(map.name) or map.name,1,1,1) end
 if v.death then
  GameTooltip:AddLine((hide and 'Location hidden' or K.Geo.Format(v.x,v.y))..'  /  '..K.Kit.Age(v.at)..' ago',.8,.8,.8)
  GameTooltip:AddLine('A past event, not an enemy position.',1,.6,.5)
 else
  GameTooltip:AddLine((hide and 'Location hidden' or K.Geo.Format(v.x,v.y))..'  /  updated '..v.age..'s ago',.8,.8,.8)
  local other=v.source and v.source~='kwc' and K.TacticalCompat and K.TacticalCompat.Label(v.source)
  if other then GameTooltip:AddLine('Position shared by '..other,.7,.85,1) end
 end
 if self.near and #self.near>0 then
  GameTooltip:AddLine('Also here: '..(hide and (#self.near..' guildmates') or table.concat(self.near,', ',1,math.min(#self.near,8)))..(#self.near>8 and (' and '..(#self.near-8)..' more') or ''),1,.82,0)
 end
 GameTooltip:AddLine('Click: waypoint to this recorded position',.8,.8,.8);GameTooltip:Show()
end
-- The map draws its tiles, exploration art and icons on frames well above the
-- canvas itself, so a marker needs a pin level to be visible at all.
function T.PinLevel(canvas)
 local base=canvas:GetFrameLevel() or 0
 local manager=WorldMapFrame and WorldMapFrame.GetPinFrameLevelsManager and WorldMapFrame:GetPinFrameLevelsManager()
 if manager and manager.GetValidFrameLevel then
  local ok,level=pcall(manager.GetValidFrameLevel,manager,'PIN_FRAME_LEVEL_GROUP_MEMBER')
  if ok and number(level) and level>base then return math.min(level,9900) end
 end
 return math.min(base+2200,9900)
end
-- OpenMap replaces the world map picture with one continuous map. While it is
-- shown, positions are placed with its public API instead.
local function openMap()
 local api=OpenMapAPI
 if type(api)~='table' or not api.IsStitched or not api.CanvasFromWorldPos then return end
 local ok,stitched=pcall(api.IsStitched)
 if ok and stitched==true then return api end
end
function T.StitchedTop()
 local api=openMap()
 if not api or not api.ArtTopLevel then return end
 local ok,top=pcall(api.ArtTopLevel)
 if ok and number(top) then return top end
end
local function pin(pool,index,parent)
 local f=pool[index]
 if not f then
  f=CreateFrame('Button',nil,parent);pool[index]=f
  f.ring=f:CreateTexture(nil,'ARTWORK');f.ring:SetAllPoints();f.ring:SetTexture(ROOT..'Ring.tga')
  f.dot=f:CreateTexture(nil,'OVERLAY');f.dot:SetAllPoints();f.dot:SetTexture(ROOT..'Dot.tga')
  -- The name sits on its own frame so it keeps its screen size as the map zooms.
  f.tag=CreateFrame('Frame',nil,f);f.tag:SetSize(1,1);f.tag:SetPoint('BOTTOM',f,'TOP',0,1)
  f.label=f.tag:CreateFontString(nil,'OVERLAY','GameFontNormalSmall');f.label:SetPoint('BOTTOM',f.tag,'BOTTOM',0,0)
  local font,size=f.label:GetFont()
  if font and size then f.label:SetFont(font,size,'OUTLINE') end
  f:SetScript('OnEnter',tooltip)
  f:SetScript('OnLeave',function() if GameTooltip then GameTooltip:Hide() end end)
  f:SetScript('OnClick',function(self) local v=self.record;if v then K.Geo.DropPin(v.map,v.x,v.y) end end)
 end
 if f:GetParent()~=parent then f:SetParent(parent) end
 local level=parent==Minimap and parent:GetFrameLevel()+10 or T.PinLevel(parent)
 -- OpenMap paints its stitched world over the canvas; markers must sit above it.
 if parent~=Minimap then local top=T.StitchedTop();if top then level=math.min(math.max(level,top+3),9990) end end
 f:SetFrameLevel(level)
 return f
end
local function style(f,r,info,s,size,withName,zoom)
 f.record,f.info,f.near=r,info,nil
 f:SetSize(size,size)
 f.tag:SetScale(1/(zoom or 1))
 local color=s.classColor and info and readable(info.classFile) and info.classFile and RAID_CLASS_COLORS and RAID_CLASS_COLORS[info.classFile]
 color=r.death and {r=0.9,g=0.22,b=0.16} or color or NEUTRAL
 f.dot:SetVertexColor(color.r,color.g,color.b)
 f.ring:SetShown(not r.death)
 if withName and s.names and not r.death then f.label:SetText(K.PrivacyDisplay and K.PrivacyDisplay.Who(r.name) or r.name);f.label:Show() else f.label:Hide() end
 -- Older positions fade before they expire.
 f:SetAlpha(s.opacity*(r.death and 0.85 or r.age>(r.ttl or 35)*0.6 and .55 or 1))
end
local function hideFrom(pool,first) for i=first,#pool do pool[i]:Hide() end end
local function hideAll() for _,pool in pairs(pools) do hideFrom(pool,1) end end
T.HideMarkers=hideAll

-- Where a position on one map falls on the map being viewed. A continent view
-- needs the client's map rectangle API; without it only the exact map shows.
local rects={}
function T.Project(map,x,y,viewed)
 local api=openMap()
 if api then return T.ProjectStitched(api,map,x,y) end
 if map==viewed then return x,y end
 if not C_Map or not C_Map.GetMapRectOnMap then return T.ProjectWorld(map,x,y,viewed) end
 local key=map..':'..viewed
 local rect=rects[key]
 if rect==nil then
  rect=false
  local ok,minX,maxX,minY,maxY=pcall(C_Map.GetMapRectOnMap,map,viewed)
  if ok and number(minX) and number(maxX) and number(minY) and number(maxY) and maxX>minX and maxY>minY
    and minX>=0 and maxX<=1 and minY>=0 and maxY<=1 and not (minX==0 and maxX==1 and minY==0 and maxY==1) then
   rect={minX,maxX,minY,maxY}
  end
  rects[key]=rect
 end
 if not rect then return T.ProjectWorld(map,x,y,viewed) end
 return rect[1]+x*(rect[2]-rect[1]),rect[3]+y*(rect[4]-rect[3])
end
-- Second route through world coordinates, for clients without map rectangles.
local function vector(x,y) if CreateVector2D then return CreateVector2D(x,y) end;return {x=x,y=y} end
local function parts(v) if type(v)~='table' and type(v)~='userdata' then return end;if v.GetXY then return v:GetXY() end;return v.x,v.y end
function T.ProjectWorld(map,x,y,viewed)
 if not (C_Map and C_Map.GetWorldPosFromMapPos and C_Map.GetMapPosFromWorldPos) then return end
 local ok,continent,world=pcall(C_Map.GetWorldPosFromMapPos,map,vector(x,y))
 if not ok or not number(continent) or not world then return end
 local ok2,shown,pos=pcall(C_Map.GetMapPosFromWorldPos,continent,world,viewed)
 if not ok2 or shown~=viewed then return end
 local px,py=parts(pos)
 if number(px) and number(py) and px>0 and px<1 and py>0 and py<1 then return px,py end
end
-- The canvas fraction on OpenMap's world; it may lie outside 0..1 because that
-- map shows beyond the zone underneath. Unknown places are not drawn.
function T.ProjectStitched(api,map,x,y)
 if not (C_Map and C_Map.GetWorldPosFromMapPos) then return end
 local ok,continent,world=pcall(C_Map.GetWorldPosFromMapPos,map,vector(x,y))
 if not ok or not number(continent) or not world then return end
 local wx,wy=parts(world)
 if not number(wx) or not number(wy) then return end
 local ok2,u,v=pcall(api.CanvasFromWorldPos,continent,wx,wy)
 if ok2 and number(u) and number(v) and math.abs(u)<100 and math.abs(v)<100 then return u,v end
end
-- Map size in yards, and the minimap's radius, with fallbacks for classic-era clients.
local sizes={}
local function mapSize(map)
 if C_Map.GetMapWorldSize then
  local w,h=C_Map.GetMapWorldSize(map)
  if number(w) and number(h) and w>0 and h>0 then return w,h end
 end
 local cached=sizes[map]
 if cached then return cached[1],cached[2] end
 if not C_Map.GetWorldPosFromMapPos then return end
 local ok,_,first=pcall(C_Map.GetWorldPosFromMapPos,map,vector(0,0))
 local ok2,_,last=pcall(C_Map.GetWorldPosFromMapPos,map,vector(1,1))
 if not ok or not ok2 then return end
 -- World X runs north-south and world Y west-east.
 local x0,y0=parts(first);local x1,y1=parts(last)
 if number(x0) and number(y0) and number(x1) and number(y1) then
  local w,h=math.abs(y0-y1),math.abs(x0-x1)
  if w>0 and h>0 then sizes[map]={w,h};return w,h end
 end
end
local OUTDOOR={[0]=466.67,400,333.33,266.67,200,133.33}
local function minimapRadius()
 if C_Minimap and C_Minimap.GetViewRadius then
  local r=C_Minimap.GetViewRadius()
  if number(r) and r>0 then return r,'client radius' end
 end
 if Minimap and Minimap.GetZoom then
  local diameter=OUTDOOR[Minimap:GetZoom()]
  if diameter then return diameter/2,'zoom table' end
 end
end
T.Diagnostics={world=0,mini=0,death=0}
local function ownDeaths()
 local out={}
 local me=K.PvP.PlayerName and K.PvP.PlayerName()
 local mine=me and (me:match('^[^-]+') or me):lower()
 for _,r in ipairs(KWCDB and KWCDB.worldPvPDeaths or {}) do
  if type(r)=='table' and K.Geo.ValidPosition(r.map,r.x,r.y) then
   local victim=tostring(r.victim or ''):match('^[^-]+') or ''
   local at=r.epoch or K.Kit.StampEpoch(r.at)
   if mine and victim:lower()==mine and at and time()-at<DEATH_AGE then
    local detail=type(r.killer)=='string' and readable(r.killer) and r.killer:match('^[%a ]+: .+') or nil
    out[#out+1]={death=true,name='Your recorded death',detail=detail,map=r.map,x=r.x,y=r.y,at=at}
    if #out>=DEATH_LIMIT then break end
   end
  end
 end
 return out
end

local function render()
 local s=T.Settings()
 if not s.enabled or not (K.InstanceAlerts and K.InstanceAlerts.Allowed()) then
  hideAll();local d=T.Diagnostics;d.at,d.rows,d.world,d.mini,d.death=GetTime(),0,0,0,0
  d.worldState=s.enabled and 'paused outside the open world' or 'Tactical Map is off';d.miniState=d.worldState;return
 end
 local w=WorldMapFrame
 local canvas=s.world and w and w:IsShown() and w.GetCanvas and w:GetCanvas() or nil
 local deathCanvas=s.deaths and w and w:IsShown() and w.GetCanvas and w:GetCanvas() or nil
 local mm=s.mini and Minimap and Minimap:IsVisible() and Minimap or nil
 local rows=(canvas or mm) and T.Snapshot() or {}
 local worldCount,miniCount,deathCount=0,0,0
 local info=#rows>0 and rosterInfo() or nil
 local grouped=#rows>0 and s.hideGroup and groupSet() or {}
 local map,ww,wh,zoom
 local surface=canvas or deathCanvas
 if surface then
  map=w.GetMapID and w:GetMapID();ww,wh=surface:GetWidth(),surface:GetHeight()
  -- The map zooms by scaling its canvas; markers keep their screen size.
  zoom=surface.GetScale and surface:GetScale() or 1
  if not (readable(map) and type(map)=='number' and number(ww) and number(wh) and ww>0 and wh>0) then surface=nil end
  if not (number(zoom) and zoom>0) then zoom=1 end
 end
 local pm,px,py,mw,mh,radius,angle
 local radiusFrom
 if mm and #rows>0 and C_Map then
  pm,px,py=K.Geo.PlayerPosition()
  if pm then mw,mh=mapSize(pm);radius,radiusFrom=minimapRadius() end
  if GetCVar and GetCVar('rotateMinimap')=='1' then angle=GetPlayerFacing and GetPlayerFacing() else angle=0 end
 end
 local miniReady=pm and number(px) and number(py) and number(mw) and number(mh) and number(radius) and number(angle) and radius>0 and mw>0 and mh>0
 -- Markers drawn close together share a tooltip, and only one keeps its name.
 local placed={}
 local function crowd(f,r,sx,sy,size)
  for _,p in ipairs(placed) do
   local dx,dy=math.abs(p.x-sx),math.abs(p.y-sy)
   if dx<size*0.75 and dy<size*0.75 then
    p.f.near=p.f.near or {};p.f.near[#p.f.near+1]=r.name
    f.near=f.near or {};f.near[#f.near+1]=p.name
   end
   if dx<70 and dy<13 then f.label:Hide() end
  end
  placed[#placed+1]={f=f,name=r.name,x=sx,y=sy}
 end
 for _,r in ipairs(rows) do
  -- A member another installed map is already drawing is skipped on that map only.
  local onWorld,onMini=false,false
  for _,source in ipairs(r.elsewhere or {}) do
   local world,mini=K.TacticalCompat.Draws(source)
   onWorld,onMini=onWorld or world,onMini or mini
  end
  if not grouped[r.id] then
   if canvas and surface and not onWorld then
    local x,y=T.Project(r.map,r.x,r.y,map)
    if x then
     worldCount=worldCount+1
     local f=pin(pools.world,worldCount,canvas);style(f,r,info[r.id],s,16*s.size/zoom,true,zoom)
     f:ClearAllPoints();f:SetPoint('CENTER',canvas,'TOPLEFT',x*ww,-y*wh);f:Show()
     crowd(f,r,x*ww*zoom,y*wh*zoom,16*s.size)
    end
   end
   if mm and miniReady and pm==r.map and not onMini then
    local dx,dy=(r.x-px)*mw/radius,(py-r.y)*mh/radius
    local x,y=dx*math.cos(angle)+dy*math.sin(angle),-dx*math.sin(angle)+dy*math.cos(angle)
    if x*x+y*y<.8^2 then
     miniCount=miniCount+1
     local f=pin(pools.mini,miniCount,mm);style(f,r,info[r.id],s,12*s.miniSize,false)
     f:ClearAllPoints();f:SetPoint('CENTER',mm,'CENTER',x*mm:GetWidth()/2,y*mm:GetHeight()/2);f:Show()
    end
   end
  end
 end
 if deathCanvas and surface then
  for _,r in ipairs(ownDeaths()) do
   local x,y=T.Project(r.map,r.x,r.y,map)
   if x then
    deathCount=deathCount+1
    local f=pin(pools.death,deathCount,deathCanvas);style(f,r,nil,s,14*s.size/zoom,false,zoom)
    f:ClearAllPoints();f:SetPoint('CENTER',deathCanvas,'TOPLEFT',x*ww,-y*wh);f:Show()
   end
  end
 end
 hideFrom(pools.world,worldCount+1);hideFrom(pools.mini,miniCount+1);hideFrom(pools.death,deathCount+1)
 local d=T.Diagnostics
 d.at,d.rows,d.world,d.mini,d.death=GetTime(),#rows,worldCount,miniCount,deathCount
 d.viewed=surface and map or nil
 d.worldState=not s.world and 'switched off' or not (w and w:IsShown()) and 'world map closed' or not canvas and 'no map canvas (GetCanvas missing)' or not surface and 'map id or canvas size unavailable' or 'drawing'
 local missing={}
 if not pm then missing[#missing+1]='your position' end
 if not mw then missing[#missing+1]='map size' end
 if not radius then missing[#missing+1]='minimap radius' end
 if not angle then missing[#missing+1]='facing' end
 d.miniState=not s.mini and 'switched off' or not mm and 'minimap hidden' or #rows==0 and 'nobody to draw' or #missing>0 and ('unavailable: '..table.concat(missing,', ')) or ('drawing ('..tostring(radiusFrom)..')')
end
T.Render=render
T.Pools=pools
local elapsed,sendElapsed=0,0
local moved=false
-- Redraw promptly when OpenMap switches or moves its view.
local watching
local function watchOpenMap()
 local api=OpenMapAPI
 if watching or type(api)~='table' or type(api.RegisterCallback)~='function' then return end
 local function dirty() moved=true end
 watching=pcall(api.RegisterCallback,T,'OpenMap_ViewChanged',dirty) and pcall(api.RegisterCallback,T,'OpenMap_StitchedChanged',dirty)
end
K.On('PLAYER_LOGIN',watchOpenMap)
K.On('ADDON_LOADED',function(addon) if addon=='OpenMap' then watchOpenMap() end end)
local frame=CreateFrame('Frame');frame:SetScript('OnUpdate',function(_,dt)
 elapsed=elapsed+dt;sendElapsed=sendElapsed+dt
 if sendElapsed>=2 then sendElapsed=0;pcall(T.Tick);pcall(T.PromptChoice) end
 if elapsed>=0.5 or (moved and elapsed>=0.1) then
  elapsed,moved=0,false
  local ok,err=pcall(render)
  if not ok then hideAll();if K.Log then K.Log('TacticalMap',tostring(err)) end end
 end
end)
K.InstanceAlerts.OnSuppressed(hideAll)
local function mapName(id)
 local info=id and C_Map and C_Map.GetMapInfo and C_Map.GetMapInfo(id)
 return info and info.name or tostring(id)
end
local function ago(at) return at and (math.floor(GetTime()-at)..'s ago') or 'never' end
-- A copyable report of every step between a broadcast and a marker.
function T.DebugReport()
 local out={}
 local function line(text) out[#out+1]=text end
 local C=K.TacticalCompat
 line('KWC '..tostring(K.version)..' Tactical Map debug')
 line('Engine loaded: '..(K.TacticalMap and 'yes' or 'NO')..'   Compatibility: '..(C and 'yes' or 'NO')..'   Renderer loaded: yes')
 local s=T.Settings()
 line(('Settings: share=%s world=%s minimap=%s names=%s classColor=%s deaths=%s'):format(
  tostring(s.share),tostring(s.world),tostring(s.mini),tostring(s.names),tostring(s.classColor),tostring(s.deaths)))
 line('Receiving blocked: '..tostring(T.Blocked() or 'no'))
 local guild,actor=K.GuildScope(),K.LocalGuildMember()
 line('Guild id: '..tostring(guild)..'   You: '..tostring(actor)..'   Roster rows: '..tostring(GetNumGuildMembers and GetNumGuildMembers()))
 line('')
 line('Protocols (prefix | registration | use | received / accepted / rejected | last)')
 local list={{prefix='KWCTMAP1',label='KWC'}}
 for _,source in ipairs(C.Sources()) do list[#list+1]=source end
 for _,source in ipairs(list) do
  local st=T.Stats()[source.prefix] or {received=0,accepted=0,rejected=0,reasons={}}
  line(('  %s (%s) | %s | %s | %d / %d / %d | %s%s'):format(source.prefix,source.label,C.Registration(source.prefix),
   source.key and (C.Enabled(source.key) and 'active' or 'not used') or 'active',st.received,st.accepted,st.rejected,ago(st.lastAt),
   st.lastFrom and (' from '..tostring(st.lastFrom)) or ''))
  local reasons={}
  for reason,count in pairs(st.reasons) do reasons[#reasons+1]=count..'x '..reason end
  table.sort(reasons)
  for _,reason in ipairs(reasons) do line('      '..reason) end
 end
 line('')
 local rows=T.Snapshot()
 line('Active guildmate positions: '..#rows)
 for i,r in ipairs(rows) do
  if i>25 then line('  ... '..(#rows-25)..' more');break end
  line(('  %s | %s %s | %s | %ds old%s'):format(r.name,mapName(r.map),K.Geo.Format(r.x,r.y),r.source,r.age,r.elsewhere and (' | also sent for: '..table.concat(r.elsewhere,', ')) or ''))
 end
 render()
 local d=T.Diagnostics
 line('')
 line(('World map markers: %d (%s%s)'):format(d.world or 0,tostring(d.worldState),d.viewed and (', viewing '..mapName(d.viewed)) or ''))
 line(('Minimap markers: %d (%s)'):format(d.mini or 0,tostring(d.miniState)))
 local first=pools.world[1]
 if first and first:IsShown() then line(('First world marker: frame level %s, visible=%s, size %.1f'):format(tostring(first.GetFrameLevel and first:GetFrameLevel()),tostring(first.IsVisible and first:IsVisible()),first:GetWidth() or 0)) end
 local apis={}
 for _,api in ipairs({'GetBestMapForUnit','GetPlayerMapPosition','GetMapRectOnMap','GetWorldPosFromMapPos','GetMapPosFromWorldPos','GetMapWorldSize'}) do
  apis[#apis+1]=api..'='..(C_Map and C_Map[api] and 'yes' or 'no')
 end
 apis[#apis+1]='C_Minimap.GetViewRadius='..(C_Minimap and C_Minimap.GetViewRadius and 'yes' or 'no')
 line('Client APIs: '..table.concat(apis,' '))
 local others={}
 local check=C_AddOns and C_AddOns.IsAddOnLoaded or IsAddOnLoaded
 for _,name in ipairs({'GuildMap','GuildMapLite','GuildmateMap','OpenMap','Vortex_GuildMap'}) do
  if check and check(name) then others[#others+1]=name end
 end
 line('Other map add-ons loaded: '..(#others>0 and table.concat(others,', ') or 'none'))
 if type(OpenMapAPI)=='table' then line('OpenMap world map: '..(openMap() and 'its continuous map is showing' or 'the game map is showing')) end
 line('Sharing choice: '..tostring(T.Prompt() or 'settled'))
 line('')
 line('Outgoing to other add-ons (your own position only):')
 for _,text in ipairs(K.TacticalBroadcast.Report()) do line(text) end
 return table.concat(out,'\n')
end
-- A selectable multi-line window, so the whole report can be copied at once.
local reportFrame
function T.ShowReport(report,heading)
 if not reportFrame then
  local f=CreateFrame('Frame',nil,UIParent);reportFrame=f
  f:SetSize(640,430);f:SetPoint('CENTER');f:SetFrameStrata('DIALOG');f:EnableMouse(true)
  local back=f:CreateTexture(nil,'BACKGROUND');back:SetAllPoints(f);back:SetColorTexture(0.07,0.05,0.04,0.97)
  local title=f:CreateFontString(nil,'OVERLAY','GameFontNormal');title:SetPoint('TOPLEFT',14,-12);f.title=title
  local close=CreateFrame('Button',nil,f,'UIPanelCloseButton');close:SetSize(28,28);close:SetPoint('TOPRIGHT',-4,-4);close:SetScript('OnClick',function() f:Hide() end)
  local scroll=CreateFrame('ScrollFrame',nil,f,'UIPanelScrollFrameTemplate');scroll:SetPoint('TOPLEFT',14,-40);scroll:SetPoint('BOTTOMRIGHT',-34,14)
  local edit=CreateFrame('EditBox',nil,scroll);edit:SetMultiLine(true);edit:SetAutoFocus(false);edit:SetFontObject('ChatFontNormal');edit:SetWidth(590);edit:SetMaxLetters(0)
  edit:SetScript('OnEscapePressed',function() f:Hide() end)
  scroll:SetScrollChild(edit);f.edit=edit
 end
 reportFrame.title:SetText((heading or 'Tactical Map debug')..'  -  Ctrl+A, then Ctrl+C')
 reportFrame.edit:SetText(report);reportFrame:Show();reportFrame.edit:SetFocus();reportFrame.edit:HighlightText()
 return reportFrame
end
-- The one-time notice. Nothing is sent until it has been answered or, on a new
-- install, read.
local notice,dismissed
local function buildNotice()
 local S,Kit=K.WarRoomSkin,K.Kit
 local f=CreateFrame('Frame',nil,UIParent)
 f:SetSize(440,214);f:SetPoint('TOP',UIParent,'TOP',0,-140);f:SetFrameStrata('DIALOG');f:SetToplevel(true)
 f:SetClampedToScreen(true);f:EnableMouse(true);f:SetMovable(true);f:RegisterForDrag('LeftButton')
 f:SetScript('OnDragStart',function(self) self:StartMoving() end);f:SetScript('OnDragStop',function(self) self:StopMovingOrSizing() end)
 Kit.Fill(f,S.OWNER,'base','BACKGROUND');Kit.Border(f,S.OWNER,'accent',1)
 f.kicker=S.Text(f,'kicker','accentText');f.kicker:SetPoint('TOPLEFT',16,-14);f.kicker:SetText('TACTICAL MAP')
 f.heading=S.Text(f,'title','text');f.heading:SetPoint('TOPLEFT',16,-32)
 f.body=S.Para(f,408,'text',13);f.body:SetPoint('TOPLEFT',16,-66);f.body:SetSpacing(3)
 local function answer(share)
  if share~=nil then T.Set('share',share) end
  T.Disclosed();dismissed=f.mode;f:Hide()
  if K.WarRoom2 and K.WarRoom2.Refresh then K.WarRoom2.Refresh(true) end
 end
 f.yes=S.Button(f,'Share my location','primary',function() answer(true) end,196,30);f.yes:SetPoint('BOTTOMLEFT',16,16)
 f.no=S.Button(f,"Don't share",'secondary',function() answer(false) end,160,30);f.no:SetPoint('BOTTOMRIGHT',-16,16)
 f.close=CreateFrame('Button',nil,f,'UIPanelCloseButton');f.close:SetSize(26,26);f.close:SetPoint('TOPRIGHT',-4,-4)
 -- Closing: a new install keeps the default it has just read; anyone else is asked again next login.
 f.close:SetScript('OnClick',function() if f.mode=='disclose' then T.Disclosed() end;dismissed=f.mode;f:Hide() end)
 f:Hide()
 return f
end
function T.PromptChoice()
 local mode=T.Prompt()
 if not mode then if notice and notice:IsShown() then notice:Hide() end;return end
 if dismissed==mode then return end
 if notice and notice:IsShown() then if notice.mode==mode then return end;notice:Hide() end
 if T.Blocked() or (InCombatLockdown and InCombatLockdown()) then return end
 notice=notice or buildNotice()
 notice.mode=mode
 local others='other supported guild map add-ons (GuildMap, OpenMap, GuildMapLite, GuildMate\'s location)'
 if mode=='ask' then
  notice.heading:SetText('Share your location with the guild?')
  notice.body:SetText('Guildmates using War Command or '..others..' can then see where you are. Your position goes only to your current guild, only in the open world, and is never saved. Nothing is sent until you choose.\n\nChange it any time under Settings, Tactical Map.')
  notice.yes:SetLabel('Share my location');notice.no:SetLabel("Don't share")
 elseif mode=='disclose' then
  notice.heading:SetText('Location sharing is on')
  notice.body:SetText('Guildmates using War Command or '..others..' can see where you are. Your position goes only to your current guild, only in the open world, and is never saved.\n\nChange it any time under Settings, Tactical Map, or with /kwcmap share off.')
  notice.yes:SetLabel('Keep sharing');notice.no:SetLabel('Turn off')
 else
  notice.heading:SetText('More guildmates can see you')
  notice.body:SetText('You already share your location. War Command can now also show it to guildmates who use '..others..' instead. It still goes only to your current guild, only in the open world.\n\nNothing new is sent until you choose.')
  notice.yes:SetLabel('Keep sharing');notice.no:SetLabel('Stop sharing')
 end
 -- Tall enough for the wrapped text, with the buttons clear below it.
 notice:SetHeight(math.max(214,66+(notice.body:GetStringHeight() or 0)+66))
 notice:Show();notice:Raise()
 K.Say(mode=='ask' and 'Tactical Map: choose whether to share your location (/kwcmap share on or off).'
  or mode=='disclose' and 'Tactical Map: location sharing is on. To stop: /kwcmap share off.'
  or 'Tactical Map: your shared location can now reach other guild map add-ons. /kwcmap share on accepts, off stops sharing.')
 return notice
end
function T.Notice() return notice end
SLASH_KWCTACTICALMAP1='/kwcmap'
SlashCmdList.KWCTACTICALMAP=function(msg)
 msg=(msg or ''):lower():match('^%s*(.-)%s*$')
 if msg=='debug' then
  local report=T.DebugReport()
  K.Say('Tactical Map report opened. Press Ctrl+A, then Ctrl+C to copy it.')
  T.ShowReport(report)
  return
 end
 local key,val=msg:match('^(%a+)%s+(%a+)$')
 local keys={share='share',world='world',mini='mini',names='names',deaths='deaths'}
 if keys[key] and (val=='on' or val=='off') then
  if T.Set(keys[key],val=='on') then K.Say('Tactical Map '..key..' '..val) else K.Say('Tactical Map: waiting for your guild roster.') end
  return
 end
 local s,state=T.Settings(),T.Status()
 K.Say('Tactical Map: '..state.state..' Guildmates visible: '..state.peers..'. World '..(s.world and 'ON' or 'OFF')..', minimap '..(s.mini and 'ON' or 'OFF')..'.')
 K.Say('/kwcmap debug for a report. /kwcmap share|world|mini|names|deaths on|off. Marker options: /kt settings.')
end
