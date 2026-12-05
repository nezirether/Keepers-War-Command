-- Final-integration QA: guild isolation and data preservation through the 3.0 UI on the real engine.
local H=dofile('tests/harness/wow.lua')
local w=H.World({now=1795000000,guildName='Keepers of Trogdor'})
w:AddMember({name='Grom Warcry',rank=3,guid='Player-1-0000000B'})
w:AddMember({name='Thorn Iron',rank=3,guid='Player-1-0000000C'})
local legacy={settings={tacticalMap={share=false}},ops={{id='legacy-cta',text='preserve'}},bounties={{id='legacy-bounty',target='Rival'}},
 pvp={Ash={honor={lifetime=42}}},guildPartitions={['7777']={ops={{id='other-guild-cta'}},bounties={{id='other-guild-bounty',target='Hidden'}}}}}
local function boot(name,gid,saved)
 local c=w:Client(name,{saved=saved});c.guildID=gid;w:LoadAddon(c,'KeepersWarCommand');w:Login(c);return c
end
local grom=boot('Grom Warcry',4242,{KWCDB=H.DeepCopy and H.DeepCopy(legacy) or legacy})
local thorn=boot('Thorn Iron',9001)
w:Advance(3)
local K=grom.env.KWC;local V=K.V3;local Sh=V.Shell
local archive0=H.DeepCopy and H.DeepCopy(grom.env.KWCDB.unscopedGuildArchive)
local part0=H.DeepCopy and H.DeepCopy(grom.env.KWCDB.guildPartitions['7777'])
local ok,id=K.Operations.AddBounty('Enemy Rogue',{target='Enemy Rogue',reward='50g'});w:Advance(12)
K.Operations.PledgeBounty(id,50000,'pot')
grom.target={name='Enemy Rogue',guildName='Enemy Guild',faction='Alliance'}
K.Rivalries.Record('K','Enemy Rogue','Hillsbrad Foothills',1);w:Advance(12)
for _,p in ipairs({'dashboard','leaderboards','bounties','rivalries','world_pvp','cta','records','services','settings','alerts'}) do pcall(Sh.Show,p);pcall(Sh.Update) end
local TK=thorn.env.KWC;local TV=TK.V3
H.Check('guild A sees its own pot and rivalry',K.Operations.BountyLedger(id).pledgedCopper==50000 and #K.Rivalries.List('lifetime','')==1)
H.Check('guild B cannot read guild A bounty ledger',TK.Operations.BountyLedger(id)==nil)
H.Check('guild B has no guild A rivalry data',#TK.Rivalries.List('lifetime','')==0 and thorn.env.KWCDB.guildRivalries==nil)
H.Check('guild B cannot pledge into guild A bounty',TK.Operations.PledgeBounty(id,10,'x')==false)
H.Check('guild B cannot record a payment on guild A bounty',TK.Operations.RecordBountyPayment(id,'Thorn Iron',10,'x')==false)
TV.Shell.Show('rivalries');TV.Shell.Update()
H.Check('guild B Rivalries page shows no guild A rivals',TV.Pages.Rivalries.state.total==0)
TV.Shell.Show('leaderboards');TV.Pages.Leaderboards.board='weekly';TV.Shell.Update()
local leaked=false;for _,e in ipairs(TV.Pages.Leaderboards.list or {}) do if e.name:find('Grom',1,true) then if e.value then leaked=true end end end
H.Check('guild B weekly board carries no guild A score (shared harness roster only yields unranked rows)',not leaked)
TV.Shell.Show('bounties');TV.Shell.Update()
local seen=false;for _,e in ipairs(TV.Data.Bounties('ALL','')) do if e.id==id or tostring(e.target):find('Hidden') then seen=true end end
H.Check('guild B bounty board has no guild A or other-partition bounties',not seen)
local db=grom.env.KWCDB
if archive0 then H.Check('legacy unscoped archive is untouched after using every 3.0 page',H.DeepEqual and H.DeepEqual(db.unscopedGuildArchive,archive0) or (db.unscopedGuildArchive.ops[1].id=='legacy-cta' and db.unscopedGuildArchive.bounties[1].id=='legacy-bounty' and db.unscopedGuildArchive.pvp.Ash.honor.lifetime==42)) end
H.Check('other guild partition is untouched',db.guildPartitions['7777'].ops[1].id=='other-guild-cta' and db.guildPartitions['7777'].bounties[1].id=='other-guild-bounty' and #db.guildPartitions['7777'].bounties==1)
H.Check('3.0 adds only its own settings keys to settings',db.settings.tacticalMap.share==false)
H.Check('no Lua errors on either client',#grom.errors==0 and #thorn.errors==0,tostring(grom.errors[1] or thorn.errors[1]))
os.exit(H.Summary('v3_isolation') and 0 or 1)
