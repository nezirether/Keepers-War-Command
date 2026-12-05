-- Root SavedVariables schema migration and rollback compatibility.
local H=dofile('tests/harness/wow.lua')
local w=H.World()
w:AddMember({name='Ash Ember',rank=3,guid='Player-1-0000000A'})
local function boot(saved)
 local c=w:Client('Ash Ember',{saved=saved})
 w:LoadAddon(c,'KeepersWarCommand');w:Login(c);w:Advance(1)
 return c
end
local old={settings={tacticalMap={share=false}},ops={{id='legacy-cta',text='preserve'}},
 bounties={{id='legacy-bounty',target='Rival'}},pvp={Ash={honor={lifetime=42}}},
 guildPartitions={['4242']={ops={{id='guild-cta'}}}}}
local c=boot({KWCDB=old})
local db=c.env.KWCDB
H.Check('2.0.8 root migrates to schema 2',db.schemaVersion==2 and db.migrations.rootSchema==1 and db.migrations.factionBoardStore==1)
H.Check('migration stores compact versioned backups',db.schemaBackups['1']~=nil and db.schemaBackups['1'].schemaVersion==nil and db.schemaBackups['1'].migrations==nil and db.schemaBackups['2']~=nil)
H.Check('faction store migration is additive and disabled by default',type(db.v3)=='table' and type(db.v3.faction)=='table' and db.settings.factionBoard.browse==false and db.settings.factionBoard.participate==false and db.settings.factionBoard.showGuild==false)
H.Check('migration preserves legacy and partitioned data',db.guildPartitions['4242'].ops[1].id=='guild-cta' and db.unscopedGuildArchive.ops[1].id=='legacy-cta' and db.unscopedGuildArchive.bounties[1].id=='legacy-bounty' and db.unscopedGuildArchive.pvp.Ash.honor.lifetime==42)
local fresh=boot()
H.Check('new schema install retains tactical-map disclosure defaults',fresh.env.KWCDB.settings.tacticalMap.newInstall==true and fresh.env.KWCDB.settings.factionBoard.browse==false)
local marker=db.migrations.rootSchema
local probe={sentinel={value=7}}
local ok,_,version=c.env.KWC.Schema.Migrate(probe)
local again=c.env.KWC.Schema.Migrate(probe)
H.Check('migration is idempotent',ok and again==true and version==2 and probe.migrations.rootSchema==marker and probe.migrations.factionBoardStore==1 and probe.sentinel.value==7 and probe.schemaBackups['1']~=nil and probe.schemaBackups['2']~=nil)

local future={schemaVersion=99,settings={sentinel='leave'},ops={{id='untouched'}}}
local f=boot({KWCDB=future});local fk=f.env.KWC
H.Check('future schema enters read-only mode',fk.Schema.readOnly==true and fk.Schema.version==99 and #f.errors==0,fk.Schema.reason)
H.Check('future schema data is not normalized or overwritten',f.env.KWCDB.schemaVersion==99 and f.env.KWCDB.settings.sentinel=='leave' and f.env.KWCDB.ops[1].id=='untouched' and f.env.KWCDB.migrations==nil)

local malformed={schemaVersion='future',ops={{id='malformed-preserved'}}}
local m=boot({KWCDB=malformed})
H.Check('invalid schema version fails closed without data loss',m.env.KWC.Schema.readOnly==true and m.env.KWCDB.schemaVersion=='future' and m.env.KWCDB.ops[1].id=='malformed-preserved')

local malformedV3={schemaVersion=1,v3='preserve-this',settings={factionBoard=false}}
local mv=boot({KWCDB=malformedV3})
H.Check('invalid faction store roots fail closed without overwrite',mv.env.KWC.Schema.readOnly==true and mv.env.KWCDB.v3=='preserve-this' and mv.env.KWCDB.settings.factionBoard==false)

local migrated=H.DeepCopy({KWCDB=old})
local rollback=boot(migrated)
H.Check('2.0.8 runtime loads migrated root with legacy records',rollback.env.KWCDB.guildPartitions['4242'].ops[1].id=='guild-cta' and rollback.env.KWCDB.unscopedGuildArchive.ops[1].id=='legacy-cta' and rollback.env.KWCDB.unscopedGuildArchive.pvp.Ash.honor.lifetime==42 and #rollback.errors==0)
local rollbackDB=rollback.env.KWCDB
local backup=rollbackDB.schemaBackups['1']
rollbackDB.schemaVersion=backup.schemaVersion;rollbackDB.migrations=backup.migrations
H.Check('restoring the migration backup leaves saved records intact',rollbackDB.guildPartitions['4242'].ops[1].id=='guild-cta' and rollbackDB.unscopedGuildArchive.ops[1].id=='legacy-cta' and rollbackDB.unscopedGuildArchive.pvp.Ash.honor.lifetime==42)
os.exit(H.Summary('schema_migration') and 0 or 1)
