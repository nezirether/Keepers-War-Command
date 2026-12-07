-- Guild-scoped, observed World PvP rivalry totals. Enemy guild attribution is
-- captured at the encounter when a matching hostile unit exposes it; unknown
-- affiliations remain in a separate bucket and are never backfilled.
local K=KWC
local R={};K.Rivalries=R
local WEEK_ANCHOR=1767571200 -- Monday 2026-01-05 00:00:00 UTC
local WEEK_SECONDS=7*86400
local MAX_RIVALS,MAX_ZONES,MAX_MEMBERS,MAX_HUNTERS,MAX_WEEKS=100,100,250,200,104
local MAX_RECEIPTS,RECEIPT_TTL=4096,30*86400

local function integer(value,min,max)
 return type(value)=='number' and value==value and value%1==0 and value>=min and value<=max
end
local function readable(value,max)
 if issecretvalue and issecretvalue(value) then return nil end
 if type(value)~='string' or #value<1 or #value>max or value:find('[%c;|]') then return nil end
 return value
end
local function lower(value) return value and string.lower(value) end
local function scope()
 if K.Schema and K.Schema.readOnly then return nil,'Saved data is in read-only safe mode.' end
 if type(K.GuildScope)~='function' then return nil,'Guild identity is unavailable.' end
 local ok,value=pcall(K.GuildScope)
 if not ok or (issecretvalue and issecretvalue(value)) or (type(value)~='string' and type(value)~='number') then
  return nil,'Guild identity is unavailable.'
 end
 if KWCDB and KWCDB.guildPartitionBound~=nil and tostring(KWCDB.guildPartitionBound)~=tostring(value) then
  return nil,'Guild data is not bound to the current guild.'
 end
 return tostring(value)
end
local function slice()
 return {kills=0,deaths=0,firstSeen=nil,lastSeen=nil,zones={},members={},hunters={}}
end
local function empty()
 return {rivals={},unknown={lifetime=slice(),weeks={}},receipts={},receiptOrder={},priorities={}}
end
local function root(create)
 local guild,reason=scope();if not guild then return nil,reason end
 if type(KWCDB)~='table' then return nil,'Saved data is unavailable.' end
 local data=KWCDB.guildRivalries
 if data==nil then
  if not create then return nil,'No rivalry encounters have been recorded.' end
  data=empty();KWCDB.guildRivalries=data
 elseif type(data)~='table' then return nil,'Guild rivalry data is invalid.' end
 for _,field in ipairs({'rivals','receipts','receiptOrder','priorities'}) do
  if data[field]==nil and create then data[field]={} end
  if type(data[field])~='table' then return nil,'Guild rivalry data is invalid.' end
 end
 if data.unknown==nil and create then data.unknown={lifetime=slice(),weeks={}} end
 if type(data.unknown)~='table' then return nil,'Guild rivalry data is invalid.' end
 if data.unknown.lifetime==nil and create then data.unknown.lifetime=slice() end
 if data.unknown.weeks==nil and create then data.unknown.weeks={} end
 if type(data.unknown.lifetime)~='table' or type(data.unknown.weeks)~='table' then return nil,'Guild rivalry data is invalid.' end
 return data,guild
end
local function currentWeek(at)
 return math.floor((at-WEEK_ANCHOR)/WEEK_SECONDS)
end
local function priorityValue(data,key)
 local row=data.priorities[key]
 return type(row)=='table' and row.enabled==true
end
local function applyPriority(data,key,enabled,at,author,now)
 if type(key)~='string' or not data.rivals[key] then return false,'Rival guild has no observed encounters.' end
 if type(enabled)~='boolean' or not integer(at,now-300,now+30) or not readable(author,48) then return false,'Invalid priority update.' end
 local old=data.priorities[key]
 if old~=nil and type(old)~='table' then return false,'Stored priority data is invalid.' end
 if old and (not integer(old.at,0,4102444800) or type(old.author)~='string' or type(old.enabled)~='boolean') then
  return false,'Stored priority data is invalid.'
 end
 if old and (at<old.at or (at==old.at and string.lower(author)<=string.lower(old.author))) then return true end
 data.priorities[key]={enabled=enabled,at=at,author=author}
 return true
end
local function sameUnitName(name,unit)
 if type(name)~='string' or not unit then return false end
 local wanted=string.lower(name)
 local unitName,realm
 if UnitFullName then local ok,a,b=pcall(UnitFullName,unit);if ok then unitName,realm=a,b end end
 if not unitName and UnitName then local ok,a,b=pcall(UnitName,unit);if ok then unitName,realm=a,b end end
 unitName=readable(unitName,48);realm=readable(realm,48)
 if not unitName then return false end
 local full=unitName
 if realm and realm~='' and not full:find('-',1,true) then full=full..'-'..realm end
 full=string.lower(full)
 if full==wanted then return true end
 return not wanted:find('-',1,true) and string.lower(unitName)==wanted
end
-- Returns current public unit metadata only when a hostile player matches the
-- exact name observed by the encounter handler.
function R.ObservedUnit(name)
 name=readable(name,48);if not name then return nil end
 if not UnitExists or not UnitIsPlayer or not UnitIsEnemy then return nil end
 for _,unit in ipairs({'target','mouseover','focus'}) do
  local exists,player,enemy=true,true,true
  if UnitExists then local ok,value=pcall(UnitExists,unit);exists=ok and value==true end
  if exists and UnitIsPlayer then local ok,value=pcall(UnitIsPlayer,unit);player=ok and value==true end
  if exists and UnitIsEnemy then local ok,value=pcall(UnitIsEnemy,'player',unit);enemy=ok and value==true end
  if exists and player and enemy and sameUnitName(name,unit) then
   local guild
   if GetGuildInfo then local ok,value=pcall(GetGuildInfo,unit);if ok then guild=readable(value,48) end end
   return {guild=guild,unit=unit}
  end
 end
end
local function validEvent(kind,enemy,guild,zone,count,at,eventID,actor,now)
 if kind~='K' and kind~='D' then return false,'invalid encounter kind' end
 if enemy~=nil and not readable(enemy,48) then return false,'invalid enemy name' end
 if guild~=nil and not readable(guild,48) then return false,'invalid enemy guild' end
 if zone~=nil and not readable(zone,65) then return false,'invalid zone' end
 if not integer(count,1,10) then return false,'invalid encounter count' end
 if not integer(at,now-300,now+30) then return false,'encounter timestamp is outside the live window' end
 if type(eventID)~='string' or #eventID>96 or not eventID:match('^[%w:%.%-]+$') then return false,'invalid event identity' end
 if actor~=nil and not readable(actor,48) then return false,'invalid guild hunter name' end
 if guild and count~=1 then return false,'batched encounters cannot be assigned to one guild' end
 return true
end
local function bucket(data,guild,create)
 if not guild then return data.unknown end
 local key=string.lower(guild)
 local row=data.rivals[key]
 if row then
  if type(row)~='table' or type(row.lifetime)~='table' or type(row.weeks)~='table' then return nil end
  return row
 end
 if not create then return nil end
 local count=0;for _ in pairs(data.rivals) do count=count+1 end
 if count>=MAX_RIVALS then return nil end
 row={key=key,name=guild,lifetime=slice(),weeks={}}
 data.rivals[key]=row
 return row
end
local function mapCount(map)
 local count=0;for _ in pairs(map) do count=count+1 end;return count
end
local function increment(entry,kind,count,at,zone,enemy,actor)
 if type(entry.kills)~='number' or type(entry.deaths)~='number' or
    (entry.firstSeen~=nil and not integer(entry.firstSeen,0,4102444800)) or
    (entry.lastSeen~=nil and not integer(entry.lastSeen,0,4102444800)) or
    type(entry.zones)~='table' or type(entry.members)~='table' or type(entry.hunters)~='table' then
  return false,'invalid stored rivalry aggregate'
 end
 for _,row in pairs(entry.zones) do
  if type(row)~='table' or type(row.zone)~='string' or not integer(row.count,0,1000000000) then
   return false,'invalid stored rivalry zones'
  end
 end
 for _,row in pairs(entry.members) do
  if type(row)~='table' or type(row.name)~='string' or not integer(row.kills,0,1000000000)
   or not integer(row.deaths,0,1000000000) or not integer(row.lastSeen,0,4102444800) then
   return false,'invalid stored rivalry members'
  end
 end
 for _,row in pairs(entry.hunters) do
  if type(row)~='table' or type(row.name)~='string' or not integer(row.kills,0,1000000000) then
   return false,'invalid stored rivalry hunters'
  end
 end
 local field=kind=='K' and 'kills' or 'deaths'
 entry[field]=entry[field]+count
 entry.firstSeen=entry.firstSeen and math.min(entry.firstSeen,at) or at
 entry.lastSeen=entry.lastSeen and math.max(entry.lastSeen,at) or at
 if zone then
  local key=string.lower(zone);local row=entry.zones[key]
  if row then row.count=row.count+count
  elseif mapCount(entry.zones)<MAX_ZONES then entry.zones[key]={zone=zone,count=count} end
 end
 if enemy then
  local key=string.lower(enemy);local row=entry.members[key]
  if not row and mapCount(entry.members)<MAX_MEMBERS then
   row={name=enemy,kills=0,deaths=0,lastSeen=at};entry.members[key]=row
  end
  if row then
   row[field]=row[field]+count;row.lastSeen=math.max(row.lastSeen or 0,at)
  end
 end
 if kind=='K' and actor then
  local key=string.lower(actor);local row=entry.hunters[key]
  if not row and mapCount(entry.hunters)<MAX_HUNTERS then row={name=actor,kills=0};entry.hunters[key]=row end
  if row then row.kills=row.kills+count end
 end
 return true
end
local function prune(data,now)
 local order=data.receiptOrder
 while #order>0 do
  local id=order[1];local at=data.receipts[id]
  if type(at)=='number' and now-at<=RECEIPT_TTL then break end
  table.remove(order,1);data.receipts[id]=nil
 end
 while #order>MAX_RECEIPTS do data.receipts[table.remove(order,1)]=nil end
end
local function pruneWeeks(weeks)
 local count=mapCount(weeks)
 if count<=MAX_WEEKS then return end
 local keys={}
 for week in pairs(weeks) do
  local number=tonumber(week)
  if integer(number,0,10000) then keys[#keys+1]=number end
 end
 table.sort(keys)
 while #keys>MAX_WEEKS do
  local week=table.remove(keys,1);weeks[tostring(week)]=nil;weeks[week]=nil
 end
end
local function observe(kind,enemy,guild,zone,count,at,eventID,actor,now)
 now=now or time()
 local valid,reason=validEvent(kind,enemy,guild,zone,count,at,eventID,actor,now)
 if not valid then return false,reason end
 local data;data,reason=root(true);if not data then return false,reason end
 prune(data,now)
 if data.receipts[eventID] then return false,'duplicate encounter' end
 local row=bucket(data,guild,true)
 if not row then return false,'rivalry cache full or invalid' end
 local week=currentWeek(at)
 local lifetime=row.lifetime or row
 local weekly=row.weeks and (row.weeks[tostring(week)] or row.weeks[week])
 if row.weeks and not weekly then weekly=slice();row.weeks[tostring(week)]=weekly;pruneWeeks(row.weeks) end
 local ok,why=increment(lifetime,kind,count,at,zone,enemy,actor);if not ok then return false,why end
 if row.weeks then
  ok,why=increment(weekly,kind,count,at,zone,enemy,actor);if not ok then return false,why end
 end
 data.receipts[eventID]=now;data.receiptOrder[#data.receiptOrder+1]=eventID
 prune(data,now)
 return true
end
local function cleanActor(sender)
 if K.CharacterDisplayName then
  local ok,value=pcall(K.CharacterDisplayName,sender)
  if ok then return readable(value,48) end
 end
 return readable(sender,48)
end
function R.Record(kind,enemy,zone,count)
 local policy=K.InstanceAlerts
 if not policy or not policy.Allowed or not policy.Allowed() then return false,'World PvP is not confirmed.' end
 local guildScope=scope();if not guildScope then return false,'Guild identity is unavailable.' end
 count=count or 1
 if not integer(count,1,10) then return false,'Invalid encounter count.' end
 local member=count==1 and readable(enemy,48) or nil
 local observedZone=readable(zone,65) or 'Unknown zone'
 local observation=member and R.ObservedUnit(member)
 local enemyGuild=count==1 and observation and observation.guild or nil
 local at=time()
 local payload=table.concat({kind,enemyGuild or '?',member or '-',observedZone,tostring(count),tostring(at)},';')
 local sent,eventID=K.EventEvidence.Send('RIVALRY',payload,false)
 if not sent or not eventID then return false,'Guild event delivery is unavailable.' end
 return observe(kind,member,enemyGuild,observedZone,count,at,eventID,
  cleanActor(K.LocalGuildMember and K.LocalGuildMember() or (UnitName and UnitName('player'))),time())
end
local function applyView(slice,view)
 if view=='week' then return slice and (slice.weeks[tostring(currentWeek(time()))] or slice.weeks[currentWeek(time())]) end
 return slice and slice.lifetime
end
local function kd(kills,deaths)
 if deaths==0 then return nil end
 return kills/deaths
end
function R.Status()
 local data,reason=root(false)
 if not data then
  if reason=='No rivalry encounters have been recorded.' then
   local _,scopeReason=scope()
   if scopeReason then return {available=false,reason=scopeReason} end
   return {available=true}
  end
  return {available=false,reason=reason}
 end
 return {available=true}
end
function R.List(view,query)
 if view~='lifetime' and view~='week' then return {} end
 local data=root(false);if not data then return {} end
 local needle=type(query)=='string' and string.lower(query) or ''
 local out={}
 for key,row in pairs(data.rivals) do
  local stats=applyView(row,view)
  if stats and (needle=='' or string.lower(row.name):find(needle,1,true)) then
   out[#out+1]={key=key,name=row.name,kills=stats.kills or 0,deaths=stats.deaths or 0,
    kd=kd(stats.kills or 0,stats.deaths or 0),members=mapCount(stats.members or {}),
    lastSeen=stats.lastSeen,priority=priorityValue(data,key)}
  end
 end
 table.sort(out,function(a,b) if a.kills~=b.kills then return a.kills>b.kills end;return string.lower(a.name)<string.lower(b.name) end)
 return out
end
local function sortedMap(map,keyName,valueName,limit)
 local out={}
 for _,row in pairs(map or {}) do
  if type(row)=='table' then
   local copy={};for key,value in pairs(row) do copy[key]=value end
   if copy[keyName]~=nil then out[#out+1]=copy end
  end
 end
 table.sort(out,function(a,b)
  local av,bv=a[valueName] or 0,b[valueName] or 0
  if av~=bv then return av>bv end
  return string.lower(tostring(a[keyName]))<string.lower(tostring(b[keyName]))
 end)
 while limit and #out>limit do table.remove(out) end
 return out
end
function R.Dossier(key,view)
 if type(key)~='string' or (view~='lifetime' and view~='week') then return nil end
 local data=root(false);if not data then return nil end
 local row=data.rivals[string.lower(key)];if not row then return nil end
 local stats=applyView(row,view);if not stats then stats=slice() end
 local members=sortedMap(stats.members,'name','kills',MAX_MEMBERS)
 local zones=sortedMap(stats.zones,'zone','count',MAX_ZONES)
 local hunters=sortedMap(stats.hunters,'name','kills',20)
 local out={key=row.key,name=row.name,kills=stats.kills or 0,deaths=stats.deaths or 0,
  kd=kd(stats.kills or 0,stats.deaths or 0),firstSeen=stats.firstSeen,lastSeen=stats.lastSeen,
  priority=priorityValue(data,row.key),members=members,zones=zones,hunters=hunters,
  unattributed={kills=0,deaths=0}}
 return out
end
-- Read-only standings from the KWC rivalry events already received by this
-- guild. Only members who still resolve through the live roster are listed;
-- these are observed kill reports, not a complete or authoritative PvP score.
function R.MemberStandings(view,query,limit)
 if view~='lifetime' and view~='week' then return {} end
 local data=root(false);if not data then return {} end
 local needle=''
 if query~=nil then
  needle=readable(query,64)
  if not needle then return {} end
  needle=string.lower(needle)
 end
 if limit==nil then limit=1200 end
 if not integer(limit,1,1200) then return {} end
 local rowsByMember={}
 local resolvedMembers={}
 local function currentMember(raw)
  local name=readable(raw,48);if not name then return end
  local rawKey=string.lower(name)
  local cached=resolvedMembers[rawKey]
  if cached then return cached.id,cached.name end
  if cached==false then return end
  if K.Identity and K.Identity.Current then
   local ok,current=pcall(K.Identity.Current,name)
   if not ok or type(current)~='string' then resolvedMembers[rawKey]=false;return end
   name=readable(current,48);if not name then resolvedMembers[rawKey]=false;return end
  end
  if not K.CurrentGuildMember then resolvedMembers[rawKey]=false;return end
  local ok,id=pcall(K.CurrentGuildMember,name)
  if not ok or type(id)~='string' or id=='' then resolvedMembers[rawKey]=false;return end
  local display=id
  if K.CharacterDisplayName then
   local shownOK,shown=pcall(K.CharacterDisplayName,id)
   if shownOK and readable(shown,48) then display=shown end
  end
  resolvedMembers[rawKey]={id=string.lower(id),name=display}
  return string.lower(id),display
 end
 for rivalKey,rival in pairs(data.rivals) do
  local validKey=readable(rivalKey,48)
  if validKey then validKey=string.lower(validKey) end
  if validKey and type(rival)=='table' then
   local ok,stats=pcall(applyView,rival,view)
   if ok and type(stats)=='table' and type(stats.hunters)=='table' then
    local rivalName=readable(rival.name,48)
    if rivalName then
     local hunterCount=0
     for _,hunter in pairs(stats.hunters) do
       hunterCount=hunterCount+1
       if hunterCount>MAX_HUNTERS then break end
      if type(hunter)=='table' and integer(hunter.kills,0,1000000000) then
       local id,display=currentMember(hunter.name)
       if id then
        local nameMatches=needle=='' or string.lower(display):find(needle,1,true)~=nil
        local rivalMatches=needle=='' or string.lower(rivalName):find(needle,1,true)~=nil
        if nameMatches or rivalMatches then
         local row=rowsByMember[id]
         if not row then row={name=display,kills=0,rivalsByKey={}};rowsByMember[id]=row end
         if row.kills>1000000000-hunter.kills then row.invalid=true
         else row.kills=row.kills+hunter.kills end
         if nameMatches or rivalMatches then
          local rivalEntry=row.rivalsByKey[validKey]
          if not rivalEntry then
           rivalEntry={key=validKey,name=rivalName,kills=0,
            lastSeen=integer(stats.lastSeen,0,4102444800) and stats.lastSeen or nil};row.rivalsByKey[validKey]=rivalEntry
          end
          if rivalEntry.kills>1000000000-hunter.kills then row.invalid=true
          else rivalEntry.kills=rivalEntry.kills+hunter.kills end
          if integer(stats.lastSeen,0,4102444800) and stats.lastSeen>(rivalEntry.lastSeen or 0) then rivalEntry.lastSeen=stats.lastSeen end
         end
        end
       end
      end
     end
    end
   end
  end
 end
 local out={}
 for _,row in pairs(rowsByMember) do
  if not row.invalid then
   row.rivals={}
   for _,rival in pairs(row.rivalsByKey) do row.rivals[#row.rivals+1]=rival end
   row.rivalsByKey=nil
   row.rivalGuilds=#row.rivals
   table.sort(row.rivals,function(a,b)
    if a.kills~=b.kills then return a.kills>b.kills end
    return string.lower(a.name)<string.lower(b.name)
   end)
   out[#out+1]=row
  end
 end
 table.sort(out,function(a,b)
  if a.kills~=b.kills then return a.kills>b.kills end
  return string.lower(a.name)<string.lower(b.name)
 end)
 while #out>limit do table.remove(out) end
 return out
end
function R.UnknownTotals(view)
 if view~='lifetime' and view~='week' then return {kills=0,deaths=0} end
 local data=root(false);if not data then return {kills=0,deaths=0} end
 local stats=applyView(data.unknown,view) or slice()
 return {kills=stats.kills or 0,deaths=stats.deaths or 0}
end
function R.SetPriority(key,enabled)
 if not readable(key,48) or type(enabled)~='boolean' then
  return false,'Invalid rivalry priority.'
 end
 if not K.IsSenderOfficer or not K.LocalGuildMember or not K.IsSenderOfficer(K.LocalGuildMember()) then
  return false,'Only a verified guild officer can set rival priorities.'
 end
 local data,reason=root(true);if not data then return false,reason end
 local normalized=string.lower(key)
 local rivalry=data.rivals[normalized]
 if not rivalry then return false,'Rival guild has no observed encounters.' end
 local actor=cleanActor(K.LocalGuildMember and K.LocalGuildMember() or (UnitName and UnitName('player')))
 if not actor then return false,'Local guild identity is unavailable.' end
 local at=time()
 local sent=K.EventEvidence and K.EventEvidence.Send and K.EventEvidence.Send('RIVALPRIORITY',
  table.concat({scope(),normalized,enabled and '1' or '0',tostring(at)},';'),false)
 if not sent then return false,'Priority update could not be queued.' end
 return applyPriority(data,normalized,enabled,at,actor,at)
end
function R.ProximityAvailable() return false,'Opt-in proximity alerts require a verified hostile-unit proximity source.' end

-- The explicit, modern event envelope binds each report to its guild roster
-- GUID and persistent event ID. Old clients ignore this additive kind.
if K.EventEvidence then
 K.EventEvidence.On('RIVALPRIORITY',function(prefix,msg,channel,sender)
  if prefix~='KWC3' or channel~='GUILD' or not K.IsMember(sender)
   or not K.IsSenderOfficer or not K.IsSenderOfficer(sender) then return end
  local guildID,key,enabled,at=msg:match('^2;RIVALPRIORITY;(%d+);([^;|]+);([01]);(%d+)$')
  if not guildID or guildID~=scope() or not key or not at then return end
  local data=root(true);if not data then return end
  applyPriority(data,key,enabled=='1',tonumber(at),cleanActor(sender),time())
 end)
 K.EventEvidence.On('RIVALRY',function(prefix,msg,channel,sender,eventID)
  if prefix~='KWC3' or channel~='GUILD' or not K.IsMember(sender) then return end
  local kind,guild,enemy,zone,count,at=msg:match('^2;RIVALRY;([KD]);([^;]+);([^;]+);([^;]+);(%d+);(%d+)$')
  if not kind or not at then return end
  if guild=='?' then guild=nil else guild=readable(guild,48) end
  if enemy=='-' then enemy=nil else enemy=readable(enemy,48) end
  zone=readable(zone,65);count=tonumber(count);at=tonumber(at)
  if not zone or not count or not at then return end
  observe(kind,enemy,guild,zone,count,at,eventID,cleanActor(sender),time())
 end)
end
