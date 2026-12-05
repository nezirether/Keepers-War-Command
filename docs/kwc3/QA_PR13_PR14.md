# Independent QA — PR #13 (E0) and PR #14 (E2)

QA by Claude on 2026-12-05. Real Lua 5.1.5 and LuaJIT 2.1 (both installed in this environment) were used, so the dual-runtime gap in the Codex handoffs is closed. Nothing was merged, packaged or published. QA worktrees were local only; the combined candidate was a throw-away local merge.

## Heads verified
| Item | SHA |
|---|---|
| `kwc3/integration` (base) | `9e7545229c0e3f28d457cc95141fa0468d0bcd39` |
| PR #13 `kwc3/e0-gate-hygiene` | `fabf7e500b3091533f7c6ace9836d7f907400d7c` |
| PR #14 `kwc3/e2-schema-migration` | `4e52300724bb8e706c55b50a31f7c61599cc826f` |
| Combined candidate (local, QA only) | integration + #13 + #14, conflicts hand-resolved |

## Results (`bash tests/run_all.sh --public-only`, both runtimes)
| Candidate | Result | Suites run (each on LuaJIT and Lua 5.1) |
|---|---|---|
| PR #13 alone | **GATE: PASS** | 50 / 50 pass on both |
| PR #14 alone | GATE: FAIL — only the known lint false positive `SLASH_KWCTACTICALMAP1` (fixed by #13); every suite passes, `schema_migration` 9/9 on both | 17 |
| Combined | **GATE: PASS** | 51 / 51 pass on both (`schema_migration` 9/9 on both) |

Extra suites that #13 leaves out of the gate, run by hand on the combined tree on both runtimes: `components` 22/22, `dev20_ui` 20/20, `dev37_ui` 11/11, `guild_sync_audit` PASS, `guild_sync_security` PASS, `battle_res` PASS. `mixed_release` (real 2.0.8 peer from `main` beside the candidate): 32 pass, 1 fail, and that one failure is "the two builds differ" because both report 2.0.8; it fails identically on the unmodified baseline. `zip_install` needs the private KWCC folder and was not run.

## Independent migration and data-preservation tests (both runtimes, committed under `docs/kwc3/qa/`)
- `rollback_real_2_0_8.lua`: migrate a legacy root with the E2 code, then boot the **real 2.0.8** from `main` on the migrated data. 6/6 pass: no Lua errors, legacy ops/bounties/PvP kept, `raidSignups`, `warSpoils`, `raidCommand` and `KeepersRaidToolsDB` preserved, schema marker left in place, re-migration is stable. The PR #14 test says it checks the "2.0.8 code path" but actually loads the new code, so this closes that gap.
- `safe_mode_future_schema.lua`: a `schemaVersion=99` root stays byte-identical after login, four gameplay events and 180 s of traffic from a second client; no Lua errors. The unmodified baseline mutates the same root (310 bytes), so safe mode does real work.

## PR #13 — GO
- Diff is tests/docs only. No addon runtime source changed, no KWCC source, no private data.
- Gate now fails when no runtime is found and reports skipped runtimes.
- Non-blocking: (1) handoff says 52 suites, the list has 50; (2) `args` is declared outside the per-runtime loop, so a second runtime receives `--public-only` twice (harmless); (3) `guild_sync_security`, `guild_sync_audit`, `components`, `dev20_ui`, `dev37_ui`, `battle_res` pass on both runtimes but are not in the gate. The first two guard guild isolation and should be added; (4) handoff says the raid scope correction was added to the audit/visual spec, but those files are not in this PR's diff.

## PR #14 — GO, conditional on merging #13 first
- Additive migration, newer/malformed schema fails closed, nothing deleted; `KWCDB` name, guild partitions and archive untouched; SavedVariables line unchanged.
- Needed before the combined integration merge: PR #14 conflicts with #13 in `tests/run_all.sh` (suite list) and `docs/HANDOFF.md`. Resolution: #13's list plus `tests/schema_migration.lua` right after `kwc_load.lua`; keep both HANDOFF entries. Rebase #14 after #13 lands.
- Non-blocking: backups store `schemaVersion=nil` (empty table) as the "before" state, which is correct but worth a comment; `fresh = KWCDB==nil` in `K.Init` is never true because other modules create `KWCDB` at load. That was already true on the baseline (verified), so it is not a regression, but E2 should not rely on it. Safe mode blocks Core's handler only; the test above shows no other module mutated the root in the scenarios covered, but later modules must check `K.Schema.readOnly` themselves.

## Boundaries
No KWCC files exist on `kwc3/integration`, #13 or #14 (0 matches under `KeepersWarCommand_Command/`). No secrets or private repo references added.

## Not verified
In-game behaviour, real SavedVariables, `/reload` rollback, `network_stress`, `guild_sync_recovery_probe`, `update_notice`, `zip_install`, and anything touching private KWCC.
