-- Streamer Mode UI: default-off toggle in the active V2 Settings page, concealment at the
-- render boundary of pages, toasts, chat notices and tooltips, canonical data unchanged.
local H=dofile('tests/harness/wow.lua')
local w=H.World()
w:AddMember({name='Grom Warcry',rank=5,guid='Player-1-0000000B'})
w:AddMember({name='Thrall Ironfist',rank=3,guid='Player-1-0000000C'})
local c=w:Client('Grom Warcry');w:LoadAddon(c,'KeepersWarCommand');c.env.UIParent:SetSize(1920,1080);w:Login(c);w:Advance(5)
local K=c.env.KWC;local W=K.WarRoom2;local db=c.env.KWCDB
local part=db.guildPartitions['4242']
local now=c.env.time()
part.worldPvPKills={{killer='Thrall Ironfist',victim='Rival Frostbane',zone='Ashenvale',count=1,at=now-120,epoch=now-120}}
part.worldPvPDeaths={{victim='Thrall Ironfist',killer='Killed by: Rival Frostbane',zone='Ashenvale',at=now-300,epoch=now-300,x=0.42,y=0.61,map=1}}
db.worldPvPKills,db.worldPvPDeaths=part.worldPvPKills,part.worldPvPDeaths
db.bounties={{id=now..'-1',status='ACTIVE',author='Thrall Ironfist',created=now-60,text='Rival Frostbane @ Ashenvale',
 details={target='Rival Frostbane',reward='5g',location='Ashenvale'},sightings={{zone='Ashenvale',who='Thrall Ironfist',receivedAt=now-30,note=''}}}}
local NAMES={'Rival Frostbane','Thrall Ironfist','Grom Warcry'}
local ZONES={'Ashenvale'}

local function visible(o) while o do if not o:IsShown() then return false end;o=o.parent end;return true end
local function texts()
 local out={}
 for _,o in ipairs(c.allWidgets) do
  if (o.kind=='FontString') and visible(o) and type(o.text)=='string' then out[#out+1]=o.text end
 end
 return table.concat(out,'\n')
end
local function leaks(s)
 local hit={}
 for _,n in ipairs({'Frostbane','Thrall','Ironfist','Grom','Warcry'}) do if s:find(n,1,true) then hit[#hit+1]=n end end
 for _,z in ipairs(ZONES) do if s:find(z,1,true) then hit[#hit+1]=z end end
 return hit
end
local function snapshot(t,seen)
 seen=seen or {}
 if type(t)~='table' or seen[t] then return type(t)=='table' and '<cycle>' or tostring(t) end
 seen[t]=true
 local keys={} for k in pairs(t) do keys[#keys+1]=k end
 table.sort(keys,function(a,b) return tostring(a)<tostring(b) end)
 local out={}
 for _,k in ipairs(keys) do if k~='streamerMode' then out[#out+1]=tostring(k)..'='..snapshot(t[k],seen) end end
 return '{'..table.concat(out,',')..'}'
end

H.Check('default is off and nothing is stored',K.Privacy.Enabled()==false and db.settings.streamerMode==nil)

-- Baseline (off): pages show the real names and zones.
local pages={'dashboard','pvp','bounties','leaderboards','records'}
local baseline={}
for _,id in ipairs(pages) do W.Show(id);w:Advance(1);baseline[id]=texts() end
local offShows=#leaks(baseline.dashboard)>0 and #leaks(baseline.pvp)>0 and #leaks(baseline.bounties)>0
H.Check('with Streamer Mode off, pages show real names and zones (fixture is meaningful)',offShows)

-- Settings toggle.
W.Show('settings');w:Advance(1)
local sw
for _,o in ipairs(c.allWidgets) do
 if o.kind=='Button' and type(o.text)=='table' and o.text.GetText and (o.text:GetText() or ''):find('Streamer Mode',1,true)==1 then sw=o end
end
H.Check('Streamer Mode toggle is on the active V2 Settings page',sw~=nil)
local before=snapshot(db)
local beforeParts={}
for _,k in ipairs({'worldPvPKills','worldPvPDeaths','bounties','ops','responses'}) do beforeParts[k]=snapshot(db[k]) end
beforeParts.partitions=snapshot(db.guildPartitions)
sw.scripts.OnClick(sw);w:Advance(1)
H.Check('toggle enables the privacy engine and refreshes',K.Privacy.Enabled()==true and db.settings.streamerMode==true and #c.errors==0,tostring(c.errors[1]))

-- On: no page leaks a canonical name or zone; own name is concealed too.
local clean=true
for _,id in ipairs(pages) do
 W.Show(id);w:Advance(1)

 local hit=leaks(texts())
 if #hit>0 and os.getenv('DBG') then for _,o in ipairs(c.allWidgets) do if o.kind=='FontString' and visible(o) and type(o.text)=='string' and #leaks(o.text)>0 then print('  LEAK',id,o.text:sub(1,90)) end end end
 H.Check('concealed: '..id..' shows no player name or zone',#hit==0,table.concat(hit,','))
end
local same=true
for _,k in ipairs({'worldPvPKills','worldPvPDeaths','bounties','ops','responses'}) do if snapshot(db[k])~=beforeParts[k] then same=false;print('  CHANGED',k) end end
if snapshot(db.guildPartitions)~=beforeParts.partitions then same=false;print('  CHANGED partitions') end
H.Check('records and guild partitions are unchanged by rendering concealed pages',same)

-- Search stays canonical.
local P=K.WarRoomPages
H.Check('canonical search still matches real names',P.Matches('Rival Frostbane','frost') and P.Who('Rival Frostbane')~='Rival Frostbane')
H.Check('one person keeps one alias across realm forms',P.Who('Thrall Ironfist')==P.Who('Thrall Ironfist-Realm'))

-- Toasts and chat notices.
local seen
local ch=K.Toast.Channel({key='streamerProbe',label='Probe',enabledKey='probe'})
ch:Present({kicker='Probe',title='Rival Frostbane was slain',detail='Killed by Thrall Ironfist',meta='Ashenvale  42.0, 61.0',names={'Rival Frostbane','Thrall Ironfist'},metaLocation=true},false)
local shown=ch.frame.title.text..' '..ch.frame.detail.text..' '..ch.frame.meta.text
H.Check('toast text is concealed at the render boundary',#leaks(shown)==0 and ch.frame.meta.text=='Location hidden',shown)
local say={}
local oldSay=K.Say;K.Say=function(m) say[#say+1]=m end
K.PrivacyDisplay.Say('WORLD PVP: Thrall Ironfist slew Rival Frostbane in Ashenvale.',{'Thrall Ironfist','Rival Frostbane'},{'Ashenvale'})
K.Say=oldSay
H.Check('chat notices scrub typed names and zones',say[1] and #leaks(say[1])==0,tostring(say[1]))
H.Check('own character name is concealed in toasts',(function()
 ch:Present({kicker='Probe',title='Grom Warcry reached a streak',detail=''},false)
 return not ch.frame.title.text:find('Grom',1,true) end)())

-- Off again: originals return, immediately.
sw.scripts.OnClick(sw);w:Advance(1)
H.Check('turning it off restores real names',K.Privacy.Enabled()==false and P.Who('Rival Frostbane')=='Rival Frostbane')
W.Show('dashboard');w:Advance(1)
H.Check('dashboard shows real names again after refresh',#leaks(texts())>0)
H.Check('no Lua errors',#c.errors==0,tostring(c.errors[1]))
os.exit(H.Summary('streamer_ui') and 0 or 1)
