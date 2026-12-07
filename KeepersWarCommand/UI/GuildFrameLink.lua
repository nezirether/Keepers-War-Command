-- KWC side tab inside the client's own Guild & Communities window.
--
-- Runtime facts this relies on (the window is load-on-demand and builds its side tabs itself):
--  * The tabs are keys on the window: ChatTab, RosterTab, GuildBenefitsTab, GuildInfoTab and
--    GuildPreferredPlaySettingsTab, top to bottom down its right edge, made from RightSideTabTemplate.
--  * The window decides which tabs exist and are shown inside its own UpdateCommunitiesTabs, which runs
--    after OnShow. A hook that only runs on OnShow therefore sees no tabs and never places anything.
--    This module re-places after UpdateCommunitiesTabs and again one frame after OnShow.
--  * The GuildInfoTab is shown only for the player's guild, so the KWC tab is shown only then.
-- The KWC tab is a sibling made from the same template and anchored 20 units under the lowest shown game
-- tab, exactly like the game's own tabs under each other. It never moves, hides or re-anchors anything the
-- game or another addon made. Supported calls only: CreateFrame, HookScript, hooksecurefunc, C_Timer.After.
local K=KWC
local G={};K.GuildFrameLink=G

local FRAMES={'CommunitiesFrame','GuildFrame'}
local TAB_KEYS={'ChatTab','RosterTab','GuildBenefitsTab','GuildInfoTab','GuildPreferredPlaySettingsTab'}
local GAP=20
local FALLBACK='Interface\\AddOns\\KeepersWarCommand\\Media\\WarRoomClassic\\Crest_SmallMark'
local tabs,hooked={},{}

local function iconPath()
 local S=K.WarRoomSkin
 return (S and S.AssetPath and S.AssetPath('crestSmallMark')) or FALLBACK
end

local function lowestShown(frame)
 local last,info
 for _,key in ipairs(TAB_KEYS) do
  local t=frame[key]
  if type(t)=='table' and t.IsShown and t:IsShown() then last=t end
 end
 info=frame.GuildInfoTab
 return last,type(info)=='table' and info.IsShown and info:IsShown() or false
end

local function make(frame)
 -- The game's own side tab template, so the KWC tab matches size, background, highlight and check art.
 local ok,b=pcall(CreateFrame,'CheckButton',nil,frame,'RightSideTabTemplate')
 if not ok or type(b)~='table' then
  b=CreateFrame('CheckButton',nil,frame)
  b:SetSize(32,32)
  local back=b:CreateTexture(nil,'BORDER')
  back:SetTexture('Interface\\SpellBook\\SpellBook-SkillLineTab');back:SetSize(64,64);back:SetPoint('TOPLEFT',-3,11)
  b.Icon=b:CreateTexture(nil,'ARTWORK');b.Icon:SetSize(30,30);b.Icon:SetPoint('CENTER')
  b:SetHighlightTexture('Interface\\Buttons\\ButtonHilight-Square','ADD')
  b:SetCheckedTexture('Interface\\Buttons\\CheckButtonHilight')
 end
 if type(b.Icon)~='table' then b.Icon=b:CreateTexture(nil,'ARTWORK');b.Icon:SetSize(30,30);b.Icon:SetPoint('CENTER') end
 b.Icon:SetTexture(iconPath())
 b:SetScript('OnClick',function(self)
  if PlaySound and SOUNDKIT and SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON then pcall(PlaySound,SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON) end
  self:SetChecked(false) -- KWC opens in its own window; this tab never holds the guild window's selection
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
 return b
end

-- Places the KWC tab for the window as it stands now. Cheap and idempotent.
local function update(frame)
 local b=tabs[frame]
 if not b then return end
 local last,guild=lowestShown(frame)
 local show=last~=nil and guild
 if show then
  b.Icon:SetTexture(iconPath())
  local w,h=last:GetWidth(),last:GetHeight() -- match the game's tabs exactly
  if w and h and w>0 and h>0 then b:SetSize(w,h) end
  b:ClearAllPoints();b:SetPoint('TOPLEFT',last,'BOTTOMLEFT',0,-GAP)
 end
 b:SetShown(show and true or false)
 b:SetChecked(false)
end

local function attach(frame)
 if type(frame)~='table' or not frame.HookScript or tabs[frame] then return false end
 local ok=pcall(function()
  tabs[frame]=make(frame)
  frame:HookScript('OnShow',function(self)
   update(self)
   if C_Timer and C_Timer.After then C_Timer.After(0,function() if tabs[self] then update(self) end end) end
  end)
  -- The window lays its tabs out here; re-place after it has.
  if type(frame.UpdateCommunitiesTabs)=='function' and hooksecurefunc then
   hooksecurefunc(frame,'UpdateCommunitiesTabs',function(self) update(self) end)
  end
  update(frame)
 end)
 if not ok then tabs[frame]=nil end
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
function G.Button(frameName) return tabs[_G[frameName or FRAMES[1]]] end

-- One-line facts about the live window, for verification (/kt guilddiag).
function G.Diagnose()
 local out={}
 for _,name in ipairs(FRAMES) do
  local frame=_G[name]
  if not frame then out[#out+1]=name..': not loaded'
  else
   local parts={name..': '..(frame.IsShown and frame:IsShown() and 'shown' or 'hidden')}
   for _,key in ipairs(TAB_KEYS) do
    local t=frame[key]
    parts[#parts+1]=key..'='..(type(t)=='table' and (t:IsShown() and 'shown' or 'hidden') or 'absent')
   end
   local b=tabs[frame]
   parts[#parts+1]='KWC tab='..(b and (b:IsShown() and 'shown' or 'hidden') or 'not installed')
   out[#out+1]=table.concat(parts,', ')
  end
 end
 return out
end

K.On('PLAYER_LOGIN',function() G.Install() end)
K.On('ADDON_LOADED',function(name)
 if name=='Blizzard_Communities' or name=='Blizzard_GuildUI' then G.Install() end
end)
