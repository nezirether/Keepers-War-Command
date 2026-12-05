-- Faction-scoped public board storage. No transport, UI, or guild-private data.
local K=KWC
local F=K.FactionBoard
local Store={};F.Store=Store
local Protocol=F.Protocol

Store.MAX_BOUNTIES=200
Store.MAX_WEEKLY=500
Store.MAX_PLEDGES_PER_BOUNTY=40
Store.MAX_RECEIPTS=512
Store.RECEIPT_TTL=7*86400

local function integer(v,min,max)
 return type(v)=='number' and v==v and v%1==0 and v>=min and v<=max
end
local function nameKey(value)
 if type(value)~='string' then return nil end
 return value:match('^%s*(.-)%s*$'):lower()
end
local function samePlayer(player,sender)
 local a,b=nameKey(player),nameKey(sender)
 if not a or not b then return false end
 if a==b then return true end
 -- Same-realm sender APIs sometimes omit the realm on one side only.
 local as,bs=a:match('^([^-]+)'),b:match('^([^-]+)')
 return as==bs and (not a:find('-',1,true) or not b:find('-',1,true))
end
local function factionName()
 local value=UnitFactionGroup and UnitFactionGroup('player')
 if value=='Alliance' or value=='Horde' then return value end
end
local function realmName()
 local value=(GetNormalizedRealmName and GetNormalizedRealmName()) or (GetRealmName and GetRealmName())
 if type(value)~='string' or #value<1 or #value>32 or not value:match('^[%w%-]+$') then return end
 return value
end
function Store.Scope()
 local realm,faction=realmName(),factionName()
 if not realm or not faction then return nil,'Realm or faction identity unavailable.' end
 local now=time()
 local week=Protocol.WeekNumber(now)
 if not week then return nil,'Server week is outside the board protocol range.' end
 return {realm=realm,faction=faction,week=week,key=realm..':'..faction}
end
local function root()
 if not KWCDB or type(KWCDB.v3)~='table' or type(KWCDB.v3.faction)~='table' then return end
 return KWCDB.v3.faction
end
local function empty()
 return {bounties={},pledges={},claims={},settlements={},weekly={},guildWeekly={},receipts={}}
end
local function validate(scope,packet,now)
 if type(scope)~='table' or type(packet)~='table' then return false,'missing scope or packet' end
 if packet.realm~=scope.realm or packet.faction~=scope.faction or packet.week~=scope.week then return false,'scope mismatch' end
 if type(packet.sender)~='string' or #packet.sender<1 or #packet.sender>64 or not packet.sender:match("^[%w _'%-]+$") then return false,'transport sender required' end
 if packet.type=='W' and not samePlayer(packet.player,packet.sender) then return false,'weekly player must match transport sender' end
 local clean={}
 for key,value in pairs(packet) do if key~='sender' then clean[key]=value end end
 local wire,reason=Protocol.Encode(clean,now)
 if not wire then return false,reason end
 return true
end
local function recordKey(packet)
 local kind=packet.type
 if kind=='B' then return kind..'/'..packet.id end
 if kind=='P' then return kind..'/'..packet.bountyId..'/'..packet.sender:lower() end
 if kind=='C' or kind=='S' then return kind..'/'..packet.bountyId..'/'..packet.sender:lower() end
 if kind=='W' then return kind..'/'..packet.player:lower()..'/'..packet.scoreWeek..'/'..packet.sender:lower() end
 if kind=='G' then return kind..'/'..packet.guild:lower()..'/'..packet.scoreWeek..'/'..packet.sender:lower() end
 return kind..'/'..packet.digest
end
local function storedRow(data,packet)
 local sender=packet.sender:lower()
 if packet.type=='B' then return data.bounties[packet.id] end
 if packet.type=='P' then return data.pledges[packet.bountyId] and data.pledges[packet.bountyId][sender] end
 if packet.type=='C' then return data.claims[packet.bountyId] and data.claims[packet.bountyId][sender] end
 if packet.type=='S' then return data.settlements[packet.bountyId] and data.settlements[packet.bountyId][sender] end
 if packet.type=='W' then return data.weekly[packet.player:lower()..'/'..packet.scoreWeek..'/'..sender] end
 if packet.type=='G' then return data.guildWeekly[packet.guild:lower()..'/'..packet.scoreWeek..'/'..sender] end
end
local function storedRevision(packet,row)
 if not row then return nil end
 if packet.type=='W' then return row.delta end
 if packet.type=='G' then return row.sum end
 return row.rev
end
local function pruneReceipts(data,now)
 for key,row in pairs(data.receipts) do
  if type(row)~='table' or type(row.sender)~='string' or not integer(row.revision,0,1000000000)
   or not integer(row.seenAt,Protocol.WEEK_ANCHOR,now) or now-row.seenAt>Store.RECEIPT_TTL then data.receipts[key]=nil end
 end
 local entries={}
 for key,row in pairs(data.receipts) do entries[#entries+1]={key=key,at=row.seenAt} end
 table.sort(entries,function(a,b) if a.at~=b.at then return a.at<b.at end;return a.key<b.key end)
 while #entries>Store.MAX_RECEIPTS do data.receipts[table.remove(entries,1).key]=nil end
end
local function prune(data,scope,now)
 for id,bounty in pairs(data.bounties) do
  if type(bounty)~='table' or not integer(bounty.expiresAt,0,4102444800) or bounty.expiresAt<=now then
   data.bounties[id]=nil;data.pledges[id]=nil;data.claims[id]=nil;data.settlements[id]=nil
  end
 end
 local bountyCount=0;for _ in pairs(data.bounties) do bountyCount=bountyCount+1 end
 if bountyCount>Store.MAX_BOUNTIES then
  local rows={};for id,b in pairs(data.bounties) do rows[#rows+1]={id=id,at=b.expiresAt} end
  table.sort(rows,function(a,b) if a.at~=b.at then return a.at<b.at end;return a.id<b.id end)
  while #rows>Store.MAX_BOUNTIES do local row=table.remove(rows,1);data.bounties[row.id]=nil;data.pledges[row.id]=nil;data.claims[row.id]=nil;data.settlements[row.id]=nil end
 end
 local week=scope.week
 for key,row in pairs(data.weekly) do if type(row)~='table' or not integer(row.scoreWeek,0,10000) or row.scoreWeek<week-1 then data.weekly[key]=nil end end
 for key,row in pairs(data.guildWeekly) do if type(row)~='table' or not integer(row.scoreWeek,0,10000) or row.scoreWeek<week-1 then data.guildWeekly[key]=nil end end
 local weeklyCount=0;for _ in pairs(data.weekly) do weeklyCount=weeklyCount+1 end
 local rows={};if weeklyCount>Store.MAX_WEEKLY then
  for key,row in pairs(data.weekly) do rows[#rows+1]={key=key,seenAt=row.seenAt or 0} end
  table.sort(rows,function(a,b) if a.seenAt~=b.seenAt then return a.seenAt<b.seenAt end;return a.key<b.key end)
  while #rows>Store.MAX_WEEKLY do data.weekly[table.remove(rows,1).key]=nil end
 end
 local guildCount=0;for _ in pairs(data.guildWeekly) do guildCount=guildCount+1 end
 if guildCount>Store.MAX_WEEKLY then
  rows={};for key,row in pairs(data.guildWeekly) do rows[#rows+1]={key=key,seenAt=row.seenAt or 0} end
  table.sort(rows,function(a,b) if a.seenAt~=b.seenAt then return a.seenAt<b.seenAt end;return a.key<b.key end)
  while #rows>Store.MAX_WEEKLY do data.guildWeekly[table.remove(rows,1).key]=nil end
 end
 pruneReceipts(data,now)
end
local function migrateLegacyRows(data)
 local function migrate(rows,kind,field)
  for oldKey,row in pairs(rows) do
   if type(row)=='table' and type(row.reporter)~='string' and type(row[field])=='string'
    and integer(row.scoreWeek,0,10000) then
    local base=kind..'/'..row[field]:lower()..'/'..row.scoreWeek
    local receipt=data.receipts[base]
    if type(receipt)=='table' and type(receipt.sender)=='string' then
     local sender=receipt.sender:lower()
     local newKey=row[field]:lower()..'/'..row.scoreWeek..'/'..sender
     if rows[newKey]==nil then
      row.reporter=receipt.sender
      rows[newKey]=row
      rows[oldKey]=nil
      local newReceipt=base..'/'..sender
      if data.receipts[newReceipt]==nil then data.receipts[newReceipt]=receipt end
     end
    end
   end
  end
 end
 migrate(data.weekly,'W','player')
 migrate(data.guildWeekly,'G','guild')
end
function Store.Open()
 local scope,reason=Store.Scope();if not scope then return nil,reason end
 local spaces=root();if not spaces then return nil,'Faction storage migration is not ready.' end
 local data=spaces[scope.key]
 if type(data)~='table' then data=empty();spaces[scope.key]=data end
 for _,field in ipairs({'bounties','pledges','claims','settlements','weekly','guildWeekly','receipts'}) do
  if type(data[field])~='table' then data[field]={} end
 end
 migrateLegacyRows(data)
 prune(data,scope,time())
 return data,scope
end
function Store.Apply(packet,now)
 now=now or time()
 if not integer(now,Protocol.WEEK_ANCHOR,4102444800) then return false,'invalid current time' end
 local data,scope=Store.Open();if not data then return false,scope end
 local ok,reason=validate(scope,packet,now);if not ok then return false,reason end
 prune(data,scope,now)
 local kind=packet.type;local id=packet.bountyId
 if kind=='B' and not data.bounties[packet.id] then
  local count=0;for _ in pairs(data.bounties) do count=count+1 end
  if count>=Store.MAX_BOUNTIES then return false,'bounty cache full' end
 elseif (kind=='P' or kind=='C' or kind=='S') and not data.bounties[id] then
  return false,'unknown or expired bounty'
 end
 if kind=='P' or kind=='C' or kind=='S' then
  local bounty=data.bounties[id]
  if type(bounty)~='table' or type(bounty.poster)~='string' then return false,'invalid stored bounty' end
 end
 if kind=='P' then
  if data.pledges[id]~=nil and type(data.pledges[id])~='table' then return false,'invalid pledge cache' end
  local pledges=data.pledges[id] or {};data.pledges[id]=pledges
  local count=0;for _ in pairs(pledges) do count=count+1 end
  if not pledges[packet.sender:lower()] and count>=Store.MAX_PLEDGES_PER_BOUNTY then return false,'pledge cache full' end
 end
 if kind=='S' then
  local bounty=data.bounties[id]
  if type(bounty)~='table' or type(bounty.poster)~='string' then return false,'invalid stored bounty' end
  local claims=data.claims[id]
  local claimed=type(claims)=='table' and claims[packet.sender:lower()]~=nil
  if (packet.state=='confirmed' or packet.state=='paid') and bounty.poster:lower()~=packet.sender:lower() then return false,'only original poster can set this state' end
  if packet.state=='received' and not claimed then return false,'only recorded claimer can mark received' end
  if packet.state=='disputed' and bounty.poster:lower()~=packet.sender:lower() and not claimed then return false,'sender is not a bounty participant' end
 end
 if kind=='C' or kind=='S' then
  local map=kind=='C' and data.claims or data.settlements
  if map[id]~=nil and type(map[id])~='table' then return false,'invalid bounty participant cache' end
 end
 local key=recordKey(packet);local old=data.receipts[key]
 local revision=kind=='W' and packet.delta or kind=='G' and packet.sum or packet.rev or 1
 local current=storedRow(data,packet)
 local currentRevision=storedRevision(packet,current)
 if current then
  if not integer(currentRevision,0,1000000000) then return false,'invalid stored revision' end
  if kind=='B' and (type(current.poster)~='string' or current.poster:lower()~=packet.sender:lower()) then
   return false,'original poster mismatch'
  end
  if revision<=currentRevision then return false,revision==currentRevision and 'duplicate' or 'stale revision' end
 end
 if old then
  if kind=='B' and old.sender~=packet.sender:lower() then return false,'original poster mismatch' end
  if old.sender==packet.sender:lower() and revision<=old.revision then return false,revision==old.revision and 'duplicate' or 'stale revision' end
 end
 local copy={};for field,value in pairs(packet) do if field~='sender' then copy[field]=value end end
 if kind=='B' then
  local bounty=data.bounties[packet.id]
  if bounty and (type(bounty)~='table' or type(bounty.poster)~='string') then return false,'invalid stored bounty' end
  if bounty and bounty.poster:lower()~=packet.sender:lower() then return false,'original poster mismatch' end
  copy.poster=packet.sender
  data.bounties[packet.id]=copy
 elseif kind=='P' then data.pledges[id][packet.sender:lower()]=copy
 elseif kind=='C' then data.claims[id]=data.claims[id] or {};data.claims[id][packet.sender:lower()]=copy
 elseif kind=='S' then data.settlements[id]=data.settlements[id] or {};data.settlements[id][packet.sender:lower()]=copy
 elseif kind=='W' then
  copy.seenAt=now;copy.reporter=packet.sender
  data.weekly[packet.player:lower()..'/'..packet.scoreWeek..'/'..packet.sender:lower()]=copy
 elseif kind=='G' then
  copy.seenAt=now;copy.reporter=packet.sender
  data.guildWeekly[packet.guild:lower()..'/'..packet.scoreWeek..'/'..packet.sender:lower()]=copy
 end
 data.receipts[key]={sender=packet.sender:lower(),revision=revision,seenAt=now}
 prune(data,scope,now)
 return true
end
function Store.Purge(scopeKey)
 if type(scopeKey)~='string' then return false,'invalid faction scope' end
 local realm,faction=scopeKey:match('^([%w%-]+):(%a+)$')
 if not realm or (faction~='Alliance' and faction~='Horde') then return false,'invalid faction scope' end
 local spaces=root();if not spaces then return false,'Faction storage migration is not ready.' end
 spaces[scopeKey]=nil
 return true
end
function Store.Diagnostics()
 local data,scope=Store.Open();if not data then return nil,scope end
 local function count(rows)local n=0;for _ in pairs(rows) do n=n+1 end;return n end
 return {scope=scope.key,bounties=count(data.bounties),weekly=count(data.weekly),guildWeekly=count(data.guildWeekly),receipts=count(data.receipts)}
end
