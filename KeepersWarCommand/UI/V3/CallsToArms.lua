-- KWC 3.0 Calls to Arms page: list, respond, post, resolve. Rules and sync
-- stay in Engine/Operations.lua; this page only calls them.
local K=KWC
local V=K.V3 or {};K.V3=V
local D=K.Design
local W=D.Widgets
local Sh,Data,Pg=V.Shell,V.Data,V.Pages
local C={key='cta',filter='ACTIVE',query='',offset=0,perPage=8,selected=nil,urgent=false}
Pg.CTA=C
local TONE={URGENT='danger',HIGH='warn',NORMAL='gold',LOW='faint'}

function C.Build(self,host)
 local B=Pg.button
 self.filters={}
 for i,f in ipairs({{'ACTIVE','Active'},{'ALL','All'},{'CLOSED','Closed'}}) do
  local b=B(host,f[2],80,nil,function() self.filter=f[1];self.offset=0;self.selected=nil;Sh.Update() end);b:SetPoint('TOPLEFT',host,'TOPLEFT',(i-1)*86,0);b.id=f[1];self.filters[i]=b
 end
 self.search=Pg.input(host,200,40);self.search:SetPoint('TOPLEFT',host,'TOPLEFT',270,-1)
 self.search:SetScript('OnTextChanged',function(e) self.query=e:GetText() or '';self.offset=0;Sh.Update() end)
 self.post=B(host,'Post a call',130,'primary',function() self:OpenForm() end);self.post:SetPoint('TOPRIGHT',host,'TOPRIGHT',0,0)
 self.rows={}
 for i=1,self.perPage do
  local r=CreateFrame('Button',nil,host);r:SetSize(470,46);r:SetPoint('TOPLEFT',host,'TOPLEFT',0,-44-(i-1)*48)
  r.bg=W.fill(r,'row','BACKGROUND');r.bg:SetAllPoints(r)
  r.tag=W.text(r,D.type.kicker,'gold','narrow');r.tag:SetPoint('LEFT',r,'LEFT',10,0);r.tag:SetWidth(60);r.tag:SetJustifyH('LEFT')
  r.title=W.text(r,D.type.body,'text','body');r.title:SetPoint('TOPLEFT',r,'TOPLEFT',76,-6);r.title:SetWidth(310);r.title:SetJustifyH('LEFT')
  r.sub=W.text(r,D.type.small,'muted','body');r.sub:SetPoint('TOPLEFT',r.title,'BOTTOMLEFT',0,-2);r.sub:SetWidth(310);r.sub:SetJustifyH('LEFT')
  r.count=W.text(r,D.type.small,'text','narrow');r.count:SetPoint('RIGHT',r,'RIGHT',-10,0)
  r:SetScript('OnClick',function() self.selected=r.item;Sh.Update() end)
  self.rows[i]=r
 end
 self.pager=Pg.pager(host,function(d) local o=self.offset+d*self.perPage;if o<0 or o>=#self.list then return end;self.offset=o;Sh.Update() end)
 self.pager:SetPoint('TOPLEFT',host,'TOPLEFT',320,-44-self.perPage*48-4)
 self.empty=W.text(host,D.type.body,'muted','body');self.empty:SetPoint('TOPLEFT',host,'TOPLEFT',12,-60);self.empty:SetWidth(450);self.empty:SetJustifyH('LEFT')
 local d=CreateFrame('Frame',nil,host);d:SetSize(280,440);d:SetPoint('TOPRIGHT',host,'TOPRIGHT',0,-44);self.drawer=d
 d.bg=W.fill(d,'panel','BACKGROUND');d.bg:SetAllPoints(d)
 d.title=W.text(d,D.type.section,'gold','display');d.title:SetPoint('TOPLEFT',d,'TOPLEFT',14,-14);d.title:SetWidth(252);d.title:SetJustifyH('LEFT')
 d.body=W.text(d,D.type.small,'text','body');d.body:SetPoint('TOPLEFT',d.title,'BOTTOMLEFT',0,-8);d.body:SetWidth(252);d.body:SetJustifyH('LEFT')
 d.btn={}
 for i,a in ipairs({{'Coming','I am coming'},{'Maybe','Maybe'},{'Busy','Busy'},{'resolve','Mark resolved'},{'cancel','Cancel call'},{'reopen','Reopen'}}) do
  local b=B(d,a[2],252,i==1 and 'primary' or nil,function() self:Act(a[1]) end);b:SetPoint('TOPLEFT',d,'TOPLEFT',14,-170-(i-1)*34);d.btn[a[1]]=b
 end
 d:Hide()
 local f=CreateFrame('Frame',nil,host);f:SetSize(380,230);f:SetPoint('CENTER',host,'CENTER',0,0);f:SetFrameLevel(host:GetFrameLevel()+20)
 f.bg=W.fill(f,'panel','BACKGROUND');f.bg:SetAllPoints(f)
 f.title=W.text(f,D.type.section,'gold','display');f.title:SetPoint('TOPLEFT',f,'TOPLEFT',16,-14);f.title:SetText('Post a call to arms')
 f.fields={}
 local y=-46
 for _,def in ipairs({{'zone','Zone (e.g. Hillsbrad)',45},{'objective','Objective (e.g. Defend Tarren Mill)',90}}) do
  local l=W.text(f,D.type.kicker,'faint','narrow');l:SetPoint('TOPLEFT',f,'TOPLEFT',16,y);l:SetText(def[2]:upper())
  local e=Pg.input(f,348,def[3]);e:SetPoint('TOPLEFT',f,'TOPLEFT',16,y-14);f.fields[def[1]]=e;y=y-52
 end
 f.urgent=B(f,'Priority: normal',160,nil,function() self.urgent=not self.urgent;f.urgent:SetLabel(self.urgent and 'Priority: URGENT' or 'Priority: normal') end);f.urgent:SetPoint('TOPLEFT',f,'TOPLEFT',16,-150)
 f.submit=B(f,'Post',100,'primary',function() self:SubmitForm() end);f.submit:SetPoint('BOTTOMRIGHT',f,'BOTTOMRIGHT',-16,14)
 f.cancel=B(f,'Cancel',90,nil,function() f:Hide() end);f.cancel:SetPoint('RIGHT',f.submit,'LEFT',-8,0)
 f:Hide();self.form=f
end

function C.OpenForm(self)
 local f=self.form;f.fields.zone:SetText('');f.fields.objective:SetText('');self.urgent=false;f.urgent:SetLabel('Priority: normal');f:Show()
end
function C.OnShow(self,arg) if type(arg)=='table' and arg.compose or arg==true then self:OpenForm() end end
function C.SubmitForm(self)
 local f=self.form
 local zone,obj=f.fields.zone:GetText(),f.fields.objective:GetText()
 if K.Clean(zone,45)=='' or K.Clean(obj,90)=='' then K.Say('Enter a zone and an objective.');return end
 K.Operations.QuickCTA(zone,obj,self.urgent)
 f:Hide();Sh.Refresh(true)
end
function C.Act(self,what)
 local c=self.selected;if not c then return end
 local O=K.Operations
 if what=='Coming' or what=='Maybe' or what=='Busy' then O.Respond(c.id,what)
 elseif what=='resolve' then O.ChangeStatus('CTA',c.id,'RESOLVED')
 elseif what=='cancel' then O.ChangeStatus('CTA',c.id,'CANCELLED')
 elseif what=='reopen' then O.ChangeStatus('CTA',c.id,'ACTIVE') end
 Sh.Refresh(true)
end

local function age(t) return t and t>0 and D.Age(math.max(0,time()-t)) or '' end
function C.Update(self)
 if not self.rows then return end
 for _,b in ipairs(self.filters) do b.bg:SetAlpha(b.id==self.filter and 1 or 0.55) end
 self.list=Data.CTAs(self.filter,self.query)
 for i,r in ipairs(self.rows) do
  local c=self.list[self.offset+i]
  if c then
   r.item=c;r:Show();r.tag:SetText(c.sos and 'SOS' or c.priority);r.title:SetText(c.headline)
   r.sub:SetText('by '..tostring(c.author)..' · '..age(c.created)..(c.status~='active' and (' · '..c.status) or ''))
   r.count:SetText(c.coming..' coming')
   local on=self.selected and self.selected.id==c.id
   r.bg:SetColorTexture(unpack(D.Color(on and 'selected' or 'row')))
  else r.item=nil;r:Hide() end
 end
 self.pager:SetRange(#self.list>0 and self.offset+1 or 0,math.min(#self.list,self.offset+self.perPage),#self.list)
 self.empty:SetText(#self.list==0 and (self.query~='' and 'No calls match that search.' or 'No calls to arms. Post one to rally guildmates for World PvP.') or '')
 local sel=self.selected
 if sel then local keep;for _,c in ipairs(self.list) do if c.id==sel.id then keep=c end end;sel=keep end
 if not sel then sel=self.list[self.offset+1] end
 self.selected=sel
 local d=self.drawer
 if not sel then d:Hide();self.state={total=#self.list};return end
 d:Show();d.title:SetText(sel.headline)
 local lines={'Priority: '..sel.priority..(sel.sos and ' (SOS)' or ''),'Posted by '..tostring(sel.author)..' '..age(sel.created)..' ago'}
 if sel.horde and sel.alliance then lines[#lines+1]='Seen: Horde '..sel.horde..' vs Alliance '..sel.alliance end
 if sel.notes and sel.notes~='' then lines[#lines+1]='Notes: '..sel.notes end
 lines[#lines+1]='Responses: '..sel.coming..' coming, '..sel.maybe..' maybe, '..sel.busy..' busy'
 if sel.mine then lines[#lines+1]='Your response: '..sel.mine end
 d.body:SetText(table.concat(lines,'\n'))
 local active=sel.status=='active'
 local mine=(K.IsOfficer and K.IsOfficer()) or (UnitName and tostring(sel.author):lower():find(tostring(UnitName('player')):lower(),1,true)~=nil)
 for _,k in ipairs({'Coming','Maybe','Busy'}) do d.btn[k]:SetShown(active) end
 d.btn.resolve:SetShown(active and mine and true or false);d.btn.cancel:SetShown(active and mine and true or false);d.btn.reopen:SetShown((not active) and mine and true or false)
 self.state={total=#self.list,selected=sel.id,active=active,canManage=mine and true or false}
end
Sh.Register(C)
