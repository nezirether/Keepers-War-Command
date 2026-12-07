-- KWC side tab inside the native Guild & Communities window (simulated window that lays out its own tabs
-- inside UpdateCommunitiesTabs, after OnShow, like the real one; native placement is verified in game).
local H=dofile('tests/harness/wow.lua')
local w=H.World({guildName='Iron Pact'})
w:AddMember({name='Test Player',rank=3,guid='Player-1-0000000A'})
local c=w:Client('Test Player')
w:LoadAddon(c,'KeepersWarCommand');w:Login(c);w:Advance(4)
local K=c.env.KWC
local G=K.GuildFrameLink
H.Check('no native window yet: install is a harmless no-op',G.Install()==false and #c.errors==0)

local CF=c.env.CreateFrame('Frame','CommunitiesFrame',c.env.UIParent)
local keys={'ChatTab','RosterTab','GuildBenefitsTab','GuildInfoTab'}
for i,k in ipairs(keys) do
 local t=c.env.CreateFrame('CheckButton',nil,CF);t:SetSize(32,32);t:Hide();CF[k]=t
end
function CF:UpdateCommunitiesTabs() -- the window's own layout, run after OnShow
 for i,k in ipairs(keys) do
  local t=self[k];t:ClearAllPoints()
  if i==1 then t:SetPoint('TOPLEFT',self,'TOPRIGHT',0,-30) else t:SetPoint('TOPLEFT',self[keys[i-1]],'BOTTOMLEFT',0,-20) end
  t:Show()
 end
end
local before={}
w:Fire(c,'ADDON_LOADED','Blizzard_Communities')
local b=G.Button('CommunitiesFrame')
H.Check('a KWC tab is created for the native window when its module loads',b~=nil and b:GetParent()==CF)
H.Check('hidden while the window has not laid out any tabs (nothing to sit under)',not b:IsShown())
CF:Show();CF:UpdateCommunitiesTabs();w:Advance(1)
for i,k in ipairs(keys) do before[i]={CF[k]:GetPoint()} end
H.Check('after the window lays out its tabs the KWC tab is shown',b:IsShown())
local p={b:GetPoint()}
H.Check('anchored 20 units under the lowest game tab, left edges aligned',p[1]=='TOPLEFT' and p[2]==CF.GuildInfoTab and p[3]=='BOTTOMLEFT' and p[5]==-20)
H.Check('same size as the game tabs',b:GetWidth()==CF.GuildInfoTab:GetWidth() and b:GetHeight()==CF.GuildInfoTab:GetHeight())
local intact=true
for i,k in ipairs(keys) do local a={CF[k]:GetPoint()};if a[1]~=before[i][1] or a[2]~=before[i][2] or a[5]~=before[i][5] then intact=false end end
H.Check('the game tabs keep their own anchors',intact)
-- no Info tab (not the guild): the KWC tab is not shown
CF.GuildInfoTab:Hide();CF:UpdateCommunitiesTabs();CF.GuildInfoTab:Hide()
CF:UpdateCommunitiesTabs();CF.GuildInfoTab:Hide();CF.scripts.OnShow(CF)
H.Check('not shown on a window without the guild Info tab',not b:IsShown())
CF.GuildInfoTab:Show();CF:UpdateCommunitiesTabs()
H.Check('repeat loads do not add a second tab',(function() G.Install();w:Fire(c,'ADDON_LOADED','Blizzard_Communities');return G.Button('CommunitiesFrame')==b end)())
H.Check('the tab carries the KWC crest',(b.Icon:GetTexture() or ''):find('Crest',1,true)~=nil,tostring(b.Icon:GetTexture()))
local opened=0
local toggle=K.UI.Toggle
K.UI.Toggle=function(...) opened=opened+1;return toggle(...) end
b.scripts.OnClick(b)
H.Check('clicking the tab opens KWC and leaves it unchecked',opened==1 and b.checked==false and #c.errors==0)
H.Check('diagnostic lists the window and the KWC tab state',(function() local d=G.Diagnose();return #d>=1 and d[1]:find('KWC tab=shown',1,true)~=nil end)())
H.Check('no Lua errors',#c.errors==0,tostring(c.errors[1]))
print('guild_frame_link: done')
