-- KWC 3.0 UI data adapters: read-only views over existing engine data, shaped
-- for K.Design.Widgets. Nothing here writes SavedVariables or invents values:
-- race, sex, PvP rank and weekly deltas stay nil until the engine records them
-- (E8d), and the widgets render nil as "?" / "—".
local K=KWC
local V=K.V3 or {};K.V3=V
local Data={};V.Data=Data

local function short(name) return tostring(name or ''):match('^[^%-]+') or '' end
Data.short=short

-- lower-case short name -> {class,level,zone,online}
function Data.Roster()
 local out={}
 if not (GetNumGuildMembers and GetGuildRosterInfo) then return out end
 for i=1,GetNumGuildMembers() or 0 do
  local name,_,_,level,_,zone,_,_,online,_,classFile=GetGuildRosterInfo(i)
  if name then out[short(name):lower()]={class=classFile,level=tonumber(level),zone=zone,online=online and true or false} end
 end
 return out
end

local function faction()
 local f=UnitFactionGroup and UnitFactionGroup('player')
 return (f=='Horde' or f=='Alliance') and f or nil
end

-- board: 'world' | 'battleground' | 'lifetime'. Returns leader entries in rank
-- order; members without stats are appended unranked (value=nil).
function Data.Leaders(board,query)
 local roster=Data.Roster()
 local fac=faction()
 local out={}
 local q=query and query~='' and tostring(query):lower() or nil
 for _,r in ipairs((K.PvP and K.PvP.Rankings and K.PvP.Rankings(board)) or {}) do
  if not q or tostring(r.name):lower():find(q,1,true) then
   local info=roster[short(r.name):lower()] or {}
   out[#out+1]={name=r.name,class=info.class,level=info.level,faction=fac,value=r.value,status=r.status,at=r.snapshot and r.snapshot.at,online=info.online}
  end
 end
 return out
end

function Data.MyPosition(board)
 local me=K.PvP and K.PvP.PlayerName and K.PvP.PlayerName()
 if not me then return end
 local list=Data.Leaders(board)
 for i,e in ipairs(list) do
  if tostring(e.name):lower()==tostring(me):lower() then return e.value and i or nil,#list,e end
 end
 return nil,#list
end

local STATUS={ACTIVE='active',COMPLETED='completed',CANCELLED='cancelled'}
local function targetOf(e) return e.details and e.details.target or tostring(e.text or ''):match('^([^@%-|]+)') or e.text end

-- filter: 'ACTIVE' | 'ALL' | 'CLOSED'. Newest sighting or creation first.
function Data.Bounties(filter,query)
 local roster=Data.Roster()
 local fac=faction()
 local out={}
 local q=query and query~='' and tostring(query):lower() or nil
 for _,e in ipairs((KWCDB and KWCDB.bounties) or {}) do
  local st=e.status or 'ACTIVE'
  local keep=filter=='ALL' or (filter=='ACTIVE' and st=='ACTIVE') or (filter=='CLOSED' and st~='ACTIVE')
  local target=tostring(targetOf(e) or '')
  local d=e.details or {}
  if keep and (not q or (target..' '..tostring(d.location or '')..' '..tostring(d.reason or '')):lower():find(q,1,true)) then
   local s=e.sightings and e.sightings[1]
   local seenAt=s and s.receivedAt or nil
   out[#out+1]={id=e.id,target=target,reward=d.reward,reason=d.reason,zone=(s and s.zone) or d.location,
    seenAge=seenAt and math.max(0,(time() or 0)-seenAt) or nil,status=STATUS[st] or 'closed',author=e.author,
    created=e.created,sightings=e.sightings and #e.sightings or 0,_raw=e}
  end
 end
 table.sort(out,function(a,b)
  local aa,bb=a.status=='active',b.status=='active'
  if aa~=bb then return aa end
  return (a.created or 0)>(b.created or 0)
 end)
 return out
end

function Data.ActiveBountyCount()
 local n=0
 for _,e in ipairs((KWCDB and KWCDB.bounties) or {}) do if (e.status or 'ACTIVE')=='ACTIVE' then n=n+1 end end
 return n
end

-- Nav badges for the shell.
function Data.Badges() return {bounties=Data.ActiveBountyCount()} end
