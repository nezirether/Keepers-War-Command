# Installing Keepers War Command 3.0.0-RC1

Requires World of Warcraft: Forever 1.60.1 (Interface 16001). Required libraries are included. Overlord and War Effort Scout are optional. The 3.0.0-RC1 public package contains only the `KeepersWarCommand/` addon. Restricted KWCC officer functionality is distributed separately and must not be included in a public KWC package.

1. Exit the game. If updating, back up the existing `KeepersWarCommand` folder and your WoW SavedVariables files.
2. Replace only the `KeepersWarCommand` folder from the KWC ZIP. The final path is `Interface/AddOns/KeepersWarCommand/KeepersWarCommand.toc`. Keep your SavedVariables.
3. Start Forever and enable the add-on in the AddOns list. Type `/kt`.
4. Addon Checker should show version 3.0.0-RC1.

Location sharing is on by default: new installs are told before anything is sent, and players who never chose are asked. Switch it off under Settings, Tactical Map. `/kwcmap debug` opens a report you can copy if guildmates do not appear.

To roll back to 2.0.8, exit the game, save a copy of the current data, and restore the 2.0.8 add-on folder with the SavedVariables backup made before updating. Do not delete SavedVariables during an upgrade or rollback.

KWC 3.0 is scoped to World PvP and guild management. Raid Tools, raid scheduling and command, WarSpoils, and general-purpose LFG are excluded from the active 3.0 addon. Historical SavedVariables and guild partition data remain preserved.

Report issues at https://github.com/nezirether/Keepers-War-Command/issues. Include the add-on version, game version, steps and Lua error text. Leave private chat, officer notes and SavedVariables out of public reports.
