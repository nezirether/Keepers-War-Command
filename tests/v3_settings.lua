-- KWC 3.0 Settings and Alerts pages: searchable registry, toggles reach the engine.
local H=dofile('tests/harness/wow.lua')
local w=H.World()
w:AddMember({name='Ash Ember',rank=3,guid='Player-1-0000000A'})
local c=w:Client('Ash Ember')
w:LoadAddon(c,'KeepersWarCommand');w:Login(c);w:Advance(1)
local K=c.env.KWC;local V=K.V3;local Sh=V.Shell;local S=V.SettingsRegistry
local db=c.env.KWCDB

-- The alert setting getter must remain safe when the optional engine status
-- method is unavailable on this client/build.
local bountyStatus=K.BountyAlerts.Status
K.BountyAlerts.Status=nil
local bountyRow
for _,row in ipairs(S.Rows()) do if row.label=='Bounty target spotted popup' then bountyRow=row end end
H.Check('bounty alert setting reads persisted preference without Status API',bountyRow and bountyRow.get()==(db.settings.bountyAlerts~=false))
K.BountyAlerts.Status=bountyStatus

Sh.Show('settings')
local P=V.Pages.Settings
H.Check('settings page opens and lists its own rows only',Sh.IsShown() and P.state.total>=15 and not P.state.searching and P.list[1].page=='settings')
local all=S.Rows()
local ids={};for _,r in ipairs(all) do ids[#ids+1]=r.label end
H.Check('every row has a label, a section and a kind',(function() for _,r in ipairs(all) do if not (r.label and r.section and (r.kind=='toggle' or r.kind=='action' or r.kind=='step' or r.kind=='info')) then return false end end return true end)())
H.Check('no retired Raid Tools or LFG settings',(function() for _,r in ipairs(all) do local l=(r.label..(r.keys or '')):lower();if l:find('raid') or l:find('lfg') then return false end end return true end)())

-- search spans both pages
P.query='minimap';Sh.Update()
H.Check('search finds settings across sections',P.state.total>=2 and P.state.searching)
P.query='privacy';Sh.Update()
H.Check('search uses keywords as well as labels',P.state.total>=3)
P.query='zzzzzz';Sh.Update()
H.Check('no match shows an empty state',P.state.total==0 and P.empty.text=='No settings match that search.')
P.query='';Sh.Update()

-- toggles reach the engine
local before=K.Minimap.IsVisible()
local idx;for i,r in ipairs(P.list) do if r.label=='Minimap button' then idx=i end end
P:Activate(P.rows[idx])
H.Check('minimap toggle flips the engine setting',K.Minimap.IsVisible()==(not before))
P:Activate(P.rows[idx])
H.Check('toggle flips back',K.Minimap.IsVisible()==before)
local ui;for i,r in ipairs(P.list) do if r.label=='KWC 3.0 interface' then ui=i end end
P:Activate(P.rows[ui]);H.Check('3.0 interface switch writes the flag',Sh.Enabled()==false)
Sh.SetEnabled(true)
local sk;for i,r in ipairs(P.list) do if r.label:find('neutral') then sk=i end end
P:Activate(P.rows[sk]);H.Check('neutral skin switch applies',db.settings.ui3Skin=='neutral')
P:Activate(P.rows[sk]);H.Check('skin switch clears back to automatic',db.settings.ui3Skin==nil)

-- stepper
local st;for i,r in ipairs(P.list) do if r.label=='Window scale' then st=i end end
local s0=K.UI.GetScale();P:Step(P.rows[st],1)
H.Check('scale stepper changes the scale within bounds',math.abs(K.UI.GetScale()-(s0+0.05))<0.001 or K.UI.GetScale()>=1.35)

-- alerts page
local function rowFor(page,label) for i,r in ipairs(page.list) do if r.label==label or label:sub(-1)=='*' and r.label:find(label:sub(1,-2),1,true) then local o=math.floor((i-1)/9)*9;page.offset=o;Sh.Update();return page.rows[i-o] end end end
Sh.Show('alerts');local A=V.Pages.Alerts
H.Check('alerts page lists alert rows and previews',A.state.total>=10 and A.list[1].section=='Alerts')
local was=(db.settings.pvpKillAlerts~=false)
A:Activate(rowFor(A,'Enemy slain popup'))
H.Check('alert popup toggle reaches the engine',(db.settings.pvpKillAlerts~=false)==(not was))
H.Check('preview runs without error',pcall(A.Activate,A,rowFor(A,'Preview: bounty spotted')) and #c.errors==0)
-- per-alert controls live in 3.0 (no hand-off to the 2.0 page)
local ch=K.Toast.order[1];local nm=tostring(ch.label or ch.key);local dk=ch.durationKey or (ch.key..'Duration')
local before=tonumber(db.settings[dk]) or ch.defaultDuration or 8
A:Step(rowFor(A,nm..': seconds on screen'),1)
H.Check('alert duration step changes the saved setting within 3-30',tonumber(db.settings[dk])==math.min(30,before+1))
local sz=ch:Scale();A:Step(rowFor(A,nm..': size'),1)
H.Check('alert size step changes the channel scale',math.abs(ch:Scale()-math.min(2,sz+0.1))<1e-6)
A:Activate(rowFor(A,nm..': move on screen'));H.Check('move toggle unlocks the channel',ch:Unlocked()==true)
A:Activate(rowFor(A,nm..': move on screen'));A:Activate(rowFor(A,nm..': reset layout'))
H.Check('alert controls never open the 2.0 window',not (K.WarRoom2.IsShown and K.WarRoom2.IsShown()) and #c.errors==0,tostring(c.errors[1]))
K.UI.Open('settings');H.Check('K.UI routes settings to 3.0',Sh.IsShown() and Sh.Current().key=='settings')
H.Check('no Lua errors',#c.errors==0,tostring(c.errors[1]))
os.exit(H.Summary('v3_settings') and 0 or 1)
