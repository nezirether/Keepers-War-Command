# Blood Trials companion navigation (optional, versioned, local)

KWC and Blood Trials stay completely independent. The only coupling is one optional, read-only, in-process capability that Blood Trials may publish. No shared SavedVariables, no combat or trophy data, no network messages, no dependency in either TOC.

## Capability (proposed v1, to be agreed through Dot)

Blood Trials publishes, when its UI is ready:

```lua
_G.BloodTrialsNavigation = {
    apiVersion  = 1,                               -- integer major; KWC accepts exactly 1
    Open        = function(fromAddon) end,         -- returns true when Blood Trials is now shown; false, reason otherwise
    IsAvailable = function() end,                  -- optional; returns true, or false, reason (shown as the tooltip)
    icon        = "Interface\\Icons\\...",         -- optional native texture path for the tab
}
```

`Open` must be safe to call from a click, must not require combat-safe state beyond what Blood Trials itself needs, and should return `false, "reason"` instead of raising. KWC calls it under `pcall`, passes `"KeepersWarCommand"` as `fromAddon`, and closes War Command **only** when it returns `true`.

## KWC behaviour (`UI/Companion.lua`)

| Situation | Tab | Click |
|---|---|---|
| Installed, enabled, loaded, `apiVersion == 1`, `IsAvailable` true | full colour | opens Blood Trials, then closes War Command |
| Not installed | greyed, visible | none; tooltip "not installed" |
| Installed but disabled | greyed | none; tooltip explains how to enable |
| Enabled but not loaded | greyed | none; reload hint |
| Loaded, interface missing or different major | greyed | none; "update Blood Trials" |
| `IsAvailable` returns false | greyed | none; Blood Trials' own reason |

State is re-probed on every refresh, so installing, enabling or reloading either addon is picked up without restarting. The add-on folder name probed is `BloodTrials`.

## Reciprocal navigation

Blood Trials can offer the mirror tab by probing `_G.KeepersWarCommandNavigation` with the same shape (`apiVersion`, `Open`, `IsAvailable`, `icon`). KWC does not publish it in this change: the owner directive sequences the Blood Trials update after its release qualification. Until then the capability above is the only contract, and it changes nothing in Blood Trials.
