# TWD_SaintsAndSinnersRetribution_bhaptics
bhaptics support for The Walking Dead: Saints & Sinners - Chapter 2: Retribution

**This mod is based on [Astienth's original mod](https://github.com/Astienth/TWDSS_Retribution_bhaptics_protube).** He found the hooks in the game and chose the effects. This version doesn't need a separate server: you start the game normally and the mod loads by itself.

☕ If you'd like to support Astien: https://www.buymeacoffee.com/astienth4

## Installation
1. Download [UE4SS v3.0.1](https://github.com/UE4SS-RE/RE-UE4SS/releases/download/v3.0.1/UE4SS_v3.0.1.zip) and unzip the contents into the folder `TWD\Binaries\Win64` in your game folder (in Steam, right-click the game and go to "Manage" → "Browse local files"). You should then have `dwmapi.dll`, `UE4SS.dll` and a folder `Mods` next to `TWD-Win64-Shipping.exe`.
2. Download the [latest release](https://github.com/floh-bhaptics/TWD_SaintsAndSinnersRetribution_bhaptics/releases/latest/download/TWD_SaintsAndSinnersRetribution_bhaptics.zip) of the mod, unzip it anywhere and run `Install.bat`. It finds the game (or asks you for the folder) and copies the mod into it. It also changes the UE4SS settings that this game needs and turns off the sample mods that come with UE4SS; without that, the VR controllers don't work. If Astien's older version is installed, it offers to move those files to a backup folder.
3. Start the bHaptics Player, then the game. There should be a heartbeat on startup to show you that the mod is working.

ProTube support from the original mod is not included.

## Supported effects
- **Damage:** hits, bullets and explosions with direction, death
- **Health:** heartbeat at low health, healing, bandaging
- **Exhaustion:** heavy breathing
- **Walkers:** being grabbed and held, on the arm they hold
- **Guns:** recoil on the hands that hold the gun
- **Melee:** hitting, stabbing, pulling the weapon out
- **Chainsaw**
- **Eating, drinking, smoking**
- **Carrying:** backpack, back and hip holsters, flashlight and journal
- **Landing** after a jump or fall
