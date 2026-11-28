-- The live failure: guildmates running GuildMap 1.5.4 (prefix GuildMapEx1) must
-- appear through KWC with that add-on absent from this client. Also checks marker
-- layering, minimap and projection fallbacks and the debug report. With
-- KWC_GM154_DIR set, GuildMap 1.5.4's own code also runs as the sender.
local H=dofile('tests/harness/wow.lua')
local w=H.World()
w:AddMember({name='Nez Dankdabs',rank=1,guid='Player-1-0000000B'})
w:AddMember({name='Ash Ember',rank=3,guid='Player-1-0000000A'})
w:AddMember({name='Lok Tar Ogar',rank=3,guid='Player-1-0000000D'})
local c=w:Client('Nez Dankdabs');c.mapID,c.mapX,c.mapY=1424,0.40,0.50
local registered={}
local reg=c.env.C_ChatInfo.RegisterAddonMessagePrefix
c.env.C_ChatInfo.RegisterAddonMessagePrefix=function(p,...) registered[p]=true;if reg then return reg(p,...) end end
w:LoadAddon(c,'KeepersWarCommand');c.env.UIParent:SetSize(1920,1080);w:Login(c);w:Advance(20)
local K=c.env.KWC;local T,C=K.TacticalMap,K.TacticalCompat
local function fire(msg,sender,channel) w:Fire(c,'CHAT_MSG_ADDON','GuildMapEx1',msg,channel or 'GUILD',sender or 'Ash Ember') end
local function rows() return T.Snapshot() end
local function reasons() local s=T.Stats().GuildMapEx1;local out={};for r,n in pairs(s and s.reasons or {}) do out[#out+1]=n..'x '..r end;return table.concat(out,'; ') end

H.Check('no external map add-on is loaded',c.env.GuildMap==nil)
H.Check('KWC registers every map prefix itself',registered.GuildMapEx1 and registered.GML1 and registered.RATL_GMAP and registered.GuildMap and registered.KWCTMAP1 and not registered.PGMAP)
H.Check('GuildMap 1.5 reception is on by default',C.Enabled('gmex'))
local full='Ash Ember,Officer, Raids,60,WARRIOR,Night Elf,0.420,0.510,1424,100,0,1.5.4,0'
fire(full)
H.Check('the exact 12-field message is accepted, with a comma in the rank',#rows()==1 and rows()[1].source=='gmex' and math.abs(rows()[1].x-0.42)<1e-6 and rows()[1].map==1424,reasons())
w:Advance(5);fire('Lok Tar Ogar,Member,12,MAGE,Troll,0.100,0.200,1424,100,2','Lok Tar Ogar')
H.Check('a 10-field message and a three-word name work',#rows()==2,reasons())
w:Advance(25);H.Check('markers expire 20 seconds after the last message',#rows()==0)
fire(full);w:Advance(2);fire('Ash Ember,Officer,60,STEALTH,Night Elf,0.000,0.000,0,100,0,1.5.4,0')
H.Check('a stealth message removes the marker',#rows()==0)
w:Advance(2);fire(full);w:Advance(2);fire('Ash Ember,Officer,60,STEALTH,Night Elf,0,0,0,100,0')
H.Check('so does the short unavailable form',#rows()==0)
w:Advance(2);fire(full);w:Advance(2);fire('Ash Ember,Officer,60,ROGUE,Night Elf,0.000,0.000,1458,100,0,1.5.4,0')
H.Check('zero coordinates are a privacy signal',#rows()==0)
w:Advance(2)
fire('Lok Tar Ogar,Member,60,MAGE,Troll,0.5,0.5,1424,100,0,1.5.4,0','Ash Ember')
H.Check('a message naming someone else is refused',#rows()==0 and reasons():find('does not match the sender',1,true)~=nil,reasons())
for _,bad in ipairs({'','Ash Ember','Ash Ember,r,60,WARRIOR,x,1.4,0.5,1424,1,0','Ash Ember,r,60,WARRIOR,x,0.5,0.5,abc,1,0','Ash Ember,r,x,WARRIOR,x,0.5,0.5,1424,1,0',
 'Ash Ember,r,60,warrior,x,0.5,0.5,1424,1,0',string.rep('a,',200)}) do w:Advance(2);fire(bad) end
fire(full,'Outsider Person');fire(full,'Ash Ember','PARTY')
H.Check('malformed, outsider and wrong-channel messages are refused without errors',#rows()==0 and #c.errors==0,c.errors[1])
w:Advance(2);fire(full,'Ash Ember-'..(c.env.GetNormalizedRealmName and c.env.GetNormalizedRealmName() or ''))
H.Check('a realm-qualified sender resolves to the same member',#rows()==1,reasons())
-- A roster that still shows the sender offline must not hide a live broadcast.
w:Advance(30);w:Member('Ash Ember').online=false;w:Fire(c,'GUILD_ROSTER_UPDATE');w:Advance(2);fire(full)
H.Check('a stale offline roster flag does not reject a live message',#rows()==1,reasons())
w:Member('Ash Ember').online=true
-- Duplicates across protocols
w:Advance(2);w:Fire(c,'CHAT_MSG_ADDON','GML1','1424|0.4300|0.5100|WARRIOR|60','GUILD','Ash Ember')
H.Check('one marker per member across protocols',#rows()==1)

-- World map: markers above the map art
local map=c.env.CreateFrame('Frame','WorldMapFrame',c.env.UIParent);local canvas=c.env.CreateFrame('Frame',nil,map)
canvas.width,canvas.height=1000,600;canvas.level=5
map.GetCanvas=function() return canvas end;map.GetMapID=function() return 1424 end;map:Show();c.env.WorldMapFrame=map
local R=c.env.KWC.TacticalMap
R.Render()
local pin=R.Pools.world[1]
H.Check('a world marker is drawn well above the canvas art',pin~=nil and pin:IsShown() and pin.level>=canvas.level+2000,pin and pin.level)
map.GetPinFrameLevelsManager=function() return {GetValidFrameLevel=function(_,kind) assert(kind=='PIN_FRAME_LEVEL_GROUP_MEMBER');return 4100 end} end
R.Render();H.Check('the map\'s own pin level is used when offered',pin.level==4100,pin.level)
-- Minimap without the modern APIs
c.env.C_Minimap=nil;c.env.C_Map.GetMapWorldSize=nil
c.env.C_Map.GetWorldPosFromMapPos=function(_,v) local x,y=v.x,v.y;return 0,{x=1000-y*1000,y=2000-x*2000} end
c.env.CreateVector2D=function(x,y) return {x=x,y=y} end
c.env.Minimap.GetZoom=function() return 0 end;c.env.GetPlayerFacing=function() return 0 end
w:Advance(2);fire('Ash Ember,r,60,WARRIOR,x,0.420,0.510,1424,100,0');R.Render()
H.Check('the minimap works from world positions and zoom level alone',R.Diagnostics.mini==1,R.Diagnostics.miniState)
local mp=R.Pools.mini[1];local _,_,_,mx,my=mp:GetPoint()
H.Check('minimap offset has the right direction and scale',math.abs(mx-(0.02*2000/233.335)*70)<1 and math.abs(my+(0.01*1000/233.335)*70)<1,tostring(mx)..' '..tostring(my))
R.Set('world',false);R.Render();H.Check('minimap works with the world map off',R.Diagnostics.world==0 and R.Diagnostics.mini==1)
R.Set('world',true);R.Set('mini',false);R.Render();H.Check('world map works with the minimap off',R.Diagnostics.world==1 and R.Diagnostics.mini==0)
R.Set('mini',true)
c.env.C_Map.GetMapRectOnMap=nil
c.env.C_Map.GetMapPosFromWorldPos=function(_,pos,viewed) return viewed,{x=0.25,y=0.75} end
local x,y=R.Project(1424,0.5,0.5,947)
H.Check('continent projection falls back to world coordinates',x==0.25 and y==0.75,tostring(x))
-- Debug report and command
w:Advance(2);fire(full);R.Render()
local report=R.DebugReport()
for _,need in ipairs({'Engine loaded: yes','Renderer loaded: yes','GuildMapEx1 (GuildMap 1.5) |','Receiving blocked: no','Active guildmate positions: 1',
 'World map markers: 1 (drawing','Minimap markers: 1','does not match the sender','Ash Ember | ','Client APIs:','Other map add-ons loaded: none','share=false'}) do
 H.Check('debug report includes: '..need,report:find(need,1,true)~=nil,need)
end
c.env.SlashCmdList.KWCTACTICALMAP('debug')
H.Check('/kwcmap debug opens the copyable report without flooding chat',#c.errors==0 and table.concat(c.printed,'\n'):find('report opened',1,true)~=nil and not table.concat(c.printed,'\n'):find('Active guildmate positions',1,true),c.errors[1])
c.instance='party';w:Fire(c,'PLAYER_ENTERING_WORLD');w:Advance(2);fire(full)
H.Check('the report explains an instance pause',R.DebugReport():find('not in the confirmed open world',1,true)~=nil and #rows()==0)
c.instance=nil;w:Fire(c,'PLAYER_ENTERING_WORLD');w:Advance(5)
c.env.C_AddOns={IsAddOnLoaded=function(n) return n=='GuildMap' end,GetAddOnMetadata=function() return '1.5.4' end}
c.env.GuildMapDB={toggleIcons=true,toggleMMIcons=false};w:Advance(2);fire(full);R.Render()
H.Check('beside GuildMap, only the surface it draws is left to it',R.Diagnostics.world==0 and R.Diagnostics.mini==1,R.Diagnostics.world..' '..R.Diagnostics.mini)
c.env.GuildMapDB.toggleIcons=false;R.Render();H.Check('with its icons off KWC draws both',R.Diagnostics.world==1 and R.Diagnostics.mini==1)
c.env.C_AddOns=nil;c.env.GuildMapDB=nil

-- GuildMap 1.5.4's own code sending to a KWC client that does not have it.
local dir=os.getenv('KWC_GM154_DIR')
if dir then
 local g=H.World()
 g:AddMember({name='Nez Dankdabs',rank=1,guid='Player-1-0000000B'});g:AddMember({name='Ash Ember',rank=3,guid='Player-1-0000000A'})
 local mine=g:Client('Nez Dankdabs');mine.mapID,mine.mapX,mine.mapY=1424,0.4,0.5;g:LoadAddon(mine,'KeepersWarCommand');g:Login(mine);g:Advance(20)
 local other=g:Client('Ash Ember');other.mapID,other.mapX,other.mapY=1424,0.33,0.44
 local env=other.env
 env.io,env.dofile,env.loadfile,env.require,env.package,env.debug,env.loadstring,env.load,env.module=false,false,false,false,false,false,false,false,false
 env.os={time=os.time,date=os.date,clock=os.clock}
 local any={};any.__index=function(t,k) local v=setmetatable({},any);rawset(t,k,v);return v end;any.__call=function() return setmetatable({},any) end
 setmetatable(env,{__index=function(_,k) local v=_G[k];if v~=nil then return v end
  if k=='LibStub' or k=='Krowi_WorldMapButtons' then return nil end end})
 env.C_Map.GetPlayerMapPosition=function() return {x=other.mapX,y=other.mapY,GetXY=function() return other.mapX,other.mapY end} end
 env.C_Map.GetMapInfo=function() return {name='Hillsbrad Foothills'} end
 env.UnitName=function(_,full) if full then return 'Ash','Ember' end;return 'Ash' end
 env.UnitClass=function() return 'Warrior','WARRIOR' end;env.UnitRace=function() return 'Night Elf' end;env.UnitLevel=function() return 60 end
 env.UnitHealth=function() return 100 end;env.UnitHealthMax=function() return 100 end;env.UnitIsDeadOrGhost=function() return false end
 env.GetBuildInfo=function() return '1.60.1','1','x',16001 end
 env.strsplit=env.strsplit or function(sep,text) local out={};for part in (text..sep):gmatch('(.-)'..sep) do out[#out+1]=part end;return unpack(out) end
 local sent,samples=0,{}
 local original=env.C_ChatInfo.SendAddonMessage
 env.C_ChatInfo.SendAddonMessage=function(prefix,msg,...) if prefix=='GuildMapEx1' then sent=sent+1;samples[#samples+1]=msg end;return original(prefix,msg,...) end
 -- Load only the file that defines the protocol; its interface libraries are not needed to send.
 local source=assert(io.open(dir..'/GuildMap.lua','rb')):read('*a')
 local mw=assert(io.open(dir..'/GuildMapMW.lua','rb')):read('*a')
 local function extract(text,from,to) local a=text:find(from,1,true);local b=text:find(to,a,true);assert(a and b,from);return text:sub(a,b-1) end
 local program=table.concat({
  "ADDON_PREFIX='GuildMapEx1';local toc=16001;local playerRank='Member';GuildMap={};GuildMapDB={stealth=false};guild_map_version='1.5.4';guild_map_is_dueling=0;currentLayer=0",
  "local lastSentPosition={x=0,y=0,mapID=0};local movementThreshold=0.005;local maxTimeBetweenUpdate=4;timeSinceLastUpdate=99",
  "function CalculateDistance(a,b,c,d) return math.sqrt((a-c)^2+(b-d)^2) end;function BoolToText(v) return v and 'true' or 'false' end",
  "function guild_map_fix_healthpercent(h) return h end",
  extract(source,'function GuildMap:SendGuildPosition(st)','-- Gestion des événements'),
  "function GM154Send(stealth) local message=GuildMap:SendGuildPosition(stealth);if message then C_ChatInfo.SendAddonMessage(ADDON_PREFIX,message,'GUILD') end end"},'\n')
 local chunk=assert(loadstring(program,'GuildMap154'));setfenv(chunk,env);chunk()
 local ok,err=pcall(env.GM154Send);g:Advance(3)
 local r=mine.env.KWC.TacticalMap.Snapshot()
 print('GuildMap 1.5.4 own send code: ok='..tostring(ok)..' sent='..sent..' sample='..tostring(samples[1])..(err and (' '..tostring(err)) or ''))
 H.Check('GuildMap 1.5.4\'s own message appears in KWC',ok and sent>=1 and #r==1 and r[1].source=='gmex' and math.abs(r[1].x-0.33)<0.001,#r)
 env.GM154Send(true);g:Advance(3)
 H.Check('its stealth message removes the marker',#mine.env.KWC.TacticalMap.Snapshot()==0,tostring(samples[#samples]))
 H.Check('KWC stays error free',#mine.errors==0,mine.errors[1])
else print('GuildMap 1.5.4 code not run: set KWC_GM154_DIR') end
os.exit(H.Summary('tactical_live') and 0 or 1)
