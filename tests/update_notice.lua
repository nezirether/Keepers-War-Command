-- Released clients announce a newer stable release once, outside instances, and
-- never announce a development build. usage: update_notice.lua <older add-on dir>
local H=dofile('tests/harness/wow.lua')
local OLD=assert(arg[1],'older add-on folder required')
local function run(advertised,prepare)
 local w=H.World()
 w:AddMember({name='Grom Warcry',rank=1,guid='Player-1-0000000B'});w:AddMember({name='Ash Ember',rank=3,guid='Player-1-0000000A'})
 local old=w:Client('Ash Ember');if prepare then prepare(old) end;w:LoadAddon(old,OLD);w:Login(old);w:Advance(12)
 local new=w:Client('Grom Warcry');w:LoadAddon(new,'KeepersWarCommand');new.env.KWC.version=advertised or new.env.KWC.version;w:Login(new);w:Advance(40)
 local function told() local n=0;for _,line in ipairs(old.printed) do if line:find('Newer KWC release',1,true) then n=n+1 end end;return n end
 return w,old,new,told
end
local w,old,new,told=run('2.0.8')
H.Check('the older client announces a newer stable release',told()==1,told())
w:Advance(2000);H.Check('and does not repeat it',told()==1,told())
H.Check('its Addon Checker reports the update',old.env.KWC.AddonChecker.Status():find('2.0.8',1,true)~=nil)
H.Check('no Lua errors',#old.errors==0 and #new.errors==0,old.errors[1] or new.errors[1])
w,old,new,told=run(nil)
if new.env.KWC.version:find('-',1,true) then
 w:Advance(1000);H.Check('this development build is never announced as an update',told()==0,told())
else
 w:Advance(1000);H.Check('this release build is announced once under its own version',told()==1 and old.env.KWC.AddonChecker.Status():find(new.env.KWC.version,1,true)~=nil,told()..' '..new.env.KWC.version)
end
H.Check('the installed version is listed accurately',(function() for _,x in ipairs(old.env.KWC.AddonChecker.Entries()) do if x.version==new.env.KWC.version then return true end end;return false end)())
w,old,new,told=run('2.0.8-dev.99');w:Advance(1000)
H.Check('a development version string is never announced',told()==0,told())
w,old,new,told=run('2.0.8',function(c) c.instance='raid' end)
H.Check('nothing is announced inside an instance',told()==0,told())
old.instance=nil;w:Fire(old,'PLAYER_ENTERING_WORLD');w:Advance(1000)
H.Check('it is announced after leaving',told()==1,told())
os.exit(H.Summary('update_notice') and 0 or 1)
