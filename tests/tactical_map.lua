-- Tactical Map across simulated clients: default sharing, privacy, network behaviour,
-- eligibility, expiry, malformed input, markers, projection and settings.
local H=dofile('tests/harness/wow.lua')
local w=H.World()
w:AddMember({name='Grom Warcry',rank=1,guid='Player-1-0000000B'})
w:AddMember({name='Ash Ember',rank=3,guid='Player-1-0000000A'})
w:AddMember({name='Lok Tar',rank=3,guid='Player-1-0000000D'})
local function boot(name,saved)
 local c=w:Client(name,{saved=saved});c.mapID,c.mapX,c.mapY=1424,0.40,0.50
 w:LoadAddon(c,'KeepersWarCommand');c.env.UIParent:SetSize(1920,1080);w:Login(c);w:Advance(10);return c
end
local grom,ash,lok=boot('Grom Warcry'),boot('Ash Ember'),boot('Lok Tar')
w:Advance(30)
local function T(c) return c.env.KWC.TacticalMap end
local sent={}
local send=grom.env.C_ChatInfo.SendAddonMessage
grom.env.C_ChatInfo.SendAddonMessage=function(prefix,msg,channel,target)
 if prefix=='KWCTMAP1' then sent[#sent+1]={msg=msg,channel=channel,at=w.now} end
 return send(prefix,msg,channel,target)
end
local function count(c) return #T(c).Snapshot() end

local s=T(grom).Settings()
H.Check('sharing and display are on by default',s.share and s.world and s.mini and not s.names and not s.deaths)
for _,c in ipairs({grom,ash,lok}) do T(c).Set('share',false) end;w:Advance(10)
local quiet=#sent;w:Advance(60)
H.Check('nothing is sent after switching off',#sent==quiet and count(ash)==0,#sent-quiet)
H.Check('switching back on is accepted',T(grom).Set('share',true) and T(grom).Settings().share)
w:Advance(12)
H.Check('guildmates see the shared position',count(ash)==1 and count(lok)==1 and math.abs(T(ash).Snapshot()[1].x-0.4)<0.001,count(ash))
H.Check('only the guild channel is used',#sent>0 and (function() for _,m in ipairs(sent) do if m.channel~='GUILD' then return false end end;return true end)())
H.Check('you never see your own marker',count(grom)==0)
local before=#sent;w:Advance(100)
local still=#sent-before
H.Check('standing still sends only keepalives',still>=3 and still<=5 and count(ash)==1,still)
before=#sent
for i=1,10 do grom.mapX=0.40+i*0.01;w:Advance(10) end
local moving=#sent-before
H.Check('moving sends at most one update per 8 seconds',moving>=8 and moving<=13,moving)
H.Check('movement reaches guildmates',math.abs(T(ash).Snapshot()[1].x-grom.mapX)<=0.011)

-- Busy queue: positions wait for other traffic.
local status=grom.env.KWC.Net.Status
grom.env.KWC.Net.Status=function() return 40,0,0,0,0,0 end
before=#sent;grom.mapX=0.7;w:Advance(30)
H.Check('no position is sent while the guild queue is busy',#sent==before and T(grom).Status().deferred>0,#sent-before)
grom.env.KWC.Net.Status=status;w:Advance(12)
H.Check('sending resumes when the queue is idle',#sent>before)

-- Nothing about positions is saved.
local function holds(t,depth,seen)
 seen=seen or {}
 if type(t)~='table' or seen[t] or depth>8 then return false end
 seen[t]=true
 for k,v in pairs(t) do
  if type(v)=='string' and v:find('^P;%d+;') then return true end
  if (k=='x' and type(v)=='number' and math.abs(v-grom.mapX)<0.02) then return true end
  if holds(v,depth+1,seen) then return true end
 end
 return false
end
H.Check('no coordinates are written to SavedVariables',not holds(ash.env.KWCDB,0) and not holds(grom.env.KWCDB,0))

-- Malformed, foreign, stale and forged input
local function fire(sender,msg,channel) w:Fire(lok,'CHAT_MSG_ADDON','KWCTMAP1',msg,channel or 'GUILD',sender) end
T(grom).Set('share',false);w:Advance(10)
H.Check('switching sharing off withdraws the marker',count(ash)==0 and count(lok)==0 and sent[#sent].msg:match('^X;%d+$')~=nil,sent[#sent].msg)
before=#sent;w:Advance(60);H.Check('and nothing more is sent',#sent==before)
local now=math.floor(w.now)
for _,bad in ipairs({'','P;1;2;3','P;1424;10000;5000;'..now,'P;1424;0;5000;'..now,'P;-1;10;10;'..now,'P;1424;10;10;'..(now-600),'P;1424;10;10;'..(now+600),
 'P;1424;10;10;'..now..';extra','X;abc',string.rep('P',200),'P;99999999999;10;10;'..now}) do fire('Ash Ember',bad) end
H.Check('malformed, stale and future packets are ignored',count(lok)==0 and #lok.errors==0,lok.errors[1])
fire('Stranger Danger','P;1424;4000;5000;'..now);fire('Ash Ember','P;1424;4000;5000;'..now,'PARTY');fire('Ash Ember','P;1424;4000;5000;'..now,'WHISPER')
H.Check('non-members and non-guild channels are ignored',count(lok)==0)
fire('Ash Ember','P;1424;4000;5000;'..now)
H.Check('a valid member packet is accepted',count(lok)==1)
fire('Ash Ember','P;1424;9000;5000;'..(now-5))
H.Check('an older packet cannot replace a newer one',math.abs(T(lok).Snapshot()[1].x-0.4)<0.001)
w:Advance(40)
H.Check('positions expire',count(lok)==0)

-- Eligibility: instances and loading
T(grom).Set('share',true);w:Advance(12);H.Check('sharing again works',count(ash)==1)
grom.instance='raid';w:Fire(grom,'ZONE_CHANGED_NEW_AREA');w:Fire(grom,'PLAYER_ENTERING_WORLD');before=#sent;w:Advance(60)
local positions=0;for i=before+1,#sent do if sent[i].msg:sub(1,1)=='P' then positions=positions+1 end end
H.Check('no position is shared inside an instance',positions==0 and count(ash)==0,positions)
ash.instance='party';w:Fire(ash,'PLAYER_ENTERING_WORLD');w:Advance(5)
H.Check('an instanced viewer shows no markers',count(ash)==0)
grom.instance=nil;ash.instance=nil;w:Fire(grom,'PLAYER_ENTERING_WORLD');w:Fire(ash,'PLAYER_ENTERING_WORLD');w:Advance(40)
H.Check('both resume in the open world',count(ash)==1,count(ash))

-- The choice to stop sharing follows the player between guilds
local function guild(id) grom.guildID=id;w:Fire(grom,'PLAYER_GUILD_UPDATE');w:Fire(grom,'GUILD_ROSTER_UPDATE') end
local function positionsSince(n) local p=0;for i=n+1,#sent do if sent[i].msg:sub(1,1)=='P' then p=p+1 end end;return p end
T(grom).Set('share',false);w:Advance(5);guild(999);before=#sent;w:Advance(60)
H.Check('switched off stays off in a new guild',positionsSince(before)==0 and T(grom).Settings().share==false,positionsSince(before))
T(grom).Set('share',true);before=#sent;w:Advance(40)
H.Check('switched on shares in the current guild',positionsSince(before)>0,positionsSince(before))
guild(nil);w:Advance(20)

-- Markers
T(grom).Set('share',true);w:Advance(15)
local viewer=ash
local map=viewer.env.CreateFrame('Frame','WorldMapFrame',viewer.env.UIParent);local canvas=viewer.env.CreateFrame('Frame',nil,map)
canvas.width,canvas.height=1000,600;canvas.scale=2;canvas.GetScale=function(self) return self.scale end
map.GetCanvas=function() return canvas end;local viewed=1424;map.GetMapID=function() return viewed end;map:Show();viewer.env.WorldMapFrame=map
local R=viewer.env.KWC.TacticalMap
R.Render()
local function shown(pool) local n=0;for _,f in ipairs(R.Pools[pool]) do if f:IsShown() then n=n+1 end end;return n end
local marker=R.Pools.world[1]
local _,_,_,px,py=marker:GetPoint()
H.Check('a world marker sits at the shared position',shown('world')==1 and math.abs(px-grom.mapX*1000)<1 and math.abs(py+grom.mapY*600)<1,tostring(px)..' '..tostring(py))
H.Check('marker size ignores map zoom',math.abs(marker.width-8)<0.01,marker.width)
for _=1,20 do R.Render() end
H.Check('markers are reused, not recreated or re-hidden',#R.Pools.world==1 and R.Pools.world[1]==marker and marker:IsShown())
viewed=1415
viewer.env.C_Map.GetMapRectOnMap=nil;R.Render()
H.Check('a continent view without the map rectangle API shows nothing there',shown('world')==0)
viewer.env.C_Map.GetMapRectOnMap=function(child,parent) if child==1424 and parent==1415 then return 0.2,0.4,0.5,0.7 end end
viewed=1416;R.Render();H.Check('an unrelated map shows nothing',shown('world')==0)
viewed=1415
local x,y=R.Project(1424,0.5,0.5,1417);H.Check('an unrelated projection fails closed',x==nil)
viewer.env.C_Map.GetMapRectOnMap=function() return 0.2,0.4,0.5,0.7 end
x,y=R.Project(1424,0.5,0.5,947)
H.Check('a continent position is projected into the zone rectangle',math.abs(x-0.3)<1e-6 and math.abs(y-0.6)<1e-6)
viewed=947;R.Render();H.Check('the marker appears on the continent map',shown('world')==1)
R.Set('classColor',false);R.Set('names',true);R.Set('size',1.5);R.Set('opacity',0.5);viewed=1424;R.Render()
H.Check('names, size and opacity apply',marker.label:IsShown() and math.abs(marker.width-12)<0.01 and marker.alpha<=0.5,marker.width)
R.Set('size',9);R.Set('opacity',-1)
H.Check('size and opacity stay in range',R.Settings().size==1.6 and R.Settings().opacity==0.3)
viewer.inGroup=true
viewer.env.UnitExists=function(unit) return unit=='party1' end
viewer.env.UnitFullName=function(unit) if unit=='party1' then return 'Grom Warcry','' end;return 'Ash Ember','' end
R.Render();H.Check('group members are not drawn twice',shown('world')==0)
R.Set('world',false);R.Render();H.Check('the world map toggle hides markers',shown('world')==0)
R.Set('world',true)
H.Check('there is no switch that stops reception',R.Set==nil or viewer.env.KWC.TacticalMap.Set('enabled',false)==false)
-- Own death layer
viewer.env.KWCDB.worldPvPDeaths={
 {victim='Ash Ember',map=1424,x=0.2,y=0.3,epoch=viewer.env.time()-60,at=viewer.env.date('%Y-%m-%d %H:%M')},
 {victim='Grom Warcry',map=1424,x=0.6,y=0.6,epoch=viewer.env.time()-60},
 {victim='Ash Ember',map=1424,x=0.7,y=0.7,epoch=viewer.env.time()-30*86400},
 {victim='Ash Ember',zone='Hillsbrad',epoch=viewer.env.time()-60}}
R.Render();H.Check('death markers are off by default',shown('death')==0)
R.Set('deaths',true);R.Render()
H.Check('only your own recent deaths with coordinates are drawn',shown('death')==1 and R.Pools.death[1].record.death==true and math.abs(R.Pools.death[1].record.x-0.2)<1e-6,shown('death'))

-- Settings and persistence
local W=grom.env.KWC.WarRoom2;W.Show('settings');w:Advance(1)
local card=W.pages.settings.map
H.Check('Settings has the Tactical Map controls',card~=nil and #card.switches==6 and card.miniSize~=nil and card.status:GetText():find('Sharing your location',1,true)~=nil,card and card.status:GetText())
card.switches[1].scripts.OnClick(card.switches[1]);w:Advance(2)
H.Check('the sharing switch turns sharing off',T(grom).Settings().share==false and grom.env.KWCDB.settings.tacticalMap.share==false)
local saved=w:Saved(grom,{'KWCDB'});w:Drop(grom);local again=boot('Grom Warcry',saved)
H.Check('the choice persists across reload without positions',T(again).Settings().share==false and again.env.KWCDB.settings.tacticalMap.shareGuild==nil)
local errors={};for _,c in ipairs(w.clients) do for _,e in ipairs(c.errors) do errors[#errors+1]=e end end
H.Check('no Lua errors',#errors==0,errors[1])

-- Large load simulation is opt-in; representative sync correctness is covered
-- by the small-client tactical and guild-sync suites in the standard gate.
if os.getenv('KWC_EXTENDED_PERF')=='1' then
 local big=H.World()
 for i=1,40 do big:AddMember({name=('Scout %02d'):format(i),rank=i==1 and 1 or 3,guid=('Player-1-%08X'):format(500+i)}) end
 local clients={}
 for i=1,40 do local c=big:Client(('Scout %02d'):format(i));c.mapID,c.mapX,c.mapY=1424,0.1+i/100,0.5;big:LoadAddon(c,'KeepersWarCommand');big:Login(c);clients[i]=c end
 big:Advance(60)
 local total=0
 for _,c in ipairs(clients) do local f=c.env.C_ChatInfo.SendAddonMessage;c.env.C_ChatInfo.SendAddonMessage=function(p,...) if p=='KWCTMAP1' then total=total+1 end;return f(p,...) end;c.env.KWC.TacticalMap.Set('share',true) end
 for step=1,30 do for i,c in ipairs(clients) do c.mapX=0.1+i/100+(step%2)*0.01 end;big:Advance(10) end
 local perClient=total/40
 H.Check('40 moving sharers: each sends no more than one update per 8s',perClient<=40 and perClient>10,perClient)
 print(('traffic: %d position messages from 40 sharing clients in 300s (%.2f per second guild-wide)'):format(total,total/300))
 local visible=#clients[1].env.KWC.TacticalMap.Snapshot()
 H.Check('every sharer is visible',visible==39,visible)
 local queued=0;for _,c in ipairs(clients) do queued=queued+c.env.KWC.Net.Status() end
 H.Check('queues stay short',queued<=80,queued)
end
os.exit(H.Summary('tactical_map') and 0 or 1)
