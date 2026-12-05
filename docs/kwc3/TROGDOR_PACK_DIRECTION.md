# KWC 3.0 — Trogdor pack direction ("Trogdor look + new feel")

Status: concept. Images are rendered from HTML using the **real 2.0.8 textures already in `KeepersWarCommand/Media/`**; they are not in-game screenshots.

## Owner decisions recorded
| Decision | Value |
|---|---|
| Direction | Keep the Trogdor art look; adopt the new 3.0 layout and feel |
| Top-left circle | The **guild's tabard design** (`GetGuildTabardFiles` / `SetLargeGuildTabardTextures`, still unverified in Forever). Fallback: `Crest_SmallMark` (Trogdor pack) or a neutral shield |
| Rank R0 label | **"Unranked"** (default; owner had no preference) |
| In-game probe (E1b) | Owner cannot run it — another tester is needed |
| Trogdor pack | Opt-in; auto-enabled only for guild "Keepers of Trogdor". Other guilds get the neutral set |

## What the concepts show (`design/KWC3/concepts/T1…T3`)
- T1 Leaderboards: `Header_Leaderboards` plate, `Row_Legendary/Epic/Elite/Standard` tier rows, `Emblem_*` crowns, wood table header, race+class icon, rank badge + Blizzard rank title (R0–R14), split detail pane with dragon portrait frame.
- T2 Bounty Board: `Header_Bounty` plate, wanted posters whose portrait is race+class inside `Bounty_Legendary/Epic/Standard` frames (tier by pot), pot ledger and honor-system receipts in the detail pane.
- T3 Dashboard: Call to Arms banner, standing card, top bounties, war log.
- Chrome: `ClassicNavActive`, `ConceptPrimary/SecondaryNormal` buttons, `ConceptCorner*` ornaments.

## Implementation notes
- No new art is needed for the Trogdor pack; E8 should reference existing TGAs through the Brand module's pack table.
- `build_trogdor.py` converts the TGAs to PNG into a git-ignored `trogdor-assets/` at build time only.
- Known concept gaps: stand-in fonts, "Or/Hu" text standing in for race icons, dashboard has spare space.
