# /kt visual: native-client inspection (3.0.0-dev.2)

Dev-only preview of the production Leaderboards frame with fixed sample data. It is available only in builds whose version contains `dev`; a release build refuses the command. It writes no SavedVariables, sends no addon messages, and disables Refresh, Post bounty and every other page while open. Closing the window or `/kt visual close` restores everything.

## Install and roll back
1. Quit WoW Forever. Back up `Interface\AddOns\KeepersWarCommand` (copy the folder somewhere safe).
2. Delete the old `KeepersWarCommand` folder, then extract the ZIP so `KeepersWarCommand` sits directly under `Interface\AddOns`. Do not touch `WTF` or `SavedVariables`.
3. Start the game, `/reload` after any later swap.
4. Roll back: quit, delete the folder, restore the backup.

## Commands
`/kt visual` open (Horde cast) | `horde` | `alliance` | `shared` | `normal` | `compact` | `empty` | `source` (cycle portrait source) | `badges` (native PvP rank badges) | `art` (library art on/off) | `guild` / `neutral` (guild skin vs faction art) | `close`.
The side panel has the same controls and shows API availability, every race-face source side by side (green or blank = that source is missing in this client), class icons, PvP rank badges 1-14, and the client fonts.

## What to capture
Horde and Alliance, normal and compact, plus the side panel and `/kt visual source` for each source. Note which source shows faces, and whether the badges and class icons render.
