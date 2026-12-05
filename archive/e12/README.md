# E12 pre-removal source archive

The complete public KWC source immediately before E12 is preserved at both:

- branch `archive/e12-pre-removal-8be98e3`
- annotated tag `kwc3-pre-e12-8be98e3`

Both point to integration commit `8be98e33cf747c031848214993e0b6264dd08cad`. This archive includes Raid Tools, Raid Command, Raid Sign-Up, War Spoils, and general Guild LFG before their removal from the active KWC 3.0 product. Original tests remain in Git history; E12 moves feature-specific regression files into this archive directory. Removed general-purpose guild LFG, raid scheduling and command, WarSpoils, all embedded Raid Tools modules and their feature-only test fixtures are retained here as source history, outside the addon packaging boundary.

The active manifest must continue declaring all five existing SavedVariables names (`KWCDB`, `KeepersRaidToolsDB`, `KeepersRaidToolsAttendanceDB`, `KeepersRaidToolsRosterDB`, `KRTForeverNotesDB`). Keep the historical guild partition fields `raidSignups`, `warSpoils`, `raidCommand`/`raidCommandTemplates`, and `guildLFG` intact and isolated. E12 adds no data migration or deletion for those values.

No KWCC source is included in this archive. Public KWC and restricted KWCC remain separate distributions.
