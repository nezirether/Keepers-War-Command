-- Seasonal War Room decorations: temporary, static, active by game date unless
-- switched off in Settings. Presentation only: no timers, no network traffic, no
-- mouse input. War Room Classic artwork is never replaced, so hiding these
-- textures restores it.
local K=KWC
local Kit,S=K.Kit,K.WarRoomSkin
local OWNER=S.OWNER
local V={};K.WinterVeil=V
-- file, visible area of the canvas, width / height of that area
local WINTER={
 garland={'HeaderGarland',{28/1024,1000/1024,0,116/128},972/116},
 cornerLeft={'FrostCornerLeft',{0,1,0,1},1},
 cornerRight={'FrostCornerRight',{0,1,0,1},1},
 emblem={'WinterVeilEmblem',{0,1,84/512,428/512},512/344},
}
-- The calendar. A season shows only once its artwork is listed here; until then
-- its dates look like War Room Classic. Add art with the same five keys.
V.SEASONS={
 {key='winterveil',first=20261126,last=20261231,dir='WinterVeil\\',art=WINTER,
  greeting='Happy Winter Veil!',flavor='Frost on the road to war.',painting='Modernization\\31_WinterPanoramas\\DashboardWelcome'},
 -- Waiting for the New Year packets (NewYear\ folder).
 {key='newyear',first=20270101,last=20270114,dir='NewYear\\',art=nil,
  greeting='Happy New Year!',flavor='A fresh year of war.',painting=nil},
}
V.FIRST,V.LAST=V.SEASONS[1].first,V.SEASONS[1].last
local CARD_HEIGHT=84
local corners,banner,card

local function readable(value) return not issecretvalue or not issecretvalue(value) end
local function dayNumber(year,month,day)
 for _,v in ipairs({year,month,day}) do
  if not readable(v) or type(v)~='number' or v%1~=0 then return end
 end
 if year<2020 or month<1 or month>12 or day<1 or day>31 then return end
 return year*10000+month*100+day
end
-- The game calendar first; the computer's date if the client cannot supply it.
function V.Today()
 if C_DateAndTime and C_DateAndTime.GetCurrentCalendarTime then
  local ok,now=pcall(C_DateAndTime.GetCurrentCalendarTime)
  if ok and readable(now) and type(now)=='table' then
   local today=dayNumber(now.year,now.month,now.monthDay)
   if today then return today end
  end
 end
 local ok,now=pcall(date,'*t')
 if ok and type(now)=='table' then return dayNumber(now.year,now.month,now.day) end
end
-- The season whose dates and artwork are both available today.
function V.Season()
 local today=V.Today()
 if not today then return end
 for _,season in ipairs(V.SEASONS) do
  if season.art and today>=season.first and today<=season.last then return season end
 end
end
function V.InSeason() return V.Season()~=nil end
function V.Enabled() return not (KWCDB and KWCDB.settings and KWCDB.settings.winterVeil==false) end
function V.Active() return V.Enabled() and V.InSeason() end
-- Winter paintings elsewhere (the tutorial card) belong to Winter Veil alone.
function V.Winter() local s=V.Season();return V.Enabled() and s~=nil and s.key=='winterveil' end

local made={}
local function dress(t,key)
 local season=V.Season()
 if not season then return end
 local art=season.art[key]
 t:SetTexture(Kit.MEDIA..season.dir..art[1]);t:SetTexCoord(art[2][1],art[2][2],art[2][3],art[2][4])
 made[t].season=season.key
end
local function texture(parent,key,layer,subLevel)
 local t=parent:CreateTexture(nil,layer or 'ARTWORK',nil,subLevel or 1)
 made[t]={key=key};dress(t,key)
 return t
end
-- A texture made in one season is repainted if a later one is showing.
local function refresh()
 local season=V.Season()
 if not season then return end
 for t,info in pairs(made) do if info.season~=season.key then dress(t,info.key) end end
end
local function aspect(key) local s=V.Season() or V.SEASONS[1];local a=s.art[key];return a and a[3] or 1 end
local function sized(t,key,height) t:SetSize(math.floor(height*aspect(key)+0.5),height) end

-- Frosted lantern brackets that hug the outside of the window's top corners.
function V.Window(window)
 local on=V.Active()
 if on then refresh() end
 if on and not corners then
  corners=CreateFrame('Frame',nil,window)
  corners:SetAllPoints(window);corners:SetFrameLevel(window:GetFrameLevel()+25);corners:EnableMouse(false)
  local left=texture(corners,'cornerLeft','OVERLAY');left:SetSize(84,84);left:SetPoint('TOPLEFT',corners,'TOPLEFT',-26,18)
  local right=texture(corners,'cornerRight','OVERLAY');right:SetSize(84,84);right:SetPoint('TOPRIGHT',corners,'TOPRIGHT',28,18)
  corners.left,corners.right=left,right
 end
 if corners then corners:SetShown(on) end
end

-- Festive banner at the right of the header, only where it cannot cover the page
-- artwork, title or tabs. heraldry: the header is showing its own page artwork.
-- Returns the left edge of the banner so the title text can stop before it.
function V.Header(strip,heraldry,width)
 -- The festive banner carried guild lettering; the public build shows no banner (garland and frost remain).
 local on=V.Active() and (V.Season() or V.SEASONS[1]).art.banner~=nil
 local limit=heraldry and 596 or 430
 local height=math.min(64,math.floor((width-52-limit)/aspect('banner')))
 if not on or height<44 then
  if banner then banner:Hide() end
  return
 end
 if not banner then banner=texture(strip,'banner','ARTWORK',3);banner:SetPoint('RIGHT',strip,'RIGHT',-52,0) end
 refresh();sized(banner,'banner',height);banner:Show()
 return width-52-math.floor(height*aspect('banner')+0.5)
end

-- Crop a wide painting to cover a region without stretching it.
-- aspect: painting width / height. centre: vertical point to keep in view.
function V.Cover(texture,width,height,aspect,centre)
 if width<=0 or height<=0 then return end
 local wanted=width/height
 if wanted>=aspect then
  local span=aspect/wanted
  local top=math.max(0,math.min(1-span,(centre or 0.5)-span/2))
  texture:SetTexCoord(0,1,top,top+span)
 else
  local span=wanted/aspect
  texture:SetTexCoord((1-span)/2,(1+span)/2,0,1)
 end
end

-- Greeting row at the top of the Dashboard. Returns the height it occupies.
function V.Dashboard(parent,width)
 if not V.Active() then
  if card then card:Hide() end
  return 0
 end
 if not card then
  card=CreateFrame('Frame',nil,parent);card:EnableMouse(false)
  Kit.Fill(card,OWNER,'surface');Kit.Border(card,OWNER,'lineSoft',1,0.9)
  -- Snowbound camp behind the greeting, darkened so the text stays readable.
  card.panorama=card:CreateTexture(nil,'BACKGROUND',nil,2);card.panorama:SetAllPoints(card)
  card.shade=card:CreateTexture(nil,'BACKGROUND',nil,3);card.shade:SetAllPoints(card);card.shade:SetColorTexture(0.05,0.04,0.05,0.55)
  card.emblem=texture(card,'emblem','ARTWORK',2);sized(card.emblem,'emblem',72);card.emblem:SetPoint('LEFT',card,'LEFT',10,0)
  card.greeting=Kit.Text(card,OWNER,'display',20,'text')
  card.greeting:SetPoint('TOPLEFT',card,'TOPLEFT',128,-22)
  card.flavor=S.Text(card,'small','accentText')
  card.flavor:SetPoint('TOPLEFT',card,'TOPLEFT',128,-50)
  card.garland=texture(card,'garland','ARTWORK',1)
  card.garland:SetPoint('TOPRIGHT',card,'TOPRIGHT',-8,-1)
 end
 local season=V.Season()
 refresh()
 card.greeting:SetText(season.greeting);card.flavor:SetText(season.flavor)
 if season.painting then card.panorama:SetTexture(Kit.MEDIA..season.painting);card.panorama:Show() else card.panorama:Hide() end
 card:ClearAllPoints();card:SetPoint('TOPLEFT',parent,'TOPLEFT',0,0);card:SetSize(width,CARD_HEIGHT)
 V.Cover(card.panorama,width,CARD_HEIGHT,4,0.58)
 local textRight=width-12
 -- The garland hangs from the card's top edge when there is room beside the text.
 local garland=math.min(300,width-440)
 if garland>=160 then
  card.garland:SetSize(garland,math.floor(garland/aspect('garland')+0.5));card.garland:Show()
  textRight=width-garland-16
 else card.garland:Hide() end
 card.greeting:SetWidth(math.max(1,textRight-128));card.flavor:SetWidth(math.max(1,textRight-128))
 card:Show()
 return CARD_HEIGHT+10
end

function V.SetEnabled(enabled)
 if not KWCDB or not KWCDB.settings then return end
 KWCDB.settings.winterVeil=enabled and true or false
 local W=K.WarRoom2
 if W.UpdateHeaderArtwork then W.UpdateHeaderArtwork() end
 local dashboard=W.pages.dashboard
 if dashboard and dashboard._built then Kit.Safe(dashboard.Layout,dashboard) end
 W.Refresh(true)
end
