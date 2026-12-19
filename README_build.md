# TWD_SaintsAndSinnersRetribution_bhaptics: events and building

Information for developers. To install the mod, see [README.md](README.md).

## Events in the developer portal

| Event | Plays when | Intensity | Direction |
|---|---|---|---|
| `heartbeat` | Mod connected; every second below 35 health | 1.0 | – |
| `impact` | Player damaged | 1.0 | angle of the attacker if known |
| `explosionface` | Player damaged; death | 1.0 | – |
| `death` | Player dies | 1.0 | – |
| `attachknife_l`, `attachknife_r` | Grabbed or released by a walker: that arm, both arms, front, back | 1.0 | 180 if grabbed from the back |
| `bladehit` | Grabbed or released: head, neck, front, back | 1.0 | 180 if grabbed from the back |
| `shotvisor` | Grabbed or released: head, neck | 1.0 | – |
| `recoilarm_l/r`, `recoilvest_l/r` | Gun fired, melee hit, stab, weapon pulled out | 1.0, supporting hand 0.6 | – |
| | Chainsaw, every 200 ms | 0.4 running, 1.0 throttle | – |
| | Winding a bandage | 0.75 | – |
| `heal` | Food, medicine or bandage finished | 1.0 | – |
| `backpackretrieve`, `backpackstore` | Backpack taken out, let go | 1.0 | – |
| `landafterjump` | Landing | 1.0 | – |

`bullethit` and `onjump` are in the portal but not used, as in Astien's mod.

## Building

Open `TWD_SaintsAndSinnersRetribution_bhaptics.sln` in Visual Studio and build the `Deploy|x64` configuration. This runs `build\deploy.ps1`, which
- copies `scripts\main.lua` and the DLLs into the game's `Mods\TWD_SaintsAndSinnersRetribution_bhaptics\Scripts\` folder (path set in `GameWin64` in the `.vcxproj`)
- copies `StaticConstructObject.lua` into the game's `UE4SS_Signatures\` folder
- sets the engine version in `UE4SS-settings.ini` to 4.27
- adds the mod to `mods.txt` if needed
- creates `release\TWD_SaintsAndSinnersRetribution_bhaptics.zip`

For a release:
- `MOD_VERSION` at the top of `scripts\main.lua` has to match the release tag
- `DEBUG` has to be `false`

## Debugging

UE4SS 3.0.1 can't find the function `StaticConstructObject_Internal` in this game by itself and stops with `PS scan timed out`. The file in `ue4ss\UE4SS_Signatures\` fixes that. If the error returns after a game update, the signature in that file has to be updated.

UE4SS also detects Unreal 4.26, but the game uses 4.27. Without the right version in `UE4SS-settings.ini`, the log ends at `Adding GUObjectArray listeners` and no mods are loaded.

With `DEBUG = true`, every hook registration and every effect is written to `Win64\UE4SS.log`.

Hooks are registered only once per game start. UE4SS finds them by the function's name, so they keep working after a level change; registering them again would play every effect twice.

## Credits

- **Astienth**: original mod, hooks and haptic effects: https://github.com/Astienth/TWDSS_Retribution_bhaptics_protube
- **substatica**: [TWD-CH2-SDK](https://github.com/substatica/TWD-CH2-SDK), used to look up the game's classes
- Built with [UE4SS](https://github.com/UE4SS-RE/RE-UE4SS) and the [bHaptics SDK](https://www.bhaptics.com/develop)
