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

## 2026-12-06 — KWC 3.0 dev.4 P0 runtime recovery (Codex)

- **Scope and source** — Runtime-only recovery on `kwc3/visual-dev3`, based on Claude's current source head `01464f3dbafd595b6e0f4f1ffdf8e13d5032aa9c`. No art, UI redesign, engine behavior change, SavedVariables migration, or private KWCC content.
- **Corrections** — Toast channel startup now falls back to a Kit-based action button if the WarRoom skin factory is absent or fails, preserving channel initialization and reporting the mismatch once. Button enabled/selected/toggle state reads are secret-safe and fail closed; a secret toggle cannot mutate state. Leaderboard Refresh uses one guarded refresh path (the engine's `RefreshMyStats` already requests peers) and redraws even if the native call fails. The active addon source contains no `PLAYER_FACTION_CHANGED` registration. Manifest/runtime version is `3.0.0-dev.4`; `/kt instancestatus` exposes the unique internal build ID `3.0.0-dev.4-p0-r1`.
- **Provenance** — Owner's prior dev.3 artifact was reported at PR #24 comment 7449733727 as built from `2cbe78f` with SHA-256 `8e6551bb7bc160a851793d07d84940e70ad40d96362954510219d10e9af23ba9`. The failed native package is not available in this workspace for byte comparison, so its exact installed source remains unverified. Dev.4 packaging should use `tools/package.py --public-only` after this source is committed; the tool builds from Git blobs, checks the single public addon root and TOC paths, and compares every ZIP entry with the source commit. Dot owns successor package/hash verification.
- **Focused validation** — `tests/dev4_runtime.lua` 11/11, `tests/kwc_load.lua` 38/38, `tests/v3_settings.lua` 19/19, and `tests/v3_identity.lua` 9/9 passed through the harness using available `texlua` with a temporary Lua 5.3 `setfenv` compatibility shim. These are focused simulated-client checks, not Lua 5.1/LuaJIT or native Forever proof. `git diff --check` and TOC path checks pass. No large suites or stress simulations were run.
- **Next action** — Push the exact source on the existing PR #24 branch. Claude to review the runtime delta and Dot to prepare/verify one public-only internal dev.4 ZIP from the committed tree. Owner to verify clean install, visible build ID, live `/kt` and Settings, Refresh, secret-safe controls, and updated-peer identity in Forever. No merge, publication, or RC claim.

## 2026-12-06 — KWC 3.0 dev.5 leaderboard consolidation, step 1 (Claude)

- **Scope and base** — Resumed `kwc3/visual-dev5` at `6c6275e` on `claude/dreamy-hamilton-8o1g6l`. Existing presentation is continued, not restarted. No new features, engine, SavedVariables, or compatibility changes.
- **Change** — Leaderboard row, detail and bounty portraits are now clipped to a circle with the client's own `TempPortraitAlphaMask` (ring backing and face/race art), so the square face no longer pokes out behind the round original portrait ring. Guarded: a client without `CreateMaskTexture` keeps the previous square portrait and reports `state.circular=false`. Native mask rendering is not proven here; owner/Dot to confirm in Forever.
- **Review of the rest of the board** — Row/podium stacking, header alignment, tab/search/My rank/Refresh layout and pager placement were reviewed against the code and left as committed at `6c6275e`; no further edits without a native screenshot to judge against V2.
- **Open for Codex** — Matching metallic frame integration (`D.Art.frameEdge`/`frameCorner` remain empty until Codex delivers validated art); Codex to deliver the art and registration so the edge and corner can be reviewed together.
- **Validation** — Lua 5.1.5: `design_widgets` 48/48, `design_art` 15/15, `v3_pages` 32/32, `v3_preview` 38/38, `v3_textures` 17/17. No full gate, no package, no PR, merge or publication.
- **Next action** — Dot visual milestone gate; then one consolidated private dev.5 preview from a committed revision.
