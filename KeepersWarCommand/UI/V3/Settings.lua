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
 add{page='settings',section='Sharing',label='Share my professions (Guild Services)',kind='toggle',keys='privacy crafting',
  get=function() return K.GuildServices and K.GuildServices.IsSharing() end,set=function(x) call('GuildServices','SetSharing',x) end}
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
 alert('Bounty target spotted popup','When an active bounty or watched enemy appears on screen.',function() return K.BountyAlerts and K.BountyAlerts.Status() end,function(x) call('BountyAlerts','SetEnabled',x) end,'bounty watch')
 alert('New call to arms popup',nil,flag('ctaPopup',true),function(x) v().ctaPopup=x and true or false end,'cta')
 add{page='alerts',section='Alerts',label='Preview: guildmate slain',kind='action',keys='test demo',run=function() call('WorldPvPDeaths','Demo') end}
 add{page='alerts',section='Alerts',label='Preview: enemy slain',kind='action',keys='test demo',run=function() call('WorldPvPKills','Demo') end}
 add{page='alerts',section='Alerts',label='Preview: bounty spotted',kind='action',keys='test demo',run=function() call('BountyAlerts','Demo') end}
 add{page='alerts',section='Alerts',label='Unlock alert frames to move them',hint='Drag each alert where you want it.',kind='action',keys='position drag',run=function() if K.Tutorial then K.Tutorial.Unlock() end end}
 add{page='alerts',section='Alerts',label='Lock alert frames',kind='action',keys='position drag',run=function() if K.Tutorial then K.Tutorial.Lock() end end}
 -- Legacy-only tools
 add{page='settings',section='More',label='Tutorial',hint='Replay the guided tour.',kind='action',keys='help guide',run=function() if K.Tutorial then K.Tutorial.Start() end end}
 add{page='settings',section='More',label='Diagnostics, identity and addon checker',hint='Opens the 2.0 settings page.',kind='action',keys='debug version rename addon',
  run=function() Sh.Frame():Hide();if Sh.legacyShow then Sh.legacyShow('settings') end end}
 add{page='alerts',section='More',label='Alert positions, timing and sounds',hint='Opens the 2.0 alerts page.',kind='action',keys='duration scale sound',
  run=function() Sh.Frame():Hide();if Sh.legacyShow then Sh.legacyShow('alerts') end end}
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
