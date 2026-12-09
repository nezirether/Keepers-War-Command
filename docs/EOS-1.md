# EOS-1 repository operations

EOS-1 is the standing engineering operations standard. This repository owns its implementation details and release decisions.

## Work and authority

Use one coordination issue per workstream. Dot coordinates; Codex owns engineering, Claude owns presentation where applicable, and ChatGPT supports product and artwork. Appoint a reviewer who did not author the change. Use the repository's current workstream, not a competing branch or build. Review exact paths before granting an exclusive write window. Record owner, starting SHA, allowed paths, expected end or checkpoint, and the handback. No overlapping writes to production files.

Record assignment, delivery, pickup, execution, completion and independent verification separately. Assignment and pickup receipts include repository, issue, PR, branch, base SHA, scope, acceptance criteria and restrictions. Handback includes exact head, paths, commands/results, artifacts and SHA-256, blockers and explicit return of the write window. Key deduplication by repository, assignment, head SHA and transition. Re-read the branch and issue before reassignment. Reuse an existing verified coordinator or supported runner; a label, mention or poll is not execution. If invocation fails, record the failure, try the existing authorized route once, and report the blocker if neither works. Never reassign while another writer may still be active.

## Verification, secrets and release

Use short-lived branches and PRs. Never push directly to production, force-push protected branches, auto-merge, or bypass independent QA. Record PASS, FAIL, NOT RUN or BLOCKED with the exact SHA and evidence. Checks and independent review must cover the final head; a changed head invalidates stale signoff. Native and production tests are separate from fixtures and CI.

Use read-only pull-request CI without production credentials, write tokens, release jobs or privileged execution of untrusted PR code. Pin external actions to full SHAs. Never copy private code/data, tokens, diagnostics or unlicensed media into public branches or packages. Preserve history and working releases.

Build one authoritative development artifact per approved milestone. Record exact commit, filename, SHA-256, manifest, install notes, compatibility and limitations. Verify integrity and a usable private download route. Redistribution rights and repository visibility still apply: never upload private media to a public repository or to an unauthorized service.

Owner approval is explicit and specific to the final SHA and action. Merge, deployment, and public publication are separate gates. Record target/channel and rollback; only publish the exact accepted artifact. Verify the real download or live result before marking complete. A successful workflow does not authorize release.

Require PRs and block force pushes and deletions on production branches wherever GitHub supports enforcement. Add proven stable CI checks after they run on that target branch; verify independent reviewers are eligible before requiring approvals so access is not disrupted. Keep procedural gates where a plan or permissions block enforcement, and label them honestly as procedural.

## Repository-specific controls

The public main and the clean-slate development stream are separate. Maintain one clean-slate workstream and preserve past releases. Never expose KWCC files. Existing agent-routing is routing evidence only. This draft targets clean-slate and runs its own M0/M1 and War Room suites. Public main and its existing routing workflow are unaffected.
