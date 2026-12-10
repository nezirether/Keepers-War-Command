# KWC UI contract v1.0 (Claude, UI lead) — engine → presentation

**Frozen bridge contract:** v1.0 names the current one-way engine-to-`ns.Presenter` contract and the validated source/action shapes documented here. Engine additions remain additive; no presentation source is changed by this freeze. The current Presenter still drops multiple documented additive fields, so versioning is not a claim of complete UI integration.

The interface is new code and reads nothing but `ns.Presenter` (`KeepersWarCommand/UI/Presenter.lua`). It never reads engine internals or SavedVariables and never writes either. The engine installs one source table; every field is validated on the way in, and anything malformed is dropped (fail closed).

Addon files share the private namespace (`local _, ns = ...`). Install the source from engine code with:

```lua
ns.Presenter.SetSource({ Snapshot = fn, Act = fn, Redact = fn })   -- all three optional
ns.UI.Refresh()          -- redraw if the window is open (cheap; call on any state change)
ns.UI.Notify(call)       -- urgent alert; only calls with urgent=true and status open/responding interrupt
```

## `source.Snapshot(options?)` → table

Optional query keys are independent: Enemies `{ enemyQuery, watchlisted, limit, offset }`; Bounties `{ bountyView, bountyQuery, bountyStatus, bountyMineOnly, bountyLimit, bountyOffset }`; Ranks `{ rankPeriod, rankFaction, rankLimit, rankOffset }`; Recruitment `{ recruitmentLimit, contactOffset, dncOffset }`. Each list clamps finite integer offsets and limits; other tab data remains independently bounded. The current Presenter calls `source.Snapshot()` without options, so Claude must forward the query object when wiring searchable tabs.
```lua
{ ready=true, preview=false, note="shown in the header strip when not ready",
  calls = { { id="stable string", kind="backup|death|sighting", title="Thrall was slain",
      zone="Hillsbrad Foothills", coords="52.1, 47.8", age=12 (seconds), expiresIn=280 (seconds),
      urgent=true, mine=false, status="open|responding|resolved|expired",
      evidence="observed|inferred|reported|confirmed",
      enemyCount=nil,            -- leave nil when unknown; the UI says "enemy count unknown"
      responders={coming=3,total=9}, myStatus=nil|"coming"|"maybe"|"busy",
      canAccept=true, canLocate=false } },
  enemies = { query, offset, limit, total, hasMore, enemies={ { id, name, realm, faction, race, class, level, sex, pvpRank, age, lastSeenAt, lastZone, lastEvidence, nativeIdentity={race,class,level,sex,zone,observedAt,evidence="native-unit-api"}|nil, watchlisted, privateNote, encounters={ {at, zone, evidence} } } } },
  bounties = { { id, target, race="Undead", class="Rogue", targetIdentity={race,class,level,sex,zone,observedAt,evidence}, reward="50g",
      zone, seenAge (seconds), status="active", mine=false, evidence } },
  settings = { shareOwnLocation=false, shareDeathAlerts=false, shareEnemySightings=false,
      streamerMode=false, quietMode=false, urgentSound=false, deferNonUrgentDuringCombat=true,
      allKillsAlerts=true, honorableKillsOnly=false },
  rank = { available=true, reason="shown when unavailable",
      weekly={hk=142, position=3, of=24}, lifetime={hk=1980, position=5, of=24},
      honorRank=8, honorTitle=nil,   -- actual native rank; no guessed title
      stale=false } }
```
Ages are relative seconds so the UI stays honest between pushes. Race/class are the client's own tokens or names; anything unrecognised renders as an initial, never a guess. `rank` must be World PvP only (battlegrounds excluded); the UI states this on screen.

### Engine addendum 1 — personal combat feed
The source adds `personalCombat` and `combatStats` to `Snapshot()`; they are optional until the UI presenter explicitly validates and forwards them. The source does not read UI state or bypass the Presenter.

```lua
personalCombat = { { id, kind="kill|death", opponent=nil|string,
  observedAt=unixSeconds|nil, context="WORLD|BATTLEGROUND|ARENA|INSTANCE|UNKNOWN",
  evidence="CHAT_MSG_COMBAT_HONOR_GAIN|PLAYER_DEAD", honorObserved=boolean,
  revenge=boolean, avengedGuildmate=boolean, status="observed" } },
combatStats = { kills, deaths, honorKills, worldKills, worldHonorKills, battlegroundKills,
  unknownContextKills, currentWorldKillStreak, bestWorldKillStreak }
```

`opponent` is nil when the native event does not identify the attacker. A `PLAYER_DEAD` event alone does not prove who caused the death; it must not be joined to an unrelated kill. Revenge and guild avenge are false unless a verified matching death record exists. The native client must establish any supported attacker evidence before these fields can become true. World kill streaks count explicit honor-kill messages only in verified WORLD context and reset on a recorded WORLD death; no historic streak is reconstructed from ambiguous saved data.

## M2 engine contract — World PvP rankings

`ns.Engine.Rankings.Leaderboard("weekly"|"lifetime"|"alltime"|"battleground", limit?, faction?, offset?)` returns `rows, total`; row positions remain absolute across pages `{ member, faction, hk, position, updatedAt, evidence }`, sorted by count descending and normalized member name ascending for deterministic ties. Only World weekly/lifetime rows receive `prestigeTier` values R14 through R10, one position each; lower tiers are intentionally unspecified pending owner confirmation. `Rankings.Snapshot()` returns the caller's separate World weekly/lifetime, all-context honor and battleground totals/positions, KWC prestige labels, native `UnitPVPRank` value when available, and faction+rank-index native banner data. The native honor banner and KWC prestige are distinct systems. `Rankings.RequestSync()` asks guild peers for their own aggregates. Only local `CHAT_MSG_COMBAT_HONOR_GAIN` observations enter KWC counts; World, BG, and other contexts remain distinct. Each member's sync snapshot must name that same authenticated guild sender. Guild data is partitioned by realm+guild; aggregate merges use monotonic maxima and live World events are deduplicated by member plus stable local record id.

“Weekly” means a KWC-defined UTC Monday 00:00 week. It does not claim alignment with Blizzard's weekly reset. “Lifetime” means KWC-observed World honorable kills; “alltime” is all KWC-observed honor messages across contexts, while “battleground” counts only verified BG context. These are not the game's lifetime counter. Snapshots are guild-member-reported. Native Forever-client verification, actual guild convergence, and validated display of leaderboard rows remain required. The Presenter currently forwards only the personal `rank` block; Claude can consume leaderboard arrays through future validated additive fields without reading engine internals from UI code.

## M2 engine contract — World PvP death board

The raw engine snapshot's `deathBoard` contains up to 25 recent guild-partition rows `{ id, sender, member, faction, kind="death", context="WORLD", observedAt, evidence="guild-member-reported", mine }`; the current Presenter does not forward this field yet. The engine only creates a row from that sender's own persisted `PLAYER_DEAD` record when native context is WORLD and the sender has enabled the existing `shareDeathAlerts` preference. The `WORLD_DEATH` packet is sender-bound, roster/scope validated, time-bounded, deduplicated, and contains no coordinates, zone, killer identity, or inferred cause. Entries mean a guild member reported a death; they do not prove an enemy kill. `DEATH_BOARD_CHANGED` signals updates. Claude may add this field after Presenter validation; no presentation changes are included here. Existing `DEATH_ALERT` urgent response behavior is unchanged.

The raw engine snapshot `guild` combines the current native guild roster (up to 500 names with native rank, level, and class fields) with persisted addon HELLO sightings. It returns `{ scope, count, evidence="native-guild-roster", note, members=[{ name, rankName, rank, level, class, addon={ status="seen-recently|seen-stale|not-observed", build, protocol, faction, age, lastSeenAt, evidence } }] }`. `not-observed` means there is no stored HELLO, not that the member lacks KWC or is offline. The roster is local/native; addon status is persisted guild-scoped evidence. `GUILD_ROSTER_CHANGED` and `PEER_VERSION_CHANGED` can refresh the page. Native roster values and multiplayer timing must be checked in Forever before using them for permissions or presence.

The raw engine snapshot's `guildAddonPeers` contains up to 100 persisted `{ member, build, protocol, faction, seenAt, age, freshness, evidence }` HELLO sightings in the active guild partition. `protocol` is the accepted wire version; it is not a promise of feature compatibility. `freshness` is only age since last HELLO and does not imply the member is online now. Absence from this list does not mean a player lacks KWC. The current Presenter does not forward this field; a roster status view needs explicit validation and must preserve these distinctions.

## M3 engine contract — Guild roster and recruitment

`ns.Engine.Recruitment.CanContact(candidate, now?) -> allowed, reason?, availableAt?, state` checks the active guild's shared DNC and last-contact timestamp; the cooldown is exactly 72 hours. `RecordContact(candidate)` and `AddDNC(candidate)` require configured officer rank. `RemoveDNC(candidate)` requires the verified guild leader and retains a removal tombstone. `ListContacts(limit?, offset?)`, `ListDNC(includeRemoved?, limit?, offset?)`, `Snapshot({limit?, contactOffset?, dncOffset?})`, and `RequestSync()` expose stable bounded pages with totals. Stored lists retain at most 1,000 contacts and 1,000 DNC entries; the raw bridge page limit is 100 and offsets clamp to 1,000. Contact logging is manual; this engine never opens chat, whispers or sends a guild invite. Names are limited to 64 characters; no reason, note, class, race, location or private dossier data is shared. Live updates are guild-scoped and sender/rank/time validated.

The raw engine snapshot `recruitment` is `{ cooldownSeconds=259200, contacts=[{ target, at, member, evidence }], contactsPage={limit,offset,total,hasMore}, dnc=[{ target, at, member, status="ACTIVE", evidence }], dncPage={limit,offset,total,hasMore} }`; removed DNC entries are excluded from the normal view but tombstones remain persisted to prevent stale replay. `RECRUITMENT_CHANGED(action, record)` triggers refresh. New peers page recovery at four DNC records (including removal tombstones) and four recent contacts per response, advancing only on a matching officer marker. Older peers receive the compatible first page and ignore continuation markers, so large mixed-version stores may not fully converge. The current Presenter does not forward this data. Slash helpers `/kwc recruit check|contact|dnc-add|dnc-remove <candidate>` and `list` provide a temporary engine entry point.

## M3 engine contract — tactical map data

`ns.Engine.TacticalMap.GetCallPins(zone?, limit?)` returns only active guild calls that have `locationConsent=true`, a zone, and both coordinates: `{ id, kind="call", zone, x, y, author, observedAt, age, status, evidence, source="guild-call", consented=true }`. Coordinates are the sender's zone-relative `GetPlayerMapPosition` values normalized to 0–1; the recipient should plot them only on the matching zone map. `GetZoneSightings(zone?, limit?)` returns zone-level enemy sightings with `{ id, kind="sighting", name, realm, zone, faction, class, race, observedAt, age, source, evidence, coordinates=nil }`. `Snapshot(zone?)` includes both arrays, `mode="receive-only"`, own-location sharing state, and an empty/error-safe note. `TACTICAL_DATA_CHANGED` signals call/sighting changes. The service creates no map/minimap frames, pins, waypoints, player movement, or relays. The raw Presenter source includes `tactical`; Presenter currently drops it pending native coordinate/map testing and UI integration.

## M1 engine contract — scheduled Calls to Arms

`ns.Engine.Operations` is separate from urgent `RapidResponse` calls. Public methods: `Schedule(title, zone, startEpoch, durationSeconds, kind?) -> operation|nil, reason`; kind defaults to `CTA` and accepts `CTA`, `PATROL`, or `ESCORT`. Other methods: `Respond(id, "JOINED"|"MAYBE"|"DECLINED") -> boolean, reason`; `Start(id) -> boolean, reason`; `Complete(id, "COMPLETED"|"NO_CONTACT"|"CANCELLED", summary?) -> boolean, reason`; `List()`, `Find(id)`, `Snapshot(limit?)`, and `RequestSync()`. Scheduling and explicit start/closure require the owner or a configured guild officer; scheduling is available only to configured officers. Responses are self-reported by the current guild member. Operation length is 15 minutes–24 hours; start is limited to 30 days ahead. `Schedule` needs a guild officer, title (32 characters), zone (32), start epoch and duration seconds. PATROL/ESCORT use distinct action values while retaining the existing packet field set, so older peers safely ignore those variants. Both SCHEDULED and ACTIVE operations expire at their end time; expiry does not imply an outcome. Local completion is rejected after the deadline, and a remote completion is accepted only if it arrives before the deadline with an event timestamp no later than `endsAt`.

Raw `snapshot.operations` entries include `{ id, kind="CTA|PATROL|ESCORT", title, zone, startAt, endsAt, startsIn, status="SCHEDULED|ACTIVE|CLOSED|CANCELLED|EXPIRED", result, summary, owner, mine, response, responseCount, evidence, outcomeEvidence }`. `OPERATION_CHANGED(operation, action)` triggers refresh. `CTA_UPDATE` is guild-roster/scope/replay/time validated; members cannot write another member's response, and only the owner/configured officer may start or close. Active/scheduled operation header recovery now uses cursor pages of four records and advances only on an officer's matching page marker; the store is capped at 100 operations. Use `source.Act("recover-operation-responses", id)` for an open operation. The requester accepts responses for 45 seconds, and each online client replies only with its own saved response. The existing response count updates as fresh replies arrive. Offline members and closed history are not recovered. Older peers can ignore the request. An interrupted multi-page header exchange must be retried. The current Presenter does not forward `operations`; this contract is additive, no presentation files were changed. Slash commands exist at `/kwc cta schedule <start-epoch> <duration-seconds> <zone>|<title>`, `respond`, `start`, `complete`, and `list`.

### Settings interface contract
The raw engine snapshot now includes a `settings` object of persisted booleans: `shareOwnLocation=false`, `shareDeathAlerts=false`, `shareEnemySightings=false`, `streamerMode=false`, `quietMode=false`, `urgentSound=false`, `deferNonUrgentDuringCombat=true`, `allKillsAlerts=true`, and `honorableKillsOnly=false`. The display layer must validate and forward only these known keys. The data-sharing preferences are separate from local streamer redaction and quiet mode. Guild enemy sighting transmission requires both `shareEnemySightings` and `shareOwnLocation`: a reported zone also identifies the scout's approximate location. Neither preference controls whether local dossiers are recorded. Private notes are never synchronized.

`source.Act("set-preference", "<key>=on|off")` updates one allowlisted local preference and returns `true` or `false, reason`; it rejects unknown names and malformed values. A successful change emits `PREFERENCES_CHANGED(name, boolean)` and refreshes the UI. The current Presenter forwards neither `settings` nor additional settings-specific action arguments yet; Claude can add these validated fields and controls without accessing Storage. Setting controls should show local-vs-guild scope and the current value. Quiet mode now suppresses urgent display at the bridge. `urgentSound` invokes the guarded native `PlaySound("RaidWarning")` only after an urgent alert was actually shown; absent or failing sound API yields no sound. This is simulated-only. Non-urgent alert deferral/digest and kill-alert preference behavior remain incomplete because no verified non-urgent kill presentation source is wired; the settings values alone do not imply those behaviors.

## M2 engine contract — enemy dossiers and watchlist

The engine service is `ns.Engine.EnemyIntel`; it does not create frames or touch presentation state. Available signatures:

```lua
EnemyIntel.Observe(identity, evidence, zone, source, observedAt?) -> dossier|nil, reason
EnemyIntel.ObserveUnit(unitToken) -> dossier|nil, reason
EnemyIntel.Search(query, { watchlisted=false, limit=100, offset=0 }) -> dossier[], total
EnemyIntel.Snapshot(query, { watchlisted=false, limit=25, offset=0 }) -> page
EnemyIntel.GetWatchlist() -> { { name, addedAt } }[]
EnemyIntel.AddWatch(name) -> true|false, reason
EnemyIntel.RemoveWatch(name) -> boolean
EnemyIntel.SetPrivateNote(name, note) -> true|false, reason
EnemyIntel.ClearPrivateNote(name) -> true|false, reason
EnemyIntel.ShareSight(dossier, encounter) -> sent|false, reason
```

The dossier includes `key`, optional verified `guid`, `name`, `realm`, `faction`, optional native `race`, `class`, `level`, `sex`, and `pvpRank`, `lastSeenAt`, `lastZone`, `lastEvidence`, `watchlisted`, local-only `privateNote`, and up to 20 `{ at, zone, evidence }` encounters. Unknown fields stay nil. `Search` is case-insensitive over name/class/race/last zone, newest sighting first, capped at 100 results. Empty results are a normal empty array. A display may use an initial or unknown portrait where race/class is absent; it must not infer either value.

Supported local evidence is `native-unit-api` after native player and opposing-faction verification, or `honor-kill-message` after parsing the localized client honor notice. An honor message identifies a credited opponent but does not reveal a killer, coordinates, or a native rank. Target, mouseover and supported nameplate events are observed without polling, scanning, or target automation. Guild reports use `guild-reported` evidence and remain separately available from the current guild partition via `Storage.GetGuildEnemySightings()`.

Persistent dossiers, aliases and watchlist are scoped to the local character profile; incoming guild sightings are scoped by the active realm+guild partition. Changing guild switches the guild sighting store. Incoming network sightings must come from a current guild roster member, pass protocol version/size/time/scope/replay checks, have a verified opposing faction, and contain a valid recent timestamp. Network fields are limited to sighting id, player name, faction, optional class/race, zone and observed time. No GUID, private note, coordinates, bounty status, or watchlist state is broadcast. Local sightings synchronize only when both explicit consent preferences above are enabled. The engine rate-limits repeated name/zone transmissions to five minutes and does not retransmit received sightings.

Events: `ENEMY_CHANGED(dossier)`, `WATCHLIST_CHANGED()`, and `ENEMY_SIGHTING_RECEIVED(sighting)`. The raw bridge now exposes a bounded, paginated `enemies` field; the current Presenter does not validate/forward it or pass search options. Empty search returns an empty page with `total=0`, not an error. Unknown identity fields remain nil. No bounty lifecycle, threat score, or map pin is implied by this dossier service.

## M2 engine contract — guild bounty and payment ledger

`ns.Engine.Bounties` owns guild-partitioned bounty records. `Snapshot(limit?, {view="active|mine|history|all", query?, status?, mineOnly?, offset?})` is newest-created-first, stable by ID, and returns `page,total`; the UI bridge adds `bountyPage` metadata while preserving the `bounties` array for Presenter compatibility. Rows include at most 500 `contributors={member,copper,pledgedAt,evidence}` balances sorted by copper descending then member name. Withdrawn pledges are omitted from presentation; their revision remains stored so an older snapshot cannot revive them. Contribution evidence stays explicitly member-reported. Officer recovery can page active headers beyond the first four; three pledges per header are included. Do not label the snapshot as complete guild convergence. Other public methods are `Create(target, rewardCopper, durationSeconds?)`, `Pledge(id, copper)` (zero withdraws the contributor's pledge), `Claim(id, killRecordId?)`, `ReportPayout(id, claimId, copper)`, `AcknowledgeReceipt(id, claimId)`, `DisputePayout(id, claimId)`, `Close(id, "CLOSED"|"CANCELLED")`, `List(status?)`, and `RequestSync()`. Bounty expiry is 1 hour–30 days; the active guild store retains at most 200 records and evicts only closed/cancelled history. Local contribution entries are keyed by normalized guild member name. A single local World honorable-kill record can be claimed once across the guild bounty ledger; it must match the target and post date. Peers see local claims as `MEMBER_REPORTED`, since another player's personal SavedVariables cannot be remotely proven.

Snapshots expose the existing UI bounty fields (`id`, `target`, optional `race`/`class`, exact reward string, status, mine, evidence) and additive accounting fields `totalPledgedCopper`, `contributors`, `owner`, `claimStatus`, `claimant`, and `payoutStatus`. When exactly one matching enemy dossier exists and it has a native-unit-API identity observation, `targetIdentity` adds any available `{ race, class, level, sex, zone, observedAt, evidence="native-unit-api" }` values. Ambiguous same-name records and dossiers without native identity evidence return `targetIdentity=nil`; no character identity is inferred. The metadata is derived at snapshot time, so existing bounties can benefit from later verified observations without rewriting saved bounty records. `BOUNTY_CHANGED(record, action)` signals updates. The raw bridge supplies a bounded, filterable page while retaining the `bounties` array; Presenter validation and forwarding of filters, contributions and additive ledger fields remain incomplete. The bridge action `claim-bounty(id)` claims the newest eligible matching personal World honorable-kill record. Slash entry points are `/kwc bounty post <target> <reward-copper>`, `pledge <id> <copper>`, `claim <id>`, `payout <id> <claim-id> <copper>`, `received <id> <claim-id>`, `dispute <id> <claim-id>`, and `close <id> CLOSED|CANCELLED`.

Pledges are promises only. Payout status `REPORTED_PAID`, claimant status `RECIPIENT_REPORTED_RECEIVED`, and `DISPUTED` are explicitly user-reported ledger states. `receiptVerified` remains false: this client has no verified gold transfer API or trade proof. No automatic payment, split policy, transfer, or gold claim is performed. Guild messages are roster/scope/replay/time validated; active recovery snapshots are served only by a bounty owner or configured officer and are marked reported. Older builds do not consume the new `BOUNTY_UPDATE` kind; those packets are rejected by their unknown-kind validation. Existing message kinds remain unchanged, but end-to-end mixed-version behavior is not native-tested.

## `source.Act(action, id)` → `true` or `false, "reason shown to the player"`
Actions: `accept`, `maybe`, `busy`, `locate`, `resolve`, `backup` (player-initiated only), `claim-bounty`, `dismiss`, `mute`, `watch-enemy`, `unwatch-enemy`, `set-enemy-note` (`name|note`), `clear-enemy-note`, `post-bounty` (`target|copper|duration?`), `pledge-bounty` (`id|copper`, zero withdraws), `payout-bounty` (`id|claim|copper`), `receipt-bounty`, `dispute-bounty`, `close-bounty`, `schedule-operation` (`title|zone|start|duration|kind?`), `respond-operation` (`id|status`, where status is JOINED, MAYBE, or DECLINED), `start-operation`, `complete-operation` (`id|result|summary?`), `recruit-contact`, `recruit-dnc-add`, `recruit-dnc-remove`, and `set-preference` (`key=on|off`). Pipe delimiters are reserved; engine validation remains authoritative for permissions, bounds and eligibility. The UI sends nothing else. `accept`/`locate` are single clicks; `locate` is only enabled when `canLocate`. Unsupported action → return `false, reason`, never raise. `claim-bounty` uses the newest eligible local World honorable-kill ledger entry and is refused when none matches.

## Approved tab contract map

| Tab | Raw engine data | Query/order | Available actions / current limits |
|---|---|---|---|
| Bounties | `bounties` page plus `bountyPage={view,query,status,limit,offset,total,hasMore,rows}`; rows include capped contributor balances | Engine and bridge support active/mine/history/all views, target search, status filtering, bounded pages and stable newest-first order; Presenter still needs to forward filters and contribution rows. | UI bridge actions: `post-bounty`, `claim-bounty(id)`, `pledge-bounty`, `payout-bounty`, `receipt-bounty`, `dispute-bounty`, and `close-bounty`. Pledging zero withdraws the caller’s pledge; each action passes through the Bounties permission/eligibility checks.
| Enemies | `enemies` page from `EnemyIntel.Snapshot(query, options)`; dossiers, encounters, watchlist and private note | Search name/class/race/zone; newest sighting first; `limit`/`offset` page with total and `hasMore`; watchlist filter. | `watch-enemy`, `unwatch-enemy`, `set-enemy-note` (`name|note`), `clear-enemy-note`. Never expose GUID. Redact names, zones, and notes in streamer mode.
| Calls | `calls` from `RapidResponse`; `operations` from `Operations.Snapshot(limit)` | Recent calls, newest-first; operations bounded to 100. No general offset yet. | accept/maybe/busy/locate/resolve/backup plus `schedule-operation`, `respond-operation`, `start-operation`, and `complete-operation` bridge actions. Accept and Locate validate state/consent; engine methods check officer/owner and member permissions. Outcomes require player confirmation.
| Ranks | `rank` plus raw `rankings={ period, faction, limit, offset, total, hasMore, rows }` | Snapshot query `rankPeriod`, `rankFaction`, `rankLimit`, `rankOffset`; views weekly/lifetime/alltime/battleground; deterministic count-descending/member-name tie order. | Read-only; absolute positions; no cross-context mixing. Presenter currently forwards personal `rank` only; validate additive `rankings` before display.
| Guild | `guild`, `guildAddonPeers`, `recruitment`, `tactical`, `deathBoard` | Native roster capped at 500; peer sightings 100; recruitment contacts/DNC paged at 100 rows up to 1,000 each; death board 25; tactical zone filter. | `recruit-contact`, `recruit-dnc-add`, `recruit-dnc-remove` use Recruitment permission guards; consented calls only expose their own coordinates. These raw fields await Presenter validation.
| You | `personalCombat`, `combatStats`, `settings` | Combat events newest-first (bounded 100); settings are local preferences. | Settings changes use `set-preference`; personal combat has no user-edit action. Presenter currently validates only a subset.

The presentation must virtualize/recycle rows and keep details on demand; these engine pages contain no widget or frame state. Empty arrays mean “no matching local data”, while unavailable API/time/scope is represented by a reason or `ready=false`; do not replace unknown fields with fabricated values.

## `source.Redact(value, kind)` → string
`kind` is `"name"` or `"location"`. Called at render time for player names and zones in the window, tooltips and alerts. Return the value unchanged when streamer redaction is off. Canonical data stays untouched.

## Entry points the UI provides
`/kwc` (and `/kwc home|room`) toggles the War Room; `/kwc backup` sends `Act("backup")`; `/kwc preview`, `/kwc preview off` and `/kwc alert` use clearly labelled fixture data that never mixes with live data. Core.lua's handler still receives every other argument. `Bindings.xml` provides "Request Backup" (`KWC_RequestBackup`) and "Open War Room".

## What the UI does not own
Persistence (including UI preferences and presets), event routing, transport, permissions, privacy policy, sounds, alert position settings and digest scheduling are engine concerns; the UI exposes hooks (`ns.Alert.muted`, `ns.Alert.duration`) and will bind to settings once the engine defines them. Tell me the settings schema and I will build the searchable Settings screen against it.

## Additive allied intent contract

The raw engine bridge returns `allied = {version=1, status="transport-unavailable", reason, intents}`. Intent rows contain `id`, `guild`, `scope`, `faction` (the local faction), `approvedBy`, `approvedAt`, `expiresAt`, optional `revokedAt`, and `status` of `pending-remote-approval`, `expired`, `revoked`, or `unavailable`. These are records belonging to the local guild partition. Neither local faction nor the proposed guild name verifies a remote guild or remote officer. A row is never permission to share data.

Bridge actions `allied-approve-intent("guild|scope|duration-seconds")` and `allied-revoke-intent("guild|scope")` are officer-validated. Each record has one scope (`calls`, `sightings`, or `operations`). No outgoing transport, inferred alliance, or unsolicited messages are emitted by these actions. If shown before native availability, label the records as local approvals and the feature as unavailable for live allied operations.

KWC exposes no Blood Trials import at this head. That optional read-only integration remains gated on verified attribution and a shipped export contract. No addon dependency or protocol was added.

## Verification boundary and package handoff

Offline Lua fixtures establish engine logic only. Remaining native gates are: Forever 1.60.1 event/API availability and returned player identity values; actual target/mouseover/nameplate and world-vs-instance attribution; two-client GUILD packet delivery, rate limiting, paging order and reload recovery; guild switch isolation; active CTA response recovery/expiry/closed-state behavior; bounty expiry and pledge-revision convergence; mixed-version handling; native alert/sound rendering; and the Claude-owned six-tab Presenter rendering and redaction review. No evidence in the fixture suite establishes cross-guild transport or combat-killer/assist attribution; both remain unavailable.

For the single post-integration owner-test ZIP, use the integrated `kwc/clean-slate` checkout after Claude's exact-head integration and QA: `python3 tools/package.py --output dist/KWC-0.0.2-dev-public-owner-test.zip`. `tools/package.py` reads `KeepersWarCommand/KeepersWarCommand.toc` as the manifest and packages only listed files, with Interface `16001`, Version `0.0.2-dev`, and SavedVariables `KWCNextDB`. This handoff records the command only; it does not create a ZIP or claim a release candidate.

## Presentation integration (Claude, UI lead) — six-tab War Command

This section records what the presentation layer validates and forwards. The engine contract above is unchanged.

- **Entry:** `/btwc`, `/kt`, `/kwc`, `/wc` all open the same window (`SLASH_KWCNEXT1..4`). `/kwc bounties|enemies|calls|ranks|guild|you` opens a tab. Every other `/kwc` argument still reaches Core. At login the UI reports any alias another registered command also claims; it does not unregister anything.
- **Window:** one 820×560 frame for both factions (palette differs, geometry does not), scaled down to fit small viewports (floor 0.6; unknown viewport 0.85). Tabs: Bounties, Enemies, Calls, Ranks, Guild, You. Window position, scale and tab are not persisted: the UI writes no SavedVariables.
- **Presenter now forwards:** `enemies` (GUID is never copied), `bounties` + `bountyPage` + contributors/ledger status, `operations`, `rankings`, extended `rank` (all-context and battleground counts shown separately from World standing), `guild`, `deathBoard`, `recruitment`, `allied`, `personalCombat`, `combatStats`, `settings` (the nine known keys only). `Presenter.Snapshot(options)` forwards the query keys listed above: Enemies `enemyQuery/watchlisted/limit/offset`, Bounties `bountyView/bountyQuery/bountyOffset/bountyLimit`, Ranks `rankPeriod/rankFaction/rankOffset/rankLimit`.
- **Actions the UI sends:** `accept`, `locate`, `backup`, `claim-bounty`, `pledge-bounty` (`id|copper`), `post-bounty` (`target|copper`), `close-bounty` (`id|CLOSED`), `watch-enemy`, `unwatch-enemy`, `set-enemy-note`, `clear-enemy-note`, `respond-operation`, `start-operation`, `complete-operation` (`id|COMPLETED`), `recruit-contact`, `recruit-dnc-add`, `recruit-dnc-remove`, `set-preference`. Engine permission and eligibility checks stay authoritative; refusals are shown verbatim.
- **Not exposed in the UI yet:** scheduling operations (use `/kwc cta schedule`), payout/receipt/dispute controls, tactical map data, allied approve/revoke, `recover-operation-responses`. These are engine features with no safe presentation yet; none is hidden or faked.
- **Preferences labelled honestly:** the three data-sharing keys show "SHARED WITH GUILD"; `deferNonUrgentDuringCombat`, `allKillsAlerts` and `honorableKillsOnly` show "SAVED - NOT APPLIED YET" because the engine records that no verified non-urgent kill presentation is wired.
- **Companion navigation:** see `docs/COMPANION_NAV.md`.
