-- Tactical Map engine: opt-in guild location sharing over the existing guild
-- queue. Positions live only in memory: nothing here writes coordinates to
-- SavedVariables, and there is no history or recovery.
local K=KWC
local T={};K.TacticalMap=T
local PREFIX='KWCTMAP1'
-- A position expires after TTL seconds. A moving player sends at most every
-- INTERVAL seconds; one standing still only refreshes every KEEPALIVE seconds.
local TTL,INTERVAL,KEEPALIVE=35,8,25
-- Position updates are the least important guild traffic: they are only queued
-- while the shared queue is nearly idle, and dropped if it backs up meanwhile.
local IDLE_QUEUE,BUSY_QUEUE=2,6
local peers,seen={},{}
local scope,lastSend,generation=nil,-100,0
local lastMap,lastX,lastY
local deferred=0
-- The user's own choices: where to show guildmates, appearance, and sharing.
local BOOLEANS={world=true,mini=true,classColor=true,names=false,deaths=false}
local RANGES={size={0.7,1.6},opacity={0.3,1}}
local function readable(v) return not (issecretvalue and issecretvalue(v)) end
local function finite(v) return readable(v) and type(v)=='number' and v==v and math.abs(v)<math.huge end
local function cfg()
 if not KWCDB or type(KWCDB.settings)~='table' then return end
 local s=KWCDB.settings
 if type(s.tacticalMap)~='table' then s.tacticalMap={} end
 return s.tacticalMap
end
local function open() return K.InstanceAlerts and K.InstanceAlerts.Allowed() end
local function ready()
 local state,guild=K.GuildReadiness()
 if state=='Ready' then return guild end
end
-- Positions received from other guild-map add-ons (see TacticalCompat.lua), kept
-- per source so one source can withdraw without touching another. Never resent.
local external,elsewhere={},{}
local function clear()
 peers={};seen={};external={};elsewhere={};generation=generation+1
end
-- Roster lookups walk the whole guild, so each sender is resolved once per roster update.
local identities={}
function T.Member(sender)
 local id=identities[sender]
 if id==nil then id=K.CurrentGuildMember(sender) or false;identities[sender]=id end
 return id or nil
end
K.On('GUILD_ROSTER_UPDATE',function() identities={} end)
-- Per-prefix reception counters for /kwcmap debug. Memory only.
local stats={}
function T.Note(prefix,reason,sender)
 local s=stats[prefix]
 if not s then s={received=0,accepted=0,rejected=0,reasons={}};stats[prefix]=s end
 if reason=='received' then s.received=s.received+1;s.lastAt,s.lastFrom=GetTime(),sender
 elseif reason=='accepted' then s.accepted=s.accepted+1;s.lastAccepted=GetTime()
 else s.rejected=s.rejected+1;s.reasons[reason]=(s.reasons[reason] or 0)+1 end
 return false
end
function T.Stats() return stats end
local function refreshScope()
 local g=ready()
 if scope~=g then
  if scope then K.Net.CancelPrefix(PREFIX,scope) end
  clear();identities={};scope=g;lastSend=-100;lastMap=nil
 end
 return g
end
local function valid(map,x,y)
 return finite(map) and map==math.floor(map) and map>0 and map<1000000 and finite(x) and finite(y) and x>0 and x<1 and y>0 and y<1
end

-- Why nothing can currently be received, or nil.
function T.Blocked()
 local s=cfg()
 if not s then return 'saved settings not loaded' end
 if not refreshScope() then local state=K.GuildReadiness();return 'guild not ready: '..tostring(state) end
 if not open() then
  local state=K.InstanceAlerts.State and K.InstanceAlerts.State()
  return 'not in the confirmed open world ('..tostring(state)..')'
 end
end

function T.Settings()
 local s=cfg() or {}
 local out={}
 for key,default in pairs(BOOLEANS) do
  if default then out[key]=s[key]~=false else out[key]=s[key]==true end
 end
 -- Receiving, and hiding duplicates of party, raid and other maps, are built in.
 out.enabled,out.hideGroup,out.hideOther=true,true,true
 for key,range in pairs(RANGES) do
  local v=tonumber(s[key])
  out[key]=v and math.max(range[1],math.min(range[2],v)) or 1
 end
 -- The opt-in belongs to the guild it was given in.
 out.share=s.share==true and s.shareGuild~=nil and s.shareGuild==ready()
 return out
end
local function sharing(guild)
 local s=cfg()
 return s~=nil and s.share==true and s.shareGuild==guild
end
-- Tell the guild to drop our marker and forget anything still queued.
local function stop()
 generation=generation+1
 local g=scope
 if not g then return end
 K.Net.CancelPrefix(PREFIX,g)
 if lastMap and ready()==g then
  K.Net.Send(PREFIX,'X;'..time(),'GUILD',nil,nil,{guard=function() return ready()==g end})
 end
 lastMap=nil
end
function T.Set(key,value)
 local s=cfg();if not s then return false end
 if key=='share' then
  if value==true then
   local g=refreshScope()
   if not g then return false end
   s.share,s.shareGuild=true,g;lastSend=-100
  else
   local was=s.share==true
   s.share,s.shareGuild=false,nil
   if was then refreshScope();stop() end
  end
  return true
 end
 if BOOLEANS[key]~=nil then s[key]=value==true;return true end
 local range=RANGES[key]
 local number=tonumber(value)
 if range and number then s[key]=math.max(range[1],math.min(range[2],number));return true end
 return false
end

function T.Decode(msg,now)
 if not readable(msg) or type(msg)~='string' or #msg>90 then return end
 local stamp=msg:match('^X;(%d%d?%d?%d?%d?%d?%d?%d?%d?%d?%d?)$')
 if stamp then
  stamp=tonumber(stamp)
  if math.abs(now-stamp)<=TTL then return {stamp=stamp,stop=true} end
  return
 end
 local m,x,y,t=msg:match('^P;(%d+);(%d+);(%d+);(%d+)$')
 m,x,y,t=tonumber(m),tonumber(x),tonumber(y),tonumber(t)
 if not t or math.abs(now-t)>TTL or not x or not y or not valid(m,x/10000,y/10000) then return end
 return {map=m,x=x/10000,y=y/10000,stamp=t}
end
local function receive(prefix,msg,channel,sender)
 if not readable(prefix) or prefix~=PREFIX then return end
 T.Note(PREFIX,'received',readable(sender) and sender or nil)
 if not readable(channel) or channel~='GUILD' or not readable(sender) or type(sender)~='string' then return T.Note(PREFIX,'not the guild channel') end
 local blocked=T.Blocked();if blocked then return T.Note(PREFIX,blocked) end
 local id=T.Member(sender)
 if not id then return T.Note(PREFIX,'sender not matched to a guild member') end
 if K.IsLocalSender(sender) then return T.Note(PREFIX,'your own message') end
 local now=time();local r=T.Decode(msg,now)
 if not r then return T.Note(PREFIX,'malformed, or the clocks differ by more than 35s') end
 local last=seen[id]
 if last and (r.stamp<last.stamp or (r.stamp==last.stamp and not r.stop)) then return T.Note(PREFIX,'older than a message already received') end
 if not r.stop and last and not last.stop and GetTime()-last.at<2 then return T.Note(PREFIX,'too frequent') end
 seen[id]={stamp=r.stamp,at=GetTime(),stop=r.stop}
 if r.stop then peers[id]=nil;return T.Note(PREFIX,'accepted') end
 r.received=GetTime();r.name=K.CharacterDisplayName(sender) or sender;r.sender=sender;peers[id]=r
 T.Note(PREFIX,'accepted')
end
-- Accepts a verified, validated position from another add-on's broadcast.
function T.External(source,ttl,sender,map,x,y)
 local blocked=T.Blocked();if blocked then return false,blocked end
 local id=T.Member(sender)
 if not id then return false,'sender not matched to a guild member' end
 if K.IsLocalSender(sender) then return false,'your own message' end
 if not valid(map,x,y) then return false,'invalid map or coordinates' end
 local list=external[id];if not list then list={};external[id]=list end
 local now=GetTime()
 local old=list[source]
 if old and now-old.received<1 then return false,'too frequent' end
 list[source]={source=source,ttl=ttl,sender=sender,map=map,x=x,y=y,received=now,name=old and old.name or K.CharacterDisplayName(sender) or sender}
 return true
end
-- The source says it stopped sharing or has no position.
function T.Withdraw(source,sender)
 if not refreshScope() then return end
 local id=T.Member(sender)
 if not id then return end
 if external[id] then external[id][source]=nil end
 if elsewhere[id] then elsewhere[id][source]=nil end
end
-- Another installed map add-on is already drawing this member.
function T.DrawnElsewhere(source,ttl,sender)
 if not refreshScope() then return end
 local id=T.Member(sender)
 if not id or K.IsLocalSender(sender) then return end
 elsewhere[id]=elsewhere[id] or {};elsewhere[id][source]=GetTime()+ttl
end
function T.Forget(source)
 for _,list in pairs(external) do list[source]=nil end
 for _,list in pairs(elsewhere) do list[source]=nil end
end
-- One row per guild member: this add-on's own position first, otherwise the
-- most recently heard unexpired source.
function T.Snapshot()
 local out={}
 local s=cfg()
 if not s or not refreshScope() or not open() then return out end
 local now=GetTime()
 local chosen={}
 for id,v in pairs(seen) do if math.abs(time()-v.stamp)>TTL then seen[id]=nil end end
 for id,r in pairs(peers) do
  if T.Member(r.sender)~=id or now-r.received>TTL or math.abs(time()-r.stamp)>TTL then peers[id]=nil
  else chosen[id]={id=id,name=r.name,sender=r.sender,map=r.map,x=r.x,y=r.y,age=math.max(0,time()-r.stamp),ttl=TTL,source='kwc'} end
 end
 for id,list in pairs(external) do
  local best
  for source,r in pairs(list) do
   if T.Member(r.sender)~=id or now-r.received>r.ttl then list[source]=nil
   elseif not best or r.received>best.received or (r.received==best.received and source<best.source) then best=r end
  end
  if not next(list) then external[id]=nil
  elseif best and not chosen[id] then
   chosen[id]={id=id,name=best.name,sender=best.sender,map=best.map,x=best.x,y=best.y,age=math.floor(now-best.received),ttl=best.ttl,source=best.source}
  end
 end
 for id,row in pairs(chosen) do
  for source,expires in pairs(elsewhere[id] or {}) do
   if expires>now then row.elsewhere=row.elsewhere or {};row.elsewhere[#row.elsewhere+1]=source else elsewhere[id][source]=nil end
  end
  out[#out+1]=row
 end
 table.sort(out,function(a,b) return a.id<b.id end)
 return out
end
local function peerCount() local n=0;for _ in pairs(peers) do n=n+1 end;return n end
function T.Tick()
 local g=refreshScope()
 if not g or not sharing(g) or not open() then return end
 local now=GetTime()
 -- The interval grows with the number of sharing guildmates.
 local interval=math.min(KEEPALIVE,math.max(INTERVAL,math.ceil(peerCount()/5)))
 if now-lastSend<interval then return end
 local m,x,y=K.Geo.PlayerPosition();if not valid(m,x,y) then return end
 local moved=m~=lastMap or math.abs(x-lastX)>=0.002 or math.abs(y-lastY)>=0.002
 if not moved and now-lastSend<KEEPALIVE then return end
 local a,b=math.floor(x*10000+.5),math.floor(y*10000+.5)
 if not valid(m,a/10000,b/10000) then return end
 if K.Net.Status()>IDLE_QUEUE then deferred=deferred+1;return end
 local token=K.InstanceAlerts.Token();local epoch=generation
 K.Net.CancelPrefix(PREFIX,g)
 local stamp=time();local msg=string.format('P;%d;%d;%d;%d',m,a,b,stamp)
 local ok=K.Net.Send(PREFIX,msg,'GUILD',nil,nil,{guard=function()
  return generation==epoch and ready()==g and sharing(g) and K.InstanceAlerts.Allowed(token) and time()-stamp<=10 and K.Net.Status()<=BUSY_QUEUE
 end})
 if ok then lastSend,lastMap,lastX,lastY=now,m,x,y end
end
-- Plain-language state for the Settings page.
function T.Status()
 local s=T.Settings()
 local out={peers=0,deferred=deferred,lastSent=lastMap and math.max(0,math.floor(GetTime()-lastSend)) or nil}
 local g=ready()
 if not g then out.state='Waiting for your guild roster.';return out end
 if not open() then out.state='Paused: not in the confirmed open world.';return out end
 out.peers=#T.Snapshot()
 local c=cfg()
 if s.share then out.state='Sharing your location with this guild.'
 elseif c and c.share then out.state='Not sharing: you agreed to share in a different guild. Turn sharing on again for this one.'
 else out.state='Not sharing your location.' end
 return out
end
-- A failure is counted, so /kwcmap debug shows it instead of silently dropping messages.
K.On('CHAT_MSG_ADDON',function(prefix,...)
 local ok,err=pcall(receive,prefix,...)
 if not ok and readable(prefix) and prefix==PREFIX then T.Note(PREFIX,'error: '..tostring(err):sub(1,120)) end
end)
-- Settings saved by earlier test builds: reception can no longer be switched off.
-- Someone who had disabled the whole map keeps it hidden and not sharing.
function T.Migrate()
 local s=cfg();if not s then return end
 if s.enabled==false then s.world,s.mini,s.share,s.shareGuild=false,false,false,nil end
 s.enabled,s.compat,s.hideGroup,s.hideOther=nil,nil,nil,nil
end
K.On('PLAYER_LOGIN',function() T.Migrate() end)
K.On('PLAYER_LEAVING_WORLD',function() clear() end)
K.On('PLAYER_GUILD_UPDATE',function() refreshScope() end)
K.InstanceAlerts.OnSuppressed(function() if scope and sharing(scope) then stop() end;clear() end)
K.On('ADDON_LOADED',function(addon)
 if addon=='KeepersWarCommand' and C_ChatInfo and C_ChatInfo.RegisterAddonMessagePrefix then pcall(C_ChatInfo.RegisterAddonMessagePrefix,PREFIX) end
end)
