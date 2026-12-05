-- Guild bounty pot/pledge and manual-payment ledger contract and sync.
local H=dofile('tests/harness/wow.lua')
local w=H.World({now=1795000000,guildName='Keepers of Trogdor'})
w:AddMember({name='Grom Warcry',rank=3,guid='Player-1-0000000B'})
w:AddMember({name='Ash Ember',rank=3,guid='Player-1-0000000A'})
w:AddMember({name='Thorn Iron',rank=3,guid='Player-1-0000000C'})
w:AddMember({name='Officer One',rank=1,guid='Player-1-0000000E'})
local function boot(name,guildID)
 local c=w:Client(name);c.guildID=guildID or 4242
 w:LoadAddon(c,'KeepersWarCommand');w:Login(c);return c
end
local grom,ash,thorn,officer=boot('Grom Warcry'),boot('Ash Ember'),boot('Thorn Iron',9001),boot('Officer One')
w:Advance(2)
local O=grom.env.KWC.Operations
local ok,id=O.AddBounty('Enemy Rogue',{target='Enemy Rogue',reward='50g'})
H.Check('owner posts a guild bounty',ok and id~=nil)
w:Advance(12)
local contributor=ash.env.KWC.Operations
local pledged,pledge=contributor.PledgeBounty(id,50000,'Initial pot')
H.Check('guild member adds a copper-denominated pledge',pledged and pledge.amountCopper==50000)
w:Advance(12)
local board=O.BountyLedger(id)
local peerLedger=ash.env.KWC.Operations.BountyLedger(id)
H.Check('pledge and pot totals sync to guildmates',board and board.pledgedCopper==50000 and peerLedger.pledgedCopper==50000)
H.Check('guild partition does not expose bounty ledger',thorn.env.KWC.Operations.BountyLedger(id)==nil)
local duplicate,duplicateReason=O.ApplyBountyPledge(grom.env.KWCDB.bounties[1],'Ash Ember',pledge.revision,50000,'Initial pot')
H.Check('replayed pledge revision is rejected',not duplicate and duplicateReason:find('duplicate',1,true)~=nil)

local claimed=contributor.ClaimBounty(id)
H.Check('claimant submits an ordinary self-reported claim',claimed==nil or claimed==true)
w:Advance(12)
local entry=grom.env.KWCDB.bounties[1]
local hasClaim=false;for name in pairs(entry.claims or {}) do if grom.env.KWC.SameGuildMember(name,'Ash Ember') then hasClaim=true end end
H.Check('claim reaches the bounty poster',hasClaim)
O.ChangeStatus('BOUNTY',id,'COMPLETED');w:Advance(12)
local forged=table.concat({'W','B',id,'M','Ash Ember',tostring(w.now),'1:forged:Ash Ember:10000:fraud'},'|')
w:Fire(grom,'CHAT_MSG_ADDON','KWC4',forged,'GUILD','Ash Ember')
H.Check('non-owner packet cannot forge a payment receipt',O.BountyLedger(id).paidCopper==0)
local denied,denial=contributor.RecordBountyPayment(id,'Ash Ember',10000,'Unauthorized')
H.Check('claimant cannot authorize a payment',not denied and denial:find('poster or an officer',1,true)~=nil)
local fullUnitName=grom.env.UnitName
grom.env.UnitName=function() return 'Grom' end
local paid,receipt=O.RecordBountyPayment(id,'Ash Ember',20000,'Handed over')
grom.env.UnitName=fullUnitName
H.Check('poster can record a manual partial payment',paid and receipt.amountCopper==20000)
w:Advance(12)
board=O.BountyLedger(id);peerLedger=contributor.BountyLedger(id)
H.Check('payment receipt syncs with recorder and recipient',board.paidCopper==20000 and peerLedger.paidCopper==20000
 and board.payments[1].claimant=='Ash Ember' and peerLedger.payments[1].recordedBy=='Grom Warcry')
H.Check('ledger separates pledged, paid and outstanding amounts',board.pledgedCopper==50000 and board.outstandingCopper==30000
 and board.manual==true and board.verified==false)
local paymentDuplicate,repeatReason=O.ApplyBountyPayment(entry,'Grom Warcry',receipt.id,'Ash Ember',20000,'Handed over',receipt.at)
H.Check('payment receipt ID is idempotent',not paymentDuplicate and tostring(repeatReason):lower():find('duplicate',1,true)~=nil)
local excessive,excessiveReason=O.RecordBountyPayment(id,'Ash Ember',40000,'Too much')
H.Check('payment cannot exceed the remaining pledged pot',not excessive and excessiveReason:find('exceed',1,true)~=nil)
local reduced,reduceReason=contributor.PledgeBounty(id,10000,'Reduce pot')
H.Check('completed bounty cannot be modified with a new pledge',not reduced and reduceReason:find('Active bounty',1,true)~=nil)

w:AddMember({name='Rook Dusk',rank=3,guid='Player-1-0000000D'})
local rook=boot('Rook Dusk')
rook.env.KWC.Sync.RequestAll(true)
w:Advance(30)
local recovered=rook.env.KWC.Operations.BountyLedger(id)
H.Check('late guild member recovers pledge and payment history',recovered and recovered.pledgedCopper==50000
 and recovered.paidCopper==20000 and #recovered.pledges==1 and #recovered.payments==1,
 tostring(recovered and recovered.pledgedCopper)..'/'..tostring(recovered and recovered.paidCopper))

grom.guildID=7777;w:Fire(grom,'PLAYER_GUILD_UPDATE')
H.Check('guild switch hides the previous bounty ledger',grom.env.KWC.Operations.BountyLedger(id)==nil)
grom.guildID=0;w:Fire(grom,'PLAYER_GUILD_UPDATE')
H.Check('guildless state does not expose the prior ledger',grom.env.KWC.Operations.BountyLedger(id)==nil)
grom.guildID=4242;w:Fire(grom,'PLAYER_GUILD_UPDATE')
H.Check('return to guild restores bounty pot and receipts',grom.env.KWC.Operations.BountyLedger(id).paidCopper==20000)
local errors={};for _,c in ipairs(w.clients) do for _,e in ipairs(c.errors) do errors[#errors+1]=e end end
H.Check('no client errors',#errors==0,table.concat(errors,' | '))
os.exit(H.Summary('bounty_ledger') and 0 or 1)
