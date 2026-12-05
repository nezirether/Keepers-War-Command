-- KWC 3.0 World PvP page: guild kill/death feed and a selectable enemy dossier.
-- Reuses the existing feeds, evidence wording and personal watchlist. The 2.0
-- page stays reachable for field tools (scout reports, manual death report, map).
local K=KWC
local V=K.V3 or {};K.V3=V
local D=K.Design
local W=D.Widgets
local Sh,Data,Pg=V.Shell,V.Data,V.Pages

local P={key='pvp',feed='ALL',query='',offset=0,perPage=9,enemyQuery='',selected=nil}
Pg.WorldPvP=P

function P.Build(self,host)
 local B=Pg.button
 self.tabs={}
 for i,f in ipairs({{'ALL','All'},{'KILLS','Kills'},{'DEATHS','Deaths'}}) do
  local t=B(host,f[2],80,nil,function() self.feed=f[1];self.offset=0;Sh.Update() end);t:SetPoint('TOPLEFT',host,'TOPLEFT',(i-1)*86,0);t.id=f[1];self.tabs[i]=t
 end
 self.search=Pg.input(host,200,40);self.search:SetPoint('TOPLEFT',host,'TOPLEFT',270,-1)
 self.search:SetScript('OnTextChanged',function(e) self.query=e:GetText() or '';self.offset=0;Sh.Update() end)
 self.field=B(host,'Field tools',110,nil,function() if Sh.legacyShow then Sh.Frame():Hide();Sh.legacyShow('pvp') end end)
 self.field:SetPoint('TOPLEFT',host,'TOPLEFT',480,0)
 self.rows={}
 for i=1,self.perPage do
  local r=CreateFrame('Button',nil,host);r:SetSize(500,40);r:SetPoint('TOPLEFT',host,'TOPLEFT',0,-44-(i-1)*42)
  r.bg=W.fill(r,'row','BACKGROUND');r.bg:SetAllPoints(r)
  r.kind=W.text(r,D.type.kicker,'muted','narrow');r.kind:SetPoint('LEFT',r,'LEFT',10,0);r.kind:SetWidth(44)
  r.title=W.text(r,D.type.body,'text','body');r.title:SetPoint('TOPLEFT',r,'TOPLEFT',60,-5);r.title:SetWidth(360);r.title:SetJustifyH('LEFT')
  r.sub=W.text(r,D.type.small,'muted','body');r.sub:SetPoint('TOPLEFT',r.title,'BOTTOMLEFT',0,-2);r.sub:SetWidth(360);r.sub:SetJustifyH('LEFT')
  r.age=W.text(r,D.type.small,'faint','narrow');r.age:SetPoint('RIGHT',r,'RIGHT',-10,0)
  r:SetScript('OnClick',function() if r.item and r.item.enemy then self:SelectEnemy(r.item.enemy) end end)
  self.rows[i]=r
 end
 self.pager=Pg.pager(host,function(d)
  local o=self.offset+d*self.perPage;if o<0 or o>=#self.list then return end;self.offset=o;Sh.Update()
 end)
 self.pager:SetPoint('TOPLEFT',host,'TOPLEFT',350,-44-self.perPage*42-4)
 self.empty=W.text(host,D.type.body,'muted','body');self.empty:SetPoint('TOPLEFT',host,'TOPLEFT',12,-60);self.empty:SetWidth(470);self.empty:SetJustifyH('LEFT')
 local d=CreateFrame('Frame',nil,host);d:SetSize(250,430);d:SetPoint('TOPRIGHT',host,'TOPRIGHT',0,-44);self.dossier=d
 d.bg=W.fill(d,'panel','BACKGROUND');d.bg:SetAllPoints(d)
 d.head=W.text(d,D.type.kicker,'faint','narrow');d.head:SetPoint('TOPLEFT',d,'TOPLEFT',14,-12);d.head:SetText('ENEMY DOSSIER')
 d.search=Pg.input(d,222,32);d.search:SetPoint('TOPLEFT',d,'TOPLEFT',14,-30)
 d.search:SetScript('OnTextChanged',function(e) self.enemyQuery=e:GetText() or '';self.selected=nil;Sh.Update() end)
 d.name=W.text(d,D.type.section,'gold','display');d.name:SetPoint('TOPLEFT',d,'TOPLEFT',14,-70);d.name:SetWidth(222);d.name:SetJustifyH('LEFT')
 d.stats={}
 for i,label in ipairs({'KILLS','DEATHS','LAST SEEN'}) do
  local s={value=W.text(d,D.type.numberLarge-5,'text','display'),label=W.text(d,D.type.kicker,'faint','narrow')}
  s.value:SetPoint('TOPLEFT',d,'TOPLEFT',14+(i-1)*72,-100);s.label:SetPoint('TOPLEFT',s.value,'BOTTOMLEFT',0,-2);s.label:SetText(label);d.stats[i]=s
 end
 d.body=W.text(d,D.type.small,'text','body');d.body:SetPoint('TOPLEFT',d,'TOPLEFT',14,-160);d.body:SetWidth(222);d.body:SetJustifyH('LEFT')
 d.empty=W.text(d,D.type.small,'muted','body');d.empty:SetPoint('TOPLEFT',d,'TOPLEFT',14,-110);d.empty:SetWidth(222);d.empty:SetJustifyH('LEFT')
 d.bounty=B(d,'Post bounty',222,'primary',function() if self.selected then Sh.Show('bounties',{compose=self.selected.name}) end end);d.bounty:SetPoint('BOTTOMLEFT',d,'BOTTOMLEFT',14,44)
 d.watch=B(d,'Watch enemy',222,nil,function() self:ToggleWatch() end);d.watch:SetPoint('BOTTOMLEFT',d,'BOTTOMLEFT',14,10)
end

function P.OnShow(self,arg)
 if type(arg)=='table' and type(arg.enemy)=='string' and arg.enemy~='' then self:SelectEnemy(arg.enemy) end
end

function P.SelectEnemy(self,name)
 self.enemyQuery=name;self.selected=nil
 if self.dossier then self.dossier.search:SetText(name) end
 Sh.Update()
end

function P.ToggleWatch(self)
 local e=self.selected;local A=K.PersonalPvP
 if not (e and A and A.SetWatched) then return end
 local ok,reason=A.SetWatched(e.name,not A.IsWatched(e.name))
 if ok==false and reason then K.Say(reason) end
 Sh.Update()
end

local function age(at) return (at and at>0) and D.Age(math.max(0,time()-at)) or '—' end

function P.Update(self)
 if not self.rows then return end
 for _,t in ipairs(self.tabs) do t.bg:SetAlpha(t.id==self.feed and 1 or 0.55) end
 self.list=Data.Feed(self.feed,self.query)
 for i,r in ipairs(self.rows) do
  local it=self.list[self.offset+i]
  if it then
   r.item=it;r:Show()
   r.kind:SetText(it.kind=='kill' and 'KILL' or 'DEATH');r.title:SetText(it.title);r.sub:SetText(it.sub);r.age:SetText(age(it.at))
   r.bg:SetColorTexture(unpack(D.Color('row')))
  else r.item=nil;r:Hide() end
 end
 self.pager:SetRange(#self.list>0 and self.offset+1 or 0,math.min(#self.list,self.offset+self.perPage),#self.list)
 self.empty:SetText(#self.list==0 and (self.query~='' and 'Nothing matches that search.' or 'No world PvP recorded yet. Kills appear when a guildmate earns an honorable kill in the open world; deaths when a guildmate running KWC is slain by a player outside instances.') or '')
 -- enemy dossier
 local enemies=Data.Enemies(self.enemyQuery)
 local sel=self.selected
 if sel then local keep;for _,e in ipairs(enemies) do if e.key==sel.key then keep=e end end;sel=keep end
 if not sel then sel=enemies[1] end
 self.selected=sel
 local d=self.dossier
 if not sel then
  d.name:SetText('');for _,s in ipairs(d.stats) do s.value:SetText('');s.label:Hide() end
  d.body:SetText('');d.bounty:Hide();d.watch:Hide()
  d.empty:SetText(self.enemyQuery~='' and 'No recorded enemy matches that name.' or 'No enemies recorded yet. Click a kill or a confirmed killer in the feed to open their dossier.')
  self.state={feed=self.feed,total=#self.list,enemy=nil};return
 end
 d.empty:SetText('');d.bounty:Show();d.watch:Show()
 d.name:SetText(sel.name)
 d.stats[1].value:SetText(D.Number(sel.kills or 0));d.stats[2].value:SetText(D.Number(sel.deaths or 0));d.stats[3].value:SetText(age(sel.latest))
 for _,s in ipairs(d.stats) do s.label:Show() end
 local lines={}
 lines[#lines+1]=(sel.hasGuild and 'Guild reports: ' or 'No guild reports. ')..(sel.hasGuild and ((sel.kills or 0)..' kills, '..(sel.noHonorBlows or 0)..' no-honor, '..(sel.deaths or 0)..' deaths') or '')
 if sel.zone and sel.zone~='?' then lines[#lines+1]='Last zone: '..sel.zone end
 if sel.personal then lines[#lines+1]='Your own record: '..(sel.personal.kills or 0)..' kills, '..(sel.personal.deaths or 0)..' deaths (kept separate, never added)' end
 local bounty;for _,b in ipairs(Data.Bounties('ACTIVE')) do if Data.short(b.target):lower()==Data.short(sel.name):lower() then bounty=b end end
 lines[#lines+1]=bounty and ('Active bounty: '..tostring(bounty.reward or 'no reward listed')) or 'No active bounty.'
 d.body:SetText(table.concat(lines,'\n'))
 local watched=K.PersonalPvP and K.PersonalPvP.IsWatched and K.PersonalPvP.IsWatched(sel.name)
 d.watch:SetLabel(watched and 'Unwatch enemy' or 'Watch enemy')
 self.state={feed=self.feed,total=#self.list,enemy=sel.name,watched=watched and true or false,bounty=bounty~=nil}
end
Sh.Register(P)
