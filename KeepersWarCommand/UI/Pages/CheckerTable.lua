-- Addon Checker results: a structured, scrollable table built from the existing version protocol.
-- Read-only over K.AddonChecker (no new messages, no engine changes). Statuses use only what a reply
-- actually proves: a reply carrying a version, an explicit wire-version mismatch, or an older-protocol client.
-- A guildmate who is online but has not replied is "No reply": a client without KWC cannot answer, so
-- "not installed" is never claimed, and during the first seconds of a check the status is "Waiting".
local K=KWC
local Kit,S,P=K.Kit,K.WarRoomSkin,K.WarRoomPages
local OWNER=S.OWNER
local R={};K.CheckerReport=R

R.ROW_H,R.ROWS=22,8
R.WAIT=12 -- seconds after a request during which a missing reply is still "Waiting"

-- "3.0.0-dev.6" -> 3,0,0,6 ; "3.0.0" -> 3,0,0,math.huge (a release outranks its dev builds). nil when unreadable.
local function parse(v)
 if type(v)~='string' then return nil end
 local a,b,c=v:match('^v?(%d+)%.(%d+)%.(%d+)')
 if not a then return nil end
 local dev=v:match('%-dev%.?(%d+)')
 return {tonumber(a),tonumber(b),tonumber(c),dev and tonumber(dev) or math.huge}
end
-- 'same' | 'older' | 'newer' | 'different' for a peer's version relative to ours.
function R.Compare(peer,mine)
 if peer==mine then return 'same' end
 local p,m=parse(peer),parse(mine)
 if not p or not m then return 'different' end
 for i=1,4 do
  if p[i]<m[i] then return 'older' elseif p[i]>m[i] then return 'newer' end
 end
 return 'same'
end

local STATUS={
 self={text='This client',tone='accentText',rank=0},
 same={text='Up to date',tone='good',rank=1},
 newer={text='Newer version',tone='info',rank=2},
 older={text='Update available',tone='warn',rank=3},
 different={text='Version differs',tone='warn',rank=3},
 legacy={text='Older KWC (2.x)',tone='warn',rank=4},
 incompatible={text='Incompatible protocol',tone='danger',rank=5},
 waiting={text='Waiting...',tone='faint',rank=6},
 none={text='No reply',tone='faint',rank=7},
}
R.STATUS=STATUS

-- Builds the table rows and the summary counts. now is injectable for tests.
function R.Build(now)
 now=now or time()
 local A=K.AddonChecker
 local out={rows={},counts={replied=0,same=0,update=0,newer=0,legacy=0,incompatible=0,none=0,waiting=0,online=0},
  checking=false,requested=A and A.lastRequest or 0,inGuild=false}
 if not A or not K.GuildScope or not K.GuildScope() then return out end
 out.inGuild=true
 local name,version=A.Self()
 out.rows[#out.rows+1]={name=tostring(name or 'You'),version=version,status='self',lastSeen=now}
 local seen={}
 local mineId=K.LocalGuildMember and K.LocalGuildMember()
 if mineId then seen[mineId]=true end
 for _,peer in ipairs(A.Entries()) do
  local id=K.CurrentGuildMember(peer.name) or peer.name
  seen[id]=true
  local status
  if peer.unsupported then status='incompatible'
  elseif peer.legacy then status='legacy'
  else status=R.Compare(peer.version,K.version) end
  out.rows[#out.rows+1]={name=P.Short(peer.name),version=peer.version,status=status,lastSeen=peer.lastSeen}
  local c=out.counts
  c.replied=c.replied+1
  if status=='same' then c.same=c.same+1 elseif status=='newer' then c.newer=c.newer+1
  elseif status=='older' or status=='different' then c.update=c.update+1
  elseif status=='legacy' then c.legacy=c.legacy+1 else c.incompatible=c.incompatible+1 end
 end
 out.checking=out.requested>0 and now-out.requested<R.WAIT
 -- Online guildmates that have not replied (this client's own row excluded).
 if GetNumGuildMembers and GetGuildRosterInfo then
  for i=1,GetNumGuildMembers() or 0 do
   local rosterName,_,_,_,_,_,_,_,online=GetGuildRosterInfo(i)
   if rosterName and online then
    out.counts.online=out.counts.online+1
    local id=K.CurrentGuildMember(rosterName) or rosterName
    if not seen[id] then
     local waiting=out.checking
     out.rows[#out.rows+1]={name=P.Short(rosterName),status=waiting and 'waiting' or (out.requested>0 and 'none' or 'none'),lastSeen=nil,unchecked=out.requested==0}
     if waiting then out.counts.waiting=out.counts.waiting+1 else out.counts.none=out.counts.none+1 end
    end
   end
  end
 end
 table.sort(out.rows,function(a,b)
  local ra,rb=STATUS[a.status].rank,STATUS[b.status].rank
  if ra~=rb then return ra<rb end
  return tostring(a.name):lower()<tostring(b.name):lower()
 end)
 return out
end

-- One-line summary and the state line (progress or empty state).
function R.Summary(report)
 local c=report.counts
 if not report.inGuild then return 'Not in a guild.','Join a guild to compare KWC versions with guildmates.' end
 if report.requested==0 then
  return 'No check yet.','Press Check online guildmates to see who runs KWC and which version.'
 end
 local parts={c.replied..' replied'}
 if c.same>0 then parts[#parts+1]=c.same..' up to date' end
 if c.update>0 then parts[#parts+1]=c.update..' need an update' end
 if c.newer>0 then parts[#parts+1]=c.newer..' newer' end
 if c.legacy>0 then parts[#parts+1]=c.legacy..' older KWC' end
 if c.incompatible>0 then parts[#parts+1]=c.incompatible..' incompatible' end
 if c.none>0 then parts[#parts+1]=c.none..' no reply' end
 local state
 if report.checking then state='Checking... '..c.replied..' of '..(c.online>0 and c.online or '?')..' online guildmates have replied.'
 elseif c.replied==0 then state='No guildmate has replied. Guildmates without KWC cannot answer, so this does not mean it is missing.'
 else state='Replies are kept for 20 minutes. A guildmate with no reply is offline, does not run KWC, or has not answered yet.' end
 return table.concat(parts,'  -  '),state
end

-- The table widget: header, scrollable rows. width follows the stack; height is fixed so it never overflows the card.
function P.CheckerTable(parent)
 local f=CreateFrame('Frame',nil,parent)
 f.summary=S.Text(f,'body','text');f.summary:SetPoint('TOPLEFT',0,0)
 f.state=S.Text(f,'small','muted');f.state:SetPoint('TOPLEFT',f.summary,'BOTTOMLEFT',0,-2)
 f.headBar=CreateFrame('Frame',nil,f)
 f.headBar:SetHeight(20)
 f.heads={}
 for i,label in ipairs({'GUILDMATE','VERSION','STATUS','REPLIED'}) do
  local h=S.Text(f.headBar,'kicker','muted');S.Kick(h,label);f.heads[i]=h
 end
 local rule=Kit.Rule(f.headBar,OWNER,'lineSoft',true,1);rule:SetPoint('BOTTOMLEFT');rule:SetPoint('BOTTOMRIGHT')
 f.list=Kit.List(f,R.ROW_H,1,function(row)
  row.bg=Kit.Fill(row,OWNER,'surface')
  row.dot=row:CreateTexture(nil,'ARTWORK');row.dot:SetSize(8,8)
  row.cols={}
  for i=1,4 do row.cols[i]=S.Text(row,'body','text');row.cols[i]:SetJustifyH('LEFT');if row.cols[i].SetWordWrap then row.cols[i]:SetWordWrap(false) end end
  function row:FitColumns()
   local w=self:GetWidth();if w<=0 then w=600 end
   local nameW=math.floor(w*0.34);local verW=math.floor(w*0.22);local statW=math.floor(w*0.28)
   local x=18
   self.dot:ClearAllPoints();self.dot:SetPoint('LEFT',self,'LEFT',6,0)
   local xs={x,x+nameW,x+nameW+verW,x+nameW+verW+statW}
   local ws={nameW-6,verW-6,statW-6,math.max(1,w-xs[4]-14)}
   for i=1,4 do self.cols[i]:ClearAllPoints();self.cols[i]:SetPoint('LEFT',self,'LEFT',xs[i],0);self.cols[i]:SetWidth(ws[i]) end
  end
  row:HookScript('OnSizeChanged',row.FitColumns)
  Kit.Tooltip(row,function(self) return self.item and P.Who(self.item.name) end,function(self)
   local it=self.item;if not it then return end
   local lines={STATUS[it.status].text}
   if it.version then lines[#lines+1]='KWC '..tostring(it.version) end
   if it.lastSeen and it.status~='self' then lines[#lines+1]='Replied '..Kit.Age(it.lastSeen)..' ago' end
   return table.concat(lines,'\n')
  end)
 end,function(row,it)
  local st=STATUS[it.status]
  Kit.Paint(row.bg,OWNER,'surface','fill')
  Kit.Paint(row.dot,OWNER,st.tone,'fill')
  row.cols[1]:SetText(P.Who(it.name))
  row.cols[2]:SetText(it.version and tostring(it.version) or '-')
  row.cols[3]:SetText(st.text)
  row.cols[4]:SetText(it.lastSeen and it.status~='self' and (Kit.Age(it.lastSeen)=='now' and 'just now' or (Kit.Age(it.lastSeen)..' ago')) or '-')
  Kit.Paint(row.cols[1],OWNER,it.status=='none' and 'faint' or 'text','text')
  Kit.Paint(row.cols[3],OWNER,st.tone,'text')
  row:FitColumns()
 end)
 f.list.empty=nil
 function f:Layout(width)
  width=math.max(1,width)
  self:SetSize(width,48+20+R.ROWS*(R.ROW_H+1))
  self.summary:SetWidth(width);self.state:SetWidth(width)
  local top=self.summary:GetStringHeight()+self.state:GetStringHeight()+8
  self.headBar:ClearAllPoints();self.headBar:SetPoint('TOPLEFT',self,'TOPLEFT',0,-top);self.headBar:SetPoint('TOPRIGHT',self,'TOPRIGHT',0,-top)
  local nameW=math.floor((width-10)*0.34);local verW=math.floor((width-10)*0.22);local statW=math.floor((width-10)*0.28)
  local xs={18,18+nameW,18+nameW+verW,18+nameW+verW+statW}
  for i,h in ipairs(self.heads) do h:ClearAllPoints();h:SetPoint('LEFT',self.headBar,'LEFT',xs[i],0) end
  self.list:ClearAllPoints();self.list:SetPoint('TOPLEFT',self.headBar,'BOTTOMLEFT',0,-2)
  self.list:SetSize(width,R.ROWS*(R.ROW_H+1))
  self:SetHeight(top+20+2+R.ROWS*(R.ROW_H+1))
 end
 f.FitHeight=function(self,w) self:Layout(w) end
 function f:Update()
  local report=R.Build()
  local summary,state=R.Summary(report)
  self.summary:SetText(summary);self.state:SetText(state)
  self.report=report
  self.list:SetData(report.rows)
  self:Layout(self:GetWidth()>0 and self:GetWidth() or 600)
 end
 return f
end
