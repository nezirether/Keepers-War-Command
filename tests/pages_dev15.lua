-- Dev.15: World PvP dossier alignment, Guild Records detail and empty state,
-- Dashboard header actions at narrow and wide sizes. Uses live engine data only.
local H=dofile('tests/harness/wow.lua')
local w=H.World()
w:AddMember({name='Grom Warcry',rank=1,guid='Player-1-0000000B'})
w:AddMember({name='Ash Ember',rank=3,guid='Player-1-0000000A'})
local c=w:Client('Grom Warcry');w:LoadAddon(c,'KeepersWarCommand');c.env.UIParent:SetSize(1920,1080);w:Login(c);w:Advance(8)
local K=c.env.KWC;local W,P=K.WarRoom2,K.WarRoomPages
local function texts()
 local out={}
 local function visible(o) while o do if not o:IsShown() then return false end;o=o.parent end;return true end
 for _,o in ipairs(c.allWidgets) do if o.kind=='FontString' and visible(o) then out[o:GetText() or '']=(out[o:GetText() or ''] or 0)+1 end end
 return out
end
local function click(label)
 for _,o in ipairs(c.allWidgets) do
  if o.kind=='Button' and o.text and o.text.GetText and o.text:GetText()==label and o.scripts.OnClick then o.scripts.OnClick(o);return true end
 end
end

-- Dashboard
local function dashboard(width)
 W.Show('dashboard');w:Advance(0.5)
 local content=W.pages.dashboard.content
 if not content.gameLike then
  local set=content.SetHeight;content.gameLike=true
  content.SetHeight=function(self,h) if h~=self.height then set(self,h) end end
 end
 content.width=width;W.pages.dashboard:Layout();W.pages.dashboard:Update();w:Advance(0.5)
 return W.pages.dashboard
end
local d=dashboard(640)
H.Check('narrow Dashboard shortens the backup title and button',d.sosNarrow==true and d.sos.text:GetText()=='Need backup' and d.sos:GetWidth()<=104 and texts()['Backup']~=nil,d.sos.text:GetText())
d=dashboard(920)
H.Check('wide Dashboard names Calls to Arms in full',d.sosNarrow==false and d.sos.text:GetText()=='Request Backup' and d.sos:GetWidth()==134,d.sos.text:GetText())
H.Check('kill and death reports are labelled',texts()['K : D reports']==1)

-- Guild Records
W.Show('records');w:Advance(1)
local page=W.pages.records
H.Check('records page builds without errors',#c.errors==0,c.errors[1])
local shown=texts()
H.Check('the selected member has an explained headline',shown['What this record means']~=nil and (shown['Unavailable']~=nil or shown['-']~=nil or shown['Lifetime Deaths']~=nil))
H.Check('unavailable statistics are never shown as zero',K.GuildRecords.DeathBreakdown('Ash Ember').total==nil and shown['Unavailable']~=nil)
-- Search that matches nothing shows the illustrated empty state with its action.
local box=page.bar.search;box:SetText('zzzz-no-one');if box.scripts.OnTextChanged then box.scripts.OnTextChanged(box) end;w:Advance(1)
H.Check('an empty ranking offers the sharing settings',texts()['Open sharing settings']~=nil)
H.Check('the offer opens Settings',click('Open sharing settings') and W.Current().id=='settings')

-- World PvP
K.PersonalPvP.SetWatched('Rival Orc',true)
w:Fire(c,'CHAT_MSG_ADDON','KWC3','2;WORLDKB;Rival Orc;Hillsbrad Foothills','GUILD','Ash Ember');w:Advance(2)
W.Show('pvp');w:Advance(1)
H.Check('Field Intel is the default view; the scout form is on demand',texts()['File scout report']~=nil and texts()['Save scout report']==nil)
click('File scout report');w:Advance(0.3)
H.Check('the scout form opens from its button',texts()['Save scout report']~=nil)
H.Check('Enemies view opens',click('Enemies'));w:Advance(1)
-- Results view first; one click on an enemy opens that dossier directly.
local function clickContains(part)
 for _,o in ipairs(c.allWidgets) do
  if o.kind=='Button' and o.text and o.text.GetText and (o.text:GetText() or ''):find(part,1,true) and o:IsVisible() and o.scripts.OnClick then o.scripts.OnClick(o);return true end
 end
end
H.Check('the results view shows no dossier until an enemy is chosen',texts()['Guild reports']==nil)
H.Check('one click on an enemy opens its dossier',clickContains('Rival Orc'));w:Advance(1)
shown=texts()
H.Check('dossier shows guild counts as aligned rows',shown['Guild reports']==1 and shown['Confirmed deaths']==1 and shown['Last known zone']==1 and shown['Hillsbrad Foothills']~=nil,#c.errors..' '..tostring(c.errors[1]))
H.Check('guild and personal counts stay separate and labelled',(shown['Honorable kills'] or 0)<=2 and (shown['Guild reports'] or 0)==1)
H.Check('a dossier without a contract offers to post one',shown['Post bounty']~=nil)
H.Check('Back to results returns to the results',click('< Back to results'));w:Advance(0.5)
local search
for _,o in ipairs(c.allWidgets) do if o.scripts and o.scripts.OnTextChanged and o.scripts.OnEnterPressed and o:IsVisible() then search=o end end
H.Check('the enemy search box is found',search~=nil)
if search then
 search:SetText('zzzz');search.scripts.OnTextChanged(search,true);w:Advance(0.5)
 H.Check('results follow typing',texts()['Confirmed deaths']==nil and #c.errors==0,c.errors[1])
 search:SetText('rival');search.scripts.OnTextChanged(search,true);w:Advance(0.5)
 H.Check('a partial name finds the enemy again',clickContains('Rival Orc'));w:Advance(0.5)
 H.Check('and its dossier opens',texts()['Confirmed deaths']==1)
end
click('Watchlist');w:Advance(0.5)
H.Check('a watched enemy with reports links to its dossier',texts()['Open dossier']~=nil)
H.Check('Open dossier returns to that enemy',click('Open dossier') and (w:Advance(0.5) or true) and texts()['Confirmed deaths']==1)
click('Field Intel');w:Advance(1)
H.Check('dossier rows hide outside the Enemies view',texts()['Confirmed deaths']==nil)

-- Sizes
for _,case in ipairs({{900,560},{1180,760},{1600,960}}) do
 W.Show('records');W.Frame():SetSize(case[1],case[2]);W.FitWindow();w:Advance(0.5)
 local ok=true
 for _,id in ipairs({'dashboard','pvp','records'}) do W.Show(id);w:Advance(0.5) end
 H.Check(('Dev.15 pages run at %dx%d'):format(case[1],case[2]),#c.errors==0,table.concat(c.errors,'|'))
end
local pane=c.env.CreateFrame('Frame',nil,c.env.UIParent);local detail=c.env.CreateFrame('Frame',nil,pane)
pane.width=648;local fit=P.FitDetail(pane,detail,0.44,290,380)
H.Check('detail pane keeps the list usable at minimum width',detail:GetWidth()==290 and 648-detail:GetWidth()-18>=300,detail:GetWidth())
fit(pane,1200);H.Check('detail pane is capped on wide windows',detail:GetWidth()==380)
W.Show('pvp');W.Frame():SetSize(900,560);W.FitWindow();w:Advance(0.5)
local wpvp=W.pages.pvp;wpvp.host.width=638
for _,fn in ipairs(wpvp.host.hooks.OnSizeChanged or {}) do fn(wpvp.host,638,456) end
local narrowest;for _,o in ipairs(c.allWidgets) do if o.parent==wpvp.host and o.width and o.width>=300 and o.width<=420 then narrowest=o.width end end
H.Check('World PvP detail stays wide enough for the scout form',narrowest~=nil and narrowest-36>=314,narrowest)
H.Check('no Lua errors',#c.errors==0,table.concat(c.errors,'|'))
os.exit(H.Summary('pages_dev15') and 0 or 1)
