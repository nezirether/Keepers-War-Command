-- Feed-ready, read-only records projected from authoritative guild operation data.
-- No new SavedVariables or wire format: older clients ignore this optional API.
local K=KWC
local A={};K.GuildActivityEvents=A
local MAX_EVENTS,MAX_OPS,MAX_BOUNTIES=100,1000,1000
local MAX_STAMP=2147483647
local MAX_CLAIMS_PER_BOUNTY,MAX_PAYMENTS_PER_BOUNTY=1200,500
local function validStamp(value,now)
 return type(value)=='number' and value%1==0 and value>=1500000000 and value<=math.min(MAX_STAMP,now+300)
end
local function rosterIndex()
 local names,bareCounts={},{}
 local count=GetNumGuildMembers and GetNumGuildMembers() or 0
 for i=1,math.min(count,1200) do
  local name=GetGuildRosterInfo and GetGuildRosterInfo(i)
  if type(name)=='string' and name~='' and not (issecretvalue and issecretvalue(name)) then
   local key=name:lower();names[key]=name
   local bare=(name:match('^[^-]+') or name):lower()
   bareCounts[bare]=(bareCounts[bare] or 0)+1
   if bareCounts[bare]==1 then names[bare]=name else names[bare]=false end
  end
 end
 return names
end
local function member(value,names)
 if type(value)~='string' or value=='' or (issecretvalue and issecretvalue(value)) then return nil end
 local key=value:lower()
 local name=names[key]
 if name==nil and not key:find('-',1,true) then name=names[key] end
 if type(name)=='string' then return name end
end
local function bountyTarget(entry)
 local value=entry.details and entry.details.target
 if type(value)~='string' or value=='' then value=tostring(entry.text or '') end
 return K.Clean(value,48)
end
local function eventLess(a,b)
 if a.at~=b.at then return a.at>b.at end
 return a.id<b.id
end
function A.Records(limit)
 local scope=K.GuildScope and K.GuildScope()
 if not scope or not KWCDB or KWCDB.guildPartitionBound~=scope then return {} end
 local now=time()
 local names=rosterIndex()
 limit=tonumber(limit) or MAX_EVENTS
 if limit~=limit then limit=MAX_EVENTS end
 limit=math.max(1,math.min(MAX_EVENTS,math.floor(limit)))
 local events={}
 local function add(row)
  if #events<MAX_EVENTS then events[#events+1]=row;return end
  local oldest=1
  for i=2,#events do if eventLess(events[oldest],events[i]) then oldest=i end end
  if eventLess(row,events[oldest]) then events[oldest]=row end
 end

 -- CTA outcome stamps are accepted only alongside the live resolved revision.
 local scanned=0
 for _,entry in ipairs(KWCDB.ops or {}) do
  scanned=scanned+1;if scanned>MAX_OPS then break end
  if type(entry)=='table' and type(entry.id)=='string' and entry.status=='RESOLVED'
   and K.Celebrations and K.Celebrations.Outcome then
   local ok,outcome=pcall(K.Celebrations.Outcome,entry.id)
   local actor=ok and type(outcome)=='table' and member(outcome.actor,names)
   if actor and validStamp(outcome.at,now) and type(outcome.revision)=='number'
    and outcome.revision==(entry.revision or 0) then
    local labels={VICTORY='victory',OBJECTIVE='objective completed',WITHDRAWN='withdrawn',UNRESOLVED='unresolved'}
    local label=labels[outcome.outcome]
    if label then add({kind='ctaOutcome',id=scope..':cta:'..entry.id..':'..outcome.revision,at=outcome.at,
     actor=actor,target=K.Clean(entry.text or 'Call to Arms',120),outcome=outcome.outcome,
     text='Call to Arms '..label..' by '..actor,source='Authorized CTA outcome',verified=true}) end
   end
  end
 end

 -- Claims use the server-validated numeric stamp carried by the existing L event.
 -- The legacy display-only claims map is deliberately not treated as timestamp evidence.
 local bounties=KWCDB.bounties
 scanned=0
 if type(bounties)=='table' then
  for _,entry in ipairs(bounties) do
   scanned=scanned+1;if scanned>MAX_BOUNTIES then break end
   if type(entry)=='table' and type(entry.id)=='string' then
    local target=bountyTarget(entry)
    if type(entry.claimTimes)=='table' then
     local examined=0
     for claimant,stamp in pairs(entry.claimTimes) do
      examined=examined+1;if examined>MAX_CLAIMS_PER_BOUNTY then break end
      local actor=member(claimant,names)
      if actor and validStamp(stamp,now) then
       add({kind='bountyClaim',id=scope..':claim:'..entry.id..':'..tostring(claimant):lower(),at=stamp,
        actor=actor,target=target,text=actor..' claimed bounty on '..target,source='Guild bounty claim',verified=true})
      end
     end
    end
    -- Payment receipts are explicitly manual reports, not evidence of a transfer.
    if type(entry.payments)=='table' then
     local examined=0
     for eventID,payment in pairs(entry.payments) do
      examined=examined+1;if examined>MAX_PAYMENTS_PER_BOUNTY then break end
      if type(payment)=='table' and type(payment.id)=='string' and payment.id==eventID
       and #eventID<=96 and eventID:match('^[%w%-]+$') and validStamp(payment.at,now)
       and type(payment.amountCopper)=='number' and payment.amountCopper%1==0
       and payment.amountCopper>0 and payment.amountCopper<=2147483647 then
       local recorder,claimant=member(payment.recordedBy,names),member(payment.claimant,names)
       if recorder and claimant then
        add({kind='bountyPayout',id=scope..':payout:'..entry.id..':'..eventID,at=payment.at,
         actor=recorder,target=target,claimant=claimant,amountCopper=payment.amountCopper,
         text='Manual payout recorded for '..claimant..' on '..target,source='Manual bounty payout receipt',
         manual=true,verified=false})
       end
      end
     end
    end
   end
  end
 end
 table.sort(events,eventLess)
 while #events>limit do table.remove(events) end
 return events
end
