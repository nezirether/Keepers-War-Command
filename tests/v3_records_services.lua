-- KWC 3.0 Records and Services pages (shared ListPage builder).
local H=dofile('tests/harness/wow.lua')
local w=H.World()
w:AddMember({name='Ash Ember',rank=3,guid='Player-1-0000000A'})
local c=w:Client('Ash Ember')
w:LoadAddon(c,'KeepersWarCommand');w:Login(c);w:Advance(1)
local K=c.env.KWC;local V=K.V3;local Sh=V.Shell
Sh.Show('records');local R=V.Pages.Records
H.Check('records page opens with an honest empty state',Sh.IsShown() and R.state.total>=0 and R.state.failed==false)
local seen
local real=K.GuildRecords.DeathRankings
K.GuildRecords.DeathRankings=function(view) seen=view;return {{name='Brakka',display='Brakka',value=120},{name='Cinder',display='Cinder',value=40},{name='Ash Ember',display='Ash Ember',value=7,self=true}} end
R.tab='lifetime';Sh.Update()
H.Check('rankings render in engine order with formatted values and my row marked',R.state.total==3 and R.rows[1].title.text=='Brakka' and R.rows[1].meta.text=='120' and R.rows[3].sub.text=='You' and seen=='lifetime')
R.tab='battleground';Sh.Update()
H.Check('tabs request the matching engine view',seen=='battleground')
R.tab='pvp';R.query='cind';Sh.Update()
H.Check('search filters names and view is pvp',seen=='pvp' and R.state.total==1 and R.rows[1].title.text=='Cinder')
R.query='zzz';Sh.Update()
H.Check('no match message',R.empty.text:find('No guildmate matches',1,true)~=nil)
K.GuildRecords.DeathRankings=function() error('boom') end;R.query='';Sh.Update()
H.Check('engine failure shows an empty state, not an error',R.state.failed==true and R.state.total==0 and #c.errors==0)
K.GuildRecords.DeathRankings=real
local legacy;Sh.legacyShow=function(k) legacy=k end
R.hand.scripts.OnClick(R.hand)
H.Check('death logs hand off to the 2.0 page',legacy=='records' and not Sh.IsShown())

-- Guild Services was removed from 3.0: no page, no nav entry, old names land on the dashboard.
H.Check('services page and nav entry are gone',V.Pages.Services==nil and not (function() for _,g in ipairs(K.Design.Nav.Groups) do for _,it in ipairs(g.items) do if it.key=='services' then return true end end end end)())
K.UI.Open('Guild Services');H.Check('old Guild Services name opens the 3.0 dashboard',Sh.IsShown() and Sh.Current().key=='dashboard',tostring(Sh.Current() and Sh.Current().key))
H.Check('no Lua errors',#c.errors==0,tostring(c.errors[1]))
os.exit(H.Summary('v3_records_services') and 0 or 1)
