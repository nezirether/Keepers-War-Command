-- KWC 3.0 Guild Rivalries page: ranked enemy guilds and a selectable dossier.
-- Binds to the read-only K.Rivalries contract (see issue #11). Until the engine
-- exposes it the page shows an honest empty state; it never invents data. All
-- counts are observed World PvP encounters, not enemy rosters.
local K=KWC
local V=K.V3 or {};K.V3=V
local D=K.Design
local W=D.Widgets
local Sh=V.Shell
local Pg=V.Pages

local R={key='rivalries',mode='guilds',view='lifetime',filter='all',query='',offset=0,selected=nil,perPage=8}
Pg.Rivalries=R

local function api() return K.Rivalries end
function R.Status()
 local a=api()
 if not a or type(a.Status)~='function' then return false,'Guild rivalry tracking is not part of this build yet.' end
 local ok,res=pcall(a.Status)
 if not ok or type(res)~='table' then return false,'Guild rivalry data is unavailable.' end
 if res.available~=true then return false,res.reason or 'Guild rivalry data is unavailable.' end
 return true
end

-- Formats K/D honestly: no deaths means we show kills, not infinity.
function R.KD(kills,deaths,kd)
 kills=tonumber(kills) or 0;deaths=tonumber(deaths) or 0
 if deaths==0 then return kills>0 and (kills..' kills, no deaths') or '—' end
 return string.format('%.2f',kd or kills/deaths)
end

function R.List(view,query,filter)
 local ok=R.Status();if not ok then return {} end
 local good,rows=pcall(api().List,view,query or '')
 if not good or type(rows)~='table' then return {} end
 local out={}
 for _,r in ipairs(rows) do
  if type(r)=='table' and type(r.name)=='string' and r.name~='' then
   local keep=filter~='priority' or r.priority==true
   if filter=='active' then keep=r.lastSeen~=nil and (time()-r.lastSeen)<=7*86400 end
   if keep then out[#out+1]=r end
  end
 end
 return out
end

-- Active bounties whose target is one of this guild's observed members.
function R.BountyLinks(dossier)
 if not dossier or type(dossier.members)~='table' then return {} end
 local names={}
 for _,m in ipairs(dossier.members) do if m.name then names[V.Data.short(m.name):lower()]=true end end
 local out={}
 for _,b in ipairs(V.Data.Bounties('ACTIVE')) do
  if names[V.Data.short(b.target):lower()] then out[#out+1]=b end
 end
 return out
end

-- Observed kill reports per verified current guild member (read-only; kills only).
function R.MemberList(view,query)
 local a=api()
 if not a or type(a.MemberStandings)~='function' then return {} end
 local ok,rows=pcall(a.MemberStandings,view,query or '',200)
 if not ok or type(rows)~='table' then return {} end
 local out={}
 for _,r in ipairs(rows) do
  if type(r)=='table' and type(r.name)=='string' and r.name~='' then
   r.key=r.name:lower();out[#out+1]=r
  end
 end
 return out
end

local function paintTab(t,on) t.bg:SetAlpha(on and 1 or 0.55) end

function R.Build(self,host)
 local B=Pg.button
 self.viewTabs={}
 for i,v in ipairs({{'lifetime','Lifetime'},{'week','This week'}}) do
  local t=B(host,v[2],100,nil,function() self.view=v[1];self.offset=0;Sh.Update() end);t:SetPoint('TOPLEFT',host,'TOPLEFT',(i-1)*106,0);t.id=v[1];self.viewTabs[i]=t
 end
 self.modeTabs={}
 for i,m in ipairs({{'guilds','Rival guilds'},{'members','Our hunters'}}) do
  local t=B(host,m[2],110,nil,function() self.mode=m[1];self.offset=0;self.selected=nil;Sh.Update() end)
  t:SetPoint('TOPLEFT',host,'TOPLEFT',(i-1)*116,-44-self.perPage*(D.size.rowHeight+2)-4);t.id=m[1];self.modeTabs[i]=t
 end
 self.filterTabs={}
 for i,f in ipairs({{'all','All'},{'priority','Priority'},{'active','Active 7d'}}) do
  local t=B(host,f[2],84,nil,function() self.filter=f[1];self.offset=0;Sh.Update() end);t:SetPoint('TOPLEFT',host,'TOPLEFT',230+(i-1)*90,0);t.id=f[1];self.filterTabs[i]=t
 end
 self.search=Pg.input(host,170,32);self.search:SetPoint('TOPRIGHT',host,'TOPRIGHT',-290,-1)
 self.search:SetScript('OnTextChanged',function(e) self.query=e:GetText() or '';self.offset=0;Sh.Update() end)
 self.rows={}
 for i=1,self.perPage do
  local r=CreateFrame('Button',nil,host);r:SetSize(450,D.size.rowHeight);r:SetPoint('TOPLEFT',host,'TOPLEFT',0,-44-(i-1)*(D.size.rowHeight+2))
  r.bg=W.fill(r,'row','BACKGROUND');r.bg:SetAllPoints(r)
  r.mark=W.text(r,D.type.number,'muted','narrow');r.mark:SetPoint('LEFT',r,'LEFT',10,0)
  r.name=W.text(r,D.type.body+1,'text','display');r.name:SetPoint('TOPLEFT',r,'TOPLEFT',52,-7)
  r.sub=W.text(r,D.type.small,'muted','body');r.sub:SetPoint('TOPLEFT',r.name,'BOTTOMLEFT',0,-3)
  r.value=W.text(r,D.type.number,'text','display');r.value:SetPoint('RIGHT',r,'RIGHT',-14,0);r.value:SetJustifyH('RIGHT')
  r:SetScript('OnClick',function() self.selected=r.row;Sh.Update() end)
  self.rows[i]=r
 end
 self.pager=Pg.pager(host,function(d)
  local o=self.offset+d*self.perPage;if o<0 or o>=#self.list then return end;self.offset=o;Sh.Update()
 end)
 self.pager:SetPoint('TOPLEFT',host,'TOPLEFT',250,-44-self.perPage*(D.size.rowHeight+2)-4)
 self.empty=W.text(host,D.type.body,'muted','body');self.empty:SetPoint('TOPLEFT',host,'TOPLEFT',12,-60);self.empty:SetWidth(430);self.empty:SetJustifyH('LEFT')
 -- dossier
 local d=CreateFrame('Frame',nil,host);d:SetSize(300,440);d:SetPoint('TOPRIGHT',host,'TOPRIGHT',0,-44);self.dossier=d
 d.bg=W.fill(d,'panel','BACKGROUND');d.bg:SetAllPoints(d)
 d.name=W.text(d,D.type.section,'gold','display');d.name:SetPoint('TOPLEFT',d,'TOPLEFT',14,-14);d.name:SetWidth(270);d.name:SetJustifyH('LEFT')
 d.note=W.text(d,D.type.kicker,'faint','narrow');d.note:SetPoint('TOPLEFT',d.name,'BOTTOMLEFT',0,-3);d.note:SetText('OBSERVED ENCOUNTERS, NOT A FULL ROSTER')
 d.stats={}
 for i,label in ipairs({'KILLS','DEATHS','K/D'}) do
  local s={value=W.text(d,D.type.numberLarge-4,'text','display'),label=W.text(d,D.type.kicker,'faint','narrow')}
  s.value:SetPoint('TOPLEFT',d,'TOPLEFT',14+(i-1)*92,-56);s.label:SetPoint('TOPLEFT',s.value,'BOTTOMLEFT',0,-2);s.label:SetText(label);d.stats[i]=s
 end
 d.body=W.text(d,D.type.small,'text','body');d.body:SetPoint('TOPLEFT',d,'TOPLEFT',14,-118);d.body:SetWidth(270);d.body:SetJustifyH('LEFT')
 d.members={}
 for i=1,4 do
  local m=CreateFrame('Frame',nil,d);m:SetSize(272,D.size.portrait.m+6);m:SetPoint('TOPLEFT',d,'TOPLEFT',14,-250-(i-1)*40)
  m.portrait=W.Portrait(m,'m');m.portrait:SetPoint('LEFT',m,'LEFT',0,0)
  m.name=W.text(m,D.type.body,'text','body');m.name:SetPoint('LEFT',m.portrait,'RIGHT',8,0)
  m.stat=W.text(m,D.type.small,'muted','body');m.stat:SetPoint('RIGHT',m,'RIGHT',0,0)
  d.members[i]=m
 end
 d.priority=B(d,'Mark priority rival',270,nil,function() self:TogglePriority() end);d.priority:SetPoint('BOTTOMLEFT',d,'BOTTOMLEFT',14,44)
 d.bounty=B(d,'Bounty board',270,'primary',function() Sh.Show('bounties') end);d.bounty:SetPoint('BOTTOMLEFT',d,'BOTTOMLEFT',14,10)
 d:Hide()
end

function R.TogglePriority(self)
 local s=self.selected;if not s then return end
 local a=api()
 if not (a and a.SetPriority) then return end
 local ok,res,reason=pcall(a.SetPriority,s.key,not s.priority)
 if not ok or res==false then K.Say(reason or 'Only officers can set priority rivals.') end
 Sh.Refresh(true)
end

local function ago(at) return at and D.Age(math.max(0,time()-at)) or 'never' end

function R.Update(self)
 if not self.rows then return end
 for _,t in ipairs(self.viewTabs) do paintTab(t,t.id==self.view) end
 for _,t in ipairs(self.filterTabs) do paintTab(t,t.id==self.filter);t:SetShown(self.mode=='guilds') end
 for _,t in ipairs(self.modeTabs) do paintTab(t,t.id==self.mode) end
 local ok,reason=R.Status()
 local members=self.mode=='members'
 self.list=members and (ok and R.MemberList(self.view,self.query) or {}) or R.List(self.view,self.query,self.filter)
 for i,r in ipairs(self.rows) do
  local row=self.list[self.offset+i]
  if row then
   r.row=row;r:Show()
   r.mark:SetText('#'..(self.offset+i))
   if members then
    local top=row.rivals and row.rivals[1]
    r.name:SetText(row.name)
    r.sub:SetText((top and ('Most against '..top.name..' ('..top.kills..')') or 'No rival guild')..' · '..(row.rivalGuilds or 0)..' rival guild'..((row.rivalGuilds or 0)==1 and '' or 's'))
    r.value:SetText((row.kills or 0)..' kills')
   else
    r.name:SetText((row.priority and '* ' or '')..row.name)
    r.sub:SetText((row.members or 0)..' known members · seen '..ago(row.lastSeen))
    r.value:SetText(R.KD(row.kills,row.deaths,row.kd))
   end
   local on=self.selected and self.selected.key==row.key
   r.bg:SetColorTexture(unpack(D.Color(on and 'selected' or 'row')))
   r.sel=on
  else r.row=nil;r:Hide() end
 end
 self.pager:SetRange(#self.list>0 and self.offset+1 or 0,math.min(#self.list,self.offset+self.perPage),#self.list)
 local msg=''
 if not ok then msg=reason
 elseif #self.list==0 then
  msg=members and (self.query~='' and 'No guild members or rival guilds match this search.'
   or 'No kills by current guild members have been reported against enemy guilds yet. Only observed kill reports are listed.')
  or (self.query~='' or self.filter~='all') and 'No rival guilds match this filter.'
   or 'No enemy guild encounters recorded yet. Rivalries build from World PvP kills and deaths where the enemy\'s guild was visible; battlegrounds are excluded.'
 end
 self.empty:SetText(msg)
 local sel=self.selected
 if sel then
  local found
  for _,r in ipairs(self.list) do if r.key==sel.key then found=r end end
  sel=found;self.selected=found
 end
 if not sel and self.list[1] then sel=self.list[1];self.selected=sel end
 local d=self.dossier
 if members and sel then
  d:Show();d.name:SetText(sel.name);d.note:SetText('OBSERVED KILL REPORTS ONLY - NOT A FULL SCORE')
  d.stats[1].label:SetText('KILLS');d.stats[1].value:SetText(D.Number(sel.kills or 0))
  d.stats[2].label:SetText('RIVAL GUILDS');d.stats[2].value:SetText(D.Number(sel.rivalGuilds or 0))
  d.stats[3].value:SetText('');d.stats[3].label:SetText('')
  local lines={'Kills by guild (observed):'}
  for i,rv in ipairs(sel.rivals or {}) do
   if i>8 then lines[#lines+1]='+'..(#sel.rivals-8)..' more rival guilds';break end
   lines[#lines+1]=rv.name..': '..rv.kills..(rv.lastSeen and (' · '..ago(rv.lastSeen)) or '')
  end
  lines[#lines+1]=''
  lines[#lines+1]='Deaths, assists and complete PvP scores are not tracked here. Only current guild members are listed.'
  d.body:SetText(table.concat(lines,'\n'))
  for _,m in ipairs(d.members) do m:Hide() end
  d.priority:Hide()
  self.current=sel
  self.state={ok=ok,total=#self.list,selected=sel.key,kills=sel.kills,rivals=sel.rivalGuilds,mode='members',view=self.view}
  return
 end
 for i,l in ipairs({'KILLS','DEATHS','K/D'}) do d.stats[i].label:SetText(l) end
 d.note:SetText('OBSERVED ENCOUNTERS, NOT A FULL ROSTER')
 local dossier=sel and ok and api().Dossier and select(2,pcall(api().Dossier,sel.key,self.view)) or nil
 if type(dossier)~='table' then dossier=nil end
 self.current=dossier
 if not dossier then d:Hide();self.state={ok=ok,total=#self.list,selected=nil};return end
 d:Show()
 d.name:SetText((dossier.priority and '* ' or '')..dossier.name)
 d.stats[1].value:SetText(D.Number(dossier.kills));d.stats[2].value:SetText(D.Number(dossier.deaths))
 d.stats[3].value:SetText(dossier.deaths==0 and (dossier.kills>0 and 'no deaths' or '—') or R.KD(dossier.kills,dossier.deaths,dossier.kd))
 local lines={}
 local zs={};for i,z in ipairs(dossier.zones or {}) do if i<=3 then zs[#zs+1]=z.zone..' ('..z.count..')' end end
 lines[#lines+1]='Contested: '..(#zs>0 and table.concat(zs,', ') or 'no zone data')
 local hs={};for i,h in ipairs(dossier.hunters or {}) do if i<=3 then hs[#hs+1]=h.name..' ('..h.kills..')' end end
 lines[#lines+1]='Top hunters: '..(#hs>0 and table.concat(hs,', ') or 'none yet')
 lines[#lines+1]='First seen '..ago(dossier.firstSeen)..' · last seen '..ago(dossier.lastSeen)
 local un=dossier.unattributed
 if un and ((un.kills or 0)+(un.deaths or 0))>0 then lines[#lines+1]='Unknown guild (not counted here): '..(un.kills or 0)..' kills, '..(un.deaths or 0)..' deaths' end
 local links=R.BountyLinks(dossier)
 lines[#lines+1]=#links>0 and ('Active bounties on known members: '..#links) or 'No active bounties on known members.'
 d.body:SetText(table.concat(lines,'\n'))
 for i,m in ipairs(d.members) do
  local mem=(dossier.members or {})[i]
  if mem then
   m:Show();m.portrait:Set(mem.race,mem.class,mem.sex);m.name:SetText(mem.name)
   m.stat:SetText((mem.kills or 0)..'K '..(mem.deaths or 0)..'D')
  else m:Hide() end
 end
 local canSet=api().SetPriority and K.IsOfficer and K.IsOfficer()
 d.priority:SetShown(canSet and true or false);d.priority:SetLabel(dossier.priority and 'Remove priority rival' or 'Mark priority rival')
 self.state={ok=ok,total=#self.list,selected=sel.key,kills=dossier.kills,deaths=dossier.deaths,members=#(dossier.members or {}),bounties=#links,view=self.view}
end
Sh.Register(R)
