-- KWC 3.0 bounty pot and payment panel against the K.Operations ledger contract.
local H=dofile('tests/harness/wow.lua')
local w=H.World()
w:AddMember({name='Ash Ember',rank=3,guid='Player-1-0000000A'})
local c=w:Client('Ash Ember')
w:LoadAddon(c,'KeepersWarCommand');w:Login(c);w:Advance(1)
local K=c.env.KWC;local V=K.V3;local Sh=V.Shell;local L=V.Ledger;local BB=V.Pages.Bounties
H.Check('money formatting',L.Money(0)=='0g' and L.Money(10000)=='1g' and L.Money(125055)=='12g 50s 55c' and L.Money(99)=='99c' and L.Money(-5)=='0g' and L.Money('x')=='0g')
H.Check('amount parsing',L.Parse('25')==250000 and L.Parse('25g')==250000 and L.Parse('1.5')==15000 and L.Parse('1g 50s')==15000 and L.Parse('7s 3c')==703 and L.Parse('0')==0)
H.Check('bad amounts are rejected',L.Parse('')==nil and L.Parse('abc')==nil and L.Parse('-5')==nil and L.Parse('5x')==nil and L.Parse(nil)==nil)

K.Operations.AddBounty('Arthasx',{target='Arthasx',reward='75g'})
K.Operations.BountyLedger=nil;K.Operations.PledgeBounty=nil;K.Operations.RecordBountyPayment=nil -- real engine now ships; simulate its absence
Sh.Show('bounties');Sh.Update()
H.Check('without the engine API the pot button is hidden',L.Available()==false and BB.drawer.btn.pot:IsShown()==false)

local ledger={pledgedCopper=300000,paidCopper=100000,outstandingCopper=200000,
 pledges={{member='Brakka',amountCopper=200000,updatedAt=1,note='for the camper'},{member='Ash Ember',amountCopper=100000,updatedAt=2,note=''}},
 payments={{id='p1',claimant='Cinder',amountCopper=100000,at=3,recordedBy='Ash Ember',note=''}}}
local calls={}
local function last() for i=#calls,1,-1 do if not calls[i]:find('^ledger:') then return calls[i] end end end
K.Operations.BountyLedger=function(id) calls[#calls+1]='ledger:'..id;return ledger end
K.Operations.PledgeBounty=function(id,copper,note) calls[#calls+1]='pledge:'..copper;return true end
K.Operations.RecordBountyPayment=function(id,who,copper,note) calls[#calls+1]='pay:'..who..':'..copper;return true end
Sh.Update()
H.Check('pot button appears once the engine exposes the ledger',L.Available() and BB.drawer.btn.pot:IsShown()==true)
BB:Act('pot')
local f=BB.ledger
H.Check('panel opens for the selected bounty with formatted totals',f:IsShown() and f.title.text=='Pot: Arthasx' and f.totals[1].value.text=='30g' and f.totals[2].value.text=='10g' and f.totals[3].value.text=='20g')
H.Check('pledges and payments are listed and labelled self-reported',f.body.text:find('Brakka: 20g',1,true) and f.body.text:find('Cinder: 10g',1,true) and f.note.text:find('SELF-REPORTED',1,true) and f.note.text:find('NO ESCROW',1,true))
H.Check('pledging is allowed on an active bounty',f.pledge:IsShown()==true)
f.amount:SetText('15');L.Pledge(BB)
H.Check('pledge goes through the engine in copper',last()=='pledge:150000' and f.msg.text:find('self-reported',1,true)~=nil)
f.amount:SetText('0');L.Pledge(BB)
H.Check('zero withdraws',last()=='pledge:0' and f.msg.text:find('withdrawn',1,true)~=nil)
f.amount:SetText('abc');local n=last();L.Pledge(BB)
H.Check('bad amount never reaches the engine',last()==n and f.msg.text:find('Enter an amount',1,true)~=nil)
H.Check('payment controls hidden while the bounty is active',f.claimant:IsShown()==false and f.pay:IsShown()==false)
-- completed bounty: poster/officer can record a payment
K.Operations.ChangeStatus('BOUNTY',c.env.KWCDB.bounties[1].id,'COMPLETED')
BB.filter='ALL';BB.selected=nil;Sh.Update()
BB:Act('pot');f=BB.ledger
H.Check('completed bounty shows payment controls to the poster',f.state.canPay==true and f.pay:IsShown()==true and f.pledge:IsShown()==false)
f.amount:SetText('10');f.claimant:SetText('Cinder');L.Pay(BB)
H.Check('payment goes through the engine and says no gold moved',last()=='pay:Cinder:100000' and f.msg.text:find('No gold was moved',1,true)~=nil)
f.claimant:SetText('');n=last();L.Pay(BB)
H.Check('payment needs a claimant',last()==n and f.msg.text:find('claimant',1,true)~=nil)
K.Operations.RecordBountyPayment=function() return false,'No self-reported claim from that member.' end
f.claimant:SetText('Nobody');f.amount:SetText('1');L.Pay(BB)
H.Check('engine refusals are shown verbatim',f.msg.text=='No self-reported claim from that member.')
K.Operations.BountyLedger=function() error('boom') end;L.Refresh(BB)
H.Check('ledger errors never crash the panel',f.body.text:find('unavailable',1,true)~=nil and #c.errors==0)
H.Check('no Lua errors',#c.errors==0,tostring(c.errors[1]))
os.exit(H.Summary('v3_ledger') and 0 or 1)
