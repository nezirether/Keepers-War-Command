# KWC UI contract v1.0 — engine to presentation

This is the frozen interface between Codex's engine and Claude's six-tab War Room. The UI reads only `ns.Presenter`, never engine internals or SavedVariables, and never writes saved data. The engine installs the source through `ns.Presenter.SetSource({ Snapshot, Act, Redact })`. The Presenter validates fields and fails closed on malformed values.

```lua
ns.Presenter.SetSource({ Snapshot = snapshotFn, Act = actionFn, Redact = redactFn })
ns.UI.Refresh()                 -- refresh visible content after engine state changes
ns.UI.Notify(callSnapshot)      -- urgent calls only; ordinary combat notices never use this popup
```

## Snapshot queries and validated data

`ns.Presenter.Snapshot(options?)` forwards independent bounded query values to the engine: Enemies (`enemyQuery`, `watchlisted`, `limit`, `offset`), Bounties (`bountyView`, `bountyQuery`, `bountyStatus`, `bountyMineOnly`, `bountyLimit`, `bountyOffset`), Ranks (`rankPeriod`, `rankFaction`, `rankLimit`, `rankOffset`), and Recruitment (`recruitmentLimit`, `contactOffset`, `dncOffset`). The presenter clamps and validates these values. The UI supplies query state when refreshing searchable/paged tabs.

The validated snapshot exposes:

- `calls`: recent urgent/rapid-response calls. A call has stable `id`, `kind`, safe `title`, optional consented `zone`/`coords`, age/expiry, `urgent`, `mine`, status, evidence, optional known enemy count, responder summary, personal response, and `canAccept`/`canLocate` capability flags. Unknown counts remain nil.
- `enemies`: bounded dossiers and encounter history, including native identity only when observed. Private notes are local. GUID is never copied into the Presenter snapshot.
- `bounties` and `bountyPage`: active/mine/history/all query results, bounded contributor balances, target evidence and member-reported claim/payout status. Reward money is formatted from exact copper values; no transfer is implied.
- `rank` and `rankings`: separate KWC World weekly/lifetime HK data, all-context honor, battleground honor and native game honor rank. `rankings` carries absolute positions and page metadata. KWC labels only positions 1–5 as R14–R10, one seat per label; no lower slot distribution is defined.
- `operations`: scheduled CTA/PATROL/ESCORT records and each member's own response. Responses/outcomes are reported evidence, not proof of attendance or victory.
- `guild`: current native roster with `seen-recently`, `seen-stale`, or `not-observed` addon status. `not-observed` does not mean offline or not using KWC.
- `deathBoard`, `recruitment`, and `allied`: guild-reported deaths, manual contact/DNC entries and local officer intent records. The death board does not identify a killer. Allied intent is local and has no cross-guild transport.
- `personalCombat`, `combatStats`, and `settings`: local records and settings. Unknown killer/opponent fields stay nil.

The raw engine bridge also returns `tactical={ mode="receive-only", callPins, sightings, ownPositionSharing, zone, note }`; the current Presenter intentionally drops this field. The UI must not read the bridge directly. Native map semantics and coordinate rendering are not verified, so do not add map pins until Claude and Dot confirm a safe client-native path. A clearly labeled zone-level receive-only list can be considered as a separate presentation change.

Race, class, level, sex, zone and game honor rank are native-observed values only. Unknown values stay nil and render as an unknown/initial fallback. `rank` is never the game's PvP rank: the game-reported `UnitPVPRank` is a separate field. World rank excludes battlegrounds. KWC weeks start Monday 00:00 UTC, not at Blizzard's reset.

## Event and alert behavior

The engine refreshes the Presenter on combat, call, bounty, rank, death-board, peer, operation, allied, recruitment, tactical, enemy, watchlist and preference changes. `ns.UI.Notify` is for urgent open/responding calls only. The bridge shows it only after world readiness, in WORLD context, when not in quiet mode; it never interrupts in BG/arena/instance/unknown context. `urgentSound` calls guarded `PlaySound("RaidWarning")` only after the urgent alert is shown.

Kill/death notices are deliberately noninterrupting default chat messages, not popups. They are produced only from persisted WORLD records: a parsed localized `CHAT_MSG_COMBAT_HONOR_GAIN` for kills and `PLAYER_DEAD` for deaths. Death messages say “killer unavailable” unless a verified identity is available; no such native killer path is currently wired. All kill records require a source the engine accepts; currently only honor-message kills are recognized, so enabling “all kills” does not invent non-HK events. `honorableKillsOnly` filters accepted kill records; it takes precedence over `allKillsAlerts`. With both off, kill notices are off. Death notices are not controlled by the kill filters.

`deferNonUrgentDuringCombat` is local and defaults on. The engine holds up to 100 session-local events, then emits one count-only chat digest after `PLAYER_REGEN_ENABLED`. Duplicate notice IDs are held in a 128-entry session cache. No pending notice is persisted or replayed on reload. If the player is not ready/in WORLD context or quiet mode is on at delivery, queued counts are discarded. Readiness starts only at `PLAYER_ENTERING_WORLD` and is cleared by `PLAYER_LOGOUT` and the optional `PLAYER_LEAVING_WORLD` event when the client provides it; that event availability and loading transition are not native-verified. Quiet mode suppresses urgent display and local combat notices; it does not change sharing permissions. Streamer mode redacts names in both the UI and local combat notices without mutating records.

This behavior has offline fixture coverage only. Forever's event timing, combat-state values, chat output and loading transitions still require native verification.

## Settings and actions

The nine persisted settings are `shareOwnLocation`, `shareDeathAlerts`, `shareEnemySightings`, `streamerMode`, `quietMode`, `urgentSound`, `deferNonUrgentDuringCombat`, `allKillsAlerts`, and `honorableKillsOnly`. Sharing preferences and local concealment/notification preferences are separate. Sharing enemy sightings requires both `shareEnemySightings` and `shareOwnLocation`; this also reveals the sender's approximate zone. Private notes are never synchronized.

`source.Act(action, argument)` returns `true` or `false, reason`. Current engine bridge actions are:

| Action group | Actions |
|---|---|
| Response calls | `accept`, `maybe`, `busy`, `locate`, `resolve`, `backup`, `dismiss`, `mute` |
| Bounties | `claim-bounty`, `post-bounty`, `pledge-bounty` (zero withdraws), `close-bounty`, `payout-bounty`, `receipt-bounty`, `dispute-bounty` |
| Operations | `schedule-operation`, `respond-operation`, `start-operation`, `complete-operation`, `recover-operation-responses` |
| Enemy data | `watch-enemy`, `unwatch-enemy`, `set-enemy-note`, `clear-enemy-note` |
| Guild management | `recruit-contact`, `recruit-dnc-add`, `recruit-dnc-remove`, `allied-approve-intent`, `allied-revoke-intent` |
| Preferences | `set-preference` (`key=on|off`) |

Engine checks remain authoritative for guild scope, officer/leader permissions, event eligibility, bounds and user consent. The UI may expose only those actions it actually presents; a bridge action does not mean its control exists in the current UI. In particular, UI currently lacks CTA scheduling and response recovery, bounty payout/receipt/dispute, allied approve/revoke and Tactical data controls. These are engine/bridge capabilities awaiting Claude's presentation work.

## Engine behavior contracts

### Combat and World rankings

`CHAT_MSG_COMBAT_HONOR_GAIN` is parsed only against the native `YOU_HAVE_SLAIN` format; a successful parse is a credited HK, not an assist or a universal killing-blow stream. `PLAYER_DEAD` alone does not identify a killer. World streaks and prestige use only verified WORLD HK evidence; unknown context never contributes. Personal combat history is bounded and character-local.

`Rankings.Leaderboard("weekly"|"lifetime"|"alltime"|"battleground", limit?, faction?, offset?)` returns `rows, total`, sorted count descending then normalized name ascending. Weekly/lifetime are World only; alltime and battleground are separate. Guild snapshots are member-reported and monotonic. Native two-client convergence and display remain unverified.

### Calls to Arms and operations

`Operations.Schedule(title, zone, startEpoch, durationSeconds, kind?)`, `Respond(id, "JOINED"|"MAYBE"|"DECLINED")`, `Start(id)`, `Complete(id, result, summary?)`, `Snapshot(limit?)`, and `RequestResponses(id)` are bounded. Scheduling requires a configured officer; responses are sender-bound self-reports; start/closure require owner or configured officer. SCHEDULED/ACTIVE expire at `endsAt`; expiry is not an outcome. Header and response recovery is bounded and may not converge with older/offline peers. Presenter forwards operations, and Calls tab displays and responds/starts/completes; scheduling and response recovery remain slash/engine-only.

### Bounties and payment ledger

Bounties are guild-partitioned. Pledges are promises; claim evidence is local World HK match and remote claims are reports. Owner/officer payout entries, claimant receipt acknowledgement and disputes are manual reports; `receiptVerified` remains false. The client has no verified gold transfer/trade proof, transfer, automatic split, or payment verification API. UI shows up to three contributor rows and current claim/payout status but does not expose payout/receipt/dispute actions.

### Guild and tactical data

Recruitment is manual: officers record contact and shared 72-hour cooldown; officer adds permanent DNC, verified leader removes it using tombstones. No chat, whisper, invite, or candidate scraping. Officer threshold defaults to guild rank 1; the verified leader can change it. There is no per-feature permission matrix.

The tactical service is receive-only. It returns active guild call coordinates only when the original call's own-location sharing consent was true; enemy sightings are zone-only. Received positions are not relayed. `GetPlayerMapPosition` values have not been verified against the actual Forever map ID/current-zone state; do not treat them as navigable map coordinates or draw native pins yet.

### Companion navigation

At this checkpoint KWC optionally consumes `BloodTrialsNavigation` v1. It does not yet publish `KeepersWarCommandNavigation`; the pinned Blood Trials RC remains an incompatible standalone control. See `docs/COMPANION_NAV.md` and Dot's authorized follow-up decisions. Do not change the pinned Blood Trials release. Alias collision behavior also needs Claude's separately assigned collision-safe opener.

## Current UI ownership and native verification boundary

The integrated UI has six tabs: Bounties, Enemies, Calls, Ranks, Guild and You. Presenter forwards validated combat, bounties, enemies, operations, rankings, guild roster, death board, recruitment, allied intent and settings. It does not forward tactical. The UI has local display preferences but does not persist window position, scale or selected tab. The existing You tab still labels combat alert preferences as “SAVED - NOT APPLIED YET”; that label is now stale for `deferNonUrgentDuringCombat`, `allKillsAlerts`, and `honorableKillsOnly`, which Claude should relabel within the UI ownership window. The quiet-mode label should clarify that it also suppresses local combat notices.

Offline fixtures establish deterministic logic only. Native gates remain: UI rendering/portraits/key propagation; actual Forever event and combat API behavior; loading/instance transitions; two-client guild delivery/recovery and mixed versions; officer rank mapping; real CTA/bounty workflows; real map coordinate meaning; slash alias ownership; and reciprocal navigation with a separately qualified compatible Blood Trials build. No cross-guild transport, faction-wide broadcast, combat assist/final-blow attribution, or verified gold-payment evidence is implemented.
