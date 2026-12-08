-- Toast channels: every channel builds and presents, the action-button factory failing cannot abort
-- startup (UI/Toast.lua constructor), and the loaded version matches the TOC.
local H=dofile('tests/harness/wow.lua')
local w=H.World()
w:AddMember({name='Grom Warcry',rank=5,guid='Player-1-0000000B'})
local c=w:Client('Grom Warcry');w:LoadAddon(c,'KeepersWarCommand');w:Login(c);w:Advance(5)
local K=c.env.KWC;local T=K.Toast;local S=K.WarRoomSkin
H.Check('startup produced no Lua errors',#c.errors==0,tostring(c.errors[1]))
local toc=io.open('KeepersWarCommand/KeepersWarCommand.toc','rb'):read('*a')
H.Check('loaded version matches TOC metadata',toc:find('## Version: '..K.version:gsub('%-','%%-'))~=nil,K.version)
for _,key in ipairs({'ctaNotice','bountyAlert','worldPvPDeath','pvpKill','warCelebration'}) do
 local ch=T.channels[key]
 H.Check('channel registered: '..key,ch~=nil and ch.frame~=nil)
 if ch then
  local ok,err=pcall(ch.Present,ch,{kicker='Test',title='Title',detail='Detail',actions={{label='Open',fn=function() end}}})
  H.Check('channel presents without error: '..key,ok and ch.frame:IsShown(),tostring(err))
  ch.frame:Hide()
 end
end
-- Regression: a missing or failing S.Button must degrade to a plain button, not abort channel construction.
local real=S.Button
S.Button=nil
local ok1,err1=pcall(T.Channel,{key='probeMissing',label='Probe',icon='cta',tone='warn',defaultSlot=9})
S.Button=function() error('factory broke') end
local ok2,err2=pcall(T.Channel,{key='probeBroken',label='Probe',icon='cta',tone='warn',defaultSlot=10})
S.Button=real
H.Check('channel builds when S.Button is missing',ok1 and T.channels.probeMissing~=nil,tostring(err1))
H.Check('channel builds when S.Button errors',ok2 and T.channels.probeBroken~=nil,tostring(err2))
local ok3=pcall(T.channels.probeMissing.Present,T.channels.probeMissing,{title='x',actions={{label='Open',fn=function() end}}})
H.Check('fallback action button presents',ok3 and T.channels.probeMissing.frame.actions[1]:IsShown())
H.Check('no Lua errors',#c.errors==0,tostring(c.errors[1]))
os.exit(H.Summary('toast_channels') and 0 or 1)
