-- Private, per-character notes for enemy intelligence. These notes are local
-- SavedVariables only and are never added to guild partitions or the network.
local K=KWC
local N={};K.PersonalEnemyNotes=N

N.MAX_NOTES=200
N.MAX_NAME=60
N.MAX_TEXT=240

local function cleanName(value)
 if type(value)~='string' or #value==0 or #value>N.MAX_NAME or value:find('[%c;|]') then return nil end
 value=value:match('^%s*(.-)%s*$')
 if value=='' then return nil end
 return value
end

local function cleanText(value)
 if type(value)~='string' then return nil,'note must be text' end
 value=value:gsub('[\r\n\t]+',' '):gsub('%c',''):match('^%s*(.-)%s*$')
 if #value>N.MAX_TEXT then return nil,'note exceeds 240 bytes' end
 return value
end

local function characterStore(create)
 if not KWCDB then return nil,'saved variables unavailable' end
 local guid=type(UnitGUID)=='function' and UnitGUID('player') or nil
 if not K.EnemyIdentity or not K.EnemyIdentity.ValidGUID(guid) then return nil,'verified character GUID unavailable' end
 local root=KWCDB.personalEnemyNotes
 if root==nil and create then root={version=1,characters={}};KWCDB.personalEnemyNotes=root end
 if type(root)~='table' then return nil,'unsupported notes schema' end
 if root.version~=1 then return nil,'unsupported notes schema' end
 if type(root.characters)~='table' then
  if not create then return nil end
  root.characters={}
 end
 local store=root.characters[guid]
 if store==nil and create then store={version=1,notes={}};root.characters[guid]=store end
 if type(store)~='table' or store.version~=1 then return nil,'unsupported character notes schema' end
 if type(store.notes)~='table' then
  if not create then return nil end
  store.notes={}
 end
 return store,guid
end

local function verifiedGuid(name,guid)
 local E=K.EnemyIdentity
 if not E or not E.ValidGUID(guid) then return nil end
 local byGuid=E.GetGUID(guid)
 if not byGuid then return nil end
 local byName=E.Get(name)
 if byName and byName.guid==guid then return 'g:'..guid end
 if type(byGuid.name)=='string' and byGuid.name:lower()==name:lower() then return 'g:'..guid end
 return nil
end

local function keyFor(name,guid)
 local id=verifiedGuid(name,guid)
 if id then return id,guid end
 return 'n:'..name:lower(),nil
end

local function copy(rec)
 if not rec then return nil end
 return {name=rec.name,note=rec.note,guid=rec.guid,createdAt=rec.createdAt,updatedAt=rec.updatedAt}
end

local function now()
 return type(time)=='function' and time() or 0
end

local function prune(notes)
 local count=0
 for _ in pairs(notes) do count=count+1 end
 while count>N.MAX_NOTES do
  local oldest,stamp
  for key,rec in pairs(notes) do
   local at=type(rec)=='table' and tonumber(rec.updatedAt) or 0
   if not stamp or at<stamp then oldest,stamp=key,at end
  end
  if not oldest then break end
  notes[oldest]=nil;count=count-1
 end
end

function N.Set(name,note,guid)
 name=cleanName(name)
 if not name then return false,'invalid enemy name' end
 local value,err=cleanText(note)
 if value==nil then return false,err end
 if value=='' then return N.Remove(name,guid) end
 local store=characterStore(true)
 if not store then return false,'character notes unavailable' end
 local key,verified=keyFor(name,guid)
 local old=store.notes[key]
 local stamp=now()
 store.notes[key]={name=name,note=value,guid=verified,createdAt=old and old.createdAt or stamp,updatedAt=stamp}
 prune(store.notes)
 return true
end

function N.Get(name,guid)
 name=cleanName(name)
 if not name then return nil end
 local store=characterStore(false)
 if not store then return nil end
 local key=keyFor(name,guid)
 return copy(store.notes[key])
end

function N.Remove(name,guid)
 name=cleanName(name)
 if not name then return false,'invalid enemy name' end
 local store=characterStore(false)
 if not store then return false end
 local key=keyFor(name,guid)
 if not store.notes[key] then return false end
 store.notes[key]=nil
 return true
end

function N.List(query)
 local store=characterStore(false)
 if not store then return {} end
 query=type(query)=='string' and query:lower() or ''
 local result={}
 for _,rec in pairs(store.notes) do
  if type(rec)=='table' and type(rec.name)=='string' and type(rec.note)=='string' and
     (query=='' or rec.name:lower():find(query,1,true) or rec.note:lower():find(query,1,true)) then
   result[#result+1]=copy(rec)
  end
 end
 table.sort(result,function(a,b)
  if a.updatedAt==b.updatedAt then return a.name:lower()<b.name:lower() end
  return (a.updatedAt or 0)>(b.updatedAt or 0)
 end)
 return result
end
