# Thornlings Windows export and Steam release preparation

## Build and test on Windows

Use the Godot editor version and matching export templates used by the project. The verified build uses Godot 4.7.2. From the repository root in PowerShell, point `$godotExe` at the Godot console executable and choose a new output folder.

```powershell
& ./tools/build-windows.ps1 -GodotExe $godotExe -OutputDirectory './build/windows-01'
```

The [Windows packaging command](../tools/build-windows.ps1) imports the project, exports `Thornlings.exe` and `Thornlings.pck`, and writes `GODOT_NOTICES.txt` from the build engine's license metadata. It leaves existing build folders alone. Keep all three files together and launch the EXE to start the generated cottage. The preset includes the JSON maps and excludes smoke-test scripts. [Godot export documentation](https://docs.godotengine.org/en/stable/tutorials/export/exporting_projects.html) · [Godot license guidance](https://docs.godotengine.org/en/stable/about/complying_with_licenses.html)

The build command stages files beside the requested output folder. It checks that the executable's product name and file description say Thornlings, then opens the exported PCK with the [pack verifier](../tools/verify-release-pack.gd) and checks the entry scene and the patrol and loot art in each bundled cottage. The requested output folder appears after the pack passes. On failure, the console shows the staging folder to inspect.

The verified package launched from a separate folder with the Windows renderer. The PCK check loaded all five cottages, and a test package missing its maps stayed in staging. All four Godot smoke suites passed from source.

## Before the first Steam upload

- The Windows executable and window use the goggled scout icon. The local build verified both icons and the product name in file properties. Update the preview version `0.0.0.0` in `godot/project.godot` when assigning a release version.
- A simulated controller completed a raid in the Windows pack through movement, backpack use, unloading, and extraction. Repeat it with a physical controller and repeat the quit check with a controller and keyboard on a fresh Windows install. Open the menu with **Pause**, **Escape**, or **Menu/Start**. Use the D-pad or left stick to move the controller selection, then **A / Cross** to confirm. The Windows close button and **Alt+F4** use the same confirmation and offer **Save and quit** at an eligible exit.
- The controller can open the backpack with **Y / Triangle**, then use **B / Circle** to cancel a placement or close it. The Windows pack passed simulated use of both shortcuts and switched back to the keyboard HUD on keyboard input. Verify the prompts and buttons with physical controllers and Steam Input.
- The Windows pack passed a simulated disconnect while a controller was in use. The raid paused, an unused controller could disconnect without interruption, and the player could resume after reconnecting or switching to the keyboard. Verify unplugging and reconnecting a physical controller on Windows, then repeat with Steam Input enabled.
- Switching away or minimizing pauses the active Windows raid. Returning leaves **Resume** focused. Native minimize, restore, and focus transfer passed locally. Verify opening and closing the Steam overlay independently before relying on equivalent behavior.
- The desktop pause menu switches between windowed and fullscreen. The Windows package restored the saved window size after normal quit and across a fullscreen relaunch. Oversized dimensions were fitted within the screen work area. Check menu legibility and controller behavior on Steam Deck under Proton. [Steam hardware compatibility](https://partner.steamgames.com/doc/steamhardware/compat)
- Display mode and windowed size live in `user://display.cfg` and setup preferences live in `user://raid_setup.cfg`. Save and quit at the green exit writes `user://raid_checkpoint.cfg`, which restores the raid at the exit. The local Windows pack verified relaunch from a different folder and cleanup after extraction. The Windows package also passed retry and quit without saving when a file lock blocked the checkpoint. An unusable checkpoint opens a notice before starting a fresh raid and remains on disk. Verify profile isolation and Steam updates before configuring cloud sync. [Godot data paths](https://docs.godotengine.org/en/stable/tutorials/io/data_paths.html)
- Keep the generated `GODOT_NOTICES.txt` with each export. Verify the rights and credits for the assets Thornlings ships before distributing a release. [Godot license guidance](https://docs.godotengine.org/en/stable/about/complying_with_licenses.html)
- After a Steamworks App ID and Windows depot exist, stage the Windows package at the depot root and set the Windows launch option to `Thornlings.exe`. Install an internal test build through Steam and run a complete raid on a clean Windows machine. [SteamPipe upload instructions](https://partner.steamgames.com/doc/sdk/uploading)
- Prepare the store page and the game build for Valve's separate reviews. Match the supported features and operating systems listed on the store page to the verified build. [Steam review process](https://partner.steamgames.com/doc/store/review_process)