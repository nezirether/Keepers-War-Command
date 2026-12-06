## Summary
What changed and why. Link the issue (`Closes #n` only if merging completes it).

## Owner and risk
- Agent label:
- Risk class (`risk:low|medium|high`) and why:
- Overlap check (open PRs and branches searched):

## Verification (only checks actually run)
- [ ] Focused Lua suites on Lua 5.1 and LuaJIT (list them)
- [ ] `bash tests/run_all.sh --public-only`
- [ ] `bash tests/run_design.sh` (UI changes)
- [ ] Package built and verified (`python3 tools/package.py --public-only`)
- [ ] In-game check (state client build; otherwise say "not verified in a client")

Results observed:

## Not verified / known limitations

## Boundaries
- [ ] No private KWCC material, credentials or owner screenshots added
- [ ] Historical SavedVariables and protocol compatibility preserved

## Approval
- Independent QA verdict (required for medium/high): <link>
- Owner approval (required to merge): pending
