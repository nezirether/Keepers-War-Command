-- KWC 3.0 World PvP page: feed, evidence wording, enemy dossier, watch, bounty link.
local H=dofile('tests/harness/wow.lua')
local w=H.World()
w:AddMember({name='Ash Ember',rank=3,guid='Player-1-0000000A'})
local c=w:Client('Ash Ember')
w:LoadAddon(c,'KeepersWarCommand');w:Login(c);w:Advance(1)
local K=c.env.KWC;local V=K.V3;local P=V.Pages.WorldPvP;local Sh=V.Shell
local db=c.env.KWCDB;local now=c.env.time()
Sh.SetEnabled(true) -- the 3.0 shell is opt-in

Sh.Show('pvp')
H.Check('empty state before any PvP',Sh.IsShown() and P.state.total==0 and P.empty.text:find('No world PvP recorded yet',1,true)~=nil and P.dossier.empty.text:find('No enemies recorded',1,true)~=nil)

db.worldPvPKills={{killer='Ash Ember',victim='Arthasx',count=1,zone='Hillsbrad',epoch=now-120},
 {killer='Ash Ember',victim='Sylwind',count=0,zone='Arathi',epoch=now-60}}
db.worldPvPDeaths={{victim='Brakka',killer='Killed by: Arthasx',zone='Hillsbrad',epoch=now-30},
 {victim='Cinder',killer='Suspected: Vexor',zone='Barrens',epoch=now-90},
 {victim='Dusk',killer='Unknown Alliance attacker',zone='Ashenvale',epoch=now-200}}
Sh.Update()
local f=V.Data.Feed('ALL','')
H.Check('feed merges kills and deaths newest first',#f==5 and f[1].kind=='death' and f[1].title:find('Brakka') and f[5].title:find('Dusk'))
H.Check('confirmed killer is a selectable enemy; suspicion is never upgraded',f[1].enemy=='Arthasx' and f[3].sub:find('Suspected attacker: Vexor',1,true) and f[3].enemy==nil)
H.Check('unidentified attacker stays unidentified',f[5].sub:find('Attacker unidentified',1,true) and f[5].enemy==nil)
H.Check('killing blow without honor is labelled',f[2].sub:find('Killing blow (no honor)',1,true)~=nil)
H.Check('kills filter and deaths filter split the feed',#V.Data.Feed('KILLS','')==2 and #V.Data.Feed('DEATHS','')==3)
H.Check('search matches zone and names',#V.Data.Feed('ALL','arathi')==1 and #V.Data.Feed('ALL','arthasx')==2)
H.Check('page renders rows and paging range',P.state.total==5 and P.rows[1]:IsShown() and not P.rows[6]:IsShown())

P:SelectEnemy('Arthasx')
H.Check('selecting an enemy opens their dossier with guild counts',P.state.enemy=='Arthasx' and P.dossier.stats[1].value.text~='' and P.dossier.body.text:find('Guild reports',1,true)~=nil)
H.Check('no bounty yet',P.state.bounty==false and P.dossier.body.text:find('No active bounty',1,true)~=nil)
K.Operations.AddBounty('Arthasx',{target='Arthasx',reward='75g'})
Sh.Update()
H.Check('existing bounty is linked from the dossier',P.state.bounty==true and P.dossier.body.text:find('75g',1,true)~=nil)
P:ToggleWatch()
H.Check('watch toggles the personal watchlist',P.state.watched==true and P.dossier.watch.label.text=='Unwatch enemy' and K.PersonalPvP.IsWatched('Arthasx'))
P:ToggleWatch()
H.Check('unwatch works',P.state.watched==false)
K.Commands.Run('pvp');
H.Check('K.UI routes pvp to the 3.0 page and passes an enemy',(function() Sh.Frame():Hide();K.UI.Open('pvp',{enemy='Vexor'});return Sh.IsShown() and Sh.Current().key=='pvp' end)())
P.enemyQuery='zzzz';Sh.Update()
H.Check('unknown enemy search shows an honest message',P.state.enemy==nil and P.dossier.empty.text:find('No recorded enemy matches',1,true)~=nil)
local legacy;Sh.legacyShow=function(k) legacy=k end
P.field:SetScript('OnClick',P.field.scripts.OnClick);P.field.scripts.OnClick(P.field)
H.Check('field tools hands off to the 2.0 page',legacy=='pvp' and not Sh.IsShown())
H.Check('no Lua errors',#c.errors==0,tostring(c.errors[1]))
os.exit(H.Summary('v3_worldpvp') and 0 or 1)
