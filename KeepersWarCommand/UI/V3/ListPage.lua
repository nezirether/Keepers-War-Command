-- Shared builder for read-only ranked/directory pages (Records, Services).
-- opts={key,tabs={{id,label}},rows=function(tab,query)->{{title,sub,meta,tag,mine}},
--       empty=function(tab,query)->string, note=function(tab)->string, handoff={label,page}}
local K=KWC
local V=K.V3 or {};K.V3=V
local D=K.Design
local W=D.Widgets
local Sh,Pg=V.Shell,V.Pages

function Pg.ListPage(opts)
 local P={key=opts.key,tab=opts.tabs[1][1],query='',offset=0,perPage=9}
 function P.Build(self,host)
  self.tabs={}
  local x=0
  for i,t in ipairs(opts.tabs) do
   local b=Pg.button(host,t[2],t[3] or 130,nil,function() self.tab=t[1];self.offset=0;Sh.Update() end);b:SetPoint('TOPLEFT',host,'TOPLEFT',x,0);b.id=t[1];self.tabs[i]=b;x=x+(t[3] or 130)+6
  end
  self.search=Pg.input(host,200,40);self.search:SetPoint('TOPRIGHT',host,'TOPRIGHT',-160,-1)
  self.search:SetScript('OnTextChanged',function(e) self.query=e:GetText() or '';self.offset=0;Sh.Update() end)
  if opts.handoff then
   self.hand=Pg.button(host,opts.handoff.label,150,nil,function() Sh.Frame():Hide();if Sh.legacyShow then Sh.legacyShow(opts.handoff.page) end end)
   self.hand:SetPoint('TOPRIGHT',host,'TOPRIGHT',0,0)
  end
  self.note=W.text(host,D.type.small,'faint','body');self.note:SetPoint('TOPLEFT',host,'TOPLEFT',0,-34);self.note:SetWidth(740);self.note:SetJustifyH('LEFT')
  self.rows={}
  for i=1,self.perPage do
   local r=CreateFrame('Frame',nil,host);r:SetSize(740,40);r:SetPoint('TOPLEFT',host,'TOPLEFT',0,-62-(i-1)*42)
   r.bg=W.fill(r,'row','BACKGROUND');r.bg:SetAllPoints(r)
   r.tag=W.text(r,D.type.number,'muted','narrow');r.tag:SetPoint('LEFT',r,'LEFT',10,0);r.tag:SetWidth(44);r.tag:SetJustifyH('LEFT')
   r.title=W.text(r,D.type.body,'text','display');r.title:SetPoint('TOPLEFT',r,'TOPLEFT',60,-5);r.title:SetWidth(470);r.title:SetJustifyH('LEFT')
   r.sub=W.text(r,D.type.small,'muted','body');r.sub:SetPoint('TOPLEFT',r.title,'BOTTOMLEFT',0,-2);r.sub:SetWidth(470);r.sub:SetJustifyH('LEFT')
   r.meta=W.text(r,D.type.number,'text','display');r.meta:SetPoint('RIGHT',r,'RIGHT',-12,0);r.meta:SetJustifyH('RIGHT')
   self.rows[i]=r
  end
  self.pager=Pg.pager(host,function(d) local o=self.offset+d*self.perPage;if o<0 or o>=#self.list then return end;self.offset=o;Sh.Update() end)
  self.pager:SetPoint('TOPRIGHT',host,'TOPRIGHT',0,-62-self.perPage*42-4)
  self.empty=W.text(host,D.type.body,'muted','body');self.empty:SetPoint('TOPLEFT',host,'TOPLEFT',12,-80);self.empty:SetWidth(700);self.empty:SetJustifyH('LEFT')
 end
 function P.Update(self)
  if not self.rows then return end
  for _,b in ipairs(self.tabs) do b.bg:SetAlpha(b.id==self.tab and 1 or 0.55) end
  local ok,list=pcall(opts.rows,self.tab,self.query)
  self.list=ok and type(list)=='table' and list or {}
  for i,r in ipairs(self.rows) do
   local it=self.list[self.offset+i]
   if it then
    r:Show();r.tag:SetText(it.tag or '');r.title:SetText(it.title or '');r.sub:SetText(it.sub or '');r.meta:SetText(it.meta or '')
    r.bg:SetColorTexture(unpack(D.Color(it.mine and 'selected' or 'row')))
   else r:Hide() end
  end
  self.pager:SetRange(#self.list>0 and self.offset+1 or 0,math.min(#self.list,self.offset+self.perPage),#self.list)
  self.note:SetText(opts.note and opts.note(self.tab) or '')
  self.empty:SetText(#self.list==0 and opts.empty(self.tab,self.query) or '')
  self.state={tab=self.tab,total=#self.list,failed=not ok}
 end
 return Sh.Register(P)
end
