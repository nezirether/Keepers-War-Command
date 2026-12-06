-- Faction-aware texture library behind the 3.0 interface: detection, fallback, repaint, placements.
local H=dofile('tests/harness/wow.lua')
local w=H.World()
w:AddMember({name='Ash Ember',rank=3,guid='Player-1-0000000A'})
local function boot(faction)
 local c=w:Client('Ash Ember');c.faction=faction
 w:LoadAddon(c,'KeepersWarCommand');w:Login(c);w:Advance(1);return c
end
local c=boot('Horde');local K=c.env.KWC;local D=K.Design;local V=K.V3;local TL=K.TextureLibrary
local function skin(id) c.env.KWCDB.settings.ui3Skin=id;V.Shell.ApplyBrand();V.Shell.Update() end
skin('neutral')
H.Check('library detects Horde natively',TL.Faction()=='Horde' and TL.Path('rank_gold'):find('WarRoom3\\Horde\\rank_gold.tga',1,true)~=nil)
c.faction='Alliance'
H.Check('library follows a faction change',TL.Faction()=='Alliance' and TL.Path('rank_gold'):find('\\Alliance\\',1,true)~=nil)
c.faction=nil;c.env.UnitFactionGroup=function() return 'Neutral' end
H.Check('unknown or neutral faction resolves to Shared',TL.Faction()=='Shared' and TL.Path('panel'):find('\\Shared\\',1,true)~=nil)
c.env.UnitFactionGroup=function() error('api unavailable') end
H.Check('a failing faction API resolves to Shared without error',TL.Faction()=='Shared')
H.Check('unknown key returns nil, never a bad path',TL.Path('no_such_key')==nil and TL.Path(nil)==nil)
c.faction='Horde';c.env.UnitFactionGroup=function() return c.faction end

-- neutral skin uses library art; placements 1-3 are gold/silver/bronze, 4+ normal
V.Shell.Show('leaderboards');V.Shell.Update()
local row=V.Pages.Leaderboards.rows[1]
local function setRow(pos) row:Set({name='Brakka',class='WARRIOR',value=10},pos,false);return row.bg.kwcPath or '' end
H.Check('rank 1 uses gold art',setRow(1):find('podium_gold',1,true)~=nil)
H.Check('rank 2 uses silver art',setRow(2):find('podium_silver',1,true)~=nil)
H.Check('rank 3 uses bronze art',setRow(3):find('podium_bronze',1,true)~=nil)
H.Check('rank 4 and 5 are flat rows without the ornate library plate',setRow(4)=='' and setRow(5)=='' and row.bg.kwcFlat~=nil)
H.Check('podium art is the shared original material',setRow(1):find('WarRoom3\\Shared\\podium_gold',1,true)~=nil)
c.faction='Alliance';V.Shell.Frame():GetScript('OnEvent')(V.Shell.Frame(),'PLAYER_FACTION_CHANGED')
H.Check('faction change repaints the window and rail',V.Shell.Frame().bg.kwcPath:find('\\Alliance\\window',1,true)~=nil and V.Shell.Frame().rail.kwcPath:find('\\Alliance\\sidebar',1,true)~=nil)
H.Check('and rows repaint on their next update',setRow(1):find('podium_gold',1,true)~=nil)

-- the guild-branded Trogdor skin keeps its own art; bronze falls back to its own epic row
skin('trogdor')
local p3=setRow(3);local p1=setRow(1)
H.Check('trogdor skin keeps its own heraldry (no library art)',p1:find('WarRoomClassic',1,true)~=nil and p3:find('WarRoomClassic',1,true)~=nil and V.Shell.Frame().bg.kwcPath==nil)
skin('neutral')

-- library absent: flat fallback, no errors
K.TextureLibrary=nil;D.Art.rowLegendary={};D.Art.rowEpic={};D.Art.rowBronze={};V.Shell.Update()
H.Check('without the library rows fall back to flat fills',setRow(1)=='' and row.bg.kwcFlat~=nil)
H.Check('no Lua errors',#c.errors==0,tostring(c.errors[1]))

-- manifest integrity: every registered path exists on disk and is non-empty
K.TextureLibrary=TL
local missing,n=0,0
for theme,map in pairs(TL.assets) do for key,file in pairs(map) do
 n=n+1;local f=io.open('KeepersWarCommand/Media/WarRoom3/'..theme..'/'..file..'.tga','rb')
 if not f or f:seek('end')==0 then missing=missing+1 end;if f then f:close() end
end end
H.Check('all '..n..' registered texture files exist and are non-empty',n>=500 and missing==0,missing)
local noShared=0;for _,theme in ipairs({'Horde','Alliance'}) do for key in pairs(TL.assets[theme]) do if not TL.assets.Shared[key] then noShared=noShared+1 end end end
H.Check('every faction key has a Shared fallback',noShared==0)
os.exit(H.Summary('v3_textures') and 0 or 1)
