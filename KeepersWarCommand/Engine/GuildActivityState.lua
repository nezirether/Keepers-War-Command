-- Local read state for the active guild's retained World PvP activity feed.
-- Read cursors are per-character and never enter guild sync or guild partitions.
local K=KWC
local A={};K.GuildActivityState=A
local MAX_EVENTS=150
local MAX_CHARACTERS,MAX_GUILDS=24,32
local function whole(value,min,max)
 return type(value)=='number' and value==value and value%1==0 and value>=min and value<=max
end

local function secret(value)
 if not issecretvalue then return false end
 local ok,result=pcall(issecretvalue,value)
 return not ok or result==true
end
local function clean(value,max)
 if secret(value) or type(value)~='string' or value=='' then return nil end
 return value:gsub('[%c]',' '):sub(1,max)
end
local function scope()
 if K.Schema and K.Schema.readOnly then return nil,'Saved data is in read-only safe mode.' end
 if type(K.GuildScope)~='function' or type(KWCDB)~='table' then return nil,'Guild scope is unavailable.' end
 local ok,guild=pcall(K.GuildScope)
 if not ok or secret(guild) or (type(guild)~='string' and type(guild)~='number') then
  return nil,'Guild scope is unavailable.'
 end
 guild=tostring(guild)
 if KWCDB.guildPartitionBound==nil or tostring(KWCDB.guildPartitionBound)~=guild then
  return nil,'Guild activity is not bound to the current guild.'
 end
 return guild
end
local function character()
 if type(UnitGUID)~='function' then return nil end
 local ok,guid=pcall(UnitGUID,'player')
 if not ok or secret(guid) or type(guid)~='string' or not guid:match('^Player%-%w+%-%w+$') then return nil end
 return guid
end
local function hash(value)
 local first,second=5381,52711
 for i=1,#value do
  local byte=value:byte(i)
  first=(first*33+byte)%2147483647
  second=(second*33+byte)%2147483629
 end
 return ('%d:%d'):format(first,second)
end
local function eventKey(kind,row)
 if type(row)~='table' then return nil end
 local syncID=clean(row.syncID,96)
 if syncID and not syncID:find('[|;]') then return kind..':S:'..syncID end
 local fields={kind,clean(row.killer,64) or '',clean(row.victim,64) or '',
  clean(row.zone,80) or '',clean(row.at,32) or '',clean(row.method,48) or '',
  clean(row.victimGUID,64) or '',clean(row.killerGUID,64) or ''}
 local count=whole(row.count,0,10) and tostring(row.count) or ''
 local epoch=whole(row.epoch,0,4102444800) and tostring(row.epoch) or ''
 fields[#fields+1]=count;fields[#fields+1]=epoch
 return kind..':L:'..hash(table.concat(fields,'\031'))
end
local function currentEvents()
 local out,keys={},{}
 local function append(kind,source)
  if type(source)~='table' then return end
  for i=1,math.min(#source,75) do
   local row=source[i]
   local base=eventKey(kind,row)
   local key=base
   if base and base:find(':L:',1,true) then
    local occurrence=(keys[base] or 0)+1;keys[base]=occurrence
    key=base..':'..tostring(occurrence)
   elseif base and keys[base] then
    key=nil -- a stable event ID is idempotent even if it appears twice in storage
   elseif base then
    keys[base]=true
   end
   if key then
    out[#out+1]={key=key,kind=kind,at=whole(row.epoch,0,4102444800) and row.epoch or nil}
    if #out>=MAX_EVENTS then return end
   end
  end
 end
 append('K',KWCDB.worldPvPKills)
 append('D',KWCDB.worldPvPDeaths)
 return out
end
local function trimOldest(map,limit,keep)
 local count=0
 for key in pairs(map) do count=count+1 end
 while count>limit do
  local oldest,oldestAt=nil,math.huge
  for key,row in pairs(map) do
   if key~=keep then
    local at=type(row)=='table' and row.updatedAt or 0
    if type(at)~='number' then at=0 end
    if at<oldestAt then oldest,oldestAt=key,at end
   end
  end
  if not oldest then break end
  map[oldest]=nil;count=count-1
 end
end
local function entry(create)
 local guild,reason=scope();if not guild then return nil,reason end
 local guid=character();if not guid then return nil,'Local character GUID is unavailable.' end
 local root=KWCDB.personalGuildActivityState
 if root==nil then
  if not create then return nil,'Activity read state is not initialized.' end
  root={version=1,characters={}};KWCDB.personalGuildActivityState=root
 end
 if type(root)~='table' or root.version~=1 or type(root.characters)~='table' then
  return nil,'Activity read state is invalid or from a newer version.'
 end
 local person=root.characters[guid]
 if person==nil then
  if not create then return nil,'Activity read state is not initialized.' end
  person={guilds={}};root.characters[guid]=person
  trimOldest(root.characters,MAX_CHARACTERS,guid)
 end
 if type(person)~='table' then return nil,'Character activity state is invalid.' end
 if person.guilds==nil and create then person.guilds={} end
 if type(person.guilds)~='table' then return nil,'Character guild activity state is invalid.' end
 local state=person.guilds[guild]
 if state==nil then
  if not create then return nil,'Activity read state is not initialized.' end
  state={seen={},initialized=false,updatedAt=time()};person.guilds[guild]=state
  trimOldest(person.guilds,MAX_GUILDS,guild)
 end
 if type(state)~='table' or type(state.seen)~='table' then return nil,'Guild activity read state is invalid.' end
 if state.initialized~=true and create then
  local seen={};for _,event in ipairs(currentEvents()) do seen[event.key]=true end
  state.seen=seen;state.initialized=true;state.updatedAt=time()
 end
 return state,guild
end

function A.Unread()
 local state,guild=entry(true)
 if not state then return {available=false,total=0,kills=0,deaths=0,reason=guild} end
 local result={available=true,guild=guild,total=0,kills=0,deaths=0,latestAt=nil,source='guild World PvP reports'}
 for _,event in ipairs(currentEvents()) do
  if state.seen[event.key]~=true then
   result.total=result.total+1
   if event.kind=='K' then result.kills=result.kills+1 else result.deaths=result.deaths+1 end
   if type(event.at)=='number' and (not result.latestAt or event.at>result.latestAt) then result.latestAt=event.at end
  end
 end
 return result
end

function A.MarkRead()
 local state,reason=entry(true)
 if not state then return false,reason end
 local seen,events={},currentEvents()
 for _,event in ipairs(events) do seen[event.key]=true end
 state.seen=seen;state.updatedAt=time();state.readAt=state.updatedAt
 return true,#events
end

local function initialize()
 entry(true)
end
K.On('ADDON_LOADED',function(addon) if addon=='KeepersWarCommand' then initialize() end end)
K.On('PLAYER_GUILD_UPDATE',initialize)
K.On('GUILD_ROSTER_UPDATE',initialize)
K.On('PLAYER_ENTERING_WORLD',initialize)
