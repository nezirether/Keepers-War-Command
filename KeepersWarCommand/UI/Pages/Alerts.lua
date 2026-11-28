-- War Room page: Alerts. Each popup channel can be toggled, previewed,
-- positioned, timed and given its own sound preference. Automatic alerts never
-- appear inside raids, dungeons, battlegrounds or uncertain/loading states;
-- previews always work so players can place them anywhere.
local K=KWC
local Kit,S,P,W=K.Kit,K.WarRoomSkin,K.WarRoomPages,K.WarRoom2
local OWNER=S.OWNER

local page={id='alerts',title='Alerts',subtitle='Popups for PvP, bounties, operations, groups and officer notices.',group='system'}
local cards={}
local function v() return KWCDB and KWCDB.settings or {} end
local function flag(key,default) return function() local x=v()[key];if x==nil then return default end;return x end end
local function setFlag(key) return function(val) v()[key]=val and true or false end end
local function lfgPrefs() local s=v();s.guildLFG=s.guildLFG or {};return s.guildLFG end

-- Channel definitions: switches and the engine calls behind them.
local DEFS={
 {key='worldPvPDeath',title='Guildmate slain',desc='When a guildmate dies to an enemy player in the open world.',mod=function() return K.WorldPvPDeaths end,
  switches={
   {'Popup',flag('worldPvPDeathAlerts',true),function(x) K.WorldPvPDeaths.SetEnabled(x) end},
   {'Sound',flag('worldPvPDeathSound',true),function(x) K.WorldPvPDeaths.SetSound(x) end},
   {'Chat line',flag('worldPvPDeathChat',true),function(x) K.WorldPvPDeaths.SetChat(x) end},
   {'Smart Mode (quiet during big fights)',flag('worldPvPDeathSmart',true),function(x) K.WorldPvPDeaths.SetSmart(x) end},
   {'Hide while I am in combat',flag('worldPvPDeathSuppressInCombat',false),function(x) K.WorldPvPDeaths.SetCombatSuppression(x) end},
   {'Report my own deaths to the guild',flag('worldPvPDeathBroadcast',true),setFlag('worldPvPDeathBroadcast')},
  }},
 {key='pvpKill',title='Enemy slain',desc='When a guildmate earns an honorable kill in the open world.',mod=function() return K.WorldPvPKills end,
  switches={
   {'Popup',flag('pvpKillAlerts',true),function(x) K.WorldPvPKills.SetEnabled(x) end},
   {'Sound',flag('pvpKillSound',true),function(x) K.WorldPvPKills.SetSound(x) end},
   {'Chat line',flag('pvpKillChat',true),function(x) K.WorldPvPKills.SetChat(x) end},
   {'Smart Mode (quiet during big fights)',flag('pvpKillSmart',true),function(x) K.WorldPvPKills.SetSmart(x) end},
   {'Share my kills with the guild',flag('pvpKillBroadcast',true),function(x) K.WorldPvPKills.SetBroadcast(x) end},
   {'Also pop up killing blows that earn no honor',function() return K.WorldPvPKills.KillMode()=='all' end,function(x) K.WorldPvPKills.SetKillMode(x and 'all' or 'honor') end},
  },
  -- Sharing your kills and choosing which kills pop up are separate decisions.
  headings={[5]='What you share',[6]='Which kills pop up'},
  note='Killing blows come from Forever\'s PARTY_KILL event: only your own (or your pet\'s) killing blow is visible. Kills a party member finishes still show only when they earn you honor.'},
 {key='bountyAlert',title='Bounty target spotted',desc='When an active bounty or watched enemy appears on your screen (target, mouseover, nameplates). Bounties take priority.',mod=function() return K.BountyAlerts end,
  switches={
   {'Popup',flag('bountyAlerts',true),function(x) K.BountyAlerts.SetEnabled(x) end},
   {'Sound',function() return K.QOL.Enabled('bountySound') end,function(x) v().bountySound=x end},
   {'Friendly test mode (match allies for testing)',function() return K.BountyAlerts.TestMode() end,function(x) K.BountyAlerts.SetTestMode(x) end},
  }},
 {key='ctaNotice',title='New call to arms',desc='When a guildmate posts a new Call to Arms during your session.',
  switches={
   {'Popup',flag('ctaPopup',true),setFlag('ctaPopup')},
   {'Sound',function() return K.QOL.Enabled('ctaSound') end,function(x) v().ctaSound=x end},
   {'Chat line for calls received from older clients',flag('alerts',true),function(x) v().alerts=x end},
  }},
 {key='lfgNotice',title='Guild groups',desc='Guild LFG listings that match you, interest in your listing, and invitations.',
  switches={
   {'Popup',flag('lfgPopup',true),setFlag('lfgPopup')},
   {'Sound',function() return K.QOL.Enabled('lfgSound') end,function(x) v().lfgSound=x end},
   {'New listings in my level range',function() return lfgPrefs().matching==true end,function(x) lfgPrefs().matching=x end},
   {'Guildmates interested in my listing',function() return lfgPrefs().interest==true end,function(x) lfgPrefs().interest=x end},
   {'Invitations from listing leaders',function() return lfgPrefs().invitation==true end,function(x) lfgPrefs().invitation=x end},
  }},
 {key='officerNotice',title='Officer announcements',desc='Authorized War Council and Warchief notices. Notices are labeled as officer messages and automatically suppressed in instances.',
  switches={
   {'Popup',flag('officerNotice',true),setFlag('officerNotice')},
   {'Sound',function() return K.QOL.Enabled('officerNoticeSound') end,function(x) v().officerNoticeSound=x end},
  }},
}

for _,tier in ipairs({'Standard','Heroic','Legendary'}) do
 DEFS[#DEFS+1]={key=tier=='Standard' and 'warCelebration' or 'warCelebration'..tier,title=tier..' celebration',desc='Customize this celebration tier independently.',switches={}}
end
local SIDE=170
local function channel(key) return K.Toast.channels[key] end
local function buildCard(parent,def)
 local c=S.Card(parent,def.title)
 c.desc=S.Para(c.body,300,'muted',12);c.desc:SetPoint('TOPLEFT');c.desc:SetText(def.desc)
 c.sw={};c.headings={}
 for index,label in pairs(def.headings or {}) do
  c.headings[index]=S.Text(c.body,'kicker','accentText');c.headings[index]:SetText(label:upper())
 end
 for i,s in ipairs(def.switches) do
  c.sw[i]=S.Switch(c.body,s[1],s[2],function(x) Kit.Safe(s[3],x) end,380)
 end
 c.duration=S.Field(c.body,'Seconds on screen (3-30)',180,2,'8')
 c.duration.keepWidth=true
 c.duration.edit:SetScript('OnEnterPressed',function(self)
  local n=tonumber(self:GetText());local ch=channel(def.key)
  if not n or n<3 or n>30 then c.duration:Error('3 to 30');return end
  v()[ch.durationKey or (def.key..'Duration')]=math.floor(n);self:ClearFocus()
 end)
 c.duration.edit:SetScript('OnEditFocusLost',function(self) local n=tonumber(self:GetText());local ch=channel(def.key);if n and n>=3 and n<=30 then v()[ch.durationKey or (def.key..'Duration')]=math.floor(n) end end)
 c.scale=S.Field(c.body,'Alert size (50-200%)',180,3,'100')
 c.scale.keepWidth=true
 local function applyScale(self)
  local n=tonumber(self:GetText());local ch=channel(def.key)
  if not n or n<50 or n>200 then c.scale:Error('50 to 200');return end
  ch:SetScale(n/100);c.scale:Error(nil)
 end
 c.scale.edit:SetScript('OnEnterPressed',function(self) applyScale(self);self:ClearFocus() end)
 c.scale.edit:SetScript('OnEditFocusLost',applyScale)
 c.opacity=S.Field(c.body,'Opacity (25-100%)',180,3,'100')
 c.opacity.keepWidth=true
 local function applyOpacity(self)
  local n=tonumber(self:GetText())
  if not n or n<25 or n>100 then c.opacity:Error('25 to 100');return end
  channel(def.key):SetOpacity(n/100);c.opacity:Error(nil)
 end
 c.opacity.edit:SetScript('OnEnterPressed',function(self) applyOpacity(self);self:ClearFocus() end)
 c.opacity.edit:SetScript('OnEditFocusLost',applyOpacity)
 c.actions=CreateFrame('Frame',nil,c.body)
 c.preview=S.Button(c.actions,'Preview','primary',function() local ch=channel(def.key);if ch.demo then ch.demo() end end,90,28)
 c.place=S.Button(c.actions,'Move','secondary',function()
  local ch=channel(def.key);ch:SetUnlocked(not ch:Unlocked());page:Update()
 end,80,28)
 c.reset=S.Button(c.actions,'Reset layout','ghost',function() channel(def.key):Reset();page:Update() end,120,28)
 if def.note then c.note=S.Para(c.body,380,'faint',12);c.note:SetText(def.note) end
 function c:LayoutBody(st)
  st:Place(self.desc,nil,12)
  local fields={self.duration,self.scale,self.opacity}
  -- Wide cards put the three numbers beside the switches; narrow cards stack them.
  local side=st.width>=410 and #self.sw>0
  local column=side and st.width-SIDE-12 or st.width
  local top=st.y
  local width=st.width
  st.width=column
  for i,sw in ipairs(self.sw) do
   if self.headings[i] then st:Space(6);self.headings[i].keepWidth=false;st:Place(self.headings[i],14,2) end
   st:Place(sw,nil,2)
  end
  st.width=width
  if side then
   local y=top
   for _,field in ipairs(fields) do
    field:ClearAllPoints();field:SetPoint('TOPLEFT',self.body,'TOPLEFT',width-SIDE,-y);field:SetWidth(SIDE);field:Show();y=y+60
   end
   st.y=math.max(st.y,y)+4
  else
   st:Space(8)
   for _,field in ipairs(fields) do field:SetWidth(180);st:Place(field,52,8) end
  end
  local buttons={self.preview,self.place,self.reset}
  self.actions:SetHeight(P.Flow(buttons,self.actions,st.width,0,8))
  st:Place(self.actions,nil,10)
  if self.note then st:Place(self.note,nil,0) end
 end
 c.def=def
 return c
end

function page.Build(self,host)
 local scroll,c=Kit.Scroll(host)
 self.content=c
 self.status=S.Card(c,'Alert policy')
 self.statusText=S.Para(self.status.body,700,'text',13);self.statusText:SetPoint('TOPLEFT')
 self.master=S.Switch(self.status.body,'All alert sounds',function() return K.QOL.Enabled('alertSound') end,function(x) v().alertSound=x end,260)
 self.celebrationControls={}
 local options={{'PvP celebrations','pvp'},{'Streak milestones','streaks'},{'Bounty celebrations','bounties'},
 {'Personal milestones','milestones'},{'CTA celebrations','cta'},{'Guild achievements','guild'},
 {'Animations','animations'},{'Reduced motion','reducedMotion'}}
 for _,option in ipairs(options) do
  local key=option[2]
  self.celebrationControls[#self.celebrationControls+1]=S.Switch(self.status.body,option[1],
   function() return K.Celebrations.Preferences()[key] end,
   function(value) K.Celebrations.Preferences()[key]=value end,300)
 end
 self.intensity=S.Segmented(self.status.body,{{'Off'},{'Quiet'},{'Balanced'},{'Epic'}},
 function() return K.Celebrations.Preferences().intensity end,
 function(value) K.Celebrations.Preferences().intensity=value end,95)
 self.previews={}
 for _,level in ipairs({'Standard','Heroic','Legendary'}) do
  local value=level
  self.previews[#self.previews+1]=S.Button(self.status.body,level..' preview','secondary',function() K.Celebrations.Preview(value) end,145,30)
 end
 self.previews[#self.previews+1]=S.Button(self.status.body,'Sound preview','secondary',function() K.Celebrations.PreviewSound() end,145,30)
 self.previews[#self.previews+1]=S.Button(self.status.body,'Unlock all','secondary',function()
  for _,ch in ipairs(K.Toast.order) do ch:SetUnlocked(true) end;page:Update()
 end,145,30)
 self.previews[#self.previews+1]=S.Button(self.status.body,'Save & lock all','secondary',function()
  for _,ch in ipairs(K.Toast.order) do ch:SetUnlocked(false) end;page:Update()
 end,145,30)
 self.globalScale=S.Field(self.status.body,'Set all alert sizes (50-200%)',220,3,'100')
 self.globalOpacity=S.Field(self.status.body,'Set all alert opacity (25-100%)',220,3,'100')
 self.globalScale.keepWidth=true;self.globalOpacity.keepWidth=true
 self.globalApply=S.Button(self.status.body,'Apply to all alerts','primary',function()
  local scale=tonumber(self.globalScale.edit:GetText())
  local opacity=tonumber(self.globalOpacity.edit:GetText())
  self.globalScale:Error((not scale or scale<50 or scale>200) and '50 to 200' or nil)
  self.globalOpacity:Error((not opacity or opacity<25 or opacity>100) and '25 to 100' or nil)
  if not scale or scale<50 or scale>200 or not opacity or opacity<25 or opacity>100 then return end
  for _,ch in ipairs(K.Toast.order) do ch:SetScale(scale/100);ch:SetOpacity(opacity/100) end
  page:Update()
 end,180,30)
 self.chronicle=S.Para(self.status.body,600,'muted',12)
 self.status.fullWidth=true
 self.cards={self.status}
 function self.status:LayoutBody(st)
  st:Place(page.statusText,nil,10)
  st:Place(page.master,nil,8)
  st:Place(page.intensity,28,8)
  -- Celebration options sit two to a row when there is room.
  local columns=st.width>=620 and 2 or 1
  local cell=math.floor((st.width-(columns-1)*12)/columns)
  local top=st.y
  for i,control in ipairs(page.celebrationControls) do
   local column,row=(i-1)%columns,math.floor((i-1)/columns)
   control:ClearAllPoints();control:SetPoint('TOPLEFT',page.status.body,'TOPLEFT',column*(cell+12),-(top+row*31))
   control:SetWidth(cell);control:Show()
  end
  st.y=top+math.ceil(#page.celebrationControls/columns)*31+4
  st:Actions(page.previews,8)
  st:Place(page.globalScale,52,8)
  st:Place(page.globalOpacity,52,8)
  st:Place(page.globalApply,30,12)
  st:Place(page.chronicle,nil,6)
 end
 for i,def in ipairs(DEFS) do cards[i]=buildCard(c,def);self.cards[#self.cards+1]=cards[i] end
 P.CardNavigation(host,scroll,{{'Policy',self.status,80},{'Guild deaths',cards[1]},{'Kills',cards[2],70},
  {'Bounties',cards[3],90},{'Calls to Arms',cards[4],112},{'Guild LFG',cards[5],96},{'Standard',cards[6]},{'Heroic',cards[7]},{'Legendary',cards[8]}})
 host:SetScript('OnSizeChanged',function() self:Layout() end)
 self:Layout()
end
function page.Layout(self)
 local c=self.content;if not c then return end
 local w=c:GetWidth()
 P.CardGrid(c,w>0 and w or 664,self.cards,340)
end
function page.Update(self)
 if not self.content then return end
 local P2=K.InstanceAlerts
 local allowed=P2 and P2.Allowed and P2.Allowed()
 self.statusText:SetText((allowed and S.Code('good')..'Automatic alerts are active (open world confirmed).|r' or S.Code('warn')..'Automatic alerts are paused here.|r')..
  '  Alerts never fire automatically inside raids, dungeons, battlegrounds, or while loading/uncertain. They resume only after the open world is confirmed. Previews always work.')
 self.master:Update()
 K.Celebrations.Preferences().sounds=K.QOL.Enabled('alertSound')
 self.intensity:Update()
 for _,control in ipairs(self.celebrationControls) do control:Update() end
 local kills,best=K.Celebrations.Stats()
 local entries={'War Chronicle • recent personal commendations',kills..' locally observed killing blows • best observed streak '..best}
 for i,event in ipairs(K.Celebrations.History()) do
  if i>8 then break end
  entries[#entries+1]=date('%Y-%m-%d %H:%M',event.at)..' • '..event.title..' • '..(event.detail or '')
 end
 self.chronicle:SetText(table.concat(entries,'\n'))
 for _,card in ipairs(cards) do
  for _,sw in ipairs(card.sw) do sw:Update() end
  local ch=channel(card.def.key)
  card.place:SetLabel(ch and ch:Unlocked() and 'Lock' or 'Move')
  if not card.scale.edit:HasFocus() and ch then card.scale:Set(math.floor(ch:Scale()*100+0.5)) end
  if not card.opacity.edit:HasFocus() and ch then card.opacity:Set(math.floor(ch:Opacity()*100+0.5)) end
  if not card.duration.edit:HasFocus() and ch then card.duration:Set(math.floor(ch:Duration())) end
 end
 self:Layout()
end
W.Register(page)
