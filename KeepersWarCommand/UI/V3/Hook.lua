-- Routes the existing K.UI entry points and /kt into the 3.0 shell when enabled.
-- Pages 3.0 does not implement yet are handed back to the 2.0 War Room, so no
-- feature or alert is lost. /kt v3 on|off switches the default; /kt v3 opens it.
local K=KWC
local V=K.V3
local Sh=V.Shell
local U=K.UI
local W2=K.WarRoom2

local legacyToggle,legacyOpen,legacyRefresh=U.Toggle,U.Open,U.Refresh
Sh.legacyShow=function(key,arg) legacyOpen(key,arg) end

local function v3page(page)
 local key=page
 if type(page)=='string' then
  local map={['War Room']='dashboard',Home='dashboard',Overview='dashboard',['Bounty Board']='bounties',Bounties='bounties',
   ['CTA Board']='cta',['CTA Entry']='cta',['After Action']='cta',['Calls to Arms']='cta',['World PvP Deaths']='records',['Death Leaderboard']='records',['Guild Records']='records',['Deaths & Records']='records',['Guild Services']='dashboard',['Guild Roster']='dashboard',Services='dashboard',Settings='settings',Options='settings',Alerts='alerts',['Addon Checker']='settings',['World PvP']='pvp',['Scout Network']='pvp',Leaderboards='leaderboards',['PvP Leaderboard']='leaderboards'}
  key=map[page] or page
 end
 return key
end

-- Retired modules (E12) never reach the 3.0 shell; the adapter prints the notice.
local RETIRED={lfg=true,['looking for group']=true,['guild lfg']=true,raid=true,raids=true,['raid tools']=true,
 ['raid spoils']=true,['war spoils']=true,warspoils=true,spoils=true}
local function retired(page)
 if type(page)~='string' then return false end
 local k=page:lower()
 return RETIRED[k] or k:match('^raid tools: ')~=nil
end

function U.Toggle(page)
 if retired(page) then return legacyToggle(page) end
 if not Sh.Enabled() then return legacyToggle(page) end
 local key=v3page(page)
 if key and not Sh.Implements(key) then key='dashboard' end
 Sh.Toggle(key)
end
function U.Open(page,arg)
 if retired(page) then return legacyOpen(page,arg) end
 if not Sh.Enabled() then return legacyOpen(page,arg) end
 local key=v3page(page)
 if key and Sh.Implements(key) then
  if W2 and W2.IsShown and W2.IsShown() then W2.Frame():Hide() end
  return Sh.Show(key,arg)
 end
 -- A name 3.0 does not know says so and opens the dashboard; the 2.0 window is reached only through /kt v3 off.
 if page and page~='' and K.Say then K.Say('No 3.0 page named "'..tostring(page)..'"; showing the War Room.') end
 return Sh.Show('dashboard',arg)
end
function U.Refresh() legacyRefresh();Sh.Refresh() end
U.GuildRecordsRefresh,U.CheckerRefresh=U.Refresh,U.Refresh

local C=K.Commands
local run=C.Run
function C.Run(input)
 local cmd,arg=tostring(input or ''):match('^(%S*)%s*(.-)%s*$');cmd=(cmd or ''):lower();arg=(arg or ''):lower()
 if (cmd=='rivals' or cmd=='rivalries') and Sh.Enabled() then Sh.Show('rivalries');return end
 if cmd=='visual' then V.Preview.Command(arg);return end
 if cmd=='v3' or cmd=='3' then
  if arg=='on' then Sh.SetEnabled(true);K.Say('KWC 3.0 interface ON (/kt v3 off to go back).')
  elseif arg=='off' then Sh.SetEnabled(false);if Sh.IsShown() then Sh.Frame():Hide() end;K.Say('KWC 3.0 interface OFF; the 2.0 War Room is used.')
  elseif arg=='neutral' or arg=='trogdor' or arg=='auto' then
   if KWCDB then KWCDB.settings.ui3Skin=(arg~='auto') and arg or nil end
   if Sh.IsShown() then Sh.ApplyBrand() end
   K.Say('KWC 3.0 skin: '..arg)
  else Sh.Show(arg~='' and arg or nil) end
  return
 end
 return run(input)
end
