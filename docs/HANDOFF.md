# KWC handoff

## Current handoff

- **Task and scope** — Establish shared agent documentation for Claude Desktop, Codex Desktop, Codex Cloud, and the home AI Orchestrator. This task adds documentation only.
- **Source baseline** — Secondary USB checkout, `work-laptop/development` at `e5afb94` (KWC `1.7.0`). The working tree was clean before the documentation additions. Home PC state is unverified and may include newer unpushed code.
- **Validation** — Repository docs, manifest, compatibility code, architecture, and test entry points inspected. Lua 5.1 and LuaJIT were unavailable on the USB workstation's shell PATH. Lua and in-game checks were skipped for this documentation task.
- **Artifact and next action** — Documentation is ready for owner review. This task generated no addon ZIP. Verify the home branch, HEAD, and local changes before choosing the base for the next code task.

## Updating the handoff

For the next task, record its scope, workstation or environment, branch, base and tested revision, and any working-tree changes included in testing. Note review findings and their disposition, essential checks passed or skipped with reasons, and any outstanding in-game checks. For a ZIP, record its path, source revision or working-tree state, and SHA-256. End with the next action and any decision that needs the owner.

## 2026-11-16 — Claude documentation review

- **Scope and baseline** — Revised the five agent workflow documents on `work-laptop/development`, based on `e5afb94`. Defined GitHub exchange, `main` integration, laptop branch ownership, and preservation of potentially newer home work.
- **Validation and artifact** — Checked documentation links and change scope. Lua and in-game checks were skipped for this documentation-only revision. No addon ZIP was produced.
- **Next action** — Inventory and preserve home-only work before any home pull, checkout, or merge. Use the published laptop branch to review this documentation independently.

## Handoff log convention

Append each dated entry at the end and preserve earlier entries. Correct past details in a new entry. Include environment, branch, base and tested revisions, review outcomes, checks and skips, and the next action. For a ZIP, include the full tested commit SHA, manifest version, filename or path, and SHA-256.

## 2026-11-24 — Phoenix public source and CurseForge candidate

The owner authorized GitHub synchronization and CurseForge preparation. The public release branch starts from origin/main at 8a54c0f51decc6df5496678ae1348ee17e3d0cee and imports the public Phoenix runtime from f3d18f1f8cf35a0ed99f4f838b3b9269642c5f72. The original Phoenix checkout remains on codex/phoenix-public. Existing remote branches are preserved.

The source branch excludes the officer companion implementation. Public alpha metadata replaces the private-test label without changing the 2.0.0-alpha.16 version. The public addon, TOC, assets, full-name fixes, native honor refresh and event protocols are carried from the tested Phoenix source. The CurseForge metadata requests Alpha and manual release. Live-client acceptance and final art redistribution review remain open.

The release manifest records the actual source commit and ZIP hash after the candidate has passed public regression and extracted-package checks.

## 2026-11-24 — Stable 2.0.0 release verification

Downloaded [CurseForge file 9793652](https://www.curseforge.com/wow/addons/keepers-war-command/files/9793652) and verified SHA-256 `c12dfefed88a68fda033ca9c59da1814861350677a2c554abad3f8e2161ec5e2`. All 243 packaged files match Git blobs at `8ff88f8e1be672155241ac9ee35c20a81d7b57b8` and all paths are inside the public addon. The release documentation records the version embedded in the unchanged package. No new in-client tests were run for this publication.


## 2026-12-05 — E0 public gate hygiene (Codex)

- **Scope and base** — E0 on `kwc3/e0-gate-hygiene`, based on `main` `9e7545229c0e3f28d457cc95141fa0468d0bcd39`. PR targets `kwc3/integration`; no addon runtime source changed.
- **Changes** — Added `SLASH_KWCTACTICALMAP1` to the expected global-write lint allowlist. Expanded the public gate to 50 suites in the original E0 commit (later Claude QA corrected this to 56 by adding six available regression suites); KWCC-only and raid-specific suites remain excluded. The gate explicitly skips unavailable Lua runtimes and fails if none are installed. Refreshed project state, install and historical release documentation for 2.0.8, PvP/guild management scope, public KWC/restricted KWCC separation, and SavedVariables preservation.
- **Environment and validation** — Debian 13 container, GCC and Git available, GitHub fetch/push connectivity confirmed. Lua 5.1.5 and `luac` were built user-locally under `/tmp` from upstream source. `bash -n tests/run_all.sh` and `git diff --check` pass. `PATH=/tmp/kwc-lua-bin:$PATH bash tests/run_all.sh --public-only` reports `GATE: PASS`; all 52 selected suites passed, including `guild_sync_release_gate.lua` 50-client recovery. LuaJIT is unavailable and therefore skipped; no LuaJIT result is claimed. The separately excluded recovery probe and network stress suite were attempted; the probe produced a successful final 50-client result but exceeded 2 minutes, and the network stress suite did not finish within the extended run window. The update-notice suite needs a prepared older addon folder; none is included.
- **Next action** — Review PR into `kwc3/integration`. No merge to `main`, release or ZIP was performed.

## 2026-12-05 — PR #13 Claude QA follow-up

- **Exact QA** — Claude approved PR #13 head `fabf7e500b3091533f7c6ace9836d7f907400d7c`; real Lua 5.1.5 and LuaJIT 2.1 both passed the then-current 50-suite gate.
- **Follow-up changes** — Added `guild_sync_audit`, `guild_sync_security`, `components`, `dev20_ui`, `dev37_ui`, and `battle_res`; the gate now contains 56 suites. Reset test arguments inside the per-runtime loop to prevent duplicate `--public-only` arguments. The earlier handoff claim that the PR diff changed the audit and visual spec was inaccurate; those changes are not in PR #13.
- **Next action** — Request exact-head Claude QA for the updated PR #13 before merging into `kwc3/integration`.

## 2026-12-05 — E2 root schema migration (Codex)

- **Scope and base** — E2 on `kwc3/e2-schema-migration`, originally based on `kwc3/integration` at `9e7545229c0e3f28d457cc95141fa0468d0bcd39`. E0 PR #13's lint fix and expanded gate are included in the rebased candidate.
- **Changes** — Added `KWCDB.schemaVersion=1` with ordered migration registry, migration ledger, compact pre-step metadata backups, idempotent upgrade behavior and a fail-closed read-only mode for malformed or newer schemas. Added the schema module after Core in the TOC and gated Core guild rebinding/event listeners while the root is unsupported. Existing 2.0.8 records and guild partition behavior are preserved; no data is deleted or merged. Added `tests/schema_migration.lua` and registered it in the current baseline gate.
- **Validation** — Built Lua 5.1.5/luac in `/tmp`. Syntax checks and `bash -n tests/run_all.sh` pass. `schema_migration.lua` passes 9 assertions; `kwc_load.lua` passes 43; `identity_rename.lua` passes 27; `git diff --check` passes. The full baseline gate runs all current selected suites but exits `GATE: FAIL` at the known E0 false positive: `KeepersWarCommand/UI/TacticalMap.lua SETGLOBAL SLASH_KWCTACTICALMAP1`; this will clear when PR #13 integrates. LuaJIT is unavailable.
- **Migration/rollback evidence** — Synthetic legacy and partitioned fixtures remain intact; the future-schema fixture is unchanged and enters read-only mode. The compact metadata backup can restore the previous root marker while the 2.0.8 record layout remains readable. A sanitized real SavedVariables copy and actual in-game reload/rollback remain unavailable in this environment.
- **Next action** — Exact-head independent QA on the rebased candidate, then integration only if approved. No main merge, package or release.

## 2026-12-05 — E12 public Raid Tools and LFG removal candidate (Codex)

- **Scope and archive** — Expanded E12 to remove Raid Tools and general-purpose LFG from active public KWC. Before source moves, pushed `archive/e12-pre-removal-8be98e3` and annotated tag `kwc3-pre-e12-8be98e3`, both pointing to the exact PR #14 integration commit `8be98e33cf747c031848214993e0b6264dd08cad`. Feature implementation, media, notices and dedicated regression files are moved under `archive/e12/` outside the addon packaging root.
- **Data and active product** — Preserve all five SavedVariables declarations and guild partitions `raidSignups`, `warSpoils`, `raidCommand`/`raidCommandTemplates`, and `guildLFG`; retain their identity migrators. Retain shared PvP, guild sync, Guild Services, Guild Records, CTA/SOS and alert pathways. The product removal does not delete, migrate or merge saved data. Public KWC and private KWCC remain separate.
- **Validation / compatibility** — The public gate is being updated to remove LFG/Raid-only tests while retaining unrelated guild sync protections. KWCC source is unavailable in this repository; do not merge E12 until the owner verifies the private companion does not depend on the removed modules or datasets, or confirms its supported integration contract. No private source was accessed or included.
- **Next action** — Finish active UI/test cleanup, run the public gate on Lua 5.1 and LuaJIT when available, inspect a public-only test package, push the candidate PR for exact-head QA and request owner KWCC compatibility verification. No `main` merge, KWCC package or release.

## 2026-12-05 — PR #13 integration and E2 rebase (Codex)

- **Integration** — Claude's exact-head GO covered #13 head `be229c0ddf76c1e19f0e1ddfdd6ddf72f952a63b`, with 56/56 suites passing on Lua 5.1 and LuaJIT. Merged PR #13 into `kwc3/integration` only as merge commit `285113b682b796cfdc2fcce9f3f2ab7bce18910c`; `main` was not changed.
- **Rebase/conflicts** — Rebased E2 commit onto the updated integration branch. Resolved `tests/run_all.sh` by retaining the complete 56-suite gate and adding `tests/schema_migration.lua` after `tests/kwc_load.lua` (57 suites). Resolved `docs/HANDOFF.md` by retaining both E0 and E2 records and updating the E2 base/next-action details.
- **Validation and next action** — Run the full 57-suite gate, Lua syntax/TOC checks, then request Claude exact-head QA. Keep #14 unmerged pending QA.

## 2026-12-05 — E13b Faction War Board protocol (Codex)

- **Scope and base** — E13b on `kwc3/e13b-fwb-protocol`, based on `kwc3/integration` at `285113b682b796cfdc2fcce9f3f2ab7bce18910c` (after E0, before E2). No transport, storage, UI, or public-availability claim is included.
- **Changes** — Added the `KWCF1` header/body codec, exact per-type schemas, printable-ASCII and 255-byte checks, receiver scope/own-echo validation, bounded expiry, and bounded in-memory revision deduplication. Sender identity is transport-supplied, never payload-supplied. Added a standalone wire-format and trust-boundary note plus deterministic binary and byte-mutation fuzz tests.
- **Validation** — `bash tests/run_all.sh --public-only` → `GATE: PASS`, 57/57 suites on LuaJIT 2.1 and 57/57 on Lua 5.1.5. The new protocol suite passed 5,832 assertions, rejecting 3,000 binary inputs and 2,327 mutated packets on both runtimes. Lua syntax, TOC paths, global-write lint, `bash -n`, and `git diff --check` pass.
- **Next action** — Rebase onto the now-updated integration branch (E2), preserve both TOC and runner registrations, then request exact-head independent QA. No live cross-guild transport is claimed.

## 2026-12-05 — E2 integration and E13b rebase (Codex)

- **Integration** — PR #14 was merged into `kwc3/integration` at `8be98e33cf747c031848214993e0b6264dd08cad` after Claude's exact-head GO at `8d6b7925c8b01a7b9bc15ff44fc84f5e2fcd9e35`. `main` was not changed.
- **Rebase/conflicts** — Rebased E13b from the #13 integration base onto E2. Resolved `KeepersWarCommand.toc` by retaining both `Engine/Schema.lua` and `Engine/FactionBoard/Protocol.lua`; resolved `tests/run_all.sh` by retaining both schema migration and FWB1 protocol suites (58 suites total); retained the E2 and E13b handoff entries.
- **Validation and next action** — The pre-rebase E13b commit passed all 57 suites on Lua 5.1.5 and LuaJIT 2.1, including the 5,832-assertion protocol fuzz suite. Run the new protocol and schema suites plus syntax/TOC/lint checks on the combined rebased candidate, then request exact-head independent QA. No transport or faction-wide availability claim.

## 2026-12-06 — V2 presentation restored; portraits and bounty ledger carried into V2 (Claude)

- **Direction** — Owner directive (issue #11, comment 7466439441): the 2.0 War Room is the permanent visual foundation; 3.0 engineering is preserved. The Dispatch presentation pass is frozen (uncommitted art pass kept as a local stash and patch, SHA-256 `2822DCAA...EA39` over base `39e4645`). `UI/Dispatch/*` stays in the tree but is no longer loaded by the TOC.
- **Changes** — `V3.defaultOn=false` so `/kt` opens the 2.0 War Room (`/kt v3 on` still opts in to the 3.0 shell; engine, guild partitions, SavedVariables, world-only HK semantics, alerts and the 3.0 data/ledger modules are untouched). `Design/Portrait.lua` gains `Apply` and `Identity` (verified guild profile or live roster only, never inferred). The 2.0 Leaderboards rows now show a character portrait (race face, else class icon, else an initial tile). The 2.0 Bounty Board shows a target portrait when identity is verified (otherwise keeps its scroll icon) and gains the Pot & payments panel (self-reported pledges, manually recorded payments, no escrow) from the 3.0 ledger contract.
- **Not changed** — Enemy race/class is not persisted for bounty targets, so enemy bounties keep the scroll icon. Persisting it needs an engine decision and is not done here.
- **Validation** — `luac -p` on changed Lua; focused suites kwc_load, e12_public_scope, nav_groups, pages_dev15/16/18/19, dev20_ui, dev37_ui, bounty_menu, bounty_ledger, pvp_leaderboard, components, world_pvp_board, alert_overview, integration_contract all pass on Lua 5.1. Full gate not run. Native verification pending.

## 2026-12-06 — Enemy identity cache for bounty portraits; branding cleanup (Claude)

- **Enemy identity** — New `Engine/EnemyIdentity.lua` keeps race, class and sex of enemy players from verified evidence only: `GetPlayerInfoByGUID` for GUIDs in own-kill (`PARTY_KILL`) and confirmed-attacker death evidence, and `UnitRace/UnitClass/UnitSex` for enemy player target and mouseover units. Local only (`KWCDB.enemyIdentity`, additive root key, capped at 250 entries, never synced, guildmates excluded, secret values ignored). The 2.0 Bounty Board uses it for target portraits; unknown targets keep the scroll icon. Focused suite `tests/enemy_identity.lua` added to `tests/run_all.sh`.
- **Cleanup** — Third-party addon comparison material removed from issue #11 (body and 11 comments, originals backed up locally) and from branch `claude/awesome-thompson-08qt65` (two documents deleted, three redacted, ordinary push). No attribution notice was touched. Git history is unchanged.

## 2026-12-06 — Universal guild, native PvP rank insignia and guild-neutral branding (Claude)

- **Guild-neutral public UI** — TOC title/notes, the War Room rail label (live guild name or `NO GUILD`, follows `PLAYER_GUILD_UPDATE`), the leaderboard hero (live text over the existing Horde or Alliance header strip, with the actual guild name), kill-streak titles, record names and Winter Veil greetings no longer carry the original guild's name or slogans. The guild-lettered banner plates (Warlords_Banner, WorldPvP_Header, KWC_Crest, FestiveTrogdor) are no longer referenced; files remain shipped. Optional guild art stays opt-in configuration (`ui3Skin`); the old auto-match on one guild name is removed.
- **PvP ranks** — Leaderboard rows show the verified rank only (guild profile or local `UnitPVPRank`): the client's own insignia (`Interface\PvPRankBadges\PvPRank%02d`) and the faction rank title from `Design.Ranks`. Never derived from HK order; unranked/unknown shows nothing. Podium styling remains by world-HK order and is not a rank. Texture path is not verifiable from disk (packed client data): confirm natively.
- **Portraits** — Shared component now also on the Dashboard watched-enemy and bounty rows.
- **Validation** — focused suites plus new `tests/universal_guild.lua` (simulated Horde and Alliance guilds, guild switch, unguilded, source lint). Simulated only; native evidence pending.

## 2026-12-06 — Rank-based banners, guild art removed from the public package, native control conventions (Claude)

- **Banners** — World PvP row banners follow the verified PvP rank and faction (R14 legendary, R12-13 epic, R8-11 elite, otherwise standard; faction text colours), not the HK position. Sorting by world HK is unchanged.
- **Package** — Guild-specific art (`TrogdorCrest/Header/Scene`, `Art/trogdor`, `FestiveTrogdor`, `KWC_Crest`, `Warlords_Banner`, `WorldPvP_Header`) removed from `KeepersWarCommand/Media` and its registrations; a private copy is kept outside the repository. Retired theme ids that pointed at the guild theme now map to `classic`.
- **Native conventions** — client click sounds on buttons and tabs, tooltips close with their owner and show the reason a control is unavailable in red, Shift+mouse wheel pages lists and scroll panes. V2 artwork unchanged.

## 2026-12-06 — Faction rank banners, verified identity sync findings, faction leaderboard header (Claude)

- **Banners** — Leaderboard rows use the faction's own plates (`Media/WarRoom3/<Faction>`: row_normal, rank_bronze/silver/gold) chosen by the verified PvP rank (R13-14 gold, R10-12 silver, R6-9 bronze, else plain faction plate), plus the client's rank insignia and the faction title. Position and sorting are independent.
- **Header** — Faction plate (`leaderboards_header`) with the existing textless Horde/Alliance scene, live title and guild name; no baked guild text.
- **Identity sync** — Race/class/sex now also come from `GetPlayerInfoByGUID` on the roster GUID (client-verified, cached) and from guild-synced enemy observations. PvP rank has no such client source; it still comes only from a guildmate's own profile packet.

## 2026-12-06 — V3 usability milestone 1: 14 rank banners, bounty split view, contextual menus, plug-and-play (Claude)

- **Ranks** — Every PvP rank 1-14 has its own banner appearance per faction (plate by band, brightness ramp, accent, crown rule from R12) plus the client insignia and faction title. Verified R0 reads `UNRANKED`; unknown rank shows no label. `/kt ranks horde|alliance|off` shows an isolated, clearly marked demo fixture of ranks 14 to 0 plus unknown; it never touches stored data or the live board. Local rank 0 is now reported as verified-unranked.
- **Bounty Board** — List and selected-target dossier show side by side from 860 px; the dossier no longer repeats reward, status or last sighting; structured gold rewards use the client's coin icons.
- **Navigation** — Right-click any named player (leaderboards, bounty rows, World PvP feed, dashboard watch/bounty rows) for client-native context actions: dossier, post or open bounty, report sighting, watch/unwatch, whisper, invite, copy name.
- **Plug and play** — No tutorial or unlocked frames on first login; one quiet chat line points to the minimap button. `tests/first_use.lua` walks a fresh install and a returning user (settings and legacy archive preserved).

## 2026-12-06 — Bounty dossier rework, rank-title column, enemy evidence (Claude)

- **Leaderboard** — PvP rank titles have their own vertically centred column between the name and the HK count (hidden under 560 px, where the title returns beneath the name); stale and demo markers stay separate.
- **Bounty dossier** — Identity, reward summary and the primary actions (Report Sighting, Claim Kill, Contribute Gold) are pinned above a tab strip (Details, Sightings, Combat, Pot); only the selected tab scrolls. Contribute Gold opens an inline entry with a coin preview and calls the existing pledge path. An unknown enemy shows a neutral native skull icon; verified evidence shows the race portrait with the class badge. The composer pre-fills a targeted enemy and posts on Enter.
- **Enemy identity** — Evidence paths: target, mouseover, enemy nameplates (new), own killing blows and confirmed attackers (GetPlayerInfoByGUID), and guild-shared observations of bounty or watched enemies. Stored locally in `KWCDB.enemyIdentity`.
## 2026-12-07 — KWC feature matrix and World-HK rank projection (Codex)

- **Scope and base** — Independent engine/documentation work on `kwc3/world-rank-projection`, based on current `kwc3/war-room-dispatch` head `39e4645543825756d46f67a6e70695c6efa57dda` (descendant of functional source baseline `2730a2470db533221133aaa2329b2fd4b89280f2`). No active presentation files changed.
- **Audit** — Added `docs/kwc3/FEATURE_COMPLETENESS_MATRIX.md` covering requirement areas A–R, preservation contracts, status meanings, owners/priorities, and explicit native-client/private-KWCC evidence gaps. This does not gate Claude's presentation milestone.
- **Implementation** — Added read-only `K.PvP.CompetitiveRanks()` in `Engine/CompetitiveRanks.lua`, after PvP in the TOC. Ranks are derived from positive available/stale `K.PvP.Rankings('world')` rows only; deterministic name tie-breaks; owner-approved caps (R14–R10 one each, R9/3, R8/6, R7/9, R6/12, R5/15, R4/20, R3/25, R2/30, R1 unlimited); zero is `unranked`, missing/invalid remains `unknown`. It does not alter actual honor rank, SavedVariables, packets, permissions, or UI.
- **Focused verification** — `tests/competitive_ranks.lua`: 10/10 checks on Lua 5.1.5; `luac5.1 -p` passes for the new engine/test files; active TOC paths resolve; `bash -n tests/run_all.sh` and `git diff --check` pass. No full gate, stress simulation, package, or native-client test was run.
- **Next action** — Request Claude's API/engine review and coordinate the data contract with Dot; native rank data and both-faction rendering remain separate verification items. No merge or publication.

## 2026-12-07 — Crash recovery, PR #27 integrated, KWC rank banners, native Guild & Communities (Claude)

- **Checkpoint** — Working tree committed locally as `717fc6b` (tag `checkpoint/claude-2026-12-07`), not pushed; the earlier frozen Dispatch pass remains in `stash@{0}`.
- **PR #27** — Merged locally at `2308c66` (`K.PvP.CompetitiveRanks()`, feature matrix). Conflicts in `docs/HANDOFF.md` and `tests/run_all.sh` kept both sides.
- **Leaderboard** — Banners, insignia and the rank-title column now come from the KWC-earned rank (capped ladder from World-HK position). The game's honor rank is separate and appears only in the tooltip. Zero HK is Unranked; unknown shows nothing. `/kt ranks` demo rows are fed the same way.
- **Guild & Communities** — `K.UI.OpenGuild()` opens the client's native guild window (guarded, unguilded-safe). Entry points: War Room rail footer link, `/kt guild`, Dashboard quick action, and the guildmate right-click menu.

## 2026-12-07 — KWC icon inside the native Guild & Communities window (Claude)

- **Correction** — The in-KWC buttons that opened the guild window were removed (rail link, Dashboard action, menu entry, ``/kt guild``). KWC now adds one icon to the client's own Guild & Communities window (``UI/GuildFrameLink.lua``) that opens the War Room.
- **Safety** — The icon is a child of ``CommunitiesFrame`` (fallback ``GuildFrame``), installed on ``PLAYER_LOGIN`` or ``ADDON_LOADED`` of the load-on-demand Blizzard module, anchored below the window's existing side tabs, and never moves, hides or re-anchors another tab or addon. Only ``CreateFrame``, ``HookScript`` and ``ADDON_LOADED`` are used. ``tests/guild_frame_link.lua`` checks that existing tab anchors are unchanged and repeat loads add one icon. Native placement still needs a capture.

## 2026-12-07 — Native feedback corrections (Claude)

- **Guild window icon** — repainted with the KWC crest on every show (skin asset, else the crest file), with a bronze ring, so it reads as KWC beside the native tabs.
- **Bounty list** — rows use the shared portrait: verified race and class badge, or the native skull when unknown; the parchment scroll no longer appears.
- **Density** — leaderboard rows 44 to 40 px, plain boards 30 to 28, header 64 to 56, bounty rows 42 to 38; banners keep their art.
- **Search** — the shared toolbar search box now has a clear button and the native Escape behaviour (clear, then leave).

## 2026-12-07 — Guild & Communities side tab rebuilt on the real window behaviour (Claude)

- **Root cause of the missing tab** — The window lays out and shows its side tabs inside its own `UpdateCommunitiesTabs` after `OnShow`. The earlier module placed itself only on `OnShow`, when no game tab was shown yet, so it fell back to a position the real window never exposed, and it was a plain button rather than a side tab.
- **Fix** — `UI/GuildFrameLink.lua` now creates a `RightSideTabTemplate` CheckButton (fallback: the same three textures), re-places after `UpdateCommunitiesTabs` (via `hooksecurefunc`) and one frame after `OnShow`, anchors it `TOPLEFT` to the lowest shown game tab's `BOTTOMLEFT` with a 20-unit gap, matches the game tabs' size, and is shown only when the guild Info tab is shown. `/kt guilddiag` prints the window and tab state.

## 2026-12-07 — Embedded KWC mode inside Guild & Communities (Claude)

- **Behaviour** — Clicking the KWC side tab shows the War Room inside the native window: `W.Embed(host)` re-parents the War Room frame to the window and anchors it over the window's page area only (title bar, portrait, side tabs and border stay native), scaled so its minimum layout (760x480) fits; maximizing the window re-fits it. Another game tab, closing the window, the War Room's close button or `Pop out` give the page back (`W.Unembed`); the game's own content was never touched underneath. Right-click on the tab, the minimap button and `/kt` open the standalone War Room; a window too small to embed (scale under 0.62) falls back to standalone.
- **Safety** — Only our own frame is re-parented or resized; game tabs get a `HookScript` on `OnClick` and a `SetChecked` for the checked look, nothing else. Saved standalone geometry is not overwritten while embedded.
- **Tests** — `tests/guild_frame_link.lua` covers embed, scale, tab check state, restore on game-tab click, pop-out, window close, too-small fallback and the minimap toggle.

## 2026-12-07 — Standalone usability pass 1 (Claude)

- **Quick actions** — Post bounty and New call buttons in the War Room rail, visible on every page, each opening its form in one click.
- **State kept** — Leaving and returning to the Bounty Board keeps the selected target, the open dossier tab and any form in progress; other pages already kept their state.
- **One search vocabulary** — Leaderboards and Records: Search guildmates; World PvP: Search players and zones; Bounty Board: Search targets and zones; Calls to Arms: Search calls. Search boxes share the native clear button and Escape behaviour.
- **Contextual actions** — Right-click names now also work on the Records list.

## 2026-12-07 — PR #28 integrated; partial identities in dossiers; Settings search; scrollbar paging; denser Records and Alerts (Claude)

- **PR #28** — Codex's guild-scoped EnemyIdentity engine merged locally (clean). The UI consumes it through `Portrait.AnyIdentity` -> `EnemyIdentity.Get`: race, class, sex, level and faction come back as stored, and a partial record shows only what it has (class-only paints the class icon, faction-only keeps the native skull and names the faction). The Bounty Board refreshes when new evidence arrives.
- **Settings** — Search field filters sections by title and what they control; the section jump buttons follow; a no-match line appears.
- **Scrollbars** — A click on the track above or below the thumb pages that way (lists and panes), alongside the existing wheel and Shift paging.
- **Density** — Card grids use a 300-wide column minimum, tighter gaps and padding; Records rows 34 to 30 px.

## 2026-12-07 — Addon Checker results table (Claude)

- **UI only** — `UI/Pages/CheckerTable.lua` replaces the raw response text in Settings with a summary line, a progress or empty-state line and a fixed-height scrollable table (guildmate, version, status, replied). It reads `K.AddonChecker` and the roster; no engine or protocol change.
- **Statuses** — Only what a reply proves: up to date, newer, update available, version differs, older KWC (older protocol), incompatible protocol (explicit wire-version mismatch). An online guildmate without a reply is `Waiting...` for 12 seconds after a request, then `No reply`; `not installed` is never claimed because a client without KWC cannot answer.

## 2026-12-07 — World PvP battlefield intelligence page (Claude)

- **Header and rows** — Faction header plate with live 24-hour counts; textured activity rows on the faction row plate tinted by kind (honorable kill, killing blow without honor, guild death, enemy sighting) with a kind chip and accent stripe, the verified enemy portrait or the native kind icon, zone, provenance and age. Sightings come from bounty sightings and the player's own scout reports. Filters: All, Kills, Deaths, Sightings.
- **Field Intel** — Report buttons open the existing scout and death forms on demand; danger-zone cards show real death and kill counts per zone for the last 24 hours with a proportional bar; enemy and watchlist rows carry portraits.
- **Shared helpers** — `UI/Pages/Plates.lua` (faction plate slices and header) for later pages. No engine files touched.

## 2026-12-07 — PRs #29, #30, #31 integrated; painted outcome marks; battle record; private notes (Claude)

- **Engine integration** — PR #29 (enemy GUID persistence), #30 (personal combat statistics, kill streaks) and #31 (private per-character enemy notes) merged locally on top of the branch with no conflicts; `personal_combat_stats`, `personal_enemy_notes` and `v3_identity` are registered in `tests/run_all.sh`.
- **World PvP rows** — The portrait is the verified race and class of the relevant player (the killed enemy for a kill, the fallen guildmate for a death); unknown stays on the neutral skull. A painted green check (`Mark_Kill`, subdued without honor) or red X (`Mark_Death`) overlays it; generated procedurally as 64x64 TGAs, no third-party art.
- **Battle record** — Field Intel shows kills, deaths, K/D and current / best streak from `K.PersonalPvP.CombatStats()`, with an honest tooltip (KWC-recorded events only; streaks tracked since the first recorded event).
- **Private notes** — The enemy dossier shows a private note with Add, Edit, Save and Delete; notes are searched from the enemy search box (a note can surface an enemy with no recorded encounters); rows carry a [NOTE] tag. Stored only in the character-private store.
- **Addon Checker** — Verified: the results list scrolls independently of the Settings page.

## 2026-12-07 — Standalone readability pass (Claude)

- **World PvP rows** — Portrait 36 px, the painted mark reduced to a 24 px corner stamp so the verified face stays visible; kind label and age share one right-hand label (short labels under 520 px) and the detail line spans the full width. Header counters shortened (`24h  N honor  N no honor  N deaths  N sightings`).
- **Side panel** — The three tabs share one row at any width; the record card uses weighted columns (streak widest); enemy search shows results only and one click opens the dossier directly, with Back to results restoring search and scroll.
- **Headers** — World PvP, Guild Records and Alerts use the same ornate V2 page header art as Settings (existing assets).
- **Scrollbars and checker** — Slimmer scrollbars (8 px track, 6 px thumb, same hit area); Addon Checker rows 22 px, 8 visible, tighter status lines.

## 2026-12-07 — Responsive panels, textured Bounty rows, compact Dashboard (Claude)

- **World PvP** — Side panel now takes 40% of the width (340-430 px), leaving the feed about 60%; filter segments are 66 px so all four share one row; header counters switch to a compact form (24h 3 HK 1 NH 2 D 4 S) below 430 px.
- **Enemy dossier** — Identity card shows the enemy name (18 pt, with [Watched]) beside the portrait; Watch / Open contract / Post bounty sit directly under the card, above the statistics.
- **Bounty Board** — Rows use the approved faction row plate (same as World PvP) instead of the flat grey fill; hover and selection overlays remain.
- **Dashboard** — The four stat tiles share one row from 480 px; Backup and watch cards are shorter when empty.

## 2026-12-07 — PR #32 integrated; enemy encounter history in the dossier (Claude)

- **PR #32 (da6347a)** merged cleanly into dispatch `02dddeb`: read-only `K.EnemyDossier` (history, bounties, note, search). `tests/enemy_dossier.lua` registered in `run_all.sh`.
- **Presentation** — The World PvP enemy dossier now shows an ENCOUNTER HISTORY section (newest first, up to 8 entries plus a "more" line) with a search field (zone, kind, evidence); each entry carries its evidence label (guild kill report; death with confirmed, suspected or victim-reported killer) and whether it is GUID-linked or name only. Private notes, verified identity and all actions are unchanged.

## 2026-12-07 — PR #33 integrated: guild-partitioned World PvP history (Claude)

- **PR #33 (d3b8487)** merged cleanly into dispatch `03cdbd0`: `worldPvPKills` and `worldPvPDeaths` join the guild partition; legacy and unguilded history is archived, never adopted; `personalPvPCareer` stays outside partitions.
- **UI audit** — Every page reads the same top-level `KWCDB.worldPvPKills/Deaths` tables the binder swaps (World PvP, Dashboard, Records, Tactical Map, V3 data, danger zones), all nil-safe, so no page code changed. `tests/world_pvp_guild_ui.lua` proves a guild switch changes the World PvP feed, pages open with no guild history, and the personal career is untouched. Both new suites registered in `run_all.sh`.

## 2026-12-07 — PR #34 integrated: watchlist identity continuity (Claude)

- **PR #34 (85aee2d)** merged cleanly into dispatch `11df740`: watched names bind to an enemy GUID only when EnemyIdentity already verifies it; renames keep the watch, show the current verified name, and unwatching removes every alias. Engine change is confined to `Engine/PersonalPvP.lua`.
- **UI audit** — the World PvP Watch tab, enemy dossier ([Watched] tag, Watch/Unwatch) and alerts all go through `IsWatched`/`Watchlist`/`SetWatched`, so they follow renames with no presentation change. `tests/watchlist_identity_ui.lua` covers rename continuity, the private note following the GUID, the Watch tab naming, unwatch, and privacy (no packets, nothing in guild identity data). Archived legacy guild history was not touched or restored.

## 2026-12-07 — Responsive World PvP fixes, bounty identity card, Dashboard padding, archive explanation (Claude)

- **World PvP** — Side panel share 38% (300-430 px) so the feed is ~60% at narrow windows (the old 340 px floor made it ~50/50); the three tabs use a 6 px gap and `(width-12)/3` so they always fit one row; compact 24h counters below 500 px.
- **Empty feed** — Explains that combat history is now per guild, older unattributable records are archived safely, nothing was deleted or attributed without owner approval, and personal career statistics are separate. No restoration.
- **Bounty contract card** — Larger target name beside the verified portrait, reward shown as coins ("Unspecified" vs "No gold offered"), last seen, and a "Poster and officer actions" label separating management from the hunter actions; permissions unchanged.
- **Dashboard** — Fixed row clipping I introduced by shortening cards: mini-card heights now follow their 28 px rows (52 + n x 28; 96 when empty) and the activity card has bottom padding.
- Codex's `kwc3/world-pvp-feed-recovery` branch was not touched (engine scope).

## 2026-12-07 — PR #35 integrated: World PvP feed recovery (Claude)

- **PR #35 (f0eadbf)** merged cleanly into dispatch `6030f24` (GitHub's UNKNOWN mergeability was only a stale base check; no conflicts). Adds `Engine/WorldPvPRecovery.lua` (officer-attested recovery dataset `WPH`) and stable event IDs on new kill/death rows.
- **Review** — guild isolation (active partition only, reporter GUID verified against the live roster, other guild or archived rows never serialized), duplicate protection (stable event ID, idempotent on replay, 75-row cap), privacy (coordinates and recap evidence never serialized; legacy unprovenanced rows stay local and unreplayed), mixed versions (unknown dataset tags are ignored by older clients, so no protocol break). Archive untouched.
- **Test timing fix** — the replay assertion in `tests/world_pvp_feed_recovery.lua` failed on the PR branch itself because the second request landed inside the 30 s sync cooldown (`Request` returned false, so nothing was replayed); the wait is now 65 s so the replay really happens and the 1-kill / 1-death result proves deduplication.

## 2026-12-07 — World PvP recovery replay test timing (Codex)

- **Root cause:** the replay assertion on integrated dispatch `9866346` did not reach recovery/deduplication. The test waited 65 seconds from the first manual request while scheduled login auto-sync remained enabled. A jittered login retry ran during that wait and reset `Sync.Request`'s 30-second cooldown. Reproducible state: fixture time `1795000078`, `Sync.Health().lastRequest` `1795000049`, elapsed 29 seconds; the second `Sync.Request(true)` returned false. No runtime duplicate-protection defect was found.
- **Correction:** `tests/world_pvp_feed_recovery.lua` disables automatic guild sync in its test clients, manually requests the initial and replay snapshots, and waits 31 seconds beyond the manual cooldown. The assertion still requires exactly one recovered kill and death after replay; deduplication is not weakened.
- **Focused validation:** recovery replay suite 9/9, Lua 5.1 syntax check and `git diff --check` passed. No broader gate or release was run.

## 2026-12-07 — PR #37, PR #36 and the weekly leaderboard selector integrated (Claude)

- **PR #37 (211a657)** — fixture-only fix; root cause was a jittered automatic login sync resetting the shared `Sync.Request` cooldown, not a dedupe defect. It supersedes my earlier 65 s wait; `world_pvp_feed_recovery` passed 9/9 on three runs here.
- **PR #36 (5667875)** — weekly archive engine (`AvailableWeeklyPeriods`, `WeeklyRankings(week)`, `WeeklyInfo(week)`), integrated unchanged.
- **Weekly selector** — World PvP tab: Lifetime (flagship, default, rank banners unchanged) or Weekly with prev/next retained weeks; weekly rows use the plain list, every row marked partial, and labels say THIS WEEK or ARCHIVED, partial retained data, no backfill.
## 2026-12-07 — Guild bounty member summary (Codex)

- Added read-only `K.Operations.MemberBountySummary(name)` for current verified guild members, defaulting to the local member. It aggregates current pledge balances across retained contracts and manual payout receipts for the claimant, following only verified current-name aliases.
- Totals are explicitly `manual=true`, `verified=false`; a receipt does not prove gold moved. Unknown/non-roster identities and malformed ledgers fail closed. No packet, SavedVariables, permissions, or UI changes.
- Focused evidence: `tests/bounty_ledger.lua` 28/28; `tests/bounty_dossier.lua` passes; Lua 5.1 `loadfile` syntax checks and `git diff --check` pass. The existing late-member recovery fixture remains single-contract and passes before the added multi-contract aggregate case.

## 2026-12-07 — PR #38 integrated; member bounty ledger in the Pot tab (Claude)

- **PR #38 (903f0d0)** merged into dispatch `c58ba60`; the only conflict was this handoff log (kept both sides). Read-only `Operations.MemberBountySummary`; no SavedVariables, protocol or permission change.
- **Presentation** — The bounty dossier's Pot tab gains a "Your bounty ledger" section (pledged, active and completed pledges, recorded payouts to you) and every ledger amount now uses native gold/silver/copper icons (`GetCoinTextureString`) with a text fallback. Labels: pledges are "self-reported", payments are "manual record", and the section states KWC does not verify or move gold.

## 2026-12-07 — Guild rivalry member standings (Codex)

- Added read-only `K.Rivalries.MemberStandings(view, query, limit)` over existing guild-scoped rivalry aggregates. It ranks live-roster-verified members by observed rivalry kill reports and includes their opposing-guild breakdown. Verified identity aliases follow member renames; unmatched names are omitted.
- No protocol, SavedVariables, permissions or UI changes. The projection does not infer deaths, assists, or complete PvP scores; live faction-wide transport remains unverified.
- Focused checks on base `9cf6f13`: `tests/guild_rivalries.lua` 25/25, `tests/universal_guild.lua` passed, `tests/v3_engine_integration.lua` 14/14, Lua 5.1 syntax parse and `git diff --check` passed. No broad gate or stress test.

### Claude: PR 39 integrated, Guild Rivalries "Our hunters" view (directive 7490183222)
- Merged PR 39 (ff1890f) clean against dispatch 9cf6f13. Guild Rivalries now has a "Rival guilds | Our hunters" switch under the list. "Our hunters" lists verified current guild members by observed kills, lifetime or this week, with the shared bounded search; the side panel shows the per-rival-guild kill breakdown.
- Kill-only and observed: the panel is labelled "OBSERVED KILL REPORTS ONLY - NOT A FULL SCORE", deaths/K/D are not shown in this view, and it states deaths, assists and complete scores are not tracked. UI-only; no engine, packet, permission or SavedVariables change.
- Tests: v3_rivalries 27/27, guild_rivalries 25/25, v3_engine_integration 14/14, v3_pages 29/29, kwc_load 38/38, universal_guild pass.

## 2026-12-07 — Guild activity unread state (Codex)

- Added `K.GuildActivityState.Unread()` and `MarkRead()` over the active guild's existing World PvP kill/death feed. Per-character/per-guild cursors are local SavedVariables only; they do not enter the guild partition or addon sync. Existing retained rows are baselined read on first use; later events become unread until explicitly marked.
- Stable `syncID` values are used when available; legacy feed rows use a deterministic fingerprint with duplicate occurrence handling. Read state is bounded to 24 characters, 32 guilds per character and the 150 retained feed rows. The API is engine-only; Activity surface integration and other event types remain follow-up work.
- Focused evidence on base `9cf6f13`: `guild_activity_state.lua` 16/16, `world_pvp_guild_partition.lua` passed, `world_pvp_feed_recovery.lua` 9/9, `kwc_load.lua` 38/38, Lua 5.1 syntax, `bash -n tests/run_all.sh`, and `git diff --check` passed. No full gate or stress test.

### Claude: Rivalries navigation (7495582558) and PR 40 unread indicator (7495549975)
- P0: the Rivalries page existed only in the opt-in V3 shell, so the standalone nav never listed it. Added a native War Room page `UI/Pages/Rivalries.lua` (id `rivalries`, group ops) listed directly below Bounty Board, open to all guild members (priority marking stays officer-gated through K.IsOfficer). Rival guilds and "Our hunters" (PR 39 standings, kill-only) with Lifetime/This week and search. Nav is a scrolling list, so no other entry is displaced. Test: `tests/rivalries_nav.lua`.
- PR 40 (ec6e175) merged (only conflict: tests/run_all.sh suites line, both kept). Dashboard "World PvP activity" card shows one compact "Mark read (N)" link only while unread reports exist; click calls `K.GuildActivityState.MarkRead()`. Local per character/guild, nothing sent, no popups or sounds. Test: `tests/activity_unread_ui.lua`.
## 2026-12-07 — Guild bounty contributor standings (Codex)

- Added read-only `K.Operations.BountyContributionStandings(query, limit)` over current roster-verified guild members and the existing retained bounty ledger. It ranks each member's current pledged balances across retained contracts, with active/completed totals and recipient payout receipts. Results are bounded to 50, support a 48-character case-insensitive query, fail closed on malformed ledgers, ignore identities absent from the live roster, and keep ambiguous bare-name aliases unattributed.
- The projection sends no messages and writes no SavedVariables. Every result identifies pledge and receipt figures as manual/unverified; no gold-transfer verification is claimed. Existing contracts, packet formats, authorization, and personal/guild partition boundaries are unchanged.
- Focused validation on exact candidate `50ad94c` (dispatch base `bc5209c`): `tests/bounty_ledger.lua` 37/37, `tests/bounty_dossier.lua` passed, `tests/universal_guild.lua` passed, `tests/kwc_load.lua` 38/38, Lua 5.1 syntax and `git diff --check` passed. Lua 5.1.5 was compiled locally from the official free source tarball with the POSIX target; no system package was installed. No full gate or release.

## 2026-12-07 — Guild recovery page coverage (Codex)

- On dispatch `ea7760d3`, found `Sync.RequestRecovery()` wrapping each officer's page cursor at 20. Guild Records recovery can have up to 1,200 members × seven groups / six records per page = 1,400 pages, so records after page 19 were unreachable.
- Raised the bounded page cycle to 2,048, retaining retry-by-wrap behavior and staying within the existing receiver's 1,000,000 page validation. No packet format, authorization, SavedVariables, partitioning, or payload changes.
- Added `tests/guild_sync_recovery_pagination.lua`, which drives 22 ordinary recovery requests and proves pages 20 and 21 reach the registered recovery dataset. This establishes pagination behavior only; full roster delivery throughput and native multiplayer delivery still require in-client evidence.
- Focused validation on Lua 5.1.5: `guild_sync_recovery_pagination.lua` 3/3, `world_pvp_feed_recovery.lua` 9/9, `guild_sync_health.lua` passed, and `guild_rivalries.lua` 25/25. `luac -p` for the changed engine/test files, `bash -n tests/run_all.sh`, and `git diff --check` passed. No full gate, stress simulation, package, release, or merge.

### Claude: PR 41 bounty standings and appearance_gallery route fix (directive 7496441190)
- PR 41 (f1f3fdd) merged clean. The Bounty Board toolbar gains a "Pledges" view: searchable guild-wide standings from `Operations.BountyContributionStandings(query,50)`, native coin text, each row labelled "self-reported" (pledged) and "manual record" (paid). Takes the full board width; contract dossier and all permissions unchanged. Test: `tests/bounty_standings_ui.lua`.
- appearance_gallery: the route assertion still listed `services` (removed in 3.0, so W.Show fell back and the id check failed) and lacked `rivalries`. The route list is now the 9 current public pages, and a new assertion fails if any registered, permitted page is missing from the list, so coverage is stricter, not weaker.

### Claude: PR 42 integrated, Rivalries labels, Pledges toolbar check (directive 7498249205)
- PR 42 (4cadca7) merged clean. Review: recovery page cursor now wraps at 2048 instead of 20; the responder already accepts any page up to 1,000,000 and wraps by modulo, so the request format and authorization are unchanged and mixed versions stay compatible (an older responder simply serves the same page index modulo its own page count).
- Rivalries page: list header now reads "GUILDMATE · OBSERVED KILLS" for Our hunters and "RIVAL GUILD · LIFETIME/THIS WEEK" for guilds; the empty detail pane no longer says "Select a rivalry" in hunters mode ("Select a hunter" / "No hunter to show").
- Bounty Board toolbar: the Pledges segment stays inside the window at 1180/860/720px in the simulated client (P.Toolbar flows segments by width); native visual confirmation still pending.

### Claude: P0 guild chat secret-value hotfix and toast audit (directives 7498927251, 7498939641)
- Chat: `processGuildQuery` (Engine/Operations.lua) called `message:lower()` on a protected string. `type()` is 'string' for a secret value, so the old check passed and indexing raised. Fix: (1) the central event dispatcher in Engine/Core.lua drops any `CHAT_MSG_*` event whose arguments include a secret value (via `issecretvalue`) before any handler or comparison runs, which also covers every adjacent chat handler (honor gain, all CHAT_MSG_ADDON receivers); (2) `processGuildQuery` also rejects secret message/sender itself. Ordinary chat is unchanged. Test `tests/chat_secret_values.lua` fails on the old code (2 failures) and passes now.
- Toast: current source (dev.6, deployed and verified identical) builds the action buttons through a guarded `actionButton()` that falls back to a plain button if `S.Button` is nil or errors, and WarRoomSkin loads before Toast in the TOC, so the `Toast.lua:77` "attempt to call a nil value" with `args frame,'',primary,120,24` (an `S.Button` call) cannot be reproduced on dev.6. The error report is from a dev.3 build, i.e. a stale loaded copy, not the deployed files. `tests/toast_channels.lua` covers every channel (ctaNotice, bountyAlert, worldPvPDeath, pvpKill, warCelebration), the missing/erroring-factory fallback and TOC/K.version agreement.
## 2026-12-07 — Guild leaderboard large-roster resolution (Codex)

- On integrated dispatch `7e9b04e`, `K.PvP.Rankings()` repeatedly called the core linear `CurrentGuildMember()` resolver for every retained row and again for every live roster entry. At 1,200 members, this caused quadratic `GetGuildRosterInfo()` reads on a single ranking request.
- The query now indexes verified native roster entries once, uses the direct index for exact current names, and keeps the existing verified alias resolution path for historical names. Duplicate-name ambiguity is not attributed. The read-only projection, tie ordering, zero/unknown semantics, and SavedVariables are unchanged.
- Added `tests/leaderboard_roster_scale.lua` for 1,200 roster members; registered in `tests/run_all.sh`. Focused Lua 5.1.5 checks: leaderboard scale 4/4, `pvp_leaderboard.lua` passed, weekly archive 10/10, competitive ranks 10 cases passed, identity rename 27/27. Changed Lua syntax, runner syntax, and `git diff --check` passed; no full gate or stress simulation.

### Claude: PR 44 integrated (directive 7499435208)
- PR 44 (1b368cd) merged against e1fbe84; conflicts only in docs/HANDOFF.md and the tests/run_all.sh suites line (both sides kept). The P0 safeguards are untouched: the CHAT_MSG_* secret-value drop in Engine/Core.lua, the processGuildQuery guard and the toast fallback; `chat_secret_values` 4/4 and `toast_channels` 16/16 still pass on the merged tree.
- PvP.lua: the roster is indexed once per leaderboard query (duplicate bare names excluded as ambiguous, alias fallback kept) instead of one linear roster scan per member. Validation: leaderboard_roster_scale 4/4 (1,200 members), pvp_leaderboard, weekly_archive 10/10, weekly_boundary 5/5, competitive_ranks, identity_rename 27/27, leaderboard_weekly_selector 8/8, v3_pages 29/29.

### Claude: Guild Activity coverage (directive 7500368082)
- Dashboard "World PvP activity" feed (page.Records) now also lists bounty postings and Guild Rivalries encounters, beside the existing kills, deaths, calls to arms, sightings and completed bounties.
- Provenance: bounty posting time comes only from the contract id's creation stamp (never arrival time); cancelled or untimed contracts are skipped. Guild Rivalries keeps aggregates, not an event log, so it contributes at most one row per enemy guild, "Last encounter with X (K kills, D deaths observed)", from the retained lastSeen (top 10, opens Guild Rivalries). No history is synthesised. Dedup keys per contract and per guild; rivalry failures are pcall-guarded.
- Unread semantics are unchanged (still the engine's World PvP cursor); sources are the guild-partitioned KWCDB tables and K.Rivalries, so isolation and permissions are inherited. Remaining gaps: CTA completion and bounty claim/payout times have no stable retained timestamp, and unread covers World PvP rows only.

## 2026-12-08 — Combat recognition and Smart Mode notification policy (Codex)

- **Scope and base** — Branch `kwc3/recognition-notification-policy`, rebased onto integrated dispatch `57bc681cda9ece0318996c756512e63e2ec1ab78`. Left Claude's PR #44 leaderboard changes and the UI/chat owners' files untouched. Changed only `UI/Celebrations.lua`, its focused test, the feature matrix, and this handoff.
- **Correction** — Source-tagged local streak celebrations now consult the originating World PvP kill Smart Mode state before immediate delivery and while queued. Suppressed toasts remain recorded in the personal Chronicle, and the existing event claim prevents a later duplicate. This closes the bypass where the shared `warCelebration` channel could show a streak toast despite the kill alert's active fight quiet window.
- **Policy/catalog audit** — Matrix J now names only implemented evidence: local `PARTY_KILL`, `PLAYER_DEAD` with delayed recap evidence, observed bounty `ACTIVE`→`COMPLETED`, authorized explicit CTA outcomes, and successful `ENCOUNTER_END` behind the guild achievement setting. Existing bounded 600-second event claims and 1-second bounty scanner are retained. Matrix O records Quiet as visual-only, Off/instance suppression, Smart Mode, personal defaults, and opt-in guild announcements; warnings-only/personal-only modes remain policy/UI work. No unsupported assists, attribution, scoring, new protocol or presentation changes.
- **Focused validation** — Lua 5.1.5 `tests/celebrations.lua` passes 26/26 and `tests/alerts.lua` passes 27/27, including immediate and queued Smart Mode suppression, Chronicle retention, Quiet visual-only behavior, and Balanced sound policy. `luac -p` for both changed Lua files and `git diff --check` pass. Native Forever event behavior remains unverified.

### Claude: PR 45 integrated (directive 7500427810)
- PR 45 (abca6b1) merged against 6a0c1a6; only docs/HANDOFF.md conflicted (both kept). Celebrations.lua: a verified local kill-streak celebration is tagged `smartSource='pvpKill'`; Smart Mode (the kill/death `GetBattleStatus` window) is applied both at routing time and when queued items are delivered. The Chronicle record and event dedup are kept when a toast is suppressed. No change to toast artwork, sounds, per-channel settings, the Engine/Core.lua chat secret-value drop or the toast constructor fallback.
- Validation: celebrations 26/26, alerts 27/27, alert_layout 14/14, alert_art 71/71, alert_placement and alert_overview pass, pages_dev18 16/16, chat_secret_values 4/4, toast_channels 16/16, kwc_load 38/38.
## 2026-12-08 — Timestamped Guild Activity event projection (Codex)

- **Scope and base** — Branch `kwc3/activity-event-ledger`, rebased onto dispatch `2dc26723156bbfc58229cedf6fe1cf9e8b20f0b9`; PR #45 is integrated in this base and its work is unchanged here. Added `Engine/GuildActivityEvents.lua`, TOC load entry, focused suite, and matrix/runner updates. No Dashboard/presentation or notification edits.
- **Events** — Read-only `K.GuildActivityEvents.Records(limit)` projects only existing retained evidence: CTA outcome rows attached to the currently resolved operation revision, bounty claim `claimTimes` stamped by existing guild `L` events, and manual payout receipts from existing `M` ledger rows. It builds a roster index once, excludes unknown members and invalid/future times, creates stable guild-scoped event IDs, returns newest-first bounded records, and marks payout records `manual=true, verified=false`. Legacy human-readable claim timestamps do not qualify. The feature adds no SavedVariables or wire-format fields; older clients ignore the optional API.
- **Write validation** — `Celebrations.AcceptOutcome` now rejects non-integral/stale/future timestamps and invalid revisions at the API boundary. `Operations.RememberClaim` rejects malformed/future times and malformed claim maps before mutation. Existing permission checks and protocol stamps remain in force.
- **Focused validation** — `guild_activity_events.lua` 11/11, `bounty_ledger.lua` 37/37, `celebrations.lua` 26/26, `activity_sources.lua` 8/8, `activity_feed.lua` 21/21, changed-file `luac -p`, `bash -n tests/run_all.sh`, and `git diff --check` pass. `board_sync.lua` passed its 25 ordinary cases but its mixed-version reference-client case could not run because `/home/claude/ref/v4.9/KeepersWarCommand/KeepersWarCommand.toc` is absent from this environment. No protocol changed; native/mixed-version delivery remains unverified. Dashboard display and unread coverage remain follow-up UI work owned by the surface lead. No release.

### Claude: PR 46 integrated, Dashboard shows the new activity records (directive 7501135918)
- PR 46 (8af7f63) merged clean. Dashboard activity feed (`page.Records`) now reads `K.GuildActivityEvents.Records(40)`: CTA RESOLVED (completed calls), BOUNTY CLAIM and MANUAL PAYOUT rows beside all prior kinds (kills, deaths, calls, sightings, completed and posted bounties, rivalry last-encounters). Dedup is by the engine's stable event id; unknown kinds and zero or invalid amounts are dropped; a failing source cannot break the feed.
- Payout rows read "Manual record: <native coin icons> to X on Y"; the tooltip adds "Typed in by a guildmate. KWC does not verify or move any gold." Rows open the call or the bounty. Guild isolation and permissions are inherited (the engine requires the bound guild scope and roster-verified actors). Artwork unchanged; P0 safeguards untouched.
- Validation: activity_sources 12/12, guild_activity_events 11/11, activity_feed 21/21, activity_unread_ui 6/6, dev20_ui, pages_dev15/16, v3_pages, celebrations 26/26, bounty_ledger 37/37, chat_secret_values 4/4, toast_channels 16/16, kwc_load 38/38.

## 2026-12-08 — First-use initialization reliability (Codex)

- **Root cause/fix** — `Core.Init()` previously checked `KWCDB==nil` only after `Schema.Initialize()`, which creates an empty root for new installs. Fresh installs were therefore classified as returning users and skipped the already-designed one-time minimap discovery hint. Capture the fresh-install state before migration; the existing `PLAYER_LOGIN` flow consumes it once and never opens the optional tutorial.
- **Coverage** — `tests/first_use.lua` now asserts one hint on a fresh install and no repeated hint on a returning user. It also retains checks for empty-page rendering, no forced tutorial, preserved alert preference, and legacy bounty records. Updated matrix R with existing defaults, auto guild/faction binding and sync behavior, partition preservation, five SavedVariables, and native verification limits. No Dashboard, Guild Activity, engine wire protocol, permissions, partition semantics, or SavedVariables names changed.
- **Focused validation** — Lua 5.1.5: `first_use.lua` passed; `schema_migration.lua` 12/12; `tactical_consent.lua` 40/40; `guild_sync_health.lua` passed. `luac -p` for changed Lua files and `git diff --check` passed. Forever 1.60.1 login/roster timing, actual guild switching, and online/offline mixed-version discovery remain native-client checks.

## 2026-12-08 — Local streamer privacy foundation (Codex)

- **Base/scope** — Based on integrated dispatch `85bee7b` (PR #47 integration). Adds `Engine/Privacy.lua` before UI load and the focused `tests/privacy_streamer_mode.lua` suite. No active UI/presentation files, identity-sharing rules, protocol, permissions, guild partitions, or historical records are changed.
- **Claude interface contract** — `K.Privacy.Enabled()` reads local `KWCDB.settings.streamerMode` (unset/false by default); `SetEnabled(true|false)` changes only that local setting and refuses writes in schema read-only mode. UI rendering code calls `DisplayName(playerName)` on player-name fields and `DisplayLocation(value)` on location/coordinate text at the final local display boundary. Use the same helpers in row labels and tooltips. Never use them for record keys, lookup/search, author identity, permissions, guild scope, stored values, copies used by protocol code, or outbound messages. Alias mappings are memory-only, bounded to 512 identities, stable for the current mode session, and cleared on toggle; further names render as generic `Player`. Location values render as `Location hidden`. No UI surface is concealed until Claude wires these calls and adds the setting control.
- **Privacy boundary** — This is display concealment only. It does not change tactical map consent, any guild sync or enemy identity sharing, alerts, sharing permissions, SavedVariables records, or historic names/locations. Private KWCC source is absent and must be reviewed separately.
- **Focused validation** — `tests/privacy_streamer_mode.lua` verifies default-off behavior, alias consistency and memory bound, location redaction, preserved source records/coordinates, unchanged tactical-map sharing choice, unchanged guild partition, enable/disable, schema read-only refusal, and no Lua errors. Broader regression is not required for this cosmetic/local-only API. Native Forever display coverage remains for UI consumers after integration.

## PR #47 integration verification (Claude, cloud environment)

- **Integrated head** — PR #47 (`24aba87`, fresh-install discovery state captured before `Schema.Initialize()`) was already merged into `kwc3/war-room-dispatch` as `a00f203` on top of `b27d595` (Guild Activity feed). The diff against `b27d595` is exactly the four PR files; Guild Activity, approved art under `Media/Dispatch`, `UI/Dispatch/*` (frozen, not TOC-loaded) and the P0 compatibility safeguards are untouched.
- **One extra fix** — `UI/Design/Portrait.lua:196` had `'Fonts\FRIZQT__.TTF'` (invalid escape: LuaJIT refuses to load the file, Lua 5.1 silently drops the backslash). Now `'Fonts\\FRIZQT__.TTF'`.
- **Focused validation (Lua 5.1 and LuaJIT)** — `first_use` (fresh install gets exactly one discovery hint, returning user none, no forced tutorial), `schema_migration` 12/12, `tactical_consent` 40/40, `guild_sync_health`, `kwc_load` 38/38, `activity_feed` 21, `activity_sources` 12, `activity_unread_ui` 6, `guild_activity_events` 11, `guild_activity_state` 16. `tests/dispatch_board.lua` is stale while Dispatch is unloaded and was not run.
- **Limits** — Off-client fixtures only. No local Windows deployment, native rendering, package, main merge or publication is claimed.

## Streamer Mode UI (Claude, cloud environment; issue #11 directive 7520457799)

- **Integrated** — PR #48 head `1a7b611d0b4e0ec70934b795641541ef8fc02595` (Codex privacy engine: `K.Privacy.Enabled()`, `SetEnabled(bool)`, `DisplayName(name)`, `DisplayLocation(value)`) fast-forwarded onto `85bee7b` with no conflicts.
- **Toggle** — "Streamer Mode: hide player names and locations" card on the active V2 Settings page (default off, searchable, own jump button). Toggling hides any visible toast and tooltip and calls `K.UI.Refresh()` once.
- **Display boundary** — `UI/PrivacyDisplay.lua` (`K.PrivacyDisplay`: `Who`, `Where`, `Scrub`, `Say`, `OwnNames`) and the `P.Who/Where/Scrub/Concealed` aliases in `Pages/Common.lua`. Realm is dropped so one person keeps one alias. Applied at render time in Dashboard (activity, hot zones, watched, CTA, bounty cards), World PvP (feed, zone cards, enemy results, dossier, history, scout reports, map note, private note body), Leaderboards, Records, Rivalries (members), Bounties (list, dossier, claims, sightings), Calls to Arms (list, drawer, leadership, responses), Addon checker, the name context menu (title; "Copy name" hidden), Tactical Map tooltips/labels, portrait initials, and the shared list tooltip.
- **Alerts** — `Toast.Channel:Present` accepts typed hints (`names`, `zones`, `metaLocation`; `Toast.Notice` takes a 7th `hints` argument) and renders a concealed copy; the local player's own name is always scrubbed. Additive hints were added to the kill, killing-blow, death, bounty-spotted and watched-enemy toasts and the CTA notice. Chat notices from the kill, death, bounty, sighting and CTA-join paths go through `K.PrivacyDisplay.Say`. "Copy coordinates/location" actions are disabled while concealed.
- **Unchanged** — canonical records, search matching, roster/guild checks, permissions, sync and outbound messages, Tactical Map consent, guild identity, art, and the frozen Dispatch UI.
- **Known gaps** — editable form fields (bounty/CTA/scout forms, enemy search box, note editor) show what is typed or prefilled and are not rewritten; officer broadcast text is free text; minimap, guild-frame and header guild-name surfaces carry no player or location data; the Death/Kill toasts' enemy text is concealed as a player alias even if the killer is an NPC; `K.Say` calls outside the listed alert paths (diagnostics, usage hints) are untouched.
- **Pre-existing failures at the PR #48 head, not caused by this change** — `tests/alert_overview.lua:41` (still opens the retired `services` route) and `tests/nav_groups.lua` (expects the navigation without Guild Rivalries). Both fail identically on `1a7b611`.
- **Validation** — Lua 5.1 and LuaJIT: `tests/streamer_ui.lua` 18/18, plus the existing privacy, first-use, schema, tactical, activity, toast and page suites in `tests/run_all.sh --public-only` (all green except the two above). Off-client fixtures only; no native rendering, local deployment, package or release is claimed.

## RC development pass: faction parity, stale gates, dev.7 (Claude, owner directive 2026-12-08)

- **Base** — `kwc3/war-room-dispatch` at `caa859f`. No Codex handoff for the stale-gate repair (directive after 7520739403) had landed on GitHub, so this pass repairs those test expectations; no production routes changed.
- **Horde/Alliance parity** — Calls to Arms count fields were Horde-worded for every guild ("Horde present / Alliance seen"); they are now faction-relative (own faction first, "present"; other side "seen"), with the same `horde`/`alliance` data fields. Kill and death alert previews name the opposing faction instead of always "Alliance Rogue". The `/kt deathreport` usage hint no longer says "AlliancePlayerName".
- **Unidentified-attacker sentinel** — `Unidentified Alliance attacker` stays the wire value for every faction (mixed-version safe: 2.0.8 and earlier 3.0 receivers match it exactly). New `K.WorldPvPDeaths.IsUnidentifiedAttacker(k)` accepts either faction's wording; the death toast and the World PvP evidence label use it (V3 data already matched `^Unknown`/`^Unidentified`). The sentinel is never shown verbatim.
- **Streamer Mode NPC-killer gap (from the previous entry)** — resolved by analysis: `resolveAttacker` accepts only player or pet death-recap sources, so automatic killers are always players; the unidentified case has no name to alias. Only a victim-typed `/kt deathreport` name can be anything, and it stays concealed (fail-safe).
- **Stale gates** — `tests/alert_overview.lua` route list uses `rivalries` instead of the retired `services`; `tests/nav_groups.lua` expects the approved Guild Rivalries entry; `tests/bounty_dossier.lua:72` had an invalid `\I` escape that LuaJIT rejects (same class as the Portrait.lua fix).
- **Competitor references** — tracked files: none (the `Tiny Violin, Big Grudge` record title is unrelated). Two remaining issue #11 comments (7466439441, 7466561591) named the third-party addon; the name is now `[third-party addon]` (originals backed up privately). Git history unchanged.
- **Version** — `3.0.0-dev.7` (`K.build` `3.0.0-dev.7-dispatch-r1`) so the native test ZIP is distinguishable from dev.6.
- **Validation** — `tests/run_all.sh --public-only` GATE: PASS on Lua 5.1.5 and LuaJIT 2.1 (lupa-embedded runtimes; 84 suites per VM, syntax 209 files, TOC 94/0). New `tests/faction_parity.lua` 8/8 (fails on the pre-change code). Caveat: this environment's `luac` stand-in cannot list bytecode, so the global-write lint step did not actually run; changed files add no globals by inspection.
- **Limits** — Off-client fixtures only. No native rendering, local WoW deployment, main merge or publication is claimed.

## 2026-12-08 — Public package artwork preflight after 717fc6b (Codex)

- **Root cause** — `tools/package.py --public-only` delegates its mandatory public-art preflight to `tools/theme_art.py`. The active manifest and generated registry no longer contain Trogdor artwork, but `PHOENIX_ART.json` and the validator still declared Trogdor a required legacy skin and production pack. A clean package run therefore tried to read the deleted `Media/TrogdorScene.tga` from committed Git blobs and failed before ZIP creation.
- **Correction** — Removed the retired Trogdor skin and production art records from the active approved manifest and excluded that skin from the validator's active legacy ID set. Updated artwork validator fixtures to use Horde assets and added an active-inventory check. No check was removed: the remaining Horde, Alliance, Blood Moon, and five approved production packs continue through path, TGA header/length, dimensions, alpha, fallback, focal-point, registry parity, and inventory validation. `tools/package.py` still performs its normal byte identity, TOC coverage, file-type, development-file, and ZIP CRC checks.
- **Compatibility scope** — This changes only Python validation inputs and the public artwork manifest. It touches no Lua, SavedVariables, addon-message protocol, or runtime UI; no 2.0.8 migration or mixed-version behavior is altered.
- **Focused validation** — `tools/test_theme_art.py` 10/10; `tools/theme_art.py` passes; `tools/alert_art.py --check` validates all 10 plates (5.00 MiB). `schema_migration.lua` passes 12/12. A mixed KWC 2.0.8 release-checkout/dispatch harness run passes 31/31 on Lua 5.1.5 and LuaJIT after replacing the suite's incorrect “unknown 1.8.2 WORLDKB” expectation with the actual 2.0.8 compatible handler expectation; that temporary test adjustment is not committed. Runtime/data protocol and 2.0.8 saved-variable migration paths are unchanged. The committed package preflight/build will be verified after commit.

## KWC 3.0.0-RC1 release candidate (Claude; issue #11 directive 7524194831)

- **Base** — PR #49 (`4ec4dab345d89dad79ed20b086a3f9e01a9ccb05`, Codex: retired Trogdor art removed from the package preflight) is integrated on `kwc3/war-room-dispatch`. It changes only docs and `tools/`; the addon tree is identical to the natively tested dev.7 source `96c32f5`.
- **Release metadata (`36c9a2962b9f3a4562cd55ac9af3fa37c4dbd589`)** — TOC Title/Version/X-Build, `KWC.version` and `K.build` = `3.0.0-RC1`; `tests/kwc_load.lua` expectation. 3.0.0-RC1 notes on top of `CURSEFORGE_CHANGELOG.md`, `CHANGELOG.md`, `curseforge-metadata.json` (displayName, changelog, `releaseType` release, game version 1.60.1), a guild-neutral `CURSEFORGE_DESCRIPTION.md` without the removed Guild Hall/LFG/raid/WarSpoils features or the Raid Tools attribution (no Raid Tools file ships), `INSTALLATION.md`, `CURSEFORGE_UPLOAD_INFO.md` (pending record) and `README.md`.
- **Artifact** — `python tools/package.py --public-only` at `36c9a29`, full preflight (theme art, alert art, TOC, byte identity, file types, CRC): verify OK. `KWC-3.0.0-RC1-public-private-test.zip`, copied byte-for-byte as the upload name `KeepersWarCommand-3.0.0-RC1.zip`: 909 files, 20,803,404 bytes, SHA-256 `1d9cfa2a576a080b4e91613c21b48a90e170311b37fb745167842071ebd379b0`. Single top-level `KeepersWarCommand/`, Interface 16001, 94/94 TOC files, all five SavedVariables declared, no tests/archive/KWCC/markdown.
- **Runtime equivalence to the tested build** — against the dev.7 ZIP (`0ec61d5f…1258`): same 909 names; only `Engine/Core.lua` (version and build strings, two comment lines) and the TOC (Title/Version/X-Build) differ.
- **Focused checks** — `kwc_load` 38/38, `addon_checker_table`, `board_sync --public-only` 25/25, `universal_guild` on Lua 5.1 and LuaJIT; the extracted ZIP loads for Horde and Alliance with 0 errors.
- **Version note** — 2.0.8's update notice counts only plain `x.y.z` versions, so 2.0.8 clients will not print "newer release" for `3.0.0-RC1`; an RC1 client will likewise not be told about a later plain `3.0.0`. Addon Checker still lists the version. Runtime logic left unchanged after native testing.
- **Unverified coverage** — the owner's native approval is general: Alliance-specific native checks, live multi-client/mixed-version sync and faction-wide transport are not proven. Codex owns the real global-write lint and the mixed-version fixture expectations.
- **Not done** — no CurseForge upload, main merge, tag or history rewrite.
