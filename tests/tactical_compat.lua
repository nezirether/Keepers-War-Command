-- Receive-only compatibility with other guild map add-ons. With KWC_REF_DIR set
-- to a folder holding the extracted reference add-ons, their own code also runs
-- (sandboxed) as senders beside a KWC viewer. Without it that part is skipped.
local H=dofile('tests/harness/wow.lua')
local w=H.World()
w:AddMember({name='Grom Warcry',rank=1,guid='Player-1-0000000B'})
w:AddMember({name='Ash Ember',rank=3,guid='Player-1-0000000A'})
w:AddMember({name='Lok Tar Ogar',rank=3,guid='Player-1-0000000D'})
local function boot(name)
 local c=w:Client(name);c.mapID,c.mapX,c.mapY=1424,0.4,0.5
 w:LoadAddon(c,'KeepersWarCommand');c.env.UIParent:SetSize(1920,1080);w:Login(c);w:Advance(10);return c
end
local viewer=boot('Grom Warcry');w:Advance(10)
local K=viewer.env.KWC;local T,C=K.TacticalMap,K.TacticalCompat
-- The viewer shares nothing of their own here, so any KWC position sent would be someone else's.
T.Set('share',false);w:Advance(10)
local sentPrefixes={}
local send=viewer.env.C_ChatInfo.SendAddonMessage
viewer.env.C_ChatInfo.SendAddonMessage=function(prefix,...) sentPrefixes[prefix]=(sentPrefixes[prefix] or 0)+1;return send(prefix,...) end
local function fire(prefix,msg,sender,channel) w:Fire(viewer,'CHAT_MSG_ADDON',prefix,msg,channel or 'GUILD',sender or 'Ash Ember') end
local function rows() return T.Snapshot() end
local function one() local r=rows();return #r==1 and r[1] or nil end
local function expire() w:Advance(80) end

H.Check('validated sources are built in and the unvalidated one is not used',C.Enabled('openmap') and C.Enabled('gmex') and C.Enabled('gml') and C.Enabled('ratl') and C.Enabled('guildmap') and not C.Enabled('pgmap') and C.SetEnabled==nil)
local cases={
 {'gml','GML1','1424|0.4200|0.5100|WARRIOR|60',30},
 {'gml','GML1','1424|0.4200|0.5100|WARRIOR|60|Sentry Hill',30},
 {'ratl','RATL_GMAP','1;1424;0.42000;0.51000',75},
 {'guildmap','GuildMap','1424:0.420:0.510',25},
}
for _,case in ipairs(cases) do
 expire();fire(case[2],case[3])
 local r=one()
 H.Check(case[1]..' position is accepted: '..case[3],r~=nil and r.source==case[1] and r.map==1424 and math.abs(r.x-0.42)<1e-6 and math.abs(r.y-0.51)<1e-6 and r.ttl==case[4],r and r.source)
 w:Advance(case[4]-2);local alive=one()~=nil;w:Advance(4)
 H.Check(case[1]..' expires on its own '..case[4]..'s timer',alive and #rows()==0)
end
-- Malformed input
expire()
local bad={GML1={'','1424|0.4|0.5','1424|1.4|0.5|WARRIOR|60','1424|-0.1|0.5|WARRIOR|60','x|0.4|0.5|WARRIOR|60','1424|0.4.4|0.5|WARRIOR|60','1424|0.4|0.5|warrior|60',
  '9999999|0.4|0.5|WARRIOR|60','1424|0.4|0.5|WARRIOR|abc',string.rep('1',300),'1424|nan|0.5|WARRIOR|60','1424|1e-3|0.5|WARRIOR|60'},
 RATL_GMAP={'','2;1424;0.4;0.5','1;1424;0.4','1;1424;2;0.5','1;1424;-1;0.5','1;0;0.4;0.5','1;1424;0.4;0.5;extra','off'},
 GuildMap={'','1424:0.4','1424:1.4:0.5','1424:0.4:0.5:9','a:0.4:0.5','1424:-0.4:0.5'},
 PGMAP={'','V2|0.4|0.5|Westfall|60|WARRIOR|0','V1|0.4|0.5|Westfall|60|WARRIOR|7'}}
for prefix,list in pairs(bad) do
 for _,msg in ipairs(list) do fire(prefix,msg,'Lok Tar Ogar');w:Advance(2) end
end
H.Check('malformed and out-of-range packets place nobody and raise no error',#rows()==0 and #viewer.errors==0,viewer.errors[1])
fire('GML1','1424|0.4200|0.5100|WARRIOR|60','Random Outsider');fire('GML1','1424|0.4200|0.5100|WARRIOR|60','Ash Ember','PARTY')
fire('RATL_GMAP','1;1424;0.4;0.5','Ash Ember','RAID');fire('GuildMap','1424:0.4:0.5','Ash Ember','WHISPER');fire('GML1','1424|0.4|0.5|WARRIOR|60','Grom Warcry')
H.Check('non-members, other channels and your own echo are ignored',#rows()==0,#rows())
fire('GML1','1424|0.0000|0.0000|WARRIOR|60')
H.Check('the 0,0 corner is never drawn',#rows()==0)
-- Names, deduplication and precedence
fire('GML1','1424|0.3000|0.3000|WARRIOR|60','Lok Tar Ogar')
H.Check('multiword character names are preserved',one()~=nil and one().name:find('Lok Tar Ogar',1,true)~=nil,one() and one().name)
w:Advance(2);fire('RATL_GMAP','1;1424;0.31;0.31','Lok Tar Ogar');w:Advance(2);fire('GuildMap','1424:0.320:0.320','Lok Tar Ogar')
H.Check('one marker per member: the newest source wins',#rows()==1 and one().source=='guildmap',#rows())
local ash=boot('Lok Tar Ogar');w:Advance(10);ash.env.KWC.TacticalMap.Set('share',true);ash.mapX=0.6;w:Advance(15)
H.Check('a KWC position takes precedence over other sources',#rows()==1 and one().source=='kwc',one() and one().source)
w:Advance(2);fire('GML1','1424|0.9000|0.9000|WARRIOR|60','Lok Tar Ogar')
H.Check('and is not replaced by a later third-party packet',one().source=='kwc')
ash.env.KWC.TacticalMap.Set('share',false);w:Advance(8);fire('GML1','1424|0.9000|0.9000|WARRIOR|60','Lok Tar Ogar')
H.Check('when KWC sharing stops, another live source still applies',one()~=nil and one().source=='gml')
w:Drop(ash);expire()
-- Rate limit and withdrawal
fire('GML1','1424|0.2000|0.2000|WARRIOR|60');fire('GML1','1424|0.8000|0.8000|WARRIOR|60')
H.Check('bursts from one source are rate limited',math.abs(one().x-0.2)<1e-6)
expire();fire('RATL_GMAP','1;1424;0.5;0.5');w:Advance(2);fire('RATL_GMAP','OFF')
H.Check('an off message removes the marker at once',#rows()==0)
w:Advance(2);fire('RATL_GMAP','1;1424;0.5;0.5');w:Advance(2);fire('RATL_GMAP','1;1424;-1;-1')
H.Check('an unavailable-position message removes it',#rows()==0)
w:Advance(2);fire('GML1','1424|0.5|0.5|MAGE|60');w:Advance(2);fire('RATL_GMAP','OFF')
H.Check('one source withdrawing does not remove another',#rows()==1 and one().source=='gml')
-- Pedro GuildMap stays unused until its mapping is validated; its decoder is still checked.
expire();fire('PGMAP','V1|0.4|0.5|Westfall|60|WARRIOR|0')
H.Check('unvalidated positions are never placed',#rows()==0 and T.Stats().PGMAP.accepted==0)
-- Toggles, eligibility, guild changes
expire();fire('GML1','1424|0.5|0.5|MAGE|60')
-- Settings saved by earlier builds cannot switch reception off.
viewer.env.KWCDB.settings.tacticalMap={share=false,compat={gml=false,ratl=false,guildmap=false,gmex=false},hideGroup=false,hideOther=false}
T.Migrate()
local saved=viewer.env.KWCDB.settings.tacticalMap
H.Check('old per-add-on and duplicate switches are removed',saved.compat==nil and saved.hideOther==nil and saved.hideGroup==nil and C.Enabled('gml'))
w:Advance(2);fire('GML1','1424|0.5|0.5|MAGE|60');H.Check('and reception works with them gone',#rows()==1)
viewer.env.KWCDB.settings.tacticalMap={enabled=false,share=true,shareGuild='4242',world=true,mini=true};T.Migrate()
local m=viewer.env.KWCDB.settings.tacticalMap
H.Check('a disabled map migrates to hidden and not sharing',m.enabled==nil and m.world==false and m.mini==false and m.share==false and m.shareGuild==nil and not T.Settings().share)
T.Set('world',true);T.Set('mini',true);w:Advance(2);fire('GML1','1424|0.5|0.5|MAGE|60')
viewer.instance='raid';w:Fire(viewer,'PLAYER_ENTERING_WORLD');w:Advance(2)
H.Check('no third-party marker exists inside an instance',#rows()==0)
fire('GML1','1424|0.5|0.5|MAGE|60');viewer.instance=nil;w:Fire(viewer,'PLAYER_ENTERING_WORLD');w:Advance(8)
H.Check('positions heard inside are not kept',#rows()==0)
fire('GML1','1424|0.5|0.5|MAGE|60');viewer.guildID=999;w:Fire(viewer,'PLAYER_GUILD_UPDATE');w:Fire(viewer,'GUILD_ROSTER_UPDATE');w:Advance(2)
H.Check('a guild change clears other-add-on positions',#rows()==0)
viewer.guildID=nil;w:Fire(viewer,'PLAYER_GUILD_UPDATE');w:Fire(viewer,'GUILD_ROSTER_UPDATE');w:Advance(20)
-- Installed alongside
expire()
viewer.env.C_AddOns={IsAddOnLoaded=function(name) return name=='GuildMapLite' end}
local frame=viewer.env.CreateFrame('Frame','WorldMapFrame',viewer.env.UIParent);local canvas=viewer.env.CreateFrame('Frame',nil,frame);canvas.width,canvas.height=1000,600
frame.GetCanvas=function() return canvas end;frame.GetMapID=function() return 1424 end;frame:Show();viewer.env.WorldMapFrame=frame
fire('GML1','1424|0.5|0.5|MAGE|60');local R=viewer.env.KWC.TacticalMap;R.Render()
local function drawn() local n=0;for _,f in ipairs(R.Pools.world) do if f:IsShown() then n=n+1 end end;return n end
H.Check('a member another installed map draws is not drawn twice',drawn()==0 and one().elsewhere[1]=='gml',drawn())
viewer.env.GuildMapLiteDB={enabled=false,minimapEnabled=false};R.Render()
H.Check('if that add-on has its markers off, KWC draws the member',drawn()==1,drawn())
viewer.env.GuildMapLiteDB=nil;viewer.env.C_AddOns=nil;R.Render();H.Check('and without that add-on',drawn()==1)
H.Check('nothing was ever sent on another add-on\'s prefix',not sentPrefixes.GML1 and not sentPrefixes.RATL_GMAP and not sentPrefixes.GuildMap and not sentPrefixes.PGMAP)
H.Check('no third-party position was passed on',not sentPrefixes.KWCTMAP1,sentPrefixes.KWCTMAP1)
local function saved(t,seen) if type(t)~='table' or seen[t] then return false end;seen[t]=true
 for k,v in pairs(t) do if k=='x' and type(v)=='number' and math.abs(v-0.5)<1e-9 then return true end;if saved(v,seen) then return true end end;return false end
H.Check('nothing from other add-ons is saved',not saved(viewer.env.KWCDB.settings,{}))
-- Congestion does not matter for receiving
local status=K.Net.Status;K.Net.Status=function() return 99,0,0,0,0,0 end;expire();fire('GuildMap','1424:0.250:0.250')
H.Check('receiving is unaffected by a busy send queue',one()~=nil);K.Net.Status=status
W=K.WarRoom2;W.Show('settings');w:Advance(1)
local card=W.pages.settings.map
H.Check('Settings offers no per-add-on switches',card.sources==nil and #card.switches==6)
H.Check('no Lua errors',#viewer.errors==0,viewer.errors[1])

-- The reference add-ons' own code, as senders.
local ref=os.getenv('KWC_REF_DIR')
if ref then
 local function sandbox(c)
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
 local list={{'gml','GuildMapLite-1.2.1/GuildMapLite','GML1'},{'ratl','GuildMatesLocation-1.2.1/GuildmateMap','RATL_GMAP'},
  {'guildmap','GuildMap-3.2.0/GuildMap','GuildMap'},{'pgmap','GuildMap-1.0.0-forever/GuildMap','PGMAP'}}
 for _,entry in ipairs(list) do
  local wr=H.World()
  wr:AddMember({name='Grom Warcry',rank=1,guid='Player-1-0000000B'});wr:AddMember({name='Ash Ember',rank=3,guid='Player-1-0000000A'})
  local mine=wr:Client('Grom Warcry');mine.mapID,mine.mapX,mine.mapY=1424,0.4,0.5;wr:LoadAddon(mine,'KeepersWarCommand');wr:Login(mine);wr:Advance(15)
  local other=wr:Client('Ash Ember');other.mapID,other.mapX,other.mapY=1424,0.33,0.44;sandbox(other)
  local count=0
  local original=other.env.C_ChatInfo.SendAddonMessage
  other.env.C_ChatInfo.SendAddonMessage=function(prefix,...) if prefix==entry[3] then count=count+1 end;return original(prefix,...) end
  -- One private table shared by the add-on's files, as the client provides.
  other.ns={}
  local ok,err=pcall(function() wr:LoadAddon(other,ref..'/'..entry[2]);wr:Login(other);wr:Advance(60) end)
  mine.env.C_Map.GetMapInfo=function(id) if id==1436 then return {name='Westfall',parentMapID=947,mapType=3} elseif id==1424 then return {name='Hillsbrad Foothills',parentMapID=947,mapType=3} elseif id==947 then return {name='World',parentMapID=0,mapType=1} end end
  mine.env.C_Map.GetMapChildrenInfo=function() return {{mapID=1436,name='Westfall'}} end
  if ok then wr:Advance(40) end
  local heard=false;for _,r in ipairs(mine.env.KWC.TacticalMap.Snapshot()) do if r.source==entry[1] then heard=true end end
  print(('reference %s: loaded=%s, messages sent=%d, KWC showed it=%s, its errors=%d%s'):format(entry[2],tostring(ok),count,tostring(heard),#other.errors,
   ok and (other.errors[1] and ('  '..tostring(other.errors[1]):sub(1,120)) or '') or ('  '..tostring(err):sub(1,140))))
  H.Check('KWC runs cleanly beside '..entry[2],#mine.errors==0,mine.errors[1])
  if entry[1]=='pgmap' then H.Check('the unvalidated add-on is received but not placed',ok and count>0 and not heard,'sent '..count)
  else H.Check('KWC shows a position sent by '..entry[2],ok and heard,'sent '..count) end
 end
else
 print('reference add-ons not run: set KWC_REF_DIR')
end
os.exit(H.Summary('tactical_compat') and 0 or 1)
