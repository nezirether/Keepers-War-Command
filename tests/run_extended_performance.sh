#!/usr/bin/env bash
# Opt-in larger client-count/load suite. Never part of tests/run_all.sh.
set -euo pipefail
cd "$(dirname "$0")/.."
export KWC_EXTENDED_PERF=1
suites=(
  tests/tactical_map.lua
  tests/network_stress.lua
  tests/guild_sync_officer_recovery.lua
  tests/guild_sync_release_gate.lua
  tests/guild_services.lua
  tests/guild_lfg_runtime.lua
)
for vm in luajit lua5.1; do
  command -v "$vm" >/dev/null 2>&1 || { echo "SKIP: $vm unavailable"; continue; }
  for suite in "${suites[@]}"; do
    echo "== $vm $suite (extended performance) =="
    "$vm" "$suite"
  done
done
