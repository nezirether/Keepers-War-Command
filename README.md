# Keepers War Command — clean-slate development
Never Fight Alone. A newly written World PvP command addon for WoW Forever 1.60.1. No legacy source, assets, libraries or SavedVariables imported. Existing releases stay separate. Prototype, not for distribution.

Install the KeepersWarCommand directory only in an isolated test environment; it uses a distinct development SavedVariables name. Do not install alongside the existing addon. `/kwc` reports bootstrap status.

## Interface (UI lead)
`/kwc` opens the War Room (Active Calls, Live Bounties, My World PvP Rank). `/kwc preview` shows labelled sample data. Engine hooks: `docs/UI_CONTRACT.md`. Off-client checks: `lua5.1 tests/ui_war_room.lua`.
