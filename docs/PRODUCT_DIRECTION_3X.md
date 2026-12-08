# KWC 3.x — Never Fight Alone
Owner approved December 8, 2026. Preserve verified RC1 baseline; no release or merge implied.
## Product contract
Detect → Dispatch → Rally → Engage → Record. Solo value, guild amplification, Horde/Alliance parity, Blizzard-native UI. No Raid Tools, general LFG, Guild Services or Guild Rivalries. Preserve saved data and required licenses. No competitor references.
## Roadmap
- 3.0.1 Rapid Response: player-initiated emergency binding, direct actionable alerts, responder status, location consent, after-action report, nonurgent post-combat digest.
- 3.0.2 Combat Intelligence: watchlist, bounty recognition, tooltip intel, observed abilities and explicitly inferred spec. Validate native API before nameplate/target integration.
- 3.0.3 Bounty Economy: existing pledges extended, transparent allocations, manual confirmation unless verified authoritative payment evidence exists.
- 3.1 Allied War Network: explicitly opted-in officer-approved guild pacts; private guild data remains private; no faction-wide broadcast by default.
- 3.2 Battlefield Operations: voluntary escorts, patrols and operation history, no raid management.
## Rapid Response architecture
Reuse existing Calls to Arms, communications, records, map and alert services. Inspect exact source before changing. Stable call IDs scoped to guild and sender; bounded deduplication; versioned backwards-compatible messages; validated state transitions open/responding/resolved/expired; responders keyed by stable identity; explicit arrival only or supported location evidence; no fake waypoint or enemy counts. No implicit victory or kill attribution. Use existing eligible World PvP ledger, separate lifetime and BG totals. Respect suppression and streamer mode, consent, rate limits, combat restrictions and reload persistence. No automated targeting or gold transfers.
## Execution
Codex owns engineering and API validation; Claude CLI sole UI lead, using existing Dispatch Board, no new tab; Dot release coordination and focused independent QA. One branch, sequential handoffs, no competing builds. Keep RC1 unchanged. Verify native Horde and Alliance, multiplayer sync, duplicate reports, reload and upgrade; no publication without release gate. Pilot Keepers and outside guilds; measure calls answered and repeat use.
