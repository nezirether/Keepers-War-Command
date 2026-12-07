-- KWC 3.0 UI data adapters: read-only views over existing engine data, shaped
-- for K.Design.Widgets. Nothing here writes SavedVariables or invents values:
-- race, sex and PvP rank are native self reports shared within the guild
-- partition; values remain nil until the game API or a trusted peer provides them.
local K=KWC
local V=K.V3 or {};K.V3=V
local Data={};V.Data=Data

local function short(name) return tostring(name or ''):match('^[^%-]+') or '' end
Data.short=short

-- lower-case short name -> live roster data plus verified guildmate metadata.
function Data.Roster()
 local out={}
 if not (GetNumGuildMembers and GetGuildRosterInfo) then return out end
 for i=1,GetNumGuildMembers() or 0 do
  local name,_,_,level,_,zone,_,_,online,_,classFile=GetGuildRosterInfo(i)
  if name then
   local profile=K.Identity and K.Identity.Profile and K.Identity.Profile(name) or nil
   out[short(name):lower()]={class=(profile and profile.class) or classFile,level=tonumber(level),zone=zone,online=online and true or false,
    race=profile and profile.race,sex=profile and profile.sex,rank=profile and profile.rank}
  end
 end
 return out
end

local function faction()
 local f=UnitFactionGroup and UnitFactionGroup('player')
 return (f=='Horde' or f=='Alliance') and f or nil
end

-- board: 'world' | 'battleground' | 'lifetime'. Returns leader entries in rank
-- order; members without stats are appended unranked (value=nil).
-- The local player's own race, sex and honour rank come from supported client APIs only.
-- Anything the client does not return stays nil (shown as unknown), never inferred.
function Data.LocalIdentity()
 local out={}
 if type(UnitRace)=='function' then
  local ok,_,token=pcall(UnitRace,'player')
  if ok and type(token)=='string' and token~='' then out.race=token end
 end
 if type(UnitClass)=='function' then
  local ok,_,token=pcall(UnitClass,'player')
  if ok and type(token)=='string' and token~='' then out.class=token end
 end
 if type(UnitSex)=='function' then
  local ok,sex=pcall(UnitSex,'player')
  if ok and (sex==2 or sex==3) then out.sex=sex end
 end
 if type(UnitPVPRank)=='function' then
  local ok,n=pcall(UnitPVPRank,'player')
  -- Forever's native UnitPVPRank enum is 5..18; zero means no honour rank.
  if ok and type(n)=='number' and n%1==0 then if n>=5 and n<=18 then out.rank=n-4 elseif n==0 then out.rank=0 end end
 end
 return out
end

function Data.Leaders(board,query)
 if V.Preview and V.Preview.active then return V.Preview.Leaders(board,query) end -- /kt visual fixtures
 local roster=Data.Roster()
 local fac=faction()
 local out={}
 local q=query and query~='' and tostring(query):lower() or nil
 for _,r in ipairs((K.PvP and K.PvP.Rankings and K.PvP.Rankings(board)) or {}) do
  if not q or tostring(r.name):lower():find(q,1,true) then
   local info=roster[short(r.name):lower()] or {}
   local entry={name=r.name,class=info.class,level=info.level,faction=fac,value=r.value,status=r.status,at=r.snapshot and r.snapshot.at,online=info.online,
    race=info.race,sex=info.sex,rank=info.rank}
  local me=K.PvP and K.PvP.PlayerName and K.PvP.PlayerName()
  if me and short(me):lower()==short(r.name):lower() then
   local id=Data.LocalIdentity();entry.race,entry.class,entry.sex,entry.rank=id.race,id.class or entry.class,id.sex,id.rank
  end
  out[#out+1]=entry
  end
 end
 return out
end

function Data.MyPosition(board)
 local me=K.PvP and K.PvP.PlayerName and K.PvP.PlayerName()
 if V.Preview and V.Preview.active then me=V.Preview.Me() end
 if not me then return end
 local list=Data.Leaders(board)
 for i,e in ipairs(list) do
  if tostring(e.name):lower()==tostring(me):lower() then return e.value and i or nil,#list,e end
 end
 return nil,#list
end

local STATUS={ACTIVE='active',COMPLETED='completed',CANCELLED='cancelled'}
local function targetOf(e) return e.details and e.details.target or tostring(e.text or ''):match('^([^@%-|]+)') or e.text end

-- filter: 'ACTIVE' | 'ALL' | 'CLOSED'. Newest sighting or creation first.
function Data.Bounties(filter,query)
 local roster=Data.Roster()
 local fac=faction()
 local out={}
 local q=query and query~='' and tostring(query):lower() or nil
 for _,e in ipairs((KWCDB and KWCDB.bounties) or {}) do
  local st=e.status or 'ACTIVE'
  local keep=filter=='ALL' or (filter=='ACTIVE' and st=='ACTIVE') or (filter=='CLOSED' and st~='ACTIVE')
  local target=tostring(targetOf(e) or '')
  local d=e.details or {}
  if keep and (not q or (target..' '..tostring(d.location or '')..' '..tostring(d.reason or '')):lower():find(q,1,true)) then
   local s=e.sightings and e.sightings[1]
   local seenAt=s and s.receivedAt or nil
   out[#out+1]={id=e.id,target=target,reward=d.reward,reason=d.reason,zone=(s and s.zone) or d.location,
    seenAge=seenAt and math.max(0,(time() or 0)-seenAt) or nil,status=STATUS[st] or 'closed',author=e.author,
    created=e.created,sightings=e.sightings and #e.sightings or 0,_raw=e}
  end
 end
 table.sort(out,function(a,b)
  local aa,bb=a.status=='active',b.status=='active'
  if aa~=bb then return aa end
  return (a.created or 0)>(b.created or 0)
 end)
 return out
end

function Data.ActiveBountyCount()
 local n=0
 for _,e in ipairs((KWCDB and KWCDB.bounties) or {}) do if (e.status or 'ACTIVE')=='ACTIVE' then n=n+1 end end
 return n
end

-- Nav badges for the shell.
function Data.Badges() return {bounties=Data.ActiveBountyCount()} end

------------------------------------------------------------ World PvP feed
-- Evidence wording mirrors the 2.0 page: a suspicion is never upgraded.
function Data.Evidence(r)
 local k=tostring(r.killer or '')
 local c=k:match('^Killed by: (.+)');if c then return 'Confirmed killer: '..c,'danger',c end
 local s=k:match('^Suspected: (.+)');if s then return 'Suspected attacker: '..s,'warn' end
 if k=='' or k:find('^Unknown ') or k:find('^Unidentified ') then return 'Attacker unidentified','faint' end
 return 'Reported by victim: '..k,'warn'
end
local function stampOf(r)
 local at=tonumber(r.epoch)
 if at then return at end
 return K.Kit and K.Kit.StampEpoch and K.Kit.StampEpoch(r.at) or 0
end
-- filter: 'ALL'|'KILLS'|'DEATHS'. Newest first. Row = {at,kind,title,sub,enemy?,zone}.
function Data.Feed(filter,query)
 local out={}
 local q=query and query~='' and tostring(query):lower() or nil
 local function keep(...) if not q then return true end return table.concat({...},' '):lower():find(q,1,true)~=nil end
 if filter~='DEATHS' then
  for _,r in ipairs((KWCDB and KWCDB.worldPvPKills) or {}) do
   if type(r)=='table' then
    local count=r.count or 1
    local credit=count==0 and 'Killing blow (no honor)' or count>1 and (count..' honorable kills') or 'Honorable kill'
    local title=short(r.killer)..(r.victim and (' killed '..r.victim) or ' reported a PvP kill')
    if keep(title,tostring(r.zone)) then
     out[#out+1]={at=stampOf(r),kind='kill',title=title,sub=tostring(r.zone or '?')..' · '..credit,
      enemy=(r.victim and (count==0 or count==1)) and r.victim or nil,zone=r.zone}
    end
   end
  end
 end
 if filter~='KILLS' then
  for _,r in ipairs((KWCDB and KWCDB.worldPvPDeaths) or {}) do
   if type(r)=='table' then
    local ev,tone,enemy=Data.Evidence(r)
    local title=short(r.victim)..' was slain'
    if keep(title,tostring(r.zone),tostring(r.killer)) then
     out[#out+1]={at=stampOf(r),kind='death',title=title,sub=tostring(r.zone or '?')..' · '..ev,tone=tone,enemy=enemy,zone=r.zone}
    end
   end
  end
 end
 table.sort(out,function(a,b) return a.at>b.at end)
 return out
end

-- Enemy dossiers from the existing projections (guild feed + personal record).
function Data.Enemies(query)
 if not (K.PersonalPvP and K.PersonalPvP.IntelligenceDossiers) then return {} end
 local ok,list=pcall(K.PersonalPvP.IntelligenceDossiers,query or '',KWCDB,K.Kit and K.Kit.StampEpoch)
 return ok and type(list)=='table' and list or {}
end

------------------------------------------------------------ Calls to Arms
local CTA_STATUS={ACTIVE='active',RESOLVED='resolved',CANCELLED='cancelled'}
local function ctaPriority(e)
 local d=e.details
 if d and d.priority then return d.priority end
 return tostring(e.text or ''):match('^%[(%u+)%]') or 'NORMAL'
end
local function ctaHeadline(e)
 local d=e.details
 if d and d.zone and d.objective then return d.zone..' - '..d.objective end
 return (tostring(e.text or ''):gsub('^%[%a+%]%s*',''))
end
-- filter 'ACTIVE'|'ALL'|'CLOSED'. Rows carry response counts and my own response.
function Data.CTAs(filter,query)
 local out={}
 local q=query and query~='' and tostring(query):lower() or nil
 local me=K.LocalGuildMember and select(1,K.LocalGuildMember()) or nil
 for _,e in ipairs((KWCDB and KWCDB.ops) or {}) do
  local st=e.status or 'ACTIVE'
  local keep=filter=='ALL' or (filter=='ACTIVE' and st=='ACTIVE') or (filter=='CLOSED' and st~='ACTIVE')
  local head=ctaHeadline(e)
  if keep and (not q or (head..' '..tostring(e.author)):lower():find(q,1,true)) then
   local c,m,b=0,0,0
   local mine
   for who,r in pairs((KWCDB.responses or {})[e.id] or {}) do
    if r=='Coming' then c=c+1 elseif r=='Maybe' then m=m+1 elseif r=='Busy' then b=b+1 end
    if me and who==me then mine=r end
   end
   out[#out+1]={id=e.id,headline=head,priority=ctaPriority(e),author=e.author,created=e.created or 0,
    status=CTA_STATUS[st] or 'closed',coming=c,maybe=m,busy=b,mine=mine,sos=K.Operations and K.Operations.IsSOS and K.Operations.IsSOS(e) or false,
    horde=e.details and tonumber(e.details.horde),alliance=e.details and tonumber(e.details.alliance),notes=e.details and e.details.notes}
  end
 end
 table.sort(out,function(a,b)
  local aa,bb=a.status=='active',b.status=='active'
  if aa~=bb then return aa end
  return a.created>b.created
 end)
 return out
end
