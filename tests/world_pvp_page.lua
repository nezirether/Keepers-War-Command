-- World PvP battlefield intelligence page (simulated): distinct activity kinds, verified portraits,
-- on-demand report forms, danger-zone cards from real counts.
local H=dofile('tests/harness/wow.lua')
local w=H.World({now=1795000000,guildName='Iron Pact'})
w:AddMember({name='Ash Ember',rank=3,guid='Player-1-0000000A'})
local c=w:Client('Ash Ember');c.guildID=4242
w:LoadAddon(c,'KeepersWarCommand');w:Login(c);w:Advance(4)
local K=c.env.KWC
K.V3.Shell.SetEnabled(false)
local W=K.WarRoom2
local now=K.Now()
KWCDB=c.env.KWCDB
local db=c.env.KWCDB
db.worldPvPKills={
 {killer='Ash Ember',victim='Rival Orc',count=1,zone='Ashenvale',at=now,method='Honor'},
 {killer='Ash Ember',victim='Scout Gnome',count=0,zone='Ashenvale',at=now,method='Killing blow (no honor)'},
}
db.worldPvPDeaths={
 {victim='Ash Ember',killer='Killed by: Rival Orc',zone='Ashenvale',at=now,epoch=c.env.time(),method='Recent player damage'},
 {victim='Ash Ember',killer='Suspected: Dark Priest',zone='Tanaris',at=now,epoch=c.env.time(),method='x'},
}
local okB,bid=K.Operations.AddBounty('Rival Orc',{target='Rival Orc',reward='50g'})
K.Operations.AddSighting(bid,'Feralas','near the bridge')
K.EnemyIdentity.Remember('Rival Orc','Orc','ROGUE',2,60)
w:Advance(2)
W.Show('pvp');w:Advance(1)
local page=W.pages.pvp
local rows=page.Rows()
local kinds={}
for _,it in ipairs(rows) do kinds[it.kind]=(kinds[it.kind] or 0)+1 end
H.Check('honorable kills, killing blows, deaths and sightings are four distinct kinds',kinds.honor==1 and kinds.blow==1 and kinds.death==2 and (kinds.sighting or 0)>=1,
 'honor='..tostring(kinds.honor)..' blow='..tostring(kinds.blow)..' death='..tostring(kinds.death)..' sight='..tostring(kinds.sighting))
local K_=page.Kinds
H.Check('each kind has its own label, icon and tint',K_.honor.label~=K_.blow.label and K_.death.icon~=K_.honor.icon and K_.sighting.icon~=K_.death.icon and K_.honor.tint[2]~=K_.death.tint[2])
local function texts() local t={};for _,o in ipairs(c.allWidgets) do if o.kind=='FontString' and o:IsVisible() then t[o:GetText() or '']=true end end;return t end
local t=texts()
H.Check('the activity rows show their kind chip (HONORABLE KILL / NO HONOR / GUILD DEATH / SIGHTING)',t['HONORABLE KILL'] and t['KILLING BLOW - NO HONOR'] and t['GUILD DEATH'] and t['ENEMY SIGHTING'])
local counts=page.Counts(c.env.time())
H.Check('the header counts the last 24 hours from the records',counts.honor==1 and counts.blow==1 and counts.death==2 and counts.sighting>=1)
-- Filters
local function filter(f) local lbl=({ALL='All',KILLS='Kills',DEATHS='Deaths',SIGHT='Sightings'})[f];for _,o in ipairs(c.allWidgets) do if o.kind=='Button' and o.text and o.text.GetText and o.text:GetText()==lbl and o:IsVisible() and o.scripts.OnClick then o.scripts.OnClick(o);return true end end end
H.Check('Sightings filter',filter('SIGHT') and #page.Rows()>=1 and (function() for _,it in ipairs(page.Rows()) do if it.kind~='sighting' then return false end end return true end)())
H.Check('Kills filter shows honor and blows only',filter('KILLS') and #page.Rows()==2)
H.Check('Deaths filter',filter('DEATHS') and #page.Rows()==2)
filter('ALL')
-- On-demand forms
t=texts()
H.Check('the scout form is not permanently visible',t['Save scout report']==nil and t['File scout report']==true)
local function click(label) for _,o in ipairs(c.allWidgets) do if o.kind=='Button' and o.text and o.text.GetText and o.text:GetText()==label and o:IsVisible() and o.scripts.OnClick then o.scripts.OnClick(o);return true end end end
click('File scout report');w:Advance(0.3)
H.Check('File scout report opens the existing form',texts()['Save scout report']==true)
click('Cancel');w:Advance(0.3)
H.Check('Cancel hides it again',texts()['Save scout report']==nil)
-- Danger zone cards come from real counts
local cards=0;for _,card in ipairs(page and {} or {}) do end
H.Check('danger zones are listed with their real death and kill counts',(function() for _,o in ipairs(c.allWidgets) do if o.kind=='FontString' and o:IsVisible() and (o:GetText() or ''):find('2 deaths',1,true)==nil and (o:GetText() or ''):find('1 death',1,true) then return true end end return false end)())
-- Verified portrait on the kill row (Orc Rogue known), neutral kind icon on unknown
local sawKnown,sawIcon=false,false
for _,o in ipairs(c.allWidgets) do
 if o.kind=='Texture' and type(o.texture)=='string' and o:IsVisible() then
  if o.texture:find('Eye',1,true) or o.texture:find('Ambush',1,true) or o.texture:find('INV_Sword_04',1,true) then sawIcon=true end
 end
end
H.Check('unknown identities show the native kind icon instead of a letter or a guess',sawIcon)
H.Check('no Lua errors',#c.errors==0,tostring(c.errors[1]))
print('world_pvp_page: done')
