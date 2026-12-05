# KWC 3.0 — race+class icons, PvP rank titles (R0–R14), portrait bounties, guild crest

Owner direction (2026-12-05, annotated screenshot of concept 02): (1) the colour dots must be **race + class icons**; (2) rank titles must use **all Blizzard PvP ranks R14–R0**; (3) bounties need a **race + class portrait**; (4) the circled top-left crest is treated as the **guild's own crest** (my reading — please correct if you meant something else). Concepts 01–10 are regenerated (`design/KWC3/concepts/`; `10-ranks-and-icons.png` is the reference sheet). All art in concepts is placeholder; the specification below is what E8 implements.

## 1. Rank ladder (Classic honor ranks, shown by the subject's faction)
| R | Horde | Alliance |
|---|---|---|
| 14 | High Warlord | Grand Marshal |
| 13 | Warlord | Field Marshal |
| 12 | General | Marshal |
| 11 | Lieutenant General | Commander |
| 10 | Champion | Lieutenant Commander |
| 9 | Centurion | Knight-Champion |
| 8 | Legionnaire | Knight-Captain |
| 7 | Blood Guard | Knight-Lieutenant |
| 6 | Stone Guard | Knight |
| 5 | First Sergeant | Sergeant Major |
| 4 | Senior Sergeant | Master Sergeant |
| 3 | Sergeant | Sergeant |
| 2 | Grunt | Corporal |
| 1 | Scout | Private |
| 0 | **Unranked** (no game title) | **Unranked** |

- R0 has no Blizzard title. I use the label **"Unranked"** (string is a single constant; owner may prefer "Civilian").
- A guildmate's names come from the player's faction; an enemy's from the opposite faction. Strings are stored as a faction table, not localized from the game, so they do not depend on client APIs; the number is what comes from the game.
- Replaces the free-text "WARLORD OF TROGDOR" sub-line. Leaderboard **position** colouring (#1 fire, #2–3 arcane, #4–5 frost) stays; it communicates position, the badge+name communicate **rank**. No Trogdor wording in the base; the Trogdor pack may keep a "Warlords of Trogdor" plate.
- Rank is display information only. It is **self-reported** by each client and never used for permissions.

## 2. Race + class icon (component `RaceClassIcon`)
Sizes: s 20 (roster lists), m 34 (leaderboard rows, enemy lists), l 56 (dossier, poster, detail pane). Composition: round **race portrait** with ring + small square **class badge** bottom-right tinted by class colour. Fallbacks (never guess): unknown race → class icon only; unknown class → race only; both unknown → neutral silhouette. Tooltip: "Orc Warrior" and rank when known.

**Where the data comes from (verified in this repo)**
| Data | Today | Needed |
|---|---|---|
| Class for guildmates | stored from `GetGuildRosterInfo` (`Engine/Roster.lua`) | none |
| Race for guildmates | **not stored**; only `UnitRace('player')` for the map broadcast (`Engine/TacticalBroadcast.lua:31`) | each client reports its own race (+class, level, rank) in an additive sync field |
| PvP rank | **not read anywhere** | `UnitPVPRank('player')` → number; report via same field |
| Race/class/rank of enemies | not captured on sightings | capture at sighting time from target/mouseover/nameplate (`UnitRace`, `UnitClass`, `UnitPVPRank`) with secret-value guards; stored on the enemy/bounty record |
| Manual bounty with no seen target | n/a | optional race/class pickers in the New-bounty dialog, marked "entered by poster" |

**Textures (to verify in the 1.60.1 client; not assumed):** class icons `Interface\GLUES\CHARACTERCREATE\UI-CHARACTERCREATE-CLASSES` with `CLASS_ICON_TCOORDS`; race icons `Interface\GLUES\CHARACTERCREATE\UI-CHARACTERCREATE-RACES` (coords table) or `Interface\Icons\Achievement_Character_<Race>_<Gender>`; rank badges `Interface\PvPRankBadges\PvPRank01…14`. If any path is missing or taints, ship a small **original** fallback set (≈10 race glyphs + 14 rank chevrons, 64×64 TGA, ≤ 24 textures) — the concept `rk` chevrons and ring are the intended fallback look. Gender is not available for others, so race icons are gender-neutral.

## 3. Portrait bounties
Poster header = ring portrait (l) with class badge; name; "Human Warrior · 60"; rank line "R9 Knight-Champion" when known; last zone/age; reward. Detail pane repeats the large icon. Enemy lists (World PvP → Enemies) use the m icon. Same fallbacks apply; unknown shows the neutral silhouette plus "race/class not seen yet".

## 4. Guild crest (top-left and page plate)
Render the guild's own tabard (emblem, emblem colour, border, background) via the tabard APIs (`GetGuildTabardFiles` / `SetLargeGuildTabardTextures` — verify availability), falling back to the neutral shield with the faction tint. This is what "dynamic guild branding" shows instead of a fixed Trogdor crest. The Trogdor pack may still override with its painted crest for that guild only.

## 5. Protocol and storage impact (additive, 2.x-compatible by requirement)
- Extend the existing identity announce (`KWID1` 'I', already carries the sender's GUID and is roster-verified on receipt) with optional `race;class;rank;level`; **verify that a 2.0.8 peer ignores or tolerates extra fields** (test with the harness against the 2.0.8 parser) before relying on it; otherwise use a new optional message type, not a changed existing one.
- Store per guild partition: `KWCDB.v3.members[guid]={race,class,rank,level,at}`; stale after N days, labelled stale like HK values.
- No change to the HK leaderboard packets (`KWREC1`/PvP honor), so the flagship metric and 2.x interop are unaffected.
- Trust model: values are self-reported by the roster-verified sender; shown as such; no authorisation use.

## 6. New engineering tasks (added to the plan)
| ID | Task | Depends | Done when |
|---|---|---|---|
| E1b | `/kt probe icons`: prints presence of `UnitPVPRank`, `GetPVPRankInfo`, `GetGuildTabardFiles`, the three texture paths, and returns for the owner's own character; owner pastes output into #11 | — | owner-run in-game output posted; decides texture vs fallback |
| E8d | Member/enemy identity metadata (race/class/rank): capture, additive sync, storage, `RaceClassIcon` + `RankBadge` components, fallbacks, tests incl. 2.0.8 peer sim | E2, E3, E7, E1b | leaderboard, dossier and posters show icons/ranks; no Lua errors; 2.0.8 peer unaffected |
| E8e | Guild crest from tabard + neutral fallback | E5, E1b | crest shows guild tabard or fallback |

## 7. Open questions
1. R0 label: "Unranked" or "Civilian"?
2. Is the circled top-left element the guild crest (assumed), or something else?
3. Does WoW Forever 1.60.1 actually expose honor ranks (R1–R14) to addons? The code listens for `HONOR_XP_UPDATE` (an honor-*level* event) which suggests a different honor system may be in play. E1b answers this; if ranks are unavailable the rank line is hidden rather than faked.
