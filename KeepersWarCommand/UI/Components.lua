-- Shared responsive building blocks for the War Room page redesigns: column
-- fitting, illustrated empty states and short "how it works" lists. Built on the
-- existing Kit, skin widgets and page helpers; no engines or data live here.
local K=KWC
local Kit,S,P=K.Kit,K.WarRoomSkin,K.WarRoomPages
local OWNER=S.OWNER

-- Fit table columns into a width. spec entries, left to right:
--  {key=, width=fixed pixels} or {key=, flex=weight, min=pixels}
--  drop=n marks an optional column; higher numbers are hidden first.
-- Returns key -> {x=, w=} for the visible columns only.
function P.Columns(width,spec,gap)
 gap=gap or 8
 local hidden={}
 local function needed()
  local total,count=0,0
  for i,c in ipairs(spec) do
   if not hidden[i] then total=total+(c.width or c.min or 40);count=count+1 end
  end
  return total+math.max(0,count-1)*gap
 end
 while needed()>width do
  local worst
  for i,c in ipairs(spec) do
   if not hidden[i] and c.drop and (not worst or c.drop>spec[worst].drop) then worst=i end
  end
  if not worst then break end
  hidden[worst]=true
 end
 local spare=math.max(0,width-needed())
 local weight=0
 for i,c in ipairs(spec) do if not hidden[i] and c.flex then weight=weight+c.flex end end
 local out,x={},0
 -- When even the required columns do not fit, shrink them in proportion.
 local scale=math.min(1,width/math.max(1,needed()))
 for i,c in ipairs(spec) do
  if not hidden[i] then
   local w=c.width or c.min or 40
   if c.flex and weight>0 then w=w+math.floor(spare*c.flex/weight) end
   if scale<1 then w=math.floor(w*scale) end
   out[c.key]={x=x,w=math.max(1,w)}
   x=x+w*1+math.floor(gap*scale)
  end
 end
 return out
end

-- Illustrated empty state filling its parent. The action stays reachable at any
-- size: artwork shrinks first and then disappears.
-- opts: art (asset key), headline, body, action, onAction, secondary, onSecondary
function P.Hero(parent,opts)
 local f=CreateFrame('Frame',nil,parent)
 f.art=S.ThemedTexture(f,opts.art or 'heroCall',nil,'ARTWORK',1)
 f.headline=S.Text(f,'title','text');f.headline:SetJustifyH('CENTER')
 f.body=S.Para(f,320,'muted',13);f.body:SetJustifyH('CENTER')
 if opts.action then f.action=S.Button(f,opts.action,'primary',opts.onAction,opts.actionWidth or 200,32) end
 if opts.secondary then f.secondary=S.Button(f,opts.secondary,'secondary',opts.onSecondary,opts.secondaryWidth or 200,30) end
 f.headline:SetText(opts.headline or '');f.body:SetText(opts.body or '')
 -- Same field names as S.Empty, so callers can treat both alike.
 f.h,f.b=f.headline,f.body
 function f:Fit(width,height)
  width=math.max(1,width or self:GetWidth() or 1);height=math.max(1,height or self:GetHeight() or 1)
  local textWidth=math.max(1,math.min(380,width-32))
  self.headline:SetWidth(textWidth);self.body:SetWidth(textWidth)
  if self.headline.SetWordWrap then self.headline:SetWordWrap(true) end
  local headline=math.max(22,self.headline:GetStringHeight() or 22)
  local body=(self.body:GetText() or '')~='' and math.max(14,self.body:GetStringHeight() or 14) or 0
  local buttons={}
  for _,b in ipairs({self.action,self.secondary}) do
   if b and b:IsShown() then buttons[#buttons+1]=b;b:SetWidth(math.min(b.baseWidth,math.max(1,width-24))) end
  end
  local actions=0
  for _,b in ipairs(buttons) do actions=actions+b:GetHeight()+8 end
  if actions>0 then actions=actions+6 end
  local text=headline+(body>0 and body+8 or 0)
  -- Too short even for text and actions: drop the explanation before the action.
  local showBody=body>0 and text+actions<=height
  if not showBody then text=headline end
  local art=math.floor(math.min(176,width*0.5,height-text-actions-14))
  if art<64 then art=0 end
  local used=(art>0 and art+12 or 0)+text+actions
  local y=math.max(0,math.floor((height-used)/2))
  if art>0 then
   self.art:ClearAllPoints();self.art:SetSize(art,art);self.art:SetPoint('TOP',self,'TOP',0,-y);self.art:Show();y=y+art+12
  else self.art:Hide() end
  self.headline:ClearAllPoints();self.headline:SetPoint('TOP',self,'TOP',0,-y);y=y+headline
  if showBody then self.body:ClearAllPoints();self.body:SetPoint('TOP',self,'TOP',0,-y-8);self.body:Show();y=y+body+8
  else self.body:Hide() end
  if actions>0 then y=y+6 end
  for _,b in ipairs(buttons) do
   b:ClearAllPoints();b:SetPoint('TOP',self,'TOP',0,-y-8);y=y+b:GetHeight()+8
  end
  self.used,self.artSize=y,art
  return y
 end
 for _,b in ipairs({f.action,f.secondary}) do if b then b.baseWidth=b:GetWidth() end end
 function f:Set(headline,body)
  self.headline:SetText(headline or '');self.body:SetText(body or '');self:Fit()
 end
 f:SetScript('OnSizeChanged',function(self,w,h) if w>0 and h>0 then self:Fit(w,h) end end)
 f:SetScript('OnShow',function(self) if self:GetWidth()>0 and self:GetHeight()>0 then self:Fit() end end)
 return f
end

-- A short numbered explanation: icon, title and wrapped text per step.
-- steps: { {icon=asset key, title=, text=}, ... }
function P.Steps(parent,steps)
 local f=CreateFrame('Frame',nil,parent)
 f.rows={}
 for i,step in ipairs(steps) do
  local row=CreateFrame('Frame',nil,f)
  row.icon=S.ThemedTexture(row,step.icon or 'iconFlag',26,'ARTWORK');row.icon:SetPoint('TOPLEFT',0,-2)
  row.title=S.Text(row,'section','accentText');row.title:SetPoint('TOPLEFT',38,0);row.title:SetText(step.title or '')
  row.text=S.Para(row,260,'muted',12);row.text:SetPoint('TOPLEFT',38,-20);row.text:SetText(step.text or '')
  f.rows[i]=row
 end
 function f:FitHeight(width)
  width=math.max(80,width or self:GetWidth() or 300)
  local y=0
  for _,row in ipairs(self.rows) do
   row.title:SetWidth(width-38);row.text:SetWidth(width-38)
   local h=22+math.max(14,row.text:GetStringHeight() or 14)
   row:ClearAllPoints();row:SetPoint('TOPLEFT',self,'TOPLEFT',0,-y);row:SetSize(width,h)
   y=y+h+14
  end
  self:SetHeight(math.max(1,y-14))
  return self:GetHeight()
 end
 return f
end

-- Keep a master/detail split usable: the detail pane takes a share of the host
-- width within limits, so the list never collapses at the minimum window size.
function P.FitDetail(host,detail,share,minimum,maximum,after)
 local function fit(_,width)
  if width<=0 then return end
  detail:SetWidth(math.floor(Kit.Clamp(width*share,minimum,maximum)))
  if after then after(width) end
 end
 host:HookScript('OnSizeChanged',fit)
 fit(host,host:GetWidth())
 return fit
end

-- Grouped label / value rows with values aligned on the right.
-- f:Set({{title='Guild reports',rows={{'Honorable kills',3},...}},...})
function P.StatList(parent)
 local f=CreateFrame('Frame',nil,parent)
 f.lines={}
 local function line(i)
  local row=f.lines[i]
  if not row then
   row=CreateFrame('Frame',nil,f);row:SetHeight(20);row:EnableMouse(false)
   row.label=S.Text(row,'small','muted');row.label:SetPoint('LEFT',8,0)
   row.value=S.Text(row,'body','text');row.value:SetPoint('RIGHT',-8,0);row.value:SetJustifyH('RIGHT')
   row.rule=Kit.Rule(row,OWNER,'lineSoft',true,1);row.rule:SetPoint('BOTTOMLEFT');row.rule:SetPoint('BOTTOMRIGHT')
   f.lines[i]=row
  end
  return row
 end
 function f:Set(groups)
  local n=0
  for _,group in ipairs(groups or {}) do
   if group.title then
    n=n+1;local row=line(n)
    row.heading=true;row.labelText,row.valueText=group.title,''
   end
   for _,pair in ipairs(group.rows or {}) do
    n=n+1;local row=line(n)
    row.heading=false;row.labelText,row.valueText=pair[1],tostring(pair[2])
   end
  end
  self.count=n
  for i,row in ipairs(self.lines) do
   if i<=n then
    row.label:SetText(row.labelText);row.value:SetText(row.valueText)
    Kit.Paint(row.label,OWNER,row.heading and 'accentText' or 'muted','text')
    row:Show()
   else row:Hide() end
  end
  self:FitHeight(self:GetWidth())
 end
 function f:FitHeight(width)
  width=math.max(80,width or 0)
  local y=0
  for i=1,self.count or 0 do
   local row=self.lines[i]
   if row.heading and i>1 then y=y+6 end
   local valueWidth=row.heading and 1 or math.floor(width*0.52)
   row:ClearAllPoints();row:SetPoint('TOPLEFT',self,'TOPLEFT',0,-y);row:SetSize(width,20)
   row.value:SetWidth(math.max(1,valueWidth));row.label:SetWidth(math.max(1,width-valueWidth-22))
   y=y+21
  end
  self:SetHeight(math.max(1,y))
  return self:GetHeight()
 end
 return f
end
