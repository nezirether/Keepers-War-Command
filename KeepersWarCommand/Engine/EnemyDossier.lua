-- Read-only enemy dossier queries over already stored KWC PvP observations.
-- This module never captures new identity, edits records, broadcasts, or infers
-- credited assists. Name-only evidence is kept visibly distinct from GUID links.
local K=KWC
local D={};K.EnemyDossier=D

D.MAX_RESULTS=100
D.MAX_HISTORY=150

local function cleanName(name)
 if type(name)~='string' or name=='' or #name>60 or name:find('[%c;|]') then return nil end
 name=name:match('^%s*(.-)%s*$')
 return name~='' and name or nil
end

local function validGUID(guid)
 return K.EnemyIdentity and K.EnemyIdentity.ValidGUID and K.EnemyIdentity.ValidGUID(guid)
end

local function identityFor(name,guid)
 local E=K.EnemyIdentity
 if not E then return nil end
 if validGUID(guid) then
  local rec=E.GetGUID(guid)
  if rec then return rec end
  local byName=name and E.Get(name)
  if byName and (not validGUID(byName.guid) or byName.guid==guid) then return byName end
  return nil
 end
 local rec=E.Get(name)
 if rec then return rec end
end

local function eventGUID(name,guid)
 if validGUID(guid) then return guid end
 local identity=identityFor(name)
 return identity and validGUID(identity.guid) and identity.guid or nil
end

local function matches(name,guid,queryName,queryGUID)
 if queryGUID then
  return (validGUID(guid) and guid==queryGUID) or (not validGUID(guid) and eventGUID(name,guid)==queryGUID)
 end
 return type(name)=='string' and name:lower()==queryName:lower()
end

local function deathEnemy(record)
 local value=record and record.killer
 if type(value)~='string' then return nil,nil end
 local label,name=value:match('^(Killed by):%s*(.+)$')
 if label then return name,'confirmed' end
 label,name=value:match('^(Suspected):%s*(.+)$')
 if label then return name,'suspected' end
 if value~='' and not value:match('^Unidentified ') then
  if record.method=='Manually reported by victim' or record.method=='Reported by victim' then
   return value,'reported'
  end
 end
 return nil,nil
end

local function historyFor(name,guid)
 local targetGUID=validGUID(guid) and guid or eventGUID(name)
 local queryName=cleanName(name)
 local history={}
 for _,record in ipairs(KWCDB and KWCDB.worldPvPKills or {}) do
  if type(record)=='table' and type(record.victim)=='string' and
     ((targetGUID and matches(record.victim,record.victimGUID,queryName,targetGUID)) or
      (not targetGUID and matches(record.victim,record.victimGUID,queryName))) then
   history[#history+1]={kind='kill',name=record.victim,guid=validGUID(record.victimGUID) and record.victimGUID or nil,
    at=tonumber(record.at) or 0,zone=record.zone,method=record.method,count=tonumber(record.count) or 0,
    source='recorded-world-pvp'}
  end
 end
 for _,record in ipairs(KWCDB and KWCDB.worldPvPDeaths or {}) do
  local enemy,confidence=deathEnemy(record)
  if enemy and ((targetGUID and matches(enemy,record.killerGUID,queryName,targetGUID)) or
      (not targetGUID and matches(enemy,record.killerGUID,queryName))) then
   history[#history+1]={kind='guild-death',name=enemy,guid=validGUID(record.killerGUID) and record.killerGUID or nil,
    at=tonumber(record.epoch) or tonumber(record.at) or 0,zone=record.zone,method=record.method,
    confidence=confidence,source='recorded-guild-report'}
  end
 end
 table.sort(history,function(a,b)
  if a.at==b.at then
   if a.kind==b.kind then return (a.zone or '')<(b.zone or '') end
   return a.kind<b.kind
  end
  return a.at>b.at
 end)
 while #history>D.MAX_HISTORY do table.remove(history) end
 return history
end

local function matchingBounties(name,guid)
 local out={}
 for _,bounty in ipairs(KWCDB and KWCDB.bounties or {}) do
  if type(bounty)=='table' then
   local details=type(bounty.details)=='table' and bounty.details or {}
   local target=cleanName(details.target or bounty.target)
   local targetGUID=bounty.enemyGUID or bounty.targetGUID or details.enemyGUID or details.targetGUID
   -- Read existing stable links directly; do not call BountyIdentity here,
   -- because its compatibility path may capture/broadcast newly available data.
   local book=K.Identity and K.Identity.Book and K.Identity.Book(false)
   local links=book and book.bountyLinks
   local linked=links and links[bounty.id]
   targetGUID=targetGUID or (type(linked)=='table' and linked.guid)
   if (guid and validGUID(targetGUID) and targetGUID==guid) or
      (target and target:lower()==name:lower() and (not validGUID(targetGUID) or not guid)) then
    out[#out+1]={id=bounty.id,status=bounty.status or 'ACTIVE',target=target or name,
     reward=details.reward or bounty.reward,createdAt=tonumber(bounty.createdAt) or tonumber(bounty.at) or 0,
     guid=validGUID(targetGUID) and targetGUID or nil}
   end
  end
 end
 table.sort(out,function(a,b) return tostring(a.id)<tostring(b.id) end)
 return out
end

function D.Get(name,guid)
 name=cleanName(name)
 if not name and not validGUID(guid) then return nil end
 local identity=identityFor(name,guid)
 local canonical=(identity and identity.name) or name
 if not canonical and validGUID(guid) then
  for _,record in ipairs(KWCDB and KWCDB.worldPvPKills or {}) do
   if type(record)=='table' and record.victimGUID==guid then canonical=cleanName(record.victim);if canonical then break end end
  end
  if not canonical then
   for _,record in ipairs(KWCDB and KWCDB.worldPvPDeaths or {}) do
    if type(record)=='table' and record.killerGUID==guid then canonical=deathEnemy(record);canonical=cleanName(canonical);if canonical then break end end
   end
  end
 end
 if not canonical then return nil end
 if validGUID(guid) and identity and validGUID(identity.guid) and identity.guid~=guid then return nil end
 local history=historyFor(canonical,guid or (identity and identity.guid))
 local notes=K.PersonalEnemyNotes and K.PersonalEnemyNotes.Get and K.PersonalEnemyNotes.Get(canonical,guid or (identity and identity.guid))
 local bounties=matchingBounties(canonical,guid or (identity and identity.guid))
 return {name=canonical,guid=identity and identity.guid or (validGUID(guid) and guid or nil),
  identity=identity,verified=identity~=nil and validGUID(identity.guid)==true,history=history,bounties=bounties,note=notes,
  historyCount=#history}
end

local function candidateKey(name,guid)
 local verified=eventGUID(name,guid)
 if verified then return 'g:'..verified,verified end
 return 'n:'..name:lower(),nil
end

function D.Search(query,limit)
 query=type(query)=='string' and query:lower() or ''
 if #query>60 then return {} end
 limit=tonumber(limit) or D.MAX_RESULTS
 limit=math.max(1,math.min(D.MAX_RESULTS,math.floor(limit)))
 local candidates={}
 local function add(name,guid)
  name=cleanName(name)
  if not name then return end
  local identity=identityFor(name,guid)
  local key,verified=candidateKey(name,(identity and identity.guid) or guid)
  local row=candidates[key]
  local known=identity~=nil and validGUID(identity.guid)==true
  if not row then row={name=(identity and identity.name) or name,guid=verified,identity=identity,verified=known};candidates[key]=row
  elseif identity then row.name=identity.name or row.name;row.identity=identity;row.verified=known end
 end
 local book=K.Identity and K.Identity.Book and K.Identity.Book(false)
 local scoped=book and book.enemyIntelligence and book.enemyIntelligence.records
 for _,record in pairs(scoped or {}) do if type(record)=='table' then add(record.name,record.guid) end end
 local legacy=KWCDB and KWCDB.enemyIdentity
 if type(legacy)=='table' then
  for key,record in pairs(legacy) do
   if key=='records' and type(record)=='table' then
    for _,entry in pairs(record) do if type(entry)=='table' then add(entry.name,entry.guid) end end
   elseif type(record)=='table' then add(record.name,record.guid) end
  end
 end
 for _,record in ipairs(KWCDB and KWCDB.worldPvPKills or {}) do if type(record)=='table' then add(record.victim,record.victimGUID) end end
 for _,record in ipairs(KWCDB and KWCDB.worldPvPDeaths or {}) do
  local enemy=deathEnemy(record);if enemy then add(enemy,record.killerGUID) end
 end
 for _,bounty in ipairs(KWCDB and KWCDB.bounties or {}) do
  if type(bounty)=='table' then
   local details=type(bounty.details)=='table' and bounty.details or {}
   local target=details.target or bounty.target
   local g=bounty.enemyGUID or bounty.targetGUID or details.enemyGUID or details.targetGUID
   local links=book and book.bountyLinks;local link=links and links[bounty.id]
   add(target,g or (type(link)=='table' and link.guid))
  end
 end
 local result={}
 for _,row in pairs(candidates) do
  local identitySearch=row.identity and ((row.identity.class or '')..' '..(row.identity.race or '')..' '..(row.identity.faction or '')):lower() or ''
  if query=='' or row.name:lower():find(query,1,true) or identitySearch:find(query,1,true) then
   local dossier=D.Get(row.name,row.guid)
   if dossier then
    row.historyCount=dossier.historyCount;row.bountyCount=#dossier.bounties
    local latest=dossier.history[1];row.lastSeen=latest and latest.at or 0
    result[#result+1]=row
   end
  end
 end
 table.sort(result,function(a,b)
  if a.historyCount==b.historyCount and a.lastSeen==b.lastSeen then return a.name:lower()<b.name:lower() end
  if a.historyCount==b.historyCount then return a.lastSeen>b.lastSeen end
  return a.historyCount>b.historyCount
 end)
 while #result>limit do table.remove(result) end
 return result
end
