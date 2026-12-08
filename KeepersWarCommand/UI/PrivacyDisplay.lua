-- Streamer Mode display boundary for the interface. Every helper returns its
-- input unchanged while K.Privacy.Enabled() is false (the default). Canonical
-- values stay untouched for lookups, search, history, permissions and sync; only
-- the strings handed to a FontString, tooltip, toast or chat notice go through here.
local K=KWC
local D={};K.PrivacyDisplay=D

function D.Concealed() return K.Privacy~=nil and K.Privacy.Enabled~=nil and K.Privacy.Enabled()==true end

-- Player name (realm dropped so one person keeps one alias on every page).
function D.Who(name)
 if not D.Concealed() or type(name)~='string' or name=='' then return name end
 return K.Privacy.DisplayName(name:match('^[^-]+') or name)
end
-- Zone, coordinates or any visible location text.
function D.Where(value)
 if not D.Concealed() then return value end
 return K.Privacy.DisplayLocation(value)
end
-- Replace known canonical names / location strings inside an already-composed string.
function D.Scrub(text,names,zones)
 if type(text)~='string' or text=='' or not D.Concealed() then return text end
 local function sweep(list,shownOf)
  local items,seen={},{}
  for _,n in ipairs(list or {}) do
   if type(n)=='string' and n~='' then
    for _,v in ipairs({n,n:match('^[^-]+') or n}) do
     if v~='' and not seen[v:lower()] then seen[v:lower()]=true;items[#items+1]=v end
    end
   end
  end
  table.sort(items,function(x,y) return #x>#y end)
  for _,n in ipairs(items) do
   local shown,lower,at,out=shownOf(n),text:lower(),1,{}
   while true do
    local a,b=lower:find(n:lower(),at,true)
    if not a then out[#out+1]=text:sub(at);break end
    out[#out+1]=text:sub(at,a-1)..shown;at=b+1
   end
   text=table.concat(out)
  end
 end
 sweep(zones,function(z) return K.Privacy.DisplayLocation(z) end)
 sweep(names,function(n) return D.Who(n) end)
 return text
end

-- Chat notice with typed names/locations. Falls back to plain K.Say when not concealed.
function D.Say(message,names,zones)
 return K.Say(D.Scrub(message,names,zones))
end
-- The local player's own character is a player name too.
function D.OwnNames()
 local out={}
 if UnitName then local ok,n=pcall(UnitName,'player');if ok and type(n)=='string' and not (issecretvalue and issecretvalue(n)) then out[#out+1]=n end end
 if K.LocalGuildMember then local ok,n=pcall(K.LocalGuildMember);if ok and type(n)=='string' then out[#out+1]=n end end
 return out
end
