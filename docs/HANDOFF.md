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

## 2026-12-06 — visual iteration install support

- **Scope and base** — Added an optional Windows PowerShell install/rollback helper and native screenshot workflow on `work-laptop/development` at `ed0edf159b8ed7891238c04377ecd467335c307c`, based on `33e7efbfa5d09e8ee34a0f122e5eccf84b5e9086`. Claude remains the sole UI implementation owner. The current verified `kwc3/consolidated-qa` head is `2730a2470db533221133aaa2329b2fd4b89280f2`; it is not modified by this helper work.
- **Changes** — `tools/kwc_visual_install.ps1` accepts explicit ZIP and AddOns paths, checks expected SHA-256 when supplied, validates the single addon ZIP root and TOC, defaults to dry-run, preserves timestamped addon-folder backups, and supports dry-run/apply rollback. `docs/kwc3/VISUAL_ITERATION.md` gives install, rollback and screenshot capture steps. The script does not touch WTF, SavedVariables, credentials, other addon folders or the game executable. No art was converted; no 529-texture asset was changed or approved.
- **Checks** — `git diff --check` passed. PowerShell and WoW Forever are unavailable in this Linux environment, so Windows execution and native rendering remain unverified. No broad regression/stress suite was run. No install ZIP was built because Claude's dev-only `/kt visual` candidate and exact build artifact are not yet available.
- **Next action** — Claude can cherry-pick this helper into the first preview build. After the exact ZIP arrives, run the helper's dry-run, validate checksum/layout, and install/capture in Forever; retain backup and SavedVariables. Obtain Dot's individual art acceptance before any conversion or public package inclusion.
