KWC={}
dofile('KeepersWarCommand/Engine/FactionBoard/Protocol.lua')
local P=KWC.FactionBoard.Protocol
local assertions=0
local function check(ok,message)
 assertions=assertions+1
 assert(ok,message or ('assertion '..assertions))
end

local now=P.WEEK_ANCHOR+48*P.WEEK_SECONDS+86400
local week=assert(P.WeekNumber(now))
local scope={realm='Emerald Dream',faction='Alliance',week=week,ownSender='Local Scout-Emerald Dream'}
local base={realm=scope.realm,faction=scope.faction,week=week}
local packets={
 {type='H',digest='digest_A1',bountyCount=4,weeklyCount=12},
 {type='B',id='origin-123:4',rev=2,target='Enemy Scout',targetRealm='Emerald Dream',race='Orc',class='Warrior',level=60,reward='100 gold',expiresAt=now+P.MAX_BOUNTY_AGE},
 {type='P',bountyId='origin-123:4',rev=1,amount=100},
 {type='C',bountyId='origin-123:4',rev=1},
 {type='S',bountyId='origin-123:4',rev=3,state='received'},
 {type='W',player='Friend-Emerald Dream',scoreWeek=week-1,baselineAt=now-100,delta=450},
 {type='G',guild='Keepers of Trogdor',scoreWeek=week,sum=1500,reporters=5},
}
local wires={}
for _,body in ipairs(packets) do
 local packet={type=body.type,realm=base.realm,faction=base.faction,week=base.week}
 for k,v in pairs(body) do packet[k]=v end
 local wire,err=P.Encode(packet,now)
 check(type(wire)=='string' and #wire<=P.MAX_BYTES,err or 'encode failed')
 local decoded,why=P.Decode(wire,scope,'Reporter-Emerald Dream',now)
 check(type(decoded)=='table',why or 'decode failed')
 check(decoded.sender=='Reporter-Emerald Dream','transport sender was not authoritative')
 check(decoded.type==packet.type and decoded.realm==packet.realm and decoded.faction==packet.faction and decoded.week==packet.week,'header round trip')
 for k,v in pairs(body) do check(decoded[k]==v,'field round trip: '..k) end
 check(P.Encode(decoded,now)==nil,'transport-supplied sender must never be encoded')
 wires[#wires+1]=wire
end

local function rejected(wire,expectedScope,sender)
 local ok,value=pcall(P.Decode,wire,expectedScope or scope,sender or 'Other Scout-Emerald Dream',now)
 check(ok,'decoder threw on malformed input')
 check(value==nil,'malformed packet was accepted')
end
rejected('0|Emerald Dream|Alliance|'..week..'|H;x;0;0')
rejected('1|Emerald Dream|Alliance|'..week..'|Z;x')
rejected('1|Emerald Dream|Alliance|'..week..'|H;x;0')
rejected('1|Emerald Dream|Alliance|'..(week-1)..'|H;x;0;0')
rejected(wires[1],{realm='Other Realm',faction='Alliance',week=week,ownSender=scope.ownSender})
rejected(wires[1],{realm=scope.realm,faction='Horde',week=week,ownSender=scope.ownSender})
rejected(wires[1],scope,scope.ownSender)
rejected(wires[1]..string.char(0))
rejected(string.rep('x',P.MAX_BYTES+1))
rejected('1|Emerald Dream|Alliance|'..week..'|H;bad|digest;0;0')
rejected('1|Emerald Dream|Alliance|'..week..'|H;bad;0;0;extra')
rejected('1|Emerald Dream|Alliance|'..week..'|H;bad;00;0')
rejected('1|Emerald Dream|Alliance|'..week..'|H;bad;0;0'..string.char(127))
rejected(wires[2],scope,'bad;sender')

local invalid={}
for k,v in pairs(packets[2]) do invalid[k]=v end
invalid.realm=base.realm;invalid.faction=base.faction;invalid.week=week;invalid.target='Bad\nName'
check(P.Encode(invalid,now)==nil,'control character accepted')
invalid.target='x';invalid.privateBounty=true
check(P.Encode(invalid,now)==nil,'non-whitelisted private field accepted')
invalid.privateBounty=nil;invalid.sender='Forged-Player'
check(P.Encode(invalid,now)==nil,'sender field accepted from payload builder')
invalid.sender=nil;invalid.expiresAt=now-1
check(P.Encode(invalid,now)==nil,'expired bounty encoded')
invalid.expiresAt=now+P.MAX_BOUNTY_AGE+1
check(P.Encode(invalid,now)==nil,'overlong bounty encoded')
local oversized={type='B',realm=string.rep('R',32),faction='Alliance',week=week,id=string.rep('i',48),rev=2,
 target=string.rep('t',48),targetRealm=string.rep('r',32),race=string.rep('R',16),class=string.rep('C',16),
 level=60,reward=string.rep('g',24),expiresAt=now+100}
local largeWire,largeError=P.Encode(oversized,now)
check(type(largeWire)=='string' and #largeWire==254,largeError or 'maximum valid bounty packet should fit below 255 bytes')
local stale={type='W',realm=base.realm,faction=base.faction,week=week,player='Friend',scoreWeek=week-2,baselineAt=now-100,delta=1}
check(P.Encode(stale,now)==nil,'stale weekly score encoded')

local cache=assert(P.NewReplayCache(16,300))
local bounty=assert(P.Decode(wires[2],scope,'Poster-Emerald Dream',now))
check(cache.Observe(bounty,now),'first bounty revision rejected')
local ok,why=cache.Observe(bounty,now+1)
check(not ok and why=='duplicate','duplicate bounty revision accepted')
local newer={};for k,v in pairs(bounty) do newer[k]=v end;newer.rev=3
check(cache.Observe(newer,now+2),'higher original-poster revision rejected')
local staleRev={};for k,v in pairs(bounty) do staleRev[k]=v end;staleRev.rev=1
ok,why=cache.Observe(staleRev,now+3)
check(not ok and why=='stale revision','stale revision accepted')
local takeover={};for k,v in pairs(newer) do takeover[k]=v end;takeover.sender='Other Poster-Emerald Dream';takeover.rev=4
ok,why=cache.Observe(takeover,now+4)
check(not ok and why=='original sender mismatch','poster identity takeover accepted')
local pledge=assert(P.Decode(wires[3],scope,'Pledger One-Emerald Dream',now))
check(cache.Observe(pledge,now+5),'first pledge rejected')
local samePledge,pledgeWhy=cache.Observe(pledge,now+6)
check(not samePledge and pledgeWhy=='duplicate','duplicate pledge accepted')
local otherPledge={};for k,v in pairs(pledge) do otherPledge[k]=v end;otherPledge.sender='Pledger Two-Emerald Dream'
check(cache.Observe(otherPledge,now+7),'independent pledger was deduplicated against another sender')

local weeklyA=assert(P.Decode(wires[6],scope,'Reporter A-Emerald Dream',now))
local weeklyB={};for k,v in pairs(weeklyA) do weeklyB[k]=v end;weeklyB.sender='Reporter B-Emerald Dream'
local interleaved=assert(P.NewReplayCache(16,300))
check(interleaved.Observe(weeklyA,now),'weekly report from sender A rejected')
check(interleaved.Observe(weeklyB,now+1),'weekly report from sender B rejected')
local duplicateB,duplicateWhy=interleaved.Observe(weeklyB,now+2)
check(not duplicateB and duplicateWhy=='duplicate','second sender weekly replay accepted')
weeklyB.delta=weeklyB.delta-1
local staleB,staleWhy=interleaved.Observe(weeklyB,now+3)
check(not staleB and staleWhy=='stale revision','second sender lower weekly score accepted')
weeklyA.delta=weeklyA.delta+1
check(interleaved.Observe(weeklyA,now+4),'sender B changed sender A weekly revision')

local guildA=assert(P.Decode(wires[7],scope,'Reporter A-Emerald Dream',now))
local guildB={};for k,v in pairs(guildA) do guildB[k]=v end;guildB.sender='Reporter B-Emerald Dream'
local guildCache=assert(P.NewReplayCache(16,300))
check(guildCache.Observe(guildA,now),'guild report from sender A rejected')
check(guildCache.Observe(guildB,now+1),'guild report from sender B rejected')
local duplicateGuild,guildWhy=guildCache.Observe(guildB,now+2)
check(not duplicateGuild and guildWhy=='duplicate','second sender guild replay accepted')
guildB.sum=guildB.sum-1
local staleGuild,guildStaleWhy=guildCache.Observe(guildB,now+3)
check(not staleGuild and guildStaleWhy=='stale revision','second sender lower guild score accepted')

local bounded=assert(P.NewReplayCache(2,300))
local function bPacket(id)
 local p={type='B',realm=base.realm,faction=base.faction,week=week,id=id,rev=1,target='Target',targetRealm=base.realm,
  race='Orc',class='Warrior',level=60,reward='none',expiresAt=now+100,sender='Poster-Emerald Dream'}
 return p
end
check(bounded.Observe(bPacket('one'),now),'cache insert one')
check(bounded.Observe(bPacket('two'),now+1),'cache insert two')
check(bounded.Observe(bPacket('three'),now+2),'cache insert three')
check(bounded.Size()==2,'replay cache exceeded configured bound')

-- Deterministic binary fuzz: malformed inputs must be rejected without throws.
local state=0x13f00d
local function rand(max)
 state=(state*1103515245+12345)%2147483648
 return state%max
end
local rejectedCount=0
for iteration=1,3000 do
 local length=rand(301)
 local bytes={}
 for i=1,length do bytes[i]=string.char(rand(256)) end
 local ok,value=pcall(P.Decode,table.concat(bytes),scope,'Fuzzer-Emerald Dream',now)
 check(ok,'binary fuzz threw at iteration '..iteration)
 if value==nil then rejectedCount=rejectedCount+1 else
  check(#table.concat(bytes)<=P.MAX_BYTES,'fuzzer accepted oversize packet')
  check(value.sender=='Fuzzer-Emerald Dream' and value.realm==scope.realm and value.faction==scope.faction and value.week==week,
   'fuzzer accepted invalid decoded envelope')
 end
end
check(rejectedCount>2990,'binary fuzz rejection rate unexpectedly low')

-- Byte-level mutation fuzz of each valid packet, including separators and controls.
local replacements={string.char(0),string.char(31),string.char(127),';','|','X'}
local mutationCount=0
for _,wire in ipairs(wires) do
 for at=1,#wire do
  for _,replacement in ipairs(replacements) do
   local mutated=string.sub(wire,1,at-1)..replacement..string.sub(wire,at+1)
   local ok,value=pcall(P.Decode,mutated,scope,'Fuzzer-Emerald Dream',now)
   check(ok,'mutation fuzz threw')
   if value==nil then mutationCount=mutationCount+1 else
    check(#mutated<=P.MAX_BYTES and value.sender=='Fuzzer-Emerald Dream','mutation created invalid accepted packet')
   end
  end
 end
end
check(mutationCount>100,'mutation corpus did not reject malformed variants')
print(('faction_board_protocol: %d assertions, %d binary rejects, %d mutated packets rejected'):format(assertions,rejectedCount,mutationCount))
