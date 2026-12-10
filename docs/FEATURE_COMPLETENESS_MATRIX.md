# KWC clean-slate engineering completeness matrix

Updated 2026-12-10 from `kwc/clean-slate` source. “Implemented” means present in this branch and covered by a local deterministic check; it does not mean owner acceptance or native-client verification. No feature below is approved for public release by this matrix.

Status key:

- **Implemented (simulated):** code and focused tests exist; Forever-client behavior remains unverified.
- **Partial:** some contract or local behavior exists, but a required path is incomplete.
- **Missing:** no implementation in this clean-slate source.
- **Native verification required:** must be exercised in the actual Forever 1.60.1 client.
- **Unavailable evidence/API:** feature cannot be claimed from current supported evidence.

## M0 — Native runtime, persistence, and transport

| Requirement | Status | Evidence / remaining work |
|---|---|---|
| Forever 1.60.1 adapter, guarded optional API calls | Partial; native verification required | `Runtime.lua` wraps available API calls and records API availability. Guarded fixed-position API returns and restricted event inputs are covered by Lua 5.1 fixtures. KWC native event delivery and restricted values in combat remain unverified. |
| Character name, realm, faction, class, race, level, GUID, honor rank | Implemented (simulated); native verification required | Player adapter reads the 1.60.1-era globals when present. Unavailable values remain nil. |
| Opposing-player identity from target/mouseover/nameplate | Partial; native verification required | Target/mouseover and conditionally registered nameplate events call guarded `UnitIsPlayer`, `UnitFactionGroup`, `UnitGUID`, `UnitRace`, `UnitClass`, etc. Nameplate event support and native returned values still need client verification. |
| Versioned SavedVariables and first-use profile | Implemented (simulated) | New root `KWCNextDB`; schemas 1–7 migrate to schema 8 with dossier, rank aggregates, a separate guild World death feed, persisted peer HELLO sightings, scheduled operations, and recruitment guardrails without deleting combat, revenge, or guild data. Unsupported future schemas open read-only. |
| Guild partition isolation and switch recovery | Implemented (simulated) | Partitions key by realm+guild; pending outgoing packets are dropped on guild switch. Focused test covers switch isolation and stale-queue drop. |
| Bounded, sender-validated communication | Partial | 235-byte packets, strict field schemas, GUILD-only, roster-member validation, per-sender rate cap, send queue cap, event replay cache 256 and send throttle. Calls, active bounty snapshots, consented sightings, and own-member rank aggregates synchronize; this is not a complete guild state ledger. |
| Mixed-version handling | Partial; native verification required | New message kinds are rejected by older code while existing protocol messages keep their version; live cross-version clients have not been tested. |
| Addon version/peer discovery | Partial | HELLO build/faction/protocol/last-seen are persisted per guild and joined to native roster in the raw snapshot. Presenter forwarding and compatibility UX are missing; no online/offline or addon-absence inference. |
| Durable full synchronization/recovery | Partial | Active calls recover. Officers can page active bounty headers four at a time; each header still carries at most three pledge snapshots. Dossier sightings sync only by consent. No full offline history convergence or comprehensive recovery state. |

## M1 — Personal combat and rapid response

| Requirement | Status | Evidence / remaining work |
|---|---|---|
| Personal kill ledger and honorable-kill distinction | Partial; native verification required | Localized `YOU_HAVE_SLAIN` parsing records credited honor events. This is not proof of all killing blows or assists. |
| Death ledger and opponent attribution | Partial / unavailable evidence | `PLAYER_DEAD` records a death with unknown attacker. It does not fabricate a killer; verified combat-log final-blow integration is not implemented. |
| World PvP vs BG/arena/instance separation | Partial; native verification required | Guarded `IsInInstance`/fallback context adapter; local deterministic context checks. Native client truth still required. |
| Revenge and guild avenge | Partial | Only one eligible, evidence-tagged matching World death can be credited. The current native event feed does not produce verified killer attribution, so real-world credit is normally unavailable. |
| Assists | Unavailable evidence/API | No verified supported 1.60.1 assist attribution source found; no assists are inferred. |
| Persistent World honor kill streaks | Implemented (simulated) | Only WORLD honor messages advance; WORLD death resets current while retaining best. Historical ambiguous streaks are not reconstructed. |
| Emergency backup request and responder states | Implemented (simulated); native verification required | Create/accept/status/close, owner/officer checks, manual outcome, bounded call recovery. Actual guild client convergence and invite APIs unverified. |
| Calls to Arms operations | Partial; native guild verification required | Separate bounded CTA/PATROL/ESCORT operations support officer scheduling/start/closure, self-reported responses, explicit after-action outcome, guild transport, and cursor-paged active-operation recovery (four records per page, up to the 100-record store cap). Explicit open-operation response recovery accepts only each online member’s own bounded report. SCHEDULED and ACTIVE records expire at `endsAt`; late completion is rejected and expiry never invents an outcome. Closed history and offline-member replies remain unavailable; Presenter still drops the additive operations field. No native multiplayer validation. |
| Smart Mode, configurable sound, combat deferral/digest | Partial | Quiet mode suppresses urgent display; guarded native PlaySound runs only after a successfully shown urgent call when opted in. Sound rendering is simulated, not client-verified. Non-urgent kill alerts, combat deferral/digest, Smart Mode and alert position remain incomplete. |
| Streamer redaction and opt-in location/death sharing | Partial | Local display redaction and explicit location/death flags exist. Privacy policy and native display review remain open. |

## M2 — Enemy intelligence, prestige, and bounties

| Requirement | Status | Evidence / remaining work |
|---|---|---|
| Persistent enemy dossiers and encounter history | Implemented (simulated) | Per-character bounded store (1,500), 20 encounters each, GUID-first and name+realm aliases, searchable names/class/race/zone. |
| Watchlists and private notes | Implemented (simulated) | 100 entries, character-local notes, not included in packets. UI forwarding is awaiting Claude's validated presenter fields. |
| Native race/class/portrait data | Partial; native verification required | Resolver captures values only from verified opposing unit APIs. Localized honor event supplies only a name; portraits remain unknown without native identity. |
| Guild sightings | Partial | Optional sync requires both sighting and own-location consent; sender/scope/time/replay validation, no enemy coordinates, no relay. Only 500 recent guild reports retained. |
| Weekly/lifetime World PvP leaderboards | Implemented (simulated); native/two-client verification required | Per-profile verified World HK counts, sender-bound guild snapshots, event dedup, deterministic leaderboard API and KWC Monday UTC week. Counts are KWC-observed HKs; weeks do not claim to follow Blizzard reset time. |
| Deterministic prestige, faction rank banners, ties | Partial; native visual QA required | World HK ranks have deterministic alphabetical ties and KWC top-five tiers R14–R10, each one position. All-context and battleground honor counts/leaderboards remain separate. A native banner contract carries faction plus the client-reported PvP rank index; no artwork, title, or honor rank is invented. Lower tiers await owner-confirmed distribution; native rank API values and banner rendering need client verification. |
| Open-world death board | Partial; native verification required | Opt-in, sender-bound self-death events in confirmed WORLD context are retained in a separate bounded guild partition and exposed to the presenter; no location or killer is included and existing revenge records remain separate. Live peer delivery, retention behavior and native context require client verification; no backfill of unshared historical events. |
| Bounty creation, expiry, pledges/withdrawals | Implemented (simulated), partial recovery | Guild partition; bounded 200 records; officer recovery pages hold four headers and at most three pledges per header. Persisted pledge revisions stop delayed snapshots from reviving withdrawn or newer contributions. |
| Bounty claim and duplicate reward prevention | Partial | A local claim must match a post-dated World honorable-kill record; local ledger prevents reusing one kill across bounties. Guild claims are member-reported, not remotely proven. |
| Payout reconciliation | Partial | Owner/officer may record one manual payout per claim; claimant may self-report receipt; disputes are tracked. `receiptVerified` remains false. No trade/gold proof, transfer, or automatic split policy. |
| Bounty target identity backfill | Partial | Snapshot-time backfill supplies native-observed race/class/level/sex only for exactly one matching dossier; ambiguous names and unverified records stay unknown. Presenter validation and native rendering remain outstanding. |
| Bounty UI contributor balances/actions | Partial | Engine and raw bridge now provide active/mine/history/all views, target/status filters, stable bounded pages, lifecycle actions and up to 500 member-reported pledge balances. Presenter still needs filter forwarding and contribution/payout display; controls remain outstanding. Claude owns visual implementation. |

## M3 — Tactical map and guild management

| Requirement | Status | Evidence / remaining work |
|---|---|---|
| Native map/minimap integration | Partial; native API availability required | Added a read-only tactical data source. It returns zone-relative coordinates only for explicitly consented guild calls and zone-only enemy sightings with source/age; it creates no Blizzard map/minimap frames or navigation. Native map ID semantics and pin rendering remain unverified. |
| Receive-only/opt-in position sharing | Partial | Own-location sharing is opt-in for calls and required before sharing enemy zones. Tactical reads do not relay peers' data. Calls provide only their original zone-relative coordinate; received sightings have no coordinates. |
| Threat intelligence | Partial | Dossiers and time-stamped zone sightings exist; the tactical source filters by zone and keeps evidence/source/age. Threat scoring, danger zones and native visualization remain missing. |
| Guild roster and addon version tracking | Partial | Raw bridge now joins native guild roster rank/level/class with bounded per-guild HELLO sightings and explicitly labels absent HELLO as not-observed. No online/offline inference, minimum-build compatibility policy, or Presenter validation. |
| Recruitment contact cooldown and shared permanent DNC | Partial; native/two-client recovery required | Officers can record contact, the engine enforces a 72-hour shared cooldown, and officer-added DNC persists in the guild partition with leader-only removal tombstones. Live updates are sender/scope/permission checked. The raw snapshot pages contacts and DNC at 100 rows over stores capped at 1,000; new peers page recovery four DNC and four recent contacts at a time with officer markers. Older peers stop after the compatible first page; Presenter integration and native convergence remain open. No automated chat or invite. |
| Configurable officer permissions | Partial | Guild leader can set rank threshold; no per-feature permissions matrix. |
| Guild switching | Implemented (simulated) | Current guild store selection and stale queued packet drop; native switching verification required. |

## M4 — Allied operations and final engineering

| Requirement | Status | Evidence / remaining work |
|---|---|---|
| Officer-approved allied guild relationships and scoped communications | Partial / unavailable native evidence | Bounded local officer intent, one explicit scope per record, expiry and revocation. No bilateral activation, remote officer inference or cross-guild transport. |
| Patrol and escort operations | Partial | Bounded operation records support scheduled PATROL/ESCORT variants, self-reported responses, start/close, and active recovery under guild officer controls. Route/escort-specific semantics, presenter integration, old-peer display, and native multiplayer validation remain outstanding. |
| Performance optimization | Partial | Bounded caches, lists, packets and event histories in current modules; no profiling or full-guild performance measurement. |
| First-use defaults/configuration | Partial | Defaults are privacy-safe; slash commands and a validated settings snapshot/action are available for Claude's presentation integration. No setup wizard or searchable Settings screen is implemented. |
| Complete UI integration contract | Partial | Calls/combat, dossiers/watchlist, bounty ledger, World ranks, death board, peer version sightings and CTA operations are documented. The six-tab raw bridge includes guild roster/recruitment, map, settings and the validated actions. Claude still owns Presenter forwarding, new tabs and layout acceptance. |
| Full public test ZIP and reproducible checksum | Partial | Packaging script validates TOC and ZIP integrity in a local smoke test; no final M0–M4 acceptance ZIP has been created. |
| Focused/external QA and live multiplayer acceptance | Missing | Simulated tests only. No Forever native test, two-client protocol check, or extended multiplayer gate has run. |
| Final engineering handoff | Missing | Pending completion, exact-head QA, Claude UI integration and Dot acceptance. |
