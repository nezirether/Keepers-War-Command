-- KWC 3.0 design tokens: one neutral skin for every guild and an opt-in Trogdor
-- appearance pack built from the existing Warcraft-style textures in Media/.
-- Pure data plus a tiny skin registry. No SavedVariables are read or written.
local K=KWC
local D=K.Design or {}
K.Design=D
D.MEDIA='Interface\\AddOns\\KeepersWarCommand\\Media\\'

local function hex(h,a)
 h=tostring(h):gsub('#','')
 return {tonumber(h:sub(1,2),16)/255,tonumber(h:sub(3,4),16)/255,tonumber(h:sub(5,6),16)/255,a or 1}
end
D.Hex=hex

-- Layout and type scale (pixels).
D.space={xs=4,sm=8,md=12,lg=16,xl=24}
D.type={display=24,title=21,section=16,body=13,small=12,kicker=11,rank=11,number=17,numberLarge=23}
D.size={navWidth=190,rowHeight=46,rowHeightTop=60,posterW=142,posterH=232,detailMin=250,portrait={s=20,m=34,l=56,r=40}}

-- Colours sampled from the KWC 2.0.8 War Room (see docs/kwc3/HYBRID_DIRECTION.md).
local neutral={
 id='neutral',label='Neutral (all guilds)',
 colors={
  base=hex('17130F'),panel=hex('0F0C0A'),row=hex('252221'),rowEdge=hex('3A332E'),frame=hex('2F1E00'),
  selected=hex('601F1C'),button=hex('592E28'),wood=hex('A67846'),woodText=hex('2A1A08'),
  gold=hex('F2CA7E'),goldDim=hex('A8741F'),text=hex('F2E8D5'),muted=hex('B3A58A'),faint=hex('7A705F'),
  parchment=hex('D9C48F'),ink=hex('3B1B10'),danger=hex('D8574A'),success=hex('4FA84F'),warning=hex('E0A030'),warn=hex('E0A030'),
  trim=hex('6E5424'),
 },
 -- Leaderboard position tiers. bg/edge are flat fills used when no texture is present.
 tiers={
  -- Flat fallbacks (no library art): coherent gold / silver / bronze, quiet ordinary rows.
  legendary={bg=hex('33270F'),edge=hex('C9A13A'),accent=hex('FFC83D')},
  epic={bg=hex('2A2E34'),edge=hex('9AA4B2'),accent=hex('D5DBE3')},
  bronze={bg=hex('33200F'),edge=hex('A8683A'),accent=hex('DB8F52')},
  elite={bg=hex('221E1B'),edge=hex('3A332E'),accent=hex('B3A58A')},
  standard={bg=hex('1E1B18'),edge=hex('322C27'),accent=hex('B3A58A')},
 },
 textures={},
}

local M=D.MEDIA..'WarRoomClassic\\'
local trogdor={
 id='trogdor',label='Keepers of Trogdor',
 colors=setmetatable({selected=hex('601F1C')},{__index=neutral.colors}),
 tiers=neutral.tiers,
 -- Every path below already ships in 2.0.8. Missing files only lose decoration.
 textures={
  headerLeaderboards=M..'Header_Leaderboards.tga',headerBounty=M..'Header_Bounty.tga',
  headerDashboard=M..'Header_Dashboard.tga',headerCTA=M..'Header_CTA.tga',
  navActive=M..'ClassicNavActive.tga',navHover=M..'ClassicNavHover.tga',tableHeader=M..'ClassicTableHeader.tga',
  rowLegendary=M..'WorldPvP\\Row_Legendary.tga',rowEpic=M..'WorldPvP\\Row_Epic.tga',
  rowElite=M..'WorldPvP\\Row_Elite.tga',rowStandard=M..'WorldPvP\\Row_Standard.tga',
  emblemLegendary=M..'WorldPvP\\Emblem_Legendary.tga',emblemEpic=M..'WorldPvP\\Emblem_Epic.tga',emblemElite=M..'WorldPvP\\Emblem_Elite.tga',
  frameLegendary=M..'Bounty_Legendary.tga',frameEpic=M..'Bounty_Epic.tga',frameStandard=M..'Bounty_Standard.tga',
  buttonPrimary=M..'ConceptPrimaryNormal.tga',buttonSecondary=M..'ConceptSecondaryNormal.tga',
  cornerTL=M..'ConceptCornerTL.tga',cornerTR=M..'ConceptCornerTR.tga',cornerBL=M..'ConceptCornerBL.tga',cornerBR=M..'ConceptCornerBR.tga',
  crest=M..'Crest_SmallMark.tga',crestBanner=M..'Crest_Banner.tga',
 },
}

D.skins={neutral=neutral,trogdor=trogdor}
D.defaultSkin='neutral'
local active=neutral
local listeners={}

function D.Skin(id) return D.skins[id] or neutral end
function D.ActiveSkin() return active end
function D.SetSkin(id)
 local skin=D.skins[id]
 if not skin then return false end
 if skin==active then return true end
 active=skin
 for fn in pairs(listeners) do pcall(fn,skin) end
 return true
end
-- Register a repaint callback (kept for the session; frames are never freed in WoW).
function D.OnSkinChange(owner,fn) listeners[fn]=owner or true;return fn end
function D.Color(role) return active.colors[role] or neutral.colors[role] or neutral.colors.text end
-- Faction-aware library art (K.TextureLibrary) backs skins that ship no art of
-- their own (the neutral guild skin). A skin with its own textures keeps them.
local LIBRARY={rowLegendary='rank_gold',rowEpic='rank_silver',rowBronze='rank_bronze',rowElite='row_normal',
 rowStandard='row_normal',navActive='button_selected',navHover='button_hover',buttonPrimary='primary_normal',
 buttonSecondary='button_normal',tableHeader='header',windowBg='window',railBg='sidebar',panelBg='panel',titleBar='header'}
-- Original WarRoom3 component art (KeepersWarCommand/Media/WarRoom3/{Horde,Alliance,Shared}/<name>.tga).
-- D.Art lists a file only after it has been converted, validated and registered, so an empty entry means
-- the widget keeps its flat fallback. Faction folders win over Shared; this never reads the provisional pack.
D.WR3Root='Interface\\AddOns\\KeepersWarCommand\\Media\\WarRoom3\\'
D.Art={frameEdge={},frameCorner={},titleBar={},railCloth={},navActive={},rowLegendary={},rowEpic={},rowBronze={},
 portraitRing={},buttonPrimary={},buttonSecondary={}}
D.Art.frameEdge.Shared='frame_edge';D.Art.frameCorner.Shared='frame_corner'
D.Art.portraitRing.Shared='portrait_ring'
D.Art.titleBar.Horde='title_bar';D.Art.titleBar.Alliance='title_bar'
D.Art.railCloth.Horde='rail_cloth';D.Art.railCloth.Alliance='rail_cloth'
D.Art.navActive.Horde='nav_active';D.Art.navActive.Alliance='nav_active'
D.Art.rowLegendary.Shared='podium_gold';D.Art.rowEpic.Shared='podium_silver';D.Art.rowBronze.Shared='podium_bronze'
D.Art.buttonPrimary.Shared='button_primary'
local function faction()
 local lib=KWC and KWC.TextureLibrary
 local f=lib and lib.Faction and lib.Faction() or nil
 if f=='Horde' or f=='Alliance' then return f end
end
function D.ArtPath(key)
 local lib=KWC and KWC.TextureLibrary
 if lib and lib.disabled then return nil end -- /kt visual art: native/flat comparison turns original art off too
 local reg=D.Art[key]
 if not reg or next(active.textures)~=nil then return nil end -- a skin that ships its own art set keeps it
 local f=faction()
 local name=(f and reg[f]) or reg.Shared
 if not name then return nil end
 return D.WR3Root..((f and reg[f]) and f or 'Shared')..'\\'..name..'.tga'
end
function D.Texture(key)
 local own=active.textures[key]
 if own then return own end
 local art=D.ArtPath(key)
 if art then return art end
 if next(active.textures)==nil and LIBRARY[key] then
  local lib=KWC and KWC.TextureLibrary
  return lib and lib.Path(LIBRARY[key]) or nil
 end
end
-- Re-run every registered painter (faction change, world entry).
function D.Repaint() for fn in pairs(listeners) do pcall(fn,active) end end
function D.Tier(tier) return active.tiers[tier] or neutral.tiers.standard end

-- Leaderboard position -> tier (matches the approved concepts).
function D.PositionTier(position)
 position=tonumber(position)
 if not position or position<1 then return 'standard' end
 if position==1 then return 'legendary' end
 if position<=3 then return 'epic' end
 if position<=5 then return 'elite' end
 return 'standard'
end

-- Bounty reward -> poster frame tier. Rewards are free text, so only an explicit
-- gold amount ("500g", "1,200 gold") is read; anything else stays standard
-- rather than guessing.
function D.PotTier(reward)
 local text=tostring(reward or ''):lower():gsub(',','')
 local n=text:match('(%d+%.?%d*)%s*g')
 n=tonumber(n)
 if not n then return 'standard' end
 if n>=500 then return 'legendary' end
 if n>=100 then return 'epic' end
 return 'standard'
end

function D.Number(n)
 n=tonumber(n)
 if not n then return '—' end
 local s=tostring(math.floor(n+0.5))
 local sign='';if s:sub(1,1)=='-' then sign='-';s=s:sub(2) end
 local out=s:reverse():gsub('(%d%d%d)','%1,'):reverse()
 if out:sub(1,1)==',' then out=out:sub(2) end
 return sign..out
end

function D.Age(seconds)
 seconds=tonumber(seconds)
 if not seconds or seconds<0 then return '—' end
 if seconds<60 then return math.floor(seconds)..'s' end
 if seconds<3600 then return math.floor(seconds/60)..'m' end
 if seconds<86400 then return math.floor(seconds/3600)..'h' end
 return math.floor(seconds/86400)..'d'
end
