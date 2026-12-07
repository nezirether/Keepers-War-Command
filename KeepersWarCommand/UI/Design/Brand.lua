-- Dynamic guild branding: "<Guild> War Room", skin choice and crest source.
-- Reads only the player's own guild through guarded API calls. Nothing is
-- stored; a future settings key may override the skin ('auto','neutral','trogdor').
local K=KWC
local D=K.Design or {};K.Design=D
local B={}
D.Brand=B

B.trogdorGuild='Keepers of Trogdor'
B.maxName=32

-- Display-safe guild name: strips colour/texture/link escapes and control
-- characters, collapses spaces, trims and limits length. Returns nil if empty.
function B.Sanitize(name)
 if type(name)~='string' then return nil end
 name=name:gsub('|c%x%x%x%x%x%x%x%x',''):gsub('|r',''):gsub('|T.-|t',''):gsub('|H.-|h(.-)|h','%1')
 name=name:gsub('|','')
 name=name:gsub('[%c]',' '):gsub('%s+',' '):gsub('^%s+',''):gsub('%s+$','')
 if name=='' then return nil end
 if #name>B.maxName then name=name:sub(1,B.maxName):gsub('%s+$','') end
 return name
end

local function validTabard(t)
 if type(t)~='table' then return false end
 for i=1,6 do if type(t[i])=='string' and t[i]~='' then return true end end
 return false
end

-- input: {guild=, tabard={6 files}, faction=, skin='auto'|'neutral'|'trogdor'}
function B.Resolve(input)
 input=input or {}
 local guild=B.Sanitize(input.guild)
 local pref=input.skin
 local skin='neutral'
 if pref=='trogdor' then skin='trogdor'
 end -- guild art is opt-in configuration only; no guild name selects it automatically
 local crest
 if validTabard(input.tabard) then crest={kind='tabard',files=input.tabard}
 elseif skin=='trogdor' then crest={kind='pack'}
 else crest={kind='shield',faction=input.faction=='Horde' and 'Horde' or input.faction=='Alliance' and 'Alliance' or nil} end
 return {
  guild=guild,title=guild and (guild..' War Room') or 'War Room',
  heading=guild or 'War Room',skin=skin,crest=crest,faction=input.faction,
 }
end

local function try(fn,...)
 if type(fn)~='function' then return nil end
 local ok,a=pcall(fn,...)
 if ok then return a end
end

-- Resolve from the live client. Safe when the player is unguilded or an API is missing.
function B.Current(skinPref)
 local guild=try(_G.GetGuildInfo,'player')
 local tabard
 if type(_G.GetGuildTabardFiles)=='function' then
  local ok,a,b,c,d,e,f=pcall(_G.GetGuildTabardFiles)
  if ok then tabard={a,b,c,d,e,f} end
 end
 return B.Resolve({guild=guild,tabard=tabard,faction=try(_G.UnitFactionGroup,'player'),skin=skinPref})
end

-- Apply the resolved skin to the design registry.
function B.Apply(skinPref)
 local brand=B.Current(skinPref)
 D.SetSkin(brand.skin)
 return brand
end
