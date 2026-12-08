-- Feed-ready event provenance from current guild records only; no historical inference.
local H=dofile('tests/harness/wow.lua')
local w=H.World()
w:AddMember({name='Grom Warcry',rank=0,guid='Player-1-0000000B'})
w:AddMember({name='Ash Ember',rank=4,guid='Player-1-0000000A'})
local c=w:Client('Grom Warcry');w:LoadAddon(c,'KeepersWarCommand');w:Login(c);w:Advance(5)
local K,db=c.env.KWC,c.env.KWCDB
local now=c.env.time();local scope=K.GuildScope()
local ctaID=tostring(now-100)..'-1234'
db.ops={{id=ctaID,author='Grom Warcry',text='Defend Southshore',status='RESOLVED',revision=4}}
db.celebrationOutcomes={[scope]={[ctaID]={outcome='VICTORY',revision=4,at=now-80,actor='Grom Warcry'}}}
local ash=K.CurrentGuildMember('Ash Ember')
local bountyID=tostring(now-200)..'-7890'
db.bounties={{id=bountyID,author='Grom Warcry',text='Enemy at Tarren Mill',details={target='Enemy Rogue'},status='COMPLETED',
 claimTimes={[ash]=now-60,['Former Member']=now-50},claims={[ash]='legacy human-readable time'},
 payments={['pay-event-1']={id='pay-event-1',claimant='Ash Ember',amountCopper=23456,at=now-30,recordedBy='Grom Warcry'},
  ['pay-event-invalid']={id='pay-event-invalid',claimant='Ash Ember',amountCopper=500,at=now+3600,recordedBy='Grom Warcry'}}},
 {id='legacy-bounty',text='Old claim without epoch evidence',status='COMPLETED',claims={['Ash Ember']='2026-12-08 12:00'}}}
local E=K.GuildActivityEvents
local rows=E.Records()
H.Check('future CTA resolution, verified bounty claim, and manual payout are timestamped',#rows==3)
H.Check('events are newest first with stable IDs',rows[1].kind=='bountyPayout' and rows[2].kind=='bountyClaim' and rows[3].kind=='ctaOutcome'
 and rows[1].id:find(scope..':payout:',1,true)==1 and rows[3].id:find(scope..':cta:',1,true)==1)
H.Check('payout evidence stays explicitly manual and unverified',rows[1].manual==true and rows[1].verified==false
 and rows[1].amountCopper==23456 and rows[1].claimant=='Ash Ember')
H.Check('claims require numeric time and a current guild member',rows[2].actor=='Ash Ember' and rows[2].at==now-60)
H.Check('CTA record matches the current resolved revision and native actor',rows[3].verified==true and rows[3].outcome=='VICTORY'
 and rows[3].actor=='Grom Warcry' and rows[3].at==now-80)
H.Check('legacy display string and invalid future payout do not create records',#rows==3)
local limited=E.Records(2)
H.Check('projection output limit is clamped and applied newest first',#limited==2 and limited[1].kind=='bountyPayout' and limited[2].kind=='bountyClaim')
local oldBound=db.guildPartitionBound;db.guildPartitionBound='other-guild'
H.Check('guild unbound or switched data fails closed',#E.Records()==0)
db.guildPartitionBound=oldBound
local bounty=db.bounties[1]
H.Check('claim writer rejects invalid timestamps without mutating claims',not K.Operations.RememberClaim(bounty,'Ash Ember',now+3600)
 and bounty.claimTimes[ash]==now-60)
H.Check('CTA writer rejects invalid timestamps',not K.Celebrations.AcceptOutcome(ctaID,'OBJECTIVE',4,now+3600,'Grom Warcry')
 and not K.Celebrations.AcceptOutcome(ctaID,'OBJECTIVE',4,now-3600,'Grom Warcry'))
H.Check('projection is read-only and runtime stayed clean',db.activity==nil and #c.errors==0,tostring(c.errors[1]))
os.exit(H.Summary('guild_activity_events') and 0 or 1)
