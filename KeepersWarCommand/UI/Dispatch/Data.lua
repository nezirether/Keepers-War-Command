-- Dispatch Board read-only data adapter. The flagship board reads ONLY the
-- native World PvP area snapshot (K.PvP.Rankings('world')): never the native
-- lifetime total and never the weekly counter. Nothing here writes saved data.
local K=KWC
local B=K.Dispatch or {};K.Dispatch=B
local D={};B.Data=D

D.metric='world'
D.title='World PvP'
D.subtitle='Lifetime HKs \194\183 Battlegrounds excluded'
D.dash='\226\128\148'
D.emptyText='No World PvP stats yet.'

local function short(name) return tostring(name or ''):match('^[^%-]+') or tostring(name or '') end
D.short=short

-- Explicit status mapping. Weekly flags are never applied to World rows.
function D.Display(row,metric)
 metric=metric or D.metric
 local value=row.value
 if value==nil then return {text=D.dash,note='Awaiting stats',ranked=false} end
 if metric=='weekly' then
  if row.status=='Baseline unknown' then
   return {text=D.dash,note='Weekly baseline unknown',ranked=false,cached=value,detail=tostring(value)}
  end
  if row.status=='Partial' then return {text=tostring(value),note='Partial week',ranked=true} end
 end
 if row.status=='Stale' then
  local at=row.snapshot and row.snapshot.at
  return {text=tostring(value),note='Last known',detail=at and at>0 and date('%Y-%m-%d',at) or nil,ranked=true}
 end
 return {text=tostring(value),ranked=true}
end

local function rosterIndex()
 local out={}
 if not (GetNumGuildMembers and GetGuildRosterInfo) then return out end
 for i=1,GetNumGuildMembers() or 0 do
  local name,_,_,level,_,zone,_,_,online,_,classFile=GetGuildRosterInfo(i)
  if name then out[short(name):lower()]={level=tonumber(level),zone=zone,online=online and true or false,class=classFile} end
 end
 return out
end

local function profile(name)
 local I=K.Identity
 if not (I and I.Profile) then return {} end
 local ok,p=pcall(I.Profile,name)
 return ok and type(p)=='table' and p or {}
end

-- Native UnitPVPRank enum 5..18 is shown as honor rank 1..14 (already normalized by Identity).
function D.Rows(scope)
 local list=(K.PvP and K.PvP.Rankings and K.PvP.Rankings(D.metric)) or {}
 local roster=rosterIndex()
 local me=K.PvP and K.PvP.PlayerName and K.PvP.PlayerName()
 local local_=K.V3 and K.V3.Data and K.V3.Data.LocalIdentity
 local rows,position={},0
 for _,r in ipairs(list) do
  local info=roster[short(r.name):lower()] or {}
  local p=profile(r.name)
  local e={name=r.name,value=r.value,status=r.status,snapshot=r.snapshot,
   class=p.class or info.class,race=p.race,sex=p.sex,rank=p.rank,level=info.level,zone=info.zone,online=info.online}
  if me and short(me):lower()==short(r.name):lower() and local_ then
   local ok,id=pcall(local_)
   if ok and type(id)=='table' then e.race,e.class,e.sex,e.rank=id.race or e.race,id.class or e.class,id.sex or e.sex,id.rank or e.rank end
   e.me=true
  end
  e.display=D.Display(e)
  if e.display.ranked then position=position+1;e.position=position end
  if scope~='online' or e.online then rows[#rows+1]=e end
 end
 return rows,#list
end

function D.LastUpdate(rows)
 local newest
 for _,r in ipairs(rows or {}) do
  local at=r.snapshot and r.snapshot.at
  if at and at>0 and (not newest or at>newest) then newest=at end
 end
 return newest
end
