# Competitive source audit — Grudgekeeper 1.15.0 vs KWC (2.0.8 + 3.0 plan)

Method and limits. Source: the owner-supplied distribution (251 files, ~25k lines of Lua in `Core/`, `UI/`, `Effects/`, MIT licence). I read the file-header design comments, protocol tables, constants and selected functions of `Kills`, `Sightings`, `Alts`, `Guild`, `Core`, `LibForever` comms, plus the changelog. I did **not** read every line and I ran none of it; game behaviour of Grudgekeeper is taken from its own comments and changelog, which flag several features as "not seen working yet". KWC claims come from this repo. Where I could not confirm, the cell says so.

## 1. Licensing (before any reuse)
- Grudgekeeper's code is **MIT (c) 2026 vebjorn**: copying code requires keeping the notice. Bundled libs keep their own licences (LibStub, ChatThrottleLib, LibDataBroker public domain; CallbackHandler/AceComm BSD-style Ace3; LibDBIcon and LibForever MIT).
- **Artwork and ~27 audio files** (voice lines, stings) have **no provenance statement** in the package. MIT covers the software; it does not establish that the art or voice recordings are the author's to license. **Do not reuse any Grudgekeeper art, sound, voice line or UI texture.**
- Recommendation: **original KWC implementations only.** Take ideas (documented behaviours) not code. If any snippet is ever adopted, record it in a `THIRD_PARTY_NOTICES.md` with the MIT text and a Legal/owner approval. KWC already ships the same Ace/LibStub libraries; no change.

## 2. Parity matrix (lead / match / trail)
| Area | Grudgekeeper 1.15.0 (source-observed) | KWC | Verdict |
|---|---|---|---|
| Kill detection | `PARTY_KILL` (killer and victim GUIDs) for self, group and pets; open-world only, level looked up from sightings | The leaderboard counts honor-count rise plus honor chat; `PARTY_KILL` is already used for own/pet killing-blow alerts (`WorldPvPKills.lua`, `Celebrations.lua`), and the KWC alerts page notes only your own killing blow is visible | **Partial match**. Conflict to resolve in game: Grudgekeeper's header says `PARTY_KILL` names group members' kills too, KWC observed own-only. Probe before changing anything |
| Assists | Waits for combat end, then reads the game's damage meter for the group's/pet's damage on the victim; handles UNIT_DIED for stranger kills; assist tracked in score | No assist counting found in the engine (grep) | **Trail** (a real gap) |
| Deaths | Death recap names the killer; meter fallback; counts as PvP death only if the name is an enemy player seen | `WorldPvPDeaths`/`DeathLedger`, historical deaths test | **Match** (verify killer attribution quality) |
| Sightings / proximity | Nameplates + target/mouseover; 15 min memory, cap 300; skull over nameplate and notice scroll with sound for order targets; throttled (90 s per target, 120 s to guild) | Tactical Map: guild positions and hot zones; Hot Zones, danger zones; consent, staleness | **KWC leads on map and guild coordination; Grudgekeeper leads on per-enemy proximity warning**. Nameplate-based warning is marked beta by them |
| Bounties | Kill orders with pot: backers and amounts (cap 20, max 1000g), fulfilled, expired, disputed, "paid share" and "received / not received" debts; poster has the last word; per-poster cap 10; auto orders after rampages | Free-text reward, claims self-declared; no pot ledger | **Trail** on money tracking; honest label model (Pledged→Claimed→Confirmed→Paid→Received) already specified in my bounty proposal |
| Anti-cheat / sync | Everyone sends only their own facts; nobody edits another's score/order; every text field sanitised (`GK.Clean`, ';' stripped); per-sender comm budget 30 msg/10 s; caps on every store; field-append versioning | Roster-verified identity (KWID1), guild-partitioned storage, fail-closed rank gating, 50-client recovery tests, replay guards | **KWC leads** on authority/verification and tests; match on bounds |
| Rename / alts | GUID-based rename carry-over of score/grudges/Death Note; account-wide alt copy (`alts`) with removal notes; "parts" shows a player's PCs | GUID-verified rename migration (`Identity.lua`, `identity_rename`) | **Match** on rename; **Trail** on alts roll-up |
| Enemy guild rivalries | "Guild on watch": fights against a guild kept; Death Note | Watchlist test and enemy dossier concept; a code search found no enemy-guild rivalry tracking | **Trail / opportunity** (see R5) |
| Player profiles / progression | Profile card with streaks, spree milestones, nemesis, titles, race/sex portrait, weekly score | Planned: rank R0–R14, race+class portraits, dossiers (E8) | **Trail today; planned to lead** |
| Weekly leaderboard | Guild weekly points/kills/deaths with week id | Flagship **lifetime World HK** (BG excluded), no weekly | **KWC leads on lifetime**, **trail on weekly**; add weekly view (E13d logic reusable guild-side) |
| Effects and sounds | 12 effect modules, voice lines, stings, titles toast | `AlertArt`, `AlertSounds`, popup placement, celebrations, per-type sounds | **Match in scope, they lead in spectacle**; our advantage is reliability and no-popup discipline; do not copy assets |
| Settings and privacy | Search box across all settings, grouped pages, per-feature warnings | Settings page, tactical map consent, public ZIP/KWCC separation | **Trail on settings search**; **KWC leads on privacy controls (consent, guild isolation)** |
| Performance / events | Handful of targeted events, bounded tables, 600 s sweep | 25 `CHAT_MSG_ADDON` listeners, roster scan per lookup (static audit); no in-game baseline | **Trail (unmeasured)**: consolidate listeners, measure (E1) |
| UI | Large custom UI (~9k lines Window/Letters/Profile) with letters/sealed-orders metaphor | War Room 2.0.8 look plus 3.0 framework (E7) | **Match; plan to lead** with leaderboard/bounty dominance |
| Public board | Announced, off by default, not shipped as of 1.15.0 | E13 spec; blocked on transport proof | **Race**: only claim it when delivery is proven |
| Guild leadership tools, SOS, Calls to Arms, KWCC | Not present (kill orders and "everyone is the hunter" only) | Present and tested | **KWC leads** |

## 3. Prioritised engineering recommendations (improve existing KWC, no bloat)
| # | Recommendation | Why | Depends on | Owner |
|---|---|---|---|---|
| R1 | **Pledge ledger on existing bounties**: pot, backers (≤20), per-pledge status, payer/hunter receipt labels, honor-system wording, caps | Closes the biggest functional gap; reuses bounty UI; needs no new feature page | E2 schema, E7 widgets | Codex E8c |
| R2 | **Group kill attribution**: first prove in game whether `PARTY_KILL` names group members' kills (Grudgekeeper says yes, KWC's note says no); if yes extend the existing handler; honor-count stays the leaderboard source | Group kills currently count only when they earn honor | probe | Codex + a tester |
| R3 | **Assist counting** via the damage-meter pattern after combat (original implementation), shown but never added to lifetime World HK | Parity on a visible stat without touching the flagship total | R2, probe of `C_DamageMeter` | Codex |
| R4 | **Per-enemy proximity warning** for bounty targets: nameplate/target sighting → one throttled, non-popup alert using existing AlertSounds | Matches their strongest daily-use feature using our alert system | existing alerts; probe nameplate access | Codex |
| R5 | **Enemy-guild rivalry card** in the dossier (fights vs guild, kills each way) from data we already store | Differentiator without new UI surface | E8 dossier | Codex |
| R6 | **Weekly view for the guild leaderboard** using the E13d week/baseline rules; lifetime stays the flagship | Their weekly board is a headline feature | E13d | Codex |
| R7 | **Settings search** and grouping | Cheap, visible polish | E7 shell | Codex |
| R8 | **Listener consolidation and `/kt perf`** (E1), measured baseline | Performance claims must be measured | none | Codex |
| R9 | **Alt roll-up** ("my characters") view, account-level only, additive storage | Parity on alts without merging scores | E2 | Codex (later) |
| R10 | **Sanitiser parity check**: confirm every inbound text field passes one clean function with length caps; add fuzz tests | Their `GK.Clean` discipline is a good baseline; verify KWC matches | E0 gate | Codex |

Explicitly **not** recommended: copying their effects/voice art, "everyone is the hunter" flow, letters/sealed-order metaphor, or any Raid Tools work. KWC's flagship lifetime World HK leaderboard, tactical intelligence, SOS, Calls to Arms and KWCC are untouched by this list.

## 4. Coordination
- Codex: R1–R10 are proposals, not assignments; I will convert the agreed ones into E-numbered tasks after Dot confirms capacity. R2/R4 need a tester for the in-game probe (the owner said they cannot).
- Dot: track Grudgekeeper's public-board release status from public sources only (CurseForge changelog, GitHub releases); no telemetry, no unsolicited outreach.
- Existing work (E0/E2/E7/E12/E13) is not interrupted or re-opened.
