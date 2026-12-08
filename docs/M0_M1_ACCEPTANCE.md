# M0/M1 private candidate acceptance

The [master specification](MASTER_SPEC.md) controls scope. Record evidence in [#51](https://github.com/nezirether/Keepers-War-Command/issues/51). This is a private native-client gate, not approval to merge or publish.

## Candidate intake

Record the exact source SHA, build ID, ZIP SHA-256, manifest and private artifact location. Verify that the ZIP installs as one complete addon, the TOC targets Forever 1.60.1 (16001), every TOC entry exists in load order, and the payload contains no RC1 source/art, private officer files, old libraries or archived content. Confirm that the new build writes only its isolated saved-variable store. Back up the existing AddOns and WTF data and use a separate test installation/profile; don't overwrite the installed release or migrate live data.

Codex supplies the engineering SHA, versioned UI contract, native capabilities actually observed and fallbacks. Claude supplies the integrated SHA and native Horde/Alliance views; prototypes are not evidence. Dot reconciles the SHA and artifact and records an explicit private GO/NO-GO. If any client check has not run, mark it **not run** rather than **pass**.

## Focused native runs

| Run | Perform | Pass |
| --- | --- | --- |
| Solo | Start with no guild connection. Record a legitimate World PvP death and a verified kill in the same opponent history; close and reload. | History and revenge evidence persist once, the evidence type is visible and no guild connection is required. Unknown evidence is not credited. Pet/Feign Death/duplicate events yield no false credit; BG and open-world counts stay separate. |
| Guild | Use two consenting same-faction guild clients. From the death entry, use the backup binding; on the other client accept and locate from the alert in at most two actions. Update responder state and close the call with an explicit outcome. | Both clients see one call and consistent responder/outcome state. No waypoint without available, opted-in location. The after-action entry shows what actually happened, not an assumed victory. |
| Reload and scope | Reload or reconnect the second client during the flow, then after closure/expiry; check a guildless or wrong-guild context. | History can recover without a repeat urgent alert; closed/expired calls do not reopen and no other guild sees private events. Unsupported capabilities degrade without errors or fabricated data. |
| Presentation and quiet modes | Repeat the short call flow with an Alliance guild pair and verify both factions' compact/full UI. Turn streamer redaction on and location sharing off; check an instance/loading transition and nonurgent combat activity. | Faction identity is distinct without changing the action order; labels and keyboard focus are readable, no private coordinates leak, ineligible automatic alerts are suppressed, and nonurgent activity does not interrupt combat. Media is original or native and no Lua errors appear. |

At the same exact head, run the smallest available offline suite covering TOC/load, data isolation, event attribution, sender scope, dedup/reload and expiry. Reuse matching native evidence without re-running unaffected scenarios.

Log each run with **head / ZIP hash / client build / faction / expected / observed / pass, fail, or not run / evidence link**, redacting private information. One blocker per distinct defect with a reproduction in #51. M2 bounty and rank data are not required to prove M1: existing home destinations may show an honest unavailable state, never synthetic live data.
