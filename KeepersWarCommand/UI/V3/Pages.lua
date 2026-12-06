-- KWC 3.0 pages: War Room dashboard, Leaderboards (+ player profile), Bounty Board.
-- Each page is built once from K.Design widgets and refreshed in place.
local K=KWC
local V=K.V3 or {};K.V3=V
local D=K.Design
local W=D.Widgets
local Sh,Data=V.Shell,V.Data
local Pg={};V.Pages=Pg

local function button(parent,label,w,variant,onClick) return W.Button(parent,label,w,variant,onClick) end
local function input(parent,w,maxLetters)
 local e=CreateFrame('EditBox',nil,parent);e:SetSize(w,26);e:SetAutoFocus(false);e:SetMaxLetters(maxLetters or 60)
 e:SetTextInsets(8,8,0,0)
 if e.SetFontObject and _G.ChatFontNormal then e:SetFontObject(_G.ChatFontNormal) end
 e.bg=W.fill(e,'row','BACKGROUND');e.bg:SetAllPoints(e)
 e:SetScript('OnEscapePressed',function(self) self:ClearFocus() end)
 return e
end
Pg.button,Pg.input=button,input

local function pager(parent,onPage)
 local p=CreateFrame('Frame',nil,parent);p:SetSize(150,26)
 p.prev=button(p,'<',28,nil,function() onPage(-1) end);p.prev:SetPoint('RIGHT',p,'RIGHT',-34,0)
 p.next=button(p,'>',28,nil,function() onPage(1) end);p.next:SetPoint('RIGHT',p,'RIGHT',0,0)
 p.text=W.text(p,D.type.small,'muted','narrow');p.text:SetPoint('RIGHT',p.prev,'LEFT',-8,0)
 function p:SetRange(first,last,total) self.text:SetText(total>0 and (first..'-'..last..' / '..total) or '0') end
 return p
end

Pg.pager=pager

------------------------------------------------------------- Leaderboards
local LB={key='leaderboards',board='world',query='',offset=0,selected=nil,perPage=9}
local SCOPE={world={'WORLD HKS','WORLD HK','THIS WEEK'},weekly={'THIS WEEK','THIS WEEK','WORLD HK'},battleground={'BG HKS','BG HK','THIS WEEK'},lifetime={'LIFETIME HKS','LIFETIME HK','THIS WEEK'}}
local BOARDS={{'world','World PvP'},{'weekly','This week'},{'battleground','Battlegrounds'},{'lifetime','Lifetime HKs'}}
local function previewing() return V.Preview and V.Preview.active end
local function weeklyAvailable() return previewing() or (K.PvP and type(K.PvP.WeeklyRankings)=='function') end
Pg.Leaderboards=LB

function LB.Build(self,host)
 self.tabs={}
 -- Tabs: four equal 100px controls with 8px gaps; the selected tab gets a gold underline.
 for i,b in ipairs(BOARDS) do
  local t=button(host,b[2],100,nil,function() self.board=b[1];self.offset=0;self.selected=nil;Sh.Update() end)
  t:SetPoint('TOPLEFT',host,'TOPLEFT',(i-1)*108,0);t.id=b[1];self.tabs[i]=t
  t.under=W.fill(t,'gold','OVERLAY');t.under:SetPoint('BOTTOMLEFT',t,'BOTTOMLEFT',0,0);t.under:SetPoint('BOTTOMRIGHT',t,'BOTTOMRIGHT',0,0);t.under:SetHeight(3);t.under:Hide()
 end
 self.search=input(host,126,24);self.search:SetPoint('TOPLEFT',host,'TOPLEFT',440,-2)
 self.searchHint=W.text(self.search,D.type.small,'faint','body');self.searchHint:SetPoint('LEFT',self.search,'LEFT',8,0);self.searchHint:SetText('Search player')
 self.search:SetScript('OnTextChanged',function(e) self.query=e:GetText() or '';self.searchHint:SetShown(self.query=='');self.offset=0;Sh.Update() end)
 self.mine=button(host,'My rank',78,nil,function() self:JumpToMe() end);self.mine:SetPoint('TOPLEFT',host,'TOPLEFT',576,0)
 self.refresh=button(host,'Refresh',120,'primary',function()
  LB.Refresh()
 end);self.refresh:SetPoint('TOPRIGHT',host,'TOPRIGHT',0,0)
 -- Column header strip, aligned to the row columns.
 local rowW=host:GetWidth()>0 and host:GetWidth()-264 or 534
 local C=D.Layout.LeaderColumns(rowW)
 self.rowW=rowW
 self.heads={}
 for _,h in ipairs({{'#',C.mark,40,'CENTER'},{'PLAYER',96,120,'LEFT'},{'RANK',C.rank,112,'LEFT'},{'CLASS',C.class,70,'LEFT'},{'WORLD HKS',C.value-12,96,'RIGHT'}}) do
  local fs=W.text(host,D.type.small,'muted','narrow');fs:SetPoint('TOPLEFT',host,'TOPLEFT',h[2],-41);fs:SetWidth(h[3]);fs:SetJustifyH(h[4]);fs:SetText(h[1]);self.heads[#self.heads+1]=fs
 end
 self.headRule=W.fill(host,'trim','BORDER');self.headRule:SetPoint('TOPLEFT',host,'TOPLEFT',0,-58);self.headRule:SetSize(rowW,1)
 self.rows={}
 for i=1,self.perPage do
  local r=W.LeaderRow(host,rowW)
  r:SetPoint('TOPLEFT',host,'TOPLEFT',0,-62-(i-1)*(D.size.rowHeight+2))
  r:EnableMouse(true)
  r:SetScript('OnMouseUp',function() self.selected=r.entry;Sh.Update() end)
  self.rows[i]=r
 end
 local tableEnd=-62-self.perPage*(D.size.rowHeight+2)-16
 self.pager=pager(host,function(d) self:Page(d) end);self.pager:SetPoint('TOPRIGHT',host,'TOPLEFT',rowW,tableEnd)
 self.detail=W.PlayerDetail(host,252,{onPostBounty=function(entry) if previewing() then return end;Sh.Show('bounties',{compose=entry.name}) end})
 self.detail:SetPoint('TOPRIGHT',host,'TOPRIGHT',0,-42);self.detail:SetHeight(262)
 self.empty=W.text(host,D.type.body,'muted','body');self.empty:SetPoint('TOPLEFT',host,'TOPLEFT',12,-84);self.empty:SetWidth(rowW-24);self.empty:SetJustifyH('LEFT')
 self.note=W.text(host,D.type.kicker,'faint','narrow');self.note:SetPoint('TOPLEFT',host,'TOPLEFT',0,tableEnd-4);self.note:SetWidth(rowW-170);self.note:SetJustifyH('LEFT')
end

function LB.Page(self,d)
 local n=#self.list
 local o=self.offset+d*self.perPage
 if o<0 then o=0 end
 if o>=n then return end
 self.offset=o;Sh.Update()
end
function LB.JumpToMe(self)
 local pos,_,entry=Data.MyPosition(self.board)
 if pos then self.offset=math.floor((pos-1)/self.perPage)*self.perPage;self.selected=entry;Sh.Update() end
end

-- One safe refresh path: RefreshMyStats already requests peer snapshots, so
-- avoid sending a duplicate request. Redraw even if a client API fails.
function LB.Refresh()
 if previewing() then return false end
 local p=K.PvP
 if p and type(p.RefreshMyStats)=='function' then
  local ok,err=pcall(p.RefreshMyStats)
  if not ok then K.Say('Leaderboard refresh failed: '..tostring(err):sub(1,140)) end
 elseif p and type(p.RequestGuildHonor)=='function' then
  local ok,err=pcall(p.RequestGuildHonor,true)
  if not ok then K.Say('Leaderboard refresh failed: '..tostring(err):sub(1,140)) end
 end
 Sh.Refresh(true)
 return true
end

function LB.Update(self)
 if not self.rows then return end
 if self.board=='weekly' and not weeklyAvailable() then self.board='world' end
 self.list=Data.Leaders(self.board,self.query)
 -- Re-flow visible tabs so hidden ones leave no gap; selected = full art + gold underline + gold label.
 local x=0
 for _,t in ipairs(self.tabs) do
  local shown=t.id~='weekly' or weeklyAvailable() and true or false
  t:SetShown(shown)
  if shown then t:ClearAllPoints();t:SetPoint('TOPLEFT',self.tabs[1]:GetParent(),'TOPLEFT',x,0);x=x+108 end
  local on=t.id==self.board
  t.bg:SetAlpha(on and 1 or 0.5);t.under:SetShown(on)
  local c=D.Color(on and 'gold' or 'muted');if t.label.SetTextColor then t.label:SetTextColor(c[1],c[2],c[3],1) end
 end
 local sc=SCOPE[self.board] or SCOPE.world
 if self.heads and self.heads[5] then self.heads[5]:SetText(sc[1]) end
 local info=self.board=='weekly' and K.PvP and K.PvP.WeeklyInfo and not previewing() and K.PvP.WeeklyInfo()
 self.note:SetText(info and ('WEEK '..tostring(info.week)..' - WORLD PVP HKS ONLY, RESETS '..tostring(info.boundary or 'UTC MONDAY')..'. COUNTS ONLY WHAT KWC OBSERVED; NOT BACKFILLED, MAY BE PARTIAL.') or '')
 local total=#self.list
 local ranked=0;for _,e in ipairs(self.list) do if e.value then ranked=ranked+1 end end
 local y=62
 for i,r in ipairs(self.rows) do
  local e=self.list[self.offset+i]
  if e then
   r.entry=e
   local pos=e.value and (self.offset+i) or nil
   r:Set(e,pos,self.selected and self.selected.name==e.name)
   if not e.value then r.value:SetText('—');r.mark:SetText('') end
   r:Show()
   -- Rows stack by their real height, so the taller first-place row never overlaps the second.
   r:ClearAllPoints();r:SetPoint('TOPLEFT',self.rows[1]:GetParent(),'TOPLEFT',0,-y);y=y+(r:GetHeight() or D.size.rowHeight)+2
  else r.entry=nil;r:Hide() end
 end
 -- Paging and the note sit directly below the last visible row (or below the reserved table when empty).
 local endY=(total>0 and y or (62+D.size.rowHeight*2))+14
 self.pager:ClearAllPoints();self.pager:SetPoint('TOPRIGHT',self.rows[1]:GetParent(),'TOPLEFT',self.rowW,-endY)
 self.note:ClearAllPoints();self.note:SetPoint('TOPLEFT',self.rows[1]:GetParent(),'TOPLEFT',0,-endY-4)
 self.pager:SetRange(total>0 and self.offset+1 or 0,math.min(total,self.offset+self.perPage),total)
 self.empty:SetText(total==0 and 'No guildmates have reported honorable kills yet. Open the War Room on guildmates\' clients or press Refresh my stats.' or '')
 -- A selection that is not in the current (filtered/paged) result set is dropped; the first visible result takes over.
 local sel
 if self.selected then for _,e in ipairs(self.list) do if e.name==self.selected.name then sel=e;break end end end
 if not sel then self.selected=nil;sel=self.list[1] end
 if sel then
  local pos
  for i,e in ipairs(self.list) do if e.name==sel.name then pos=e.value and i or nil end end
  -- Weekly: the selected value is this week's count; the all-time world value is not part of this board, so it stays an honest dash.
  local weekly=self.board=='weekly'
  self.detail:Set(weekly and {name=sel.name,race=sel.race,sex=sel.sex,class=sel.class,level=sel.level,rank=sel.rank,faction=sel.faction,value=sel.value} or sel,pos,ranked,nil,{hk=sc[2],week=sc[3]})
  if weekly then self.detail.stats[2].value:SetText('—') end
 else self.detail:Set(nil) end
 self.state={board=self.board,total=total,ranked=ranked,offset=self.offset,shown=math.min(self.perPage,math.max(0,total-self.offset))}
end
Sh.Register(LB)

----------------------------------------------------------------- Bounties
local BB={key='bounties',filter='ACTIVE',view='posters',offset=0,selected=nil,query=''}
Pg.Bounties=BB

function BB.Build(self,host)
 self.filters={}
 for i,f in ipairs({{'ACTIVE','Active'},{'ALL','All'},{'CLOSED','Closed'}}) do
  local b=button(host,f[2],80,nil,function() self.filter=f[1];self.offset=0;self.selected=nil;Sh.Update() end)
  b:SetPoint('TOPLEFT',host,'TOPLEFT',(i-1)*86,0);b.id=f[1];self.filters[i]=b
 end
 self.toggle=button(host,'List view',90,nil,function() self.view=self.view=='posters' and 'list' or 'posters';self.offset=0;Sh.Update() end)
 self.toggle:SetPoint('TOPLEFT',host,'TOPLEFT',270,0)
 self.post=button(host,'Post bounty',130,'primary',function() self:OpenForm() end);self.post:SetPoint('TOPRIGHT',host,'TOPRIGHT',0,0)
 self.items={}
 self.posters={}
 self.pager=pager(host,function(d) self:Page(d) end);self.pager:SetPoint('BOTTOMLEFT',host,'BOTTOMLEFT',0,0)
 self.empty=W.text(host,D.type.body,'muted','body');self.empty:SetPoint('TOPLEFT',host,'TOPLEFT',12,-60)
 -- detail / actions
 -- Dossier for the selected bounty: identity header, labelled facts, then one primary action and quieter secondary ones.
 local d=W.Panel(host,280,490);d:SetPoint('TOPRIGHT',host,'TOPRIGHT',0,-44);self.drawer=d
 d.portrait=W.Portrait(d,'l');d.portrait:SetPoint('TOPLEFT',d,'TOPLEFT',14,-14)
 d.name=W.text(d,D.type.section,'gold','display');d.name:SetPoint('TOPLEFT',d.portrait,'TOPRIGHT',12,-2);d.name:SetWidth(190);d.name:SetJustifyH('LEFT');d.name:SetWordWrap(false)
 d.who=W.text(d,D.type.small,'muted','body');d.who:SetPoint('TOPLEFT',d.name,'BOTTOMLEFT',0,-3);d.who:SetWidth(190);d.who:SetJustifyH('LEFT');d.who:SetWordWrap(false)
 d.rule=W.fill(d,'goldDim','ARTWORK');d.rule:SetPoint('TOPLEFT',d,'TOPLEFT',14,-84);d.rule:SetPoint('TOPRIGHT',d,'TOPRIGHT',-14,-84);d.rule:SetHeight(1)
 local function field(label,x,y,w,size,role)
  local l=W.text(d,D.type.kicker,'faint','narrow');l:SetPoint('TOPLEFT',d,'TOPLEFT',x,y);l:SetText(label)
  local v=W.text(d,size or D.type.body,role or 'text','body');v:SetPoint('TOPLEFT',l,'BOTTOMLEFT',0,-2);v:SetWidth(w);v:SetJustifyH('LEFT');v:SetWordWrap(false)
  return v,l
 end
 d.reward=field('REWARD',14,-96,120,D.type.number,'gold')
 d.status=field('STATUS',148,-96,118,D.type.body,'text')
 d.seen=field('LAST SEEN',14,-140,252,D.type.body,'text')
 d.by=field('POSTED BY',14,-182,130,D.type.body,'text')
 d.sightings=field('SIGHTINGS',148,-182,118,D.type.body,'text')
 d.reason,d.reasonLabel=field('REASON',14,-224,252,D.type.small,'muted');d.reason:SetWordWrap(true);d.reason:SetHeight(32)
 d.rule2=W.fill(d,'goldDim','ARTWORK');d.rule2:SetPoint('TOPLEFT',d,'TOPLEFT',14,-272);d.rule2:SetPoint('TOPRIGHT',d,'TOPRIGHT',-14,-272);d.rule2:SetHeight(1)
 -- claim is the primary action; the rest are secondary, withdraw is the only danger action.
 local acts={{'claim','Claim kill','primary',34},{'sight','Report sighting here','secondary',28},{'pot','Pot & payments','secondary',28},{'complete','Mark completed','secondary',28},{'withdraw','Withdraw','danger',28},{'reopen','Reopen','secondary',28}}
 d.btn={};d.acts=acts
 for i,a in ipairs(acts) do
  local b=button(d,a[2],252,a[3],function() self:Act(a[1]) end,a[4]);b:SetPoint('TOP',d,'TOP',0,-284);d.btn[a[1]]=b
 end
 d:Hide()
 -- composer
 local f=CreateFrame('Frame',nil,host);f:SetSize(380,230);f:SetPoint('CENTER',host,'CENTER',0,0);f:SetFrameLevel(host:GetFrameLevel()+20)
 f.bg=W.fill(f,'panel','BACKGROUND');f.bg:SetAllPoints(f);f.edge=W.fill(f,'gold','BORDER')
 f.edge:SetPoint('TOPLEFT');f.edge:SetPoint('TOPRIGHT');f.edge:SetHeight(2)
 f.title=W.text(f,D.type.section,'gold','display');f.title:SetPoint('TOPLEFT',f,'TOPLEFT',16,-14);f.title:SetText('Post a bounty')
 local y=-46
 f.fields={}
 for _,def in ipairs({{'target','Enemy name'},{'reason','Reason (optional)'},{'reward','Reward, e.g. 50g'}}) do
  local l=W.text(f,D.type.kicker,'faint','narrow');l:SetPoint('TOPLEFT',f,'TOPLEFT',16,y);l:SetText(def[2]:upper())
  local e=input(f,348,def[1]=='reason' and 48 or 36);e:SetPoint('TOPLEFT',f,'TOPLEFT',16,y-14);f.fields[def[1]]=e;y=y-52
 end
 f.submit=button(f,'Post bounty',130,'primary',function() self:SubmitForm() end);f.submit:SetPoint('BOTTOMRIGHT',f,'BOTTOMRIGHT',-16,14)
 f.cancel=button(f,'Cancel',90,nil,function() f:Hide() end);f.cancel:SetPoint('RIGHT',f.submit,'LEFT',-8,0)
 f:Hide();self.form=f
 if V.Ledger then V.Ledger.Build(self) end
end

function BB.OpenForm(self,name)
 local f=self.form
 f.fields.target:SetText(name or '');f.fields.reason:SetText('');f.fields.reward:SetText('')
 f:Show();f.fields.target:SetFocus()
end
function BB.SubmitForm(self)
 local f=self.form
 local target=K.Clean and K.Clean(f.fields.target:GetText(),36) or f.fields.target:GetText()
 if not target or target=='' then K.Say('Enter an enemy name.');return end
 local ok=K.Operations.AddBounty(target,{target=target,reason=K.Clean(f.fields.reason:GetText(),48),reward=K.Clean(f.fields.reward:GetText(),25)})
 if ok then f:Hide() end
 Sh.Refresh(true)
end
function BB.OnShow(self,arg)
 if type(arg)=='table' and arg.compose then self:OpenForm(arg.compose) end
 if arg==true then self:OpenForm() end
end

function BB.Page(self,d)
 local per=self.perPage or 1
 local o=self.offset+d*per
 if o<0 or o>=#self.list then return end
 self.offset=o;Sh.Update()
end

local function canManage(b)
 local me=UnitName and UnitName('player') or ''
 local e=b._raw
 return (K.SameGuildMember and K.SameGuildMember(e.author,me)) or tostring(e.author):lower()==tostring(me):lower() or (K.IsOfficer and K.IsOfficer())
end
function BB.Act(self,what)
 local b=self.selected
 if not b then return end
 local O=K.Operations
 if what=='claim' then O.ClaimBounty(b.id)
 elseif what=='complete' then O.ChangeStatus('BOUNTY',b.id,'COMPLETED')
 elseif what=='withdraw' then O.ChangeStatus('BOUNTY',b.id,'CANCELLED')
 elseif what=='reopen' then O.ChangeStatus('BOUNTY',b.id,'ACTIVE')
 elseif what=='pot' then if self.OpenLedger then self:OpenLedger() end;return
 elseif what=='sight' then
  local zone=GetRealZoneText and GetRealZoneText() or ''
  O.AddSighting(b.id,zone,'')
 end
 Sh.Refresh(true)
end

function BB.Update(self)
 if not self.items then return end
 self.list=Data.Bounties(self.filter,self.query)
 for _,t in ipairs(self.filters) do t.bg:SetAlpha(t.id==self.filter and 1 or 0.55) end
 self.toggle:SetLabel(self.view=='posters' and 'List view' or 'Poster view')
 local hostW=self.host:GetWidth();if not hostW or hostW<=0 then hostW=760 end
 local avail=hostW-300
 local grid=D.Layout.Grid(avail,D.size.posterW,D.size.posterH,12,1)
 local per
 local hostH=self.host:GetHeight()
 if not hostH or hostH<=0 then hostH=(Sh.Frame() and Sh.Frame():GetHeight() or 680)-62 end
 if self.view=='posters' then
  -- Rows that fit between the toolbar (44) and the pager (34); this was one row short and left a dead band.
  local rows=math.max(1,math.floor((hostH-44-34+12)/(D.size.posterH+12)))
  per=math.max(1,grid.columns*rows)
 else per=math.max(8,math.floor((hostH-44-34)/(D.size.rowHeight+2))) end
 self.perPage=per
 if self.offset>=#self.list then self.offset=0 end
 for _,p in ipairs(self.posters) do p:Hide() end
 for _,r in ipairs(self.items) do r:Hide() end
 local sel=self.selected
 local found=false
 if self.selected then for _,b in ipairs(self.list) do if b.id==self.selected.id then self.selected=b;found=true end end end
 if not found then self.selected=self.list[self.offset+1] end
 -- Posters widen to absorb leftover row width (no dead strip at the right), without changing the column count.
 local pw=D.size.posterW
 if grid.columns>0 then pw=math.max(D.size.posterW,math.min(176,math.floor((avail-(grid.columns-1)*12)/grid.columns))) end
 for i=1,per do
  local b=self.list[self.offset+i];if not b then break end
  if self.view=='posters' then
   local g=D.Layout.Grid(avail,pw,D.size.posterH,12,i).slots[i]
   local p=self.posters[i]
   if not p then p=W.BountyPoster(self.host);p:EnableMouse(true);self.posters[i]=p end
   p:ClearAllPoints();p:SetPoint('TOPLEFT',self.host,'TOPLEFT',g.x,-44-g.y)
   p:SetWidth(pw);p.bounty=b;p:SetScript('OnMouseUp',function() self.selected=p.bounty;Sh.Update() end)
   p:Set(b,self.selected and self.selected.id==b.id);p:Show()
  else
   local r=self.items[i]
   if not r then r=W.BountyListRow(self.host,avail);r:EnableMouse(true);self.items[i]=r end
   r:ClearAllPoints();r:SetPoint('TOPLEFT',self.host,'TOPLEFT',0,-44-(i-1)*(D.size.rowHeight+2))
   r.bounty=b;r:SetScript('OnMouseUp',function() self.selected=r.bounty;Sh.Update() end)
   r:Set(b,self.selected and self.selected.id==b.id);r:Show()
  end
 end
 local total=#self.list
 self.pager:SetRange(total>0 and self.offset+1 or 0,math.min(total,self.offset+per),total)
 self.empty:SetText(total==0 and 'No bounties here. Post one to mark an enemy for the guild.' or '')
 local d=self.drawer
 if self.selected then
  local b=self.selected
  d:Show();d.portrait:Set(b.race,b.class,b.sex)
  d.name:SetText(b.target or 'Unknown')
  local who=D.Portrait.Describe(b.race,b.class);if who=='Unknown' then who='Identity unknown' end
  local lv=tonumber(b.level);d.who:SetText(who..(lv and (' · '..lv) or ''))
  local rw=tostring(b.reward or '');if rw=='' then rw='—' end
  d.reward:SetText(rw)
  d.status:SetText((b.status and b.status~='') and (b.status:sub(1,1):upper()..b.status:sub(2)) or '—')
  local seen=b.zone or '';if b.seenAge then seen=(seen~='' and (seen..' · ') or '')..D.Age(b.seenAge) end
  d.seen:SetText(seen~='' and seen or 'Not seen yet')
  d.by:SetText(b.author and tostring(b.author) or '—')
  d.sightings:SetText(tostring(b.sightings or 0))
  d.reason:SetText((b.reason and b.reason~='') and b.reason or 'No reason given.')
  local active=b.status=='active'
  local manage=canManage(b)
  d.btn.claim:SetShown(active);d.btn.sight:SetShown(active);d.btn.pot:SetShown(V.Ledger and V.Ledger.Available() or false)
  d.btn.complete:SetShown(active and manage);d.btn.withdraw:SetShown(active and manage);d.btn.reopen:SetShown((not active) and manage)
  -- Stack only the visible actions so there are no gaps; the primary action keeps its larger size.
  local ay=-284
  for _,a in ipairs(d.acts) do
   local bt=d.btn[a[1]]
   if bt:IsShown() then bt:ClearAllPoints();bt:SetPoint('TOP',d,'TOP',0,ay);ay=ay-(a[4]+(a[1]=='claim' and 10 or 6)) end
  end
 else d:Hide() end
 if V.Ledger then V.Ledger.Refresh(self) end
 self.state={filter=self.filter,view=self.view,total=total,perPage=per,selected=self.selected and self.selected.id}
end
Sh.Register(BB)

------------------------------------------------------------------ Dashboard
local DB={key='dashboard'}
Pg.Dashboard=DB

function DB.Build(self,host)
 self.tiles={}
 for i,label in ipairs({'MY WORLD HK','MY POSITION','ACTIVE BOUNTIES','GUILD REPORTING'}) do
  local t=CreateFrame('Frame',nil,host);t:SetSize(180,64);t:SetPoint('TOPLEFT',host,'TOPLEFT',(i-1)*190,0)
  t.bg=W.fill(t,'panel','BACKGROUND');t.bg:SetAllPoints(t)
  t.value=W.text(t,D.type.numberLarge,'text','display');t.value:SetPoint('TOPLEFT',t,'TOPLEFT',12,-8)
  t.label=W.text(t,D.type.kicker,'faint','narrow');t.label:SetPoint('TOPLEFT',t.value,'BOTTOMLEFT',0,-2);t.label:SetText(label)
  self.tiles[i]=t
 end
 self.head=W.text(host,D.type.section,'gold','display');self.head:SetPoint('TOPLEFT',host,'TOPLEFT',0,-84);self.head:SetText('TOP WARRIORS')
 self.rows={}
 for i=1,5 do
  local r=W.LeaderRow(host,500);r:SetPoint('TOPLEFT',host,'TOPLEFT',0,-110-(i-1)*(D.size.rowHeight+2))
  r:EnableMouse(true);r:SetScript('OnMouseUp',function() Pg.Leaderboards.selected=r.entry;Sh.Show('leaderboards') end)
  self.rows[i]=r
 end
 self.bhead=W.text(host,D.type.section,'gold','display');self.bhead:SetPoint('TOPLEFT',host,'TOPLEFT',530,-84);self.bhead:SetText('LATEST BOUNTIES')
 self.brows={}
 for i=1,5 do
  local r=W.BountyListRow(host,230);r:SetPoint('TOPLEFT',host,'TOPLEFT',530,-110-(i-1)*(D.size.rowHeight+2))
  r:EnableMouse(true);r:SetScript('OnMouseUp',function() Pg.Bounties.selected=r.bounty;Sh.Show('bounties') end)
  self.brows[i]=r
 end
 self.bempty=W.text(host,D.type.body,'muted','body');self.bempty:SetPoint('TOPLEFT',host,'TOPLEFT',530,-122)
 self.cta=button(host,'Post bounty',130,'primary',function() Sh.Show('bounties',true) end);self.cta:SetPoint('TOPLEFT',host,'TOPLEFT',530,-110-5*(D.size.rowHeight+2)-8)
 self.lb=button(host,'Full leaderboard',150,nil,function() Sh.Show('leaderboards') end);self.lb:SetPoint('TOPLEFT',host,'TOPLEFT',0,-110-5*(D.size.rowHeight+2)-8)
end

function DB.Update(self)
 if not self.rows then return end
 local pos,total,entry=Data.MyPosition('world')
 local list=Data.Leaders('world')
 local ranked=0;for _,e in ipairs(list) do if e.value then ranked=ranked+1 end end
 local bounties=Data.Bounties('ACTIVE')
 self.tiles[1].value:SetText(entry and entry.value and D.Number(entry.value) or '—')
 self.tiles[2].value:SetText(pos and ('#'..pos..'/'..ranked) or '—')
 self.tiles[3].value:SetText(tostring(#bounties))
 self.tiles[4].value:SetText(ranked..'/'..#list)
 for i,r in ipairs(self.rows) do
  local e=list[i]
  if e and e.value then r.entry=e;r:Set(e,i,false);r:Show() else r.entry=nil;r:Hide() end
 end
 for i,r in ipairs(self.brows) do
  local b=bounties[i]
  if b then r.bounty=b;r:Set(b,false);r:Show() else r.bounty=nil;r:Hide() end
 end
 self.bempty:SetText(#bounties==0 and 'No active bounties.' or '')
 self.state={reporting=ranked,members=#list,bounties=#bounties,position=pos}
end
Sh.Register(DB)
