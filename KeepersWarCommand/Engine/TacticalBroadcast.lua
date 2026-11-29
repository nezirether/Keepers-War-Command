-- Outgoing compatibility: sends the local player's own position in the formats
-- other guild map add-ons read, so their users see War Command users. A format is
-- sent only while sharing is on and disclosed, only while a guildmate who does not
-- run War Command has been heard using that add-on, and never when that add-on is
-- installed here (it does its own sharing). Nobody else's position is ever sent.
local K=KWC
local T=K.TacticalMap
local B={};K.TacticalBroadcast=B
local function readable(v) return not (issecretvalue and issecretvalue(v)) end
local function field(v,limit)
 if not readable(v) or type(v)~='string' then return end
 v=v:gsub('[%c,|;]',' '):match('^%s*(.-)%s*$')
 if v=='' then return end
 return v:sub(1,limit)
end
local function ask(fn,...)
 if type(fn)~='function' then return end
 local ok,a,b=pcall(fn,...)
 if ok then return a,b end
end
-- The local character as these add-ons describe it.
local function me()
 local first,second=ask(UnitName,'player',true)
 if not readable(first) or type(first)~='string' or first=='' then return end
 if readable(second) and type(second)=='string' and second~='' then first=first..' '..second end
 local _,class=ask(UnitClass,'player')
 local level=ask(UnitLevel,'player')
 if not readable(class) or type(class)~='string' or not class:match('^%u+$') then return end
 if not readable(level) or type(level)~='number' or level<1 or level>255 then return end
 local _,rank=ask(GetGuildInfo,'player')
 return {name=field(first,48),class=class,level=level,rank=field(rank,40) or 'Member',race=field((ask(UnitRace,'player')),32) or 'Unknown'}
end
-- demand: how long one message from a user of that add-on keeps it wanted.
-- moving/still: seconds between updates, inside each add-on's own expiry.
local FORMATS={
 {key='gmex',prefix='GuildMapEx1',label='GuildMap 1.5',addon='GuildMap',demand=120,moving=8,still=15,
  -- name,rank,level,class,race,x,y,map,health,layer,version,duelling. Health is sent
  -- as full and no duel is claimed, so receivers raise no warnings.
  position=function(p,m,x,y) if p.name then return ('%s,%s,%d,%s,%s,%.3f,%.3f,%d,100,0,1.5.4,0'):format(p.name,p.rank,p.level,p.class,p.race,x,y,m) end end,
  stop=function(p) if p.name then return ('%s,%s,%d,STEALTH,%s,0.000,0.000,0,0,0'):format(p.name,p.rank,p.level,p.race) end end},
 {key='openmap',prefix='OpenMapLoc',label='OpenMap',addon='OpenMap',demand=300,moving=10,still=60,
  position=function(p,m,x,y) return ('L1\t%d\t%.4f\t%.4f\t%s\t%d'):format(m,x,y,p.class,p.level) end,
  stop=function() return 'L0' end},
 {key='gml',prefix='GML1',label='GuildMapLite',addon='GuildMapLite',demand=120,moving=8,still=15,
  position=function(p,m,x,y) return ('%d|%.4f|%.4f|%s|%d'):format(m,x,y,p.class,p.level) end},
 {key='ratl',prefix='RATL_GMAP',label="GuildMate's location",addon='GuildmateMap',demand=180,moving=15,still=30,
  position=function(_,m,x,y) return ('1;%d;%.5f;%.5f'):format(m,x,y) end,
  stop=function() return 'OFF' end},
 {key='guildmap',prefix='GuildMap',label='Guild Map 3',addon='GuildMap',version='^3%.',demand=90,moving=10,still=20,
  position=function(_,m,x,y) return ('%d:%.3f:%.3f'):format(m,x,y) end},
}
local state={}
local function track(key) local v=state[key];if not v then v={last=-1000,sent=0};state[key]=v end;return v end
function B.Formats() return FORMATS end
-- A guildmate was heard on that add-on's prefix.
function B.Heard(key,id)
 if not T.UsesKWC(id) then track(key).heard=GetTime() end
end
local function loaded(name)
 local check=C_AddOns and C_AddOns.IsAddOnLoaded or IsAddOnLoaded
 if not check then return false end
 local ok,yes=pcall(check,name)
 return ok and yes==true
end
-- Two different add-ons use the folder name GuildMap; the version tells them apart.
local function installed(format)
 if not loaded(format.addon) then return false end
 if format.addon~='GuildMap' then return true end
 local read=C_AddOns and C_AddOns.GetAddOnMetadata or GetAddOnMetadata
 local version=ask(read,'GuildMap','Version')
 if type(version)~='string' then return true end
 if format.version then return version:match(format.version)~=nil end
 return version:match('^1%.')~=nil
end
-- Hiding in an installed map add-on means hiding everywhere.
local function hidden() return loaded('GuildMap') and type(GuildMapDB)=='table' and GuildMapDB.stealth==true end
-- Why a format is not being sent now, or nil.
function B.Reason(format)
 if not T.InteropAllowed() then return 'sharing off or not yet disclosed' end
 if installed(format) then return 'installed here, which shares for itself' end
 if hidden() then return 'you are hidden in GuildMap' end
 local v=state[format.key]
 if not v or not v.heard or GetTime()-v.heard>format.demand then return 'no guildmate heard using it' end
end
local function queue(format,g,message,guard)
 if not message or #message>200 then return false end
 K.Net.CancelPrefix(format.prefix,g)
 return K.Net.Send(format.prefix,message,'GUILD',nil,nil,{guard=guard})
end
-- At most one message per call, for the format that has waited longest.
function B.Tick(g,m,x,y,sharers)
 local now=GetTime()
 local best,overdue,bestMoved
 for _,format in ipairs(FORMATS) do
  if not B.Reason(format) then
   local v=track(format.key)
   local moved=m~=v.map or math.abs(x-v.x)>=0.002 or math.abs(y-v.y)>=0.002
   -- Larger guilds ease off sooner: these formats come on top of War Command's own.
   local interval=moved and math.min(format.still,math.max(format.moving,math.ceil(sharers/2))) or format.still
   local late=now-v.last-interval
   if late>=0 and (not overdue or late>overdue) then best,overdue,bestMoved=format,late,moved end
  end
 end
 if not best then return false end
 local p=me();if not p then return false end
 local v=track(best.key)
 if not queue(best,g,best.position(p,m,x,y),T.SendGuard(g,function() return not B.Reason(best) end)) then return false end
 v.last,v.map,v.x,v.y,v.active,v.sent=now,m,x,y,true,v.sent+1
 return true
end
-- Sharing stopped or the open world was left: withdraw what was sent.
function B.Stop(g,mayend)
 for _,format in ipairs(FORMATS) do
  local v=state[format.key]
  if v and v.active then
   K.Net.CancelPrefix(format.prefix,g)
   local p=format.stop and mayend and me()
   if p then queue(format,g,format.stop(p),T.SameGuild(g)) end
   v.active,v.last,v.map=false,-1000,nil
  end
 end
end
function B.Report()
 local out={}
 for _,format in ipairs(FORMATS) do
  local v=state[format.key] or {sent=0}
  out[#out+1]=('  %s (%s) | %s | sent %d | last %s | user heard %s'):format(format.prefix,format.label,B.Reason(format) or 'sending',v.sent,
   v.last and v.last>0 and (math.floor(GetTime()-v.last)..'s ago') or 'never',v.heard and (math.floor(GetTime()-v.heard)..'s ago') or 'never')
 end
 return out
end
K.On('PLAYER_GUILD_UPDATE',function() state={} end)
