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
local summary=O.MemberBountySummary('Ash Ember')
H.Check('member summary distinguishes pledged copper from recorded payout receipts',summary and summary.pledgedCopper==50000
 and summary.completedPledgedCopper==50000 and summary.activePledgedCopper==0
 and summary.payoutReceiptCopper==20000 and summary.payoutReceiptCount==1
 and summary.manual==true and summary.verified==false)
local ownSummary=contributor.MemberBountySummary()
H.Check('summary defaults to the verified local guild member',ownSummary and ownSummary.member=='Ash Ember' and ownSummary.pledgedCopper==50000)
local unknownSummary,unknownReason=O.MemberBountySummary('Unlisted Player')
H.Check('summary rejects names without current guild identity',unknownSummary==nil and tostring(unknownReason):find('verified guild member',1,true)~=nil)
local pledgeEventsBefore=#entry.pledgeEvents
local paymentCountBefore=0;for _ in pairs(entry.payments) do paymentCountBefore=paymentCountBefore+1 end
local originalAmount=entry.payments[receipt.id].amountCopper;entry.payments[receipt.id].amountCopper=-1
local corruptSummary,corruptReason=O.MemberBountySummary('Ash Ember')
entry.payments[receipt.id].amountCopper=originalAmount
H.Check('malformed contract ledger fails the aggregate closed',corruptSummary==nil and tostring(corruptReason):find('payment',1,true)~=nil)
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
-- Keep the original late-member recovery fixture at one bounty; exercise the
-- aggregate against both active and completed contracts after recovery.
local activeOK,activeID=O.AddBounty('Enemy Hunter',{target='Enemy Hunter',reward='5g'})
H.Check('second active bounty is available for aggregate coverage',activeOK and activeID~=nil)
w:Advance(12)
local activePledge=contributor.PledgeBounty(activeID,1250,'Second pot')
H.Check('member pledges to a second active bounty',activePledge==true)
w:Advance(12)
summary=O.MemberBountySummary('Ash Ember')
H.Check('member summary aggregates across active and completed bounties',summary and summary.pledgedCopper==51250
 and summary.activePledgedCopper==1250 and summary.completedPledgedCopper==50000
 and summary.payoutReceiptCopper==20000 and summary.pledgeCount==2 and summary.activePledgeCount==1)
local peerPledge=O.PledgeBounty(activeID,5000,'Guild match')
H.Check('second current member can add an independent pledge',peerPledge==true)
w:Advance(12)
entry.pledges['former-player']={member='Former Player',amountCopper=99999}
local pledgeEventsBeforeStandings=#entry.pledgeEvents
local paymentsBeforeStandings=0;for _ in pairs(entry.payments) do paymentsBeforeStandings=paymentsBeforeStandings+1 end
local standings,standingsReason=O.BountyContributionStandings('',1)
H.Check('contributor standings rank only current verified guild members',standings and standings.totalMembers==2
 and #standings.members==1 and standings.members[1].member=='Ash Ember' and standings.members[1].rank==1,
 tostring(standingsReason or standings and standings.totalMembers))
H.Check('standings retain honest pledge and manual receipt labels',standings and standings.manual and not standings.verified
 and standings.members[1].pledgedCopper==51250 and standings.members[1].activePledgedCopper==1250
 and standings.members[1].completedPledgedCopper==50000 and standings.members[1].payoutReceiptCopper==20000)
local searched=O.BountyContributionStandings('grom',10)
H.Check('contributor search is case-insensitive and roster-bounded',searched and searched.totalMembers==1
 and searched.members[1].member=='Grom Warcry' and searched.members[1].pledgedCopper==5000
 and searched.members[1].rank==2)
w:AddMember({name='Ash Ember-Firetree',rank=3,guid='Player-1-0000000F'})
local ambiguousNames=O.BountyContributionStandings()
H.Check('ambiguous bare-name ledger rows are not assigned to a realm member',ambiguousNames
 and ambiguousNames.totalMembers==1 and ambiguousNames.members[1].member=='Grom Warcry',
 tostring(ambiguousNames and ambiguousNames.totalMembers)..':'..tostring(ambiguousNames and ambiguousNames.members[1] and ambiguousNames.members[1].member))
local badLimit,badLimitReason=O.BountyContributionStandings('',51)
H.Check('result bounds reject oversized standings requests',badLimit==nil and tostring(badLimitReason):find('between 1 and 50',1,true)~=nil)
local outsiders=thorn.env.KWC.Operations.BountyContributionStandings()
H.Check('standings do not cross guild partitions',outsiders and #outsiders.members==0)
local pledgeEventsAfterStandings=#entry.pledgeEvents
local paymentsAfterStandings=0;for _ in pairs(entry.payments) do paymentsAfterStandings=paymentsAfterStandings+1 end
H.Check('standings are a read-only ledger projection',pledgeEventsBeforeStandings==pledgeEventsAfterStandings
 and paymentsBeforeStandings==paymentsAfterStandings)
local savedPayment=entry.payments[receipt.id].amountCopper;entry.payments[receipt.id].amountCopper=-1
local corruptStandings,corruptStandingsReason=O.BountyContributionStandings()
entry.payments[receipt.id].amountCopper=savedPayment
H.Check('malformed ledgers fail closed for all-member standings',corruptStandings==nil
 and tostring(corruptStandingsReason):find('payment',1,true)~=nil)
local pledgeEventsAfter=#entry.pledgeEvents
local paymentCountAfter=0;for _ in pairs(entry.payments) do paymentCountAfter=paymentCountAfter+1 end
H.Check('summary queries do not mutate ledger history',pledgeEventsBefore==pledgeEventsAfter and paymentCountBefore==paymentCountAfter)

grom.guildID=7777;w:Fire(grom,'PLAYER_GUILD_UPDATE')
H.Check('guild switch hides the previous bounty ledger',grom.env.KWC.Operations.BountyLedger(id)==nil)
grom.guildID=0;w:Fire(grom,'PLAYER_GUILD_UPDATE')
H.Check('guildless state does not expose the prior ledger',grom.env.KWC.Operations.BountyLedger(id)==nil)
grom.guildID=4242;w:Fire(grom,'PLAYER_GUILD_UPDATE')
H.Check('return to guild restores bounty pot and receipts',grom.env.KWC.Operations.BountyLedger(id).paidCopper==20000)
local errors={};for _,c in ipairs(w.clients) do for _,e in ipairs(c.errors) do errors[#errors+1]=e end end
H.Check('no client errors',#errors==0,table.concat(errors,' | '))
os.exit(H.Summary('bounty_ledger') and 0 or 1)
