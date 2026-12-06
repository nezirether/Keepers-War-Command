# E13 — Faction War Board: feasibility, protocol and assignments

Owner directive: issue #11 comment 7444345862. Status: **design and feasibility only; no runtime code.** Nothing here claims faction-wide availability. The feature stays behind a default-OFF flag until a cross-guild in-game transport proof exists.

## 1. Transport feasibility (verified vs assumed)

Evidence level: **Doc** = public API documentation (warcraft.wiki.gg `C_ChatInfo.SendAddonMessage`, `InChatMessagingLockdown`, `AreOutgoingAddonChatMessagesRestricted`), third-party and possibly stale; **Lib** = MIT LibForever README/source shipped with a third-party addon 1.15.0; **Repo** = proven by KWC's own code; **UNVERIFIED** = must be proven in a real Forever client. I have no game client, so *nothing below is verified in WoW Forever itself*.

| Fact | Evidence | Consequence |
|---|---|---|
| Chat types: PARTY, RAID, INSTANCE_CHAT, GUILD, OFFICER, WHISPER; SAY/YELL Classic-only; CHANNEL Retail-only ("disabled on Classic to prevent custom-channel communication") | Doc | Forever is described by LibForever as "the Mainline 12.x API with Midnight's addon restrictions" (Lib), but the wiki lists Forever-specific notes too. **Whether CHANNEL works in Forever is UNVERIFIED** |
| Prefix ≤16 chars; message ≤255 bytes, no NUL | Doc | Packets must fit 255 bytes; KWC's `Network.lua` already chunks |
| Per-prefix throttle: 10 message allowance, +1/s; whispers outside instances exempt; server may change it; too much data can disconnect | Doc | Send budget must stay far below 10 burst / 1 per second per prefix. Use the existing `K.Network` queue |
| Result codes incl. `AddOnMessageLockdown` (12.0.0), `NotInGuild`, `TargetOffline`, `ChannelThrottle`; `ADDON_RESTRICTION_STATE_CHANGED` event | Doc, Lib | Treat refusal as "retry later", never as success. Do not pre-gate on `InChatMessagingLockdown` (Lib guidance) |
| `AreOutgoingAddonChatMessagesRestricted()` is per realm | Doc | Probe at runtime and show "board unavailable on this realm" |
| Trial/veteran accounts cannot send addon messages (Forever 1.60.1 note, 2026-11-04) | Doc | Receiving is separate; labelled in UI |
| WHISPER works only to same/connected realms | Doc | Realm isolation is natural for whispers |
| SAY/YELL reach only players in range | Doc | Proximity only: **cannot** carry a faction-wide board |
| GUILD / WHISPER / PARTY / RAID / INSTANCE_CHAT already used by KWC | Repo | Proven for guild-private sync only |
| Same-faction other-guild delivery over any of these | **UNVERIFIED** | The core E13 proof |

### Candidate transports
| # | Transport | Reach | Directive fit | Verdict |
|---|---|---|---|---|
| T1 | **Gossip over groups**: exchange compact board digests with any opted-in player in the same PARTY/RAID/INSTANCE_CHAT (battlegrounds, dungeons, pick-up groups), then relay to your own guild over GUILD | Opportunistic, eventually consistent, partial; BG groups are same-faction and mixed-guild | No channel joining, no broadcast to the public, chat types documented | **Recommended primary (needs probe)** |
| T2 | WHISPER to peers learned in T1 (digest top-up) | Same/connected realm; whisper-exempt from throttle outside instances | Fine, opt-in, targeted | Recommended secondary |
| T3 | CHANNEL on a dedicated custom channel the player explicitly chooses to join | Realm-wide if it works | Forbidden to auto-join; requires an explicit button; may be disabled in Forever | **Optional adapter behind probe flag**; wiki says Classic disables it |
| T4 | SAY/YELL | Proximity | Not faction-wide; "heavy throttling" | Reject for the board; may be used only as a probe |
| T5 | Manual import/export strings (copy/paste through Discord etc.) | Whatever people share | No API, no backend, always works | **Fallback and Phase-1 deliverable**; honest "shared by hand" label |
| T6 | External backend / website | Complete | Not approved, paid | Out of scope |

**Conclusion:** a *complete* server-wide board is **not** achievable without CHANNEL or an external service. What is achievable on documented chat types is a **partial, opt-in, gossip-based board with explicit coverage labels**. If the probe shows PARTY/RAID/INSTANCE_CHAT addon messages are refused for cross-guild members, T1 fails and only T3/T5 remain; if T3 is also disabled, only manual strings remain and the board must say so.

### Probe (owner/tester action, no addon needed)
Two characters, same realm and faction, different guilds, both with `/run C_ChatInfo.RegisterAddonMessagePrefix('KWCPROBE')`.
1. Result codes: `/run print(C_ChatInfo.SendAddonMessage('KWCPROBE','a','CHANNEL',1))`, then with `'SAY'`, `'YELL'`, `'GUILD'` (0 = Success, 4 = InvalidChatType, 7 = InvalidChannel, 11 = AddOnMessageLockdown).
2. Receive: on character B run `/run local f=CreateFrame('Frame');f:RegisterEvent('CHAT_MSG_ADDON');f:SetScript('OnEvent',function(_,_,p,m,c,s) if p=='KWCPROBE' then print(p,m,c,s) end end)`; invite A and B to the same party, then send `'PARTY'` from A and compare; repeat in RAID and in a battleground with `'INSTANCE_CHAT'`; repeat with `'WHISPER'` to B.
3. Optional T3 test: `/join KWCPROBEROOM` on both, find the channel number with `/chatlist`, send with `'CHANNEL', <n>`.
4. Report: result code, whether B received it, channel, realm names, and Forever build. Messages with an unregistered prefix are invisible to other players.
Codex then folds this into the E1b `/kt probe` command so it can be repeated.

## 2. Product scope (MVP)
Separate **Faction War Board** page, nav group "Faction (opt-in)", distinct from the private Guild War Room. Tabs: Public bounties · Weekly World HK · Guild standings. Concept: `design/KWC3/concepts/N4-faction-war-board.png` (concept, not in-game). Every row carries Unverified/Claimed/Confirmed labels; a coverage strip states reporters seen, guilds, last sync and "not server-wide".

## 3. Privacy and consent
- **Default OFF.** First open shows consent text: what is shared, with whom, how to stop. Separate switches: *Browse* (receive only; registers the prefix, sends nothing) and *Participate* (send).
- **Public field whitelist only:** bounty target (name, realm, race, class, level), reward text, poster name, pledges (name, amount), claim labels, weekly HK delta, optional guild name (extra opt-in "show my guild").
- **Never shared:** guild-private bounties, sightings/positions/zones, Calls to Arms/SOS, roster, notes, recruitment/officer/KWCC data, tactical map. The public path has its own builder with a whitelist and a test that fails if any non-whitelisted key is serialised.
- Opt-out stops sending immediately, cancels queued public packets (`K.Network.CancelPrefix`) and offers "clear the public cache". Storage never touches `guildPartitions`.

## 4. Protocol FWB1 (prefix `KWCF1`)
Fields `;`-separated, ≤255 bytes, ASCII-sanitised, versioned. Scope header on every packet: `v|realm|faction|week`.
| Type | Purpose | Key fields |
|---|---|---|
| `H` | hello/capability + digest | version, week, counts, short hash of bounty ids |
| `B` | bounty | id (`hash(origin)-counter`), rev, target, tRealm, race, class, level, reward (≤24), expires |
| `P` | pledge | bountyId, pledger (sender), amount, rev |
| `C` | claim | bountyId, claimer, rev |
| `S` | settlement label | bountyId, state (`confirmed` only by poster, `paid` by poster, `received` by claimer) |
| `W` | weekly score | player, week, baselineAt, delta |
| `G` | guild standing aggregate | guild, week, sum, reporters (derived locally; not trusted) |
Sender identity is the addon-message sender (server-supplied name-realm). No other authority exists: peers cannot be verified, so **nothing is "confirmed" by the network**; poster-only transitions are checked against the original poster name, labelled unverified.

## 5. Weekly ranking semantics
- **Week boundary:** fixed UTC: week N starts Monday 00:00 UTC (`floor((serverTime-anchor)/604800)`, anchor 2026-01-05), independent of realm reset times, so every client agrees.
- **Source:** each player's own lifetime World HK statistic (the same flagship data; BG excluded). **Baseline** = first observation in the current week (login, or 5-minute sampler). **Delta** = current − baseline. A player first seen mid-week is labelled "since first seen". **No backfill**; no fabricated rows.
- Sanity: delta ≥ 0, non-decreasing within a week, capped (e.g. 3,000/week) with an "outlier" flag, never auto-hidden. Previous week is kept read-only; older weeks dropped.
- Always labelled **self-reported**. Guild standings = sum of reporters' deltas per guild with reporter count; shown as "reported by N members", never as a full guild total.
- Kept separate from the lifetime guild leaderboard, which is unchanged.

## 6. Dedup, abuse and bounds
- Dedup key `(type,id,rev)`; higher rev wins only from the original sender; replay window and expiry (bounties 7 d max, packets older than expiry dropped); future timestamps beyond +5 min dropped.
- Limits: per-sender receive budget 30 packets/10 s (matching the budget model proven in LibForever), global send ≤3 packets/10 s per prefix, cache ≤200 bounties, ≤500 weekly rows, ≤40 pledges per bounty, per-poster ≤5 active bounties, per-target ≤3.
- Reject: malformed, oversize, wrong realm/faction/version, unknown type, control characters, unregistered scope, own-echo.
- Local controls: mute sender, hide target, report (local flag only), fail-closed on any parse error.
- Interoperability: an unknown prefix is ignored by 2.0.8 clients; the board sends nothing to them.
- No real-money transactions; pledges are text labels only. No automated gold, no escrow wording.

## 7. Storage and migration
New additive root `KWCDB.v3.faction[<realmKey>:<faction>]` (schema step 2 on the E2 framework, backup of metadata only), never inside `guildPartitions`, flag `KWCDB.settings.factionBoard={browse=false,participate=false,showGuild=false}`.

## 8. Prioritised assignments (Codex; Dot routes)
| ID | Task | Depends on | Acceptance |
|---|---|---|---|
| E13a | Transport probe in `/kt probe fwb` (T1/T2/T3/SAY result codes and receive proof), flags default off | E1b / E2 | Probe output matches section 1 test; no sends without the explicit command |
| E13b | `Engine/FactionBoard/Protocol.lua`: encode/decode, scope header, size and char rules, fuzz tests | none | Malformed/forged/oversize/duplicate/stale packet tests, dual runtime |
| E13c | Store + dedup + expiry + bounded caches under `KWCDB.v3.faction`; migration step | E2 merged | Existing 2.0.8 data byte-identical; opt-out purge test |
| E13d | Weekly engine: boundary, baseline, delta, rollover, no backfill | E13c | Rollover and clock-skew tests; BG HK excluded |
| E13e | Transport adapters: T1 group gossip + GUILD relay, T2 whisper top-up; T3 behind flag | E13a proven in game | Cross-guild same-faction, opposite-faction, other-realm isolation simulations; traffic budget test |
| E13f | Consent flow, Browse/Participate switches, public whitelist builder, privacy leak tests | E13b | Test that no private key can be serialised |
| E13g | UI: Faction War Board page with E7 widgets (`BountyListRow`, `LeaderRow`, coverage strip, labels) | E7, E8 shell | Layout tests at 3 resolutions |
| E13h | Manual import/export strings (T5) | E13b | Round-trip + tamper tests; honest labels |
Public availability is blocked until E13a proves delivery between two different guilds in a real Forever client; until then the feature may ship only as T5 manual sharing or not at all.

## 9. Open questions for the owner
1. Can a tester with two characters in different guilds (same faction and realm) run the probe above?
2. Is an optional player-run relay (volunteer characters) acceptable, or must the board work with no always-on participants?
3. Should connected realms count as one scope?
