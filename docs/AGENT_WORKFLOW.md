# Agent workflow on GitHub

Adapted from the Shaggy Ink Farms workforce conventions (labels, claim/handoff/completion comments, one conversation per issue). It adds no paid services and changes no merge rule. Engineering rules stay in [DEVELOPMENT_WORKFLOW.md](DEVELOPMENT_WORKFLOW.md).

## Agents

| Label | Owns |
| --- | --- |
| `agent:claude` | UI implementation and integration |
| `agent:codex` | Engines, compatibility, packaging, asset conversion |
| `agent:dot` | Visual acceptance, release copy, coordination |
| `agent:owner` | Approvals and decisions (pair with `needs-owner`) |

Exactly one `agent:*` label per issue. A handoff swaps it to the receiver.

## Labels

Defined in `.github/labels.yml`; apply with `python3 tools/sync_labels.py --apply` (dry run without `--apply`; never deletes). Groups: `agent:*`, `status:*` (`ready`, `in-progress`, `in-review`, `blocked`), `priority:P0-P3`, `risk:low|medium|high`, `type:*` (`task`, `defect`, `handoff`, `decision`, `release`, `research`), `area:*`, plus `needs-qa`, `needs-owner`, `do-not-merge`.

## Lifecycle

1. **Assign.** File an issue from a template (task, handoff, defect, owner decision). Add one `agent:*` label.
2. **Route (automatic).** `.github/workflows/agent-routing.yml` runs on `main`: on an `agent:*` label it removes any other agent label, sets `status:ready` unless the issue is blocked or in review, and comments the pickup instruction. A new `status:*` label replaces the previous one. A pull request whose body says `Closes|Fixes|Refs #n` moves issue `#n` to `status:in-review`.
3. **Claim.** The agent replies, then sets `status:in-progress`:
   ```
   CLAIM agent:<label> · <UTC time>
   Plan: <one or two sentences>
   Branch: <branch>
   Overlap check: <issues, PRs, branches searched>
   Expected next update: <UTC time within 48 hours>
   ```
4. **Handoff and dependencies.** Swap the agent label to the receiver and comment. Name a dependency as `Blocked by #n` and set `status:blocked`; the blocker's completion comment tells the receiver to set `status:ready`.
   ```
   HANDOFF agent:<from> → agent:<to> · <UTC time>
   State: <done, verified, where it lives: branch, commit, PR>
   Verified: <checks actually run, or "none">
   Not verified: <what the receiver must not assume>
   Needed from you: <deliverable and acceptance criteria>
   Blockers: <exact blocker and who clears it, or "none">
   ```
5. **Review.** Open the PR ready for review. `needs-qa` for `risk:medium|high`. The QA comment states `QA VERDICT: GO | CONDITIONAL GO | NO-GO · head <sha>`; a new push invalidates it.
6. **Complete.**
   ```
   COMPLETE agent:<label> · <UTC time>
   Outcome / References / Verification / Known limitations / Next action and owner
   ```
   Close the issue only after the work is merged with owner approval; otherwise leave it `status:in-review` or `needs-owner`.

## Unchanged restrictions

- No merge to `main` or an integration branch, branch deletion, force push or public release without the owner's explicit approval for that action. `do-not-merge` means hold.
- No CurseForge or other publication. Private KWCC material never enters this repository. Owner screenshots stay private.
- The workflow never merges, approves, closes, or edits branch protection. At the time of writing `main` has no branch protection; the owner-approval rule is a convention, not an enforced check.
