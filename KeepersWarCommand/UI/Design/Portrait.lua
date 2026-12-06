-- Race + class identity data for portraits. Pure resolver: it never invents a
-- race or class. Unknown input resolves to nil fields and a "?" abbreviation.
local K=KWC
local D=K.Design or {};K.Design=D
local P={}
D.Portrait=P

P.classTexture='Interface\\Glues\\CharacterCreate\\UI-CharacterCreate-Classes'
P.raceTexture='Interface\\Glues\\CharacterCreate\\UI-CharacterCreate-Races'
-- Class icons are long-standing in the client. Round race faces come from the
-- client's own atlas (checked at runtime, so a missing atlas just falls back).
-- The legacy sheet is only used when raceArt is switched on by the icon probe.
P.classArt=true
P.raceArt=false
P.raceAtlas=true
-- Race faces are per-sex. KWC does not store sex yet (E8d), so an unknown sex
-- shows the male face and reports state.sexKnown=false; set nil to show the
-- letter fallback instead.
P.unknownSexFace='male'
-- Race-face source: 'auto' (client atlas when present), 'atlas', 'temp' (client
-- TemporaryPortrait files), 'sheet' (legacy races sheet). /kt visual cycles it.
P.source='auto'
P.sources={'auto','atlas','temp','sheet'}
local tempRace={NightElf='NightElf',Undead='Scourge'}
function P.TempPath(raceKey,sexKey)
 if not (raceKey and sexKey) then return nil end
 return 'Interface\\CharacterFrame\\TemporaryPortrait-'..(sexKey=='female' and 'Female' or 'Male')..'-'..(tempRace[raceKey] or raceKey)
end
local atlasRace={NightElf='nightelf'}

-- key -> {label, abbr, faction, coords (male atlas cell)}
P.races={
 Human={label='Human',abbr='Hu',faction='Alliance',coords={0,0.25,0,0.25}},
 Dwarf={label='Dwarf',abbr='Dw',faction='Alliance',coords={0.25,0.5,0,0.25}},
 Gnome={label='Gnome',abbr='Gn',faction='Alliance',coords={0.5,0.75,0,0.25}},
 NightElf={label='Night Elf',abbr='NE',faction='Alliance',coords={0.75,1,0,0.25}},
 Tauren={label='Tauren',abbr='Ta',faction='Horde',coords={0,0.25,0.25,0.5}},
 Undead={label='Undead',abbr='Ud',faction='Horde',coords={0.25,0.5,0.25,0.5}},
 Troll={label='Troll',abbr='Tr',faction='Horde',coords={0.5,0.75,0.25,0.5}},
 Orc={label='Orc',abbr='Or',faction='Horde',coords={0.75,1,0.25,0.5}},
}
local aliases={scourge='Undead',forsaken='Undead',undead='Undead',nightelf='NightElf',night_elf='NightElf'}

P.classes={
 WARRIOR={label='Warrior',abbr='W',color={0.78,0.61,0.43,1},coords={0,0.25,0,0.25}},
 MAGE={label='Mage',abbr='M',color={0.41,0.80,0.94,1},coords={0.25,0.5,0,0.25}},
 ROGUE={label='Rogue',abbr='R',color={1,0.96,0.41,1},coords={0.5,0.75,0,0.25}},
 DRUID={label='Druid',abbr='D',color={1,0.49,0.04,1},coords={0.75,1,0,0.25}},
 HUNTER={label='Hunter',abbr='H',color={0.67,0.83,0.45,1},coords={0,0.25,0.25,0.5}},
 SHAMAN={label='Shaman',abbr='S',color={0,0.44,0.87,1},coords={0.25,0.5,0.25,0.5}},
 PRIEST={label='Priest',abbr='P',color={1,1,1,1},coords={0.5,0.75,0.25,0.5}},
 WARLOCK={label='Warlock',abbr='Wl',color={0.58,0.51,0.79,1},coords={0.75,1,0.25,0.5}},
 PALADIN={label='Paladin',abbr='Pa',color={0.96,0.55,0.73,1},coords={0,0.25,0.5,0.75}},
}

local function squash(value) return tostring(value or ''):lower():gsub('[%s%-_]','') end

-- Accepts a token ("NightElf"), an English name ("Night Elf") or "Scourge".
function P.RaceKey(race)
 local s=squash(race)
 if s=='' then return nil end
 if aliases[s] then return aliases[s] end
 for key in pairs(P.races) do if squash(key)==s or squash(P.races[key].label)==s then return key end end
end

function P.ClassKey(class)
 local s=tostring(class or ''):upper():gsub('[%s%-_]','')
 if s=='' then return nil end
 if P.classes[s] then return s end
 for key,info in pairs(P.classes) do if info.label:upper()==s then return key end end
end

-- 2/'male'/'m' -> 'male', 3/'female'/'f' -> 'female'; anything else -> nil.
function P.SexKey(sex)
 local s=tostring(sex or ''):lower()
 if s=='2' or s=='male' or s=='m' then return 'male' end
 if s=='3' or s=='female' or s=='f' then return 'female' end
end

local function atlasExists(name)
 local api=_G.C_Texture
 if not (api and api.GetAtlasInfo) then return false end
 local ok,info=pcall(api.GetAtlasInfo,name)
 return ok and info~=nil and info~=false
end

-- Atlas name for a race face, or nil when the client does not ship it.
function P.RaceAtlas(raceKey,sexKey)
 if not (P.raceAtlas and raceKey and sexKey) then return nil end
 local name='raceicon128-'..(atlasRace[raceKey] or raceKey:lower())..'-'..sexKey
 if atlasExists(name) then return name end
end

-- Returns a plain table; fields are nil when the input is unknown.
function P.Resolve(race,class,sex)
 local rk,ck=P.RaceKey(race),P.ClassKey(class)
 local r,c=rk and P.races[rk],ck and P.classes[ck]
 local out={race=rk,class=ck,
  raceLabel=r and r.label,classLabel=c and c.label,
  raceAbbr=r and r.abbr or '?',classAbbr=c and c.abbr or '?',
  faction=r and r.faction,classColor=c and c.color,
  complete=(rk and ck) and true or false}
 -- Prefer the client's own class atlas table when present.
 local tc=ck and _G.CLASS_ICON_TCOORDS and _G.CLASS_ICON_TCOORDS[ck]
 out.classCoords=P.classArt and ck and (tc and {tc[1],tc[2],tc[3],tc[4]} or c.coords) or nil
 local sk=P.SexKey(sex)
 out.sexKnown=sk~=nil
 local face=sk or P.SexKey(P.unknownSexFace)
 local src=P.source
 if src=='auto' or src=='atlas' then out.raceAtlas=rk and P.RaceAtlas(rk,face) or nil end
 if src=='temp' or (src=='auto' and rk and not out.raceAtlas) then out.raceTemp=P.TempPath(rk,face) end
 out.raceCoords=(not out.raceAtlas and not out.raceTemp and (P.raceArt or src=='sheet') and r) and r.coords or nil
 return out
end

-- "Human Warrior", "Human", "Warrior" or "Unknown".
function P.Describe(race,class)
 local r=P.Resolve(race,class)
 if r.raceLabel and r.classLabel then return r.raceLabel..' '..r.classLabel end
 return r.raceLabel or r.classLabel or 'Unknown'
end
