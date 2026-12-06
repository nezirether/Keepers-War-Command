-- KWC 3.0 design data layer: tokens, rank ladder, race/class resolver, branding.
local H=dofile('tests/harness/wow.lua')
local w=H.World()
w:AddMember({name='Ash Ember',rank=3,guid='Player-1-0000000A'})
local c=w:Client('Ash Ember')
w:LoadAddon(c,'KeepersWarCommand');w:Login(c);w:Advance(1)
local K=c.env.KWC;local D=K.Design
H.Check('design namespace loaded without errors',D and D.Ranks and D.Portrait and D.Brand and D.Widgets and #c.errors==0,tostring(c.errors[1]))

-- tokens
H.Check('neutral is the default skin',D.ActiveSkin().id=='neutral' and D.defaultSkin=='neutral')
H.Check('neutral skin needs no textures',next(D.skins.neutral.textures)==nil)
H.Check('trogdor pack defines the approved art',D.skins.trogdor.textures.frameLegendary and D.skins.trogdor.textures.rowLegendary and D.skins.trogdor.textures.headerBounty)
H.Check('colours are 0-1 rgba',(function() for _,col in pairs(D.skins.neutral.colors) do for i=1,4 do if type(col[i])~='number' or col[i]<0 or col[i]>1 then return false end end end return true end)())
H.Check('trogdor colours inherit neutral roles',D.skins.trogdor.colors.gold==D.skins.neutral.colors.gold)
H.Check('unknown skin id is refused and state kept',D.SetSkin('nope')==false and D.ActiveSkin().id=='neutral')
H.Check('position tiers match the approved concepts',D.PositionTier(1)=='legendary' and D.PositionTier(2)=='epic' and D.PositionTier(3)=='epic' and D.PositionTier(4)=='elite' and D.PositionTier(5)=='elite' and D.PositionTier(6)=='standard' and D.PositionTier(nil)=='standard' and D.PositionTier(0)=='standard')
H.Check('pot tier reads explicit gold only',D.PotTier('500g')=='legendary' and D.PotTier('1,200 gold')=='legendary' and D.PotTier('250 gold')=='epic' and D.PotTier('99g')=='standard' and D.PotTier('a mount')=='standard' and D.PotTier(nil)=='standard' and D.PotTier('')=='standard')
H.Check('number and age formatting',D.Number(12480)=='12,480' and D.Number(999)=='999' and D.Number(1234567)=='1,234,567' and D.Number(nil)=='—' and D.Number(0)=='0' and D.Age(59)=='59s' and D.Age(240)=='4m' and D.Age(10800)=='3h' and D.Age(172800)=='2d' and D.Age(-1)=='—')

-- ranks
local R=D.Ranks
local ok=true
for rank=1,14 do ok=ok and R.Title(rank,'Horde') and R.Title(rank,'Alliance') end
H.Check('every rank R1-R14 has a Horde and Alliance title',ok and #R.titles.Horde==14 and #R.titles.Alliance==14)
H.Check('ladder ends are correct',R.Title(14,'Horde')=='High Warlord' and R.Title(14,'Alliance')=='Grand Marshal' and R.Title(1,'Horde')=='Scout' and R.Title(1,'Alliance')=='Private' and R.Title(10,'Horde')=='Champion' and R.Title(9,'Alliance')=='Knight-Champion')
H.Check('R0 is Unranked for both factions and unknown',R.Title(0,'Horde')=='Unranked' and R.Title(0,'Alliance')=='Unranked' and R.Title(0)=='Unranked')
H.Check('unknown faction never guesses a faction title',R.Title(14,nil)=='Rank 14' and R.Title(5,'Orcs')=='Rank 5')
H.Check('invalid ranks normalise to nil',R.Normalize(15)==nil and R.Normalize(-1)==nil and R.Normalize(2.5)==nil and R.Normalize('x')==nil and R.Normalize(nil)==nil and R.Normalize('7')==7 and R.Title(99,'Horde')==nil)
H.Check('rank labels',R.Label(14)=='R14' and R.Label(0)=='R0' and R.Label(nil)=='R?')
H.Check('badge art is on (verified in the native client) for R1-R14 only',R.BadgeTexture(14)=='Interface\\PvPRankBadges\\PvPRank14' and R.BadgeTexture(0)==nil and R.BadgeTexture(15)==nil)
R.badgeArt=true
H.Check('badge path only for R1-R14 when enabled',R.BadgeTexture(14)=='Interface\\PvPRankBadges\\PvPRank14' and R.BadgeTexture(0)==nil)
R.badgeArt=false

-- race + class
local P=D.Portrait
H.Check('all eight Classic races resolve with the right faction',(function()
 local want={Human='Alliance',Dwarf='Alliance',Gnome='Alliance',['Night Elf']='Alliance',Orc='Horde',Undead='Horde',Tauren='Horde',Troll='Horde'}
 for race,f in pairs(want) do local r=P.Resolve(race,'WARRIOR');if r.faction~=f or not r.race then return false end end
 return true end)())
H.Check('race aliases and tokens',P.RaceKey('Scourge')=='Undead' and P.RaceKey('NightElf')=='NightElf' and P.RaceKey('night elf')=='NightElf' and P.RaceKey('Forsaken')=='Undead')
H.Check('unknown race or class is never guessed',P.RaceKey('Draenei')==nil and P.RaceKey(nil)==nil and P.ClassKey('Death Knight')==nil and P.Resolve('Draenei','DEATHKNIGHT').complete==false and P.Resolve(nil,nil).raceAbbr=='?')
H.Check('all nine Classic classes resolve with colours',(function() for key in pairs(P.classes) do local r=P.Resolve('Human',key);if not r.classColor or r.class~=key then return false end end return true end)())
H.Check('class names resolve case-insensitively',P.ClassKey('warlock')=='WARLOCK' and P.ClassKey('Warlock')=='WARLOCK')
H.Check('race art stays off until the icon probe',P.Resolve('Human','MAGE').raceCoords==nil and P.Resolve('Human','MAGE').classCoords~=nil)
P.raceArt=true;P.source='sheet'
H.Check('race sheet coords appear only when the sheet source is selected',P.Resolve('Orc','MAGE').raceCoords~=nil)
P.raceArt=false;P.source='auto'
H.Check('auto source never uses the legacy sheet (atlas, then TemporaryPortrait)',P.Resolve('Orc','MAGE').raceCoords==nil and P.Resolve('Orc','MAGE').raceTemp~=nil)
-- atlas race faces (client-provided, verified at runtime)
H.Check('no atlas API -> no atlas face',P.Resolve('Orc','MAGE','male').raceAtlas==nil)
c.env.C_Texture={GetAtlasInfo=function(n) if n=='raceicon128-orc-male' or n=='raceicon128-nightelf-female' or n=='raceicon128-undead-male' then return {width=128} end end}
local ra=P.Resolve('Orc','ROGUE',2)
H.Check('atlas face used when the client has it and sex is known',ra.raceAtlas=='raceicon128-orc-male' and ra.sexKnown==true)
H.Check('night elf and undead atlas names',P.Resolve('Night Elf','MAGE','female').raceAtlas=='raceicon128-nightelf-female' and P.Resolve('Scourge','MAGE',2).raceAtlas=='raceicon128-undead-male')
H.Check('missing atlas falls back (no coords while raceArt off)',P.Resolve('Orc','ROGUE','female').raceAtlas==nil and P.Resolve('Orc','ROGUE','female').raceCoords==nil)
local un=P.Resolve('Orc','ROGUE',nil)
H.Check('unknown sex uses configured face but reports sexKnown=false',un.raceAtlas=='raceicon128-orc-male' and un.sexKnown==false)
P.unknownSexFace=nil
H.Check('unknown sex face can be disabled',P.Resolve('Orc','ROGUE',nil).raceAtlas==nil)
P.unknownSexFace='male'
H.Check('unknown race never gets an atlas',P.Resolve('Draenei','MAGE','male').raceAtlas==nil)
c.env.C_Texture=nil
H.Check('describe text',P.Describe('Night Elf','ROGUE')=='Night Elf Rogue' and P.Describe('Orc',nil)=='Orc' and P.Describe(nil,'MAGE')=='Mage' and P.Describe(nil,nil)=='Unknown')

-- branding
local B=D.Brand
local b=B.Resolve({guild='Olympus'})
H.Check('dynamic title uses the guild name',b.title=='Olympus War Room' and b.heading=='Olympus' and b.skin=='neutral' and b.crest.kind=='shield')
H.Check('no guild falls back to a plain title',B.Resolve({}).title=='War Room' and B.Resolve({guild=''}).title=='War Room')
H.Check('Trogdor pack auto-enables only for the Trogdor guild',B.Resolve({guild='Keepers of Trogdor'}).skin=='trogdor' and B.Resolve({guild='Keepers of Trogdor'}).crest.kind=='pack' and B.Resolve({guild='Keepers of Trogdor Too'}).skin=='neutral' and B.Resolve({guild='Olympus'}).skin=='neutral')
H.Check('other guilds can opt in and Trogdor can opt out',B.Resolve({guild='Olympus',skin='trogdor'}).skin=='trogdor' and B.Resolve({guild='Keepers of Trogdor',skin='neutral'}).skin=='neutral' and B.Resolve({guild='Olympus',skin='auto'}).skin=='neutral')
H.Check('tabard beats pack and shield for the crest',B.Resolve({guild='Olympus',tabard={'a','b','c','d','e','f'}}).crest.kind=='tabard' and B.Resolve({guild='Keepers of Trogdor',tabard={'a'}}).crest.kind=='tabard' and B.Resolve({guild='Olympus',tabard={}}).crest.kind=='shield')
H.Check('guild names are sanitised',B.Sanitize('|cffff0000Evil|r Guild')=='Evil Guild' and B.Sanitize('  Two   Spaces ')=='Two Spaces' and B.Sanitize('|TInterface\\x:16|tLogo')=='Logo' and B.Sanitize('')==nil and B.Sanitize(42)==nil and B.Sanitize(string.rep('x',80)):len()==32 and B.Sanitize('A\nB')=='A B')
H.Check('current brand reads the live guild name',(function() local ok,r=pcall(B.Current);local g=c.env.GetGuildInfo('player');return ok and r.guild==g and r.title==g..' War Room' and r.skin=='trogdor' end)())
H.Check('current brand is safe when the guild or tabard APIs are missing',(function()
 local gi,tab=c.env.GetGuildInfo,c.env.GetGuildTabardFiles
 c.env.GetGuildInfo=nil;c.env.GetGuildTabardFiles=nil
 local ok,r=pcall(B.Current);c.env.GetGuildInfo,c.env.GetGuildTabardFiles=gi,tab
 return ok and r.title=='War Room' and r.skin=='neutral' and r.crest.kind=='shield' end)())
H.Check('Apply switches the live skin',(function() local r=B.Apply('trogdor');local on=D.ActiveSkin().id=='trogdor';B.Apply('neutral');return r.skin=='trogdor' and on and D.ActiveSkin().id=='neutral' end)())
H.Check('no Lua errors',#c.errors==0,tostring(c.errors[1]))
os.exit(H.Summary('design_core') and 0 or 1)
