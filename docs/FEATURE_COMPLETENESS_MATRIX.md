# KWC clean-slate feature completeness matrix

Engineering reconciliation for the integrated six-tab checkpoint and the Codex correction window opened by Dot. Source scope is `kwc/clean-slate`; the matrix tracks implementation separately from offline fixtures and actual Forever-client verification. This is not release approval.

Status meanings:

- **Implemented (offline):** the production code path exists and focused deterministic checks cover it.
- **Partial:** an engine or bridge path exists, but an approved user workflow, data source, convergence behavior, or product requirement remains incomplete.
- **Native verification required:** no claim about Forever 1.60.1 runtime behavior until exercised in that client.
- **Unavailable evidence/API:** KWC has no verified source for the claim; keep it unknown or use the stated honest fallback.
- **Missing:** no implementation in the clean-slate source.

## M0 — Runtime, persistence, privacy, and transport

| Requirement | Status | Evidence and remaining work |
|---|---|---|
| Forever API adapter | Partial; native verification required | Guarded 1.60.1-era globals provide identity, guild roster, context, time, combat state, optional unit identity, and optional map coordinates. API presence, restricted values, event delivery and return semantics need a Forever client. Unknown values fail closed. |
| Fresh install and SavedVariables | Implemented (offline); native upgrade verification required | New root `KWCNextDB` only; versioned schema migration preserves this addon's existing records and opens unsupported future schemas read-only. It does not read or rewrite the separate Blood Trials release or historical KWC variables. First usable character identity is required before writes. |
| Guild partitioning and switching | Implemented (offline); native verification required | Guild data keys by realm and guild; personal combat/preferences key by character GUID or name+realm. Switching guild changes active partition and drops queued old-guild packets. Native guild changes/reloads remain unverified. |
| Bounded guild transport | Partial; native/two-client verification required | Existing `KWCNEXT` guild addon-message protocol validates schema, roster sender, scope, time and replay; bounded queues and throttles prevent duplicate/replay storms. Actual `SendAddonMessage` delivery, mixed versions and multi-client convergence are not proven. |
| Peer/version discovery and recovery | Partial | Persisted HELLO observations are surfaced as `seen-recently`, `seen-stale`, or `not-observed`; absence is not reported as offline or no addon. Calls and active operations have bounded recovery; bounty, recruitment, and operation response recovery remain bounded/partial, with older peers unable to consume every continuation. |
| Streamer privacy | Implemented (offline); native display review required | `streamerMode` redacts names/locations at presentation and local combat-notice boundaries without changing canonical records. Private notes and GUIDs are not sent in public guild snapshots. No global sharing-policy change. |
| Sound and quiet mode | Partial; native verification required | Urgent sound uses guarded `PlaySound("RaidWarning")` only after an urgent call is actually shown. Quiet mode suppresses urgent popups and local kill/death notices. Chat frame and sound behavior are not native verified. |

## M1 — World PvP records and guild response

| Requirement | Status | Evidence and remaining work |
|---|---|---|
| World HK eligibility and personal kill records | Partial; native verification required | Only a parsed `CHAT_MSG_COMBAT_HONOR_GAIN` message matching the client's `YOU_HAVE_SLAIN` template is accepted as a credited HK. World/BG/Arena/Instance/Unknown contexts stay distinct; only verified WORLD HKs count toward KWC World standing and streaks. No all-killing-blow or assist source is implemented. |
| Death records and killer attribution | Partial / unavailable evidence | `PLAYER_DEAD` creates a personal death record. The killer stays unknown unless an independently verified source is later added; current native integration does not provide one. Guild death board shares only the member's own opted-in WORLD death report, without location or killer. |
| Revenge and guild avenge | Partial / unavailable evidence | Matching requires verified opponent evidence on both sides and one-use credit. Current native event path rarely supplies verified killer evidence, so real attribution is generally unavailable. |
| Streaks and combat statistics | Implemented (offline); native verification required | Bounded persistent personal records and separate WORLD/BG/unknown counters; only WORLD HK messages advance World streaks. |
| Emergency calls and responder lifecycle | Implemented (offline); native verification required | Create, accept, responder statuses, consented own location, close with explicit outcome, expiry and bounded active-call recovery. Guild results are member-reported. Native convergence and real group behavior remain unverified. |
| Calls to Arms / operations | Partial; native verification required | Engine supports officer-scheduled CTA/PATROL/ESCORT, member JOINED/MAYBE/DECLINED responses, start/completion, expiry, bounded operation recovery and self-response recovery. UI presents calls and operations and supports response/start/complete; scheduling and response-recovery controls are absent (schedule through `/kwc cta schedule`). Offline permission checks exist; no live guild validation. |
| Kill/death notifications | Partial; native verification required | Noninterrupting chat notices now consume persisted WORLD combat records only. They require ready/world context; raids/dungeons/BGs/unknown contexts and loading before `PLAYER_ENTERING_WORLD` or after optional `PLAYER_LEAVING_WORLD` fail closed. Combat deferral queues at most 100 events and emits one session-only summary after `PLAYER_REGEN_ENABLED`; notice-ID dedup cache is capped at 128. Quiet mode and streamer redaction apply. Only HK messages are currently recognized as kills; non-HK kill capture is unavailable. Actual native event timing, combat API behavior, chat delivery, and reload behavior require the client. |

## M2 — Enemy intelligence, rankings, and bounties

| Requirement | Status | Evidence and remaining work |
|---|---|---|
| Enemy identity and encounter records | Partial; native verification required | Target/mouseover and conditionally registered nameplate observations use native unit APIs, GUID-first matching, bounded per-character storage and explicit unknown fields. Combat-log GUIDs do not imply identity. Native availability/nameplate events need Forever verification. |
| Watchlists, notes, historical encounter records | Implemented (offline) | Character-local watchlist/private notes and bounded encounter histories; private notes and GUIDs do not cross guild transport. UI exposes search, watch/unwatch, notes and dossier data; native portrait rendering is unverified. |
| Guild sightings | Partial | Opt-in requires both enemy-sighting consent and own-location consent. Guild packets contain zone-level enemy sightings and do not relay received reports or private notes. Native delivery and privacy review remain open. |
| Weekly/lifetime rankings | Implemented (offline); native/two-client verification required | Guild-reported, sender-bound KWC-observed totals; deterministic count-descending/name tie break; KWC week is Monday 00:00 UTC, not Blizzard reset. BG/all-context totals remain separate. Actual convergence and native rank API display remain unverified. |
| Rank restrictions | Implemented (offline); owner/native acceptance required | KWC prestige labels are only World HK leaderboard positions 1–5: R14, R13, R12, R11, R10, one seat each. No lower-tier slots or thresholds are invented. `UnitPVPRank` is reported separately as the game's own rank; native banner/icon rendering is unverified. |
| Bounty lifecycle | Partial; native/two-client verification required | Create, pledge/withdraw, claim, close/cancel, expiry, snapshots and capped contribution history are implemented with guild isolation and duplicate claim protection. Claims remain member-reported/locally evidenced; recovery is bounded. UI exposes create, claim, pledge/withdraw and close, but not payout/receipt/dispute. |
| Bounty payout records | Partial / unavailable payment evidence | Owner/officer manual payout report, claimant receipt report and dispute actions exist in the engine/bridge. These are explicitly unverified reports; no trade/gold API, transfer, receipt proof or automatic split is supported. No UI controls yet. |

## M3 — Tactical data and guild management

| Requirement | Status | Evidence and remaining work |
|---|---|---|
| Tactical receive-only feed | Partial; native map semantics unavailable | `TacticalMap` returns consented call coordinates and zone-only sightings, with age/source/evidence; no relay or map frame. Raw engine bridge includes `tactical`, but Presenter does not forward it and UI has no tactical subview. `GetPlayerMapPosition` map identity/normalization semantics and rendering have not been verified, so no pins/waypoints should be claimed. |
| Recruitment and DNC | Partial; native/two-client verification required | Manual contact log enforces a shared 72-hour cooldown; officer-added DNC persists and leader removal uses tombstones. No whispers/invites. Bounded continuation recovery may not fully converge with older peers. UI exposes roster/contact/DNC, but native permission and convergence checks remain. |
| Guild roster and peer status | Partial; native verification required | Presenter displays native roster data and persisted HELLO status; “not observed” is not offline/no-addon. The roster API and current guild switching need client verification. |
| Officer permissions | Partial | Engine validates existing owner/officer/leader rules; configurable officer rank ceiling defaults to rank 1 and leader changes it. There is no per-feature permission matrix. Actual `GetGuildRosterInfo` rank mapping must be verified in-client. |
| Allied pacts | Partial / unavailable transport | Local, expiring, revocable officer intent is stored by guild partition and scoped to calls/sightings/operations. It is not a bilateral pact; no cross-guild transport or faction-wide board exists. |
| Settings and persistence | Partial; native upgrade verification required | The bridge/presenter persists and exposes nine allowlisted local/guild settings; permissions and scope remain engine authoritative. Combat alert filters and deferral now have behavior; actual non-HK kill source is unavailable. UI labels still mark three of these preferences “saved, not applied” and need Claude's presentation-only correction. Window position/scale/tab are not persisted. |

## Companion navigation

| Requirement | Status | Evidence and remaining work |
|---|---|---|
| Independent addon operation and optional companion | Partial | KWC currently consumes `BloodTrialsNavigation` v1 if present; no required dependency, shared SavedVariables, network transport or combat-data exchange. The accepted Blood Trials RC is a standalone/incompatible control. |
| Reciprocal KWC navigation endpoint | Missing at audited head | `KeepersWarCommandNavigation` is not exported yet. Dot assigned Claude the confirmed opener, alias collision handling and reciprocal v1 endpoint; do not modify the pinned Blood Trials candidate without its separate authorization. |
| Slash aliases and collision safety | Partial; native verification required | Existing four alias ownership is not yet collision-safe. Claude's authorized correction must skip foreign-owned aliases, preserve `/kwc` subcommands and keep bare alias open idempotent. Actual command hash behavior and installed-addon collisions need Forever testing. |

## Release-critical native gates

No native gameplay result is claimed from offline fixtures. Before a playable private beta, verify: clean install and character/guild switching; actual native event and `UnitAffectingCombat` values; combat notices and deferral through death/reload/instance transitions; identity/portrait tokens; guild addon-message convergence, replay and mixed versions on two clients; officer rank mapping; CTA/bounty lifecycle; map coordinate semantics; slash ownership with likely competing addons; and reciprocal navigation with a separately qualified compatible Blood Trials build. Preserve the accepted Blood Trials RC and keep prohibited Raid Tools, Guild LFG, Guild Services, rivalries, automated combat actions, automatic payments, fabricated attribution, cross-guild transport and faction-wide broadcast excluded.
