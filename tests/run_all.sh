#!/usr/bin/env bash
# KWC 2.0 private-build gate. Run from the repository root.
# Requires lua5.1, luac5.1 and luajit on PATH.
set -u
fail=0
public_only=0
[ "${1:-}" = "--public-only" ] && public_only=1
addons="KeepersWarCommand"
suites="tests/kwc_load.lua tests/rivalries_nav.lua tests/e12_public_scope.lua tests/schema_migration.lua tests/integration_contract.lua tests/identity_rename.lua tests/board_sync.lua tests/alerts.lua tests/killing_blows.lua tests/enemy_identity.lua tests/enemy_dossier.lua tests/universal_guild.lua tests/first_use.lua tests/privacy_streamer_mode.lua tests/streamer_ui.lua tests/bounty_dossier.lua tests/guild_frame_link.lua tests/standalone_usability.lua tests/addon_checker_table.lua tests/world_pvp_page.lua tests/world_pvp_guild_partition.lua tests/world_pvp_guild_ui.lua tests/world_pvp_feed_recovery.lua tests/personal_combat_stats.lua tests/personal_enemy_notes.lua tests/v3_identity.lua tests/historical_deaths.lua tests/appearance_gallery.lua tests/name_echo.lua tests/celebrations.lua tests/alert_art.lua tests/alert_layout.lua tests/alert_overview.lua tests/alert_placement.lua tests/activity_feed.lua tests/bounty_menu.lua tests/bounty_ledger.lua tests/guild_services.lua tests/guild_sos.lua tests/guild_rivalries.lua tests/guild_sync_health.lua tests/guild_sync_recovery_pagination.lua tests/hot_zones.lua tests/minimap_launcher.lua tests/nav_groups.lua tests/pages_dev15.lua tests/pages_dev16.lua tests/pages_dev18.lua tests/pages_dev19.lua tests/dev20_ui.lua tests/dev37_ui.lua tests/components.lua tests/perf_map.lua tests/personal_failure.lua tests/pvp_leaderboard.lua tests/weekly_boundary.lua tests/weekly_archive.lua tests/leaderboard_weekly_selector.lua tests/sos_absent.lua tests/sos_lifecycle.lua tests/sos_priority.lua tests/tactical_compat.lua tests/tactical_consent.lua tests/tactical_interop.lua tests/tactical_live.lua tests/tactical_map.lua tests/tactical_openmap.lua tests/watchlist.lua tests/watchlist_identity.lua tests/watchlist_identity_ui.lua tests/winter_veil.lua tests/world_pvp_board.lua tests/faction_board_protocol.lua tests/faction_board_store.lua tests/competitive_ranks.lua tests/guild_activity_state.lua tests/guild_activity_events.lua tests/activity_unread_ui.lua tests/bounty_standings_ui.lua tests/toast_channels.lua tests/chat_secret_values.lua tests/leaderboard_roster_scale.lua tests/activity_sources.lua tests/faction_parity.lua"
if [ $public_only -eq 0 ]; then
 addons="$addons KeepersWarCommand_Command"
 suites="$suites tests/kwcc_security.lua"
fi
echo "== Lua 5.1 syntax (luac5.1 -p) =="
n=0;bad=0
while IFS= read -r f; do n=$((n+1)); luac5.1 -p "$f" || { echo "SYNTAX FAIL $f"; bad=$((bad+1)); }; done < <(find $addons tests -name '*.lua' -not -path 'tests/legacy/*')
echo "syntax: $n files, $bad errors"; [ $bad -eq 0 ] || fail=1
echo "== TOC manifests =="
for addon in $addons; do
  toc="$addon/$addon.toc"; miss=0; cnt=0
  grep -q '^## Interface: 16001' "$toc" || { echo "FAIL $toc Interface"; fail=1; }
  while IFS= read -r line; do
    line="${line%$'\r'}"; [[ -z "${line// }" || "$line" == \#* ]] && continue
    cnt=$((cnt+1)); [ -f "$addon/${line//\\//}" ] || { echo "MISSING $addon/$line"; miss=$((miss+1)); }
  done < "$toc"
  echo "$toc: $cnt files, $miss missing"; [ $miss -eq 0 ] || fail=1
done
if [ $public_only -eq 0 ]; then
grep -q '^## Dependencies: KeepersWarCommand$' KeepersWarCommand_Command/KeepersWarCommand_Command.toc && echo "KWCC requires KWC: yes" || { echo "FAIL KWCC dependency"; fail=1; }
fi
echo "== Global-write lint (own files) =="
g=$(for f in $(find KeepersWarCommand/UI KeepersWarCommand/Engine -maxdepth 1 -name '*.lua'; find KeepersWarCommand/UI/Pages ${addons#KeepersWarCommand} -name '*.lua'); do luac5.1 -l -p "$f" | grep SETGLOBAL | grep -v -E '; (KWC|KWCDB|KWCC|KWCCDB|SLASH_KEEPERSWARCOMMAND[0-9]|SLASH_KWCTACTICALMAP1|KeepersRaidTools[A-Za-z]*|KRTForeverNotesDB)$' | sed "s#^#$f #"; done)
[ -z "$g" ] && echo "no unexpected global writes" || { echo "$g"; fail=1; }
echo "== Suites (LuaJIT and Lua 5.1) =="
vms=()
for vm in luajit lua5.1; do
  if command -v "$vm" >/dev/null 2>&1; then vms+=("$vm"); else echo "SKIP: $vm unavailable"; fi
done
[ ${#vms[@]} -gt 0 ] || { echo "GATE: FAIL (no Lua runtimes available)"; exit 1; }
for t in $suites; do
  for vm in "${vms[@]}"; do
    args=()
    if [ $public_only -eq 1 ] && [ "$t" = tests/board_sync.lua ]; then args+=(--public-only); fi
    out=$($vm "$t" "${args[@]}" 2>&1); rc=$?
    echo "$(echo "$out" | tail -1)  [$vm]"
    [ $rc -eq 0 ] || { echo "$out" | grep -v '^PASS' | head -5; fail=1; }
  done
done
[ $fail -eq 0 ] && echo "GATE: PASS" || echo "GATE: FAIL"
exit $fail
