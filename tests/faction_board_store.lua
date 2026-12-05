-- Faction board storage is separate from guild partitions and default-off.
local H=dofile('tests/harness/wow.lua')
local w=H.World({now=1795000000, guildName='Keepers'})
w:AddMember({name='Ash Ember',rank=3,guid='Player-1-0000000A'})
local legacy={ops={{id='guild-private'}},guildPartitions={['4242']={bounties={{id='guild-bounty'}}}},settings={factionBoard={browse=false,participate=false,showGuild=false}}}
local c=w:Client('Ash Ember',{saved={KWCDB=legacy}})
w:LoadAddon(c,'KeepersWarCommand');w:Login(c);w:Advance(2)
local K=c.env.KWC;local F=K.FactionBoard;local S=F.Store;local db=c.env.KWCDB
local now=c.env.time();local opened,scope=S.Open()
H.Check('schema 2 creates a separate faction namespace with opt-out defaults',db.schemaVersion==2 and db.v3 and db.v3.faction and db.settings.factionBoard.browse==false and db.settings.factionBoard.participate==false)
H.Check('faction scope uses realm and faction, not guild',scope and scope.key=='Forever:Horde' and scope.key~='guildPartitions:4242' and db.guildPartitions['4242'].bounties[1].id=='guild-bounty')
H.Check('legacy guild and personal data remain unchanged',db.unscopedGuildArchive.ops[1].id=='guild-private' and db.guildPartitions['4242'].bounties[1].id=='guild-bounty')
local week=scope.week
local bounty={type='B',realm=scope.realm,faction=scope.faction,week=week,id='b-1',rev=1,target='Enemy',targetRealm='Realm',race='Orc',class='Warrior',level=60,reward='25g',expiresAt=now+3600,sender='Poster One'}
H.Check('new bounty packet is stored with server-supplied poster',S.Apply(bounty,now) and opened.bounties['b-1'].poster=='Poster One' and opened.bounties['b-1'].sender==nil)
H.Check('exact replay is rejected after persistence',not S.Apply(bounty,now))
local forged={};for k,v in pairs(bounty) do forged[k]=v end;forged.rev=2;forged.sender='Other Person';forged.reward='999g'
H.Check('a new sender cannot replace the original bounty poster',not S.Apply(forged,now) and opened.bounties['b-1'].poster=='Poster One')
local pledge={type='P',realm=scope.realm,faction=scope.faction,week=week,bountyId='b-1',rev=1,amount=25,sender='Pledger'}
H.Check('pledges are sender-keyed within a public bounty',S.Apply(pledge,now) and opened.pledges['b-1'].pledger.amount==25)
local claim={type='C',realm=scope.realm,faction=scope.faction,week=week,bountyId='b-1',rev=1,sender='Claimer'}
H.Check('claims are sender-keyed within a public bounty',S.Apply(claim,now) and opened.claims['b-1']['claimer'].sender==nil)
local received={type='S',realm=scope.realm,faction=scope.faction,week=week,bountyId='b-1',rev=1,state='received',sender='Other Person'}
H.Check('an unrelated sender cannot mark a reward received',not S.Apply(received,now))
received.sender='Claimer'
H.Check('recorded claimer may mark receipt',S.Apply(received,now))
local paid={type='S',realm=scope.realm,faction=scope.faction,week=week,bountyId='b-1',rev=1,state='paid',sender='Claimer'}
H.Check('a claimer cannot mark the poster payment state',not S.Apply(paid,now))
paid.sender='Poster One'
H.Check('poster may mark payment',S.Apply(paid,now))
local weekly={type='W',realm=scope.realm,faction=scope.faction,week=week,player='Ash Ember',scoreWeek=week,baselineAt=now-60,delta=42,sender='Ash Ember'}
local weeklyKey='ash ember/'..week..'/ash ember'
H.Check('weekly rows are sender-scoped and separate from lifetime guild PvP',S.Apply(weekly,now) and opened.weekly[weeklyKey].delta==42 and db.v3.faction[scope.key].weekly[weeklyKey].delta==42)
H.Check('exact weekly replay is rejected',not S.Apply(weekly,now))
opened.receipts={}
H.Check('stored weekly revision still rejects replay after receipt eviction',not S.Apply(weekly,now) and opened.weekly[weeklyKey].delta==42)
local weeklyHigher={};for k,v in pairs(weekly) do weeklyHigher[k]=v end;weeklyHigher.delta=43
H.Check('weekly score accepts only a higher same-sender revision',S.Apply(weeklyHigher,now) and opened.weekly[weeklyKey].delta==43)
local weeklyStale={};for k,v in pairs(weekly) do weeklyStale[k]=v end;weeklyStale.delta=41
H.Check('weekly score rejects lower same-sender revisions',not S.Apply(weeklyStale,now) and opened.weekly[weeklyKey].delta==43)
local forgedWeekly={};for k,v in pairs(weekly) do forgedWeekly[k]=v end;forgedWeekly.sender='Mallory'
H.Check('weekly score sender must be the reported player',not S.Apply(forgedWeekly,now) and opened.weekly[weeklyKey].delta==43)
local guildWeek={type='G',realm=scope.realm,faction=scope.faction,week=week,guild='Keepers',scoreWeek=week,sum=1500,reporters=5,sender='Reporter One'}
local guildKey='keepers/'..week..'/reporter one'
H.Check('guild weekly rows preserve sender attribution',S.Apply(guildWeek,now) and opened.guildWeekly[guildKey].sum==1500 and opened.guildWeekly[guildKey].reporter=='Reporter One')
H.Check('exact guild weekly replay is rejected',not S.Apply(guildWeek,now))
local guildOther={};for k,v in pairs(guildWeek) do guildOther[k]=v end;guildOther.sender='Reporter Two';guildOther.sum=1800
H.Check('interleaved guild reporters retain independent rows',S.Apply(guildOther,now) and opened.guildWeekly[guildKey].sum==1500 and opened.guildWeekly['keepers/'..week..'/reporter two'].sum==1800)
local guildLower={};for k,v in pairs(guildWeek) do guildLower[k]=v end;guildLower.sum=1499
H.Check('lower same-sender guild aggregate revision is rejected',not S.Apply(guildLower,now) and opened.guildWeekly[guildKey].sum==1500)
opened.weekly['legacy scout/'..week]={player='Legacy Scout',scoreWeek=week,baselineAt=now-120,delta=8}
opened.receipts['W/legacy scout/'..week]={sender='Legacy Scout',revision=8,seenAt=now}
opened.guildWeekly['legacy guild/'..week]={guild='Legacy Guild',scoreWeek=week,sum=90,reporters=2}
opened.receipts['G/legacy guild/'..week]={sender='Reporter One',revision=90,seenAt=now}
local migratedRows=S.Open()
H.Check('legacy weekly rows migrate with their original reporter intact',migratedRows.weekly['legacy scout/'..week..'/legacy scout'].delta==8 and migratedRows.weekly['legacy scout/'..week]==nil)
H.Check('legacy guild weekly rows migrate without discarding the aggregate',migratedRows.guildWeekly['legacy guild/'..week..'/reporter one'].sum==90 and migratedRows.guildWeekly['legacy guild/'..week]==nil)
local wrongScope={};for k,v in pairs(weekly) do wrongScope[k]=v end;wrongScope.realm='OtherRealm';wrongScope.player='Enemy'
H.Check('wrong realm cannot enter this realm cache',not S.Apply(wrongScope,now))
local extra={};for k,v in pairs(weekly) do extra[k]=v end;extra.guildPrivate='never serialize'
H.Check('unapproved private fields are rejected',not S.Apply(extra,now))
local oldPacket={type='B',realm=scope.realm,faction=scope.faction,week=week,id='expired',rev=1,target='Enemy',targetRealm='Realm',race='Orc',class='Warrior',level=60,reward='1g',expiresAt=now-1,sender='Poster One'}
H.Check('expired bounty is rejected',not S.Apply(oldPacket,now))
local saved=w:Saved(c,{'KWCDB'})
local receiver=w:Client('Ash Ember',{saved=saved});w:LoadAddon(receiver,'KeepersWarCommand');w:Login(receiver);w:Advance(1)
local reopened=receiver.env.KWC.FactionBoard.Store.Open()
H.Check('receipt cache survives reload and rejects duplicate packets',not receiver.env.KWC.FactionBoard.Store.Apply(bounty,receiver.env.time()) and reopened.bounties['b-1'].poster=='Poster One')
local otherKey='Forever:Alliance';receiver.env.KWCDB.v3.faction[otherKey]={bounties={safe=true}}
H.Check('purge removes only the requested faction scope',receiver.env.KWC.FactionBoard.Store.Purge(scope.key) and receiver.env.KWCDB.v3.faction[scope.key]==nil and receiver.env.KWCDB.v3.faction[otherKey].bounties.safe==true and receiver.env.KWCDB.guildPartitions['4242'].bounties[1].id=='guild-bounty')
H.Check('invalid purge scope is refused',not receiver.env.KWC.FactionBoard.Store.Purge('Forever:Other'))
local corrupt=receiver.env.KWC.FactionBoard.Store.Open()
corrupt.bounties.corrupt={expiresAt=receiver.env.time()+3600}
local malformedClaim={type='C',realm=scope.realm,faction=scope.faction,week=scope.week,bountyId='corrupt',rev=1,sender='Tester'}
local ok,accepted=pcall(receiver.env.KWC.FactionBoard.Store.Apply,malformedClaim,receiver.env.time())
H.Check('malformed saved bounty data is rejected without runtime error',ok and accepted==false)
local corruptBounty={};for k,v in pairs(bounty) do corruptBounty[k]=v end
corruptBounty.id='corrupt';corruptBounty.rev=1;corruptBounty.sender='Tester'
local okB,acceptedB=pcall(receiver.env.KWC.FactionBoard.Store.Apply,corruptBounty,receiver.env.time())
H.Check('malformed existing bounty cannot be overwritten or crash storage',okB and acceptedB==false)
H.Check('no simulated errors',#c.errors==0 and #receiver.errors==0,table.concat(c.errors,'|')..table.concat(receiver.errors,'|'))
os.exit(H.Summary('faction_board_store') and 0 or 1)
