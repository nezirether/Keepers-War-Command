-- KWC 3.0 Records page: game death statistics ranked across the guild.
-- Only members whose shared figures arrived are listed; silence is never shown
-- as zero. Per-member death logs, coordinates and why a figure is missing stay
-- on the 2.0 page (one click away).
local K=KWC
local V=K.V3 or {};K.V3=V
local D=K.Design
local Pg=V.Pages
local VIEWS={lifetime='lifetime',nonBG='nonBG',battleground='battleground',pvp='pvp'}
local NOTE={
 lifetime='Total deaths recorded by WoW Forever, including battlegrounds, PvE and environmental deaths.',
 nonBG='Lifetime total minus battleground deaths. Includes PvE and environmental deaths.',
 battleground='Battleground deaths from the game Statistics.',
 pvp='Player-versus-player deaths from the game Statistics.',
}
Pg.Records=Pg.ListPage{key='records',
 tabs={{'lifetime','Lifetime',110},{'nonBG','Non-BG',100},{'battleground','Battlegrounds',130},{'pvp','PvP deaths',120}},
 handoff={label='Death logs (2.0)',page='records'},
 note=function(tab) return (NOTE[tab] or '')..' Members who have not shared are not listed.' end,
 rows=function(tab,query)
  local G=K.GuildRecords
  if not (G and G.DeathRankings) then return {} end
  local out={}
  local q=query~='' and query:lower() or nil
  for i,r in ipairs(G.DeathRankings(VIEWS[tab] or 'lifetime')) do
   local name=r.display or r.name
   if not q or tostring(name):lower():find(q,1,true) then
    out[#out+1]={tag='#'..i,title=tostring(name),sub=r.self and 'You' or 'Shared by this guildmate',meta=D.Number(r.value),mine=r.self and true or false}
   end
  end
  return out
 end,
 empty=function(tab,query)
  if query~='' then return 'No guildmate matches that search.' end
  return 'No death figures received yet. Guildmates appear once they share Guild Records; turn on your own sharing in Settings.'
 end}
