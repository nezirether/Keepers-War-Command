-- KWC 3.0 Guild Rivalries page against the K.Rivalries contract (issue #11).
local H=dofile('tests/harness/wow.lua')
local w=H.World()
w:AddMember({name='Ash Ember',rank=3,guid='Player-1-0000000A'})
local c=w:Client('Ash Ember')
w:LoadAddon(c,'KeepersWarCommand');w:Login(c);w:Advance(1)
local K=c.env.KWC;local V=K.V3;local R=V.Pages.Rivalries;local Sh=V.Shell
local now=c.env.time()

K.Rivalries=nil -- real engine now ships; simulate its absence
Sh.Show('rivalries')
H.Check('page registers and opens with no engine API: honest empty state',Sh.IsShown() and R.state.ok==false and R.state.total==0 and R.empty.text:find('not part of this build',1,true)~=nil)

local prio={}
local rows={
 {key='g1',name='Nightfall',kills=40,deaths=10,kd=4,members=6,lastSeen=now-3600,priority=false},
 {key='g2',name='Ironwolves',kills=12,deaths=0,members=3,lastSeen=now-20*86400,priority=false},
 {key='g3',name='Embers',kills=5,deaths=9,kd=5/9,members=2,lastSeen=now-60,priority=true},
}
local dossiers={g1={key='g1',name='Nightfall',kills=40,deaths=10,kd=4,firstSeen=now-86400*9,lastSeen=now-3600,priority=false,
 members={{name='Vexor',class='ROGUE',race='Orc',kills=3,deaths=1},{name='Kriel-Realm',class='MAGE',kills=1,deaths=0}},
 zones={{zone='Hillsbrad',count=20},{zone='Arathi',count=9}},hunters={{name='Ash Ember',kills=11}},unattributed={kills=4,deaths=2}}}
K.Rivalries={
 Status=function() return {available=true} end,
 List=function(view,q) local out={};for _,r in ipairs(rows) do if q=='' or r.name:lower():find(q:lower(),1,true) then out[#out+1]=r end end return out end,
 Dossier=function(key,view) return dossiers[key] end,
 SetPriority=function(key,on) prio[key]=on;for _,r in ipairs(rows) do if r.key==key then r.priority=on end end return true end,
}
R.selected=nil;R.query='';R.filter='all';Sh.Update()
H.Check('list renders guilds in contract order with K/D',R.state.ok and R.state.total==3 and R.rows[1].name.text=='Nightfall' and R.rows[1].value.text=='4.00')
H.Check('zero deaths show kills, not a ratio',R.rows[2].value.text=='12 kills, no deaths')
H.Check('first guild is selected and dossier shows observed totals',R.state.selected=='g1' and R.dossier.stats[1].value.text=='40' and R.dossier.stats[3].value.text=='4.00')
H.Check('dossier is labelled observed, not a roster',R.dossier.note.text:find('NOT A FULL ROSTER',1,true)~=nil)
H.Check('unknown affiliation is shown separately',R.dossier.body.text:find('Unknown guild (not counted here): 4 kills, 2 deaths',1,true)~=nil)
H.Check('zones and hunters listed',R.dossier.body.text:find('Hillsbrad (20)',1,true) and R.dossier.body.text:find('Ash Ember (11)',1,true))
H.Check('known members render with portraits',R.dossier.members[1].name.text=='Vexor' and R.dossier.members[1].portrait.state.class=='ROGUE' and R.dossier.members[3]:IsShown()==false)

R.filter='priority';Sh.Update()
H.Check('priority filter keeps only designated rivals',R.state.total==1 and R.rows[1].name.text=='* Embers')
R.filter='active';Sh.Update()
H.Check('active filter drops guilds not seen in 7 days',R.state.total==2)
R.filter='all';R.query='iron';Sh.Update()
H.Check('search filters by guild name',R.state.total==1)
R.query='zzz';Sh.Update()
H.Check('no match shows a filter empty state',R.state.total==0 and R.empty.text:find('match',1,true)~=nil)
R.query='';R.selected=nil;Sh.Update()

-- bounty links come from existing bounties only
K.Operations.AddBounty('Vexor',{target='Vexor',reward='50g'})
Sh.Update()
H.Check('active bounty on a known member is linked',R.state.bounties==1 and R.dossier.body.text:find('Active bounties on known members: 1',1,true)~=nil)

-- officer priority control is gated and calls the engine
K.IsOfficer=function() return false end;Sh.Update()
H.Check('priority button hidden for non-officers',R.dossier.priority:IsShown()==false)
K.IsOfficer=function() return true end;Sh.Update()
H.Check('priority button shown for officers',R.dossier.priority:IsShown()==true)
R.selected=rows[1];R:TogglePriority()
H.Check('priority toggle goes through K.Rivalries.SetPriority',prio.g1==true)


-- member standings mode: observed, kill-only, no fabricated deaths/assists/scores
local msSeen={}
K.Rivalries.Status=function() return {available=true} end
K.Rivalries.List=function() return rows end
K.Rivalries.MemberStandings=function(view,q,limit) msSeen={view,q,limit}
 return {{name='Ash Ember',kills=12,rivalGuilds=2,rivals={{key='g1',name='Nightfall',kills=9,lastSeen=now-60},{key='g3',name='Embers',kills=3}}},
  {name='Bram',kills=2,rivalGuilds=1,rivals={{key='g1',name='Nightfall',kills=2}}}} end
R.mode='members';R.view='lifetime';R.selected=nil;R.query='nigh';Sh.Update()
H.Check('members mode lists observed kills with a bounded search passed to the engine',R.state.mode=='members' and R.state.total==2 and msSeen[2]=='nigh' and msSeen[3]<=1200 and R.rows[1].value.text=='12 kills')
H.Check('member row names the top rival guild',R.rows[1].sub.text:find('Most against Nightfall (9)',1,true)~=nil and R.rows[1].sub.text:find('2 rival guilds',1,true)~=nil)
H.Check('member dossier shows rival breakdown and kill-only note',R.dossier.body.text:find('Nightfall: 9',1,true)~=nil and R.dossier.note.text:find('KILL REPORTS ONLY',1,true)~=nil and R.dossier.body.text:find('not tracked here',1,true)~=nil)
H.Check('member mode never shows deaths or K/D',R.dossier.stats[2].label.text=='RIVAL GUILDS' and R.dossier.stats[3].label.text=='' and R.dossier.priority:IsShown()==false)
R.view='week';Sh.Update()
H.Check('weekly member view requested',msSeen[1]=='week')
R.mode='guilds';R.query='';R.view='lifetime';R.selected=nil;Sh.Update()
H.Check('guild mode restores deaths and K/D labels',R.dossier.stats[2].label.text=='DEATHS' and R.dossier.stats[3].label.text=='K/D')
-- week view passes through; unavailable status hides everything
local seen;K.Rivalries.List=function(view) seen=view;return {} end
R.view='week';Sh.Update()
H.Check('week view requested from the engine',seen=='week' and R.state.total==0)
K.Rivalries.Status=function() return {available=false,reason='Waiting for guild sync.'} end;R.view='lifetime';Sh.Update()
H.Check('unavailable engine shows its own reason',R.empty.text=='Waiting for guild sync.' and R.dossier:IsShown()==false)
K.Rivalries.Status=function() error('boom') end;Sh.Update()
H.Check('engine errors never crash the page',R.state.ok==false)
H.Check('K/D helper handles zero',R.KD(0,0)=='—' and R.KD(3,0)=='3 kills, no deaths' and R.KD(2,4,0.5)=='0.50')
H.Check('no Lua errors',#c.errors==0,tostring(c.errors[1]))
os.exit(H.Summary('v3_rivalries') and 0 or 1)
