-- Read-only personal view of the existing bounded World PvP feeds.
-- These are recorded feed totals, not career statistics or verified lifetime HKs.
local K=KWC
local A={}
K.PersonalPvP=A
local function name(v)
 if issecretvalue and issecretvalue(v) then return nil end
 if type(v)~='string' then return nil end
 v=v:match('^%s*(.-)%s*$')
 if v=='' or v=='-' then return nil end
 return v:lower()
end
function A.Summarize(db,character)
 local result={honor=0,noHonorBlows=0,deaths=0,enemies={}}
 local me=name(character)
 if not me or type(db)~='table' then return result end
 local function enemy(n)
  local key=name(n)
  if not key or key==me then return nil end
  if not result.enemies[key] then result.enemies[key]={name=n,kills=0,noHonorBlows=0,deaths=0} end
  return result.enemies[key]
 end
 for _,r in ipairs(db.worldPvPKills or {}) do
  if name(r.killer)==me then
   local c=r.count
   if type(c)=='number' and c>=0 and c<=10 and c==math.floor(c) then
    if c==0 then
     result.noHonorBlows=result.noHonorBlows+1
     local e=enemy(r.victim);if e then e.noHonorBlows=e.noHonorBlows+1 end
    else
     result.honor=result.honor+c
     -- A batch can include multiple victims; do not attribute it to one name.
     if c==1 then local e=enemy(r.victim);if e then e.kills=e.kills+1 end end
    end
   end
  end
 end
 for _,r in ipairs(db.worldPvPDeaths or {}) do
  if name(r.victim)==me then
   result.deaths=result.deaths+1
   local confirmed=type(r.killer)=='string' and r.killer:match('^Killed by: (.+)')
   local e=enemy(confirmed);if e then e.deaths=e.deaths+1 end
  end
 end
 return result
end

-- Independent local totals, keyed by readable character GUID. Never synced.
local function characterKey()
 local ok,g=pcall(function() return UnitGUID and UnitGUID('player') end)
 if not ok or (issecretvalue and issecretvalue(g)) or type(g)~='string' or not g:match('^Player%-%w+%-%w+$') then return nil end
 return g
end
local function career(create)
 local key=characterKey()
 if not key or type(KWCDB)~='table' then return nil end
 if type(KWCDB.personalPvPCareer)~='table' then
  if not create then return nil end
  KWCDB.personalPvPCareer={}
 end
 local db=KWCDB.personalPvPCareer
 if not db[key] and create then db[key]={honor=0,noHonorBlows=0,deaths=0,enemies={},started=time()} end
 return type(db[key])=='table' and db[key] or nil
end
local function counter(value)
 if type(value)~='number' or value~=value or value<0 or value==math.huge or value%1~=0 then return nil end
 return math.min(value,100000000)
end
local function timestamp(value)
 if type(value)~='number' or value~=value or value<0 or value==math.huge then return nil end
 return value
end
local function beginStreakTracking(record,now)
 if type(record)~='table' then return false end
 if record.streakSchema==nil then
  record.streakSchema=1
  record.currentStreak=0
  record.bestStreak=0
  record.streakTrackingSince=now
 elseif record.streakSchema~=1 then
  return false -- preserve fields from an unknown future schema
 end
 if counter(record.currentStreak)==nil then record.currentStreak=0 end
 if counter(record.bestStreak)==nil then record.bestStreak=0 end
 return true
end
function A.Record(kind,count,victim)
 if kind~='honor' and kind~='noHonorBlows' and kind~='deaths' then return end
 if type(count)~='number' or count<1 or count>10 or count~=math.floor(count) or (kind~='honor' and count~=1) then return end
 local r=career(true);if not r then return end
 -- Reject damaged counters without modifying the saved record.
 local total=r[kind]
 if type(total)~='number' or total<0 or total~=math.floor(total) or total==math.huge or type(r.enemies)~='table' then return end
 r[kind]=total+count
 local now=time()
 if beginStreakTracking(r,now) then
  if kind=='deaths' then
   r.currentStreak=0
  else
   r.currentStreak=math.min(100000000,r.currentStreak+count)
   r.bestStreak=math.max(r.bestStreak,r.currentStreak)
  end
  r.streakUpdatedAt=now
 end
 if count~=1 then return end
 local key=name(victim)
 if not key or #key>48 or key:find('[%c;|]') then return end
 local e=r.enemies[key]
 if not e then
  local n=0;for _ in pairs(r.enemies) do n=n+1 end
  if n>=500 then return end -- totals remain complete after enemy cap
  e={name=victim,kills=0,noHonorBlows=0,deaths=0};r.enemies[key]=e
 end
 local field=kind=='honor' and 'kills' or kind
 if type(e)~='table' then return end
 local previous=e[field]
 if type(previous)=='number' and previous>=0 and previous==math.floor(previous) and previous<math.huge then e[field]=previous+1 end
end
function A.Career() return career(false) or {honor=0,noHonorBlows=0,deaths=0,enemies={}} end

-- Honest, local projection of KWC-recorded open-world events. This is not a
-- complete in-game career ledger: unavailable recap evidence and pre-tracking
-- streak history are not reconstructed or guessed.
function A.CombatStats(source)
 local r=source or A.Career()
 if type(r)~='table' then r={} end
 local honor=counter(r.honor) or 0
 local noHonor=counter(r.noHonorBlows) or 0
 local deaths=counter(r.deaths) or 0
 local kills=math.min(100000000,honor+noHonor)
 local tracked=r.streakSchema==1
 local current=tracked and counter(r.currentStreak) or nil
 local best=tracked and counter(r.bestStreak) or nil
 return {
  source='KWC-recorded open-world events',honorableKills=honor,noHonorKills=noHonor,
  recordedKills=kills,recordedDeaths=deaths,kd=deaths>0 and kills/deaths or nil,
  currentStreak=current,bestStreak=best,trackingSince=tracked and timestamp(r.streakTrackingSince) or nil,
  streakReset='PLAYER_DEAD',streakTracked=tracked==true,
 }
end
K.On('PLAYER_DEAD',function()
 local r=career(false)
 if not r then return end
 local now=time()
 if beginStreakTracking(r,now) then r.currentStreak=0;r.streakUpdatedAt=now end
end)

-- Read-only dossier projection; no guild messages or saved-variable mutations.
local function safeCount(v)
 if type(v)~='number' or v~=v or v<0 or v==math.huge then return 0 end
 return math.floor(v)
end
function A.Dossiers(query,source)
 local out={}
 local q=name(query) or ''
 local db=source or A.Career()
 if type(db)~='table' or type(db.enemies)~='table' then return out end
 for key,e in pairs(db.enemies) do
  if type(key)=='string' and type(e)=='table' and type(e.name)=='string' then
   local n=name(e.name)
   if n and #n<=48 and not n:find('[%c|;]') and n:find(q,1,true) then
    local h,b,d=safeCount(e.kills),safeCount(e.noHonorBlows),safeCount(e.deaths)
    out[#out+1]={key=key,name=e.name,kills=h,noHonorBlows=b,deaths=d,total=h+b+d}
   end
  end
 end
 table.sort(out,function(a,b)
  if a.total~=b.total then return a.total>b.total end
  if a.name~=b.name then return a.name<b.name end
  return a.key<b.key
 end)
 return out
end

-- Local per-character watchlist; independent of recorded enemy capacity.
local function watchKey(raw)
 local n=name(raw)
 if not n or #n>48 or n:find('[%c|;]') then return nil end
 return n
end
local function verifiedWatchIdentity(raw)
 local E=K.EnemyIdentity
 if not E or not E.Get or not E.ValidGUID then return nil end
 local ok,identity=pcall(E.Get,raw)
 if ok and type(identity)=='table' and E.ValidGUID(identity.guid) then return identity end
end
local function watchGUIDs(record,create)
 if type(record.watchlistGUIDs)~='table' then
  if not create then return nil end
  record.watchlistGUIDs={}
 end
 return record.watchlistGUIDs
end
local function bindVerifiedWatchNames(record)
 if type(record)~='table' or type(record.watchlist)~='table' then return end
 local links=watchGUIDs(record,true)
 for key,raw in pairs(record.watchlist) do
  if type(raw)=='string' and watchKey(raw)==key and not links[key] then
   local identity=verifiedWatchIdentity(raw)
   if identity then links[key]=identity.guid end
  end
 end
end
function A.Watchlist()
 local r=career(false);local out={}
 if type(r)~='table' or type(r.watchlist)~='table' then return out end
 bindVerifiedWatchNames(r)
 local links=watchGUIDs(r,false)
 for k,v in pairs(r.watchlist) do
  if type(v)=='string' and watchKey(v)==k then
   local guid=links and links[k]
   local identity=K.EnemyIdentity and K.EnemyIdentity.ValidGUID and K.EnemyIdentity.ValidGUID(guid) and K.EnemyIdentity.GetGUID(guid)
   out[#out+1]={key=k,name=(identity and identity.name) or v,guid=identity and identity.guid or nil}
  end
 end
 table.sort(out,function(x,y) return x.key<y.key end)
 return out
end
function A.IsWatched(raw)
 local k=watchKey(raw);local r=career(false)
 if not k or type(r)~='table' or type(r.watchlist)~='table' then return false end
 bindVerifiedWatchNames(r)
 local links=watchGUIDs(r,false) or {}
 local identity=verifiedWatchIdentity(raw)
 if type(r.watchlist[k])=='string' and watchKey(r.watchlist[k])==k then
  local linked=links[k]
  if linked and identity and linked~=identity.guid then return false end
  return true
 end
 if identity then
  for key,guid in pairs(links) do
   if guid==identity.guid and type(r.watchlist[key])=='string' and watchKey(r.watchlist[key])==key then return true end
  end
 end
 return false
end
function A.SetWatched(raw,enabled)
 local k=watchKey(raw)
 if not k then return false,'Enter an enemy name (max 48 characters).' end
 local r=career(enabled==true)
 if type(r)~='table' then return false,'Character database unavailable.' end
 if type(r.watchlist)~='table' then
  if not enabled then return true end
  r.watchlist={}
 end
 bindVerifiedWatchNames(r)
 local links=watchGUIDs(r,enabled==true) or {}
 local identity=verifiedWatchIdentity(raw)
 if not enabled then
  r.watchlist[k]=nil;links[k]=nil
  if identity then
   for key,guid in pairs(links) do if guid==identity.guid then r.watchlist[key]=nil;links[key]=nil end end
  end
  return true
 end
 if identity and links[k] and links[k]~=identity.guid and type(r.watchlist[k])=='string' then
  return false,'That watchlist name is already linked to a different verified enemy; remove it first.'
 end
 if identity then
  for key,guid in pairs(links) do
   if guid==identity.guid and type(r.watchlist[key])=='string' and watchKey(r.watchlist[key])==key then return true end
  end
 end
 if not r.watchlist[k] then
  local n=0;for _ in pairs(r.watchlist) do n=n+1 end
  if n>=200 then return false,'Watchlist full (200 enemies).' end
 end
 r.watchlist[k]=raw:match('^%s*(.-)%s*$')
 if identity and not links[k] then links[k]=identity.guid end
 return true
end

-- Guild intelligence is a projection of the existing bounded feed, not a new ledger.
function A.GuildDossiers(query,db,stamp)
 db=db or KWCDB or {}; stamp=stamp or function(v) return tonumber(v) or 0 end
 if type(db)~='table' then return {} end
 local q=name(query) or ''; local index={}; local out={}
 local function record(raw,r,kind)
  local key=watchKey(raw); if not key or not key:find(q,1,true) then return end
  local e=index[key]
  if not e then e={key=key,name=raw,kills=0,noHonorBlows=0,deaths=0,latest=0};index[key]=e;out[#out+1]=e end
  e[kind]=e[kind]+1
  local at=tonumber(r.epoch) or stamp(r.at) or 0
  if type(at)~='number' or at~=at or at<0 or at==math.huge then at=0 end
  if at>=e.latest then e.latest=at;e.zone=type(r.zone)=='string' and r.zone or '?' end
 end
 for _,r in ipairs(type(db.worldPvPKills)=='table' and db.worldPvPKills or {}) do
  if type(r)=='table' then
   if r.count==1 then record(r.victim,r,'kills') elseif r.count==0 then record(r.victim,r,'noHonorBlows') end
  end
 end
 for _,r in ipairs(type(db.worldPvPDeaths)=='table' and db.worldPvPDeaths or {}) do
  if type(r)=='table' and type(r.killer)=='string' then record(r.killer:match('^Killed by: (.+)$'),r,'deaths') end
 end
 for _,e in ipairs(out) do e.total=e.kills+e.noHonorBlows+e.deaths end
 table.sort(out,function(a,b) if a.latest~=b.latest then return a.latest>b.latest end return a.key<b.key end)
 return out
end

-- Combine projections without summing overlapping personal and guild evidence.
function A.IntelligenceDossiers(query,db,stamp,personal)
 local out=A.GuildDossiers(query,db,stamp)
 local index={}
 for _,e in ipairs(out) do index[e.key]=e; e.hasGuild=true end
 for _,r in ipairs(A.Dossiers(query,personal)) do
  local e=index[r.key]
  if not e then
   e={key=r.key,name=r.name,kills=0,noHonorBlows=0,deaths=0,latest=0,hasGuild=false}
   index[r.key]=e;out[#out+1]=e
  end
  e.personal={kills=r.kills,noHonorBlows=r.noHonorBlows,deaths=r.deaths}
 end
 table.sort(out,function(a,b)
  if a.hasGuild~=b.hasGuild then return a.hasGuild end
  if a.latest~=b.latest then return a.latest>b.latest end
  return a.key<b.key
 end)
 return out
end

-- Fast, read-only lookup for the existing bounty scanner. No separate polling.
function A.HasWatched()
 local r=career(false)
 return type(r)=='table' and type(r.watchlist)=='table' and next(r.watchlist)~=nil
end
