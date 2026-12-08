-- Dashboard guild activity: bounty posting and rivalry encounters join kills, deaths and calls to arms
-- without duplicates or invented history.
local H=dofile('tests/harness/wow.lua')
local w=H.World()
w:AddMember({name='Grom Warcry',rank=5,guid='Player-1-0000000B'})
local c=w:Client('Grom Warcry');w:LoadAddon(c,'KeepersWarCommand');w:Login(c);w:Advance(5)
local K=c.env.KWC;local W=K.WarRoom2;local page=W.pages.dashboard
local now=c.env.time()
local function kinds(records) local n={};for _,r in ipairs(records) do n[r.kind]=(n[r.kind] or 0)+1 end return n end
local base=kinds(page.Records())
H.Check('an empty guild shows no posted-bounty or rivalry rows',(base.posted or 0)==0 and (base.rivalry or 0)==0)
local id1=(now-3600)..'-1234'
local id2=(now-1800)..'-4321'
c.env.KWCDB.bounties={
 {id=id1,author='Grom Warcry',text='Enemy Rogue',details={target='Enemy Rogue'},status='ACTIVE',created=now},
 {id=id2,author='Grom Warcry',text='Enemy Mage',details={target='Enemy Mage'},status='CANCELLED',created=now},
 {id='local-copy',author='Grom Warcry',text='No timestamp',details={target='Nobody'},status='ACTIVE',created=now},
}
K.Rivalries.List=function() return {
 {key='g1',name='Nightfall',kills=5,deaths=2,lastSeen=now-600},
 {key='g2',name='Ironwolves',kills=1,deaths=0,lastSeen=now-90000},
 {key='g3',name='Nobody Seen',kills=0,deaths=0}} end
local recs=page.Records();local k=kinds(recs)
H.Check('a bounty is listed once, at its id creation time; cancelled and untimed ones are not',k.posted==1)
H.Check('rivalry rows come only from dated last-encounter facts (two guilds, none invented)',k.rivalry==2)
local text;for _,r in ipairs(recs) do if r.kind=='rivalry' then text=text or r.text end end
H.Check('rivalry row states observed counts',text and text:find('Last encounter with Nightfall (5 kills, 2 deaths observed)',1,true)~=nil,tostring(text))
local again=kinds(page.Records())
H.Check('repeated reads do not duplicate events',again.posted==1 and again.rivalry==2)
local sorted=true;for i=2,#recs do if recs[i-1].at<recs[i].at then sorted=false end end
H.Check('feed stays newest first',sorted)
-- GuildActivityEvents: completed calls, claims and manual payouts
local evs={
 {kind='ctaOutcome',id='g:cta:'..(now-500)..'-1111:2',at=now-500,text='Call to Arms victory by Ash',verified=true},
 {kind='bountyClaim',id='g:claim:'..id1..':ash',at=now-400,text='Ash claimed bounty on Enemy Rogue',verified=true},
 {kind='bountyClaim',id='g:claim:'..id1..':ash',at=now-400,text='Ash claimed bounty on Enemy Rogue',verified=true},
 {kind='bountyPayout',id='g:payout:'..id1..':p1',at=now-300,text='x',amountCopper=125000,claimant='Ash',target='Enemy Rogue',manual=true,verified=false},
 {kind='bountyPayout',id='g:payout:'..id1..':p2',at=now-200,text='x',amountCopper=0,claimant='Ash',target='Enemy Rogue',manual=true},
 {kind='mystery',id='g:x',at=now-100,text='ignored'},
}
K.GuildActivityEvents={Records=function() return evs end}
local r2=page.Records();local k2=kinds(r2)
H.Check('completed call, claim and payout appear once each; duplicate ids and bad rows are dropped',k2.ctaOutcome==1 and k2.bountyClaim==1 and k2.bountyPayout==1 and not k2.mystery)
local pay;for _,r in ipairs(r2) do if r.kind=='bountyPayout' then pay=r end end
H.Check('a payout is labelled a manual record with a native coin amount and no-verification note',pay and pay.text:find('Manual record: ',1,true)==1 and pay.note:find('does not verify or move any gold',1,true)~=nil)
H.Check('existing activity types are preserved',(k2.posted or 0)==1 and (k2.rivalry or 0)==2)
K.GuildActivityEvents={Records=function() error('boom') end}
H.Check('a failing event source never breaks the feed',pcall(page.Records))
K.Rivalries.List=function() error('boom') end
H.Check('a failing rivalry source never breaks the feed',pcall(page.Records))
page:Update()
H.Check('no Lua errors',#c.errors==0,tostring(c.errors[1]))
os.exit(H.Summary('activity_sources') and 0 or 1)
