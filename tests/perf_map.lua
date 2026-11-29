-- Tactical Map cost with every member sharing: traffic, delay of urgent guild
-- messages, queue depth, and per-client drawing and receiving cost.
-- usage: lua tests/perf_map.lua [addon dir] [sizes] [external]
-- Standing rule: measure 10 and 25 clients; add 50 only for a significant
-- networking change. Larger sizes are refused.
-- With 'external', one guildmate without War Command uses all five other map add-ons.
local H=dofile('tests/harness/wow.lua')
local ADDON=arg[1] or 'KeepersWarCommand'
local sizes={};for n in (arg[2] or '10,25'):gmatch('%d+') do assert(tonumber(n)<=50,'sizes above 50 are not run (standing rule)');sizes[#sizes+1]=tonumber(n) end
local failures=0
local external=arg[3]=='external'
local function check(name,ok,detail) print((ok and 'PASS ' or 'FAIL ')..name..(detail and ('  ['..tostring(detail)..']') or ''));if not ok then failures=failures+1 end end
local function run(size,sharing)
 local w=H.World()
 if external then w:AddMember({name='Other Mapper',rank=3,guid='Player-1-0000EEEE'}) end
 for i=1,size do w:AddMember({name=('Scout %03d'):format(i),rank=i==1 and 1 or 3,guid=('Player-1-%08X'):format(500+i)}) end
 local clients={}
 for i=1,size do
  local c=w:Client(('Scout %03d'):format(i),{saved={KWCDB={settings={tutorialSeen=true,tacticalMap={share=sharing,interopDisclosed=true}}}}})
  c.mapID,c.mapX,c.mapY=1424,0.05+(i%90)/100,0.5;w:LoadAddon(c,ADDON);w:Login(c);clients[i]=c
 end
 w:Advance(90)
 local total=0
 local MAP={KWCTMAP1=true,GuildMapEx1=true,OpenMapLoc=true,GML1=true,RATL_GMAP=true,GuildMap=true}
 for _,c in ipairs(clients) do local f=c.env.C_ChatInfo.SendAddonMessage;c.env.C_ChatInfo.SendAddonMessage=function(p,...) if MAP[p] then total=total+1 end;return f(p,...) end end
 local peak,waits,step=0,{},0
 local function move(seconds)
  for _=1,seconds do
   step=step+1
   for i,c in ipairs(clients) do c.mapX=0.05+(i%90)/100+(step%4)*0.004 end
   if external and step%5==0 then
    for _,c in ipairs(clients) do
     for prefix,msg in pairs({GuildMapEx1='Other Mapper,Member,60,MAGE,Orc,0.300,0.300,1424,100,0,1.5.4,0',OpenMapLoc='L1	1424	0.3000	0.3000	MAGE	60',
       GML1='1424|0.3000|0.3000|MAGE|60',RATL_GMAP='1;1424;0.30000;0.30000',GuildMap='1424:0.300:0.300'}) do w:Fire(c,'CHAT_MSG_ADDON',prefix,msg,'GUILD','Other Mapper') end
    end
   end
   w:Advance(1)
   for _,c in ipairs(clients) do local q=c.env.KWC.Net.Status();if q>peak then peak=q end end
  end
 end
 move(30);local startTotal,startStep=total,step
 -- An urgent bounty from a sharing member, three times.
 for round=1,3 do
  local from,to=clients[round+1],clients[size-round]
  local target='Urgent Target '..round
  from.env.KWC.Operations.AddBounty(target,{target=target,location='',reason='',reward=''})
  local arrived
  for second=1,60 do
   move(1)
   for _,b in ipairs(to.env.KWCDB.bounties) do if b.details and b.details.target==target then arrived=arrived or second end end
   if arrived then break end
  end
  waits[#waits+1]=arrived or 999
  move(10)
 end
 move(60)
 local drops,errors=0,0
 for _,c in ipairs(clients) do local _,_,_,d=c.env.KWC.Net.Status();drops=drops+d;errors=errors+#c.errors end
 return {w=w,clients=clients,rate=(total-startTotal)/(step-startStep),peak=peak,waits=waits,drops=drops,errors=errors}
end
local function cost(r)
 local viewer=r.clients[1];local T=viewer.env.KWC.TacticalMap
 viewer.env.UIParent:SetSize(1920,1080)
 local map=viewer.env.CreateFrame('Frame','WorldMapFrame',viewer.env.UIParent);local canvas=viewer.env.CreateFrame('Frame',nil,map)
 canvas.width,canvas.height,canvas.scale=1000,600,1;canvas.GetScale=function(self) return self.scale end
 map.GetCanvas=function() return canvas end;map.GetMapID=function() return 1424 end;map:Show();viewer.env.WorldMapFrame=map
 T.Render()
 local rows=#T.Snapshot()
 collectgarbage('collect');collectgarbage('stop')
 local kb=collectgarbage('count');for _=1,200 do T.Render() end
 local alloc=(collectgarbage('count')-kb)/200;collectgarbage('restart')
 local start=os.clock();for _=1,500 do T.Render() end
 local ms=(os.clock()-start)*1000/500
 -- Cost to this client of one received position, through every listener.
 start=os.clock()
 for i=1,5000 do r.w:Fire(viewer,'CHAT_MSG_ADDON','KWCTMAP1',('P;1424;%d;5000;%d'):format(1000+i%8000,math.floor(r.w.now)),'GUILD',r.clients[2+i%(#r.clients-1)].name) end
 return rows,ms,alloc,(os.clock()-start)*1000/5000
end
print(('%-6s %-8s %9s %11s %6s %6s | %5s %10s %10s %10s'):format('guild','sharing','map msg/s','bounty (s)','peak q','drops','rows','render ms','KB/render','recv ms'))
for _,size in ipairs(sizes) do
 local off=run(size,false);local on=run(size,true)
 local rows,ms,alloc,recv=cost(on)
 local function waits(r) return table.concat(r.waits,'/') end
 print(('%-6d %-8s %9.2f %11s %6d %6d |'):format(size,'off',off.rate,waits(off),off.peak,off.drops))
 print(('%-6d %-8s %9.2f %11s %6d %6d | %5d %10.3f %10.1f %10.4f'):format(size,'on',on.rate,waits(on),on.peak,on.drops,rows,ms,alloc,recv))
 local worstOn,worstOff=math.max(unpack(on.waits)),math.max(unpack(off.waits))
 check(size..' sharing members: urgent bounties are delayed by no more than 2 extra seconds',worstOn<=worstOff+2 and worstOn<=15,worstOn..'s against '..worstOff..'s')
 check(size..' sharing members: nothing is dropped and no Lua errors',on.drops==0 and on.errors==0,on.drops..' drops, '..on.errors..' errors')
 check(size..' sharing members: map traffic stays within one message per member per '..(external and '2s' or '8s'),on.rate<=size/(external and 2 or 8)+0.5,on.rate)
 collectgarbage('collect')
end
print('perf_map: '..failures..' failed')
os.exit(failures==0 and 0 or 1)
