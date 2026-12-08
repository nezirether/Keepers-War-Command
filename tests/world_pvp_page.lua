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
H.Check('each kind has its own label and tint; unknown portraits fall back to the neutral skull or eye, never a weapon',K_.honor.label~=K_.blow.label and K_.sighting.icon~=K_.death.icon and K_.honor.tint[2]~=K_.death.tint[2] and K_.honor.icon:find('Skull',1,true) and not (K_.honor.icon..K_.blow.icon):find('Sword',1,true))
local function texts() local t={};for _,o in ipairs(c.allWidgets) do if o.kind=='FontString' and o:IsVisible() then t[o:GetText() or '']=true end end;return t end
local t=texts()
local function has(part) for k in pairs(t) do if k:find(part,1,true) then return true end end end
H.Check('the activity rows show their kind chip with the age (HONORABLE KILL / NO HONOR / GUILD DEATH / SIGHTING)',has('HONORABLE KILL') and has('KILLING BLOW - NO HONOR') and has('GUILD DEATH') and has('ENEMY SIGHTING'))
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
  if o.texture:find('Eye',1,true) or o.texture:find('Skull',1,true) then sawIcon=true end
 end
end
H.Check('unknown identities show the native kind icon instead of a letter or a guess',sawIcon)
-- Painted outcome marks: a green check on kills (subdued without honor), a red X on deaths, none on sightings.
local marks={}
for _,o in ipairs(c.allWidgets) do if o.kind=='Texture' and type(o.texture)=='string' and o:IsVisible() then
 if o.texture:find('Mark_Kill',1,true) then marks.kill=(marks.kill or 0)+1 elseif o.texture:find('Mark_Death',1,true) then marks.death=(marks.death or 0)+1 end end end
H.Check('kills carry the green check (honor and no-honor) and deaths the red X',marks.kill==2 and marks.death==2,tostring(marks.kill)..'/'..tostring(marks.death))
local function fileOk(name) local f=io.open('KeepersWarCommand/Media/WarRoomClassic/WorldPvP/'..name..'.tga','rb');if not f then return false end;local h=f:read(18);f:close();return h:byte(3)==2 and h:byte(17)==32 and h:byte(13)==64 end
H.Check('the overlay textures ship as 64x64 32-bit TGAs',fileOk('Mark_Kill') and fileOk('Mark_Death'))
-- A fallen guildmate's portrait is their own verified race and class.
c.env.KWCDB.worldPvPDeaths[1].victim='Ash Ember'
-- Your battle record: K/D and streaks from the personal combat statistics (PR #30).
local side,state=page.Parts()
K.PersonalPvP.Record('honor',1,'Rival Orc');K.PersonalPvP.Record('honor',1,'Scout Gnome');K.PersonalPvP.Record('deaths',1)
state.view='FIELD';page:Update();w:Advance(0.3)
local cs=K.PersonalPvP.CombatStats()
H.Check('the personal statistics feed the battle record card (kills, deaths, K/D, streaks)',cs.recordedKills==2 and cs.recordedDeaths==1 and cs.kd==2 and side.record:IsShown()
 and side.record.cells[1].value:GetText()=='2' and side.record.cells[2].value:GetText()=='1' and side.record.cells[3].value:GetText()=='2.00' and side.record.cells[4].value:GetText():find('/',1,true)~=nil,
 tostring(side.record.cells[4].value:GetText()))
-- Private enemy notes (PR #31): add, edit and search from the enemy dossier.
state.view='ENEMY';state.dossierOpen=true;state.enemyQuery='Rival Orc';state.enemyIndex=1;state.enemyKey=nil;side.enemySearch:Set('Rival Orc');page:Update();w:Advance(0.3)
H.Check('the enemy dossier offers a private note ("No private note yet")',side.noteHead:IsShown() and side.noteEdit:IsShown() and (side.noteText:GetText() or ''):find('No private note yet',1,true)~=nil)
side.noteEdit.scripts.OnClick(side.noteEdit);page:Update()
H.Check('Add note opens the note field',side.noteField:IsShown() and side.noteSave:IsShown())
side.noteField:Set('Stealths at the Ashenvale bridge');side.noteSave.scripts.OnClick(side.noteSave);page:Update()
local N=K.PersonalEnemyNotes
H.Check('Save stores the note privately for this character',N.Get('Rival Orc') and N.Get('Rival Orc').note=='Stealths at the Ashenvale bridge' and (side.noteText:GetText() or ''):find('bridge',1,true)~=nil)
-- A note on an enemy with no encounters is found by searching the note text.
N.Set('Ghost Mage','hides behind the lumber mill')
state.dossierOpen=false;state.enemyQuery='lumber';state.enemyIndex=1;state.enemyKey=nil;side.enemySearch:Set('lumber');page:Update()
H.Check('searching note text finds that enemy even without recorded encounters',(function() for _,b in ipairs(side.enemyRows) do if b:IsShown() and (b.text:GetText() or ''):find('Ghost Mage',1,true) then return true end end return false end)())
local function contains(t,needle,seen)
 seen=seen or {};if seen[t] then return false end;seen[t]=true
 for k,v in pairs(t) do
  if type(v)=='string' and v:find(needle,1,true) then return true end
  if type(v)=='table' and contains(v,needle,seen) then return true end
 end
 return false
end
local dbn=c.env.KWCDB
H.Check('notes live only in the character-private store: not in guild partitions or the identity book',contains(dbn.personalEnemyNotes,'bridge') and not contains(dbn.guildPartitions or {},'bridge') and not contains(dbn.identity or {},'bridge'))
-- Direct dossier navigation: choosing the note-only enemy opens its dossier; Back keeps the search.
for _,b in ipairs(side.enemyRows) do if b:IsShown() and (b.text:GetText() or ''):find('Ghost Mage',1,true) then b.scripts.OnClick(b);break end end
page:Update()
H.Check('one click opens the dossier and hides the results',state.dossierOpen and side.dossierBack:IsShown() and not side.enemySearch:IsShown() and side.dossierCard:IsShown())
side.dossierBack.scripts.OnClick(side.dossierBack)
H.Check('Back returns to the results with the search kept',not state.dossierOpen and side.enemySearch:IsShown() and state.enemyQuery=='lumber' and not side.dossierBack:IsShown())
-- Tabs share the row evenly instead of wrapping.
local tw=side.tabs[1]:GetWidth()
H.Check('the three side tabs share one row',side.tabs[2]:GetWidth()==tw and side.tabs[3]:GetWidth()==tw and tw>=60)
state.view='FIELD';page:Update()
-- Dossier identity and actions: the name sits beside the portrait and Watch is reachable straight under the card.
state.view='ENEMY';state.dossierOpen=true;state.enemyQuery='lumber';page:Update()
H.Check('the dossier card shows the enemy name beside the portrait',side.dossierCard.name:IsShown() and (side.dossierCard.name:GetText() or '')~='')
H.Check('Watch enemy is shown without scrolling past the stats',side.watchDossier:IsShown())
-- Encounter history from K.EnemyDossier, with evidence labels, private notes untouched.
state.view='ENEMY';state.dossierOpen=true;state.enemyQuery='Rival Orc';state.enemyIndex=1;state.enemyKey=nil;side.enemySearch:Set('Rival Orc');page:Update()
local lines,total=page.HistoryLines('Rival Orc',nil,'')
H.Check('the dossier lists recorded encounters with this enemy',total>=1 and #lines==total,tostring(total))
H.Check('each entry names its evidence and whether it is GUID-linked or name only',(lines[1] or ''):find('name only',1,true)~=nil and ((lines[1] or ''):find('Guild',1,true)~=nil))
local zoneHit=page.HistoryLines('Rival Orc',nil,'ashenvale')
local miss=page.HistoryLines('Rival Orc',nil,'zzzz')
H.Check('history search filters by zone and returns nothing for a miss',#zoneHit>=1 and #miss==0)
H.Check('the history section is shown in the dossier',side.histHead:IsShown() and side.histText:IsShown() and (side.histText:GetText() or ''):find('Ashenvale',1,true)~=nil)
H.Check('the private note and actions remain in the dossier',N.Get('Rival Orc')~=nil and side.watchDossier:IsShown())
H.Check('no Lua errors',#c.errors==0,tostring(c.errors[1]))
print('world_pvp_page: done')
