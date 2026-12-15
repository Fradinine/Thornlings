# Thornlings Windows export and Steam release preparation

## Build and test on Windows

Use the Godot editor version and matching export templates used by the project. The first verified build used Godot 4.7.2. From the repository root in PowerShell, point `$godotExe` at the Godot console executable and run:

```powershell
$buildRoot = Join-Path $PWD 'build/windows'
New-Item -ItemType Directory -Force -Path $buildRoot | Out-Null
& $godotExe --headless --path godot --editor --import --quit
if ($LASTEXITCODE -ne 0) { throw 'Godot import failed' }
& $godotExe --headless --path godot --export-release 'Windows x86_64' (Join-Path $buildRoot 'Thornlings.exe')
if ($LASTEXITCODE -ne 0) { throw 'Windows export failed' }
```

Keep `Thornlings.exe` and `Thornlings.pck` together. Launch the EXE from that directory to start the generated cottage raid. The preset bundles the JSON maps the game reads at runtime and excludes the smoke-test scripts. Keep generated binaries and logs out of source control. [Godot export documentation](https://docs.godotengine.org/en/stable/tutorials/export/exporting_projects.html)

The local release smoke check launched the x64 EXE with the desktop renderer and verified the cottage scene loaded without logged errors. A second check loaded all five layouts from the exported PCK. All four Godot smoke suites passed from source.

## Before the first Steam upload

- A simulated controller completed a raid in the Windows pack through movement, backpack use, unloading, and extraction. Repeat it with a physical controller and repeat the quit check with a controller and keyboard on a fresh Windows install. Open the menu with **Pause**, **Escape**, or **Menu/Start**.
- The desktop pause menu switches between windowed and fullscreen. The packaged Windows data passed a fullscreen round trip back to a 1280×800 window. Check controller reconnection and legibility through Steam and on Steam Deck under Proton. [Steam hardware compatibility](https://partner.steamgames.com/doc/steamhardware/compat)
- Display mode lives in `user://display.cfg`. The chosen cottage and scout live in `user://raid_setup.cfg` and restore on launch from a different build folder. The restored cottage starts a fresh attempt. Verify in-progress raid save behavior before configuring cloud sync. [Godot data paths](https://docs.godotengine.org/en/stable/tutorials/io/data_paths.html)
- Include Godot and bundled-library notices and verify the rights and credits for the shipped game assets. [Godot license guidance](https://docs.godotengine.org/en/stable/about/complying_with_licenses.html)
- After a Steamworks App ID and Windows depot exist, stage the EXE and PCK at the depot root and set the Windows launch option to `Thornlings.exe`. Install an internal test build through Steam and run a complete raid on a clean Windows machine. [SteamPipe upload instructions](https://partner.steamgames.com/doc/sdk/uploading)
- Prepare the store page and the game build for Valve's separate reviews. Match the supported features and operating systems listed on the store page to the verified build. [Steam review process](https://partner.steamgames.com/doc/store/review_process)