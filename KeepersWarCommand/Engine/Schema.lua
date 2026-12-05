-- Root KWCDB schema marker and forward-only, additive migration framework.
-- Migrations never delete records or move guild/personal data; rollback clients
-- continue reading the existing 2.0.8 fields.
local K=KWC
local Schema={CURRENT=2,migrations={}}
K.Schema=Schema

-- Version 0 represents every pre-E2 KWCDB root, including 2.0.8 SavedVariables.
-- Version 1 only adds the migration ledger and preserves all existing fields.
Schema.migrations[1]=function(db)
 if type(db.migrations)~='table' then db.migrations={} end
 db.migrations.rootSchema=1
end

-- E13c creates only the public faction-board namespace and default-off controls.
-- Existing guild and personal SavedVariables are left byte-for-byte untouched.
Schema.migrations[2]=function(db)
 if db.v3~=nil and type(db.v3)~='table' then error('v3 root is not a table') end
 db.v3=db.v3 or {}
 if db.v3.faction~=nil and type(db.v3.faction)~='table' then error('v3 faction root is not a table') end
 db.v3.faction=db.v3.faction or {}
 if db.settings~=nil and type(db.settings)~='table' then error('settings root is not a table') end
 db.settings=db.settings or {}
 if db.settings.factionBoard~=nil and type(db.settings.factionBoard)~='table' then error('faction board settings are not a table') end
 local prefs=db.settings.factionBoard or {}
 if prefs.browse==nil then prefs.browse=false end
 if prefs.participate==nil then prefs.participate=false end
 if prefs.showGuild==nil then prefs.showGuild=false end
 db.settings.factionBoard=prefs
 db.migrations=db.migrations or {}
 db.migrations.factionBoardStore=1
end

local function copy(value,seen)
 if type(value)~='table' then return value end
 seen=seen or {};if seen[value] then return seen[value] end
 local result={};seen[value]=result
 for key,item in pairs(value) do result[copy(key,seen)]=copy(item,seen) end
 return result
end

function Schema.Migrate(db)
 if type(db)~='table' then return false,'database is not a table' end
 local version=db.schemaVersion
 if version==nil then version=0 end
 if type(version)~='number' or version<0 or version%1~=0 then
  return false,'invalid schema version',version
 end
 if version>Schema.CURRENT then return false,'newer schema requires a newer client',version end
 for nextVersion=version+1,Schema.CURRENT do
  local migrate=Schema.migrations[nextVersion]
  if type(migrate)~='function' then return false,'missing migration '..nextVersion,version end
  -- Keep a compact undo record for the root metadata this migration can touch.
  -- This avoids duplicating large personal PvP history or guild partitions.
  db.schemaBackups=db.schemaBackups or {}
  if db.schemaBackups[tostring(nextVersion)]==nil then
   db.schemaBackups[tostring(nextVersion)]={schemaVersion=db.schemaVersion,migrations=copy(db.migrations)}
  end
  local ok,err=pcall(migrate,db)
  if not ok then return false,'migration '..nextVersion..' failed: '..tostring(err),version end
  db.schemaVersion=nextVersion
 end
 return true,nil,db.schemaVersion
end

function Schema.Initialize()
 local db=KWCDB
 if db==nil then db={} end
 if type(db)~='table' then
  Schema.readOnly=true;Schema.reason='KWCDB is not a table';return false,Schema.reason
 end
 local ok,reason,version=Schema.Migrate(db)
 if not ok then
  Schema.readOnly=true;Schema.reason=reason;Schema.version=version
  return false,reason
 end
 KWCDB=db;Schema.readOnly=false;Schema.reason=nil;Schema.version=version
 return true,version
end
