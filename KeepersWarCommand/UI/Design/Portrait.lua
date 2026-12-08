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
 out.raceAtlas=rk and P.RaceAtlas(rk,sk or P.SexKey(P.unknownSexFace)) or nil
 out.raceCoords=(not out.raceAtlas) and P.raceArt and r and r.coords or nil
 return out
end

-- "Human Warrior", "Human", "Warrior" or "Unknown".
function P.Describe(race,class)
 local r=P.Resolve(race,class)
 if r.raceLabel and r.classLabel then return r.raceLabel..' '..r.classLabel end
 return r.raceLabel or r.classLabel or 'Unknown'
end

-- ---------------------------------------------------------------- shared helpers (V2 pages)
-- Paints race face, else class icon, onto a texture. Returns the kind painted
-- ('atlas'|'class') or nil when the identity is unknown (the caller keeps its own art).
function P.Apply(tex,race,class,sex)
 if not tex then return nil end
 local r=P.Resolve(race,class,sex)
 if r.raceAtlas and tex.SetAtlas then tex:SetTexCoord(0,1,0,1);tex:SetAtlas(r.raceAtlas);return 'atlas' end
 if r.classCoords then
  tex:SetTexture(P.classTexture);tex:SetTexCoord(r.classCoords[1],r.classCoords[2],r.classCoords[3],r.classCoords[4]);return 'class'
 end
 return nil
end

-- Identity of a guildmate (or the local player) by name: {race,class,sex,rank}, or nil.
-- Reads the verified guild profile and the live roster only; nothing is inferred and
-- nothing is written. The roster is cached for a few seconds because lists call this per row.
local cache={at=-1e9,byName={}}
local function short(name) return tostring(name or ''):match('^[^%-]+') or '' end
local function roster()
 local now=GetTime and GetTime() or 0
 if now-cache.at<5 and next(cache.byName) then return cache.byName end
 local out={}
 if GetNumGuildMembers and GetGuildRosterInfo then
  for i=1,GetNumGuildMembers() or 0 do
   local name,_,_,level,_,_,_,_,_,_,classFile=GetGuildRosterInfo(i)
   if name then
    local profile=K.Identity and K.Identity.Profile and K.Identity.Profile(name) or nil
    out[short(name):lower()]={race=profile and profile.race,class=(profile and profile.class) or classFile,sex=profile and profile.sex,rank=profile and profile.rank,level=tonumber(level)}
   end
  end
 end
 cache.at,cache.byName=now,out
 return out
end
local guidCache={}
function P.GUIDInfo(name)
 local guid=K.Identity and K.Identity.RosterGUID and K.Identity.RosterGUID(name)
 if not guid or type(GetPlayerInfoByGUID)~='function' then return nil end
 local now=GetTime and GetTime() or 0
 local c=guidCache[guid]
 if c and now-c.at<(c.v and 300 or 60) then return c.v end
 local ok,_,classFile,_,raceFile,sex=pcall(GetPlayerInfoByGUID,guid)
 local v
 local function clean(x) if type(x)=='string' and x~='' and not (issecretvalue and issecretvalue(x)) then return x end end
 if ok then
  local r,cl=clean(raceFile),clean(classFile)
  if r or cl then v={race=r,class=cl,sex=(sex==2 or sex==3) and sex or nil} end
 end
 guidCache[guid]={at=now,v=v}
 return v
end
function P.Identity(name)
 if not name or name=='' then return nil end
 local me=K.PvP and K.PvP.PlayerName and K.PvP.PlayerName()
 if me and short(me):lower()==short(name):lower() then
  local id=K.V3 and K.V3.Data and K.V3.Data.LocalIdentity and K.V3.Data.LocalIdentity()
  if id and (id.race or id.class) then return id end
 end
 local entry=roster()[short(name):lower()]
 if entry then
  -- A guildmate who has not shared a profile: ask the client itself (GetPlayerInfoByGUID on the roster GUID).
  -- Verified client data only; fields it does not return stay nil. PvP rank has no such source.
  if not (entry.race and entry.sex) then
   local info=P.GUIDInfo(name)
   if info then entry.race=entry.race or info.race;entry.class=entry.class or info.class;entry.sex=entry.sex or info.sex end
  end
 end
 return entry
end
-- Guildmate identity first, then verified enemy evidence. Never a guess.
function P.AnyIdentity(name)
 return P.Identity(name) or (K.EnemyIdentity and K.EnemyIdentity.Get(name))
  or (K.Identity and K.Identity.EnemyProfile and K.Identity.EnemyProfile(name)) or nil
end

-- ---------------------------------------------------------------- reusable portrait component
-- Race face with a small class-icon badge when BOTH are verified; the class icon alone or the
-- race face alone when only one is; and nothing but the caller's neutral original icon (or an
-- initial tile) when neither is. Sex is not stored, so the race face uses the default face.
function P.Build(parent,size,opts)
 opts=opts or {}
 local f=CreateFrame('Frame',nil,parent);f:SetSize(size,size)
 f.ring=f:CreateTexture(nil,'BACKGROUND');f.ring:SetAllPoints(f);f.ring:SetColorTexture(0.55,0.42,0.28,1)
 f.back=f:CreateTexture(nil,'BORDER');f.back:SetPoint('TOPLEFT',1,-1);f.back:SetPoint('BOTTOMRIGHT',-1,1);f.back:SetColorTexture(0.07,0.06,0.05,1)
 f.face=f:CreateTexture(nil,'ARTWORK');f.face:SetPoint('TOPLEFT',2,-2);f.face:SetPoint('BOTTOMRIGHT',-2,2)
 f.initial=f:CreateFontString(nil,'OVERLAY');f.initial:SetFont(_G.STANDARD_TEXT_FONT or 'Fonts\\FRIZQT__.TTF',math.max(10,math.floor(size*0.45)),'')
 f.initial:SetPoint('CENTER');f.initial:SetTextColor(0.66,0.6,0.52,1)
 local bs=math.max(12,math.floor(size*0.46))
 f.badge=CreateFrame('Frame',nil,f);f.badge:SetSize(bs,bs);f.badge:SetPoint('BOTTOMRIGHT',f,'BOTTOMRIGHT',3,-3);f.badge:SetFrameLevel(f:GetFrameLevel()+2)
 f.badge.ring=f.badge:CreateTexture(nil,'BACKGROUND');f.badge.ring:SetAllPoints(f.badge);f.badge.ring:SetColorTexture(0.55,0.42,0.28,1)
 f.badge.icon=f.badge:CreateTexture(nil,'ARTWORK');f.badge.icon:SetPoint('TOPLEFT',1,-1);f.badge.icon:SetPoint('BOTTOMRIGHT',-1,1)
 f.badge:Hide()
 -- Set(identity,name): returns 'both' | 'race' | 'class' | nil (unknown; nothing identity-like is shown).
 function f:Set(id,name)
  id=id or {}
  local r=P.Resolve(id.race,id.class,id.sex)
  local hasRace=(r.raceAtlas and self.face.SetAtlas) and true or false
  local hasClass=r.classCoords and true or false
  self.badge:Hide();self.initial:SetText('')
  local kind
  if hasRace then
   self.face:SetTexCoord(0,1,0,1);self.face:SetAtlas(r.raceAtlas);self.face:Show()
   if hasClass then
    self.badge.icon:SetTexture(P.classTexture);self.badge.icon:SetTexCoord(r.classCoords[1],r.classCoords[2],r.classCoords[3],r.classCoords[4])
    local c=r.classColor;if c then self.badge.ring:SetColorTexture(c[1],c[2],c[3],1) end
    self.badge:Show();kind='both'
   else kind='race' end
  elseif hasClass then
   self.face:SetTexture(P.classTexture);self.face:SetTexCoord(r.classCoords[1],r.classCoords[2],r.classCoords[3],r.classCoords[4]);self.face:Show();kind='class'
  else
   if opts.unknownIcon then
    -- Unknown identity: the caller's neutral native icon, never a guessed race or a letter tile.
    self.face:SetTexture(opts.unknownIcon);self.face:SetTexCoord(0.08,0.92,0.08,0.92);self.face:Show()
   else
    self.face:SetTexCoord(0,1,0,1);self.face:SetColorTexture(0.09,0.08,0.07,1)
    self.initial:SetText(name and ((K.Privacy and K.Privacy.Enabled and K.Privacy.Enabled()) and 'P' or tostring(name):sub(1,1):upper()) or '')
   end
  end
  self.kind=kind
  return kind
 end
 return f
end

-- Tooltip lines for a verified identity. Honest: unknown parts say so.
function P.Lines(id,level)
 id=id or {}
 local r=P.Resolve(id.race,id.class,id.sex)
 local out={}
 if r.raceLabel and r.classLabel then out[#out+1]=r.raceLabel..' '..r.classLabel
 elseif r.raceLabel then out[#out+1]=r.raceLabel;out[#out+1]='Class not verified'
 elseif r.classLabel then out[#out+1]=r.classLabel;out[#out+1]='Race not verified'
 else out[#out+1]='Race and class not verified' end
 -- A partial identity may still know the faction (from a unit) when it has no race: say so, never more.
 if not r.raceLabel and (id.faction=='Horde' or id.faction=='Alliance') then out[#out+1]=id.faction end
 level=tonumber(level or id.level)
 if level and level>0 then out[#out+1]='Level '..level end
 return out,r.classColor
end
