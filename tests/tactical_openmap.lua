-- OpenMap interoperability: receiving its location messages, leaving its markers
-- alone where it draws them, and placing KWC markers on its continuous map. With
-- KWC_OPENMAP_DIR set to an extracted OpenMap folder, its own sharing code is the sender.
local H=dofile('tests/harness/wow.lua')
local w=H.World()
w:AddMember({name='Grom Warcry',rank=1,guid='Player-1-0000000B'})
w:AddMember({name='Ash Ember',rank=3,guid='Player-1-0000000A'})
w:AddMember({name='Lok Tar Ogar',rank=3,guid='Player-1-0000000D'})
local function boot(name,prepare)
 local c=w:Client(name,{saved={KWCDB={settings={tutorialSeen=true,tacticalMap={share=false}}}}});c.mapID,c.mapX,c.mapY=1424,0.4,0.5
 if prepare then prepare(c) end
 w:LoadAddon(c,'KeepersWarCommand');c.env.UIParent:SetSize(1920,1080);w:Login(c);w:Advance(10);return c
end
local viewer=boot('Grom Warcry');w:Advance(10)
local K=viewer.env.KWC;local T,C=K.TacticalMap,K.TacticalCompat
local function fire(msg,sender,channel) w:Fire(viewer,'CHAT_MSG_ADDON','OpenMapLoc',msg,channel or 'GUILD',sender or 'Ash Ember') end
local function rows() return T.Snapshot() end
local function stats() return T.Stats().OpenMapLoc end
H.Check('the OpenMap prefix is registered without OpenMap installed',viewer.prefixes.OpenMapLoc==true and C.Enabled('openmap'))

fire('L1\t1424\t0.4200\t0.5100\tWARRIOR\t60')
local r=rows()[1]
H.Check('a position is accepted',r and r.source=='openmap' and r.map==1424 and math.abs(r.x-0.42)<1e-6 and r.ttl==150,r and r.source)
w:Advance(145);local alive=#rows()==1;w:Advance(10)
H.Check('it expires on OpenMap\'s own 150 second rule',alive and #rows()==0)
fire('L1\t1424\t0.4200\t0.5100\t\t0');H.Check('a message without a class is still a position',#rows()==1)
w:Advance(2);fire('L0');H.Check('"stopped sharing" removes the marker at once',#rows()==0)
for _,msg in ipairs({'H1','H2','H1\tv0.8.14\tForever','V1\tv0.8.14\tForever'}) do w:Advance(2);fire(msg) end
H.Check('greetings and version notes are ignored, not treated as errors',#rows()==0 and (stats().reasons['greeting or version message (no position)'] or 0)==4)
for _,bad in ipairs({'','L1','L1\t1424\t0.4','L1\t1424\t1.4\t0.5\tMAGE\t60','L1\t1424\t-0.1\t0.5\tMAGE\t60','L1\t0\t0.4\t0.5\tMAGE\t60',
 'L1\tx\t0.4\t0.5\tMAGE\t60','L1\t1424\t0.4\t0.5\tmage\t60','L1\t1424\t0.4\t0.5\tMAGE\tabc','L1\t1424\t0.4\t0.5\tMAGE\t60\textra',
 'L1 1424 0.4 0.5 MAGE 60','L0\tx','L1\t1424\t0.0000\t0.0000\tMAGE\t60',string.rep('L',300),'L1\t99999999\t0.4\t0.5\tMAGE\t60'}) do w:Advance(2);fire(bad) end
H.Check('malformed and out-of-range messages place nobody',#rows()==0 and #viewer.errors==0,viewer.errors[1])
w:Advance(2);fire('L1\t1424\t0.4\t0.5\tMAGE\t60','Random Outsider');fire('L1\t1424\t0.4\t0.5\tMAGE\t60','Ash Ember','WHISPER')
fire('L1\t1424\t0.4\t0.5\tMAGE\t60','Grom Warcry')
H.Check('non-members, whispers and your own echo are ignored',#rows()==0)
w:Advance(2);fire('L1\t1424\t0.3000\t0.3000\tMAGE\t60','Lok Tar Ogar')
H.Check('multiword Forever names are matched',#rows()==1 and rows()[1].name:find('Lok Tar Ogar',1,true)~=nil)
w:Advance(2);w:Fire(viewer,'CHAT_MSG_ADDON','GML1','1424|0.3100|0.3100|MAGE|60','GUILD','Lok Tar Ogar')
H.Check('one marker per member across add-ons',#rows()==1 and rows()[1].source=='gml')
w:Advance(160)

-- Markers on the game map and on OpenMap's continuous map
local map=viewer.env.CreateFrame('Frame','WorldMapFrame',viewer.env.UIParent);local canvas=viewer.env.CreateFrame('Frame',nil,map)
canvas.width,canvas.height=1000,600;canvas.scale=1;canvas.GetScale=function(self) return self.scale end
map.GetCanvas=function() return canvas end;local viewed=1424;map.GetMapID=function() return viewed end;map:Show();viewer.env.WorldMapFrame=map
viewer.env.CreateVector2D=function(x,y) return {x=x,y=y} end
viewer.env.C_Map.GetWorldPosFromMapPos=function(id,v) if id==1424 then return 0,{x=-1000-v.y*500,y=200+v.x*500} end end
local R=T
local function pins() local list={};for _,f in ipairs(R.Pools.world) do if f:IsShown() then list[#list+1]=f end end;return list end
local stitched,callbacks=false,{}
local asked
viewer.env.OpenMapAPI={IsStitched=function() return stitched end,ArtTopLevel=function() return 5000 end,
 CanvasFromWorldPos=function(continent,x,y) asked={continent,x,y};if continent==0 then return 1.35,-0.20 end end,
 RegisterCallback=function(_,event,fn) callbacks[event]=fn end}
w:Fire(viewer,'ADDON_LOADED','OpenMap')
H.Check('KWC listens for OpenMap view changes',callbacks.OpenMap_ViewChanged~=nil and callbacks.OpenMap_StitchedChanged~=nil)
fire('L1\t1424\t0.4000\t0.5000\tMAGE\t60');R.Render()
local f=pins()[1];local _,_,_,px,py=f:GetPoint()
H.Check('on the game map the marker is placed as usual',#pins()==1 and math.abs(px-400)<0.5 and math.abs(py+300)<0.5 and f.level<5000)
stitched=true;R.Render();f=pins()[1];_,_,_,px,py=f:GetPoint()
H.Check('on the continuous map it uses OpenMap\'s position, even beyond the zone',#pins()==1 and math.abs(px-1350)<0.5 and math.abs(py-120)<0.5,tostring(px)..' '..tostring(py))
H.Check('the world position handed over is the game\'s own',asked and asked[1]==0 and math.abs(asked[2]+1250)<0.01 and math.abs(asked[3]-400)<0.01)
H.Check('the marker sits above OpenMap\'s art',f.level>5000,f.level)
viewer.env.OpenMapAPI.CanvasFromWorldPos=function() return nil end;R.Render()
H.Check('a place OpenMap cannot show draws nothing',#pins()==0)
viewer.env.OpenMapAPI.CanvasFromWorldPos=function() error('broken') end;R.Render();w:Advance(1)
H.Check('an OpenMap error draws nothing and raises nothing',#pins()==0 and #viewer.errors==0,viewer.errors[1])
viewer.env.OpenMapAPI.CanvasFromWorldPos=function() return 0.5,0.5 end

-- With OpenMap installed, its own dots are not doubled
viewer.env.C_AddOns={IsAddOnLoaded=function(n) return n=='OpenMap' end}
viewer.env.OpenMapDB={worldmap={guild=true}}
w:Advance(2);fire('L1	1424	0.4000	0.5000	MAGE	60')
R.Render();H.Check('a member OpenMap draws is left to OpenMap on its map',#pins()==0)
viewer.env.OpenMapDB.worldmap.guild=false;R.Render();H.Check('with its guild dots off, KWC draws the member',#pins()==1)
viewer.env.OpenMapDB.worldmap.guild=true;stitched=false;R.Render()
H.Check('on the game map, which OpenMap does not mark, KWC draws the member',#pins()==1)

-- OpenMap's own sharing code as the sender
local dir=os.getenv('KWC_OPENMAP_DIR')
if dir then
 local sender=boot('Lok Tar Ogar');w:Advance(160)
 viewer.env.OpenMapAPI,viewer.env.C_AddOns,viewer.env.OpenMapDB=nil,nil,nil
 local env=sender.env
 env.tremove,env.tinsert,env.wipe=table.remove,table.insert,function(t) for k in pairs(t) do t[k]=nil end;return t end
 env.strsplit=function(sep,s,max) local out={};local from=1;while max==nil or #out<max-1 do local at=s:find(sep,from,true);if not at then break end;out[#out+1]=s:sub(from,at-1);from=at+1 end;out[#out+1]=s:sub(from);return unpack(out) end
 env.IsInInstance=function() return false end
 local mod={defaults={},enabled=true,IsStitched=function() return false end}
 local ns={Client='Forever',L=setmetatable({},{__index=function(_,k) return k end}),MapStitch={WORLD=947,Rect=function() return 0,1,0,1 end,IsBuilt=function() return false end},
  GetModule=function() return mod end,RegisterEvent=function() end,
  Safe={IsSecret=function() return false end,Value=function(v) return v end,
   Call=function(fn,...) if type(fn)~='function' then return end;local ok,a,b=pcall(fn,...);if ok then return a,b end end,
   XY=function(p) return p.x,p.y end}}
 local chunk=assert(loadfile(dir..'/Map/Friends.lua'));setfenv(chunk,env);chunk('OpenMap',ns)
 mod.db={friends=true,guild=true,friendsShare=true,shareAsked=true}
 local heard={};local send=env.C_ChatInfo.SendAddonMessage
 env.C_ChatInfo.SendAddonMessage=function(p,msg,channel,...) if p=='OpenMapLoc' then heard[#heard+1]={msg,channel} end;return send(p,msg,channel,...) end
 sender.mapX,sender.mapY=0.62,0.33
 mod:SetupFriends({HookScript=function() end,IsShown=function() return false end})
 -- The map's update ticker needs a real frame parent; sharing runs from its own timer.
 w:Advance(20)
 local got=rows()[1]
 H.Check('OpenMap\'s own sharing code is received and placed',got and got.source=='openmap' and math.abs(got.x-0.62)<1e-4 and math.abs(got.y-0.33)<1e-4,
  (heard[1] and heard[1][1] or 'nothing sent')..' / '..tostring(sender.errors[1]))
 mod.db.friendsShare=false;mod.RefreshFriends();w:Advance(10)
 H.Check('its own "stopped sharing" message removes the marker',#rows()==0,heard[#heard] and heard[#heard][1])
 H.Check('OpenMap ran without errors',#sender.errors==0,sender.errors[1])
else
 print('OpenMap reference not run: set KWC_OPENMAP_DIR')
end
local sentOther=false;for _,m in ipairs(w.bus) do if m.from==viewer and m.prefix=='OpenMapLoc' then sentOther=true end end
H.Check('nothing is ever sent on OpenMap\'s prefix',not sentOther)
H.Check('no Lua errors',#viewer.errors==0,viewer.errors[1])
os.exit(H.Summary('tactical_openmap') and 0 or 1)
