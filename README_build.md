# TWD_SaintsAndSinnersRetribution_bhaptics: events and building

Information for developers. To install the mod, see [README.md](README.md).

## Events in the developer portal

| Event | Plays when | Intensity | Direction |
|---|---|---|---|
| `heartbeat` | Mod connected; every second below 35 % health | 1.0 | – |
| `impact` | Health drops | 0.5 – 1.0 by damage, half while grabbed | angle if known |
| `bullethit` | Same, if the damage type sounds like a gun | 0.5 – 1.0 by damage | angle if known |
| `explosionbelly` | Same, if the game reports radial damage | 0.5 – 1.0 by damage | angle if known |
| `explosionface` (visor) | Any damage; death | 1.0 | – |
| `shotvisor` | Grabbed at head or neck | 1.0 | – |
| `death` | Player dies | 1.0 | – |
| `heal` | Health rises | 1.0 | – |
| `lungcontraction2` | Every 1.5 s while exhausted | 1.0 | – |
| `zombiegrabarm_l/r` | Grabbed by that arm | 1.0 | – |
| `zombiegrabvest_l/r` | Grabbed anywhere | 1.0 | 180 if grabbed from the back |
| `zombieholdarm_l/r` | Every second while that arm is held | 1.0 | – |
| `recoilarm_l/r`, `recoilvest_l/r` | Gun fired, melee hit, stab, weapon pulled out | 1.0, supporting hand 0.6 | – |
| | Chainsaw, every 200 ms | 0.4 running, 1.0 throttle | – |
| | Winding a bandage | 0.75 | – |
| `eating`, `drinking`, `smoking` | Consuming something, chosen by the item's name | 1.0 | – |
| `backpackretrieve`, `backpackstore` | Backpack taken out, put away | 1.0 | – |
| `backpackretrieve_r`, `backpackstore_r` | Weapon drawn from the back, put there | 1.0 | – |
| `hipholster_l/r` | Weapon put into or drawn from the hip holster on that side | 1.0 | – |
| `lampout` | Flashlight taken out, put away | 1.0 | – |
| `bookout` | Journal taken out, put away | 1.0 | – |
| `landafterjump` | Landing | 1.0 | – |

In the portal but not used: `attachknife_l/r`, `bladehit`, `onjump`.

## How it works

Health, grabs, exhaustion, holsters and consumed items are read from the player every 100 ms, using functions and properties of the game's C++ classes. Weapons, bandages and landing use hooks on blueprint functions.

## Building

Open `TWD_SaintsAndSinnersRetribution_bhaptics.sln` in Visual Studio and build the `Deploy|x64` configuration. This runs `build\deploy.ps1`, which
- copies `scripts\main.lua` and the DLLs into the game's `Mods\TWD_SaintsAndSinnersRetribution_bhaptics\Scripts\` folder (path set in `GameWin64` in the `.vcxproj`)
- copies `StaticConstructObject.lua` into the game's `UE4SS_Signatures\` folder
- runs `ue4ss\configure_ue4ss.ps1`, which changes `UE4SS-settings.ini` and turns off the UE4SS sample mods in `mods.txt`
- adds the mod to `mods.txt` if needed
- creates `release\TWD_SaintsAndSinnersRetribution_bhaptics.zip`

For a release:
- `MOD_VERSION` at the top of `scripts\main.lua` has to match the release tag
- `DEBUG` has to be `false`

## Debugging

UE4SS 3.0.1 can't find the function `StaticConstructObject_Internal` in this game by itself and stops with `PS scan timed out`. The file in `ue4ss\UE4SS_Signatures\` fixes that. If the error returns after a game update, the signature in that file has to be updated.

UE4SS also detects Unreal 4.26, but the game uses 4.27. Without the right version in `UE4SS-settings.ini`, the log ends at `Adding GUObjectArray listeners` and no mods are loaded.

With the default UE4SS hooks and sample mods, the game doesn't set up the player properly and the VR controllers don't work. `configure_ue4ss.ps1` turns them off. `HookLoadMap` is on by default in UE4SS 3.0.1 although it isn't in the settings file.

With `DEBUG = true`, every hook registration and every effect is written to `Win64\UE4SS.log`.

Hooks are registered only once per game start. UE4SS finds them by the function's name, so they keep working after a level change; registering them again would play every effect twice.

## Credits

- **Astienth**: original mod, hooks and haptic effects: https://github.com/Astienth/TWDSS_Retribution_bhaptics_protube
- **substatica**: [TWD-CH2-SDK](https://github.com/substatica/TWD-CH2-SDK), used to look up the game's classes
- Built with [UE4SS](https://github.com/UE4SS-RE/RE-UE4SS) and the [bHaptics SDK](https://www.bhaptics.com/develop)
