-- End to end with the other add-ons' own code: a guildmate runs one of them, War
-- Command notices, sends that format, and the add-on's own receiver stores it.
-- Needs KWC_REF_DIR, KWC_GM154_DIR and KWC_OPENMAP_DIR.
local H=dofile('tests/harness/wow.lua')
local ref,gmdir,omdir=os.getenv('KWC_REF_DIR'),os.getenv('KWC_GM154_DIR'),os.getenv('KWC_OPENMAP_DIR')
local X,Y=0.4271,0.5139
local function stage()
 local w=H.World()
 w:AddMember({name='Grom Warcry',rank=1,guid='Player-1-0000000B'});w:AddMember({name='Ash Ember',rank=3,guid='Player-1-0000000A'})
 local mine=w:Client('Grom Warcry',{saved={KWCDB={settings={tutorialSeen=true,tacticalMap={share=true,interopDisclosed=true}}}}})
 mine.mapID,mine.mapX,mine.mapY=1424,X,Y;w:LoadAddon(mine,'KeepersWarCommand')
 mine.env.GetGuildInfo=function() return 'Keepers of Trogdor','Officer',1 end;mine.env.UnitRace=function() return 'Orc' end
 w:Login(mine);w:Advance(20)
 local other=w:Client('Ash Ember');other.mapID,other.mapX,other.mapY=1424,0.33,0.44
 return w,mine,other
end
-- Everything an add-on kept, including private state held by its functions.
local function stored(client)
 local seen,found={},nil
 local function walk(v,depth)
  if found or depth>9 then return end
  local kind=type(v)
  if kind~='table' and kind~='function' then return end
  if seen[v] or v==_G then return end;seen[v]=true
  if kind=='table' then
   local x,y=rawget(v,'x'),rawget(v,'y')
   if type(x)=='number' and type(y)=='number' and math.abs(x-X)<0.002 and math.abs(y-Y)<0.002 then found=v;return end
   for k,item in next,v do walk(k,depth+1);walk(item,depth+1) end
  else
   for i=1,200 do local name,item=debug.getupvalue(v,i);if not name then break end;walk(item,depth+1) end
  end
 end
 for frame in pairs(client.eventFrames) do for _,script in pairs(frame.scripts) do walk(script,0) end end
 for _,widget in ipairs(client.allWidgets or {}) do for _,script in pairs(widget.scripts or {}) do walk(script,0) end end
 if client.ns then walk(client.ns,0) end
 for _,name in ipairs({'GML','GuildMapLite','GuildmateMap','GuildMap','guild_map_pins','SlashCmdList'}) do walk(rawget(client.env,name),0) end
 return found
end
if ref then
 local sandbox
 sandbox=function(c)
  local env=c.env
  env.io,env.dofile,env.loadfile,env.require,env.package,env.debug,env.loadstring,env.load,env.module=false,false,false,false,false,false,false,false,false
  env.os={time=os.time,date=os.date,clock=os.clock}
  -- Client APIs these add-ons use that the shared harness does not provide.
  env.C_Map.GetPlayerMapPosition=function() if c.mapID then local x,y=c.mapX,c.mapY;return {x=x,y=y,GetXY=function() return x,y end} end end
  env.GetPlayerMapPosition=function() return c.mapX,c.mapY end
  env.C_Map.GetMapInfo=function(id) return {mapID=id,name='Hillsbrad Foothills',mapType=3,parentMapID=0} end
  env.C_Map.GetMapArtLayers=function() return {{layerWidth=1002,layerHeight=668,tileWidth=256,tileHeight=256}} end
  env.C_Map.GetMapArtLayerTextures=function() local t={};for i=1,12 do t[i]=i end;return t end
  env.C_MapExplorationInfo={GetExploredMapTextures=function() return {} end}
  env.Enum.UIMapType={Cosmic=0,World=1,Continent=2,Zone=3,Dungeon=4,Micro=5,Orphan=6}
  env.CreateFromMixins=function(...) local t={};for i=1,select('#',...) do for k,v in pairs((select(i,...)) or {}) do t[k]=v end end;return t end
  env.MapCanvasDataProviderMixin=env.MapCanvasDataProviderMixin or {}
  env.Ambiguate=env.Ambiguate or function(name) return (name:match('^[^-]+') or name) end
  env.GetRealZoneText=function() return 'Westfall' end
  env.UnitClass=env.UnitClass or function() return 'Warrior','WARRIOR' end
  env.UnitLevel=function() return 60 end
  -- Any Settings slider constant the client would define.
  local any={};any.__index=function(t,k) local v=setmetatable({},any);rawset(t,k,v);return v end
  any.__call=function() return setmetatable({},any) end
  env.MinimalSliderWithSteppersMixin=setmetatable({},any)
  env.Settings=setmetatable({},any);env.CreateSettingsListSectionHeaderInitializer=setmetatable({},any)
  env.CreateMinimalSliderFormatter=function() return {} end
  local create=env.CreateFrame
  env.CreateFrame=function(...)
   local f=create(...)
   if type(f)=='table' then f.CreateMaskTexture=function(self) return self:CreateTexture() end end
   return f
  end
 end
 for _,entry in ipairs({{'GuildMapLite-1.2.1/GuildMapLite','GML1'},{'GuildMatesLocation-1.2.1/GuildmateMap','RATL_GMAP'},{'GuildMap-3.2.0/GuildMap','GuildMap'}}) do
  local w,mine,other=stage();sandbox(other);other.ns={}
  local ok,err=pcall(function() w:LoadAddon(other,ref..'/'..entry[1]);w:Login(other);w:Advance(20) end)
  -- Guild Map 3 listens and sends only while its own map window is open.
  if entry[2]=='GuildMap' and ok and other.env.SlashCmdList.GUILDMAP then pcall(other.env.SlashCmdList.GUILDMAP,'on');w:Advance(5) end
  local got
  for _=1,24 do if ok then w:Advance(5);got=got or stored(other) end end
  local sent=mine.env.KWC.TacticalBroadcast
  local report=table.concat(sent.Report(),'\n')
  H.Check(entry[1]..' stores the War Command player\'s position through its own receiver',ok and got~=nil,
   tostring(err)..' / '..tostring(other.errors[1])..' / '..(report:match('[^\n]*'..entry[2]..' %([^\n]*') or ''))
  H.Check(entry[1]..': War Command stays error free',#mine.errors==0,mine.errors[1])
 end
else print('reference add-ons not run: set KWC_REF_DIR') end

if gmdir then
 local w,mine,other=stage()
 local env=other.env
 local source=assert(io.open(gmdir..'/GuildMap.lua','rb')):read('*a')
 local mw=assert(io.open(gmdir..'/GuildMapMW.lua','rb')):read('*a')
 local function extract(text,from,to) local a=assert(text:find(from,1,true),from);local b=assert(text:find(to,a+#from,true),to);return text:sub(a,b-1) end
 local waypoints,removed,alerts={},{},0
 env.waypoints,env.removed=waypoints,removed
 env.print=function() alerts=alerts+1 end
 local program=table.concat({
  "ADDON_PREFIX='GuildMapEx1';GuildMap={};GuildMapDB={toggleIcons=true,healthAlertThreshold=40,healthAlerts=2,ignoreDuelHealthAlerts=false}",
  "function IsSelf() return false end;function guild_map_check_group_member() return false end",
  "function guild_map_duel_signal_process() end;function guild_map_post_duel_threshold() end;function guild_map_post_duel_timer() end;function guild_map_not_dueling_clearance() return true end",
  "function guild_map_get_deadPlayer() return false end;function guild_map_check_received_healthPercent() end",
  "function guild_map_check_stealth_render() return false end;function guild_map_check_level_filter_range() return false end",
  "function Ambiguate(n) return (n:match('^[^-]+') or n) end;function GetClassColorHEX() return '' end",
  "function strsplit(sep,s) local out={};for part in (s..sep):gmatch('(.-)'..sep) do out[#out+1]=part end;return unpack(out) end",
  "function GuildMap:AddWaypoint(mapID,x,y,name,health,rank,level,class,layer) waypoints[#waypoints+1]={mapID=mapID,x=x,y=y,name=name,health=health,rank=rank,level=level,class=class} end",
  "function GuildMap:RemovePinsByTitle(title) removed[#removed+1]=title end",
  extract(mw,'function guild_map_V1GreaterThanV2(v1,v2)','\nfunction '),
  extract(source,'function GuildMapOnAddonMessage(prefix, text, channel, sender)','function BoolToText(value)')},'\n')
 local chunk=assert(loadstring(program,'GuildMap154receive'));setfenv(chunk,env);chunk()
 -- A stand-in listener feeds the add-on's real handler.
 local frame=env.CreateFrame('Frame');frame:RegisterEvent('CHAT_MSG_ADDON');frame:SetScript('OnEvent',function(_,_,...) env.GuildMapOnAddonMessage(...) end)
 env.C_ChatInfo.RegisterAddonMessagePrefix('GuildMapEx1')
 for _=1,8 do env.C_ChatInfo.SendAddonMessage('GuildMapEx1','Ash Ember,Member,60,WARRIOR,Orc,0.330,0.440,1424,100,0,1.5.4,0','GUILD');w:Advance(5) end
 local p=waypoints[#waypoints]
 H.Check('GuildMap 1.5.4 creates a pin for the War Command player',p and p.name=='Grom Warcry' and p.mapID==1424 and math.abs(p.x-X)<0.001 and p.class=='WARRIOR' and p.level==60,p and p.name)
 H.Check('it raises no low-health warning',alerts==0,alerts)
 mine.env.KWC.TacticalMap.Set('share',false);w:Advance(15)
 H.Check('its own code removes the pin when sharing stops',removed[#removed]=='Grom Warcry',tostring(removed[#removed]))
 H.Check('no errors on either side',#mine.errors==0 and #other.errors==0,tostring(mine.errors[1] or other.errors[1]))
else print('GuildMap 1.5.4 receiver not run: set KWC_GM154_DIR') end

if omdir then
 local w,mine,other=stage()
 local env=other.env
 env.tremove,env.tinsert,env.wipe=table.remove,table.insert,function(x) for k in pairs(x) do x[k]=nil end;return x end
 env.strsplit=function(sep,s,max) local out={};local from=1;while max==nil or #out<max-1 do local at=s:find(sep,from,true);if not at then break end;out[#out+1]=s:sub(from,at-1);from=at+1 end;out[#out+1]=s:sub(from);return unpack(out) end
 env.IsInInstance=function() return false end
 env.Enum.UIMapType={Cosmic=0,World=1,Continent=2,Zone=3,Dungeon=4,Micro=5,Orphan=6}
 local mod={defaults={},enabled=true,IsStitched=function() return false end,ToWorld=function(_,x,y) return x,y end}
 local listeners={}
 local frame=env.CreateFrame('Frame')
 frame:SetScript('OnEvent',function(_,event,...) for _,fn in ipairs(listeners[event] or {}) do fn(nil,event,...) end end)
 local ns={Client='Forever',L=setmetatable({},{__index=function(_,k) return k end}),MapStitch={WORLD=947,Rect=function() return 0,1,0,1 end,IsBuilt=function() return false end},
  GetModule=function() return mod end,RegisterEvent=function(_,event,fn) if event=='CHAT_MSG_ADDON' then frame:RegisterEvent(event);listeners[event]=listeners[event] or {};table.insert(listeners[event],fn) end end,
  Safe={IsSecret=function() return false end,Value=function(v) return v end,
   Call=function(fn,...) if type(fn)~='function' then return end;local ok,a,b=pcall(fn,...);if ok then return a,b end end,XY=function(p) return p.x,p.y end}}
 local chunk=assert(loadfile(omdir..'/Map/Friends.lua'));setfenv(chunk,env);chunk('OpenMap',ns)
 mod.db={friends=true,guild=true,friendsShare=true,shareAsked=true}
 mod:SetupFriends({HookScript=function() end,IsShown=function() return false end})
 w:Advance(90)
 local u,v=mod.FriendPlace('Grom Warcry')
 H.Check("OpenMap's own receiver knows where the War Command player is",u and math.abs(u-X)<0.001 and math.abs(v-Y)<0.001,tostring(u)..' '..tostring(other.errors[1]))
 mine.env.KWC.TacticalMap.Set('share',false);w:Advance(15)
 H.Check('and forgets it when sharing stops',mod.FriendPlace('Grom Warcry')==nil,tostring(mod.FriendPlace('Grom Warcry')))
 H.Check('no errors on either side',#mine.errors==0 and #other.errors==0,tostring(mine.errors[1] or other.errors[1]))
else print('OpenMap receiver not run: set KWC_OPENMAP_DIR') end
os.exit(H.Summary('tactical_interop_ref') and 0 or 1)
