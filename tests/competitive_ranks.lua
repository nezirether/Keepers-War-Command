-- KWC rank projection uses only positive verified World-HK rows and never saves.
local source={}
for i=1,130 do
 source[#source+1]={name=string.format('Player%03d',i),value=3000-i,status='Available'}
end
source[1].name='Zed'
source[2].name='Alpha'
source[2].value=source[1].value -- equal HK totals use canonical-name tie-break
source[#source+1]={name='Stale Positive',value=1,status='Stale'}
source[#source+1]={name='Zero',value=0,status='Available'}
source[#source+1]={name='Unknown',status='Awaiting Stats'}
source[#source+1]={name='Negative',value=-2,status='Available'}
source[#source+1]={name='NaN',value=0/0,status='Available'}
source[#source+1]={name='String Value',value='500',status='Available'}

local saved={schemaVersion=2,pvp={marker=true}}
KWCDB=saved
KWC={PvP={Rankings=function(metric)
 assert(metric=='world')
 return source
end}}
dofile('KeepersWarCommand/Engine/CompetitiveRanks.lua')

local rows,byName=KWC.PvP.CompetitiveRanks()
local function check(label,ok)
 if not ok then error('FAIL: '..label,2) end
 print('PASS: '..label)
end

check('positive World-HK rows rank before unranked and unknown',rows[1].name=='Alpha' and rows[2].name=='Zed')
check('equal HK totals break ties deterministically by name',byName.alpha.position==1 and byName.zed.position==2)
check('top five slot caps assign ranks 14 through 10',byName.alpha.rank==14 and byName.zed.rank==13
 and byName.player003.rank==12 and byName.player004.rank==11 and byName.player005.rank==10 and byName.player006.rank==9)
check('rank 9 has three slots and rank 8 has six',byName.player008.rank==9 and byName.player009.rank==8 and byName.player014.rank==8 and byName.player015.rank==7)
check('rank 7, 6, 5, 4 and 3 boundaries',byName.player023.rank==7 and byName.player024.rank==6 and byName.player036.rank==5 and byName.player051.rank==4 and byName.player071.rank==3)
check('rank 2 has 30 slots and rank 1 is unlimited',byName.player096.rank==2 and byName.player125.rank==2 and byName.player126.rank==1 and byName['stale positive'].rank==1)
check('zero is unranked and unknown data is distinct',byName.zero.rankStatus=='unranked' and byName.zero.rank==nil and byName.unknown.rankStatus=='unknown' and byName.unknown.rank==nil)
check('malformed scores stay unknown and cannot earn a rank',byName.negative.rankStatus=='unknown' and byName.nan.rankStatus=='unknown' and byName['string value'].rankStatus=='unknown')
check('stale verified source remains explicitly marked stale',byName['stale positive'].rankStatus=='ranked' and byName['stale positive'].dataStatus=='Stale')
check('projection does not mutate source rows or saved data',source[1].rank==nil and KWCDB.schemaVersion==2 and KWCDB.pvp.marker)

os.exit(0)
