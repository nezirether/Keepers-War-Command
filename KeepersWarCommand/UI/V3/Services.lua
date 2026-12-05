-- KWC 3.0 Guild Services page: who can craft what, from the professions
-- guildmates chose to share. Recipe search is a second tab; the full recipe
-- browser stays on the 2.0 page.
local K=KWC
local V=K.V3 or {};K.V3=V
local Pg=V.Pages

local function entries(mode,query)
 local G=K.GuildServices
 local db=G and G.Context and G.Context()
 local out={}
 if not db or type(db.characters)~='table' then return out end
 local q=query~='' and query:lower() or nil
 for actor,record in pairs(db.characters) do
  local member,_,online=K.CurrentGuildMember(actor)
  if member then
   for prof,p in pairs(record.professions or {}) do
    local labels={}
    for _,recipe in ipairs(p.recipes or {}) do
     local ok,name,item=pcall(G.RecipeNames,recipe)
     labels[#labels+1]=ok and (item and item~=name and (name..' / '..item) or name) or 'Recipe '..tostring(recipe.id)
    end
    local who=V.Data.short(actor)
    local row={actor=who,prof=prof,rank=p.rank,online=online,recipes=labels}
    if mode=='CRAFT' then
     if not q or (who..' '..prof..' '..table.concat(labels,' ')):lower():find(q,1,true) then out[#out+1]=row end
    else
     for _,label in ipairs(labels) do
      if not q or (who..' '..prof..' '..label):lower():find(q,1,true) then out[#out+1]={actor=who,prof=prof,rank=p.rank,online=online,recipe=label} end
     end
    end
   end
  end
 end
 table.sort(out,function(a,b)
  if (a.online and 1 or 0)~=(b.online and 1 or 0) then return a.online and true or false end
  if a.actor~=b.actor then return a.actor<b.actor end
  if a.prof~=b.prof then return a.prof<b.prof end
  return (a.recipe or '')<(b.recipe or '')
 end)
 return out
end

Pg.Services=Pg.ListPage{key='services',
 tabs={{'CRAFT','Crafters',110},{'RECIPE','Recipes',110}},
 handoff={label='Recipe browser (2.0)',page='services'},
 note=function(tab) return tab=='CRAFT' and 'Guildmates who share their professions. Online crafters first.' or 'Search shared recipes by name, profession or crafter.' end,
 rows=function(tab,query)
  local out={}
  for _,r in ipairs(entries(tab,query)) do
   local state=r.online==true and 'Online' or r.online==false and 'Offline' or 'Status unknown'
   if r.recipe then out[#out+1]={tag='',title=r.recipe,sub=r.actor..' · '..r.prof,meta=state}
   else
    local n=#r.recipes
    out[#out+1]={tag='',title=r.actor..' · '..r.prof,sub=n>0 and (r.recipes[1]..(n>1 and ('  +'..(n-1)..' more') or '')) or 'No recipes shared',
     meta=(r.rank and r.rank>=0 and ('Skill '..r.rank) or 'Skill unknown')..' · '..state}
   end
  end
  return out
 end,
 empty=function(tab,query)
  if query~='' then return 'Nothing matches that search.' end
  return 'No professions shared yet. Guildmates appear once they share their professions; turn yours on in Settings.'
 end}
