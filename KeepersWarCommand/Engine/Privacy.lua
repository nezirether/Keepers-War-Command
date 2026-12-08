-- Local display-only privacy controls. These helpers never alter records,
-- guild scope, permissions, synchronization, or tactical-map consent.
local K=KWC
local P={}
K.Privacy=P

local MAX_ALIASES=512
local aliases,nextAlias={},0

local function enabled()
 local settings=KWCDB and type(KWCDB.settings)=='table' and KWCDB.settings
 return settings~=nil and settings.streamerMode==true
end

local function protectedValue(value)
 if not issecretvalue then return false end
 local ok,result=pcall(issecretvalue,value)
 return not ok or result==true
end

function P.Enabled()
 return enabled()
end

function P.SetEnabled(value)
 if not KWCDB or type(KWCDB)~='table' then return false,'SavedVariables are not ready.' end
 if K.Schema and K.Schema.readOnly then return false,'SavedVariables are read-only.' end
 if KWCDB.settings~=nil and type(KWCDB.settings)~='table' then return false,'Settings are not readable.' end
 KWCDB.settings=KWCDB.settings or {}
 local state=value==true
 if KWCDB.settings.streamerMode~=state then aliases,nextAlias={},0 end
 KWCDB.settings.streamerMode=state
 return true,state
end

-- Use only for a UI field known to contain a player identity. The per-session
-- aliases preserve list consistency but are bounded and are never persisted.
function P.DisplayName(name)
 if not enabled() then return name end
 if protectedValue(name) then return 'Player' end
 if type(name)~='string' or name=='' then return name end
 local key=name:lower()
 local alias=aliases[key]
 if alias then return alias end
 if nextAlias>=MAX_ALIASES then return 'Player' end
 nextAlias=nextAlias+1
 alias='Player '..nextAlias
 aliases[key]=alias
 return alias
end

-- Use only for visible location/coordinate text. This does not change map
-- sharing policy or the location value stored in a record.
function P.DisplayLocation(location)
 if not enabled() or location==nil or location==false then return location end
 if protectedValue(location) then return 'Location hidden' end
 if type(location)=='string' and location=='' then return location end
 return 'Location hidden'
end

