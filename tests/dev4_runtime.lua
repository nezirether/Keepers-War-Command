-- Focused dev.4 startup, alert-action, refresh and secret-safe button checks.
local H=dofile('tests/harness/wow.lua')
local w=H.World()
w:AddMember({name='Ash Ember',rank=3,guid='Player-1-0000000A'})
local c=w:Client('Ash Ember')
local files=w:LoadAddon(c,'KeepersWarCommand')
local skinAt,toastAt
for i,name in ipairs(files) do
 if name=='UI/WarRoomSkin.lua' then skinAt=i end
 if name=='UI/Toast.lua' then toastAt=i end
end
H.Check('skin loads before Toast',skinAt and toastAt and skinAt<toastAt)
w:Login(c);w:Advance(1)
local K=c.env.KWC
H.Check('CTA Toast channel initializes during startup',K.Toast.channels.ctaNotice~=nil and #c.errors==0)
H.Check('runtime exposes unique dev.4 recovery id',K.version=='3.0.0-dev.4' and K.build=='3.0.0-dev.4-p0-r1' and K.InstanceStatusLine():find(K.build,1,true)~=nil)
local unsupported=false
for frame in pairs(c.eventFrames) do if frame.events.PLAYER_FACTION_CHANGED then unsupported=true end end
H.Check('no frame registers unsupported faction event',not unsupported)

-- Reproduce a mismatched/partial skin where the shared factory is absent.
local factory=K.WarRoomSkin.Button
K.WarRoomSkin.Button=nil
local probe=K.Toast.Channel({key='dev4Probe',label='Probe',enabledKey='probe'})
K.WarRoomSkin.Button=factory
local invoked=0
probe:Present({title='Action probe',actions={{label='Run',fn=function() invoked=invoked+1 end}}},false)
probe.frame.actions[1]:Click('LeftButton')
H.Check('Toast fallback initializes channel actions and remains clickable',probe.frame.actions[1] and invoked==1)

-- WoW Forever may return secret values. Buttons take an inert, disabled-safe path.
local opaque={}
c.env.issecretvalue=function(value) return value==opaque end
local b=K.WarRoomSkin.Button(c.env.UIParent,'Protected','secondary')
b:SetEnabledState(opaque,opaque)
H.Check('opaque enabled state is never stored or used as button state',b.enabled==false and b.reason==nil)
local switched
local toggle=K.WarRoomSkin.Switch(c.env.UIParent,'Secret toggle',function() return opaque end,function(value) switched=value end,180)
H.Check('secret toggle getter is rendered without reading secret state',pcall(toggle.Update,toggle) and toggle.stateReadable==false)
toggle:GetScript('OnClick')(toggle)
H.Check('secret toggle click does not mutate from an unknown secret state',switched==nil)

-- Refresh invokes the complete local-and-peer refresh once, then queues a redraw.
K.V3.Shell.Show('leaderboards')
local page=K.V3.Pages.Leaderboards
local localRefresh,peerRefresh=0,0
K.PvP.RefreshMyStats=function() localRefresh=localRefresh+1 end
K.PvP.RequestGuildHonor=function() peerRefresh=peerRefresh+1 end
H.Check('Refresh action completes and redraws',page.Refresh()==true and localRefresh==1 and peerRefresh==0)
localRefresh,peerRefresh=0,0
page.refresh:GetScript('OnClick')(page.refresh,'LeftButton')
H.Check('native Refresh button handler reaches the single refresh path',localRefresh==1 and peerRefresh==0)
H.Check('startup and focused actions produce no client errors',#c.errors==0,tostring(c.errors[1]))
os.exit(H.Summary('dev4_runtime') and 0 or 1)
