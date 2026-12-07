-- KWC entry point inside the client's own Guild & Communities window.
-- A small KWC icon is attached to that window (only while it is open); clicking it opens or closes the War
-- Room. It is a child of the native window that anchors itself next to the window's existing side tabs and
-- never moves, hides, replaces or re-anchors anything Blizzard or another addon created. Only supported
-- calls are used: CreateFrame, frame:HookScript, and ADDON_LOADED for the load-on-demand Blizzard module.
local K=KWC
local G={};K.GuildFrameLink=G

-- The native window: Guild & Communities (CommunitiesFrame). The older GuildFrame is the fallback.
local FRAMES={'CommunitiesFrame','GuildFrame'}
-- Existing side tabs of the native window; our icon sits just below the lowest one that is on screen.
local TABS={'ChatTab','RosterTab','GuildBenefitsTab','GuildInfoTab'}
local SIZE=32
local buttons={}

-- The same crest as the minimap button; if the skin has not resolved it yet, the file itself.
local FALLBACK='Interface\\AddOns\\KeepersWarCommand\\Media\\WarRoomClassic\\Crest_SmallMark'
local function iconPath()
 local S=K.WarRoomSkin
 return (S and S.AssetPath and S.AssetPath('crestSmallMark')) or FALLBACK
end
local function paint(b)
 local path=iconPath()
 b.icon:SetTexture(path);b.glow:SetTexture(path)
end

local function place(button,frame)
 button:ClearAllPoints()
 local lowest,lowestBottom
 for _,key in ipairs(TABS) do
  local tab=frame[key]
  if type(tab)=='table' and tab.IsShown and tab:IsShown() and tab.GetBottom then
   local bottom=tab:GetBottom()
   if bottom and (not lowestBottom or bottom<lowestBottom) then lowest,lowestBottom=tab,bottom end
  end
 end
 if lowest then button:SetPoint('TOP',lowest,'BOTTOM',0,-8)
 else button:SetPoint('TOPLEFT',frame,'TOPRIGHT',4,-90) end
end

local function build(frame)
 if buttons[frame] then return buttons[frame] end
 local b=CreateFrame('Button',nil,frame)
 b:SetSize(SIZE,SIZE)
 b:SetFrameLevel((frame:GetFrameLevel() or 1)+5)
 b.back=b:CreateTexture(nil,'BACKGROUND');b.back:SetAllPoints(b);b.back:SetColorTexture(0.05,0.04,0.03,0.85)
 b.icon=b:CreateTexture(nil,'ARTWORK');b.icon:SetPoint('TOPLEFT',2,-2);b.icon:SetPoint('BOTTOMRIGHT',-2,2)
 b.glow=b:CreateTexture(nil,'HIGHLIGHT');b.glow:SetAllPoints(b.icon)
 b.glow:SetBlendMode('ADD');b.glow:SetAlpha(0.4)
 b.ring=b:CreateTexture(nil,'BORDER');b.ring:SetAllPoints(b);b.ring:SetColorTexture(0.55,0.42,0.28,1)
 b.back:ClearAllPoints();b.back:SetPoint('TOPLEFT',1,-1);b.back:SetPoint('BOTTOMRIGHT',-1,1)
 paint(b)
 b:SetScript('OnClick',function()
  if K.UI and K.UI.Toggle then K.UI.Toggle() end
 end)
 b:SetScript('OnEnter',function(self)
  if not GameTooltip then return end
  GameTooltip:SetOwner(self,'ANCHOR_RIGHT')
  GameTooltip:SetText('Keepers War Command',1,1,1)
  GameTooltip:AddLine('Open the War Room: World PvP leaderboard, bounties and Calls to Arms.',0.85,0.82,0.76,true)
  GameTooltip:Show()
 end)
 b:SetScript('OnLeave',function() if GameTooltip then GameTooltip:Hide() end end)
 buttons[frame]=b
 return b
end

local function attach(frame)
 if type(frame)~='table' or not frame.HookScript or buttons[frame] then return false end
 local ok=pcall(function()
  local b=build(frame)
  place(b,frame)
  frame:HookScript('OnShow',function(self) local btn=buttons[self];if btn then paint(btn);place(btn,self);btn:Show() end end)
 end)
 return ok
end

-- Install on whichever native window exists now or loads later. Safe to call repeatedly.
function G.Install()
 local done=false
 for _,name in ipairs(FRAMES) do
  local frame=_G[name]
  if frame and attach(frame) then done=true end
 end
 return done
end
function G.Button(frameName) return buttons[_G[frameName or FRAMES[1]]] end

K.On('PLAYER_LOGIN',function() G.Install() end)
K.On('ADDON_LOADED',function(name)
 if name=='Blizzard_Communities' or name=='Blizzard_GuildUI' then G.Install() end
end)
