# Keepers War Command 3.0.0-RC1: The War Room for every guild

For WoW Forever 1.60.1 (Interface 16001). Release candidate for 3.0. Changes since 2.0.8.

## Any guild, Horde or Alliance

- The War Room carries your own guild's name and works for any guild on either faction. Guild data, messages and records stay separate per guild, and switching guilds keeps your personal history.
- Officer-only actions follow your guild's real permissions and stay locked when they cannot be confirmed.

## World PvP leaderboard

- Lifetime and weekly guild rankings for open-world honorable kills. Battleground kills are counted separately and never mixed into World PvP totals.
- Past weeks can be browsed. Rows show each member's verified rank and faction banner.
- Rankings stay quick for very large guilds.

## Bounty Board

- Post, edit and complete bounties, report sightings and claims, and open a wanted target's dossier.
- Pledges and payouts are recorded and ranked, with native coin icons. Payments are recorded by players: War Command does not move gold or prove a payment.

## Enemy intelligence

- Enemy dossiers combine what your guild has seen: race and class when verified, encounter history, bounties and your own private notes.
- Confirmed, suspected and victim-reported attackers are labelled separately.
- The watchlist follows a verified enemy across a name change.

## Guild Rivalries and activity

- Guild Rivalries tracks the enemy guilds you fight in the open world, with each member's standing against them.
- The Dashboard activity feed shows kills, deaths, completed calls, bounty claims and recorded payouts, with unread markers.
- Your record shows kill/death and best kill streak from kills War Command recorded.

## Streamer Mode

- New in Settings, off by default. Hides player names and locations on screen, in alerts, tooltips and the Tactical Map, and turns off copying locations. Your records, searches and guild sync are unchanged.

## Calls to Arms, alerts and Tactical Map

- Calls to Arms, alerts, sounds and the Tactical Map carry over from 2.0.8, including the location-sharing choices you already made.
- Count fields and alert previews follow your faction.

## Removed from 3.0

- Raid Tools, raid scheduling and command, WarSpoils and general-purpose LFG are no longer part of the add-on. Their saved data is kept, not deleted.

## Known limitations

- Bounty payments are self-reported; there is no automatic payment or proof.
- Kill assists are not tracked. Totals count what War Command recorded, not complete game history.
- Cross-guild faction-wide sharing is not enabled.

## Updating

Exit the game, back up the `KeepersWarCommand` folder and your SavedVariables, then replace the folder (delete the old one first, do not copy over it). Keep your SavedVariables. Restart the game rather than using `/reload`.

To roll back, restore your 2.0.8 folder together with the SavedVariables backup you made before updating.

---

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
