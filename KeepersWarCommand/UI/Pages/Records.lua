-- Historical game death rankings and Guild Records with separate recorded event details.
-- Clicking a member opens their death log with Drop Pin / Copy Coordinates,
-- enabled only for entries that carry real coordinates.
local K=KWC
local Kit,S,P,W=K.Kit,K.WarRoomSkin,K.WarRoomPages,K.WarRoom2
local OWNER=S.OWNER

local page={id='records',title='Deaths & Guild Records',subtitle='Game death totals and recorded World PvP history.',group='ops'}
local state={tab='lifetime',category=1,member=nil,query=''}
local list,side,head,note,catSeg
local TABS={
 bg={'Battleground deaths','From the game\'s Statistics, shared by members who enabled Guild Records sharing.'},
 lifetime={'Lifetime Deaths','Total deaths recorded by WoW Forever, including battlegrounds, PvE and environmental deaths.'},
 nonBG={'Non-Battleground Deaths','WoW Forever lifetime total minus battleground map deaths. Includes PvE and environmental deaths.'},
 halls={'Guild Records','Statistics boards from members who share Guild Records. Values are lifetime game Statistics.'},
}

-- Why a guildmate has no figure, from what this client has actually received.
-- Nothing is guessed: silence is reported as silence, never as zero.
local MISSING={
 off={'Sharing off','They turned Guild Records sharing off, so their figures were withdrawn.'},
 unavailable={'Shared, unavailable','Their records arrived, but their game supplied no value for this statistic. The game can show "--" instead of a number, which is not counted as zero.'},
 partial={'No death totals','Other records arrived without death totals: an older add-on version, or not synced yet.'},
  own={'Unavailable','Your game supplied no value for this statistic. The game can show "--" instead of a number, which is not counted as zero.'},
 none={'Nothing received','This client has no Guild Records from them: sharing off before you could hear it, an older version, or not synced yet.'},
}
local function missingReason(id)
 local db=KWCDB and KWCDB.guildRecords
 local entry=db and db.members and db.members[id]
 if not entry then return 'none' end
 if not next(entry.groups or {}) then return (entry.withdrawn or 0)>0 and 'off' or 'none' end
 if entry.groups[7] then return 'unavailable' end
 return 'partial'
end
-- Current guildmates this client knows about (HK rankings or Guild Records)
-- who have no value in the selected death ranking.
local function unranked(have)
 local found,out={},{}
 local function consider(name)
  local id=name and K.CurrentGuildMember(name)
  if id and not have[id] and not found[id] then
   found[id]=true
   local roster=K.RosterRecord and K.RosterRecord(id)
   out[#out+1]={key=id,name=roster and roster.name or id,missing=missingReason(id)}
  end
 end
 local db=KWCDB and KWCDB.guildRecords
 for id in pairs(db and db.members or {}) do consider(id) end
 for _,metric in ipairs({'world','lifetime'}) do
  for _,row in ipairs(K.PvP.Rankings(metric) or {}) do consider(row.name) end
 end
 table.sort(out,function(a,b) return tostring(a.name):lower()<tostring(b.name):lower() end)
 return out
end
local counts={ranked=0,missing=0}

local function rows()
 local out={}
 local data
 if state.tab=='lifetime' or state.tab=='nonBG' then data=K.GuildRecords.DeathRankings(state.tab)
 elseif state.tab=='bg' then data=K.GuildRecords.DeathRankings('battleground')
 else
  local cat=K.GuildRecords.categories[state.category]
  for i,board in ipairs(cat and cat.boards or {}) do
   local r=K.GuildRecords.Rankings(state.category,i)
   local leader=r[1]
   out[#out+1]={board=true,name=board[2],sub=board[3],value=leader and leader.value,leaderName=leader and (leader.display or leader.name),count=#r}
  end
  return out
 end
 local tracked={}
 for _,r in ipairs(data or {}) do if r.value~=nil or r.self then tracked[#tracked+1]=r end end
 table.sort(tracked,function(a,b) if a.value~=b.value then return (a.value or -1)>(b.value or -1) end;return tostring(a.display or a.name)<tostring(b.display or b.name) end)
 local top=tracked[1] and tracked[1].value or 0
 local have,place={},0
 for _,r in ipairs(tracked) do
  local n=r.display or r.name
  local id=K.CurrentGuildMember(r.name) or r.name
  if r.value~=nil then
   place=place+1;have[id]=true
   if P.Matches(n,state.query) then out[#out+1]={rank=place,name=n,key=r.name,value=r.value,top=top,self=r.self} end
  end
 end
 -- Your own row stays visible even when your game supplies no figure.
 for _,r in ipairs(tracked) do
  if r.value==nil and r.self then
   local id=K.CurrentGuildMember(r.name) or r.name
   have[id]=true
   local n=r.display or r.name
   if P.Matches(n,state.query) then out[#out+1]={name=n,key=r.name,self=true,missing='own'} end
  end
 end
 local absent=unranked(have)
 for _,r in ipairs(absent) do
  if P.Matches(r.name,state.query) then out[#out+1]=r end
 end
 counts.ranked,counts.missing=place,#absent
 return out
end
local function fill(row,r)
 row.tooltipName=r.name
 if r.board then
  row.rank:SetText('')
  row.name:SetText(r.name)
  row.sub:SetText(r.sub..(r.leaderName and (' · '..P.Who(r.leaderName)) or ''))
  row.val:SetText(r.value and tostring(r.value) or 'No data')
  row:SetScoreLayout(true)
  return
 end
 row.rank:SetText(r.rank and ('#'..r.rank) or '-');Kit.Paint(row.rank,OWNER,r.rank and r.rank<=3 and 'accentText' or 'faint','text')
 row.name:SetText(P.Who(P.Short(r.name))..(r.self and S.Code('accentText')..'  (you)|r' or ''))
 local why=r.missing and MISSING[r.missing]
 row.val:SetText(r.missing=='own' and 'Unavailable' or why and '-' or tostring(r.value))
 row:SetScoreLayout(false,r.value and r.top>0 and r.value/r.top or 0,why and r.missing~='own' and why[1] or nil)
 Kit.Paint(row.bar,OWNER,'danger','fill')
end

-- Member death log drawer.
local function deathsFor(name)
 local out={}
 local b=P.Lower(P.Short(name))
 for _,r in ipairs(KWCDB.worldPvPDeaths or {}) do
  if P.Lower(P.Short(r.victim))==b then out[#out+1]=r end
 end
 return out
end
local function renderSide()
 local st=side.stack;st:Reset()
 for _,k in ipairs({'head','score','meaning','historical','summary','entries','pin','copy','pinNote','empty'}) do side[k]:Hide() end
 if not state.member then st:Place(side.empty,50);return end
 local d=deathsFor(state.member)
 side.head:Set('Death log',P.Who(P.Short(state.member)));st:Place(side.head,nil,12)
 -- Headline figures come from the visible ranking only; unavailable is not zero.
 if state.tab~='halls' then
  local wanted,found=P.Lower(P.Short(state.member))
  for _,row in ipairs(list and list.data or {}) do
   if not row.board and P.Lower(P.Short(row.key or row.name))==wanted then found=row;break end
  end
  local why=MISSING[found and found.missing or (not found and missingReason(K.CurrentGuildMember(state.member) or state.member))]
  if found and found.value~=nil then why=nil end
  side.score.rank:SetText(found and found.value~=nil and ('#'..found.rank) or '-')
  side.score.value:SetText(found and found.value~=nil and tostring(found.value) or why and why[1] or 'Unavailable')
  side.score.valueLabel:SetText(TABS[state.tab][1])
  st:Place(side.score,58,8)
  side.meaning:Set(TABS[state.tab][2]..(why and ('\n\n'..S.Code('warn')..why[1]..':|r '..why[2]) or ''));st:Place(side.meaning,nil,12)
 end
 if state.tab=='lifetime' or state.tab=='bg' or state.tab=='nonBG' then
  local values=K.GuildRecords.DeathBreakdown(state.member)
  local function label(n) return n==nil and 'Unavailable' or tostring(n) end
  side.historical:Set(table.concat({
   S.Code('accentText')..'From the game (lifetime)|r',
   'Lifetime Deaths: '..label(values.total),
   'Battleground Deaths: '..label(values.bg),
   'Non-Battleground Deaths: '..label(values.nonBG),
   'Deaths from other players: '..label(values.pvp),
   'Raid and dungeon deaths: '..label(values.instance),
  },'\n'))
  st:Place(side.historical,nil,12)
 end
 local own=K.DeathLedger.Get and K.DeathLedger.Get()
 side.summary:Set(S.Code('accentText')..'Recorded by War Command on this computer|r\n'..#d..' world PvP deaths recorded on this client'..(own and K.PvP.PlayerName and P.Lower(P.Short(K.PvP.PlayerName()))==P.Lower(P.Short(state.member)) and ('\nYour ledger: '..(own.openWorld or 0)..' open-world, '..(own.instanced or 0)..' instanced') or ''))
 st:Place(side.summary,nil,12)
 local lines={}
 side.coord=nil
 for i,r in ipairs(d) do
  if i>8 then break end
  local ev=tostring(r.killer or '')
  local who=ev:match('^Killed by: (.+)') and ('killed by '..P.Who(ev:match('^Killed by: (.+)'))) or ev:match('^Suspected: (.+)') and ('suspected: '..P.Who(ev:match('^Suspected: (.+)'))) or 'attacker unidentified'
  local c=r.x and r.y and not P.Concealed() and K.Geo.Format(r.x,r.y)
  if c and not side.coord then side.coord=r end
  lines[#lines+1]=tostring(P.Where(r.zone))..(c and (' ('..c..')') or '')..'\n'..S.Code('faint')..who..'  -  '..tostring(r.at)..'|r'
 end
 side.entries:Set(#lines>0 and table.concat(lines,'\n') or S.Code('faint')..'No world PvP deaths recorded for this member on this client.|r');st:Place(side.entries,nil,14)
 local has=side.coord~=nil
 side.pin:SetEnabledState(has and K.Geo.CanDropPin(),has and 'Map pins are unavailable on this client.' or 'No coordinates recorded for these deaths.')
 side.copy:SetEnabledState(has and not P.Concealed(),P.Concealed() and 'Hidden while Streamer Mode is on.' or 'No coordinates recorded for these deaths.')
 st:Place(side.pin,30,6);st:Place(side.copy,30,8)
 side.pinNote:SetText(has and 'Uses the most recent death with coordinates.' or 'Coordinates are recorded only for your own deaths, on your own client. Guildmates\' death reports carry zone only (1.8.2-compatible protocol).')
 st:Place(side.pinNote,nil,6)
end

function page.Build(self,host)
 local left,right=P.Split(host,350)
 P.FitDetail(host,right,0.44,290,380,function() if side and side.fit then side.fit() end end)
 local bar=P.Toolbar(left,{search=function(t) state.query=t;if list then list:ScrollTo(1) end;self:Update() end,searchHint='Search guildmates',searchWidth=180,
  segments={{'lifetime','Lifetime'},{'bg','Battlegrounds'},{'nonBG','Non-BG'},{'halls','Guild Records'}},get=function() return state.tab end,
  set=function(v)
   state.tab=v;state.member=nil
   if v~='halls' then
    K.GuildRecords.Sample()
    state.member=K.LocalGuildMember() or UnitName('player')
   end
   if list then list:ScrollTo(1) end
   self:Update()
  end,segWidth=96})
 self.bar=bar
 head=S.Text(left,'section','text');head:SetPoint('TOPLEFT',bar,'BOTTOMLEFT',0,-18)
 note=S.Para(left,300,'faint',12);note:SetPoint('TOPLEFT',head,'BOTTOMLEFT',0,-4);note:SetPoint('RIGHT',left,'RIGHT',-4,0)
 local opts={};for i,c in ipairs(K.GuildRecords.categories) do opts[#opts+1]={i,c.name} end
 catSeg=S.Segmented(left,opts,function() return state.category end,function(v) state.category=v;self:Update() end,150)
 catSeg:SetPoint('TOPLEFT',note,'BOTTOMLEFT',0,-10)
 local function fit(_,width)
  if width>0 then
   note:SetWidth(math.max(1,width-4))
   P.SegmentWidth(catSeg,width)
  end
 end
 left:HookScript('OnSizeChanged',fit)
 fit(left,left:GetWidth()>0 and left:GetWidth() or 300)
 list=Kit.List(left,30,2,function(row) S.RankBuild(row);row:SetScript('OnClick',function(r) if not r.item.board then state.member=r.item.key or r.item.name;renderSide() end end)
  P.RightClickName(row,function(r) return r.item and not r.item.board and r.item.name or nil end) end,fill)
 P.ListHeading(left,list,note,'Records')
 Kit.Paint(list.thumb,OWNER,'line','fill')
 list.empty=P.Hero(list,{art='heroRecords',headline='No counts shared yet',body='Members appear once their client reports. Turn on sharing in Settings > Sharing to include yours.',
  action='Open sharing settings',onAction=function() W.Show('settings') end})
 list.empty:SetAllPoints(list)
 local _,c=P.DrawerBody(right)
 side={stack=P.Stack(c,300)}
 side.head=P.DrawerHead(c,300)
 side.score=CreateFrame('Frame',nil,c);side.score:SetHeight(58)
 side.score.rank=S.Text(side.score,'display','accentText');side.score.rank:SetPoint('TOPLEFT',8,-6)
 side.score.rankLabel=S.Text(side.score,'small','muted');side.score.rankLabel:SetPoint('TOPLEFT',8,-36);side.score.rankLabel:SetText('Position in this list')
 side.score.value=S.Text(side.score,'display','text');side.score.value:SetPoint('TOPRIGHT',-8,-6);side.score.value:SetJustifyH('RIGHT')
 side.score.valueLabel=S.Text(side.score,'small','muted');side.score.valueLabel:SetPoint('TOPRIGHT',-8,-36);side.score.valueLabel:SetJustifyH('RIGHT')
 side.meaning=P.Section(c,'What this record means',300)
 side.historical=P.Section(c,'WoW Forever Statistics',300)
 side.summary=P.Section(c,'KWC recorded history',300)
 side.entries=P.Section(c,'Recent world PvP deaths',300)
 side.pin=S.Button(c,'Drop map pin','primary',function()
  local r=side.coord;if r and K.Geo.DropPin(r.map,r.x,r.y) then K.Say('Map pin placed at '..K.Geo.Format(r.x,r.y)..' in '..tostring(r.zone)..'.') else K.Say('Could not place a map pin here.') end
 end,150,30);side.pin.keepWidth=true
 side.copy=S.Button(c,'Copy coordinates','secondary',function()
  local r=side.coord;if r then Kit.CopyBox(OWNER,'Death location: '..tostring(r.zone),tostring(r.zone)..' '..K.Geo.Format(r.x,r.y)) end
 end,150,30);side.copy.keepWidth=true
 side.pinNote=S.Para(c,300,'faint',12)
 side.empty=S.Empty(c,'Select a guildmate','Their recorded world PvP deaths and locations show here.',300)
 function side.fit()
  local width=c:GetWidth()
  if width>0 then side.stack.width=width;renderSide() end
 end
end
function page.Update(self)
 if not list then return end
 -- Open on your own record, as switching tabs already does.
 if not state.member and state.tab~='halls' then state.member=K.LocalGuildMember() or UnitName('player') end
 self.bar.seg:Update();catSeg:Update()
 catSeg:SetShown(state.tab=='halls')
 list.header:SetAnchor(state.tab=='halls' and catSeg or note)
 head:SetText(TABS[state.tab][1]);note:SetText(TABS[state.tab][2])
 local data=rows()
 if state.tab~='halls' then
  note:SetText(TABS[state.tab][2]..(counts.missing>0 and ('\n'..counts.ranked..' with a figure, '..counts.missing..' without one (listed last, never counted as zero).') or ''))
 end
 if state.query~='' and state.tab~='halls' then
  list.empty:Set('No matching shared records','This search only includes members with shared death statistics. HK rankings are separate. Clear search to see all available records.')
 else
  list.empty:Set('No counts shared yet','Members appear once their client reports. Turn on sharing in Settings > Sharing to include yours.')
 end
 list:SetData(data)
 renderSide()
end
W.Register(page)
