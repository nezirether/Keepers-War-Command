#!/usr/bin/env bash
# KWC 3.0 UI framework gate: runs the design suites on every available Lua runtime.
# Run from the repository root. Kept separate from run_all.sh until E0 folds it in.
set -u
fail=0
vms=()
for vm in luajit lua5.1; do command -v "$vm" >/dev/null 2>&1 && vms+=("$vm") || echo "SKIP: $vm unavailable"; done
[ ${#vms[@]} -gt 0 ] || { echo "DESIGN GATE: FAIL (no Lua runtime)"; exit 1; }
for f in KeepersWarCommand/UI/Design/*.lua KeepersWarCommand/UI/V3/*.lua; do luac5.1 -p "$f" || fail=1; done
g=$(for f in KeepersWarCommand/UI/Design/*.lua KeepersWarCommand/UI/V3/*.lua; do luac5.1 -l -p "$f" | grep SETGLOBAL | grep -v -E '; (KWC|KWCDB)$' | sed "s#^#$f #"; done)
[ -z "$g" ] && echo "no unexpected global writes" || { echo "$g"; fail=1; }
for t in tests/design_core.lua tests/design_widgets.lua tests/design_art.lua tests/design_assets.lua tests/v3_pages.lua tests/v3_rivalries.lua tests/v3_worldpvp.lua tests/v3_settings.lua tests/v3_cta.lua tests/v3_records_services.lua tests/v3_ledger.lua tests/v3_engine_integration.lua tests/v3_isolation.lua tests/v3_textures.lua tests/v3_preview.lua tests/v3_identity.lua; do
 for vm in "${vms[@]}"; do
  out=$($vm "$t" 2>&1); rc=$?
  echo "$(echo "$out" | tail -1)  [$vm]"
  [ $rc -eq 0 ] || { echo "$out" | grep -v '^PASS' | head -8; fail=1; }
 done
done
[ $fail -eq 0 ] && echo "DESIGN GATE: PASS" || { echo "DESIGN GATE: FAIL"; exit 1; }
