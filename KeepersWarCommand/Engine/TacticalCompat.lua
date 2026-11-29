-- Compatibility with other guild map add-ons, incoming side. Their guild channel
-- broadcasts are validated and handed to the Tactical Map. No position received
-- here is ever passed on; TacticalBroadcast.lua sends only the local player's own.
local K=KWC
local T=K.TacticalMap
local C={};K.TacticalCompat=C
local function readable(v) return not (issecretvalue and issecretvalue(v)) end
local function coordinate(text)
 if not text or not text:match('^%d*%.?%d+$') then return end
 local v=tonumber(text)
 if v and v>=0 and v<=1 then return v end
end
local function mapID(text)
 local v=text and text:match('^%d%d?%d?%d?%d?%d?$') and tonumber(text)
 if v and v>0 and v<1000000 then return v end
end
-- Unsafe positions (including the map corner 0,0) count as "no position".
local function position(map,x,y)
 if not map or not x or not y then return end
 if x<=0 or y<=0 or x>=1 or y>=1 then return 'none' end
 return 'position',map,x,y
end

-- Zone names to map IDs, for the one protocol that sends localized names. Only a
-- name that identifies exactly one zone map is used.
local zones
local function zoneMap(name)
 if not zones then
  if not (C_Map and C_Map.GetMapChildrenInfo and C_Map.GetMapInfo) then return end
  local root=C_Map.GetBestMapForUnit and C_Map.GetBestMapForUnit('player')
  for _=1,12 do
   local info=root and C_Map.GetMapInfo(root)
   if not info or not info.parentMapID or info.parentMapID==0 then break end
   root=info.parentMapID
  end
  if not root then return end
  local ok,children=pcall(C_Map.GetMapChildrenInfo,root,Enum and Enum.UIMapType and Enum.UIMapType.Zone or 3,true)
  if not ok or type(children)~='table' or #children==0 then return end
  zones={}
  for _,child in ipairs(children) do
   if type(child.name)=='string' and type(child.mapID)=='number' then
    local key=child.name:lower()
    if zones[key]~=nil and zones[key]~=child.mapID then zones[key]=false else zones[key]=child.mapID end
   end
  end
 end
 return zones[name:lower()] or nil
end

-- ttl is each add-on's own expiry. decode returns 'position',map,x,y or 'none'
-- (stop showing this sender) or nothing for anything malformed. A fifth value,
-- the name inside the message, must belong to the sender.
local SOURCES={
 -- active: the source is built in. draws(): which of world map and minimap the
 -- installed add-on is currently drawing its users on.
 {key='gmex',prefix='GuildMapEx1',label='GuildMap 1.5',addon='GuildMap',ttl=20,active=true,
  draws=function()
   local read=C_AddOns and C_AddOns.GetAddOnMetadata or GetAddOnMetadata
   local ok,version=pcall(read or function() end,'GuildMap','Version')
   if ok and type(version)=='string' and not version:match('^1%.') then return false,false end
   local db=type(GuildMapDB)=='table' and GuildMapDB or {}
   return db.toggleIcons~=false,db.toggleIcons~=false and db.toggleMMIcons~=false
  end,
  note='GuildMap 1.5.4 by Portalz and Devetik, including its stealth messages. Its users send every few seconds.',
  decode=function(msg)
   -- name,rank,level,class,race,x,y,map,health,layer[,version,duelling]; ranks may contain commas.
   local name,_,level,class,_,x,y,map=msg:match('^([^,]+),(.*),(%d+),(%u+),([^,]*),([%d%.]+),([%d%.]+),(%d+),')
   if not name or #level>3 then return end
   if class=='STEALTH' then return 'none',nil,nil,nil,name end
   if tonumber(map)==0 then return 'none',nil,nil,nil,name end
   local kind,m,px,py=position(mapID(map),coordinate(x),coordinate(y))
   return kind,m,px,py,name
  end},
 {key='gml',prefix='GML1',label='GuildMapLite',addon='GuildMapLite',ttl=30,active=true,
  draws=function()
   local db=type(GuildMapLiteDB)=='table' and GuildMapLiteDB or {}
   return db.enabled~=false,db.minimapEnabled~=false
  end,
  note='GuildMapLite 1.2.1. It has no "stopped sharing" message, so a marker lasts up to 30 seconds.',
  decode=function(msg)
   local map,x,y,rest=msg:match('^(%d+)|([%d%.]+)|([%d%.]+)|(.+)$')
   if not map or not rest:match('^[%u_]+|%d%d?%d?$') and not rest:match('^[%u_]+|%d%d?%d?|[^|]*$') then return end
   return position(mapID(map),coordinate(x),coordinate(y))
  end},
 {key='ratl',prefix='RATL_GMAP',label="GuildMate's location",addon='GuildmateMap',ttl=75,active=true,
  -- World map pins only; it has no minimap markers.
  draws=function()
   local db=type(GuildmateMapDB)=='table' and GuildmateMapDB or {}
   return db.showPins~=false,false
  end,
  note="GuildMate's location 1.2.1, including its off and no-position messages.",
  decode=function(msg)
   if msg=='OFF' then return 'none' end
   local map,x,y=msg:match('^1;(%d+);([%-%d%.]+);([%-%d%.]+)$')
   if not map then return end
   if tonumber(x)==-1 and tonumber(y)==-1 then return 'none' end
   return position(mapID(map),coordinate(x),coordinate(y))
  end},
 {key='guildmap',prefix='GuildMap',label='Guild Map 3',ttl=25,active=true,
  note='Guild Map 3.2.0. Its users send only while their own map window is open.',
  decode=function(msg)
   local map,x,y=msg:match('^(%d+):([%d%.]+):([%d%.]+)$')
   if not map then return end
   return position(mapID(map),coordinate(x),coordinate(y))
  end},
 {key='openmap',prefix='OpenMapLoc',label='OpenMap',addon='OpenMap',ttl=150,active=true,
  -- OpenMap draws guild dots only on its own stitched world map.
  draws=function()
   local api=OpenMapAPI
   if type(api)~='table' or not api.IsStitched or api.IsStitched()~=true then return false,false end
   local db=type(OpenMapDB)=='table' and type(OpenMapDB.worldmap)=='table' and OpenMapDB.worldmap or {}
   return db.guild~=false,false
  end,
  note='OpenMap 0.8.14. Its users send every 10 seconds while moving and every 60 seconds while still.',
  decode=function(msg)
   if msg=='L0' then return 'none' end
   -- Greetings and version notes share the prefix and carry no position.
   if msg:match('^[HV][12]$') or msg:match('^[HV][12]\t') then return 'ignore' end
   local map,x,y=msg:match('^L1\t(%d+)\t([%d%.]+)\t([%d%.]+)\t%u*\t%d%d?%d?$')
   if not map then return end
   return position(mapID(map),coordinate(x),coordinate(y))
  end},
 -- Not active: its zone-name positions depend on map functions the Forever client
 -- may not provide and could not be validated.
 {key='pgmap',prefix='PGMAP',label='Pedro GuildMap (not validated)',ttl=45,active=false,
  note='Pedro GuildMap 1.0.0 sends zone names, so only guildmates using your game language can be placed, and its coordinates are unverified on Forever.',
  decode=function(msg)
   local x,y,zone,level,class,flag=msg:match('^V1|([^|]*)|([^|]*)|([^|]*)|([^|]*)|([^|]*)|([012])$')
   if not flag then return end
   if flag~='0' then return 'none' end
   if #zone<1 or #zone>64 or zone:find('%c') or not level:match('^%d%d?%d?$') or not class:match('^%u+$') then return end
   x,y=coordinate(x),coordinate(y)
   if not x or not y then return end
   local map=zoneMap(zone)
   -- A zone that cannot be identified hides any earlier marker rather than leaving it stale.
   if not map then return 'none' end
   return position(map,x,y)
  end},
}
local byPrefix,byKey={},{}
for _,source in ipairs(SOURCES) do byPrefix[source.prefix]=source;byKey[source.key]=source end

function C.Sources() return SOURCES end
function C.Label(key) return byKey[key] and byKey[key].label end
-- Compatibility is part of the map, not a user setting.
function C.Enabled(key) return byKey[key]~=nil and byKey[key].active==true end
local function register(prefix)
 if not (C_ChatInfo and C_ChatInfo.RegisterAddonMessagePrefix) then return 'API missing' end
 local ok,result=pcall(C_ChatInfo.RegisterAddonMessagePrefix,prefix)
 if not ok then return 'error' end
 return result==nil and 'sent' or tostring(result)
end
local function installed(source)
 if not source.addon then return false end
 local check=C_AddOns and C_AddOns.IsAddOnLoaded or IsAddOnLoaded
 if not check then return false end
 local ok,loaded=pcall(check,source.addon)
 return ok and loaded==true
end
-- Whether the add-on that owns this source is drawing its users on each map.
function C.Draws(key)
 local source=byKey[key]
 if not source or not source.draws or not installed(source) then return false,false end
 local ok,world,mini=pcall(source.draws)
 if not ok then return false,false end
 return world==true,mini==true
end
function C.Decode(key,message)
 local source=byKey[key]
 if not source or not readable(message) or type(message)~='string' or #message>220 then return end
 return source.decode(message)
end
local function receive(prefix,message,channel,sender)
 if not readable(prefix) then return end
 local source=byPrefix[prefix]
 if not source then return end
 T.Note(prefix,'received',readable(sender) and sender or nil)
 if not readable(channel) or channel~='GUILD' or not readable(sender) or type(sender)~='string' then return T.Note(prefix,'not the guild channel') end
 if not source.active then return T.Note(prefix,'source not validated, so not used') end
 local drawn=installed(source)
 if not readable(message) then return T.Note(prefix,'unreadable (secret) message') end
 local kind,map,x,y,name=C.Decode(source.key,message)
 if not kind then return T.Note(prefix,'unrecognised message format') end
 -- Someone in the guild is running that add-on, whether or not they show a position.
 if K.TacticalBroadcast and not T.IsSelf(sender) then
  local id=T.Member(sender)
  if id and (not name or T.Member(name)==id) then K.TacticalBroadcast.Heard(source.key,id) end
 end
 if kind=='ignore' then return T.Note(prefix,'greeting or version message (no position)') end
 -- A message may only describe the character who sent it.
 if name then
  local id=T.Member(sender)
  if not id then return T.Note(prefix,'sender not matched to a guild member') end
  if T.Member(name)~=id then return T.Note(prefix,'name in the message does not match the sender') end
 end
 if kind=='none' then T.Withdraw(source.key,sender);return T.Note(prefix,'hidden or no position (marker removed)') end
 if drawn then T.DrawnElsewhere(source.key,source.ttl,sender) end
 local ok,why=T.External(source.key,source.ttl,sender,map,x,y)
 T.Note(prefix,ok and 'accepted' or why)
end
K.On('CHAT_MSG_ADDON',function(prefix,...)
 local ok,err=pcall(receive,prefix,...)
 if not ok and readable(prefix) and byPrefix[prefix] then T.Note(prefix,'error: '..tostring(err):sub(1,120)) end
end)
-- Every prefix is registered by this add-on itself, so reception never depends on
-- another add-on being loaded (and /kwcmap debug can count what arrives).
local registration={}
local function registerAll()
 for _,prefix in ipairs({'KWCTMAP1'}) do registration[prefix]=register(prefix) end
 for _,source in ipairs(SOURCES) do if source.active then registration[source.prefix]=register(source.prefix) end end
end
function C.Registration(prefix)
 if C_ChatInfo and C_ChatInfo.IsAddonMessagePrefixRegistered then
  local ok,yes=pcall(C_ChatInfo.IsAddonMessagePrefixRegistered,prefix)
  if ok then return yes and 'registered' or 'NOT registered ('..tostring(registration[prefix])..')' end
 end
 return 'requested ('..tostring(registration[prefix])..')'
end
K.On('ADDON_LOADED',function(addon) if addon=='KeepersWarCommand' then registerAll() end end)
K.On('PLAYER_LOGIN',registerAll)
