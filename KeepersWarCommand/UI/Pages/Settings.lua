-- War Room page: Settings & diagnostics.
local K=KWC
local Kit,S,P,W=K.Kit,K.WarRoomSkin,K.WarRoomPages,K.WarRoom2
local OWNER=S.OWNER

local page={id='settings',title='Settings',subtitle='Appearance, sync, sharing, diagnostics and credits.',group='system'}
local function v() return KWCDB and KWCDB.settings or {} end

function page.Build(self,host)
 local scroll,c=Kit.Scroll(host)
 self.content=c
 -- Appearance
 local help=S.Card(c,'Help & Tutorial');help.fullWidth=true
 help.launch=S.Button(help.body,'Launch Tutorial','primary',function() K.Tutorial.Start() end,160,28)
 help.art=S.ThemedTexture(help.body,'heroTutorial',64,'ARTWORK');help.art:SetPoint('TOPLEFT',help.body,'TOPLEFT',0,0)
 help.panorama=help.body:CreateTexture(nil,'BACKGROUND',nil,2);help.panorama:SetAllPoints(help.body)
 help.panorama:SetTexture(Kit.MEDIA..'Modernization\\31_WinterPanoramas\\TutorialWelcome')
 help.shade=help.body:CreateTexture(nil,'BACKGROUND',nil,3);help.shade:SetAllPoints(help.body);help.shade:SetColorTexture(0.05,0.04,0.05,0.6)
 help.intro=S.Para(help.body,400,'muted',13)
 help.intro:SetText('A short walkthrough of the War Room: calls to arms, bounties and sharing.')
 function help:LayoutBody(st)
  local indent=st.width>=300 and 80 or 0
  self.art:SetAlpha(indent>0 and 1 or 0)
  local textWidth=math.max(1,st.width-indent)
  self.intro:ClearAllPoints();self.intro:SetPoint('TOPLEFT',self.body,'TOPLEFT',indent,-(st.y+2));self.intro:SetWidth(textWidth)
  local height=math.max(14,self.intro:GetStringHeight() or 14)
  self.launch:ClearAllPoints();self.launch:SetPoint('TOPLEFT',self.body,'TOPLEFT',indent,-(st.y+height+12));self.launch:Show()
  st.y=st.y+math.max(indent>0 and 68 or 0,height+12+self.launch:GetHeight())+4
  local season=K.WinterVeil and K.WinterVeil.Winter() or false
  self.panorama:SetShown(season);self.shade:SetShown(season)
  if season then K.WinterVeil.Cover(self.panorama,st.width,st.y,4,0.55) end
 end
 local a=S.Card(c,'Window and minimap')
 a.scaleLabel=S.Text(a.body,'kicker','muted');a.scaleLabel:SetPoint('TOPLEFT',0,-60);a.scaleLabel:SetText('WINDOW SCALE')
 a.scale=S.Text(a.body,'body','text');a.scale:SetPoint('TOPLEFT',0,-82)
 a.minus=S.Button(a.body,'-','secondary',function() K.UI.SetScale(K.UI.GetScale()-0.05);self:Update() end,34,26);a.minus:SetPoint('TOPLEFT',60,-76)
 a.plus=S.Button(a.body,'+','secondary',function() K.UI.SetScale(K.UI.GetScale()+0.05);self:Update() end,34,26);a.plus:SetPoint('LEFT',a.minus,'RIGHT',6,0)
 a.minimap=S.Switch(a.body,'Minimap button',function() return K.Minimap.IsVisible() end,function(x) K.Minimap.SetVisible(x) end,260)
 a.minimap:SetPoint('TOPLEFT',0,-116)
 a.winter=S.Switch(a.body,'Seasonal decorations',function() return K.WinterVeil.Enabled() end,function(x) K.WinterVeil.SetEnabled(x) end,260,'Festive War Room art during guild seasons. Winter Veil runs November 26 to December 31.')
 a.winter:SetPoint('TOPLEFT',0,-146)
 -- Sync
 local s=S.Card(c,'Guild sync')
 s.auto=S.Switch(s.body,'Automatic guild sync',function() return K.Sync.AutoSyncEnabled() end,function(x) K.Sync.SetAutoSync(x) end,300,'Catches up operations, deletions and honor on login, periodically and when you open the War Room.')
 s.auto:SetPoint('TOPLEFT')
 s.scout=S.Switch(s.body,'Auto Scout (zone enemy counts)',function() return K.AutoScout.Status() end,function(x) K.AutoScout.SetEnabled(x) end,300)
 s.scout:SetPoint('TOPLEFT',0,-30)
 s.now=S.Button(s.body,'Sync now','primary',function() K.Sync.RequestAll(false);self:Update() end,110,28);s.now:SetPoint('TOPLEFT',0,-66)
 s.honor=S.Button(s.body,'Refresh honor','secondary',function() K.PvP.RequestGuildHonor(false) end,130,28);s.honor:SetPoint('LEFT',s.now,'RIGHT',8,0)
 s.info=S.Para(s.body,380,'faint',12);s.info:SetPoint('TOPLEFT',0,-104)
 -- Sharing
 local sh=S.Card(c,'Sharing')
 sh.records=S.Switch(sh.body,'Share Guild Records and death counts',function() return K.GuildRecords.Sharing() end,function(x) K.GuildRecords.SetSharing(x) end,360,'Shares your game Statistics boards plus lifetime and open-world death counts with guildmates.')
 sh.records:SetPoint('TOPLEFT')
 sh.note=S.Para(sh.body,380,'faint',12);sh.note:SetPoint('TOPLEFT',0,-64)
 sh.note:SetText('Shared data travels only on the guild addon channel and is scoped to this guild. Turning sharing off withdraws your values from guildmates\' boards.')
 -- Streamer Mode: local display concealment only (default off). Records, search, permissions and sync are untouched.
 local pv=S.Card(c,'Streamer Mode')
 pv.toggle=S.Switch(pv.body,'Streamer Mode: hide player names and locations',function() return K.Privacy and K.Privacy.Enabled() end,function(x)
  local ok,why=K.Privacy.SetEnabled(x)
  if not ok then K.Say('Streamer Mode could not be changed: '..tostring(why)) end
  -- Anything already on screen was rendered under the old setting: clear it, then redraw once.
  if K.Toast then for _,ch in ipairs(K.Toast.order) do if ch.frame and ch.frame:IsShown() then ch.frame:Hide() end end end
  if GameTooltip and GameTooltip.Hide then GameTooltip:Hide() end
  if K.UI and K.UI.Refresh then K.UI.Refresh() end
  page:Update()
 end,360,'Off by default. Shows "Player 1", "Player 2" and "Location hidden" in this window, alerts and tooltips on this computer only.')
 pv.toggle:SetPoint('TOPLEFT')
 pv.note=S.Para(pv.body,380,'faint',12);pv.note:SetPoint('TOPLEFT',0,-64)
 pv.note:SetText('Display only. Saved records, search, guild permissions and what you share with the guild do not change. Your guild identity and Tactical Map sharing are separate settings. Typed entry fields and officer announcements are not rewritten.')
 -- Tactical Map: what you share, what you see and how markers look.
 local T=K.TacticalMap
 local m=S.Card(c,'Tactical Map');m.switches={}
 local function heading(text) local h=S.Text(m.body,'kicker','accentText');S.Kick(h,text);h.keepWidth=true;return h end
 local function option(key,label,tip)
  local control=S.Switch(m.body,label,function() return T.Settings()[key] end,function(x)
   if not T.Set(key,x) then K.Say('Tactical Map: waiting for your guild roster.') end
   page:Update()
  end,320,tip)
  m.switches[#m.switches+1]=control;return control
 end
 m.status=S.Para(m.body,380,'text',13);m.detail=S.Para(m.body,380,'muted',12)
 m.shareHead=heading('Your location')
 option('share','Share my location with my guild','Seen by guildmates using War Command or a supported guild map add-on. Your current guild only, open world only, never saved.')
 m.showHead=heading('On your maps')
 option('world','Show guildmates on the world map')
 option('mini','Show guildmates on the minimap')
 option('names','Show names on the world map')
 option('classColor','Colour markers by class')
 option('deaths','Show where I died (last 7 days)','Your own recorded deaths on the world map. These are past events, not enemy positions.')
 m.lookHead=heading('Marker appearance')
 local function stepper(key,label,step)
  local row=CreateFrame('Frame',nil,m.body);row:SetHeight(28)
  row.label=S.Text(row,'body','text');row.label:SetPoint('LEFT',0,0);row.label:SetText(label)
  row.value=S.Text(row,'body','accentText');row.value:SetPoint('LEFT',170,0)
  row.minus=S.Button(row,'-','secondary',function() T.Set(key,T.Settings()[key]-step);page:Update() end,34,26);row.minus:SetPoint('LEFT',226,0)
  row.plus=S.Button(row,'+','secondary',function() T.Set(key,T.Settings()[key]+step);page:Update() end,34,26);row.plus:SetPoint('LEFT',row.minus,'RIGHT',6,0)
  function row:Update() self.value:SetText(math.floor(T.Settings()[key]*100+0.5)..'%') end
  return row
 end
 m.size=stepper('size','World map size',0.1);m.miniSize=stepper('miniSize','Minimap size',0.1);m.opacity=stepper('opacity','Opacity',0.1)
 m.note=S.Para(m.body,380,'faint',12)
 m.note:SetText('Guildmates using a supported guild map add-on appear automatically, and can see you while you share.')
 function m:LayoutBody(st)
  st:Place(self.status,nil,4);st:Place(self.detail,nil,14)
  st:Place(self.shareHead,16,4);st:Place(self.switches[1],nil,12)
  st:Place(self.showHead,16,4)
  for i=2,#self.switches do st:Place(self.switches[i],nil,3) end
  st:Space(10);st:Place(self.lookHead,16,6)
  st:Place(self.size,28,4);st:Place(self.miniSize,28,4);st:Place(self.opacity,28,12)
  st:Place(self.note,nil,0)
 end
 function m:Update()
  for _,control in ipairs(self.switches) do control:Update() end
  self.size:Update();self.miniSize:Update();self.opacity:Update()
  local info=T.Status()
  self.status:SetText(info.state)
  self.detail:SetText(info.peers..' guildmate'..(info.peers==1 and '' or 's')..' on the map'..
   (info.lastSent and ('   |cff8a8178Your position sent '..info.lastSent..'s ago|r') or ''))
 end
 -- Diagnostics
 local d=S.Card(c,'Diagnostics')
 d.text=S.Para(d.body,780,'text',12);d.text:SetPoint('TOPLEFT')
 -- Identity
 local id=S.Card(c,'Character identity')
 id.text=S.Para(id.body,780,'text',12);id.text:SetPoint('TOPLEFT')
 -- Addon checker
 local ac=S.Card(c,'Addon checker')
 ac.req=S.Button(ac.body,'Check online guildmates','primary',function() K.AddonChecker.Request();self:Update() end,200,28);ac.req:SetPoint('TOPLEFT')
 ac.table=P.CheckerTable(ac.body)
 -- Integrations & credits
 local cr=S.Card(c,'Integrations and credits')
 cr.text=S.Para(cr.body,780,'muted',12);cr.text:SetPoint('TOPLEFT')
 self.cards={help,a,s,sh,pv,m,cr,d,id,ac};self.a,self.s,self.sh,self.pv,self.d,self.idc,self.ac,self.cr,self.map=a,s,sh,pv,d,id,ac,cr,m
 d.fullWidth,id.fullWidth,ac.fullWidth=true,true,true
 function a:LayoutBody(st)
  st:Place(self.scaleLabel,nil,6)
  self.scale.keepWidth=true;self.scale:SetWidth(52);self.scale:SetHeight(26)
  st:Actions({self.scale,self.minus,self.plus})
  st:Place(self.minimap,nil,4);st:Place(self.winter,nil,8)
 end
 function s:LayoutBody(st)
  st:Place(self.auto,nil,4);st:Place(self.scout,nil,8)
  st:Actions({self.now,self.honor})
  st:Place(self.info,nil,0)
 end
 function sh:LayoutBody(st)
  st:Place(self.records,nil,4);st:Place(self.note,nil,0)
 end
 function pv:LayoutBody(st)
  st:Place(self.toggle,nil,4);st:Place(self.note,nil,0)
 end
 local function layoutText(card,st) st:Place(card.text,nil,0) end
 d.LayoutBody,id.LayoutBody,cr.LayoutBody=layoutText,layoutText,layoutText
 function ac:LayoutBody(st)
  self.req.keepWidth=true;st:Place(self.req,28,10)
  st:Place(self.table,nil,0)
 end
 local nav=P.CardNavigation(host,scroll,{{'Tutorial',help},{'Window',a},{'Guild sync',s},{'Sharing',sh},{'Streamer',pv},{'Tactical Map',m,110},{'Diagnostics',d},{'Identity',id},{'Addon checker',ac,118}})
 -- Search: type to show only the matching sections (title or what it controls); the jump buttons follow.
 self.keywords={[help]='help tutorial walkthrough guide launch',[a]='window minimap scale size seasonal decorations snow winter appearance',
  [s]='guild sync automatic auto scout honor refresh catch up',[sh]='sharing share records death counts privacy withdraw',[pv]='streamer mode privacy hide names locations stream broadcast conceal',
  [m]='tactical map markers share position opacity size consent',[cr]='integrations credits overlord war effort companion',
  [d]='diagnostics version protocol network sync recovery debug',[id]='character identity rename guid alias',[ac]='addon checker version guildmates online'}
 self.nav=nav
 local bar=P.Toolbar(host,{search=function(t) self.query=(t or ''):lower();self:Layout() end,searchHint='Search settings',searchWidth=280})
 bar:Layout(host:GetWidth()>0 and host:GetWidth() or 660)
 nav:ClearAllPoints();nav:SetPoint('TOPLEFT',host,'TOPLEFT',0,-38);nav:SetPoint('TOPRIGHT',host,'TOPRIGHT',0,-38)
 self.noMatch=S.Text(host,'body','muted');self.noMatch:SetPoint('TOPLEFT',nav,'BOTTOMLEFT',4,-14);self.noMatch:Hide()
 self.bar=bar
 host:SetScript('OnSizeChanged',function() self:Layout() end)
 self:Layout()
end
function page.Layout(self)
 local c=self.content;if not c then return end
 local w=c:GetWidth()
 local q=self.query or ''
 local visible={}
 for _,card in ipairs(self.cards) do
  local hay=((card.title and card.title:GetText() or '')..' '..(self.keywords and self.keywords[card] or '')):lower()
  local show=q=='' or hay:find(q,1,true)~=nil
  card:SetShown(show)
  if show then visible[#visible+1]=card end
 end
 P.CardGrid(c,w>0 and w or 664,visible,300)
 if self.nav then
  for _,btn in ipairs(self.nav.buttons or {}) do
   local dest=btn.destination
   local keep=false;for _,card in ipairs(visible) do if card==dest then keep=true end end
   btn:SetShown(keep)
  end
  self.nav:Reflow()
 end
 if self.noMatch then self.noMatch:SetShown(#visible==0);if #visible==0 then self.noMatch:SetText('No settings match "'..q..'". Clear the search to see every section.') end end
end
function page.OnShow(self,arg) end
function page.Update(self)
 if not self.content then return end
 self.a.minimap:Update();self.a.winter:Update();self.map:Update()
 self.a.scale:SetText(math.floor(K.UI.GetScale()*100+0.5)..'%')
 self.s.auto:Update();self.s.scout:Update();self.sh.records:Update();self.pv.toggle:Update()
 local h=K.Sync.Health()
 local q,sent,failed,dropped,lock=K.Net.Status()
 self.s.info:SetText(('Board sync: %d requests, %d received, %d applied, %d rejected. Network: %d queued, %d sent, %d errors, %d dropped, %d lockdown pauses.'):format(h.requests or 0,h.received or 0,h.applied or 0,h.rejected or 0,q or 0,sent or 0,failed or 0,dropped or 0,lock or 0))
 local state,guild,actor,reason=K.GuildReadiness()
 local lines={
  'Version '..tostring(K.version)..'  -  protocols '..tostring(K.protocolFamily)..'  -  Interface 16001',
  'Guild identity: '..tostring(state)..(actor and ('  -  verified as '..actor) or '')..(reason and ('  ('..reason..')') or ''),
  K.InstanceStatusLine(),
  'Recovery: '..K.Sync.RecoveryStatus(),
 }
 local d=K.Sync.BoardDiagnostics()
 lines[#lines+1]=('CTA sync: sent %d, received %d, applied %d, rejected %d   |   Bounty sync: sent %d, received %d, applied %d, rejected %d'):format(d.CTA.sent,d.CTA.received,d.CTA.applied,d.CTA.rejected,d.Bounty.sent,d.Bounty.received,d.Bounty.applied,d.Bounty.rejected)
 local px=K.PvP.Diagnostics()
 lines[#lines+1]=('PvP sync: sent %d, received %d, rejected %d, pending %d'):format(px.sent or 0,px.received or 0,px.rejected or 0,px.pending or 0)
 lines[#lines+1]=S.Code('faint')..'Chat commands with more detail: /kt guilddebug, /kt syncdiag, /kt pvpdiag, /kt deathledger, /kt net|r'
 self.d.text:SetText(table.concat(lines,'\n'))
 local ist=K.Identity.Status()
 local log=K.Identity.Log()
 local il={('Characters known by GUID in this guild: %d. Verified renames this session: %d. Pending self-claims awaiting an officer: %d.'):format(ist.known,ist.renames,ist.claims)}
 for i,e in ipairs(log) do
  if i>4 then break end
  il[#il+1]=S.Code('muted')..tostring(e.from)..' is now '..tostring(e.to)..'|r  '..S.Code('faint')..'('..tostring(e.evidence)..', '..Kit.Age(e.at)..' ago; moved: '..(e.moved~='' and e.moved or 'nothing')..')|r'
 end
 if #log==0 then il[#il+1]=S.Code('faint')..'No renames recorded. When a guildmate changes their name, their history follows them automatically once their GUID is verified on the guild roster.|r' end
 self.idc.text:SetText(table.concat(il,'\n'))
 self.ac.table:Update()
 local ov=K.Companions.Overlord() and 'Overlord Forever: loaded (read-only objective snapshot)' or 'Overlord Forever: not installed'
 self.cr.text:SetText(ov..'\nWar Effort: '..K.Companions.WarEffortStatus())
 self:Layout()
end
W.Register(page)
