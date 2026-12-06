# KWC 3.0 UI framework (E7) — `K.Design`

Additive, isolated layer under `KeepersWarCommand/UI/Design/`. Nothing in the 2.0.8 UI, alerts, sync, Core or SavedVariables changes; pages adopt the framework in later tasks. Visual source of truth: `HYBRID_DIRECTION.md`, `ICONS_AND_RANKS_SPEC.md`, `TROGDOR_PACK_DIRECTION.md` and the concept PNGs.

| File | Purpose |
|---|---|
| `Tokens.lua` | Skins `neutral` (default for every guild) and `trogdor` (opt-in pack, existing Media art only), spacing/type scale, `PositionTier`, `PotTier`, `Number`, `Age` |
| `Ranks.lua` | Blizzard PvP ladder R0–R14, Horde and Alliance titles, `Unranked` for R0, never guesses a faction title |
| `Portrait.lua` | Race + class resolver (8 Classic races, 9 classes, aliases like Scourge), class colours, atlas coordinates. Unknown input stays unknown (`?`) |
| `Brand.lua` | `"<Guild> War Room"`, name sanitising, skin choice (Trogdor auto only for "Keepers of Trogdor", opt-in elsewhere), crest source: tabard → pack → shield |
| `Widgets.lua` | `NavList`, `ShellHeader`, `Crest`, `Portrait`, `RankBadge`, `LeaderRow`, `PlayerDetail`, `BountyPoster`, `BountyListRow`, `Layout.Grid` |

Every widget exposes a `state` table so tests and layout code can read what it displays.

## Data shapes
- Leader entry: `{name, race, class, sex, rank, faction, value (world HK), level}`; extra: `position`, `total`, `delta` passed to `PlayerDetail:Set`.
- Bounty: `{target, race, class, level, zone, seenAge (seconds), reward (free text), status}`. Poster frame tier comes from an explicit gold amount only (≥500g legendary, ≥100g epic, otherwise standard).
- Brand: `Brand.Resolve({guild, tabard, faction, skin})` or `Brand.Current(skinPref)`.

## Behaviour rules
- **Neutral renders with no texture at all.** The Trogdor pack only swaps in shipped `Media/WarRoomClassic` art through `D.Texture(key)`; `design_assets.lua` checks every path exists on disk.
- **Never guess:** unknown race/class/rank render as `?`/`R?`; no faction title without a known faction.
- **Round race faces (original implementation of a common client technique):** `Portrait.RaceAtlas` builds the client atlas name `raceicon128-<race>-<male|female>` and uses it only if `C_Texture.GetAtlasInfo` confirms it exists at runtime; otherwise it falls back to the legacy sheet (only if `raceArt`), then the two-letter abbreviation. Class badge sits bottom-right. `sex` is not stored by KWC yet (E8d); unknown sex shows `Portrait.unknownSexFace` (male) and reports `state.sexKnown=false`, set it to nil to show letters instead. No third-party art or code is shipped.
- **Feature flags until the in-game icon probe (E1b):** `Portrait.raceArt=false` (race shows its two-letter abbreviation), `Ranks.badgeArt=false`. Class art is on and uses the client's `CLASS_ICON_TCOORDS` when present.
- **Tabard crest** calls `SetLargeGuildTabardTextures('player', …)` under `pcall` and falls back to the shield. Unverified in WoW Forever.
- **No raid components.** The nav model omits Raids/spoils (owner scope change); every nav key is an existing registered page (tested).
- **No SavedVariables access, no event listeners.** Enforced by `design_assets.lua`.

## Adoption plan (needs Codex coordination on shared files)
1. E8a shell: `UI/WarRoom.lua` uses `Nav.Rows`/`NavList` and `ShellHeader`; keep Guild Hall tabs until E12 lands.
2. E8b leaderboard page: `LeaderRow` + `PlayerDetail`; needs member race/rank data (E8d: additive `KWID1` announce + `KWCDB.v3.members`).
3. E8c bounty page: `BountyPoster` board + `BountyListRow` list mode, pot ledger from the bounty proposal.
4. E8e tabard crest probe; E1b icon probe flips the two flags above.

## Tests
`bash tests/run_design.sh` (Lua 5.1 + LuaJIT): `design_core` 36, `design_widgets` 43, `design_assets` 6 checks; fixtures in `tests/fixtures/design_fixtures.lua`. Not yet in `run_all.sh` to avoid touching E0's file.

## Design reference: operational vs configuration surfaces (dev.5)

Owner-supplied direction, inspired by the general feel of native Warcraft addon settings; no third-party artwork or code is used, and KWC keeps its own military War Room identity.

- Operational pages (Leaderboards, Bounties, CTA, Records) and configuration pages (Settings, Alerts) are distinct but share one window frame, typography and component set.
- Settings: compact categorized navigation, clear section headings with one-line descriptions, native-style checkboxes, dropdowns and search, and no decorative border around individual controls.
- Alerts: organized by event, display behavior and sound; a simplified quick setup that only reads and writes existing preferences.
- Portraits are integrated circular character portraits; every list has a meaningful empty state.
- Sequencing: the leaderboard is the flagship and is accepted first. Settings and Alerts adopt these principles afterwards. No feature, permission, privacy or SavedVariables change is part of this direction.
