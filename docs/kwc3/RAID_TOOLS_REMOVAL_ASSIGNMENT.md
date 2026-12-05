# Assignment E12 — sideline Raid Tools (dependency-safe)

Owner directive (issue #11, 2026-12-05): remove Raid Tools from active 3.0 scope and release packages, preserve source/history in a non-shipping location, preserve all SavedVariables, no destructive deletion. Owner: Codex. Base: `kwc3/integration` after PRs #13 and #14. Do not merge to `main` or publish.

## Audit (static, on integration + #13 + #14)
- **Raid code:** `Engine/RaidTools/**` (49 Lua files, 1.4 MB, ~27k lines), `Engine/RaidToolsBridge.lua`, `RaidToolsHost.lua`, `RaidCommand.lua`, `RaidSignup.lua`, `WarSpoils.lua`, `WarSpoilsPreview.lua`, `UI/Pages/Raids.lua`, `RaidSpoils.lua`, `RaidSpoilsPreview.lua`, `UI/KRTTheme.lua`.
- **Libraries living inside `Engine/RaidTools/Libs/`:** LibStub, CallbackHandler, AceComm/ChatThrottleLib, LibSerialize, LibDeflate, LibSharedMedia. Non-raid code only mentions AceComm in comments (`Network.lua`), so none is needed by PvP/guild code today. Confirm with a fresh grep and keep any that turn out to be used.
- **SavedVariables line in the TOC:** `KWCDB, KeepersRaidToolsDB, KeepersRaidToolsAttendanceDB, KeepersRaidToolsRosterDB, KRTForeverNotesDB`.

## Hard rules (data preservation)
1. **Keep all five names on the `## SavedVariables:` line.** If a name is dropped, the client stops loading it and rewrites the file without it at logout, which is silent data loss. Add an inert loader that only declares/holds them.
2. **Keep `raidSignups` and `warSpoils` in `Core.lua` `guildFields`** and keep `raidCommand`/`raidCommandTemplates` handling in `K.Init`. Removing them from `guildFields` leaves the data at the root during guild swaps and leaks it across guild partitions. The QA test `docs/kwc3/qa/rollback_real_2_0_8.lua` already checks these fields survive.
3. **No deleting or rewriting `KWCDB`/`KeepersRaid*` data**; no schema migration step may touch raid keys.
4. **Archive first:** create tag/branch `archive/raid-tools-2.0.8` at the pre-removal commit and a non-shipping `archive/raid-tools/` README listing the commit. History stays in Git; do not squash or rewrite it.

## Required unguarded-call fixes before any file is removed
- `UI/Pages/Dashboard.lua:345` calls `K.WarSpoils.View()` with no nil guard and `:546` uses `K.RaidSignup`. Guard or remove the spoils/raid dashboard cards first, otherwise the Dashboard errors.
- `Engine/Sync.lua:793` and `UI/Commands.lua:102` call `K.RaidSignup` behind `if`; confirm they stay no-ops.
- `UI/Adapter.lua:18,26` maps legacy tool names to `'raids'`; `UI/WarRoom.lua:34` `HALL` lists `Raid Operations`. Remove from navigation but keep the legacy-name mapping from throwing.
- `Core.lua` `K.Init` reads `d.raidCommand`; keep it nil-safe.

## Boundary: raid-specific vs general guild coordination
- **Sideline:** Raid Tools modules (ready check/screen, gear audit, cooldown roster, BR counter, combat timer, don't-release, attendance, encounter phases, boss data, notepad, auto-invite), Raid Command, WarSpoils (+preview), raid templates, raid sign-ups tied to raid sessions.
- **Keep:** Calls to Arms/SOS (`Operations.lua`, `CTAJoin.lua`), guild events/LFG/services/records, alerts and sounds, tactical intelligence. Decide explicitly whether `RaidSignup` backs any general guild event RSVP before removing it; if so, split the general part out instead of deleting it.
- **KWCC:** the private officer/recruitment addon is expected to depend only on the integration contract (`K.integrationVersion=1`). KWCC source is not visible from this repository, so unverified: the private-repo owner must confirm KWCC does not call `K.RaidTools`, `K.RaidSignup`, `K.RaidCommand` or `K.WarSpoils` before this lands. Do not change that contract or add KWCC source here.

## Steps
1. Tag/branch archive and archive README (rule 4).
2. Add nil-guards listed above, with tests proving the Dashboard, `/kt` and Sync load with `K.RaidSignup`/`K.WarSpoils` absent.
3. Remove raid pages from nav and Settings; remove raid-only slash commands; keep a one-line notice if a legacy `/kt raids` is used.
4. Take raid files out of the TOC and the package manifest; keep the SavedVariables declaration (rule 1). Re-grep for lib users first (see Audit).
5. Move raid-only suites (`raid_command_sync`, `raid_settings`, `raid_tools_initialization`, `raid_tools_ui`, `warspoils`, `battle_res`) to the archive; keep a data-preservation test.
6. Update `tools/package.py` so the public ZIP excludes raid source; keep the leak-guard for KWCC.

## Acceptance criteria
- A 2.0.8 SavedVariables fixture that contains raid data loads on the new build, round-trips, and is unchanged (deep-equal on all five SavedVariables and on `raidSignups`, `warSpoils`, `raidCommand`).
- Real 2.0.8 still loads data saved by the new build (extend `docs/kwc3/qa/rollback_real_2_0_8.lua`).
- `bash tests/run_all.sh --public-only` passes on Lua 5.1 and LuaJIT; no references to removed modules (lint for undefined globals).
- Public ZIP contains only `KeepersWarCommand/`, no `RaidTools` files, no KWCC source; size drop reported.
- Guild-isolation tests still pass (`guild_sync_security`, `guild_sync_audit`, partition tests).
