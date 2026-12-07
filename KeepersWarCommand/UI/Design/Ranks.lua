-- Blizzard PvP rank ladder R0-R14 for the leaderboard, dossiers and bounties.
-- Titles are shown only when the rank AND faction are known; nothing is guessed.
local K=KWC
local D=K.Design or {};K.Design=D
local Ranks={}
D.Ranks=Ranks

Ranks.MAX=14
Ranks.unranked='Unranked'
Ranks.titles={
 Horde={'Scout','Grunt','Sergeant','Senior Sergeant','First Sergeant','Stone Guard','Blood Guard','Legionnaire','Centurion','Champion','Lieutenant General','General','Warlord','High Warlord'},
 Alliance={'Private','Corporal','Sergeant','Master Sergeant','Sergeant Major','Knight','Knight-Lieutenant','Knight-Captain','Knight-Champion','Lieutenant Commander','Commander','Marshal','Field Marshal','Grand Marshal'},
}
-- The classic client's own rank insignia (the path Blizzard's PaperDoll uses). The files live in the
-- client's packed data, so they cannot be checked from disk; confirm in game after a reload.
Ranks.badgeArt=true
Ranks.badgePath='Interface\\PvPRankBadges\\PvPRank%02d'

-- Integer 0..14, or nil for anything else (nil, strings, fractions, out of range).
function Ranks.Normalize(value)
 local n=tonumber(value)
 if not n or n~=n or n%1~=0 or n<0 or n>Ranks.MAX then return nil end
 return n
end

function Ranks.Faction(faction)
 if faction=='Horde' or faction=='Alliance' then return faction end
end

-- "High Warlord", "Rank 14" (faction unknown), "Unranked" (R0) or nil (unknown rank).
function Ranks.Title(rank,faction)
 rank=Ranks.Normalize(rank)
 if rank==nil then return nil end
 if rank==0 then return Ranks.unranked end
 local list=Ranks.titles[Ranks.Faction(faction) or '']
 return list and list[rank] or ('Rank '..rank)
end

-- Short label for the badge itself: "R14", "R0", or "R?".
function Ranks.Label(rank)
 rank=Ranks.Normalize(rank)
 return rank and ('R'..rank) or 'R?'
end

function Ranks.BadgeTexture(rank)
 rank=Ranks.Normalize(rank)
 if not Ranks.badgeArt or not rank or rank<1 then return nil end
 return string.format(Ranks.badgePath,rank)
end
