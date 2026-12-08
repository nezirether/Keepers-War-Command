-- Persistent enemy identity evidence. Data from local native APIs remains in
-- the legacy personal cache for compatibility and is also kept in the active
-- guild partition. Guild observations use the existing KWID1 transport.
-- No name, class, race, level or faction is inferred from a partial record.
local K=KWC
local E={};K.EnemyIdentity=E

E.MAX=250
E.PREFIX='KWID1'
E.RECOMMENDED_SYNC_SCOPE='bounty-watch'
local MAX_NAME,REPORT_INTERVAL,GLOBAL_SEND_INTERVAL=60,60,2
local TOKEN_SEX={[2]=true,[3]=true}

local function secret(v) return issecretvalue and issecretvalue(v) end
local function accessible(v) if secret(v) then return nil end;return v end
local function safeCall(api,...)
 if type(api)~='function' then return end
 local ok,a,b,c=pcall(api,...)
 if ok then return accessible(a),accessible(b),accessible(c) end
end
local function str(v,max,pattern)
 v=accessible(v)
 if type(v)~='string' or v=='' or #v>(max or 48) or v:find('[%c;|]') then return nil end
 if pattern and not v:match(pattern) then return nil end
 return v
end
local function validGUID(g)
 g=accessible(g)
 return type(g)=='string' and g:match('^Player%-%w+%-%w+$')~=nil
end
E.ValidGUID=validGUID
local function fullName(name,realm)
 name=str(name,MAX_NAME)
 realm=str(realm,MAX_NAME)
 if not name then return nil end
 if realm and realm~='' and not name:find('-',1,true) then name=name..'-'..realm end
 return name
end
local function fullKey(name)
 name=str(name,MAX_NAME)
 return name and name:lower() or nil
end
local function factionToken(a,b)
 if a=='Alliance' or a=='Horde' then return a end
 if b=='Alliance' or b=='Horde' then return b end
end
local function bareKey(name)
 name=fullKey(name)
 if not name then return nil end
 return (name:match('^([^%-]+)') or name):match('^%s*(.-)%s*$')
end

local function personalStore()
 if not KWCDB then return nil end
 if type(KWCDB.enemyIdentity)~='table' then KWCDB.enemyIdentity={} end
 local db=KWCDB.enemyIdentity
 if type(db.records)~='table' then
  db.records={}
  -- Import the prior name-keyed personal cache as name-only records. It is
  -- never attached to a later GUID merely because the names happen to match.
  for key,old in pairs(db) do
   if type(key)=='string' and key~='records' and type(old)=='table' then
    local record={}
    for k,v in pairs(old) do record[k]=v end
    record.name=record.name or key
    local id='n:'..(fullKey(record.name) or key:lower())
    db.records[id]=record
   end
  end
 end
 return db
end
local function guildStore(create)
 if not K.Identity or not K.Identity.Book then return nil end
 local partition=K.Identity.Book(create==true)
 if not partition then return nil end
 if type(partition.enemyIntelligence)~='table' then
  if not create then return nil end
  partition.enemyIntelligence={records={}}
 end
 local store=partition.enemyIntelligence
 if type(store.records)~='table' then store.records={} end
 if create and type(store.bountyLinks)~='table' then store.bountyLinks={} end
 return store
end

local function count(records)
 local n=0;for _ in pairs(records) do n=n+1 end;return n
end
local function prune(records)
 local n=count(records)
 while n>E.MAX do
  local oldest,at=nil,math.huge
  for k,r in pairs(records) do if (r.at or 0)<at then oldest,at=k,r.at or 0 end end
  if not oldest then break end
  records[oldest]=nil;n=n-1
 end
end
local function prunePersonal(db)
 local n=0
 for key in pairs(db) do if key~='records' then n=n+1 end end
 while n>E.MAX-1 do
  local oldest,at=nil,math.huge
  for key,r in pairs(db) do
   if key~='records' and type(r)=='table' and (r.at or 0)<at then oldest,at=key,r.at or 0 end
  end
  if not oldest then break end
  db[oldest]=nil;n=n-1
 end
end

local function merge(old,incoming)
 local changed=false
 if not old then old={};changed=true end
 if old.guid and old.guid==incoming.guid and incoming.name and old.name and
    old.name:lower()~=incoming.name:lower() and
    (incoming.source=='native-unit' or incoming.source=='native-guid') then
  old.aliases=old.aliases or {}
  local found=false;for _,alias in ipairs(old.aliases) do if alias:lower()==old.name:lower() then found=true end end
  if not found then
   table.insert(old.aliases,1,old.name)
   while #old.aliases>6 do table.remove(old.aliases) end
  end
  old.name=incoming.name;changed=true
 elseif old.name==nil and incoming.name then old.name=incoming.name;changed=true end
 for _,field in ipairs({'race','class','sex','level','faction','rank','guid'}) do
  local value=incoming[field]
  if old[field]==nil and value~=nil then old[field]=value;changed=true end
 end
 if incoming.reporter and not old.reporter then old.reporter=incoming.reporter;changed=true end
 if incoming.source and (not old.source or incoming.source=='native-unit' or incoming.source=='native-guid') then
  if old.source~=incoming.source then old.source=incoming.source;changed=true end
 end
 if changed then old.at=incoming.at or (time and time() or 0) end
 return old,changed
end

local function findByName(records,name)
 local exact=fullKey(name);local bare=bareKey(name)
 if not exact then return nil end
 local hit
 for id,r in pairs(records) do
  if fullKey(r.name)==exact then
   if hit and hit~=id then return false end
   hit=id
  end
  for _,alias in ipairs(r.aliases or {}) do
   if fullKey(alias)==exact then if hit and hit~=id then return false end;hit=id end
  end
 end
 if hit then return hit end
 hit=nil
 for id,r in pairs(records) do
  local matches=bareKey(r.name)==bare
  if not matches then for _,alias in ipairs(r.aliases or {}) do if bareKey(alias)==bare then matches=true;break end end end
  if matches then
   if hit and hit~=id then return false end -- ambiguous bare character names
   hit=id
  end
 end
 return hit
end

local function encodeName(name)
 return (name:gsub('([^%w _%-%.])',function(ch) return ('%%%02X'):format(ch:byte()) end))
end
local function decodeName(name)
 if type(name)~='string' or #name>180 or name:find('%%[^%x]') or name:find('%%$') then return nil end
 local decoded=name:gsub('%%(%x%x)',function(hex) return string.char(tonumber(hex,16)) end)
 return str(decoded,MAX_NAME)
end

local function sendRecord(record,store)
 if not K.Net or not K.Net.Send or not record or not record.name then return false end
 local now=time and time() or 0
 if now-(record.syncedAt or 0)<REPORT_INTERVAL or now-(store.lastSentAt or 0)<GLOBAL_SEND_INTERVAL then return false end
 local packet=table.concat({'E2',record.guid or '',encodeName(record.name),record.race or '',record.class or '',
  tostring(record.sex or ''),tostring(record.level or ''),record.faction or '',tostring(record.rank or '')},'|')
 if #packet>240 then return false end
 local ok=K.Net.Send(E.PREFIX,packet,'GUILD')
 if ok then store.lastSentAt=now;record.syncedAt=now end
 return ok==true
end

-- The owner has not approved narrowing the shipping default, so a missing
-- setting preserves today's guild-wide behavior. The recommended narrower
-- policy is available as an explicit setting without reducing local capture.
function E.SyncScope()
 local scope=KWCDB and KWCDB.settings and KWCDB.settings.enemyIdentitySyncScope
 if scope=='bounty-watch' or scope=='off' or scope=='all' then return scope end
 return 'all'
end
function E.SetSyncScope(scope)
 if scope~='bounty-watch' and scope~='off' and scope~='all' then return false,'Use bounty-watch, off, or all.' end
 if not KWCDB then return false,'Saved variables are unavailable.' end
 KWCDB.settings=KWCDB.settings or {}
 KWCDB.settings.enemyIdentitySyncScope=scope
 return true
end
local function targetMatches(name,target)
 local a,b=fullKey(name),fullKey(target)
 if not a or not b then return false end
 if a==b then return true end
 -- A short bounty name may resolve to a realm-qualified identity, but only
 -- share it when both lookups prove the same GUID. Bare-name equality alone
 -- is unsafe when multiple realms contain the same character name.
 local observed,targetRecord=E.Get(name),E.Get(target)
 return observed and targetRecord and observed.guid and observed.guid==targetRecord.guid or false
end
function E.ShouldShare(name)
 local scope=E.SyncScope()
 if scope=='all' then return true end
 if scope=='off' or type(name)~='string' then return false end
 if K.PersonalPvP and K.PersonalPvP.IsWatched then
  if K.PersonalPvP.IsWatched(name) or K.PersonalPvP.IsWatched(bareKey(name)) then return true end
 end
 for _,bounty in ipairs(KWCDB and KWCDB.bounties or {}) do
  if type(bounty)=='table' and (bounty.status or 'ACTIVE')=='ACTIVE' then
   local details=type(bounty.details)=='table' and bounty.details or {}
   local targetGuid=bounty.enemyGUID or bounty.targetGUID or details.enemyGUID or details.targetGUID
   local links=guildStore(false)
   local link=links and links.bountyLinks and links.bountyLinks[bounty.id]
   targetGuid=targetGuid or (type(link)=='table' and link.guid)
   local observed=E.Get(name)
   if targetGuid and observed and observed.guid==targetGuid then return true end
   if targetMatches(name,details.target or bounty.target) then return true end
  end
 end
 return false
end

-- Merge only missing fields. GUID is preferred as the record key; names are
-- retained as verified lookup aliases for older bounty and history records.
local function remember(name,fields,options)
 options=options or {}
 name=fullName(name)
 if not name or (K.CurrentGuildMember and K.CurrentGuildMember(name)) then return false end
 fields=fields or {}
 local incoming={name=name,at=time and time() or 0,source=options.source}
 for _,field in ipairs({'race','class'}) do incoming[field]=str(fields[field],24,'^[%w_]+$') end
 local sex=accessible(fields.sex)
 if TOKEN_SEX[sex] then incoming.sex=sex end
 local level=accessible(fields.level)
 if type(level)=='number' and level%1==0 and level>=1 and level<=80 then incoming.level=level end
 local faction=str(fields.faction,16,'^[%w_]+$')
 if faction=='Alliance' or faction=='Horde' then incoming.faction=faction end
 local rank=accessible(fields.rank)
 if type(rank)=='number' and rank%1==0 and rank>=0 and rank<=14 then incoming.rank=rank end
 local guid=fields.guid
 if validGUID(guid) then incoming.guid=guid end
 if not (incoming.race or incoming.class or incoming.sex or incoming.level or incoming.faction or incoming.rank) then return false end

 local localDB=options.localCache~=false and personalStore() or nil
 local personalKey=bareKey(name)
 local personalChanged=false
 if localDB and personalKey then
  local personalRecords=localDB.records
  local id=incoming.guid and ('g:'..incoming.guid) or ('n:'..(fullKey(name) or ''))
  local oldId=id
  if not incoming.guid then
   local match=findByName(personalRecords,name)
   if match and match~=false and match:sub(1,2)=='n:' then oldId=match end
  end
  local rec,changed=merge(personalRecords[oldId],{name=name,race=incoming.race,class=incoming.class,sex=incoming.sex,
   level=incoming.level,faction=incoming.faction,rank=incoming.rank,guid=incoming.guid,at=incoming.at,source=incoming.source})
  personalRecords[oldId]=rec;prune(personalRecords);personalChanged=changed
  -- Keep the old bare-name slot readable for older internal consumers, but
  -- never overwrite it with another GUID's identity.
  local oldMirror=localDB[personalKey]
  if not oldMirror or (incoming.guid and oldMirror.guid==incoming.guid) or
     (not incoming.guid and not oldMirror.guid and fullKey(oldMirror.name or personalKey)==fullKey(name)) then
   local mirror,mirrorChanged=merge(oldMirror,{name=name,race=incoming.race,class=incoming.class,sex=incoming.sex,
    level=incoming.level,faction=incoming.faction,rank=incoming.rank,guid=incoming.guid,at=incoming.at,source=incoming.source})
   localDB[personalKey]=mirror;personalChanged=personalChanged or mirrorChanged
  end
  prunePersonal(localDB)
 end

 local guildDB=options.guildCache~=false and guildStore(true) or nil
 local guildChanged=false;local merged
 if guildDB then
  local records=guildDB.records
  local id=incoming.guid and ('g:'..incoming.guid) or ('n:'..(fullKey(name) or ''))
  local oldId=id
  if not incoming.guid then
   local sameName=findByName(records,name)
   if sameName and sameName~=false and sameName:sub(1,2)=='n:' then oldId=sameName end
  end
  merged,guildChanged=merge(records[oldId],incoming)
  records[oldId]=merged
  prune(records)
  if guildChanged and options.broadcast then sendRecord(merged,guildDB) end
  if guildChanged and options.broadcast and E.ShouldShare(merged.name) then sendRecord(merged,guildDB) end
 end
 return personalChanged or guildChanged,merged
end

function E.Remember(name,race,class,sex,level,faction,guid,rank)
 return remember(name,{race=race,class=class,sex=sex,level=level,faction=faction,guid=guid,rank=rank},
  {source='native-unit',broadcast=false})
end

-- Forever 1.60.1 GetPlayerInfoByGUID returns
-- localizedClass, classFile, localizedRace, raceFile, sex, name, realm.
-- Level and faction are intentionally absent here: this API does not provide them.
function E.RememberGUID(guid,options)
 guid=accessible(guid)
 if not validGUID(guid) or type(GetPlayerInfoByGUID)~='function' then return false end
 local ok,_,classFile,_,raceFile,sex,name,realm=pcall(GetPlayerInfoByGUID,guid)
 if not ok then return false end
 name=fullName(name,realm)
 if not name then return false end
 if guid==safeCall(UnitGUID,'player') or
    (K.Identity and K.Identity.RosterName and K.Identity.RosterName(guid)) then return false end
 local fields={guid=guid,race=raceFile,class=classFile,sex=sex}
 local shouldBroadcast=not options or options.broadcast~=false
 local changed,record=remember(name,fields,{source='native-guid',broadcast=false})
 if record and shouldBroadcast then
 if record and shouldBroadcast and E.ShouldShare(name) then
  local scoped=guildStore(false);if scoped then sendRecord(record,scoped) end
 end
 return changed
end

function E.RememberUnit(unit,options)
 if type(unit)~='string' or secret(unit) then return false end
 if safeCall(UnitIsPlayer,unit)~=true then return false end
 local enemy=safeCall(UnitIsEnemy,'player',unit)
 if type(UnitIsEnemy)=='function' then
  if enemy~=true then return false end
 else
  local factionName,factionId=safeCall(UnitFactionGroup,unit)
  local playerName,playerToken=safeCall(UnitFactionGroup,'player')
  local faction=factionToken(factionName,factionId)
  local playerFaction=factionToken(playerName,playerToken)
  if faction~='Alliance' and faction~='Horde' then return false end
  if playerFaction==nil or faction==playerFaction then return false end
 end
 local name,realm=safeCall(UnitName,unit)
 name=fullName(name,realm)
 if not name then return false end
 local _,raceFile=safeCall(UnitRace,unit)
 local _,classFile=safeCall(UnitClass,unit)
 local guid=safeCall(UnitGUID,unit)
 local level=safeCall(UnitLevel,unit)
 local factionName,factionId=safeCall(UnitFactionGroup,unit)
 local faction=factionToken(factionName,factionId)
 local sex=safeCall(UnitSex,unit)
 local nativeRank=safeCall(UnitPVPRank,unit)
 local rank
 if type(nativeRank)=='number' and nativeRank%1==0 then
  if nativeRank>=5 and nativeRank<=18 then rank=nativeRank-4 elseif nativeRank==0 then rank=0 end
 end
 local changed,record=remember(name,{race=raceFile,class=classFile,sex=sex,level=level,
  faction=faction,guid=guid,rank=rank},{source='native-unit',broadcast=not (options and options.noSync)})
 return changed,record
end

local function lookup(records,name)
 if type(records)~='table' then return nil end
 local id=findByName(records,name)
 if id==false then return false end
 return id and records[id] or nil
end
local function publicRecord(record)
 if not record then return nil end
 return {name=record.name,race=record.race,class=record.class,sex=record.sex,level=record.level,
  faction=record.faction,rank=record.rank,guid=record.guid,source=record.source,reporter=record.reporter}
end
function E.GetGUID(guid)
 if not validGUID(guid) then return nil end
 local guild=guildStore(false)
 if guild and guild.records['g:'..guid] then return publicRecord(guild.records['g:'..guid]) end
 local legacy=personalStore()
 if legacy and legacy.records['g:'..guid] then return publicRecord(legacy.records['g:'..guid]) end
 if legacy then
  for key,record in pairs(legacy) do
   if key~='records' and type(record)=='table' and record.guid==guid then return publicRecord(record) end
  end
 end
end
function E.Get(name)
 local guild=guildStore(false)
 local record=guild and lookup(guild.records,name)
 if record==false then return nil end
 if not record then
  local legacy=personalStore()
  record=legacy and lookup(legacy.records,name)
  if record==false then return nil end
  if not record then local id=bareKey(name);record=legacy and id and legacy[id] end
 end
 return publicRecord(record)
end

local function receive(prefix,msg,channel,sender)
 if prefix~=E.PREFIX or channel~='GUILD' or type(msg)~='string' or type(sender)~='string' then return end
 if #msg>240 or secret(msg) or secret(sender) or not (K.IsMember and K.IsMember(sender)) then return end
 local guid,wireName,race,class,sex,level,faction,rank=msg:match('^E2|([^|]*)|([^|]+)|([^|]*)|([^|]*)|([^|]*)|([^|]*)|([^|]*)|([^|]*)$')
 if guid=='' then guid=nil end
 if guid and not validGUID(guid) then return end
 local name=decodeName(wireName)
 if not name or (not guid and not (race~='' or class~='' or sex~='' or level~='' or faction~='' or rank~='')) then return end
 sex=tonumber(sex);level=tonumber(level);rank=tonumber(rank)
 local fields={guid=guid,race=race,class=class,sex=sex,level=level,faction=faction,rank=rank}
 -- If this client also has native GUID information, merge it as additional
 -- evidence. A received report is stored only inside the currently active guild.
 if guid then
  local ok,_,classFile,_,raceFile,nativeSex,nativeName,nativeRealm=pcall(GetPlayerInfoByGUID or function() end,guid)
  if ok then
   fields.class=classFile or fields.class;fields.race=raceFile or fields.race;fields.sex=nativeSex or fields.sex
   local nativeFull=fullName(nativeName,nativeRealm);if nativeFull then name=nativeFull end
  end
 end
 remember(name,fields,{source='guild-peer',localCache=false,broadcast=false})
 local scoped=guildStore(false)
 if scoped then
  local r=(guid and scoped.records['g:'..guid]) or lookup(scoped.records,name)
  if r and not r.reporter then r.reporter=sender end
 end
end
E._onMessage=receive
K.On('CHAT_MSG_ADDON',receive)

local function saveBountyLink(bounty,guid)
 if type(bounty)~='table' or type(bounty.id)~='string' or not validGUID(guid) then return end
 local store=guildStore(true);if not store then return end
 store.bountyLinks=store.bountyLinks or {}
 store.bountyLinks[bounty.id]={guid=guid,at=time()}
 prune(store.bountyLinks)
end
function E.BountyIdentity(bounty)
 if type(bounty)~='table' then return nil end
 local details=type(bounty.details)=='table' and bounty.details or {}
 local store=guildStore(false)
 local link=store and store.bountyLinks and store.bountyLinks[bounty.id]
 local guid=(type(link)=='table' and link.guid) or bounty.enemyGUID or bounty.targetGUID or details.enemyGUID or details.targetGUID
 if validGUID(guid) then
  E.RememberGUID(guid,{broadcast=true})
  local identity=E.GetGUID(guid)
  if identity then saveBountyLink(bounty,guid);return identity end
 end
 local identity=E.Get(details.target or bounty.target)
 if identity and validGUID(identity.guid) then saveBountyLink(bounty,identity.guid) end
 return identity
end

local function receive(prefix,msg,channel,sender)
 if prefix~=E.PREFIX or channel~='GUILD' or type(msg)~='string' or type(sender)~='string' then return end
 if #msg>240 or secret(msg) or secret(sender) or not (K.IsMember and K.IsMember(sender)) then return end
 local guid,wireName,race,class,sex,level,faction,rank=msg:match('^E2|([^|]*)|([^|]+)|([^|]*)|([^|]*)|([^|]*)|([^|]*)|([^|]*)|([^|]*)$')
 if guid=='' then guid=nil end
 if guid and not validGUID(guid) then return end
 local name=decodeName(wireName)
 if not name or (not guid and not (race~='' or class~='' or sex~='' or level~='' or faction~='' or rank~='')) then return end
 sex=tonumber(sex);level=tonumber(level);rank=tonumber(rank)
 local fields={guid=guid,race=race,class=class,sex=sex,level=level,faction=faction,rank=rank}
 -- If this client also has native GUID information, merge it as additional
 -- evidence. A received report is stored only inside the currently active guild.
 if guid then
  local ok,_,classFile,_,raceFile,nativeSex,nativeName,nativeRealm=pcall(GetPlayerInfoByGUID or function() end,guid)
  if ok then
   fields.class=classFile or fields.class;fields.race=raceFile or fields.race;fields.sex=nativeSex or fields.sex
   local nativeFull=fullName(nativeName,nativeRealm);if nativeFull then name=nativeFull end
  end
 end
 remember(name,fields,{source='guild-peer',localCache=false,broadcast=false})
 local scoped=guildStore(false)
 if scoped then
  local r=(guid and scoped.records['g:'..guid]) or lookup(scoped.records,name)
  if r and not r.reporter then r.reporter=sender end
 end
end
E._onMessage=receive
K.On('CHAT_MSG_ADDON',receive)

-- Native observations are passive: target, mouseover and visible nameplates.
-- No target selection or combat-log registration is performed.
K.On('PLAYER_TARGET_CHANGED',function() E.RememberUnit('target') end)
K.On('UPDATE_MOUSEOVER_UNIT',function() E.RememberUnit('mouseover') end)
K.On('NAME_PLATE_UNIT_ADDED',function(unit) E.RememberUnit(unit) end)

-- Backfill durable GUID evidence and the earlier guild-scoped enemy cache.
-- Name-only bounty rows resolve through E.Get at portrait time; contracts are
-- not mutated and ambiguous bare names stay unknown.
function E.Backfill()
 if not KWCDB then return 0 end
 local changed=0
 local fields={'enemyGUID','targetGUID','victimGUID','killerGUID','attackerGUID','guid'}
 local function inspect(rows)
  if type(rows)~='table' then return end
  for _,row in pairs(rows) do
   if type(row)=='table' then
    for _,field in ipairs(fields) do
     local guid=row[field]
     if validGUID(guid) and E.RememberGUID(guid,{broadcast=true}) then changed=changed+1 end
    end
   end
  end
 end
 inspect(KWCDB.worldPvPKills);inspect(KWCDB.worldPvPDeaths)
-- Backfill only from stored GUIDs or an unambiguous verified name record.
-- Existing contract/history rows are preserved; optional GUID fields are added
-- only when the evidence cache can prove the same identity.
function E.Backfill()
 if not KWCDB then return 0 end
 local changed=0
 local function addGUID(row,field,guid)
  if not validGUID(guid) then return end
  if not validGUID(row[field]) then row[field]=guid;changed=changed+1 end
  E.RememberGUID(guid,{broadcast=true})
 end
 local function firstGUID(...)
  for i=1,select('#',...) do
   local guid=select(i,...)
   if validGUID(guid) then return guid end
  end
 end
 local function inspectKills(rows)
  if type(rows)~='table' then return end
  for _,row in pairs(rows) do
   if type(row)=='table' then
    local guid=firstGUID(row.victimGUID,row.enemyGUID,row.targetGUID)
    if not guid and type(row.victim)=='string' then
     local identity=E.Get(row.victim);guid=identity and identity.guid
    end
    addGUID(row,'victimGUID',guid)
   end
  end
 end
 local function inspectDeaths(rows)
  if type(rows)~='table' then return end
  for _,row in pairs(rows) do
   if type(row)=='table' then
    local evidence=type(row.evidence)=='table' and row.evidence or nil
    local guid=firstGUID(row.killerGUID,row.enemyGUID,evidence and evidence.guid)
    if not guid and type(row.killer)=='string' then
     local confirmed=row.killer:match('^Killed by: (.+)$')
     local identity=confirmed and E.Get(confirmed)
     guid=identity and identity.guid
    end
    addGUID(row,'killerGUID',guid)
   end
  end
 end
 inspectKills(KWCDB.worldPvPKills);inspectDeaths(KWCDB.worldPvPDeaths)
 local oldGuild=K.Identity and K.Identity.Book and K.Identity.Book(false)
 for _,entry in pairs(oldGuild and oldGuild.observedEnemies or {}) do
  if type(entry)=='table' and type(entry.profile)=='table' and type(entry.name)=='string' then
   local p=entry.profile
   local didChange=remember(entry.name,{race=p.race,class=p.class,sex=p.sex,rank=p.rank},
    {source='guild-peer',localCache=false,broadcast=false})
   if didChange then changed=changed+1 end
  end
 end
 for _,bounty in ipairs(KWCDB.bounties or {}) do
  local d=type(bounty)=='table' and bounty.details
  if type(d)=='table' then
   for _,field in ipairs({'enemyGUID','targetGUID','guid'}) do
    local guid=d[field]
    if validGUID(guid) and E.RememberGUID(guid,{broadcast=true}) then changed=changed+1 end
   end
  end
  if type(bounty)=='table' then E.BountyIdentity(bounty) end
 end
 return changed
end
K.On('PLAYER_ENTERING_WORLD',function()
 local function run() pcall(E.Backfill) end
 if C_Timer and C_Timer.After then C_Timer.After(4,run) else run() end
end)
