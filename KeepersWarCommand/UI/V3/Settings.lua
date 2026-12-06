-- KWC 3.0 Settings and Alerts pages. One searchable list of settings that call
-- the same engine switches as the 2.0 pages (no new SavedVariables, no new
-- behaviour). Position/timing editors, diagnostics detail, tutorial and the
-- addon checker stay one click away on the 2.0 pages.
local K=KWC
local V=K.V3 or {};K.V3=V
local D=K.Design
local W=D.Widgets
local Sh,Pg=V.Shell,V.Pages
local S={};V.SettingsRegistry=S

local function v() return KWCDB and KWCDB.settings or {} end
local function flag(key,default) return function() local x=v()[key];if x==nil then return default end;return x end end
local function call(mod,fn,...) local m=K[mod];if m and m[fn] then return m[fn](...) end end
local function tm() return K.TacticalMap end

-- section, label, hint + keywords (searchable), kind, get/set or run.
function S.Rows()
 local rows={}
 local function add(r) rows[#rows+1]=r end
 -- Interface
 add{page='settings',section='Interface',label='KWC 3.0 interface',hint='Use the new War Room. Turn off to return to the 2.0 window.',kind='toggle',
  get=function() return V.Shell.Enabled() end,set=function(x) V.Shell.SetEnabled(x) end,keys='new ui version 3 2.0 classic'}
 add{page='settings',section='Interface',label='Look: neutral for every guild',hint='Neutral skin. Trogdor art is optional and automatic only for Keepers of Trogdor.',kind='toggle',
  get=function() return v().ui3Skin=='neutral' end,set=function(x) v().ui3Skin=x and 'neutral' or nil;Sh.ApplyBrand() end,keys='skin theme trogdor appearance'}
 add{page='settings',section='Interface',label='Minimap button',kind='toggle',keys='icon launcher',
  get=function() return K.Minimap and K.Minimap.IsVisible() end,set=function(x) call('Minimap','SetVisible',x) end}
 add{page='settings',section='Interface',label='Seasonal decorations',hint='Festive art during guild seasons.',kind='toggle',keys='winter veil holiday',
  get=function() return K.WinterVeil and K.WinterVeil.Enabled() end,set=function(x) call('WinterVeil','SetEnabled',x) end}
 add{page='settings',section='Interface',label='Window scale',kind='step',keys='size zoom',step=0.05,
  get=function() return K.UI.GetScale() end,set=function(x) K.UI.SetScale(x) end,fmt=function(x) return math.floor(x*100+0.5)..'%' end}
 -- Guild sync
 add{page='settings',section='Guild sync',label='Automatic guild sync',hint='Catches up boards, honor and records on login and periodically.',kind='toggle',keys='sync network',
  get=function() return K.Sync and K.Sync.AutoSyncEnabled() end,set=function(x) call('Sync','SetAutoSync',x) end}
 add{page='settings',section='Guild sync',label='Auto Scout (zone enemy counts)',kind='toggle',keys='scout enemies',
  get=function() return K.AutoScout and K.AutoScout.Status() end,set=function(x) call('AutoScout','SetEnabled',x) end}
 add{page='settings',section='Guild sync',label='Sync now',hint='Ask guildmates for the latest boards.',kind='action',keys='refresh request',run=function() if K.Sync then K.Sync.RequestAll(false) end end}
 add{page='settings',section='Guild sync',label='Refresh honor',hint='Ask guildmates for lifetime honor.',kind='action',keys='hk leaderboard',run=function() if K.PvP then K.PvP.RequestGuildHonor(false) end end}
 -- Sharing
 add{page='settings',section='Sharing',label='Share Guild Records and death counts',hint='Your game Statistics, guild only. Off withdraws your values.',kind='toggle',keys='privacy records statistics',
  get=function() return K.GuildRecords and K.GuildRecords.Sharing() end,set=function(x) call('GuildRecords','SetSharing',x) end}
 -- Tactical Map
 local function tmo(key,label,hint)
  add{page='settings',section='Tactical Map',label=label,hint=hint,kind='toggle',keys='map location minimap',
   get=function() return tm() and tm().Settings()[key] end,set=function(x) if tm() and not tm().Set(key,x) then K.Say('Tactical Map: waiting for your guild roster.') end end}
 end
 tmo('share','Share my location with my guild','Current guild only, open world only, never saved.')
 tmo('world','Show guildmates on the world map');tmo('mini','Show guildmates on the minimap')
 tmo('names','Show names on the world map');tmo('classColor','Colour markers by class')
 tmo('deaths','Show where I died (last 7 days)')
 -- Alerts (shown on the Alerts page; also searchable here)
 local function alert(label,hint,get,set,keys) add{page='alerts',section='Alerts',label=label,hint=hint,kind='toggle',get=get,set=set,keys='popup alert '..(keys or '')} end
 alert('Guildmate slain popup','When a guildmate dies to an enemy player in the open world.',flag('worldPvPDeathAlerts',true),function(x) call('WorldPvPDeaths','SetEnabled',x) end,'death')
 alert('Guildmate slain sound',nil,flag('worldPvPDeathSound',true),function(x) call('WorldPvPDeaths','SetSound',x) end,'death audio')
 alert('Report my own deaths to the guild',nil,flag('worldPvPDeathBroadcast',true),function(x) v().worldPvPDeathBroadcast=x and true or false end,'death privacy')
 alert('Enemy slain popup','When a guildmate earns an honorable kill in the open world.',flag('pvpKillAlerts',true),function(x) call('WorldPvPKills','SetEnabled',x) end,'kill')
 alert('Enemy slain sound',nil,flag('pvpKillSound',true),function(x) call('WorldPvPKills','SetSound',x) end,'kill audio')
 alert('Share my kills with the guild',nil,flag('pvpKillBroadcast',true),function(x) call('WorldPvPKills','SetBroadcast',x) end,'kill privacy')
 alert('Bounty target spotted popup','When an active bounty or watched enemy appears on screen.',flag('bountyAlerts',true),function(x) call('BountyAlerts','SetEnabled',x) end,'bounty watch')
 alert('New call to arms popup',nil,flag('ctaPopup',true),function(x) v().ctaPopup=x and true or false end,'cta')
 add{page='alerts',section='Alerts',label='Preview: guildmate slain',kind='action',keys='test demo',run=function() call('WorldPvPDeaths','Demo') end}
 add{page='alerts',section='Alerts',label='Preview: enemy slain',kind='action',keys='test demo',run=function() call('WorldPvPKills','Demo') end}
 add{page='alerts',section='Alerts',label='Preview: bounty spotted',kind='action',keys='test demo',run=function() call('BountyAlerts','Demo') end}
 add{page='alerts',section='Alerts',label='Unlock alert frames to move them',hint='Drag each alert where you want it.',kind='action',keys='position drag',run=function() if K.Tutorial then K.Tutorial.Unlock() end end}
 add{page='alerts',section='Alerts',label='Lock alert frames',kind='action',keys='position drag',run=function() if K.Tutorial then K.Tutorial.Lock() end end}
 -- Legacy-only tools
 add{page='settings',section='More',label='Tutorial',hint='Replay the guided tour.',kind='action',keys='help guide',run=function() if K.Tutorial then K.Tutorial.Start() end end}
 -- Diagnostics, character identity and the addon checker (read-only views of the same engine data the 2.0 page showed).
 local function info(section,label,hint,keys) add{page='settings',section=section,label=label,hint=hint,kind='info',keys=(keys or '')..' diagnostics identity addon version'} end
 local okD,err=pcall(function()
  info('Diagnostics','Version '..tostring(K.version)..'  -  protocols '..tostring(K.protocolFamily)..'  -  Interface 16001',nil)
  local state,guild,actor,reason=K.GuildReadiness()
  info('Diagnostics','Guild identity: '..tostring(state)..(actor and ('  -  verified as '..actor) or ''),reason and ('Reason: '..tostring(reason)) or nil)
  if K.InstanceStatusLine then info('Diagnostics',tostring(K.InstanceStatusLine()),nil,'build') end
  if K.Sync and K.Sync.RecoveryStatus then info('Diagnostics','Recovery: '..tostring(K.Sync.RecoveryStatus()),nil) end
  local q,sent,failed,dropped,lock=K.Net.Status()
  info('Diagnostics',('Network: %d queued, %d sent, %d errors, %d dropped, %d lockdown pauses'):format(q or 0,sent or 0,failed or 0,dropped or 0,lock or 0),nil)
  local d=K.Sync.BoardDiagnostics()
  info('Diagnostics',('CTA sync: sent %d, received %d, applied %d, rejected %d'):format(d.CTA.sent,d.CTA.received,d.CTA.applied,d.CTA.rejected),nil)
  info('Diagnostics',('Bounty sync: sent %d, received %d, applied %d, rejected %d'):format(d.Bounty.sent,d.Bounty.received,d.Bounty.applied,d.Bounty.rejected),nil)
  local px=K.PvP.Diagnostics()
  info('Diagnostics',('PvP sync: sent %d, received %d, rejected %d, pending %d'):format(px.sent or 0,px.received or 0,px.rejected or 0,px.pending or 0),'Chat commands with more detail: /kt guilddebug, /kt syncdiag, /kt pvpdiag')
 end)
 if not okD then info('Diagnostics','Diagnostics are unavailable right now.',tostring(err):sub(1,120)) end
 pcall(function()
  local ist=K.Identity.Status()
  info('Identity',('Characters known by GUID in this guild: %d'):format(ist.known),('Verified renames this session: %d. Pending self-claims awaiting an officer: %d.'):format(ist.renames,ist.claims))
  for i,e in ipairs(K.Identity.Log()) do
   if i>4 then break end
   info('Identity',tostring(e.from)..' is now '..tostring(e.to),'Evidence: '..tostring(e.evidence)..'; moved: '..((e.moved and e.moved~='') and e.moved or 'nothing'))
  end
 end)
 add{page='settings',section='Addon checker',label='Check online guildmates',hint='Asks online guildmates which KWC version they run.',kind='action',keys='addon version checker',
  run=function() if K.AddonChecker then K.AddonChecker.Request() end end}
 pcall(function()
  info('Addon checker',tostring((K.AddonChecker.Status())),nil)
  local entries=K.AddonChecker.Entries()
  for i,e in ipairs(entries) do
   if i>12 then break end
   info('Addon checker',tostring(e.name)..'  -  '..tostring(e.version),tostring(e.version)==tostring(K.version) and 'Same version as you' or 'Different version from yours')
  end
  if #entries==0 then info('Addon checker','No replies yet.',nil) end
 end)
 -- Per-alert timing, size, opacity and placement (same Toast channel API the 2.0 page used).
 local function clamp(x,lo,hi) x=tonumber(x) or lo;if x<lo then return lo end;if x>hi then return hi end;return x end
 if K.Toast and K.Toast.order then
  for _,ch in ipairs(K.Toast.order) do
   local name=tostring(ch.label or ch.key)
   local dkey=ch.durationKey or (ch.key..'Duration')
   add{page='alerts',section=name,label=name..': seconds on screen',kind='step',keys='duration time '..tostring(ch.key),step=1,
    get=function() return tonumber(v()[dkey]) or ch.defaultDuration or 8 end,set=function(x) v()[dkey]=math.floor(clamp(x,3,30)) end,fmt=function(x) return math.floor(x)..'s' end}
   add{page='alerts',section=name,label=name..': size',kind='step',keys='scale size '..tostring(ch.key),step=0.1,
    get=function() return ch:Scale() end,set=function(x) ch:SetScale(clamp(x,0.5,2)) end,fmt=function(x) return math.floor(x*100+0.5)..'%' end}
   add{page='alerts',section=name,label=name..': opacity',kind='step',keys='opacity transparency '..tostring(ch.key),step=0.05,
    get=function() return ch:Opacity() end,set=function(x) ch:SetOpacity(clamp(x,0.25,1)) end,fmt=function(x) return math.floor(x*100+0.5)..'%' end}
   add{page='alerts',section=name,label=name..': move on screen',hint='Unlocks this alert so you can drag it.',kind='toggle',keys='position drag unlock '..tostring(ch.key),
    get=function() return ch:Unlocked() end,set=function(x) ch:SetUnlocked(x) end}
   add{page='alerts',section=name,label=name..': reset layout',kind='action',keys='position reset '..tostring(ch.key),run=function() ch:Reset() end}
   if ch.demo then add{page='alerts',section=name,label=name..': preview',kind='action',keys='test demo '..tostring(ch.key),run=function() ch.demo() end} end
  end
 end
 if K.QOL and K.QOL.Enabled then
  add{page='alerts',section='Sounds',label='All alert sounds',kind='toggle',keys='sound audio mute',
   get=function() return K.QOL.Enabled('alertSound') end,set=function(x) v().alertSound=x end}
 end
 return rows
end

function S.Filter(rows,page,query)
 local out={}
 local q=query and query~='' and tostring(query):lower() or nil
 for _,r in ipairs(rows) do
  local hay=(r.label..' '..(r.hint or '')..' '..(r.keys or '')..' '..r.section):lower()
  if q then
   -- searching spans both pages; browsing shows only this page's rows
   if hay:find(q,1,true) then out[#out+1]=r end
  elseif r.page==page then out[#out+1]=r end
 end
 return out
end

local PER=9
local function makePage(key)
 local P={key=key,query='',offset=0}
 function P.Build(self,host)
  self.search=Pg.input(host,260,40);self.search:SetPoint('TOPLEFT',host,'TOPLEFT',0,-1)
  self.hintText=W.text(host,D.type.small,'faint','narrow');self.hintText:SetPoint('LEFT',self.search,'RIGHT',10,0)
  self.hintText:SetText('SEARCH SETTINGS')
  self.search:SetScript('OnTextChanged',function(e) self.query=e:GetText() or '';self.offset=0;Sh.Update() end)
  self.rows={}
  for i=1,PER do
   local r=CreateFrame('Frame',nil,host);r:SetSize(700,42);r:SetPoint('TOPLEFT',host,'TOPLEFT',0,-44-(i-1)*44)
   r.bg=W.fill(r,'row','BACKGROUND');r.bg:SetAllPoints(r)
   r.section=W.text(r,D.type.kicker,'faint','narrow');r.section:SetPoint('LEFT',r,'LEFT',10,0);r.section:SetWidth(90);r.section:SetJustifyH('LEFT')
   r.label=W.text(r,D.type.body,'text','body');r.label:SetPoint('TOPLEFT',r,'TOPLEFT',110,-6);r.label:SetWidth(400);r.label:SetJustifyH('LEFT')
   r.hint=W.text(r,D.type.small,'muted','body');r.hint:SetPoint('TOPLEFT',r.label,'BOTTOMLEFT',0,-2);r.hint:SetWidth(400);r.hint:SetJustifyH('LEFT')
   r.btn=Pg.button(r,'',90,nil,function() self:Activate(r) end);r.btn:SetPoint('RIGHT',r,'RIGHT',-10,0)
   r.minus=Pg.button(r,'-',28,nil,function() self:Step(r,-1) end);r.minus:SetPoint('RIGHT',r,'RIGHT',-10,0)
   r.value=W.text(r,D.type.body,'gold','body');r.value:SetPoint('RIGHT',r.minus,'LEFT',-8,0)
   r.plus=Pg.button(r,'+',28,nil,function() self:Step(r,1) end);r.plus:SetPoint('RIGHT',r.value,'LEFT',-44,0)
   self.rows[i]=r
  end
  self.pager=Pg.pager(host,function(d)
   local o=self.offset+d*PER;if o<0 or o>=#self.list then return end;self.offset=o;Sh.Update()
  end)
  self.pager:SetPoint('TOPLEFT',host,'TOPLEFT',540,-44-PER*44-4)
  self.empty=W.text(host,D.type.body,'muted','body');self.empty:SetPoint('TOPLEFT',host,'TOPLEFT',12,-60)
 end
 function P.Activate(self,r)
  local s=r.setting;if not s then return end
  if s.kind=='toggle' then
   local ok=pcall(s.set,not (s.get() and true or false))
   if not ok then K.Say('That setting is unavailable right now.') end
  elseif s.kind=='action' then pcall(s.run) end
  Sh.Update()
 end
 function P.Step(self,r,dir)
  local s=r.setting;if not (s and s.kind=='step') then return end
  pcall(s.set,(tonumber(s.get()) or 1)+dir*s.step);Sh.Update()
 end
 function P.Update(self)
  if not self.rows then return end
  self.all=S.Rows()
  self.list=S.Filter(self.all,key,self.query)
  for i,r in ipairs(self.rows) do
   local s=self.list[self.offset+i]
   r.setting=s
   if not s then r:Hide() else
    r:Show();r.section:SetText(s.section:upper());r.label:SetText(s.label);r.hint:SetText(s.hint or '')
    r.btn:Hide();r.minus:Hide();r.plus:Hide();r.value:SetText('')
    if s.kind=='toggle' then
     local on=false;local ok,res=pcall(s.get);on=ok and res and true or false
     r.btn:SetLabel(on and 'ON' or 'OFF');r.btn:Show();r.on=on
    elseif s.kind=='action' then r.btn:SetLabel('Run');r.btn:Show()
    elseif s.kind=='info' then r.btn:Hide()
    elseif s.kind=='step' then
     local ok,res=pcall(s.get);r.value:SetText(ok and s.fmt(res or 1) or '—');r.minus:Show();r.plus:Show()
    end
   end
  end
  self.pager:SetRange(#self.list>0 and self.offset+1 or 0,math.min(#self.list,self.offset+PER),#self.list)
  self.empty:SetText(#self.list==0 and 'No settings match that search.' or '')
  self.state={total=#self.list,searching=self.query~=''}
 end
 return P
end
Pg.Settings=Sh.Register(makePage('settings'))
Pg.Alerts=Sh.Register(makePage('alerts'))
