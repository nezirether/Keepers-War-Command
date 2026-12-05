-- FWB1 wire validation only. This module never sends chat or persists data.
-- Sender identity comes from CHAT_MSG_ADDON and is never encoded in the payload.
local K=KWC
local F=K.FactionBoard or {}
K.FactionBoard=F
local P={}
F.Protocol=P

P.PREFIX='KWCF1'
P.VERSION=1
P.MAX_BYTES=255
P.MAX_BOUNTY_AGE=7*86400
P.WEEK_SECONDS=7*86400
P.WEEK_ANCHOR=1767571200 -- 2026-01-05 00:00:00 UTC (Monday)
P.REPLAY_SECONDS=7*86400
P.REPLAY_LIMIT=512

local function integer(v,min,max)
 return type(v)=='number' and v==v and v%1==0 and v>=min and v<=max
end

local function text(v,max)
 if type(v)~='string' or #v<1 or #v>max then return false end
 for i=1,#v do
  local b=string.byte(v,i)
  if b<32 or b>126 or b==59 or b==124 then return false end
 end
 return true
end

local function token(v,max,pattern)
 return text(v,max) and string.match(v,pattern)~=nil
end

function P.WeekNumber(timestamp)
 if not integer(timestamp,P.WEEK_ANCHOR,4102444800) then return nil end
 return math.floor((timestamp-P.WEEK_ANCHOR)/P.WEEK_SECONDS)
end

local schemas={
 H={
  {name='digest',kind='token',max=24,pattern='^[%w_%-]+$'},
  {name='bountyCount',kind='number',min=0,max=200},
  {name='weeklyCount',kind='number',min=0,max=500},
 },
 B={
  {name='id',kind='token',max=48,pattern='^[%w_%.:%-]+$'},
  {name='rev',kind='number',min=1,max=1000000000},
  {name='target',kind='text',max=48},
  {name='targetRealm',kind='text',max=32},
  {name='race',kind='token',max=16,pattern='^[%a]+$'},
  {name='class',kind='token',max=16,pattern='^[%a]+$'},
  {name='level',kind='number',min=1,max=100},
  {name='reward',kind='text',max=24},
  {name='expiresAt',kind='number',min=P.WEEK_ANCHOR,max=4102444800},
 },
 P={
  {name='bountyId',kind='token',max=48,pattern='^[%w_%.:%-]+$'},
  {name='rev',kind='number',min=1,max=1000000000},
  {name='amount',kind='number',min=0,max=1000000},
 },
 C={
  {name='bountyId',kind='token',max=48,pattern='^[%w_%.:%-]+$'},
  {name='rev',kind='number',min=1,max=1000000000},
 },
 S={
  {name='bountyId',kind='token',max=48,pattern='^[%w_%.:%-]+$'},
  {name='rev',kind='number',min=1,max=1000000000},
  {name='state',kind='enum',values={confirmed=true,paid=true,received=true,disputed=true}},
 },
 W={
  {name='player',kind='text',max=48},
  {name='scoreWeek',kind='number',min=0,max=10000},
  {name='baselineAt',kind='number',min=P.WEEK_ANCHOR,max=4102444800},
  {name='delta',kind='number',min=0,max=3000},
 },
 G={
  {name='guild',kind='text',max=32},
  {name='scoreWeek',kind='number',min=0,max=10000},
  {name='sum',kind='number',min=0,max=1500000},
  {name='reporters',kind='number',min=1,max=500},
 },
}
P.Types=schemas

local function validValue(spec,value)
 if spec.kind=='number' then return integer(value,spec.min,spec.max) end
 if spec.kind=='enum' then return type(value)=='string' and spec.values[value]==true end
 if spec.kind=='token' then return token(value,spec.max,spec.pattern) end
 return text(value,spec.max)
end

local function validScope(realm,faction,week,now)
 if not text(realm,32) then return false,'invalid realm' end
 if faction~='Alliance' and faction~='Horde' then return false,'invalid faction' end
 if not integer(week,0,10000) then return false,'invalid scope week' end
 if not integer(now,P.WEEK_ANCHOR,4102444800) then return false,'invalid current time' end
 if week~=P.WeekNumber(now) then return false,'stale scope week' end
 return true
end

local function validateEnvelope(packet,now)
 if type(packet)~='table' then return false,'packet must be a table' end
 local schema=schemas[packet.type]
 if not schema then return false,'unknown packet type' end
 local ok,reason=validScope(packet.realm,packet.faction,packet.week,now)
 if not ok then return false,reason end
 local allowed={type=true,realm=true,faction=true,week=true}
 for _,spec in ipairs(schema) do
  allowed[spec.name]=true
  if not validValue(spec,packet[spec.name]) then return false,'invalid '..spec.name end
 end
 for key in pairs(packet) do
  if type(key)~='string' or not allowed[key] then
   if key=='sender' then return false,'sender is transport supplied' end
   return false,'unexpected packet field'
  end
 end
 if packet.type=='B' and (packet.expiresAt<=now or packet.expiresAt-now>P.MAX_BOUNTY_AGE) then
  return false,'expired or overlong bounty'
 end
 if packet.type=='W' and (packet.scoreWeek>packet.week or packet.scoreWeek<packet.week-1) then
  return false,'stale weekly score'
 end
 if packet.type=='G' and (packet.scoreWeek>packet.week or packet.scoreWeek<packet.week-1) then
  return false,'stale guild score'
 end
 return true,schema
end

function P.Encode(packet,now)
 local ok,schema=validateEnvelope(packet,now)
 if not ok then return nil,schema end
 local header=table.concat({tostring(P.VERSION),packet.realm,packet.faction,tostring(packet.week),packet.type},'|')
 local fields={}
 for _,spec in ipairs(schema) do fields[#fields+1]=tostring(packet[spec.name]) end
 local wire=header..';'..table.concat(fields,';')
 if #wire>P.MAX_BYTES then return nil,'packet exceeds 255 bytes' end
 return wire
end

local function split(wire,separator)
 local result,start={},1
 while true do
  local at=string.find(wire,separator,start,true)
  if not at then result[#result+1]=string.sub(wire,start);break end
  result[#result+1]=string.sub(wire,start,at-1)
  start=at+1
 end
 return result
end

local function parseInteger(value,min,max)
 if type(value)~='string' or not string.match(value,'^%d+$') or #value>10 then return nil end
 local number=tonumber(value)
 if not integer(number,min,max) or tostring(number)~=value then return nil end
 return number
end

local function validSender(sender)
 return text(sender,64) and string.match(sender,"^[%w _'%-]+$")~=nil
end

local function decodeUnsafe(wire,scope,sender,now)
 if type(wire)~='string' or #wire<1 or #wire>P.MAX_BYTES then return nil,'invalid packet size' end
 if not validSender(sender) then return nil,'invalid transport sender' end
 for i=1,#wire do
  local b=string.byte(wire,i)
  if b<32 or b>126 then return nil,'packet is not printable ASCII' end
 end
 local separator=string.find(wire,';',1,true)
 if not separator then return nil,'missing packet body' end
 local header=split(string.sub(wire,1,separator-1),'|')
 local parts=split(string.sub(wire,separator+1),';')
 if #header~=5 or header[1]~=tostring(P.VERSION) then return nil,'invalid packet header' end
 local schema=schemas[header[5]]
 if not schema or #parts~=#schema then return nil,'unknown type or field count' end
 local week=parseInteger(header[4],0,10000)
 if not week then return nil,'invalid scope week' end
 if type(scope)~='table' then return nil,'expected scope required' end
 if scope.ownSender~=nil and not validSender(scope.ownSender) then return nil,'invalid local sender' end
 local ok,reason=validScope(header[2],header[3],week,now)
 if not ok then return nil,reason end
 local scopeOk,scopeReason=validScope(scope.realm,scope.faction,scope.week,now)
 if not scopeOk then return nil,'invalid expected scope: '..scopeReason end
 if header[2]~=scope.realm or header[3]~=scope.faction or week~=scope.week then
  return nil,'scope mismatch'
 end
 if scope.ownSender and validSender(scope.ownSender)
  and string.lower(scope.ownSender)==string.lower(sender) then return nil,'own echo' end
 local packet={realm=header[2],faction=header[3],week=week,type=header[5],sender=sender}
 for index,spec in ipairs(schema) do
  local raw=parts[index]
  local value=raw
  if spec.kind=='number' then value=parseInteger(raw,spec.min,spec.max) end
  if spec.kind=='enum' and spec.values[raw] then value=raw end
  if not validValue(spec,value) then return nil,'invalid '..spec.name end
  packet[spec.name]=value
 end
 local valid,why=validateEnvelope((function()
  local clean={type=packet.type,realm=packet.realm,faction=packet.faction,week=packet.week}
  for _,spec in ipairs(schema) do clean[spec.name]=packet[spec.name] end
  return clean
 end)(),now)
 if not valid then return nil,why end
 if packet.type=='W' and (packet.scoreWeek>week or packet.scoreWeek<week-1) then
  return nil,'stale weekly score'
 end
 if packet.type=='G' and (packet.scoreWeek>week or packet.scoreWeek<week-1) then
  return nil,'stale guild score'
 end
 return packet
end

function P.Decode(wire,scope,sender,now)
 local ok,packet,reason=pcall(decodeUnsafe,wire,scope,sender,now)
 if not ok then return nil,'malformed packet' end
 return packet,reason
end

local function identity(packet)
 local kind=packet.type
 if kind=='B' then return packet.id,packet.rev,true end
 if kind=='P' then return packet.bountyId..'/'..string.lower(packet.sender),packet.rev,false end
 if kind=='C' then return packet.bountyId..'/'..string.lower(packet.sender),packet.rev,false end
 if kind=='S' then return packet.bountyId..'/'..string.lower(packet.sender),packet.rev,false end
 if kind=='W' then return packet.player..'/'..packet.scoreWeek,packet.delta,false end
 if kind=='G' then return packet.guild..'/'..packet.scoreWeek,packet.sum,false end
 return packet.digest,1,false
end

function P.NewReplayCache(limit,ttl)
 limit=limit or P.REPLAY_LIMIT;ttl=ttl or P.REPLAY_SECONDS
 if not integer(limit,1,4096) or not integer(ttl,1,P.REPLAY_SECONDS) then return nil,'invalid replay cache bounds' end
 local records,order={},{}
 local cache={}
 local function prune(now)
  for key,entry in pairs(records) do
   if now-entry.seenAt>ttl then records[key]=nil end
  end
  while #order>0 and records[order[1]]==nil do table.remove(order,1) end
  while #order>limit do
   records[table.remove(order,1)]=nil
  end
 end
 function cache.Observe(packet,now)
  if type(packet)~='table' or not validSender(packet.sender) or not integer(now,P.WEEK_ANCHOR,4102444800) then
   return false,'invalid replay input'
  end
  if packet.type=='B' and (not integer(packet.expiresAt,now+1,4102444800)
   or packet.expiresAt-now>P.MAX_BOUNTY_AGE) then return false,'expired bounty' end
  local id,revision,bindSender=identity(packet)
  if not text(id,100) or not integer(revision,0,1000000000) then return false,'invalid replay identity' end
  prune(now)
  local key=packet.type..'/'..id
  local old=records[key]
  local senderKey=string.lower(packet.sender)
  if old then
   if bindSender and old.sender~=senderKey then return false,'original sender mismatch' end
   if old.sender==senderKey and revision<=old.revision then
    if revision==old.revision then return false,'duplicate' end
    return false,'stale revision'
   end
   if not bindSender and old.sender~=senderKey then key=key..'/'..senderKey;old=records[key] end
  end
  if records[key]==nil then
   if #order>=limit then records[table.remove(order,1)]=nil end
   order[#order+1]=key
  end
  records[key]={sender=senderKey,revision=revision,seenAt=now}
  prune(now)
  return true
 end
 function cache.Size()
  local count=0;for _ in pairs(records) do count=count+1 end;return count
 end
 return cache
end
