-- Routes only the leaderboard entry points to the Dispatch Board. Every other
-- page, the legacy 2.0 War Room and the /kt v3 rollback keep their existing handlers.
local K=KWC
local B=K.Dispatch
local Board=B.Board
local U=K.UI
local Sh=K.V3 and K.V3.Shell

local KEYS={leaderboards=true,leaderboard=true,['pvp leaderboard']=true,['world pvp leaderboard']=true}
local function isLeaderboard(page) return type(page)=='string' and KEYS[page:lower()] or false end
local function active() return not Sh or not Sh.Enabled or Sh.Enabled() end -- /kt v3 off keeps the legacy route

local previousToggle,previousOpen,previousRefresh=U.Toggle,U.Open,U.Refresh
local function clearOthers()
 if Sh and Sh.IsShown and Sh.IsShown() then Sh.Frame():Hide() end
 local W2=K.WarRoom2
 if W2 and W2.IsShown and W2.IsShown() then W2.Frame():Hide() end
end

function U.Toggle(page)
 if isLeaderboard(page) and active() then
  if Board.IsShown() then Board.Hide() else clearOthers();Board.Show() end
  return
 end
 if Board.IsShown() and page~=nil then Board.Hide() end
 return previousToggle(page)
end
function U.Open(page,arg)
 if isLeaderboard(page) and active() then clearOthers();Board.Show();return end
 if Board.IsShown() then Board.Hide() end
 return previousOpen(page,arg)
end
function U.Refresh()
 if previousRefresh then previousRefresh() end
 if Board.IsShown() then Board.QueueRefresh() end
end
U.GuildRecordsRefresh,U.CheckerRefresh=U.Refresh,U.Refresh

-- The 3.0 shell nav can also request the leaderboards page directly.
if Sh and Sh.Show then
 local shellShow=Sh.Show
 function Sh.Show(key,arg)
  if isLeaderboard(key) and active() then Sh.Frame():Hide();Board.Show();return true end
  return shellShow(key,arg)
 end
end
