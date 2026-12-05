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

Sh.Show('services');local S=V.Pages.Services
H.Check('services page opens empty and honest',Sh.IsShown() and S.state.total==0 and S.empty.text:find('No professions shared',1,true)~=nil)
local G=K.GuildServices
local real_ctx,real_names=G.Context,G.RecipeNames
G.Context=function() return {characters={['Brakka']={professions={Alchemy={rank=300,recipes={{id=1,item=11},{id=2,item=22}}}}},['Zed']={professions={Mining={rank=150,recipes={}}}}}} end
G.RecipeNames=function(r) return 'Potion '..r.id,'Item '..r.item end
local cm=K.CurrentGuildMember
K.CurrentGuildMember=function(n) return n,nil,n=='Brakka' end
S.tab='CRAFT';Sh.Update()
H.Check('crafters list online first with skill and recipe summary',S.state.total==2 and S.rows[1].title.text=='Brakka · Alchemy' and S.rows[1].meta.text:find('Skill 300',1,true) and S.rows[1].meta.text:find('Online',1,true) and S.rows[1].sub.text:find('+1 more',1,true))
H.Check('crafter without recipes says so',S.rows[2].sub.text=='No recipes shared' and S.rows[2].meta.text:find('Offline',1,true))
S.tab='RECIPE';S.query='potion';Sh.Update()
H.Check('recipe search lists matching recipes with crafter and profession',S.state.total==2 and S.rows[1].sub.text=='Brakka · Alchemy')
S.query='mining';Sh.Update()
H.Check('recipe tab honours search on profession',S.state.total==0)
G.Context,G.RecipeNames=real_ctx,real_names;K.CurrentGuildMember=cm
K.UI.Open('Guild Services');H.Check('K.UI routes Guild Services to 3.0',Sh.IsShown() and Sh.Current().key=='services')
H.Check('no Lua errors',#c.errors==0,tostring(c.errors[1]))
os.exit(H.Summary('v3_records_services') and 0 or 1)
