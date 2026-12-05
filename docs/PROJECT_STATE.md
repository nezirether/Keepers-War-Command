# KWC project state

## Integrated baseline and branch roles

The public repository is integrated on `main`; release 2.0.8 is at `9e7545229c0e3f28d457cc95141fa0468d0bcd39` (Interface 16001). KWC 3.0 work uses `kwc3/<task>` branches targeting `kwc3/integration`; do not target `main` or publish without owner acceptance. Preserve existing home-only branches and unpushed work.

## Product scope and distribution

KWC 3.0 is a World PvP and guild management platform. Preserve the War Room, lifetime World PvP HK leaderboard (excluding battleground kills), bounties, alerts and sounds, tactical intelligence, calls to arms/SOS, guild services, guild records, and guild sync. Raid Tools, raid scheduling and command, WarSpoils, and general-purpose LFG are excluded from the active 3.0 product and archived. Preserve all existing SavedVariables and guild partition data. Keep public KWC and restricted KWCC distributions separate. KWCC source is not present in this public repository; do not add it here. The E12 candidate must not integrate until KWCC dependency compatibility is verified.

## Runtime and repository map

- [Manifest](../KeepersWarCommand/KeepersWarCommand.toc): WoW Forever 1.60.1, Interface 16001. It preserves all five historical SavedVariables names while excluding archived Raid Tools and LFG source from the active TOC.
- [KeepersWarCommand/](../KeepersWarCommand/) is the public addon. `Engine/` contains PvP, identity, guild, operations, alert, and tactical systems; `UI/` contains the War Room and pages. Raid Tools and general-purpose LFG are excluded from the active 3.0 product; their source archive and pre-removal checkpoint are recorded in [archive/e12](../archive/e12/README.md).
- [tests/](../tests/) contains standalone Lua suites driven by the simulated WoW client in `tests/harness/wow.lua`. `tests/run_all.sh --public-only` is the public KWC gate.
- [docs/kwc3/](kwc3/) contains the audit, product scope, design and engineering handoffs.

## Compatibility and validation limits

Keep Lua 5.1 compatibility and target Forever 1.60.1. Keep compatibility helpers addon-local; never write to Blizzard's global `C_Spell`. Guild authorization must fail closed, and data partitioning must preserve existing SavedVariables and personal history. Automated tests simulate client behavior; native layout, scale, combat behavior, persistence across reloads, performance, and multiplayer sync require in-game verification. See [DEVELOPMENT_WORKFLOW.md](DEVELOPMENT_WORKFLOW.md) and the current [handoff log](HANDOFF.md).
