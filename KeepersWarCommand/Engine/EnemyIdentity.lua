-- Enemy player identity cache: race, class and sex of enemy players KWC has verifiably seen.
-- Evidence is limited to client APIs that return the character's own data:
--  * GetPlayerInfoByGUID(guid) for GUIDs that appear in kill and death evidence, and
--  * UnitRace/UnitClass/UnitSex for the target and mouseover units that are enemy players.
-- Nothing is inferred, estimated or synced. Secret values and non-player units are ignored.
-- Stored locally under KWCDB.enemyIdentity (additive key, never partitioned, never sent).
local K=KWC
local E={};K.EnemyIdentity=E

E.MAX=250
local TOKEN_SEX={[2]=true,[3]=true}

local function accessible(value)
 if issecretvalue and issecretvalue(value) then return nil end
 return value
end
local function str(value)
 value=accessible(value)
 if type(value)=='string' and value~='' and #value<=48 and not value:find('[%c;|]') then return value end
end
local function key(name)
 name=str(name)
 if not name then return nil end
 return (name:match('^[^%-]+') or name):lower()
end

local function store()
 if not KWCDB then return nil end
 KWCDB.enemyIdentity=KWCDB.enemyIdentity or {}
 return KWCDB.enemyIdentity
end

local function prune(db)
 local n=0
 for _ in pairs(db) do n=n+1 end
 while n>E.MAX do
  local oldest,oldestAt
  for k,v in pairs(db) do
   if not oldestAt or (v.at or 0)<oldestAt then oldest,oldestAt=k,(v.at or 0) end
  end
  if not oldest then break end
  db[oldest]=nil;n=n-1
 end
end

-- Records one verified identity. Returns true when the cache changed.
function E.Remember(name,race,class,sex,level)
 local k=key(name)
 race,class=str(race),str(class)
 sex=accessible(sex)
 if not (k and (race or class)) then return false end
 if not TOKEN_SEX[sex] then sex=nil end
 level=accessible(level)
 if type(level)~='number' or level<1 or level>80 then level=nil end -- -1/0 mean unknown or hidden
 if K.CurrentGuildMember and K.CurrentGuildMember(name) then return false end -- guildmates have profiles
 local db=store();if not db then return false end
 local old=db[k]
 local rec={race=race or (old and old.race),class=class or (old and old.class),sex=sex or (old and old.sex),level=level or (old and old.level),at=time()}
 if old and old.race==rec.race and old.class==rec.class and old.sex==rec.sex and old.level==rec.level then old.at=rec.at;return false end
 db[k]=rec
 prune(db)
 return true
end

-- GetPlayerInfoByGUID -> localizedClass, classFile, localizedRace, raceFile, sex, name, realm.
function E.RememberGUID(guid)
 guid=accessible(guid)
 if type(guid)~='string' or not guid:match('^Player%-') or type(GetPlayerInfoByGUID)~='function' then return false end
 local ok,_,classFile,_,raceFile,sex,name=pcall(GetPlayerInfoByGUID,guid)
 if not ok then return false end
 return E.Remember(name,raceFile,classFile,sex)
end

local function call(api,...)
 if type(api)~='function' then return nil end
 local ok,a,b,c=pcall(api,...)
 if ok then return accessible(a),accessible(b),accessible(c) end
end
function E.RememberUnit(unit)
 if call(UnitIsPlayer,unit)~=true then return false end
 if call(UnitIsEnemy,'player',unit)~=true then return false end
 local name=call(UnitName,unit)
 local _,raceFile=call(UnitRace,unit)
 local _,classFile=call(UnitClass,unit)
 local sex=call(UnitSex,unit)
 local level=call(UnitLevel,unit)
 return E.Remember(name,raceFile,classFile,sex,level)
end

-- {race,class,sex} for an enemy seen earlier, or nil.
function E.Get(name)
 local db=KWCDB and KWCDB.enemyIdentity
 local k=key(name)
 local rec=db and k and db[k]
 if rec then return {race=rec.race,class=rec.class,sex=rec.sex,level=rec.level} end
end

K.On('PLAYER_TARGET_CHANGED',function() E.RememberUnit('target') end)
K.On('UPDATE_MOUSEOVER_UNIT',function() E.RememberUnit('mouseover') end)
-- Enemy player nameplates are the richest supported evidence path in open-world PvP: every visible enemy player.
K.On('NAME_PLATE_UNIT_ADDED',function(unit) if type(unit)=='string' and not (issecretvalue and issecretvalue(unit)) then E.RememberUnit(unit) end end)
