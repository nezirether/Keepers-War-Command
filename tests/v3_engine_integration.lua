-- KWC 3.0 UI driving the real ledger and rivalry engine (no stubs), across two guild clients.
local H=dofile('tests/harness/wow.lua')
local w=H.World({now=1795000000,guildName='Keepers of Trogdor'})
w:AddMember({name='Grom Warcry',rank=3,guid='Player-1-0000000B'})
w:AddMember({name='Ash Ember',rank=3,guid='Player-1-0000000A'})
local function boot(name) local c=w:Client(name);c.guildID=4242;w:LoadAddon(c,'KeepersWarCommand');w:Login(c);return c end
local grom,ash=boot('Grom Warcry'),boot('Ash Ember')
w:Advance(2)
local K=grom.env.KWC;local V=K.V3;local Sh=V.Shell;local BB=V.Pages.Bounties;local L=V.Ledger
local ok,id=K.Operations.AddBounty('Enemy Rogue',{target='Enemy Rogue',reward='50g'})
w:Advance(12)
H.Check('real engine makes the ledger available',L.Available()==true)
Sh.Show('bounties');Sh.Update()
BB.selected=nil;for _,e in ipairs(V.Data.Bounties('ACTIVE','')) do if e.id==id then BB.selected=e end end
H.Check('bounty is selectable in the board',BB.selected~=nil and BB.drawer.btn.pot:IsShown()==true)
BB:OpenLedger()
BB.ledger.amount:SetText('5g');L.Pledge(BB)
H.Check('UI pledge reaches the real engine',K.Operations.BountyLedger(id).pledgedCopper==50000 and BB.ledger.state.pledged==50000)
w:Advance(12)
H.Check('guildmate engine sees the pledge',ash.env.KWC.Operations.BountyLedger(id).pledgedCopper==50000)
BB.ledger.amount:SetText('abc');L.Pledge(BB)
H.Check('bad amount does not hit the engine',K.Operations.BountyLedger(id).pledgedCopper==50000)
H.Check('active bounty cannot record payment',BB.ledger.state.canPay==false)
ash.env.KWC.Operations.ClaimBounty(id);w:Advance(12)
K.Operations.ChangeStatus('BOUNTY',id,'COMPLETED');w:Advance(12);Sh.Update()
BB.selected=nil;for _,e in ipairs(V.Data.Bounties('CLOSED','')) do if e.id==id then BB.selected=e end end
BB.filter='CLOSED';Sh.Update();BB:OpenLedger()
H.Check('completed bounty lets the poster record payment',BB.ledger.state.canPay==true)
BB.ledger.amount:SetText('2g');BB.ledger.claimant:SetText('Ash Ember');L.Pay(BB)
local led=K.Operations.BountyLedger(id)
H.Check('UI payment lands in the real ledger',led.paidCopper==20000 and led.outstandingCopper==30000 and #led.payments==1)
BB.ledger.amount:SetText('9g');BB.ledger.claimant:SetText('Ash Ember');L.Pay(BB)
H.Check('engine refusal (over pot) is shown verbatim',BB.ledger.msg:GetText():find('exceed',1,true)~=nil and K.Operations.BountyLedger(id).paidCopper==20000)
w:Advance(12)
H.Check('payment syncs to guildmate',ash.env.KWC.Operations.BountyLedger(id).paidCopper==20000)

-- rivalries page over the real module
grom.target={name='Enemy Rogue',guildName='Enemy Guild',faction='Alliance'}
K.Rivalries.Record('K','Enemy Rogue','Hillsbrad Foothills',1);w:Advance(12)
Sh.Show('rivalries');Sh.Update()
local R=V.Pages.Rivalries
H.Check('rivalries page is live on the real engine',R.state.ok==true and R.state.total==1)
H.Check('page selects the real rival dossier',R.state.selected=='enemy guild' and R.state.kills==1 and R.state.members==1)

Sh.Show('leaderboards');V.Pages.Leaderboards.board='weekly';Sh.Update()
local LBp=V.Pages.Leaderboards
H.Check('weekly tab is live on the real engine without inventing scores',LBp.tabs[2]:IsShown()==true and LBp.state.board=='weekly' and LBp.state.total>=1 and LBp.state.ranked==0 and LBp.note:GetText():find('NOT BACKFILLED',1,true)~=nil)
H.Check('no Lua errors',#grom.errors==0 and #ash.errors==0,tostring(grom.errors[1] or ash.errors[1]))
os.exit(H.Summary('v3_engine_integration') and 0 or 1)
