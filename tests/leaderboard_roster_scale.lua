-- Large guild ranking uses one verified roster index, not repeated roster scans.
local H=dofile('tests/harness/wow.lua')
local count=1200
local w=H.World({now=1795000000,guildName='Keepers of Trogdor'})
for i=1,count do
 w:AddMember({name=('Member %04d'):format(i),rank=3,guid=('Player-1-%08X'):format(i)})
end
local c=w:Client('Member 0001')
w:LoadAddon(c,'KeepersWarCommand');w:Login(c)
local rosterReads=0
local getRosterInfo=c.env.GetGuildRosterInfo
c.env.GetGuildRosterInfo=function(i) rosterReads=rosterReads+1;return getRosterInfo(i) end
local records={}
for i=1,count do
 local name=('Member %04d'):format(i)
 records[name]={honor={available=true,lifetime=count-i+1,lastRead=w.now}}
end
c.env.KWCDB.pvp=records
local rows=c.env.KWC.PvP.Rankings('lifetime')
H.Check('all 1,200 verified guild members retain leaderboard rows',#rows==count and rows[1].name=='Member 0001' and rows[count].name=='Member 1200')
H.Check('ranking builds one roster index instead of quadratic lookups',rosterReads<=count+2,
 'roster reads='..rosterReads..' expected at most '..(count+2))
H.Check('leaderboard query does not mutate retained score records',records['Member 0001'].honor.lifetime==count and records['Member 1200'].honor.lifetime==1)
H.Check('large roster query produces no runtime errors',#c.errors==0,tostring(c.errors[1]))
os.exit(H.Summary('leaderboard_roster_scale') and 0 or 1)
