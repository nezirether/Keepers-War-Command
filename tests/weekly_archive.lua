-- Historical weekly rankings expose retained guild observations without implying a complete census.
local H=dofile('tests/harness/wow.lua')
local now=1799020800 -- Monday 2027-01-04 00:00 UTC
local current='2027-W01'
local previous='2026-W52'
local older='2026-W51'
local w=H.World({now=now,guildName='Keepers of Trogdor'})
w:AddMember({name='Ash Ember',rank=3,guid='Player-1-0000000A'})
w:AddMember({name='Grom Warcry',rank=3,guid='Player-1-0000000B'})
w:AddMember({name='Thorn Iron',rank=3,guid='Player-1-0000000C'})
local c=w:Client('Ash Ember');w:LoadAddon(c,'KeepersWarCommand');w:Login(c)
local P=c.env.KWC.PvP
c.env.KWCDB.pvp={
 ['Ash Ember']={weeklyWorld={[current]=2,[previous]=12,[older]=7,['2027-W02']=900},weeklyWorldAtByWeek={[current]=now,[previous]=now-604800,[older]=now-1209600}},
 ['Grom Warcry']={weeklyWorld={[previous]=12,[older]=4},weeklyWorldAtByWeek={[previous]=now-604800,[older]=now-1209600}},
 ['Other Guild Member']={weeklyWorld={[previous]=999},weeklyWorldAtByWeek={[previous]=now-604800}},
}
local periods=P.AvailableWeeklyPeriods()
H.Check('archive lists available periods newest first and excludes future cache keys',periods[1] and periods[1].week==current and periods[1].current and periods[2] and periods[2].week==previous and periods[2].archived and periods[#periods].week==older and #periods==3)
local info=P.WeeklyInfo(previous)
H.Check('archived period clearly states observations are incomplete and unbackfilled',info and info.archived and info.complete==false and info.backfill==false and info.historicalNote and info.historicalNote:find('no claim of a complete guild census',1,true))
local rows=P.WeeklyRankings(previous)
H.Check('archived standings include only currently verified guild members',#rows==3 and rows[1].name=='Ash Ember' and rows[1].value==12 and rows[2].name=='Grom Warcry' and rows[2].value==12 and rows[3].status=='Awaiting Stats')
H.Check('archived rows disclose partial data and retain their selected week',rows[1].archived and rows[1].status=='Partial' and rows[1].week==previous and rows[1].baselineKnown==false)
H.Check('current weekly ranking API remains backward compatible',P.WeeklyRankings()[1].week==current and P.WeeklyInfo().week==current)
H.Check('invalid or future archive requests fail closed',P.WeeklyRankings('2027-W02')[1]==nil and P.WeeklyRankings('2026-W99')[1]==nil and P.WeeklyInfo('2027-W02')==nil)
H.Check('archive query does not mutate saved PvP records',c.env.KWCDB.pvp['Ash Ember'].weeklyWorld[previous]==12 and c.env.KWCDB.pvp['Other Guild Member'].weeklyWorld[previous]==999)
local merged=P.Merge({weeklyWorld={[previous]=10},weeklyWorldAtByWeek={[previous]=now-1209600}},{weeklyWorld={[previous]=12},weeklyWorldAtByWeek={[previous]=now-604800}})
H.Check('verified alias merges keep the larger weekly total and newest period timestamp',merged.weeklyWorld[previous]==12 and merged.weeklyWorldAtByWeek[previous]==now-604800)
local sanitized=P.Merge({weeklyWorldAtByWeek={[previous]='corrupt'}},{weeklyWorldAtByWeek={[previous]=now-604800}})
H.Check('alias merge replaces malformed archive timestamps safely',sanitized.weeklyWorldAtByWeek[previous]==now-604800)
H.Check('weekly archive load produces no Lua errors',#c.errors==0,tostring(c.errors[1]))
os.exit(H.Summary('weekly_archive') and 0 or 1)
