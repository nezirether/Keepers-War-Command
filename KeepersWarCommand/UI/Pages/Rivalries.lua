-- Guild Rivalries in the standalone War Room: observed enemy-guild encounters (K.Rivalries, read-only)
-- and kills by verified current guild members. Everything shown is an observed kill/death report,
-- never an enemy roster or a complete PvP score. Priority marking stays officer-only.
local K=KWC
local Kit,S,P,W=K.Kit,K.WarRoomSkin,K.WarRoomPages,K.WarRoom2
local OWNER=S.OWNER

local page={id='rivalries',title='Guild Rivalries',subtitle='Enemy guilds you have fought in the open world.',group='ops'}
local state={mode='guilds',view='lifetime',filter='all',query='',selected=nil}
local list,side,head,note,viewSeg

local function api() return K.Rivalries end
local function available()
 local a=api()
 if not a or type(a.Status)~='function' then return false,'Guild rivalry tracking is not part of this build yet.' end
 local ok,res=pcall(a.Status)
 if not ok or type(res)~='table' then return false,'Guild rivalry data is unavailable.' end
 if res.available~=true then return false,res.reason or 'Guild rivalry data is unavailable.' end
 return true
end
local function ago(at) return at and (Kit.Age(at)=='now' and 'just now' or (Kit.Age(at)..' ago')) or 'never' end
local function kdText(kills,deaths,kd)
 kills=tonumber(kills) or 0;deaths=tonumber(deaths) or 0
 if deaths==0 then return kills>0 and (kills..' kills, no deaths') or '-' end
 return string.format('%.2f',kd or kills/deaths)
end

local function rows()
 local ok,reason=available()
 page.reason=reason
 if not ok then return {} end
 local out={}
 if state.mode=='members' then
  local a=api()
  if type(a.MemberStandings)~='function' then return {} end
  local good,res=pcall(a.MemberStandings,state.view,state.query,200)
  if not good or type(res)~='table' then return {} end
  for i,r in ipairs(res) do
   if type(r)=='table' and type(r.name)=='string' and r.name~='' then
    r.key=r.name:lower();r.rank=#out+1;out[#out+1]=r
   end
  end
  return out
 end
 local good,res=pcall(api().List,state.view,state.query or '')
 if not good or type(res)~='table' then return {} end
 for _,r in ipairs(res) do
  if type(r)=='table' and type(r.name)=='string' and r.name~='' then
   local keep=state.filter~='priority' or r.priority==true
   if state.filter=='active' then keep=r.lastSeen~=nil and (time()-r.lastSeen)<=7*86400 end
   if keep then r.rank=#out+1;out[#out+1]=r end
  end
 end
 return out
end

local function fill(row,r)
 row.tooltipName=r.name
 row.rank:SetText('#'..r.rank);Kit.Paint(row.rank,OWNER,r.rank<=3 and 'accentText' or 'faint','text')
 if state.mode=='members' then
  local top=r.rivals and r.rivals[1]
  row.name:SetText(P.Who(P.Short(r.name)))
  row.sub:SetText((top and ('Most against '..top.name..' ('..top.kills..')') or 'No rival guild')..' · '..(r.rivalGuilds or 0)..' rival guild'..((r.rivalGuilds or 0)==1 and '' or 's'))
  row.val:SetText((r.kills or 0)..' kills')
 else
  row.name:SetText((r.priority and '* ' or '')..r.name)
  row.sub:SetText((r.members or 0)..' known members · seen '..ago(r.lastSeen))
  row.val:SetText(kdText(r.kills,r.deaths,r.kd))
 end
 row:SetScoreLayout(false,0)
end

local function renderSide()
 local st=side.stack;st:Reset()
 for _,k in ipairs({'head','note','stats','zones','hunters','members','extra','priority','empty'}) do side[k]:Hide() end
 local sel=state.selected
 if not sel then
  local members=state.mode=='members'
  local has=list and list.data and #list.data>0
  side.empty:Set(members and (has and 'Select a hunter' or 'No hunter to show') or (has and 'Select a rival guild' or 'No rival guild to show'),
   members and 'Their observed kills against each rival guild show here. Kills only.' or 'Observed encounters, kills and deaths against that guild show here.')
  st:Place(side.empty,50);return
 end
 if state.mode=='members' then
  side.head:Set('Our hunter',P.Short(sel.name));st:Place(side.head,nil,12)
  side.note:Set('Deaths, assists and complete PvP scores are not tracked here. Only current guild members are listed.','Observed kill reports only');st:Place(side.note,nil,10)
  side.stats:Set('Kills: '..(sel.kills or 0)..'\nRival guilds: '..(sel.rivalGuilds or 0),'Totals');st:Place(side.stats,nil,10)
  local lines={}
  for i,rv in ipairs(sel.rivals or {}) do
   if i>8 then lines[#lines+1]='+'..(#sel.rivals-8)..' more rival guilds';break end
   lines[#lines+1]=rv.name..': '..rv.kills..(rv.lastSeen and ('  -  '..S.Code('faint')..ago(rv.lastSeen)..'|r') or '')
  end
  side.zones:Set(#lines>0 and table.concat(lines,'\n') or 'None','Kills by guild (observed)');st:Place(side.zones,nil,10)
  return
 end
 local dossier
 local ok,res=pcall(api().Dossier,sel.key,state.view)
 if ok and type(res)=='table' then dossier=res end
 if not dossier then st:Place(side.empty,50);return end
 side.head:Set('Rival guild',(dossier.priority and '* ' or '')..dossier.name);st:Place(side.head,nil,12)
 side.note:Set('Observed encounters, not a full roster.','Scope');st:Place(side.note,nil,8)
 side.stats:Set('Kills: '..(dossier.kills or 0)..'\nDeaths: '..(dossier.deaths or 0)..'\nK/D: '..kdText(dossier.kills,dossier.deaths,dossier.kd),'Totals');st:Place(side.stats,nil,10)
 local zs={};for i,z in ipairs(dossier.zones or {}) do if i<=3 then zs[#zs+1]=z.zone..' ('..z.count..')' end end
 side.zones:Set(#zs>0 and table.concat(zs,', ') or 'No zone data','Contested');st:Place(side.zones,nil,10)
 local hs={};for i,h in ipairs(dossier.hunters or {}) do if i<=3 then hs[#hs+1]=h.name..' ('..h.kills..')' end end
 side.hunters:Set(#hs>0 and table.concat(hs,', ') or 'None yet','Top hunters');st:Place(side.hunters,nil,10)
 local ms={};for i,m in ipairs(dossier.members or {}) do if i<=6 then ms[#ms+1]=P.Short(m.name)..'  '..(m.kills or 0)..'K '..(m.deaths or 0)..'D' end end
 side.members:Set(#ms>0 and table.concat(ms,'\n') or 'None observed','Known members');st:Place(side.members,nil,10)
 local un=dossier.unattributed
 local extra='First seen '..ago(dossier.firstSeen)..' · last seen '..ago(dossier.lastSeen)
 if un and ((un.kills or 0)+(un.deaths or 0))>0 then extra=extra..'\nUnknown guild (not counted here): '..(un.kills or 0)..' kills, '..(un.deaths or 0)..' deaths' end
 side.extra:Set(extra,'History');st:Place(side.extra,nil,10)
 local canSet=api().SetPriority and K.IsOfficer and K.IsOfficer()
 if canSet then
  side.priority:SetLabel(dossier.priority and 'Remove priority rival' or 'Mark priority rival')
  st:Place(side.priority,30,6)
 end
end

function page.Build(self,host)
 local left,right=P.Split(host,350)
 P.FitDetail(host,right,0.42,280,380,function() if side and side.fit then side.fit() end end)
 local bar=P.Toolbar(left,{search=function(t) state.query=t;state.selected=nil;if list then list:ScrollTo(1) end;self:Update() end,searchHint='Search guilds and hunters',searchWidth=180,
  segments={{'guilds','Rival guilds'},{'members','Our hunters'}},get=function() return state.mode end,
  set=function(v) state.mode=v;state.selected=nil;if list then list:ScrollTo(1) end;self:Update() end,segWidth=110})
 self.bar=bar
 head=S.Text(left,'section','text');head:SetPoint('TOPLEFT',bar,'BOTTOMLEFT',0,-18)
 note=S.Para(left,300,'faint',12);note:SetPoint('TOPLEFT',head,'BOTTOMLEFT',0,-4);note:SetPoint('RIGHT',left,'RIGHT',-4,0)
 viewSeg=S.Segmented(left,{{'lifetime','Lifetime'},{'week','This week'}},function() return state.view end,function(v) state.view=v;state.selected=nil;self:Update() end,150)
 viewSeg:SetPoint('TOPLEFT',note,'BOTTOMLEFT',0,-10)
 left:HookScript('OnSizeChanged',function(_,width) if width>0 then note:SetWidth(math.max(1,width-4)) end end)
 list=Kit.List(left,30,2,function(row) S.RankBuild(row)
  row:SetScript('OnClick',function(r) state.selected=r.item;renderSide() end) end,fill)
 page.heading=P.ListHeading(left,list,viewSeg,'Rival guilds')
 Kit.Paint(list.thumb,OWNER,'line','fill')
 list.empty=S.Empty(list,'No rivalries yet','',300)
 list.empty:SetAllPoints(list)
 local _,c=P.DrawerBody(right)
 side={stack=P.Stack(c,300)}
 side.head=P.DrawerHead(c,300)
 for _,k in ipairs({'note','stats','zones','hunters','members','extra'}) do side[k]=P.Section(c,'',300) end
 side.priority=S.Button(c,'Mark priority rival','secondary',function()
  local s=state.selected;local a=api()
  if not s or not (a and a.SetPriority) then return end
  local ok,res,reason=pcall(a.SetPriority,s.key,not s.priority)
  if not ok or res==false then K.Say(reason or 'Only officers can set priority rivals.') end
  self:Update()
 end,200,30);side.priority.keepWidth=true
 side.empty=S.Empty(c,'Select a rivalry','Observed encounters and kills show here.',300)
 function side.fit()
  local width=c:GetWidth()
  if width>0 then side.stack.width=width;renderSide() end
 end
end
function page.Update(self)
 if not list then return end
 self.bar.seg:Update();viewSeg:Update()
 local members=state.mode=='members'
 head:SetText(members and 'Our hunters' or 'Rival guilds')
 page.heading.label:SetText(members and 'GUILDMATE · OBSERVED KILLS' or (state.view=='week' and 'RIVAL GUILD · THIS WEEK' or 'RIVAL GUILD · LIFETIME'))
 note:SetText(members and 'Observed kills by current guildmates against enemy guilds. Kills only: no deaths, assists or complete scores.'
  or 'Enemy guilds met in the open world. Counts are observed encounters, not enemy rosters.')
 local data=rows()
 if state.selected then
  local found
  for _,r in ipairs(data) do if r.key==state.selected.key then found=r;break end end
  state.selected=found
 end
 if not state.selected and data[1] then state.selected=data[1] end
 if page.reason then list.empty:Set('Rivalries unavailable',page.reason)
 elseif state.query~='' or (not members and state.filter~='all') then list.empty:Set('No matches','Nothing matches this search.')
 elseif members then list.empty:Set('No hunters yet','No kills by current guild members have been reported against enemy guilds yet.')
 else list.empty:Set('No rivalries yet','Rivalries build from World PvP kills and deaths where the enemy guild was visible. Battlegrounds are excluded.') end
 list:SetData(data)
 page.state={mode=state.mode,view=state.view,total=#data,selected=state.selected and state.selected.key}
 renderSide()
end
W.Register(page)
