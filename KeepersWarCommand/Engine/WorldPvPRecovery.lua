-- Officer-attested recovery for modern, verifiably authored World PvP feed rows.
-- Coordinates and death-recap evidence are deliberately never serialized.
local K=KWC
local MAX_TEXT=65
local MAX_BODY=185 -- leaves room for RS envelope and a full guild ID within the 250-byte whisper cap
local PAGE_SIZE=8
local function clean(value,max)
 if issecretvalue and issecretvalue(value) then return nil end
 if type(value)~='string' or #value<1 or #value>(max or MAX_TEXT) or value:find('[%c;|]') then return nil end
 return value
end
local function validID(value)
 if type(value)~='string' or #value>96 or value:find('[%c;|]') then return nil end
 local guid,session,tick,serial=value:match('^(Player%-%w+%-%w+):(%d+)%-(%d+):(%d+)$')
 if not guid or not K.Identity or not K.Identity.ValidGUID or not K.Identity.ValidGUID(guid) then return nil end
 return guid,session..'-'..tick,serial
end
local function scoped()
 local guild=K.GuildScope and K.GuildScope()
 if not guild or not KWCDB or type(KWCDB)~='table' then return nil end
 if KWCDB.guildPartitionBound~=nil and tostring(KWCDB.guildPartitionBound)~=tostring(guild) then return nil end
 return tostring(guild)
end
local function reporterFor(id,claimed)
 local guid=validID(id)
 if not guid then return nil end
 local current=K.CurrentGuildMember and K.CurrentGuildMember(claimed)
 if not current or current=='' or not K.Identity or K.Identity.RosterGUID(current)~=guid then return nil end
 return current,guid
end
local function rowsFor(kind,records)
 local rows={}
 for _,record in ipairs(type(records)=='table' and records or {}) do
  if type(record)=='table' then
   local id=clean(record.syncID,96)
   local actor=kind=='K' and clean(record.killer,48) or clean(record.victim,48)
   local other=kind=='K' and (clean(record.victim,48) or '-') or clean(record.killer,64)
   local zone=clean(record.zone,65)
   local epoch=record.epoch
   local count=kind=='K' and record.count or 1
   local current=reporterFor(id,actor)
   if id and current and other and zone and type(epoch)=='number' and epoch%1==0 and epoch>=1500000000 and epoch<=time()+300
    and type(count)=='number' and count%1==0 and count>=(kind=='K' and 0 or 1) and count<=10 then
    local body=table.concat({kind,id,other,zone,tostring(count),tostring(epoch)},'|')
    if #body<=MAX_BODY then rows[#rows+1]={body=body,id=id,epoch=epoch} end
   end
  end
 end
 return rows
end
local function snapshot(page)
 if not scoped() then return {} end
 local kills=rowsFor('K',KWCDB.worldPvPKills)
 local deaths=rowsFor('D',KWCDB.worldPvPDeaths)
 local all={};for _,row in ipairs(kills) do all[#all+1]=row end;for _,row in ipairs(deaths) do all[#all+1]=row end
 table.sort(all,function(a,b) if a.epoch~=b.epoch then return a.epoch>b.epoch end;return a.id<b.id end)
 if #all==0 then return {} end
 local pages=math.ceil(#all/PAGE_SIZE)
 local first=(math.max(0,tonumber(page) or 0)%pages)*PAGE_SIZE+1
 local out={}
 for i=first,math.min(first+PAGE_SIZE-1,#all) do out[#out+1]=all[i].body end
 return out
end
local function contains(records,id)
 for _,record in ipairs(type(records)=='table' and records or {}) do
  if type(record)=='table' and record.syncID==id then return true end
 end
 return false
end
local function apply(payload,sender)
 if not scoped() or not K.IsSenderOfficer or not K.IsSenderOfficer(sender) then return false end
 if type(payload)~='string' or #payload>MAX_BODY or payload:find('[%c]') then return false end
 local kind,id,other,zone,count,epoch=payload:match('^([KD])|([^|]+)|([^|]+)|([^|]+)|(%d+)|(%d+)$')
 if not kind or not validID(id) or not clean(other,kind=='K' and 48 or 64) or not clean(zone,65) then return false end
 local reporterGuid=validID(id)
 local reporter,guid=reporterFor(id,reporterGuid and K.Identity.RosterName(reporterGuid))
 if not reporter or not guid or not K.IsMember(reporter) then return false end
 local displayName=K.CharacterDisplayName and K.CharacterDisplayName(reporter) or reporter
 displayName=clean(displayName,48);if not displayName then return false end
 count,epoch=tonumber(count),tonumber(epoch)
 local minCount=kind=='K' and 0 or 1
 if not count or count<minCount or count>10 or (kind=='D' and count~=1) or not epoch or epoch%1~=0 or epoch<1500000000 or epoch>time()+300 then return false end
 local target=kind=='K' and (KWCDB.worldPvPKills or {}) or (KWCDB.worldPvPDeaths or {})
 if contains(target,id) then return true end
 local otherRows=kind=='K' and KWCDB.worldPvPDeaths or KWCDB.worldPvPKills
 if contains(otherRows,id) then return false end
 local record
 if kind=='K' then
  record={killer=displayName,victim=other~='-' and other or nil,count=count,zone=zone,at=date('%Y-%m-%d %H:%M',epoch),epoch=epoch,syncID=id,method='Recovered guild report'}
  local identity=record.victim and K.EnemyIdentity and K.EnemyIdentity.Get and K.EnemyIdentity.Get(record.victim)
  if identity and K.EnemyIdentity.ValidGUID(identity.guid) then record.victimGUID=identity.guid end
  KWCDB.worldPvPKills=KWCDB.worldPvPKills or {};target=KWCDB.worldPvPKills
 else
  record={victim=displayName,killer=other,zone=zone,at=date('%Y-%m-%d %H:%M',epoch),epoch=epoch,syncID=id,method='Recovered guild report'}
  local confirmed=other:match('^Killed by: (.+)$')
  local identity=confirmed and K.EnemyIdentity and K.EnemyIdentity.Get and K.EnemyIdentity.Get(confirmed)
  if identity and K.EnemyIdentity.ValidGUID(identity.guid) then record.killerGUID=identity.guid end
  KWCDB.worldPvPDeaths=KWCDB.worldPvPDeaths or {};target=KWCDB.worldPvPDeaths
 end
 table.insert(target,1,record)
 while #target>75 do table.remove(target) end
 if K.UI and K.UI.Refresh then pcall(K.UI.Refresh) end
 return true
end
if K.Sync and K.Sync.RegisterRecoveryDataset then K.Sync.RegisterRecoveryDataset('WPH',snapshot,apply) end
