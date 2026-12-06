-- KWC 3.0 War Room shell: guild-branded frame with navigation and a page host.
-- Pages not yet rebuilt open the 2.0 War Room page of the same id, so no
-- feature is lost while 3.0 pages land one by one.
local K=KWC
local V=K.V3 or {};K.V3=V
local D=K.Design
local S={pages={}};V.Shell=S
V.defaultOn=true -- dev builds route /kt here; stored setting overrides

local frame,nav,header,content,current,built,council
local FRAME_W,FRAME_H=1040,680

function S.Enabled()
 local v=KWCDB and KWCDB.settings and KWCDB.settings.ui3
 if v==nil then return V.defaultOn end
 return v and true or false
end
function S.SetEnabled(on) if KWCDB and KWCDB.settings then KWCDB.settings.ui3=on and true or false end end

-- page={key,Build(page,host),Update(page,arg),OnShow(page,arg)}
function S.Register(page) S.pages[page.key]=page;return page end
function S.Implements(key) return S.pages[key]~=nil end

-- Optional KWCDB.settings.ui3Skin = 'neutral'|'trogdor' overrides the automatic choice.
function S.Brand()
 local pref=KWCDB and KWCDB.settings and KWCDB.settings.ui3Skin
 -- The dev preview shows the faction library on the neutral skin unless asked for the guild skin.
 if V.Preview and V.Preview.active and V.Preview.state.skin=='neutral' then pref='neutral' end
 local brand=D.Brand.Apply(pref)
 -- Preview only: show the previewed faction's banner, never the real guild's crest.
 if V.Preview and V.Preview.active and brand and brand.crest and brand.crest.kind~='tabard' then
  local f=V.Preview.state.faction
  brand.crest={kind='shield',faction=(f=='Horde' or f=='Alliance') and f or nil}
 end
 return brand
end

local function build()
 if built then return end
 built=true
 frame=CreateFrame('Frame','KWC3_WarRoom',UIParent)
 frame:SetSize(FRAME_W,FRAME_H);frame:SetPoint('CENTER')
 frame:SetFrameStrata('HIGH');frame:SetToplevel(true);frame:SetClampedToScreen(true)
 frame:SetMovable(true);frame:EnableMouse(true);frame:RegisterForDrag('LeftButton')
 frame:SetScript('OnDragStart',function(f) f:StartMoving() end)
 frame:SetScript('OnDragStop',function(f) f:StopMovingOrSizing() end)
 frame.bg=D.Widgets.skinned(frame,'windowBg','base','BACKGROUND');frame.bg:SetAllPoints(frame)
 frame.rail=D.Widgets.skinned(frame,'railBg','panel','BORDER');frame.rail:SetPoint('TOPLEFT');frame.rail:SetPoint('BOTTOMLEFT');frame.rail:SetWidth(D.size.navWidth+20)
 frame.railCloth=frame:CreateTexture(nil,'BORDER');frame.railCloth:SetAllPoints(frame.rail);frame.railCloth:Hide()
 function frame:ApplyRailArt() local p=D.ArtPath('railCloth');if p then self.railCloth:SetTexture(p);if self.railCloth.SetVertTile then self.railCloth:SetVertTile(true) end;self.railCloth:SetTexCoord(0,1,0,math.max(1,(self:GetHeight() or 256)/256));self.railCloth:Show() else self.railCloth:Hide() end end
 frame:ApplyRailArt()
 if UISpecialFrames then tinsert(UISpecialFrames,'KWC3_WarRoom') end
 D.Widgets.WindowFrame(frame)
 frame.barText=D.Widgets.text(frame,D.type.body+1,'gold','body');frame.barText:SetPoint('LEFT',frame,'TOPLEFT',14,-16);frame.barText:SetText('KEEPERS WAR COMMAND');if K.Kit and K.Kit.SetFont then K.Kit.SetFont(frame.barText,'body',D.type.body+1,'OUTLINE') end
 frame.barVersion=D.Widgets.text(frame,D.type.kicker,'muted','narrow');frame.barVersion:SetPoint('RIGHT',frame,'TOPRIGHT',-40,-16);frame.barVersion:SetText(tostring(K.version or ''))
 header=D.Widgets.ShellHeader(frame,D.size.navWidth+20)
 header:SetPoint('TOPLEFT',frame,'TOPLEFT',4,-38)
 nav=D.Widgets.NavList(frame,function(key) S.Show(key) end,D.size.navWidth)
 nav:SetPoint('TOPLEFT',frame,'TOPLEFT',10,-112)
 -- Recessed content well: a darker inset with its own rim so pages read as set into the frame.
 frame.well=D.Widgets.Panel(frame,10,10)
 frame.well:SetPoint('TOPLEFT',frame,'TOPLEFT',D.size.navWidth+28,-36);frame.well:SetPoint('BOTTOMRIGHT',frame,'BOTTOMRIGHT',-10,10)
 -- Rail edge: a gold rule with a dark channel, separating the command rail from the work area.
 frame.railRule=D.Widgets.fill(frame,'goldDim','OVERLAY');frame.railRule:SetPoint('TOPLEFT',frame,'TOPLEFT',D.size.navWidth+20,-36);frame.railRule:SetPoint('BOTTOMLEFT',frame,'BOTTOMLEFT',D.size.navWidth+20,10);frame.railRule:SetWidth(2)
 frame.railShade=D.Widgets.fill(frame,'base','OVERLAY');frame.railShade:SetPoint('TOPLEFT',frame,'TOPLEFT',D.size.navWidth+22,-36);frame.railShade:SetPoint('BOTTOMLEFT',frame,'BOTTOMLEFT',D.size.navWidth+22,10);frame.railShade:SetWidth(3)
 content=CreateFrame('Frame',nil,frame)
 content:SetPoint('TOPLEFT',frame,'TOPLEFT',D.size.navWidth+36,-46)
 content:SetPoint('BOTTOMRIGHT',frame,'BOTTOMRIGHT',-16,16)
 S.content=content
 frame.title=D.Widgets.text(content,D.type.title,'text','display');frame.title:SetPoint('TOPLEFT',content,'TOPLEFT',0,0)
 frame.sub=D.Widgets.text(content,D.type.body,'muted','body');frame.sub:SetPoint('TOPLEFT',frame.title,'BOTTOMLEFT',0,-2)
 -- War Council: private officer workspace launcher (shown only to officers with the officer add-on).
 council=D.Widgets.Button(frame,'War Council',D.size.navWidth,'danger',function() if S.OfficerAvailable() then K.Officer.Open() end end,34)
 council:SetPoint('BOTTOMLEFT',frame,'BOTTOMLEFT',10,16);council:Hide()
 local close=CreateFrame('Button',nil,frame);close:SetSize(24,24);close:SetPoint('TOPRIGHT',frame,'TOPRIGHT',-8,-5)
 close.label=D.Widgets.text(close,D.type.section,'muted','body');close.label:SetPoint('CENTER');close.label:SetText('x')
 close:SetScript('OnClick',function() frame:Hide() end)
 -- Brand follows guild changes and skin switches.
 frame:RegisterEvent('PLAYER_GUILD_UPDATE');frame:RegisterEvent('PLAYER_ENTERING_WORLD')
 frame:SetScript('OnEvent',function() D.Repaint();S.ApplyBrand() end)
 frame:Hide()
end

function S.ApplyBrand()
 if not built then return end
 local b=S.Brand()
 header:SetBrand(b)
 S.brand=b
 if frame.ApplyRailArt then frame:ApplyRailArt() end
 if frame.ApplyFrameArt then frame:ApplyFrameArt() end
end

function S.Frame() build();return frame end
function S.Parts() build();return {header=header,nav=nav,content=content,council=council} end
function S.OfficerAvailable() return K.Officer and type(K.Officer.Open)=='function' and K.IsOfficer and K.IsOfficer() and true or false end
function S.IsShown() return frame and frame:IsShown() end
function S.Current() return current end

local TITLES={dashboard={'War Room','Your guild at a glance.'},leaderboards={'Leaderboards','Honorable kills by guildmate.'},
 bounties={'Bounty Board','Mark enemies, report sightings, claim the kill.'},
 records={'Deaths & Guild Records','Game death totals across the guild.'},
 cta={'Calls to Arms','Rally guildmates for World PvP.'},
 settings={'Settings','Search and change any setting.'},
 alerts={'Alerts','Popups, sounds and previews.'},
 pvp={'World PvP','Open-world kills, guildmate deaths and enemy dossiers.'},
 rivalries={'Guild Rivalries','Enemy guilds you have fought in the open world.'}}

function S.Show(key,arg)
 key=D.Nav.Find(key) and key or 'dashboard'
 -- The dev preview is isolated: it only ever shows the Leaderboards page.
 if V.Preview and V.Preview.active and key~='leaderboards' then return false end
 -- Every navigable page is a 3.0 page; an unknown key opens the dashboard instead of switching shells.
 if not S.Implements(key) then key='dashboard' end
 build()
 S.ApplyBrand()
 local page=S.pages[key]
 if current and current~=page and current.host then current.host:Hide() end
 current=page
 if not page.host then
  page.host=CreateFrame('Frame',nil,content)
  page.host:SetPoint('TOPLEFT',content,'TOPLEFT',0,-58);page.host:SetPoint('BOTTOMRIGHT',content,'BOTTOMRIGHT',0,0)
  K.Kit.Safe(page.Build,page,page.host)
 end
 page.host:Show()
 local t=TITLES[key] or {key,''}
 frame.title:SetText(t[1]);frame.sub:SetText(t[2])
 frame:Show()
 if page.OnShow then K.Kit.Safe(page.OnShow,page,arg) end
 S.Update()
 if KWCDB and KWCDB.settings and not (V.Preview and V.Preview.active) then KWCDB.settings.ui3LastPage=key end
 return true
end

function S.Update()
 if not (frame and frame:IsShown() and current) then return end
 nav:Refresh(current.key,V.Data.Badges())
 if council then council:SetShown(S.OfficerAvailable() and not (V.Preview and V.Preview.active)) end
 if current.Update then K.Kit.Safe(current.Update,current) end
end

function S.Toggle(key)
 build()
 if frame:IsShown() and (not key or (current and current.key==key)) then frame:Hide();return end
 S.Show(key or (KWCDB and KWCDB.settings and KWCDB.settings.ui3LastPage) or 'dashboard')
end

-- Coalesced refresh (sync traffic can be bursty).
local dirty,since=false,0
local ticker=CreateFrame('Frame')
ticker:SetScript('OnUpdate',function(_,dt)
 since=since+dt
 if not dirty or since<0.25 then return end
 since=0;dirty=false;S.Update()
end)
function S.Refresh(now) dirty=true;if now then since=1 end end
