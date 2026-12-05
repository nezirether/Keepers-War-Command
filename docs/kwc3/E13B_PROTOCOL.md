# E13b — FWB1 protocol and validation

Status: protocol and adversarial tests only. This code does not register chat prefixes, send messages, persist records, or make the board available. Cross-guild transport remains unverified and public availability remains blocked on the separate in-client E13a proof.

## Wire format

Prefix: `KWCF1`. Payload:

```text
1|realm|faction|scopeWeek|type;field1;field2;...
```

The header is pipe-separated to make realm, faction, and the active UTC week explicit. Type fields are semicolon-separated. All payloads are printable ASCII, contain no control bytes, and are limited to 255 bytes including separators. Delimiters cannot appear inside values. The scope week is `floor((UTC timestamp - 2026-01-05 00:00 UTC) / 604800)`.

| Type | Ordered body fields |
| --- | --- |
| `H` | digest, bountyCount, weeklyCount |
| `B` | id, rev, target, targetRealm, race, class, level, reward, expiresAt |
| `P` | bountyId, rev, amount |
| `C` | bountyId, rev |
| `S` | bountyId, rev, state (`confirmed`, `paid`, `received`, or `disputed`) |
| `W` | player, scoreWeek, baselineAt, delta |
| `G` | guild, scoreWeek, sum, reporters |

`scoreWeek` may describe the active or immediately previous week; the header must always match the receiver's current realm, faction, and active week. Bounties expire within seven days. Weekly deltas are bounded to 3,000; aggregate values and counts are bounded by the protocol validator.

## Trust and replay boundaries

`FactionBoard.Protocol.Decode` requires the receiver's expected realm, faction, week, the server-delivered addon-message sender, and current time. It rejects wrong scope, own echoes, bad sender strings, malformed headers, noncanonical integers, unknown fields/types, stale weekly scores, invalid expiry, controls, non-ASCII bytes, and oversize payloads. Sender identity is never serialized; decoded actor identity comes only from the transport argument. Network peers are still unverified and cannot establish a trusted settlement or score.

`Encode` accepts only the type's declared fields; unknown keys such as guild-private metadata and a caller-supplied `sender` are rejected. This is a field-shape boundary, not a proof that the caller's values were public. The later consent/public-builder task must enforce source-data authorization before calling it.

`NewReplayCache` keeps a bounded, in-memory receipt cache. Exact `(type, id, revision, sender)` repeats and lower revisions are rejected. A bounty's original sender cannot be replaced by a higher-revision sender. Pledges, claims, and settlement labels are sender-scoped at this layer; authority rules for claims and settlement still belong to the store. Weekly score/aggregate values act as monotone revisions. The cache is not persistence and its eviction does not provide durable replay protection; the store task must retain deduplication and expiry across reloads.

## Verification

`tests/faction_board_protocol.lua` covers all seven message types, round trips, scope and sender checks, duplicate/stale revisions, sender takeover, expiry, maximum-size boundaries, and deterministic binary and byte-mutation fuzzing. It runs on Lua 5.1 and LuaJIT through the public regression gate. No network transport or faction-wide delivery behavior is claimed.
