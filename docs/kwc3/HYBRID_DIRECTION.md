# KWC 3.0 hybrid direction (supersedes the v1 palette in PHASE2_VISUAL_SPEC §3.1)

Owner direction (2026-12-05): "a mixture of what you've come up with and this" — the owner supplied two real KWC 2.0.8 in-game screenshots (Leaderboards, Bounty Board). The in-game screenshots are not committed; observations are below. Concepts `design/KWC3/concepts/*.png` are regenerated from `build_concepts.py` on this basis.

## 1. What KWC 2.0.8 does well (keep)
| Element | Observed | Decision |
|---|---|---|
| Chrome | Near-black panel (`#070707`), dark-bronze frame (`#2F1E00`) with bright gold corner ornaments, square gold close button | **Keep** frame + ornaments; ornament art becomes theme-pack art (Trogdor dragons) with a neutral ornament for other guilds |
| Brand block | Crest + small guild line over large "War Room" | **Keep**; text is the detected guild name (dynamic) |
| Page plate | Painted header plate with page title + one-line subtitle | **Keep**; neutral plate for non-Trogdor guilds |
| Navigation | Three labelled groups (WAR ROOM / GUILD SUPPORT / ADVANCED), icons, crimson selected item, live count (Bounty Board 21) | **Keep**; flagship items (Leaderboards, World PvP, Bounty Board) get a taller row; Dashboard first |
| Selected / primary colour | Crimson (`#601F1C` selected row, `#592E28` buttons, gold border) | **Adopt as the primary accent** instead of my v1 gold-tab styling |
| List header | Brown wood-plank bar (`#A67846`) with title and `1–5 / 111 ‹ ›` pager | **Keep** as the standard list header component |
| Leaderboard rows | Tiered painted rows: fire/gold #1, arcane purple #2-3, frost blue #4-5, crown badge, rank, name, "WARLORD OF TROGDOR", large count | **Keep** the tier system; art stays Trogdor pack, neutral guilds get faction-heraldry rows |
| Row list | Charcoal rows (`#252221`) with alternating tone | **Keep** |

## 2. What to improve (from my v1 + competitor study)
1. **Leaderboard shows only 5 rows** because two stacked hero banners (page plate + "World PvP Leaderboard / Warlords of Trogdor" banner) consume the height. Remove the second banner (keep the plate), fold the "Warlords" label into the tier row sub-line → **8+ rows visible** at 1000×640.
2. **No detail view.** Add the split detail pane (stat strip, progress to next title, last seen, streak, nemesis, Lately feed, Post bounty / Watch).
3. **Bounty Board is a plain list** with an empty Reward column ("-") and an unexplained "Hunt" tag. Add a **Board (posters) / List** toggle; Board is the flagship default; List keeps the existing dense table. Structured reward + **pot ledger**; "Hunt"/status becomes a labelled badge.
4. Sort/filters: sortable columns and Active/Closed/All remain; add Sort control.
5. Dashboard as the first nav item with the Call-to-Arms hero, standing, top bounties, war log.
6. Letters inbox + held-in-combat toast for non-urgent news (competitor pattern, adapted).
7. Guild-independent: no "Trogdor" literal in base art or text; Trogdor art remains available as an opt-in pack, auto-enabled only for the guild "Keepers of Trogdor".

## 3. Updated tokens (replace PHASE2_VISUAL_SPEC §3.1 colours)
Sampled from the 2.0.8 screenshots (approximate, pixel sampled; confirm against the Lua constants during E7):
```lua
color = {
 void={0.027,0.027,0.027},      -- #070707 window/panel
 raised={0.145,0.133,0.129},    -- #252221 rows
 frame={0.184,0.118,0,},        -- #2F1E00 frame
 crimson={0.376,0.122,0.110},   -- #601F1C selected row / active
 crimsonHi={0.549,0.165,0.145}, -- #8C2A25 gradient top / hover
 crimsonBtn={0.349,0.180,0.157},-- #592E28 button base
 wood={0.651,0.471,0.275},      -- #A67846 list header bar
 gold={0.949,0.792,0.494},      -- #F2CA7E ornaments / emphasis
 goldDeep={0.847,0.659,0.271},  -- #D8A845 borders
 parchment={0.914,0.863,0.737}, paper={0.851,0.780,0.604}, -- posters only
 tier1={1,0.784,0.239}, tier2={0.690,0.486,1}, tier3={0.435,0.706,1},
 ok={0.369,0.608,0.290}, warn={0.878,0.627,0.188}, danger={0.753,0.224,0.169},
}
```
Faction accent (Horde red / Alliance blue) tints only the crest and plate emblem, never the selection colour, so crimson stays the consistent interactive colour.

## 4. Implementation notes for E5/E7/E8
- Reuse the existing 2.0.8 frame, ornament, plate, nav and tier-row textures unchanged for the Trogdor pack; E7 adds neutral equivalents (frame corner, plate, tier rows) rather than altering the old ones.
- Wood list header and the pager become one reusable `ListHeader` component (title, range text, prev/next).
- Poster board is additive: a view mode of the existing Bounty page; the 2.0.8 list view stays for rollback and for dense use.
- No change to sync or SavedVariables from this direction.
