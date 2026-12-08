# CurseForge release record

Keepers War Command 2.0.0 was published on November 24, 2026 for WoW Forever 1.60.1 (Interface 16001). The current integrated public source is 2.0.8; this file records the historical 2.0.0 release artifact.

- [CurseForge release file](https://www.curseforge.com/wow/addons/keepers-war-command/files/9793652) (project 1801567, file 9793652)
- [GitHub stable release](https://github.com/nezirether/Keepers-War-Command/releases/tag/v2.0.0)
- ZIP: `KeepersWarCommand-2.0.0.zip`
- SHA-256: `c12dfefed88a68fda033ca9c59da1814861350677a2c554abad3f8e2161ec5e2`
- Public runtime verified against `8ff88f8e1be672155241ac9ee35c20a81d7b57b8` (build source `56a10e37753f3d38821eaf45f6b3f740b5e21447`).
- All 243 ZIP files matched their Git blobs byte for byte; the ZIP contains only `KeepersWarCommand/`.

## KWC 3.0.0-RC1 (pending)

The owner authorized publishing 3.0.0-RC1 as a CurseForge Release on 2026-12-08 (issue #11 comment 7524194831), after native testing. Upload only the exact artifact recorded in the [handoff log](docs/HANDOFF.md) after Codex QA reports GO, using `curseforge-metadata.json`. Record the CurseForge file ID, link and verified SHA-256 here once published.

2.0.8 remains the rollback release. Its public KWC package and restricted KWCC package must remain separate. Raid Tools are outside active 3.0 product scope; preserve their source/history and SavedVariables without shipping them in active 3.0 packages.

See [installation and rollback](INSTALLATION.md) and the [release notes](CURSEFORGE_CHANGELOG.md).
