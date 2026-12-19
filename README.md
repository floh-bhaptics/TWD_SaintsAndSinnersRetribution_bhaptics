# TWD_SaintsAndSinnersRetribution_bhaptics
bhaptics support for The Walking Dead: Saints & Sinners - Chapter 2: Retribution

**This mod is based on [Astienth's original mod](https://github.com/Astienth/TWDSS_Retribution_bhaptics_protube).** He found the hooks in the game and chose the effects. This version doesn't need a separate server: you start the game normally and the mod loads by itself.

☕ If you'd like to support Astien: https://www.buymeacoffee.com/astienth4

## Installation
1. Download [UE4SS v3.0.1](https://github.com/UE4SS-RE/RE-UE4SS/releases/download/v3.0.1/UE4SS_v3.0.1.zip) and unzip the contents into the folder `TWD\Binaries\Win64` in your game folder (in Steam, right-click the game and go to "Manage" → "Browse local files"). You should then have `dwmapi.dll`, `UE4SS.dll` and a folder `Mods` next to `TWD-Win64-Shipping.exe`.
2. Download the [latest release](https://github.com/floh-bhaptics/TWD_SaintsAndSinnersRetribution_bhaptics/releases/latest/download/TWD_SaintsAndSinnersRetribution_bhaptics.zip) of the mod, unzip it anywhere and run `Install.bat`. It finds the game (or asks you for the folder) and copies the mod into it. If Astien's older version is installed, it offers to move those files to a backup folder.
3. Start the bHaptics Player, then the game. There should be a heartbeat on startup to show you that the mod is working.

ProTube support from the original mod is not included.

## Supported effects
- **Damage:** hits with direction, death
- **Health:** heartbeat at low health, eating, medicine, bandaging
- **Walkers:** being grabbed and breaking free, depending on where they hold you
- **Guns:** recoil on the hands that hold the gun
- **Melee:** hitting, stabbing, pulling the weapon out
- **Chainsaw**
- **Backpack:** taking it out and putting it away
- **Landing** after a jump or fall
