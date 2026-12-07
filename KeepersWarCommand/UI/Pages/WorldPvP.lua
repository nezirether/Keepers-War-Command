-- War Room page: World PvP. Guild kill and guildmate death feeds with honest
-- evidence labels, danger zones, local scout reports and manual death reports.
local K=KWC
local Kit,S,P,W=K.Kit,K.WarRoomSkin,K.WarRoomPages,K.WarRoom2
local OWNER=S.OWNER

local page={id='pvp',title='World PvP',subtitle='Open-world kills, guildmate deaths and enemy scouting.',group='ops'}
local state={feed='ALL',query='',enemyQuery='',enemyIndex=1,watchIndex=1,view='FIELD'}
local list,side
-- The contract on this enemy, if the board has one: an active one first.
local function bountyFor(name)
 local wanted,closed=P.Lower(P.Short(name))
 for _,b in ipairs(KWCDB.bounties or {}) do
  local target=b.details and b.details.target or tostring(b.text or ''):match('^([^@%-|]+)')
  if target and P.Lower(P.Short(target:match('^%s*(.-)%s*$')))==wanted then
   if (b.status or 'ACTIVE')=='ACTIVE' then return b end
   closed=closed or b
  end
 end
 return closed
end
local function recentDeathPosition()
 local best,stamp
 for _,r in ipairs(KWCDB.worldPvPDeaths or {}) do
  if type(r)=='table' and K.Geo.ValidPosition(r.map,r.x,r.y) then
   local t=Kit.StampEpoch(r.at) or 0
   if not best or t>stamp then best,stamp=r,t end
  end
 end
 return best
end
local function dossiers() return K.PersonalPvP.IntelligenceDossiers(state.enemyQuery,KWCDB,Kit.StampEpoch) end
-- Reuse the already packaged master-library motifs in compact section headers.
local function sectionIcon(section,asset)
 local h=section.head
 local icon=h:CreateTexture(nil,'ARTWORK')
 icon:SetSize(22,22);icon:SetPoint('RIGHT',h,'RIGHT',-5,0)
 icon:SetTexture('Interface\\AddOns\\KeepersWarCommand\\Media\\WarRoomClassic\\WorldPvP\\'..asset..'.tga')
 h.text:ClearAllPoints();h.text:SetPoint('LEFT',12,0);h.text:SetPoint('RIGHT',icon,'LEFT',-5,0)
end

-- Evidence wording: confirmed (death recap named the killer), suspected
-- (recap evidence without a confirmed name), reported (victim's manual report),
-- unidentified. Never upgrades a suspicion to a confirmation.
local function evidence(r)
 local k=tostring(r.killer or '')
 local c=k:match('^Killed by: (.+)');if c then return 'Confirmed killer: '..c,'danger',c end
 local s=k:match('^Suspected: (.+)');if s then return 'Suspected attacker: '..s,'warn',s end
 if k=='Unknown Alliance attacker' or k=='Unidentified Alliance attacker' or k=='' then return 'Attacker unidentified','faint' end
 return 'Reported by victim: '..k,'warn',k
end

local function rows()
 local out={}
 if state.feed~='DEATHS' then
  for _,r in ipairs(KWCDB.worldPvPKills or {}) do
   local t=Kit.StampEpoch(r.at) or 0
   local count=r.count or 1
   local credit=count==0 and 'Killing blow (no honor)' or count>1 and (count..' honorable kills') or 'Honorable kill'
   local text=P.Short(r.killer)..(r.victim and (' killed '..r.victim) or ' reported a PvP kill')
   if P.Matches(text..' '..tostring(r.zone),state.query) then
    out[#out+1]={at=t,kind='kill',title=text,sub=tostring(r.zone or '?')..'   '..S.Code('faint')..credit..(r.method and count>0 and (' / '..r.method) or '')..(r.victim and '' or ' - victim not identified')..'|r',tone='good',enemy=(r.count==0 or r.count==1) and r.victim or nil}
   end
  end
 end
 if state.feed~='KILLS' then
  for _,r in ipairs(KWCDB.worldPvPDeaths or {}) do
   local t=r.epoch or Kit.StampEpoch(r.at) or 0
   local ev,tone,enemy=evidence(r)
   local text=P.Short(r.victim)..' was slain'
   if P.Matches(text..' '..tostring(r.zone)..' '..tostring(r.killer),state.query) then
    out[#out+1]={at=t,kind='death',title=text,sub=tostring(r.zone or '?')..'   '..S.Code(tone)..ev..'|r',tone='danger',record=r,enemy=ev:match('^Confirmed killer: ') and enemy or nil}
   end
  end
 end
 table.sort(out,function(a,b) return a.at>b.at end)
 return out
end

local function fill(row,it)
 row:Tone(it.tone);row.title:SetText(it.title);row.sub:SetText(it.sub)
 row.meta:SetText(Kit.Age(it.at));row.meta2:SetText(it.kind=='kill' and 'KILL' or 'DEATH')
 row:Select(false)
end

function page.Build(self,host)
 local left,right=P.Split(host,360)
 P.FitDetail(host,right,0.46,352,420,function() if side and self.host and self.host:IsShown() then self:Update() end end)
 local bar=P.Toolbar(left,{search=function(t) state.query=t;if list then list:ScrollTo(1) end;self:Update() end,searchHint='Search players and zones',
  segments={{'ALL','All'},{'KILLS','Kills'},{'DEATHS','Deaths'}},get=function() return state.feed end,
  set=function(v) state.feed=v;self:Update() end,segWidth=62})
 list=Kit.List(left,52,6,function(row) S.RowBuild(row);row.metaWidth=48;row:LayoutText();row:SetScript('OnClick',function(r)
  local enemy=r.item and r.item.enemy
  if type(enemy)~='string' or enemy=='' then return end
  state.view='ENEMY';state.enemyQuery=enemy;state.enemyIndex=1;state.enemyKey=enemy:lower();side.enemySearch:Set(enemy)
  -- A partial-name match must not select another player ahead of the clicked enemy.
  for i,e in ipairs(dossiers()) do if e.name:lower()==enemy:lower() then state.enemyIndex=i;break end end
  self:Update();side.scroll:SetVerticalScroll(0)
 end)
  P.RightClickName(row,function(r) return r.item and r.item.enemy end) end,fill)
 P.ListHeading(left,list,bar,'Activity')
 Kit.Paint(list.thumb,OWNER,'line','fill')
 list.empty=S.Empty(list,'No world PvP recorded yet','Guild kills appear when a guildmate earns an honorable kill in the open world; deaths when a guildmate running KWC dies to a player outside instances.',440)
 list.empty:SetPoint('TOPLEFT',4,-6)
 -- side panel
 local scroll,c=P.DrawerBody(right)
 side={stack=P.Stack(c,330),tabs={},scroll=scroll}
 for _,tab in ipairs({{'FIELD','Field Intel'},{'ENEMY','Enemies'},{'WATCH','Watchlist'}}) do
  local key=tab[1]
  local b=S.Button(c,tab[2],'secondary',function() state.view=key;self:Update();scroll:SetVerticalScroll(0) end,96,28,true)
  side.tabs[#side.tabs+1]=b;b.view=key
 end
 side.enemySearch=S.Field(c,'Find recorded enemy',330,48,'Name or partial name')
 -- Results follow typing; Enter and Search still work.
 side.enemySearch.edit:HookScript('OnTextChanged',function(_,byUser)
  if not byUser then return end
  local typed=side.enemySearch:Get()
  if typed==state.enemyQuery then return end
  state.enemyQuery=typed;state.enemyIndex=1;state.enemyKey=nil;self:Update()
 end)
 side.enemySearch.edit:SetScript('OnEnterPressed',function(edit)
  state.enemyQuery=side.enemySearch:Get();state.enemyIndex=1;state.enemyKey=nil;edit:ClearFocus();self:Update()
 end)
 side.enemyFind=S.Button(c,'Search','secondary',function() state.enemyQuery=side.enemySearch:Get();state.enemyIndex=1;state.enemyKey=nil;self:Update() end,150,30)
 side.enemyClear=S.Button(c,'Show all','secondary',function() side.enemySearch:Set('');state.enemyQuery='';state.enemyIndex=1;state.enemyKey=nil;self:Update() end,100,30)
 side.enemyRows={}
 for i=1,5 do
  local b=S.Button(c,'','secondary',function(btn) if btn.enemyKey then state.enemyKey=btn.enemyKey;state.enemyIndex=btn.resultIndex;self:Update() end end,330,26)
  b.text:ClearAllPoints();b.text:SetPoint('LEFT',8,0);b.text:SetPoint('RIGHT',-8,0)
  b.text:SetJustifyH('LEFT');if b.text.SetWordWrap then b.text:SetWordWrap(false) end;side.enemyRows[i]=b
 end
 side.dossier=P.Section(c,'Enemy dossier',330);sectionIcon(side.dossier,'Dossier')
 side.dossierStats=P.StatList(c)
 side.dossierCard=P.IdentityCard(c,330,{unknownIcon='Interface\\Icons\\INV_Misc_Bone_HumanSkull_01'})
 side.openBounty=S.Button(c,'Open contract','secondary',function() if side.bountyID then W.Show('bounties',{select=side.bountyID}) end end,150,28)
 side.postBounty=S.Button(c,'Post bounty','secondary',function()
  if side.bountyName and K.UI and K.UI.OpenBountyForName then K.UI.OpenBountyForName(side.bountyName) end
 end,150,28)
 side.enemyPrev=S.Button(c,'Previous','secondary',function() state.enemyIndex=math.max(1,math.floor((state.enemyIndex-1)/5)*5-4);state.enemyKey=nil;self:Update() end,88,30)
 side.enemyNext=S.Button(c,'Next','secondary',function() state.enemyIndex=math.floor((state.enemyIndex-1)/5)*5+6;state.enemyKey=nil;self:Update() end,88,30)
 side.watchDossier=S.Button(c,'Watch enemy','secondary',function()
  local e
  for _,candidate in ipairs(dossiers()) do if candidate.key==state.enemyKey then e=candidate;break end end
  if not e then return end
  local ok,err=K.PersonalPvP.SetWatched(e.name,not K.PersonalPvP.IsWatched(e.name))
  self:Update();if not ok then side.enemySearch:Error(err) end
 end,112,30)
 side.watchName=S.Field(c,'Watch an enemy',330,48,'Enemy name')
 local function addWatch()
  local ok,err=K.PersonalPvP.SetWatched(side.watchName:Get(),true)
  if not ok then side.watchName:Error(err);return end
  side.watchName:Set('');self:Update()
 end
 side.watchName.edit:SetScript('OnEnterPressed',function(edit) edit:ClearFocus();addWatch() end)
 side.watchAdd=S.Button(c,'Add to watchlist','secondary',addWatch,150,30)
 side.watchRows={}
 for i=1,6 do
  local b=S.Button(c,'','secondary',function(btn) if btn.enemyKey then state.watchKey=btn.enemyKey;state.watchIndex=btn.resultIndex;self:Update() end end,330,26)
  b.text:ClearAllPoints();b.text:SetPoint('LEFT',8,0);b.text:SetPoint('RIGHT',-8,0)
  b.text:SetJustifyH('LEFT');if b.text.SetWordWrap then b.text:SetWordWrap(false) end;side.watchRows[i]=b
 end
 side.watchList=P.Section(c,'Personal enemy watchlist',330);sectionIcon(side.watchList,'Watch')
 side.watchPrev=S.Button(c,'Previous','secondary',function() state.watchIndex=math.max(1,math.floor((state.watchIndex-1)/6)*6-5);state.watchKey=nil;self:Update() end,95,30)
 side.watchNext=S.Button(c,'Next','secondary',function() state.watchIndex=math.floor((state.watchIndex-1)/6)*6+7;state.watchKey=nil;self:Update() end,95,30)
 side.watchRemove=S.Button(c,'Remove','secondary',function()
  local e
  for _,candidate in ipairs(K.PersonalPvP.Watchlist()) do if candidate.key==state.watchKey then e=candidate;break end end
  if e then K.PersonalPvP.SetWatched(e.name,false);state.watchKey=nil;self:Update() end
 end,95,30)
 side.watchOpen=S.Button(c,'Open dossier','secondary',function()
  for _,candidate in ipairs(K.PersonalPvP.Watchlist()) do
   if candidate.key==state.watchKey then page.OnShow(self,{enemy=candidate.name});self:Update();side.scroll:SetVerticalScroll(0);break end
  end
 end,120,30)
 side.zones=P.Section(c,'Danger zones - last 24 hours',330)
 side.mapNote=S.Para(c,330,'faint',12)
 side.mapPin=S.Button(c,'Pin last death','secondary',function()
  local r=recentDeathPosition()
  if r and K.Geo.DropPin(r.map,r.x,r.y) then K.Say('Map pin placed at '..K.Geo.Format(r.x,r.y)..' in '..tostring(r.zone)..'.')
  else K.Say('Could not place a map pin here.') end
 end,150,30,true)
 side.mapCopy=S.Button(c,'Copy location','secondary',function()
  local r=recentDeathPosition()
  if r then Kit.CopyBox(OWNER,'Death location',tostring(r.zone)..' '..K.Geo.Format(r.x,r.y)) end
 end,150,30,true)
 side.scoutHead=S.Text(c,'kicker','faint');side.scoutHead:SetText('FILE A SCOUT REPORT')
 side.zone=S.Field(c,'Zone',330,55,'Where are they?')
 side.enemy=S.Field(c,'Enemy force',330,60,'Rogue group, raid, gankers...')
 side.cnt=CreateFrame('Frame',nil,c);side.cnt:SetSize(314,52)
 side.count=S.Field(side.cnt,'Count',100,3,'0');side.count:SetPoint('TOPLEFT')
 side.notes=S.Field(side.cnt,'Notes',190,100,'optional');side.notes:SetPoint('TOPRIGHT')
 side.zone.next,side.enemy.next,side.count.next=side.enemy,side.count,side.notes
 side.file=S.Button(c,'Save scout report','primary',function()
  local n=tonumber(side.count:Get())
  if side.zone:Get()=='' then side.zone:Error('Zone is required.');return end
  if side.enemy:Get()=='' then side.enemy:Error('Describe the enemy.');return end
  if not n or n<0 or n>999 or n~=math.floor(n) then side.count:Error('0-999');return end
  if K.WarRoom.ReportScout(side.zone:Get(),side.enemy:Get(),n,side.notes:Get()) then side.enemy:Set('');side.count:Set('');side.notes:Set('');self:Update() end
 end,170,30);side.file.keepWidth=true
 side.scoutNote=S.Para(c,330,'faint',12);side.scoutNote:SetText('Manual scout reports stay local. Automatic scouting can share sightings with the guild when enabled.')
 side.reports=P.Section(c,'Your recent scout reports',330)
 side.deathHead=S.Text(c,'kicker','faint');side.deathHead:SetText('REPORT YOUR OWN DEATH')
 side.killer=S.Field(c,'Who killed you?',330,48,'Enemy player name')
 side.report=S.Button(c,'Report to guild','secondary',function()
  local n=side.killer:Get();if n=='' then side.killer:Error('Enter the attacker name.');return end
  K.WorldPvPDeaths.Report(n);side.killer:Set('');self:Update()
 end,150,30);side.report.keepWidth=true
 side.zone:Set(P.HereZone())
 side.groups={FIELD={side.zones,side.mapNote,side.mapPin,side.mapCopy,side.scoutHead,side.zone,side.enemy,side.cnt,side.file,side.scoutNote,side.reports,side.deathHead,side.killer,side.report},ENEMY={side.postBounty,side.enemySearch,side.enemyFind,side.enemyClear,side.dossier,side.dossierStats,side.openBounty,side.enemyPrev,side.enemyNext,side.watchDossier},WATCH={side.watchOpen,side.watchName,side.watchAdd,side.watchList,side.watchPrev,side.watchNext,side.watchRemove}}
 for _,b in ipairs(side.enemyRows) do side.groups.ENEMY[#side.groups.ENEMY+1]=b end
 side.groups.ENEMY[#side.groups.ENEMY+1]=side.dossierCard
 for _,b in ipairs(side.watchRows) do side.groups.WATCH[#side.groups.WATCH+1]=b end
end

local function selectIndex(results,key,index)
 if key then for i,e in ipairs(results) do if e.key==key then return i end end end
 return math.max(1,math.min(index,#results))
end
local function lastReport(e)
 if not e or not e.latest or e.latest<=0 then return end
 return K.Clean(e.zone or '?',24)..', '..Kit.Age(e.latest)
end
local function browser(st,buttons,results,index,watched,known)
 local first=math.floor((index-1)/#buttons)*#buttons+1
 for i,b in ipairs(buttons) do
  local n=first+i-1;local e=results[n]
  b.enemyKey=e and e.key or nil;b.resultIndex=n
  if e then
   local seen=lastReport(known and known[e.key] or e)
   local active=watched and bountyFor(e.name)
   b:SetLabel(K.Clean(e.name,28)..(watched and K.PersonalPvP.IsWatched(e.name) and '  [WATCHED]' or '')..
    (active and (active.status or 'ACTIVE')=='ACTIVE' and '  [BOUNTY]' or '')..(seen and ('  '..S.Code('faint')..seen..'|r') or ''))
   b:SetSelected(n==index);st:Place(b,26,3)
  else b:Hide() end
 end
 return first
end

function page.OnShow(self,arg)
 if type(arg)=='table' and type(arg.enemy)=='string' and side then
  state.view,state.enemyQuery,state.enemyIndex,state.enemyKey='ENEMY',arg.enemy,1,arg.enemy:lower()
  side.enemySearch:Set(arg.enemy)
  for i,e in ipairs(dossiers()) do if e.name:lower()==arg.enemy:lower() then state.enemyIndex=i;break end end
 end
end
function page.Update(self)
 if not list then return end
 list:SetData(rows())
 local st=side.stack;st.width=math.max(1,st.parent:GetWidth()>0 and st.parent:GetWidth() or 314);st:Reset()
 -- Hide controls from inactive views before reflow; Stack:Reset alone does not hide them.
 for key,group in pairs(side.groups) do if key~=state.view then for _,f in ipairs(group) do f:Hide() end end end
 for _,b in ipairs(side.tabs) do b:SetSelected(b.view==state.view) end
 st:Actions(side.tabs,12)
 if state.view=='ENEMY' then
 local results=dossiers()
 state.enemyIndex=selectIndex(results,state.enemyKey,state.enemyIndex)
 local e=results[state.enemyIndex]
 state.enemyKey=e and e.key or nil
 local detail='No matching enemies in recent guild reports or personal records.'
 local groups={}
 if e then
  detail=K.Clean(e.name,48)..(K.PersonalPvP.IsWatched(e.name) and '  [Watched]' or '')
  -- Guild and personal counts stay in separate groups: they can overlap and are never added.
  if e.hasGuild then
   groups[#groups+1]={title='Guild reports',rows={{'Honorable kills',e.kills},{'No honor',e.noHonorBlows},{'Confirmed deaths',e.deaths},
    {'Last report',e.latest>0 and Kit.Age(e.latest) or 'Unknown age'},{'Last known zone',K.Clean(e.zone or '?',48)}}}
  else detail=detail..'\n'..S.Code('faint')..'No matching recent guild reports.|r' end
  local personal=e.personal
  if personal then
   groups[#groups+1]={title='Your encounters',rows={{'Honorable kills',personal.kills},{'No honor',personal.noHonorBlows},{'Deaths',personal.deaths}}}
  else detail=detail..'\n'..S.Code('faint')..'No matching personal records.|r' end
  detail=detail..'\n'..S.Code('faint')..'Recorded encounters only; totals may overlap.|r'
  local b=bountyFor(e.name)
  if b then
   local d,latest=b.details or {},b.sightings and b.sightings[1]
   local rows={{'Contract',b.status or 'ACTIVE'},{'Reward',d.reward and d.reward~='' and K.Clean(d.reward,40) or 'Unspecified'}}
   if latest then rows[#rows+1]={'Last sighting',K.Clean(latest.zone,40)..' / '..Kit.Age(latest.receivedAt)} end
   groups[#groups+1]={title='Bounty board',rows=rows}
  end
  side.bountyID=b and b.id
  side.bountyName=(not b or (b.status or 'ACTIVE')~='ACTIVE') and e.name or nil
 end
 if not e then side.bountyID,side.bountyName=nil,nil end
 side.dossier:Set(detail,'Enemy dossier ('..#results..')')
 side.enemyPrev:SetEnabledState(state.enemyIndex>5,'Beginning of results')
 side.enemyNext:SetEnabledState(math.floor((state.enemyIndex-1)/5)*5+5<#results,'End of results')
 st:Place(side.enemySearch,52,6)
 st:Actions({side.enemyFind,side.enemyClear},6)
 browser(st,side.enemyRows,results,state.enemyIndex,true)
 side.enemyPrev:SetLabel('Prev page');side.enemyNext:SetLabel('Next page')
 if #results>5 then st:Actions({side.enemyPrev,side.enemyNext},6) else side.enemyPrev:Hide();side.enemyNext:Hide() end
 if e then
  local PT=K.Design.Portrait
  local id=PT.AnyIdentity(e.name)
  local zone=e.zone and K.Clean(e.zone,40) or nil
  side.dossierCard:SetWidthFit(st.width)
  side.dossierCard:Set(e.name,id,id and id.level,{zone and ('Last known '..zone) or S.Code('faint')..'No zone on record|r',e.latest and e.latest>0 and (S.Code('faint')..'Last report '..Kit.Age(e.latest)..' ago|r') or nil})
  st:Place(side.dossierCard,side.dossierCard:GetHeight(),6)
 else side.dossierCard:Hide() end
 st:Place(side.dossier,nil,6)
 side.dossierStats:SetWidth(st.width);side.dossierStats:Set(groups)
 if #groups>0 then st:Place(side.dossierStats,nil,8) else side.dossierStats:Hide() end
 local contract={}
 if side.bountyID then contract[#contract+1]=side.openBounty else side.openBounty:Hide() end
 if side.bountyName then contract[#contract+1]=side.postBounty else side.postBounty:Hide() end
 if #contract>0 then st:Actions(contract,8) end
 side.watchDossier:SetEnabledState(e~=nil,'Select a recorded enemy first')
 local watched=e and K.PersonalPvP.IsWatched(e.name)
 -- Use the existing button label API, and keep the action explicit.
 side.watchDossier:SetLabel(watched and 'Unwatch enemy' or 'Watch enemy')
 st:Actions({side.watchDossier},8)
 return
 end
 if state.view=='WATCH' then
 local watches=K.PersonalPvP.Watchlist()
 state.watchIndex=selectIndex(watches,state.watchKey,state.watchIndex)
 local selected=watches[state.watchIndex]
 state.watchKey=selected and selected.key or nil
 side.watchList:Set(selected and (K.Clean(selected.name,48)..'  ('..state.watchIndex..' / '..#watches..')\nLocal alerts use Bounty alert settings; active bounties take priority.') or 'Add an exact enemy name or watch a dossier. Alerts use Bounty alert settings.', 'Personal watchlist ('..#watches..'/200)')
 side.watchPrev:SetEnabledState(state.watchIndex>6,'Beginning of watchlist')
 side.watchNext:SetEnabledState(math.floor((state.watchIndex-1)/6)*6+6<#watches,'End of watchlist')
 side.watchRemove:SetEnabledState(selected~=nil,'No enemy selected')
 st:Place(side.watchName,52,8);st:Actions({side.watchAdd},8)
 local known={}
 for _,e in ipairs(K.PersonalPvP.IntelligenceDossiers('',KWCDB,Kit.StampEpoch)) do known[e.key]=e end
 st:Place(side.watchList,nil,8);browser(st,side.watchRows,watches,state.watchIndex,false,known)
 if selected and known[selected.key] then st:Actions({side.watchOpen},8) else side.watchOpen:Hide() end
 side.watchPrev:SetLabel('Prev page');side.watchNext:SetLabel('Next page')
 if #watches>6 then st:Actions({side.watchPrev,side.watchNext,side.watchRemove},8) else side.watchPrev:Hide();side.watchNext:Hide();if selected then st:Actions({side.watchRemove},8) else side.watchRemove:Hide() end end
 return
 end

 local z=K.DangerZones.Summarize(KWCDB.worldPvPDeaths or {},time(),86400,5)
 local lines={}
 for _,e in ipairs(z) do lines[#lines+1]=K.DangerZones.FormatLine(e) end
 side.zones:Set(#lines>0 and table.concat(lines,'\n') or S.Code('faint')..'No guildmate deaths in the last day.|r');st:Place(side.zones,nil,8)
 local pos=recentDeathPosition()
 side.mapNote:SetText(pos and ('Last recorded local death location: '..K.Clean(tostring(pos.zone or '?'),55)..'  '..K.Geo.Format(pos.x,pos.y)..' / '..Kit.Age(Kit.StampEpoch(pos.at) or 0)..'. Historical location, not a live enemy position.') or 'No local death coordinates recorded. Guild reports contain zone names only.')
 st:Place(side.mapNote,nil,8)
 side.mapPin:SetEnabledState(pos~=nil and K.Geo.CanDropPin(),'No valid coordinates or waypoint API unavailable.')
 side.mapCopy:SetEnabledState(pos~=nil,'No valid coordinates recorded.')
 if pos then st:Actions({side.mapPin,side.mapCopy},14) else side.mapPin:Hide();side.mapCopy:Hide() end
 st:Place(side.scoutHead,14,8);st:Place(side.zone,52,8);st:Place(side.enemy,52,8);st:Place(side.cnt,52,12);st:Place(side.file,30,8)
 st:Place(side.scoutNote,nil,14)
 local r={}
 for i,x in ipairs(KWCDB.scoutReports or {}) do if i>4 then break end;r[#r+1]=x.zone..': '..x.enemy..' x'..x.count..S.Code('faint')..'  '..Kit.Age(x.created)..'|r' end
 side.reports:Set(#r>0 and table.concat(r,'\n') or S.Code('faint')..'None yet.|r');st:Place(side.reports,nil,18)
 local dead=UnitIsDeadOrGhost and UnitIsDeadOrGhost('player')
 st:Place(side.deathHead,14,8);st:Place(side.killer,52,8);st:Place(side.report,30,10)
 side.report:SetEnabledState(dead and true or false,'Available only while you are dead or a ghost in the open world, if the automatic death recap could not name the attacker.')
end
W.Register(page)
