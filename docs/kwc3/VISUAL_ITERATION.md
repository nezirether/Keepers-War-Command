# KWC visual iteration: install, capture, rollback

The optional Windows helper `tools/kwc_visual_install.ps1` installs a public KWC development ZIP into an explicitly supplied WoW Forever `Interface\AddOns` directory. It defaults to a **dry run**. It does not launch or control the game, access credentials, or read/write `WTF` or SavedVariables.

## Install on Windows PowerShell

1. Close WoW Forever completely.
2. Obtain the exact public development ZIP and its SHA-256 from the handoff. Extract no files manually.
3. Start PowerShell and first preview the action (replace the two paths and expected digest):

   ```powershell
   .\tools\kwc_visual_install.ps1 -Action Install `
     -ZipPath 'C:\Downloads\KWC-dev.zip' `
     -AddOnsPath 'D:\World of Warcraft Forever\Interface\AddOns' `
     -ExpectedSha256 '<sha256>'
   ```

4. Check the printed ZIP digest, target folder and that the correct client AddOns path is selected. Then repeat with `-Apply` appended.
5. Start WoW. The helper never starts the game. Once logged in, use `/reload` after each source/build update.

The helper accepts ZIPs with exactly one root folder, `KeepersWarCommand/`, and requires its TOC. It rejects unsafe archive paths. When replacing an existing installation, it moves only `AddOns\KeepersWarCommand` into a timestamped sibling folder `KeepersWarCommand.backup-*`, stages the new addon beside it, and restores the old folder if installation fails. It does not touch other addon folders, the game executable, `WTF`, account folders, or SavedVariables.

## Roll back

Close the client. Choose the backup path printed by the install helper, then preview:

```powershell
.\tools\kwc_visual_install.ps1 -Action Rollback `
  -AddOnsPath 'D:\World of Warcraft Forever\Interface\AddOns' `
  -RollbackFrom 'D:\World of Warcraft Forever\Interface\AddOns\KeepersWarCommand.backup-<timestamp>'
```

Append `-Apply` after verifying the source and target. The helper copies the chosen backup into a staging folder and keeps the backup untouched. The currently active addon is preserved under a new timestamped sibling backup before restoration. If the helper is unavailable, close WoW, rename the current `KeepersWarCommand` folder, rename the chosen backup to `KeepersWarCommand`, then relaunch. Never delete `WTF` or SavedVariables for visual iteration.

## Native screenshot capture

The client is not available in the Linux build workspace, so no live capture or Forever rendering claim is made here. After Claude provides the dev-only `/kt visual` preview and an installable ZIP:

1. Record the exact commit, ZIP filename and SHA-256 from the handoff. Capture those alongside every screenshot.
2. In game, open `/kt visual`. Use its isolated Horde, Alliance and Shared preview selector; this must not change the character's real faction or guild identity.
3. Capture the production Leaderboards frame at normal and compact scale for each preview faction. Include the DEV PREVIEW watermark. Capture the fixture mix (top three, ordinary rows, known/unknown portrait and class data, long names) and the empty state.
4. Capture the preview's portrait capability diagnostics in chat/frame. Do not add invented portrait/class data to a live profile.
5. Use the game's normal screenshot key. Keep screenshots tied to the exact tested build; do not use offline composites as client evidence.

No art conversion is performed by this helper. Only assets explicitly accepted by Dot are eligible for conversion; unapproved development textures remain excluded from final distribution.
