# Installing Keepers War Command 2.0.8

Requires World of Warcraft: Forever 1.60.1 (Interface 16001). Required libraries are included. Overlord and War Effort Scout are optional. The 2.0.8 public package contains the `KeepersWarCommand/` addon. Restricted KWCC officer functionality is distributed separately and must not be included in a public KWC package.

1. Exit the game. If updating, back up the existing `KeepersWarCommand` folder and your WoW SavedVariables files.
2. Replace only the `KeepersWarCommand` folder from the KWC ZIP. The final path is `Interface/AddOns/KeepersWarCommand/KeepersWarCommand.toc`. Keep your SavedVariables.
3. Start Forever and enable the add-on in the AddOns list. Type `/kt`.
4. Addon Checker should show version 2.0.8.

Location sharing is on by default: new installs are told before anything is sent, and players who never chose are asked. Switch it off under Settings, Tactical Map. `/kwcmap debug` opens a report you can copy if guildmates do not appear.

To roll back, exit the game, save a copy of the current data, and restore the previous add-on folder with its matching SavedVariables backup. Do not delete SavedVariables during an upgrade or rollback.

KWC 3.0 is scoped to World PvP and guild management. Raid Tools, raid scheduling and command, WarSpoils, and general-purpose LFG are excluded from the active 3.0 addon. Historical SavedVariables and guild partition data remain preserved. The existing download links and instructions above describe 2.0.8.

Report issues at https://github.com/nezirether/Keepers-War-Command/issues. Include the add-on version, game version, steps and Lua error text. Leave private chat, officer notes and SavedVariables out of public reports.
