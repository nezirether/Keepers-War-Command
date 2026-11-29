# Keepers War Command 2.0.8: Seen on every map

For WoW Forever 1.60.1 (Interface 16001). Changes since 2.0.6.

## Location sharing

- **New installs:** sharing your location is on. War Command tells you so before anything is sent, with a button to turn it off.
- **Updating and never chose:** War Command asks you first. Nothing is sent until you answer.
- **Already turned it off:** it stays off. **Already turned it on:** it stays on, also if you change guild.
- Your position goes only to your current guild, only in the open world, and is never saved. Change it any time under Settings, Tactical Map, or with `/kwcmap share off`.

## Guildmates on other map add-ons can now see you

- While you share, guildmates who use **GuildMap, OpenMap, GuildMapLite, GuildMate's location or Guild Map** can see you, even without War Command.
- War Command sends only your own position, and only when a guildmate is actually using that add-on.
- If you already share, War Command asks before doing this.
- If you run one of those add-ons yourself, it keeps doing its own sharing. Hiding in GuildMap hides you from all of them.

## Tactical Map

- Also shows guildmates who share through **OpenMap**, placed correctly on its continuous world map.
- Clearer settings, separate marker sizes for the world map and minimap.
- Markers close together list everyone in the tooltip, names stay readable at any zoom, and your death markers show who killed you when recorded.
- Much less work for the game each time a position arrives.

## War Room

- The Dashboard shows your watched enemies and how many guildmates are online, and its rows open the exact bounty, call, group, raid or enemy.
- World PvP, Guild Records and Guild Hall have painted emblems in the navigation.
- Raid sign-ups show who is online. Guild groups show whether the leader is online.
- Long confirmation messages no longer crowd their buttons.

## World PvP and Guild Records

- Enemy search updates as you type. The enemy list and watchlist show where and when each enemy was last reported, and open bounties.
- Post a bounty from an enemy's page, and open an enemy's page from your watchlist.
- Records label the game's figures and War Command's own recorded deaths separately. `/kt deathstats` shows what your game reports.

## Seasons

- Winter Veil decorations end on December 31. The next season appears in January when its artwork arrives.

## Updating

Exit the game, back up the `KeepersWarCommand` folder and your SavedVariables, then replace the folder (delete the old one first, do not copy over it). Keep your SavedVariables. Restart the game rather than using `/reload`.

Guildmates on 2.0.5 and later keep working with 2.0.8.
