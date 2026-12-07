-- Derived KWC faction ranks from the existing guild World-HK leaderboard.
-- This projection is read-only: it saves no rank, sends no packet, and leaves
-- the character's actual WoW honor rank in its separate identity field.
local K=KWC
local P=K and K.PvP
if not P then return end

local CUTS={
 {8,9}, {14,8}, {23,7}, {35,6}, {50,5},
 {70,4}, {95,3}, {125,2},
}

local function validCount(value)
 return type(value)=='number' and value==value and value>=0
  and value<math.huge and value%1==0
end

local function displayName(value)
 if type(value)~='string' or value=='' then return nil end
 if issecretvalue then
  local ok,secret=pcall(issecretvalue,value)
  if not ok or secret then return nil end
 end
 return value
end

local function rankFor(position)
 if position<=5 then return 15-position end -- R14 through R10, one each
 for _,cut in ipairs(CUTS) do
  if position<=cut[1] then return cut[2] end
 end
 return 1
end

local function nameLess(a,b)
 local al,bl=a:lower(),b:lower()
 if al~=bl then return al<bl end
 return a<b
end

-- Returns rows sorted by competitive position, followed by unranked and
-- unknown rows. The second return is indexed by lowercase canonical name.
--
-- Only currently roster-resolved members with a positive, valid World snapshot
-- receive a KWC rank. A stale snapshot retains its last derived rank but stays
-- marked stale; zero is unranked; absent/invalid data is unknown.
function P.CompetitiveRanks()
 local ok,source=pcall(P.Rankings,'world')
 if not ok or type(source)~='table' then return {},{} end

 local rows,positive,byName={},{},{}
 for _,player in ipairs(source) do
  if type(player)=='table' then
   local name=displayName(player.name)
   if name then
    local value=player.value
    local dataStatus=player.status
    local available=validCount(value) and (dataStatus=='Available' or dataStatus=='Stale')
    local row={name=name,worldHKs=available and value or nil,
     dataStatus=dataStatus or 'Unknown',rankStatus='unknown',rank=nil,position=nil}
    if available and value==0 then
     row.rankStatus='unranked'
    elseif available and value>0 then
     row.rankStatus='ranked'
     positive[#positive+1]=row
    end
    rows[#rows+1]=row
    byName[name:lower()]=row
   end
  end
 end

 table.sort(positive,function(a,b)
  if a.worldHKs~=b.worldHKs then return a.worldHKs>b.worldHKs end
  return nameLess(a.name,b.name)
 end)
 for position,row in ipairs(positive) do
  row.position=position
  row.rank=rankFor(position)
 end

 table.sort(rows,function(a,b)
  if a.position~=nil or b.position~=nil then
   if a.position==nil then return false end
   if b.position==nil then return true end
   return a.position<b.position
  end
  if a.rankStatus~=b.rankStatus then return a.rankStatus=='unranked' end
  return nameLess(a.name,b.name)
 end)
 return rows,byName
end
