-- War Room page: World PvP battlefield intelligence. Textured activity rows (honorable kills, killing
-- blows without honor, deaths, sightings) with verified enemy portraits, structured danger-zone cards,
-- enemy and watchlist dossiers, and on-demand scout and death report forms. Every figure comes from
-- records the engines already keep; nothing is estimated and unknowns stay unknown.
local K=KWC
local Kit,S,P,W=K.Kit,K.WarRoomSkin,K.WarRoomPages,K.WarRoom2
local OWNER=S.OWNER

local page={id='pvp',title='World PvP',subtitle='Open-world kills, guildmate deaths and enemy scouting.',group='ops'}
local state={feed='ALL',query='',enemyQuery='',enemyIndex=1,watchIndex=1,view='FIELD',scoutOpen=false,deathOpen=false}
local list,side,header
local SKULL='Interface\\Icons\\INV_Misc_Bone_HumanSkull_01'
local ICON='Interface\\Icons\\'
local MARKS='Interface\\AddOns\\KeepersWarCommand\\Media\\WarRoomClassic\\WorldPvP\\'
-- The four kinds of intelligence, each visibly its own: icon, label, accent and the plate tint.
local KINDS={
 honor={label='HONORABLE KILL',short='HONOR KILL',tone={0.55,0.86,0.5},tint={0.78,1,0.8},icon=SKULL},
 blow={label='KILLING BLOW - NO HONOR',short='NO HONOR',tone={0.74,0.82,0.6},tint={0.92,1,0.9},icon=SKULL},
 death={label='GUILD DEATH',short='DEATH',tone={0.93,0.42,0.38},tint={1,0.76,0.72},icon=SKULL},
 sighting={label='ENEMY SIGHTING',short='SIGHTING',tone={0.96,0.76,0.36},tint={1,0.93,0.76},icon=ICON..'INV_Misc_Eye_01'},
}
page.Kinds=KINDS
local ROW_H,ROW_GAP=46,3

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
local function dossiers()
 local list=K.PersonalPvP.IntelligenceDossiers(state.enemyQuery,KWCDB,Kit.StampEpoch)
 -- A private note that matches the search surfaces its enemy even without recorded encounters.
 local N=K.PersonalEnemyNotes
 if N and state.enemyQuery~='' then
  local have={}
  for _,e in ipairs(list) do have[tostring(e.name):lower()]=true end
  for _,rec in ipairs(N.List(state.enemyQuery)) do
   local lname=rec.name:lower()
   if not have[lname] then
    have[lname]=true
    list[#list+1]={key=lname,name=rec.name,kills=0,noHonorBlows=0,deaths=0,latest=0,hasGuild=false}
   end
  end
 end
 return list
end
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

-- All activity records, newest first. kind: honor | blow | death | sighting.
local function allRows()
 local out={}
 for _,r in ipairs(KWCDB.worldPvPKills or {}) do
  local t=Kit.StampEpoch(r.at) or 0
  local count=r.count or 1
  local kind=count==0 and 'blow' or 'honor'
  local detail=count==0 and 'Killing blow, no honor awarded' or count>1 and (count..' honorable kills') or 'Honorable kill'
  local who=P.Short(r.killer)
  out[#out+1]={at=t,kind=kind,title=who..(r.victim and (' killed '..r.victim) or ' reported a PvP kill'),
   zone=tostring(r.zone or '?'),detail=detail..(r.method and count>0 and (' / '..r.method) or '')..(r.victim and '' or ' - victim not identified'),
   enemy=(count==0 or count==1) and r.victim or nil,portrait=r.victim,names={r.killer,r.victim}}
 end
 for _,r in ipairs(KWCDB.worldPvPDeaths or {}) do
  local t=r.epoch or Kit.StampEpoch(r.at) or 0
  local ev,tone,named=evidence(r)
  -- The portrait is the guildmate who fell (their verified race and class), with the red X across it.
  out[#out+1]={at=t,kind='death',title=P.Short(r.victim)..' was slain',zone=tostring(r.zone or '?'),detail=ev,detailTone=tone,
   record=r,enemy=ev:match('^Confirmed killer: ') and named or nil,portrait=r.victim,names={r.victim,named,r.killer}}
 end
 -- Sightings: guild-reported sightings on active bounties, and this player's own scout reports.
 for _,b in ipairs(KWCDB.bounties or {}) do
  if (b.status or 'ACTIVE')=='ACTIVE' then
   local target=b.details and b.details.target or tostring(b.text or ''):match('^([^@%-|]+)')
   for _,s in ipairs(b.sightings or {}) do
    if s.receivedAt and s.zone then
     out[#out+1]={at=s.receivedAt,kind='sighting',title=P.Short(target or '?')..' sighted',zone=tostring(s.zone),
      detail='Reported by '..P.Short(s.who or '?')..' - bounty target',enemy=target,portrait=target,names={target,s.who}}
    end
   end
  end
 end
 for _,x in ipairs(KWCDB.scoutReports or {}) do
  if x.created and x.zone then
   out[#out+1]={at=x.created,kind='sighting',title=tostring(x.count or '?')..' x '..tostring(x.enemy or 'enemy'),zone=tostring(x.zone),
    detail='Your scout report (local)'..((x.notes and x.notes~='') and (' - '..tostring(x.notes)) or ''),names={x.enemy}}
  end
 end
 table.sort(out,function(a,b) return a.at>b.at end)
 return out
end
local function rows()
 local out={}
 for _,it in ipairs(allRows()) do
  local keep=state.feed=='ALL' or (state.feed=='KILLS' and (it.kind=='honor' or it.kind=='blow'))
   or (state.feed=='DEATHS' and it.kind=='death') or (state.feed=='SIGHT' and it.kind=='sighting')
  if keep and P.Matches(it.title..' '..it.zone..' '..tostring(it.detail),state.query) then out[#out+1]=it end
 end
 return out
end
page.Rows=rows

-- Counts for the header: the last 24 hours of recorded activity.
local function dayCounts(now)
 local c={honor=0,blow=0,death=0,sighting=0}
 for _,it in ipairs(allRows()) do if it.at and now-it.at<=86400 then c[it.kind]=c[it.kind]+1 end end
 return c
end

------------------------------------------------------------------ activity rows
local function buildRow(row)
 row.plate=P.Slices(row,'BACKGROUND',0)
 row.stripe=row:CreateTexture(nil,'ARTWORK');row.stripe:SetWidth(3);row.stripe:SetPoint('TOPLEFT',row,'TOPLEFT',3,-4);row.stripe:SetPoint('BOTTOMLEFT',row,'BOTTOMLEFT',3,4)
 row.faceOpts={unknownIcon=SKULL}
 row.face=K.Design.Portrait.Build(row,36,row.faceOpts);row.face:SetPoint('LEFT',row,'LEFT',9,0)
 -- Painted outcome mark across the portrait: a green check for a kill, a red X for a death.
 row.markHolder=CreateFrame('Frame',nil,row);row.markHolder:SetFrameLevel(row.face:GetFrameLevel()+4);row.markHolder:SetAllPoints(row.face)
 row.mark=row.markHolder:CreateTexture(nil,'OVERLAY');row.mark:SetSize(24,24);row.mark:SetPoint('BOTTOMLEFT',row.face,'BOTTOMLEFT',-5,-6)
 row.title=Kit.Text(row,OWNER,'display',14,'text');row.title:SetJustifyH('LEFT');if row.title.SetWordWrap then row.title:SetWordWrap(false) end
 row.sub=S.Text(row,'small','muted');row.sub:SetJustifyH('LEFT');if row.sub.SetWordWrap then row.sub:SetWordWrap(false) end
 row.chip=S.Text(row,'kicker','faint');row.chip:SetJustifyH('RIGHT')
 row.age=S.Text(row,'small','faint');row.age:SetJustifyH('RIGHT')
 row.hover=row:CreateTexture(nil,'HIGHLIGHT');row.hover:SetAllPoints(row);row.hover:SetColorTexture(1,0.95,0.8,0.07)
 function row:Fit()
  local w=self:GetWidth();if w<=0 then w=600 end
  local k=self.item and KINDS[self.item.kind] or KINDS.honor
  P.FitSlices(self.plate,P.PlatePath('row_normal'),20,20,512,64,w,ROW_H)
  local it=self.item
  self.chip:SetText(it and (((w<520 and k.short or k.label)..'  '..S.Code('faint')..(it.at and it.at>0 and Kit.Age(it.at) or '')..'|r')) or '')
  local chipW=math.min(math.floor(w*0.55),math.max(60,(self.chip:GetStringWidth() or 120)+6))
  self.chip:ClearAllPoints();self.chip:SetPoint('TOPRIGHT',self,'TOPRIGHT',-12,-8);self.chip:SetWidth(chipW)
  self.title:ClearAllPoints();self.title:SetPoint('TOPLEFT',self,'TOPLEFT',54,-6);self.title:SetPoint('RIGHT',self.chip,'LEFT',-8,0)
  self.sub:ClearAllPoints();self.sub:SetPoint('TOPLEFT',self,'TOPLEFT',54,-25);self.sub:SetPoint('RIGHT',self,'RIGHT',-12,0)
 end
 row:HookScript('OnSizeChanged',row.Fit)
 row:SetScript('OnClick',function(r,button)
  if button=='RightButton' then return end
  local enemy=r.item and r.item.enemy
  if type(enemy)~='string' or enemy=='' then return end
  state.view='ENEMY';state.dossierOpen=true;state.enemyQuery=enemy;state.enemyIndex=1;state.enemyKey=enemy:lower();side.enemySearch:Set(enemy)
  -- A partial-name match must not select another player ahead of the clicked enemy.
  for i,e in ipairs(dossiers()) do if e.name:lower()==enemy:lower() then state.enemyIndex=i;break end end
  page:Update();side.scroll:SetVerticalScroll(0)
 end)
 P.RightClickName(row,function(r) return r.item and (r.item.enemy or r.item.portrait) end)
 Kit.Tooltip(row,function(self) return self.item and self.item.title end,function(self)
  local it=self.item;if not it then return end
  local lines={KINDS[it.kind].label,it.zone..(it.at and it.at>0 and ('  -  '..Kit.Age(it.at)..' ago') or ''),tostring(it.detail or '')}
  if self.identity then for _,l in ipairs(K.Design.Portrait.Lines(self.identity)) do lines[#lines+1]=l end end
  if it.enemy then lines[#lines+1]='Click for the enemy dossier. Right-click for actions.' end
  return table.concat(lines,'\n')
 end)
end
local function fill(row,it)
 local k=KINDS[it.kind]
 P.TintSlices(row.plate,k.tint[1],k.tint[2],k.tint[3])
 row.stripe:SetColorTexture(k.tone[1],k.tone[2],k.tone[3],1)
 row.faceOpts.unknownIcon=k.icon
 row.identity=it.portrait and K.Design.Portrait.AnyIdentity(it.portrait) or nil
 row.face:Set(row.identity,it.portrait or it.title)
 if it.kind=='death' then row.mark:SetTexture(MARKS..'Mark_Death');row.mark:SetVertexColor(1,1,1,1);row.mark:Show()
 elseif it.kind=='honor' then row.mark:SetTexture(MARKS..'Mark_Kill');row.mark:SetVertexColor(1,1,1,1);row.mark:Show()
 elseif it.kind=='blow' then row.mark:SetTexture(MARKS..'Mark_Kill');row.mark:SetVertexColor(0.78,0.86,0.66,0.85);row.mark:Show() -- no honor: the same check, subdued
 else row.mark:Hide() end
 local names=it.names or {}
 row.title:SetText(P.Scrub(it.title,unpack(names,1,4)))
 row.sub:SetText(tostring(P.Where(it.zone))..'   '..S.Code(it.detailTone or 'faint')..P.Scrub(tostring(it.detail or ''),unpack(names,1,4))..'|r')
 row.chip:SetTextColor(k.tone[1],k.tone[2],k.tone[3],1)
 row.age:SetText('')
 row:Fit()
end

------------------------------------------------------------------ danger-zone cards
local function buildZoneCard(parent)
 local f=CreateFrame('Frame',nil,parent);f:SetSize(330,46)
 f.plate=P.Slices(f,'BACKGROUND',0)
 f.icon=f:CreateTexture(nil,'ARTWORK');f.icon:SetSize(30,30);f.icon:SetPoint('LEFT',f,'LEFT',10,0);f.icon:SetTexture(ICON..'INV_Misc_Map_01')
 f.name=Kit.Text(f,OWNER,'display',13,'text');f.name:SetPoint('TOPLEFT',f,'TOPLEFT',48,-6);f.name:SetPoint('RIGHT',f,'RIGHT',-70,0);f.name:SetJustifyH('LEFT')
 if f.name.SetWordWrap then f.name:SetWordWrap(false) end
 f.counts=S.Text(f,'small','muted');f.counts:SetPoint('TOPLEFT',f,'TOPLEFT',48,-24);f.counts:SetPoint('RIGHT',f,'RIGHT',-70,0);f.counts:SetJustifyH('LEFT')
 f.age=S.Text(f,'small','faint');f.age:SetPoint('TOPRIGHT',f,'TOPRIGHT',-10,-8);f.age:SetJustifyH('RIGHT')
 f.barBack=f:CreateTexture(nil,'ARTWORK');f.barBack:SetHeight(4);f.barBack:SetPoint('BOTTOMLEFT',f,'BOTTOMLEFT',48,6);f.barBack:SetPoint('BOTTOMRIGHT',f,'BOTTOMRIGHT',-10,6);f.barBack:SetColorTexture(0.05,0.04,0.03,0.9)
 f.deathBar=f:CreateTexture(nil,'OVERLAY');f.deathBar:SetHeight(4);f.deathBar:SetPoint('BOTTOMLEFT',f.barBack,'BOTTOMLEFT');f.deathBar:SetColorTexture(0.93,0.42,0.38,1)
 f.killBar=f:CreateTexture(nil,'OVERLAY');f.killBar:SetHeight(4);f.killBar:SetPoint('BOTTOMLEFT',f.deathBar,'BOTTOMRIGHT');f.killBar:SetColorTexture(0.55,0.86,0.5,1)
 f:EnableMouse(true)
 f:SetScript('OnEnter',function(self)
  if not (GameTooltip and self.tip) then return end
  GameTooltip:SetOwner(self,'ANCHOR_RIGHT');GameTooltip:SetText(self.zone or '',1,1,1);GameTooltip:AddLine(self.tip,0.85,0.82,0.76,true);GameTooltip:Show()
 end)
 f:SetScript('OnLeave',function() if GameTooltip then GameTooltip:Hide() end end)
 return f
end
local function fillZoneCard(f,e,kills,maxTotal,width)
 P.FitSlices(f.plate,P.PlatePath('row_normal'),20,20,512,64,width,46)
 P.TintSlices(f.plate,1,0.8,0.76)
 f.zone=P.Where(e.zone)
 f.name:SetText(P.Where(e.zone))
 f.counts:SetText(S.Code('danger')..e.count..' death'..(e.count==1 and '' or 's')..'|r   '..S.Code('good')..kills..' kill'..(kills==1 and '' or 's')..'|r'..
  (e.confirmed>0 and ('   '..S.Code('faint')..e.confirmed..' confirmed killer'..(e.confirmed==1 and '' or 's')..'|r') or ''))
 f.age:SetText(e.last and e.last>0 and (Kit.Age(e.last)..' ago') or '')
 local barW=math.max(1,f.barBack:GetWidth() or 200)
 if barW<=1 then barW=width-58 end
 local scale=barW/math.max(1,maxTotal)
 f.deathBar:SetWidth(math.max(1,e.count*scale));f.killBar:SetWidth(math.max(0.01,kills*scale))
 f.tip='Recorded in the last 24 hours: '..e.count..' guildmate death(s) and '..kills..' guild kill(s) in this zone. Counts come from saved guild records only; they are not a live threat estimate.'
end

page.Counts=dayCounts

-- Evidence label for one history entry; name-only evidence stays visibly distinct from GUID-linked evidence.
local function historyLabel(h)
 local what
 if h.kind=='kill' then what='Guild kill report'
 elseif h.confidence=='confirmed' then what='Guild death - confirmed killer'
 elseif h.confidence=='suspected' then what='Guild death - suspected killer'
 else what='Guild death - reported by victim' end
 return what,h.guid and 'GUID-linked' or 'name only'
end
local HISTORY_SHOWN=8
function page.HistoryLines(name,guid,query)
 local D=K.EnemyDossier;local d=D and D.Get(name,guid)
 if not d then return {},0,0 end
 local out,total={},#d.history
 for _,h in ipairs(d.history) do
  local what,link=historyLabel(h)
  local line=(h.at and h.at>0 and (Kit.Age(h.at)..' ago') or 'Unknown time')..'  -  '..what..'  -  '..K.Clean(h.zone or 'Unknown zone',40)
  if P.Matches(line..' '..link..' '..tostring(h.method or ''),query or '') then
   local shown=P.Concealed() and ((h.at and h.at>0 and (Kit.Age(h.at)..' ago') or 'Unknown time')..'  -  '..what..'  -  '..tostring(P.Where(h.zone or 'Unknown zone'))) or line
   out[#out+1]=S.Code(h.kind=='kill' and 'good' or 'danger')..shown..'|r  '..S.Code('faint')..'('..link..')|r'
  end
 end
 return out,total,#d.history
end
function page.Build(self,host)
 local left,right=P.Split(host,360)
 P.FitDetail(host,right,0.38,300,430,function() if side and self.host and self.host:IsShown() then self:Update() end end)
 header=P.FactionHeader(left,'world_pvp_header',56)
 header:SetPoint('TOPLEFT',left,'TOPLEFT',0,0);header:SetPoint('TOPRIGHT',left,'TOPRIGHT',0,0)
 local bar=P.Toolbar(left,{search=function(t) state.query=t;if list then list:ScrollTo(1) end;self:Update() end,searchHint='Search players and zones',
  segments={{'ALL','All'},{'KILLS','Kills'},{'DEATHS','Deaths'},{'SIGHT','Sightings'}},get=function() return state.feed end,
  set=function(v) state.feed=v;self:Update() end,segWidth=66})
 bar:ClearAllPoints();bar:SetPoint('TOPLEFT',header,'BOTTOMLEFT',0,-8);bar:SetPoint('TOPRIGHT',header,'BOTTOMRIGHT',0,-8)
 list=Kit.List(left,ROW_H,ROW_GAP,buildRow,fill)
 P.ListHeading(left,list,bar,'Activity')
 Kit.Paint(list.thumb,OWNER,'line','fill')
 list.empty=S.Empty(list,'No world PvP recorded yet','Guild kills appear when a guildmate earns an honorable kill in the open world; deaths when a guildmate running KWC dies to a player outside instances. Sightings come from bounty reports and your scout reports.',440)
 list.empty:SetPoint('TOPLEFT',4,-6)
 -- side panel
 local scroll,c=P.DrawerBody(right)
 side={stack=P.Stack(c,330),tabs={},scroll=scroll}
 for _,tab in ipairs({{'FIELD','Field Intel'},{'ENEMY','Enemies'},{'WATCH','Watchlist'}}) do
  local key=tab[1]
  local b=S.Button(c,tab[2],'secondary',function() state.view=key;self:Update();scroll:SetVerticalScroll(0) end,96,28,true)
  side.tabs[#side.tabs+1]=b;b.view=key
 end
 side.enemySearch=S.Field(c,'Find recorded enemy or note',330,48,'Name, partial name or note text')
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
  local b=S.Button(c,'','secondary',function(btn) if btn.enemyKey then state.enemyKey=btn.enemyKey;state.enemyIndex=btn.resultIndex;state.listScroll=scroll:GetVerticalScroll();state.dossierOpen=true;self:Update();scroll:SetVerticalScroll(0) end end,330,34)
  b.text:ClearAllPoints();b.text:SetPoint('LEFT',38,0);b.text:SetPoint('RIGHT',-8,0)
  b.text:SetJustifyH('LEFT');if b.text.SetWordWrap then b.text:SetWordWrap(false) end;side.enemyRows[i]=b
 end
 side.dossierBack=S.Button(c,'< Back to results','secondary',function()
  state.dossierOpen=false;state.noteOpen=false;page:Update();scroll:SetVerticalScroll(state.listScroll or 0)
 end,170,28)
 side.dossier=P.Section(c,'Enemy dossier',330);sectionIcon(side.dossier,'Dossier')
 -- Private notes: this character only, never shared. Search the notes from the enemy search box above.
 side.noteHead=S.Text(c,'kicker','faint');side.noteHead:SetText('PRIVATE NOTE  -  THIS CHARACTER ONLY')
 side.noteText=S.Para(c,330,'text',13)
 side.noteEdit=S.Button(c,'Add note','secondary',function() state.noteOpen=not state.noteOpen;page:Update() end,110,28)
 side.noteField=S.Field(c,'Note (240 characters, never shared)',330,240,'What do you know about this enemy?')
 side.noteSave=S.Button(c,'Save note','primary',function()
  local e=side.noteTarget;if not e then return end
  local ok,err=K.PersonalEnemyNotes.Set(e.name,side.noteField:Get(),e.guid)
  if not ok then side.noteField:Error(tostring(err or 'Could not save the note.'));return end
  state.noteOpen=false;page:Update()
 end,110,28)
 side.noteDelete=S.Button(c,'Delete note','ghost',function()
  local e=side.noteTarget;if e then K.PersonalEnemyNotes.Remove(e.name,e.guid) end
  state.noteOpen=false;page:Update()
 end,110,28)
 side.noteCancel=S.Button(c,'Cancel','ghost',function() state.noteOpen=false;page:Update() end,80,28)
 side.noteField.edit:SetScript('OnEnterPressed',function() side.noteSave:Click() end)
 -- Your battle record: kills, deaths, K/D and streaks from KWC-recorded open-world events.
 side.record=CreateFrame('Frame',nil,c);side.record:SetSize(330,60)
 side.record.plate=P.Slices(side.record,'BACKGROUND',0)
 side.record.cells={}
 for i,label in ipairs({'KILLS','DEATHS','K / D','STREAK now / best'}) do
  local cell={value=Kit.Text(side.record,OWNER,'narrow',20,'text'),label=S.Text(side.record,'kicker','faint')}
  S.Kick(cell.label,label);side.record.cells[i]=cell
 end
 side.record:EnableMouse(true)
 side.record:SetScript('OnEnter',function(self)
  if not GameTooltip then return end
  GameTooltip:SetOwner(self,'ANCHOR_RIGHT');GameTooltip:SetText('Your battle record',1,1,1)
  GameTooltip:AddLine(self.tip or '',0.85,0.82,0.76,true);GameTooltip:Show()
 end)
 side.record:SetScript('OnLeave',function() if GameTooltip then GameTooltip:Hide() end end)
 side.dossierStats=P.StatList(c)
 -- Encounter history (read-only, from K.EnemyDossier): searchable by zone, kind or evidence label.
 side.histHead=S.Text(c,'kicker','faint');side.histHead:SetText('ENCOUNTER HISTORY')
 side.histSearch=S.Field(c,'Search this enemy\'s history',330,48,'Zone, kill, death, suspected...')
 side.histSearch.edit:HookScript('OnTextChanged',function(_,byUser)
  if not byUser then return end
  state.histQuery=side.histSearch:Get();page:Update()
 end)
 side.histText=S.Para(c,330,'text',12)
 side.dossierCard=P.IdentityCard(c,330,{unknownIcon=SKULL})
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
  local b=S.Button(c,'','secondary',function(btn) if btn.enemyKey then state.watchKey=btn.enemyKey;state.watchIndex=btn.resultIndex;self:Update() end end,330,34)
  b.text:ClearAllPoints();b.text:SetPoint('LEFT',38,0);b.text:SetPoint('RIGHT',-8,0)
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
 -- Field Intel: report buttons (forms open on demand), danger-zone cards, map location, recent scout reports.
 side.openScout=S.Button(c,'File scout report','primary',function() state.scoutOpen=not state.scoutOpen;if state.scoutOpen then state.deathOpen=false end;self:Update() end,150,30)
 side.openDeath=S.Button(c,'Report my death','secondary',function() state.deathOpen=not state.deathOpen;if state.deathOpen then state.scoutOpen=false end;self:Update() end,150,30)
 side.openScout.tipBody='Tell the guild where enemies are. Opens the scout report form.'
 side.zonesHead=S.Text(c,'kicker','faint');side.zonesHead:SetText('DANGER ZONES  -  LAST 24 HOURS')
 side.zoneCards={}
 for i=1,5 do side.zoneCards[i]=buildZoneCard(c) end
 side.zoneEmpty=S.Para(c,330,'faint',12)
 side.mapNote=S.Para(c,330,'faint',12)
 side.mapPin=S.Button(c,'Pin last death','secondary',function()
  local r=recentDeathPosition()
  if r and K.Geo.DropPin(r.map,r.x,r.y) then K.Say(P.Concealed() and 'Map pin placed.' or ('Map pin placed at '..K.Geo.Format(r.x,r.y)..' in '..tostring(r.zone)..'.'))
  else K.Say('Could not place a map pin here.') end
 end,150,30,true)
 side.mapCopy=S.Button(c,'Copy location','secondary',function()
  local r=recentDeathPosition()
  if r and not P.Concealed() then Kit.CopyBox(OWNER,'Death location',tostring(r.zone)..' '..K.Geo.Format(r.x,r.y)) end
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
  if K.WarRoom.ReportScout(side.zone:Get(),side.enemy:Get(),n,side.notes:Get()) then side.enemy:Set('');side.count:Set('');side.notes:Set('');state.scoutOpen=false;self:Update() end
 end,170,30);side.file.keepWidth=true
 side.scoutCancel=S.Button(c,'Cancel','ghost',function() state.scoutOpen=false;self:Update() end,90,30);side.scoutCancel.keepWidth=true
 side.scoutNote=S.Para(c,330,'faint',12);side.scoutNote:SetText('Manual scout reports stay local. Automatic scouting can share sightings with the guild when enabled.')
 side.reports=P.Section(c,'Your recent scout reports',330)
 side.deathHead=S.Text(c,'kicker','faint');side.deathHead:SetText('REPORT YOUR OWN DEATH')
 side.killer=S.Field(c,'Who killed you?',330,48,'Enemy player name')
 side.report=S.Button(c,'Report to guild','secondary',function()
  local n=side.killer:Get();if n=='' then side.killer:Error('Enter the attacker name.');return end
  K.WorldPvPDeaths.Report(n);side.killer:Set('');state.deathOpen=false;self:Update()
 end,150,30);side.report.keepWidth=true
 side.deathCancel=S.Button(c,'Cancel','ghost',function() state.deathOpen=false;self:Update() end,90,30);side.deathCancel.keepWidth=true
 side.zone:Set(P.HereZone())
 local zoneFrames={side.zonesHead,side.zoneEmpty}
 for _,z in ipairs(side.zoneCards) do zoneFrames[#zoneFrames+1]=z end
 side.groups={FIELD={side.record,side.openScout,side.openDeath,side.mapNote,side.mapPin,side.mapCopy,side.scoutHead,side.zone,side.enemy,side.cnt,side.file,side.scoutCancel,side.scoutNote,side.reports,side.deathHead,side.killer,side.report,side.deathCancel},
  ENEMY={side.dossierBack,side.histHead,side.histSearch,side.histText,side.noteHead,side.noteText,side.noteEdit,side.noteField,side.noteSave,side.noteDelete,side.noteCancel,side.postBounty,side.enemySearch,side.enemyFind,side.enemyClear,side.dossier,side.dossierStats,side.openBounty,side.enemyPrev,side.enemyNext,side.watchDossier},
  WATCH={side.watchOpen,side.watchName,side.watchAdd,side.watchList,side.watchPrev,side.watchNext,side.watchRemove}}
 for _,f in ipairs(zoneFrames) do side.groups.FIELD[#side.groups.FIELD+1]=f end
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
 return K.Clean(P.Where(e.zone or '?'),24)..', '..Kit.Age(e.latest)
end
local function browser(st,buttons,results,index,watched,known)
 local first=math.floor((index-1)/#buttons)*#buttons+1
 local PT=K.Design.Portrait
 for i,b in ipairs(buttons) do
  local n=first+i-1;local e=results[n]
  b.enemyKey=e and e.key or nil;b.resultIndex=n
  if not b.portrait then b.portrait=PT.Build(b,26,{unknownIcon=SKULL});b.portrait:SetPoint('LEFT',b,'LEFT',6,0);b.portrait:SetFrameLevel(b:GetFrameLevel()+2) end
  if e then
   local seen=lastReport(known and known[e.key] or e)
   local active=watched and bountyFor(e.name)
   b.portrait:Set(PT.AnyIdentity(e.name),e.name);b.portrait:Show()
   b:SetLabel(K.Clean(P.Who(e.name),28)..(watched and K.PersonalPvP.IsWatched(e.name) and '  [WATCHED]' or '')..
    (active and (active.status or 'ACTIVE')=='ACTIVE' and '  [BOUNTY]' or '')..(K.PersonalEnemyNotes and K.PersonalEnemyNotes.Get(e.name) and '  [NOTE]' or '')..(seen and ('  '..S.Code('faint')..seen..'|r') or ''))
   b:SetSelected(n==index);st:Place(b,34,3)
  else b:Hide();b.portrait:Hide() end
 end
 return first
end

function page.OnShow(self,arg)
 if type(arg)=='table' and type(arg.enemy)=='string' and side then
  state.view,state.enemyQuery,state.enemyIndex,state.enemyKey='ENEMY',arg.enemy,1,arg.enemy:lower();state.dossierOpen=true
  side.enemySearch:Set(arg.enemy)
  for i,e in ipairs(dossiers()) do if e.name:lower()==arg.enemy:lower() then state.enemyIndex=i;break end end
 end
end
function page.Update(self)
 if not list then return end
 local feed=rows()
 list:SetData(feed)
 if #feed==0 and state.query=='' and state.feed=='ALL' then
  local arch=KWCDB.unscopedGuildArchive and KWCDB.unscopedGuildArchive.worldPvPHistoryBeforeGuildScope
  local hasArchive=type(arch)=='table' and #arch>0
  if hasArchive then
   list.empty:Set('No world PvP recorded for this guild yet','Combat history is now kept separately for each guild. Older records from before that change could not be matched to a guild, so they are archived safely and not shown here. Nothing was deleted, and nothing is attributed to a guild without the owner approving it. Your personal career statistics are separate and unaffected.')
  else list.empty:Set('No world PvP recorded yet','Guild kills appear when a guildmate earns an honorable kill in the open world; deaths when a guildmate running KWC dies to a player outside instances. Sightings come from bounty reports and your scout reports.') end
 elseif #feed==0 then list.empty:Set('Nothing matches','Clear the search or choose All to see the full feed.') end
 local day=dayCounts(time())
 header:Set('World PvP Intelligence',
  (header:GetWidth()<500 and (S.Code('faint')..'24h|r  '..S.Code('good')..day.honor..' HK|r  '..S.Code('good')..day.blow..' NH|r  '..S.Code('danger')..day.death..' D|r  '..S.Code('warn')..day.sighting..' S|r')
   or (S.Code('faint')..'24h|r   '..S.Code('good')..day.honor..' honor|r   '..S.Code('good')..day.blow..' no honor|r   '..S.Code('danger')..day.death..' deaths|r   '..S.Code('warn')..day.sighting..' sightings|r')))
 local st=side.stack;st.width=math.max(1,st.parent:GetWidth()>0 and st.parent:GetWidth() or 314);st:Reset()
 -- Hide controls from inactive views before reflow; Stack:Reset alone does not hide them.
 for key,group in pairs(side.groups) do if key~=state.view then for _,f in ipairs(group) do f:Hide() end end end
 for _,b in ipairs(side.tabs) do b:SetSelected(b.view==state.view) end
 do local tw=math.max(60,math.floor((st.width-12)/3));for _,b in ipairs(side.tabs) do b:SetWidth(tw) end end
 st:Actions(side.tabs,6)
 if state.view=='ENEMY' then
 local results=dossiers()
 state.enemyIndex=selectIndex(results,state.enemyKey,state.enemyIndex)
 local e=results[state.enemyIndex]
 state.enemyKey=e and e.key or nil
 local detail='No matching enemies in recent guild reports or personal records.'
 local groups={}
 if e then
  detail=K.Clean(P.Who(e.name),48)..(K.PersonalPvP.IsWatched(e.name) and '  [Watched]' or '')
  -- Guild and personal counts stay in separate groups: they can overlap and are never added.
  if e.hasGuild then
   groups[#groups+1]={title='Guild reports',rows={{'Honorable kills',e.kills},{'No honor',e.noHonorBlows},{'Confirmed deaths',e.deaths},
    {'Last report',e.latest>0 and Kit.Age(e.latest) or 'Unknown age'},{'Last known zone',K.Clean(P.Where(e.zone or '?'),48)}}}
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
   if latest then rows[#rows+1]={'Last sighting',K.Clean(P.Where(latest.zone),40)..' / '..Kit.Age(latest.receivedAt)} end
   groups[#groups+1]={title='Bounty board',rows=rows}
  end
  side.bountyID=b and b.id
  side.bountyName=(not b or (b.status or 'ACTIVE')~='ACTIVE') and e.name or nil
 end
 if not e then side.bountyID,side.bountyName=nil,nil end
 local open=state.dossierOpen and e~=nil
 local detailSet={side.histHead,side.histSearch,side.histText,side.dossierBack,side.dossierCard,side.dossier,side.dossierStats,side.noteHead,side.noteText,side.noteEdit,side.noteField,side.noteSave,side.noteDelete,side.noteCancel,side.openBounty,side.postBounty,side.watchDossier}
 local listSet={side.enemySearch,side.enemyFind,side.enemyClear,side.enemyPrev,side.enemyNext}
 for _,b in ipairs(side.enemyRows) do listSet[#listSet+1]=b end
 if not open then
  -- Results view: search and results only; one click on a row opens that enemy's dossier.
  for _,f in ipairs(detailSet) do f:Hide() end
  side.enemyPrev:SetEnabledState(state.enemyIndex>5,'Beginning of results')
  side.enemyNext:SetEnabledState(math.floor((state.enemyIndex-1)/5)*5+5<#results,'End of results')
  st:Place(side.enemySearch,52,6)
  st:Actions({side.enemyFind,side.enemyClear},6)
  if #results==0 then side.dossier:Set(detail,'Enemy records (0)');st:Place(side.dossier,nil,6) else side.dossier:Hide() end
  browser(st,side.enemyRows,results,state.enemyIndex,true)
  side.enemyPrev:SetLabel('Prev page');side.enemyNext:SetLabel('Next page')
  if #results>5 then st:Actions({side.enemyPrev,side.enemyNext},6) else side.enemyPrev:Hide();side.enemyNext:Hide() end
  return
 end
 -- Dossier view: straight to the selected enemy; Back returns to the results with search and scroll kept.
 for _,f in ipairs(listSet) do f:Hide() end
 st:Place(side.dossierBack,28,8)
 side.dossier:Set(detail,'Enemy dossier')
 if e then
  local PT=K.Design.Portrait
  local id=PT.AnyIdentity(e.name)
  local zone=e.zone and K.Clean(P.Where(e.zone),40) or nil
  side.dossierCard:SetWidthFit(st.width)
  side.dossierCard:Set(P.Who(e.name),id,id and id.level,{zone and ('Last known '..zone) or S.Code('faint')..'No zone on record|r',e.latest and e.latest>0 and (S.Code('faint')..'Last report '..Kit.Age(e.latest)..' ago|r') or nil},{name=K.Clean(P.Who(e.name),32)..(K.PersonalPvP.IsWatched(e.name) and S.Code('warn')..'  [Watched]|r' or '')})
  st:Place(side.dossierCard,side.dossierCard:GetHeight(),6)
 else side.dossierCard:Hide() end
 side.watchDossier:SetEnabledState(e~=nil,'Select a recorded enemy first')
 local watched=e and K.PersonalPvP.IsWatched(e.name)
 -- Use the existing button label API, and keep the action explicit.
 side.watchDossier:SetLabel(watched and 'Unwatch enemy' or 'Watch enemy')
 local contract={side.watchDossier}
 if side.bountyID then contract[#contract+1]=side.openBounty else side.openBounty:Hide() end
 if side.bountyName then contract[#contract+1]=side.postBounty else side.postBounty:Hide() end
 st:Actions(contract,8)
 st:Place(side.dossier,nil,6)
 side.dossierStats:SetWidth(st.width);side.dossierStats:Set(groups)
 if #groups>0 then st:Place(side.dossierStats,nil,8) else side.dossierStats:Hide() end
 -- encounter history
 do
  if e and K.EnemyDossier then
   if side.histFor~=e.key then side.histFor=e.key;state.histQuery='';side.histSearch:Set('') end
   local lines,total=page.HistoryLines(e.name,e.guid,state.histQuery)
   side.histHead:SetText('ENCOUNTER HISTORY  -  '..total..' recorded')
   st:Place(side.histHead,14,6)
   if total>HISTORY_SHOWN or (state.histQuery or '')~='' then st:Place(side.histSearch,52,6) else side.histSearch:Hide() end
   local shown={}
   for i=1,math.min(#lines,HISTORY_SHOWN) do shown[i]=lines[i] end
   if #lines>HISTORY_SHOWN then shown[#shown+1]=S.Code('faint')..(#lines-HISTORY_SHOWN)..' more - search to narrow.|r' end
   if total==0 then shown[1]=S.Code('faint')..'No recorded encounters. Sightings and bounty reports are listed in the activity feed.|r'
   elseif #lines==0 then shown[1]=S.Code('faint')..'No history entry matches that search.|r' end
   side.histText:SetText(table.concat(shown,'\n'))
   st:Place(side.histText,nil,8)
  else side.histHead:Hide();side.histSearch:Hide();side.histText:Hide() end
 end
 -- private note
 do
  local N=K.PersonalEnemyNotes
  local rec=e and N and N.Get(e.name,e.guid)
  side.noteTarget=e
  if e and N then
   st:Place(side.noteHead,14,6)
   side.noteText:SetText(rec and (P.Concealed() and (S.Code('faint')..'Private note hidden while Streamer Mode is on.|r') or K.Clean(rec.note,240)) or S.Code('faint')..'No private note yet.|r')
   st:Place(side.noteText,nil,6)
   side.noteEdit:SetLabel(rec and 'Edit note' or 'Add note')
   if state.noteOpen then
    if not side.noteLoadedFor or side.noteLoadedFor~=e.key then side.noteField:Set(rec and rec.note or '');side.noteLoadedFor=e.key end
    st:Place(side.noteField,52,6);st:Actions({side.noteSave,rec and side.noteDelete or nil,side.noteCancel},8)
    if not rec then side.noteDelete:Hide() end
   else
    side.noteLoadedFor=nil;side.noteField:Hide();side.noteSave:Hide();side.noteDelete:Hide();side.noteCancel:Hide()
    st:Actions({side.noteEdit},8)
   end
  else
   for _,f in ipairs({side.noteHead,side.noteText,side.noteEdit,side.noteField,side.noteSave,side.noteDelete,side.noteCancel}) do f:Hide() end
  end
 end
 return
 end
 if state.view=='WATCH' then
 local watches=K.PersonalPvP.Watchlist()
 state.watchIndex=selectIndex(watches,state.watchKey,state.watchIndex)
 local selected=watches[state.watchIndex]
 state.watchKey=selected and selected.key or nil
 side.watchList:Set(selected and (K.Clean(P.Who(selected.name),48)..'  ('..state.watchIndex..' / '..#watches..')\nLocal alerts use Bounty alert settings; active bounties take priority.') or 'Add an exact enemy name or watch a dossier. Alerts use Bounty alert settings.', 'Personal watchlist ('..#watches..'/200)')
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

 -- Field Intel
 local dead=UnitIsDeadOrGhost and UnitIsDeadOrGhost('player')
 side.openDeath:SetEnabledState(dead and true or false,'Available only while you are dead or a ghost in the open world, if the automatic death recap could not name the attacker.')
 side.openScout:SetLabel(state.scoutOpen and 'Hide scout form' or 'File scout report')
 side.openDeath:SetLabel(state.deathOpen and 'Hide death form' or 'Report my death')
 st:Actions({side.openScout,side.openDeath},10)
 do
  local rc=side.record
  local cs=K.PersonalPvP.CombatStats()
  P.FitSlices(rc.plate,P.PlatePath('row_normal'),20,20,512,64,st.width,60)
  P.TintSlices(rc.plate,0.9,0.92,1)
  local kd=cs.kd and string.format('%.2f',cs.kd) or '-'
  local streak=cs.streakTracked and (tostring(cs.currentStreak or 0)..' / '..tostring(cs.bestStreak or 0)) or '-'
  local vals={tostring(cs.recordedKills),tostring(cs.recordedDeaths),kd,streak}
  local colors={{0.55,0.86,0.5},{0.93,0.42,0.38},{0.95,0.9,0.78},{0.96,0.76,0.36}}
  local weights={0.2,0.2,0.2,0.4}
  local x=10
  for i,cell in ipairs(rc.cells) do
   local q=math.max(24,st.width*weights[i]-6)
   cell.value:ClearAllPoints();cell.value:SetPoint('TOPLEFT',rc,'TOPLEFT',x,-10);cell.value:SetWidth(q);cell.value:SetJustifyH('LEFT');x=x+st.width*weights[i]
   cell.value:SetText(vals[i]);cell.value:SetTextColor(colors[i][1],colors[i][2],colors[i][3],1)
   cell.label:ClearAllPoints();cell.label:SetPoint('TOPLEFT',cell.value,'BOTTOMLEFT',0,-2);cell.label:SetWidth(q)
  end
  rc.tip=(cs.honorableKills..' honorable kills and '..cs.noHonorKills..' kills without honor, '..cs.recordedDeaths..' deaths. Counted from KWC-recorded open-world events only: it is not a complete game ledger.')..(cs.trackingSince and ('\nStreaks have been tracked since '..date('%Y-%m-%d',cs.trackingSince)..' and reset when you die.') or '\nStreaks start counting from your next recorded kill.')
  st:Place(rc,60,10)
 end
 if state.scoutOpen then
  st:Place(side.scoutHead,14,8);st:Place(side.zone,52,8);st:Place(side.enemy,52,8);st:Place(side.cnt,52,12);st:Actions({side.file,side.scoutCancel},8)
  st:Place(side.scoutNote,nil,14)
 else for _,f in ipairs({side.scoutHead,side.zone,side.enemy,side.cnt,side.file,side.scoutCancel,side.scoutNote}) do f:Hide() end end
 if state.deathOpen and dead then
  st:Place(side.deathHead,14,8);st:Place(side.killer,52,8);st:Actions({side.report,side.deathCancel},10)
 else for _,f in ipairs({side.deathHead,side.killer,side.report,side.deathCancel}) do f:Hide() end end

 st:Place(side.zonesHead,14,8)
 local now=time()
 local z=K.DangerZones.Summarize(KWCDB.worldPvPDeaths or {},now,86400,5)
 local killsBy={}
 for _,r in ipairs(KWCDB.worldPvPKills or {}) do
  local t=Kit.StampEpoch(r.at)
  if t and now-t<=86400 and r.zone and (r.count or 1)>0 then killsBy[r.zone]=(killsBy[r.zone] or 0)+1 end
 end
 local maxTotal=1
 for _,e in ipairs(z) do maxTotal=math.max(maxTotal,e.count+(killsBy[e.zone] or 0)) end
 for i,card in ipairs(side.zoneCards) do
  local e=z[i]
  if e then fillZoneCard(card,e,killsBy[e.zone] or 0,maxTotal,st.width);st:Place(card,46,4) else card:Hide() end
 end
 if #z==0 then side.zoneEmpty:SetText(S.Code('faint')..'No guildmate deaths in the last day.|r');st:Place(side.zoneEmpty,nil,8) else side.zoneEmpty:Hide() end
 local pos=recentDeathPosition()
 side.mapNote:SetText(pos and P.Concealed() and ('Last recorded local death location hidden while Streamer Mode is on  / '..Kit.Age(Kit.StampEpoch(pos.at) or 0)..'. Historical location, not a live enemy position.') or pos and ('Last recorded local death location: '..K.Clean(tostring(pos.zone or '?'),55)..'  '..K.Geo.Format(pos.x,pos.y)..' / '..Kit.Age(Kit.StampEpoch(pos.at) or 0)..'. Historical location, not a live enemy position.') or 'No local death coordinates recorded. Guild reports contain zone names only.')
 st:Place(side.mapNote,nil,8)
 side.mapPin:SetEnabledState(pos~=nil and K.Geo.CanDropPin(),'No valid coordinates or waypoint API unavailable.')
 side.mapCopy:SetEnabledState(pos~=nil and not P.Concealed(),P.Concealed() and 'Hidden while Streamer Mode is on.' or 'No valid coordinates recorded.')
 if pos then st:Actions({side.mapPin,side.mapCopy},14) else side.mapPin:Hide();side.mapCopy:Hide() end
 local r={}
 for i,x in ipairs(KWCDB.scoutReports or {}) do if i>4 then break end;r[#r+1]=tostring(P.Where(x.zone))..': '..tostring(P.Who(x.enemy))..' x'..x.count..S.Code('faint')..'  '..Kit.Age(x.created)..'|r' end
 side.reports:Set(#r>0 and table.concat(r,'\n') or S.Code('faint')..'None yet.|r');st:Place(side.reports,nil,10)
end
W.Register(page)

function page.Parts() return side,state end -- read-only access for focused tests
