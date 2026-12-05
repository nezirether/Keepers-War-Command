local H=dofile('tests/harness/wow.lua')
local OLD=assert(arg[1])
local function boot(dir,saved)
 local w=H.World() w:AddMember({name='Ash Ember',rank=3,guid='Player-1-0000000A'})
 local c=w:Client('Ash Ember',{saved=saved});w:LoadAddon(c,dir);w:Login(c);w:Advance(1);return c,w
end
local legacy={settings={tacticalMap={share=false}},ops={{id='legacy-cta',text='preserve'}},bounties={{id='legacy-bounty',target='Rival'}},
 pvp={Ash={honor={lifetime=42}}},raidSignups={{id='r1'}},warSpoils={sentinel=1},raidCommand={templates={{n='t'}}},
 guildPartitions={['4242']={ops={{id='guild-cta'}}}},KeepersRaidToolsDB={x=1}}
-- 1. new code migrates
local n=boot('KeepersWarCommand',{KWCDB=H.DeepCopy(legacy),KeepersRaidToolsDB={x=1}})
local migrated=H.DeepCopy(n.env.KWCDB)
H.Check('E2 code migrated to schema 1',migrated.schemaVersion==1)
-- 2. REAL 2.0.8 (origin/main) loads the migrated root
local o=boot(OLD,{KWCDB=H.DeepCopy(migrated),KeepersRaidToolsDB={x=1}})
local d=o.env.KWCDB
H.Check('real 2.0.8 loads migrated root without Lua errors',#o.errors==0,tostring(o.errors[1]))
H.Check('real 2.0.8 still sees legacy ops/bounties/pvp (archive)',d.unscopedGuildArchive and d.unscopedGuildArchive.ops[1].id=='legacy-cta' and d.unscopedGuildArchive.bounties[1].id=='legacy-bounty' and d.unscopedGuildArchive.pvp.Ash.honor.lifetime==42)
H.Check('raid data (raidSignups/warSpoils/raidCommand) preserved across migration + rollback',d.unscopedGuildArchive.raidSignups and d.unscopedGuildArchive.raidSignups[1].id=='r1' and d.unscopedGuildArchive.warSpoils and d.unscopedGuildArchive.warSpoils.sentinel==1 and (d.raidCommand or d.unscopedGuildArchive.raidCommand))
H.Check('schema marker ignored by 2.0.8 (not deleted)',d.schemaVersion==1)
-- 3. migrate -> old -> migrate again (round trip)
local n2=boot('KeepersWarCommand',{KWCDB=H.DeepCopy(d)})
H.Check('round trip: re-migration keeps schema 1 and ledger',n2.env.KWCDB.schemaVersion==1 and n2.env.KWCDB.migrations.rootSchema==1 and #n2.errors==0)
os.exit(H.Summary('qa_rollback') and 0 or 1)
