-- KWC icon inside the native Guild & Communities window (simulated window; native placement needs a capture).
local H=dofile('tests/harness/wow.lua')
local w=H.World({guildName='Iron Pact'})
w:AddMember({name='Test Player',rank=3,guid='Player-1-0000000A'})
local c=w:Client('Test Player')
w:LoadAddon(c,'KeepersWarCommand');w:Login(c);w:Advance(4)
local K=c.env.KWC
local G=K.GuildFrameLink
H.Check('no native window yet: install is a harmless no-op',G.Install()==false and #c.errors==0)
-- A stand-in for the load-on-demand Blizzard window with its own side tabs.
local CF=c.env.CreateFrame('Frame','CommunitiesFrame',c.env.UIParent)
CF.RosterTab=c.env.CreateFrame('Button',nil,CF);CF.RosterTab:SetPoint('TOPLEFT',CF,'TOPRIGHT',0,-50)
CF.GuildInfoTab=c.env.CreateFrame('Button',nil,CF);CF.GuildInfoTab:SetPoint('TOPLEFT',CF,'TOPRIGHT',0,-100)
local before={CF.RosterTab:GetPoint()}
local beforeInfo={CF.GuildInfoTab:GetPoint()}
w:Fire(c,'ADDON_LOADED','Blizzard_Communities')
local b=G.Button('CommunitiesFrame')
H.Check('a KWC icon is added to the native window when its module loads',b~=nil and b:GetParent()==CF)
local after={CF.RosterTab:GetPoint()}
H.Check('existing native tabs are untouched (same anchors)',after[1]==before[1] and after[2]==before[2] and after[4]==before[4] and after[5]==before[5])
local afterInfo={CF.GuildInfoTab:GetPoint()}
H.Check('other tabs keep their anchors too',afterInfo[4]==beforeInfo[4] and afterInfo[5]==beforeInfo[5])
H.Check('repeat loads do not add a second icon',(function() G.Install();w:Fire(c,'ADDON_LOADED','Blizzard_Communities');return G.Button('CommunitiesFrame')==b end)())
local opened=0
local toggle=K.UI.Toggle
K.UI.Toggle=function(...) opened=opened+1;return toggle(...) end
b.scripts.OnClick(b)
H.Check('the icon is the KWC crest',(b.icon:GetTexture() or ''):find('Crest',1,true)~=nil,tostring(b.icon:GetTexture()))
H.Check('clicking the icon opens KWC',opened==1 and #c.errors==0)
H.Check('no Lua errors',#c.errors==0,tostring(c.errors[1]))
print('guild_frame_link: done')
