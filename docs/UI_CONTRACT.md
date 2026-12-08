# KWC UI contract (Claude, UI lead) — engine → presentation

The interface is new code and reads nothing but `ns.Presenter` (`KeepersWarCommand/UI/Presenter.lua`). It never reads engine internals or SavedVariables and never writes either. The engine installs one source table; every field is validated on the way in, and anything malformed is dropped (fail closed).

Addon files share the private namespace (`local _, ns = ...`). Install the source from engine code with:

```lua
ns.Presenter.SetSource({ Snapshot = fn, Act = fn, Redact = fn })   -- all three optional
ns.UI.Refresh()          -- redraw if the window is open (cheap; call on any state change)
ns.UI.Notify(call)       -- urgent alert; only calls with urgent=true and status open/responding interrupt
```

## `source.Snapshot()` → table
```lua
{ ready=true, preview=false, note="shown in the header strip when not ready",
  calls = { { id="stable string", kind="backup|death|sighting", title="Thrall was slain",
      zone="Hillsbrad Foothills", coords="52.1, 47.8", age=12 (seconds), expiresIn=280 (seconds),
      urgent=true, mine=false, status="open|responding|resolved|expired",
      evidence="observed|inferred|reported|confirmed",
      enemyCount=nil,            -- leave nil when unknown; the UI says "enemy count unknown"
      responders={coming=3,total=9}, myStatus=nil|"coming"|"maybe"|"busy",
      canAccept=true, canLocate=false } },
  bounties = { { id, target, race="Undead", class="Rogue", sex=2|3|nil, level, reward="50g",
      zone, seenAge (seconds), status="active", mine=false, evidence } },
  rank = { available=true, reason="shown when unavailable",
      weekly={hk=142, position=3, of=24}, lifetime={hk=1980, position=5, of=24},
      honorRank=8, honorTitle="Knight-Captain",   -- the game's own rank, shown as separate
      stale=false } }
```
Ages are relative seconds so the UI stays honest between pushes. Race/class are the client's own tokens or names; anything unrecognised renders as an initial, never a guess. `rank` must be World PvP only (battlegrounds excluded); the UI states this on screen.

### Engine addendum 1 — personal combat feed
The source adds `personalCombat` and `combatStats` to `Snapshot()`; they are optional until the UI presenter explicitly validates and forwards them. The source does not read UI state or bypass the Presenter.

```lua
personalCombat = { { id, kind="kill|death", opponent=nil|string,
  observedAt=unixSeconds|nil, context="WORLD|BATTLEGROUND|ARENA|INSTANCE|UNKNOWN",
  evidence="CHAT_MSG_COMBAT_HONOR_GAIN|PLAYER_DEAD", honorObserved=boolean,
  revenge=boolean, avengedGuildmate=boolean, status="observed" } },
combatStats = { kills, deaths, worldKills, battlegroundKills, unknownContextKills }
```

`opponent` is nil when the native event does not identify the attacker. A `PLAYER_DEAD` event alone does not prove who caused the death; it must not be joined to an unrelated kill. Revenge and guild avenge are false unless a verified matching death record exists. The native client must establish any supported attacker evidence before these fields can become true.

### Engine settings schema 1
Persistent boolean preferences owned by the engine: `shareOwnLocation=false`, `shareDeathAlerts=false`, `streamerMode=false`, and `quietMode=false`. Location and death sharing govern guild transmission; streamer mode only redacts rendered names/locations and leaves canonical records unchanged; quiet mode suppresses urgent presentation alerts. Defaults are privacy-safe. The Presenter currently needs an additive validated `settings` field and named setting actions before a Settings screen can edit these values; slash commands remain available meanwhile.

## `source.Act(action, id)` → `true` or `false, "reason shown to the player"`
Actions: `accept`, `maybe`, `busy`, `locate`, `resolve`, `backup` (player-initiated only), `dismiss`, `mute`. The UI sends nothing else. `accept`/`locate` are single clicks; `locate` is only enabled when `canLocate`. Unsupported action → return `false, reason`, never raise.

## `source.Redact(value, kind)` → string
`kind` is `"name"` or `"location"`. Called at render time for player names and zones in the window, tooltips and alerts. Return the value unchanged when streamer redaction is off. Canonical data stays untouched.

## Entry points the UI provides
`/kwc` (and `/kwc home|room`) toggles the War Room; `/kwc backup` sends `Act("backup")`; `/kwc preview`, `/kwc preview off` and `/kwc alert` use clearly labelled fixture data that never mixes with live data. Core.lua's handler still receives every other argument. `Bindings.xml` provides "Request Backup" (`KWC_RequestBackup`) and "Open War Room".

## What the UI does not own
Persistence (including UI preferences and presets), event routing, transport, permissions, privacy policy, sounds, alert position settings and digest scheduling are engine concerns; the UI exposes hooks (`ns.Alert.muted`, `ns.Alert.duration`) and will bind to settings once the engine defines them. Tell me the settings schema and I will build the searchable Settings screen against it.
