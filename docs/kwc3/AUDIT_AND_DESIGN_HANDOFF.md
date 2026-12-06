# KWC 3.0 — Audit, design system and engineering handoff (Claude, Lead Architect / UI-UX Director)

Source audited: `main` @ `9e75452` (release 2.0.8), 2026-12-05. Read-only audit; no addon code changed.
Audit method: full read of manifest, load order, Core/Identity/Network/Operations/PvP/InstanceAlerts, grep sweeps of every Engine/UI file, ran the repo gate on Lua 5.1 + LuaJIT, fetched competitor pages. **Not done: any in-game measurement** (see §7).

> **Scope change (owner, 2026-12-05):** KWC 3.0 is PvP + guild management. Raid Tools (F13, F14) leave active scope and release packages but source and SavedVariables are preserved. Feature-parity no longer applies to F13/F14. See `RAID_TOOLS_REMOVAL_ASSIGNMENT.md`. Raid-focused UI (Raids page, Dashboard spoils/raid cards, Guild Hall "Raid Operations") drops out of the 3.0 navigation and concepts.

## 0. Blocking finding — KWCC source is not in this repository

- `KeepersWarCommand_Command` (KWCC) exists on **no** remote branch (`main`, `dev/ui-2.0`, `work-laptop/development`, `release/*`, `codex/*`). `git log --all` shows no history for it. The 2026-11-24 handoff says the public branch "excludes the officer companion implementation".
- `tools/package.py`, `tests/run_all.sh` (non `--public-only`) and `tests/kwcc_security.lua` expect it; KWCC saved variable is `KWCCDB`.
- **I cannot audit or redesign KWCC from this repo.** I audited it only through the contract KWC exposes to it (`K.Officer`, `K.integrationVersion=1`, `tests/integration_contract.lua`, `UI/OfficerBroadcast.lua`, `UI/Adapter.lua`).
- **Action for Dot/owner:** push KWCC source (home PC) to a branch, or a private repo this session can read, before E9 starts. Recruitment, DNC/cooldown and officer-notice behaviour cannot be verified until then.

## 1. Repository facts

| Item | Finding |
|---|---|
| Addon | `KeepersWarCommand/`, 123 TOC files, Interface 16001, v2.0.8, 43 MB (mostly TGA art) |
| Code | 53k Lua lines; 27k are embedded Raid Tools (`Engine/RaidTools`, KRT-derived, LibStub/AceComm/LibSerialize/LibDeflate/LSM); ~17.8k KWC Engine/UI |
| SavedVariables | `KWCDB`, `KeepersRaidToolsDB`, `KeepersRaidToolsAttendanceDB`, `KeepersRaidToolsRosterDB`, `KRTForeverNotesDB` (+ `KWCCDB` in KWCC) |
| Tests | 72 files in `tests/`; gate `tests/run_all.sh` runs 16 suites on both VMs. Harness `tests/harness/wow.lua` simulates a guild/world |
| Docs | `docs/PROJECT_STATE.md` is **stale** (describes 1.7.0, `UI.lua`, `Modules/RaidTools`); `INSTALLATION.md`/`CURSEFORGE_UPLOAD_INFO.md` still say 1.6.0-alpha.1 |

**Gate result today (Lua 5.1 + LuaJIT, 8 s):** all 16 suites pass on both VMs (kwc_load 43, ui_layout 71, alert_art 76 …). Gate reports FAIL only because the global-write lint allows `SLASH_KEEPERSWARCOMMAND*` but `UI/TacticalMap.lua:485` sets `SLASH_KWCTACTICALMAP1`. Lint false positive; fix is E0. ~55 test files (guild_sync_*, world_pvp_board, network_stress, perf_map, trust_boundaries, bounty_menu, …) are **not** in the gate.

## 2. Feature inventory (parity matrix baseline)

Every row must stay green. "Where" is the owning file(s); "Verify" is how 3.0 proves parity.

| # | Feature | Where | Verify |
|---|---|---|---|
| F1 | War Room shell, 3 nav groups (War Room / Guild Support / Advanced), 13 pages | `UI/WarRoom.lua`, `UI/Pages/*` | ui_layout, nav_groups |
| F2 | Dashboard: war state, watched enemies, online count, deep-links | `Pages/Dashboard.lua` | pages_dev* |
| F3 | Calls to Arms: create/edit/status, commander, lieutenants, succession, SOS/backup, join, CTA results/celebrations | `Operations.lua`, `CTAJoin.lua`, `Pages/CallsToArms.lua`, `Celebrations.lua` | sos_*, guild_sos, celebrations |
| F4 | **Bounty board**: post/edit/delete, sightings, claim, poster/officer confirm, context menu, bounty alerts | `Operations.lua` (UpdateBounty, ClaimBounty, RememberSighting), `BountyAlerts.lua`, `BountyContextMenu.lua`, `Pages/Bounties.lua` | bounty_menu, board_sync |
| F5 | **World PvP page**: enemy search, watchlist, last seen, hot zones, deaths | `Pages/WorldPvP.lua`, `DangerZones.lua`, `WorldPvPDeaths.lua` | hot_zones, watchlist |
| F6 | **Leaderboards**: World PvP (flagship, Warlords top-5 tiers), Battlegrounds, Lifetime HK; values from each member's own game Statistics | `PvP.lua`, `Pages/Leaderboards.lua` | pvp_leaderboard, world_pvp_board |
| F7 | Kill/death alerts (HK-only vs all-kills, Smart Mode, killing blow), personal career | `WorldPvPKills.lua`, `WorldPvPDeaths.lua`, `PersonalPvP.lua` | alerts, killing_blows |
| F8 | Open-world alert gate: only when client confirms open world; suppressed in instances/BGs/loading/unknown; dropped, never queued; epoch tokens | `InstanceAlerts.lua` | alerts |
| F9 | Open-world death sync + death ledger (+historical) | `OpenWorldDeathSync.lua`, `DeathLedger*.lua` | historical_deaths |
| F10 | Alert art, sounds, popup layout/placement, Toast, Celebrations, Winter Veil seasonal art | `AlertArt.lua`, `AlertSounds.lua`, `AlertFrameControls.lua`, `Toast.lua`, `WinterVeil.lua` | alert_art, alert_layout, alert_placement |
| F11 | Tactical Map: guild positions, OpenMap/GuildMap interop, consent, staleness, no retransmit, privacy | `TacticalMap.lua`, `TacticalCompat.lua`, `TacticalBroadcast.lua`, `UI/TacticalMap.lua` | tactical_* (not in gate) |
| F12 | Guild LFG, Guild Services/Professions (recipe search) | `GuildLFG*.lua`, `GuildServices*.lua`, `GuildProfessions.lua` | guild_lfg_*, guild_services |
| F13 | **SIDELINED (owner directive 2026-12-05)** — Raid signups, Raid Command, WarSpoils (+preview), raid templates | `RaidSignup.lua`, `RaidCommand.lua`, `WarSpoils*.lua` | raid_command_sync, warspoils |
| F14 | **SIDELINED (owner directive 2026-12-05)** — Raid Tools: ready check/screen, gear audit, cooldown roster, BR counter, combat timer, don't-release, attendance, encounter phases, boss data, notepad, auto-invite | `Engine/RaidTools/**` | raid_tools_* |
| F15 | Guild Records (Oddities boards), sampling every 300 s | `GuildRecords.lua` | guild_records(legacy) |
| F16 | Guild sync (KWC4), deletions, board activity, recovery, audit | `Sync.lua`, `Network.lua` | guild_sync_* (not in gate) |
| F17 | Identity: GUID-verified rename migration | `Identity.lua` | identity_rename |
| F18 | Addon checker (peer versions), integration contract v1 for KWCC | `AddonChecker.lua`, `Core.lua` | integration_contract |
| F19 | Themes/appearance gallery (~50 theme textures), minimap button, tutorial, slash commands (`/kt`, `/kwcmap`) | `UI/*Theme*`, `Minimap.lua`, `Tutorial.lua`, `Commands.lua` | appearance_gallery |
| F20 | KWCC (officer): Command Table, recruitment, DNC/cooldown, officer broadcast | **not in repo** | kwcc_security (cannot run) |

Addon-message prefixes in use (must remain wire-compatible with 2.0.5+ peers): `KWC3 KWC4 KWCDEL1 KWCS1 KWCCHK KWCOW1 KWCOW2 KWREC1 KWPRO1 KWID1 KWCR3 KWRS1 KWCTMAP1 KRTools` plus LFG prefix(es).

## 3. Guild-independence audit

**Already good:** `K.GuildScope()` keys on the guild **club ID** (`C_Club.GetGuildClubId`), so renames are safe; `bindGuild()` swaps 15 `guildFields` into per-guild `KWCDB.guildPartitions[clubId]`; legacy unscoped data is archived (`unscopedGuildArchive`), never adopted; Identity data is per-guild; chat messages are dropped when no guild is bound.

**Gaps (all confirmed by reading, all need E-tasks):**
1. **Hardcoded branding** (34 refs, 6 Lua files): `UI/WarRoom.lua:117` header `'KEEPERS OF TROGDOR'`; `Pages/Leaderboards.lua:27,94` "WARLORD OF TROGDOR"; `GuildRecords.lua:10,18` "Trogdor's …"; `Media/Trogdor*.tga`, theme art, TOC Title/Notes/Author; user strings "War Council / War Chief".
2. **Permission = rank index, not rank meaning.** `K.IsOfficer()` is `rankIndex <= 1` (`Core.lua:30`); `CTAJoin.lua:22` same; `Core.lua:189` leader = 0. Works only for guilds whose ranks 0-1 are leadership. Other guilds get wrong/over-broad officers (e.g. a guild whose rank 1 is a general-member rank).
3. **Not partitioned by guild** (not in `guildFields`): `roster`, `worldPvPKills`, `worldPvPDeaths`, `deathLedger`, `openWorldDeaths`, `personalPvPCareer`, `celebrationOutcomes`, `warChronicle`, `scoutReports`, `officerNotices`, `afterAction`. Some are personal history (keep global), others are guild intelligence that would leak across a guild switch. Needs a per-key decision (E3).
4. No explicit faction/realm component in the partition key; club ID is realm-unique in practice but this is unverified. Guild-isolated *messages* rely on the `GUILD` channel itself.
5. No schema version at the `KWCDB` root (only `identity.version`). Migration cannot be gated cleanly (E2).

## 4. Competitive research (what I could verify)

Method: CurseForge pages fetched 2026-12-05. **a third-party addon's page describes features but not layout; gallery images were not inspectable as images, only named** (`leaderboard`, `kill_order`, `kill_order_dashboard`, `grudges`, `shame`). Visual conclusions below about a third-party addon are therefore from its text and file names, not pixels — owner/Dot please attach screenshots if you want a pixel-level comparison. Wago/WowUp/WoWInterface were not separately searched; results are CurseForge-only. No code or art is to be copied (a third-party addon is MIT; others All Rights Reserved/Apache — original KWC assets only, license review before any reuse).

| Addon | Worth borrowing (pattern, not assets) | Avoid |
|---|---|---|
| **a third-party addon** (WoW Forever, 25k DL, MIT) | One "ledger" window with sections: leaderboard (week / all-time), kill-order dashboard, Grudges, Death Note, Versus (enemy guild), Shame. Bounty = pot guildies add gold to; "mailbox reminds you what you owe". "Letters, never popups": news held until combat ends. Titles/ranks ("Cutthroat → Dread Reaper"). Per-event effect+sound. Streaming-privacy presets (Only mine / All but where I am / Nothing). | Its payout split is honor-system; do not imply enforcement |
| **Tripwire** | Bounty receipts Unpaid → Paid → Received; avenge board; sortable alternating rows; hover tooltip dossier; sound picker with preview; explicit "never touches your gold" | |
| **WarlordsPvP** | Bounties on player or whole enemy guild, claim log (who/where/when), minimap click map, sync paused in combat, staggered login catch-up (3/5/7 s) | ~50 slash commands as the main UI; shared-password channel |
| **Akk Guild PvP Ranking** (Forever) | Hall of Fame podium, weekly points, "Me vs Him" sheet, Archive of finished weeks, `/gpr diag`, documented counting rules (min 10 min between repeat victims, cap 3/24 h) | GM-only Wanted |
| **HUNT** (Forever) | Priority tiers with distinct visual treatment, dossier view, honest limitations section | Per-user only |
| **The Crown Forever** | Scope/metric/faction filters on one leaderboard, King crown for #1 | Beta |

**Cross-cutting API facts the competitors state, which match this repo's own code comments:** Forever closes the combat log to addons (KWC already detects kills via honor-count rise + honor chat line); addons cannot see other players' gold, cannot target in combat, cannot verify a trade happened on another client. These define the bounty limits in §6.

**KWC's differentiation:** guild-scoped sync that no competitor matches (identity verification, officer authority, partitioned data), Calls to Arms/commander chain, Tactical Map, Raid Tools in one place. The weakness to fix is presentation: 13 flat-ish pages, flagship features not visually dominant.

## 5. KWC 3.0 visual design system ("Warcraft-native")

Principles: (1) the game's own idiom — bronze frame, parchment inlay, class colour, item-quality colour; (2) hierarchy by size/weight/colour before decoration; (3) one component library used by KWC *and* KWCC; (4) readable at 1280×720; (5) no animation that runs when the window is hidden.

**Tokens** (extend `UI/Kit.lua` / `WarRoomSkin.lua`; no new libs)

| Token | Value | Use |
|---|---|---|
| `bg.void` | `#0F0C09` | window backdrop |
| `bg.panel` / `bg.raised` | `#1A1510` / `#241C14` | panels / cards |
| `border.bronze` | `#8A6A3B` (hover `#B38A4A`) | frames, dividers |
| `gold` | `#D8A845` | primary accent, titles, selected |
| `parchment` | `#E9DCBC` | primary text on dark; poster paper `#D9C79A` |
| `text.2` / `text.3` | `#B3A58A` / `#7E735F` | secondary / disabled |
| `horde` / `alliance` | `#B8352B` / `#2F6FD0` | **auto-chosen from player faction** as secondary accent |
| `danger` / `ok` / `warn` | `#C0392B` / `#5E9B4A` / `#E0A030` | status |
| Rank tiers | legendary `#FFC83D`, epic `#B07CFF`, elite `#6FB4FF` | leaderboard top 1 / 2-3 / 4-5 (already in 2.0.8; keep) |

Type: `FRIZQT__` body 12, headings 14/16; `MORPHEUS` for window/poster titles only; tabular numbers right-aligned with thousands grouping. Spacing: 8-px grid; row heights 28 (dense) / 44 (flagship); window min 900×560, default 1000×640, scale-aware to UI scale 0.64–1.0.

**Components (shared):** frame with bronze 9-slice, nav rail, tab strip, split list/detail (list 40 % / detail 60 %), data table (sortable header, class icon + class-coloured name, row hover/selected, empty/loading/stale states), stat tile, wanted poster card, toast (letter-style, held during combat), confirm dialog, field/editbox (typing-focus safe: no keybind capture), badge (rank, faction, status), tooltip dossier.

**Dynamic brand:** `Brand.Title()` → `<GuildName> War Room` (e.g. "Olympus War Room", "Relentless War Room", "Warlord's War Room"); possessive handling is **not** applied (never rewrite a guild name); long names ellipsized with full name in tooltip; unguilded → "War Room" + banner "Join a guild to unlock guild features"; faction crest swaps from bundled neutral crest; guild name read from `GetGuildInfo`, never stored as the partition key.

**Navigation (flagships first):** left rail —
`★ War Room (Dashboard)` · `★ World PvP` (Leaderboard / Enemies / Hot zones as tabs) · `★ Bounty Board` · `Calls to Arms` · `Guild` (LFG, Services, Raids, Records, Tactical Map) · `Settings`. Officer entry (KWCC) appears only when authorised; fails closed.

### Interface concepts (wireframes)

**A. War Room shell + Dashboard**
```
┌──────────────────────────────────────────────────────────────────────┐
│ ⚔ Olympus War Room                  [Horde]  12 online   ⚙  ✕        │
├────────────┬─────────────────────────────────────────────────────────┤
│ ★ War Room │ ┌─ Active Call to Arms ───────────┐ ┌─ Your standing ──┐ │
│ ★ World PvP│ │ Tarren Mill  ▓▓▓ Urgent  Cmdr X │ │ #4 World HK 2,310│ │
│ ★ Bounties │ │ [Join]  8 responded             │ │ +37 this week    │ │
│   Calls    │ └─────────────────────────────────┘ └──────────────────┘ │
│   Guild  ▸ │ ┌─ Top Bounties ────────┐ ┌─ Recent activity ──────────┐ │
│   Settings │ │ poster · poster · …   │ │ Thrall killed Bob @ STV    │ │
│            │ └───────────────────────┘ └────────────────────────────┘ │
└────────────┴─────────────────────────────────────────────────────────┘
```
**B. World PvP leaderboard (list/detail)** — tabs: `World HK` (default) · `Lifetime` · `Battlegrounds` (BG excluded from the headline metric); filters: this week / all-time.
```
 [World HK*][Lifetime][Battlegrounds]   Week|All-time   🔍 search
 ┌ Rank Player(class icon+colour) Rank  World HK  Δweek  Seen ┐ ┌ Detail ──────┐
 │ 1 ★ Arthas  GM        12,480  +210   2m          │ │ portrait/class │
 │ 2 ◆ Sylvana …          9,114  +95    online      │ │ World HK, trend│
 │ …                                                │ │ last zone, deaths│
 └──────────────────────────────────────────────────┘ │ [Post bounty]    │
 Stale scores labelled "as of 3 d ago" (never estimated).
```
**C. Bounty board (wanted posters)** — grid of parchment posters (target name, class icon, level, last seen zone/age, reason, reward text, status badge) beside a detail pane: sightings timeline, claim list, [Report sighting] [Claim] [Confirm kill] (poster/authorised officer only), reward ledger with honor-system labels (§6). Sort: reward, recency, status. Filters: Active / Claimed / Expired.

**D. Officer (KWCC)**: same shell, amber `OFFICER` badge; Recruitment, Command Table, Notices; locked state explains required rank (read from the guild's configured officer rank, §3).

## 6. Bounty system: current behaviour and proposal

**Current (verified in `Operations.lua`):** bounty = `{target, location, reason, reward}`; `reward` is **free text ≤ 25 chars** ("Reward: 500g"); sightings auto-recorded; `ClaimBounty` records a *self-declared* claim by a verified guild member, broadcasts it, and says "Poster or officer must confirm completion". No gold is moved, held, or checked. There is no proof of kill.

**Proposed (3.0, honest about limits):**
- Add a structured, **optional** numeric `rewardCopper` + free-text note; display as "Pledged by <poster>: 500g (honor system)".
- Two-sided settlement receipts, modeled on Tripwire: `Pledged → Claimed → Confirmed (poster/officer) → Paid (payer marks) → Received (claimant marks)`. Each step is a signed-by-roster-name state change using existing sync authority; disputes show both sides' marks.
- **Kill evidence is advisory only:** the claimant's own client can attest "my HK count rose + honor line named <target> within N min of a sighting"; show as "Evidence: self-reported". It cannot prove the kill to others.
- UI must never say "automatically paid", "verified payment" or "escrow". Wording: *pledge*, *marked paid*.
- Optional trade-assist: client can detect completion of **its own** trade window to prefill "Paid"; still needs the recipient's confirmation.
- Expiry, per-poster active cap, rate-limit, officer takedown remain.
- Backward compatible: 2.x peers ignore unknown fields; old bounties render with `reward` text only.

## 7. Performance and reliability

**Verified by reading (static):**
- 25 independent `CHAT_MSG_ADDON` listeners, each `pcall`-ed per message; 14 on `PLAYER_GUILD_UPDATE`, 11 on `GUILD_ROSTER_UPDATE`. The central dispatcher is `Core.lua` `F:SetScript('OnEvent')`.
- `K.CurrentGuildMember()` → `resolve()` scans the **entire guild roster per call** (`Core.lua:~37`); called from message handlers/permission checks. With 500+ members and a burst of sync messages this is O(messages × roster). Identity.lua separately builds its own index.
- 17 `OnUpdate`/ticker sites: Network (0.85 s send turn, only runs when queue non-empty — good), WarRoom, Operations, Toast, Celebrations, Dashboard (hidden-safe), Minimap drag, TacticalMap, BountyAlerts poll, AlertFrameControls driver, plus 300 s/60 s/30 s/15 s tickers (PvP, GuildRecords, GuildService, WarSpoils, Sync).
- Network layer already has strong protections: per-prefix queue, messaging-lockdown pause, group/guild budgets, duplicate-key collapse, retry; combat-log events are deliberately never registered.
- Alert gating (`InstanceAlerts`) is thorough and fail-closed; per-spec behaviour preserved in tests `alerts`.

**Measurement gap (explicit):** I have **no CPU/memory/message-volume baseline**. Lua tests do not measure client CPU. Required: E1 builds an in-game harness (`/kt perf start|stop|report`) using `GetAddOnMemoryUsage`, `UpdateAddOnCPUUsage`/`GetAddOnCPUUsage` (needs `scriptProfile=1`; Forever availability unverified) and counters for messages/s by prefix, handler time, roster scans, frame count. Baseline is recorded on 2.0.8 for: cold login, idle 5 min, guild of N online, 60 s sync burst, War Room open/page switch, combat with alerts, BG/instance entry.

**Proposed improvements (each has a test):** (a) single `CHAT_MSG_ADDON` router keyed by prefix, early-exit on foreign prefixes; (b) shared roster index (name→{rank,guid,online}) rebuilt on `GUILD_ROSTER_UPDATE` with coalescing (≥1 s), used by `CurrentGuildMember`/`IsSenderOfficer`; (c) coalesce UI refresh to one per frame ≤ 4 Hz while visible; (d) lazy-load page frames on first open; lazy-load/trim textures (43 MB of TGA — consider downscale/atlas, measure load-time memory); (e) pause non-essential sync in combat/instance (WarlordsPvP does the same); (f) jittered login catch-up to avoid message storms; (g) EditBox focus guard so keybinds/alerts never steal typing.

## 8. Data migration and backward compatibility

- **Keep** SavedVariable names (`KWCDB` …). 3.0 adds `KWCDB.schema=3` and new data under `KWCDB.v3` only; **never delete or rewrite 2.x keys in 3.0.0** (rollback = reinstall 2.x folder; it ignores unknown keys).
- First-run 3.0: write `KWCDB.migration={from='2.0.8',at=<t>,backup=true}` after copying only the *index* of what changes; full-copy backup (`KWCDB.preV3`) of guild-scoped tables is capped and removable via Settings.
- Personal history (HK stats, death ledger, career, settings, tactical consent, alert prefs) is **preserved and global**; guild intelligence is per club ID (§3 item 3).
- Wire protocol: 3.0 introduces **no breaking change**; reuse prefixes; additive optional fields only; `K.protocolFamily` stays `1.8.2-compatible`; peers on 2.0.5+ keep working. Bump `K.integrationVersion` to 2 **only** if the KWCC contract changes, and release KWC and KWCC independently with a clear version-mismatch message (see PHASE2_VISUAL_SPEC §7).
- Guild switch/leave/join/disband: rebinding already exists; add tests for: A→B→A, guildless→guild, guild rename, transfer, roster not yet loaded, club ID unavailable (fail closed, officer functions off).
- Tests on **copies** of real SavedVariables (owner supplies sanitized KWCDB) + synthetic fixtures; rollback test: 3.0 → 2.0.8 loads without Lua error.

## 9. Ordered engineering assignments for Codex

Branches `kwc3/<task>` off `main`; PRs target a `kwc3/integration` branch, **never `main`**. Each PR: scoped diff, gate output (Lua 5.1 + LuaJIT), new tests, notes for in-game checks.

| ID | Task | Depends | Done when |
|---|---|---|---|
| E0 | Gate hygiene: fix lint allowlist for `SLASH_KWCTACTICALMAP1`; add the ~55 un-gated suites that pass to `run_all.sh`; refresh stale docs (PROJECT_STATE/INSTALLATION) | — | `GATE: PASS`; docs match 2.0.8 |
| E1 | `/kt perf` instrumentation + baseline capture script + results table in issue | — | baseline for the 7 scenarios posted |
| E2 | Schema versioning + migration framework + rollback test + backup | — | migration test on fixtures + real-copy |
| E3 | `GuildContext` module: club ID, name, faction, realm, readiness events; per-key partition/personal classification table; guild-switch tests | E2 | no guild data crosses A↔B in tests |
| E4 | Permission model: configurable officer rank threshold (default ≤1, leader-set, roster-verified), `K.IsOfficer` → capability checks (`canPostBounty`, `canSchedule`, `canOfficerBroadcast`); **fail closed** | E3 | tests for all-rank matrix & unguilded |
| E5 | `Brand` module: dynamic title/crest/strings; remove Trogdor literals (rename Warlords title → "Warlord" / guild-neutral; keep Trogdor crest as bundled optional theme only for guild "Keepers of Trogdor") | E3 | grep gate: no guild literal outside a theme table |
| E6 | Perf core: `CHAT_MSG_ADDON` router, roster index, coalesced refresh, lazy pages | E1 | measured improvement vs baseline or documented gap |
| E7 | Design system v3: tokens, shared components in `Kit/WarRoomSkin`, nav rail, shell | E5 | ui_layout at 900×560…3440×1440, UI scale 0.64–1.0 |
| E8a | World PvP + Leaderboard v3 (HK world headline, BG excluded, week/all-time, detail pane, stale labels) | E7 | pvp_leaderboard + world_pvp_board pass; parity F5-F7 |
| E8b | Bounty Board v3 (posters, detail, receipts per §6) | E7, E4 | bounty tests + sync back-compat with 2.0.8 client sim |
| E8c | War Room dashboard + remaining pages ported | E7 | parity matrix F1-F19 green |
| E9 | KWCC redesign on the same kit; recruitment/DNC verified | **KWCC source**, E4, E7 | kwcc_security + contract |
| E10 | Packaging **(corrected in PHASE2_VISUAL_SPEC §7)**: public KWC-only ZIP; KWCC built and distributed separately from a private repo, never in a public package; leak-guard gate; `package.py`/`run_all.sh` combined modes removed from the public repo | E8, E9 | public ZIP root is only `KeepersWarCommand/`; guard fails on any KWCC path |
| E11 | In-game test pass script (checklist) executed by owner/Dot | E10 | no Lua errors; checklist signed |

Parallelisable: E0/E1/E2 first; E4/E5/E6 after E3; E8a/E8b in parallel after E7.

## 10. Release acceptance criteria (measurable)

1. Parity matrix F1-F20 all pass (automated where possible; in-game checklist for the rest). Alert/sound/PvP-eligibility regression (HK-only vs all-kills, instance/loading suppression, open-world deaths) pass.
2. Gate `GATE: PASS` on Lua 5.1 and LuaJIT with ≥ all current suites + new ones.
3. Migration: 2.0.8 SV copies (≥3 real, ≥3 synthetic incl. multi-guild, unguilded, corrupted) load with zero Lua errors; 3.0→2.0.8 rollback loads.
4. Guild: A→B→A, rename, leave/join, guildless, club-ID-unavailable: no data bleed, no officer actions.
5. Zero hardcoded guild literals in logic/UI strings (grep gate); title shows actual guild.
6. Performance vs 2.0.8 baseline: idle CPU not higher; message-handler time per `CHAT_MSG_ADDON` reduced ≥ 30 %; roster scans per sync burst reduced to O(1) per event; load memory not higher (target −10 % via lazy pages/textures) — or documented gap with numbers.
7. UI consistent in KWC and KWCC; no clipping at 1280×720, 1920×1080, 2560×1440, 3440×1440 and UI scale 0.64/0.8/1.0.
8. In-game: no Lua errors across a 30-min session incl. login, /reload, zone change, instance entry, combat, guild switch.
9. Public release ZIP contains exactly `KeepersWarCommand/` (no KWCC source); KWCC is a separate restricted ZIP from a private repo that refuses to load without KWC; SHA-256 recorded for both.
10. Owner accepts UI and in-game behaviour.

## 11. Risks

| Risk | Mitigation |
|---|---|
| KWCC source unavailable | §0; hold E9; do not guess |
| Partition mistakes leak/lose data | E2/E3 first, fixtures, no deletions in 3.0.0 |
| Officer-rank config can be spoofed by a non-leader | accept only from roster-verified rank 0; fall back to default; fail closed |
| Bounty trust (disputed payments) | honor-system wording, two-sided receipts, officer takedown |
| Perf claims without baseline | E1 gate before E6 claims |
| Forever API drift (secret values, combat-log ban) | keep `issecretvalue` guards; no CLEU; no global `C_Spell` writes |
| Art redistribution/licences | original assets only; license review before any reference reuse |
| Stale docs mislead agents | E0 |

## 12. Open questions for owner/Dot (non-blocking unless noted)

1. **(Blocking E9)** Where is the KWCC source?
2. Keep the Warlords-of-Trogdor titles as a Trogdor-only skin, or replace with a neutral "Warlord" title for all guilds?
3. Pixel-level a third-party addon comparison: please attach screenshots if wanted (page text only was readable here).
4. Approve proposed neutral-guild officer default (rank ≤ 1) with leader-configurable threshold.
