# Thornlings changelog

Major changes with screenshots from the running builds. See the [development tracker](DEVELOPMENT_TRACKER.md) for the full task list and test record.

## December 20, 2026 — Show controller disconnects in Pause and Quit

If the active controller disconnects while Pause or a confirmation is open, Thornlings tells you to reconnect or use another input. The warning appears alongside the current save or quit message and clears when you resume.

![The Windows quit confirmation shows the controller disconnect and keeps the save warning visible with Cancel selected](docs/changelog/godot-controller-disconnect-notice.jpg)

Verified simulated disconnects during a raid, in Pause, and in Quit at 800×450 and 1280×800. Standalone startup, all five packaged raids, and all four Godot test suites passed. Physical-controller and Steam Input testing remain pending.

## December 20, 2026 — Show how to save before quitting

If you try to quit mid-raid, the prompt tells you to unload loot at the green exit to save. If a checkpoint already exists, it tells you that progress since that checkpoint will be lost. After escape or capture, the prompt describes how the raid ended.

![The Windows quit prompt explains where to save and keeps Cancel selected](docs/changelog/godot-quit-save-guidance.jpg)

Verified the quit prompts for active, saved, escaped, and captured raids at 800×450 and 1280×800 on Windows. Cancel kept the raid and loot, and Save and quit remained available at the exit. Standalone startup, all five packaged raids, and all four Godot test suites passed. Steam installation testing remains pending.

## December 20, 2026 — Keep raids paused while you switch windows

On Windows, controller buttons and the stick wait until Thornlings is back in focus. Switching to another window or minimizing the game keeps the raid paused. When you return, choose **Resume** to continue.

Verified switching between two native Windows windows and minimizing at 1280×800 and 800×450 with simulated controller input. A stick held while returning left the selection in place, and a fresh tilt worked. Standalone startup, all five packaged raids, and all four Godot test suites passed. Steam overlay and physical-controller testing remain pending.

## December 20, 2026 — Update raid prompts when you switch controls in Pause

Use a controller, keyboard, mouse, or touch to resume and the raid HUD immediately shows the corresponding controls. A controller first used in Pause also triggers the disconnect warning if it disconnects after you resume.

The Windows package passed simulated switches at 1280×800 and 800×450, including small stick drift, deliberate stick movement, and controller disconnect. Standalone startup, all five packaged raids, and all four Godot test suites passed. Physical input and Steam Input testing remain pending.

## December 20, 2026 — Remember maximized windows on Windows

Thornlings reopens maximized if you quit with the game maximized. If you go fullscreen from a maximized window, **F11** returns to maximized mode even after a relaunch. Windows **Restore Down** returns to your last normal window size.

Verified both relaunch paths, a 1060×630 normal window, and older or invalid display preferences in the Windows package. Standalone startup, all five packaged raids, and all four Godot test suites passed. Steam installation and Steam Deck testing remain pending.

## December 19, 2026 — Cycle Pause and Quit options with the keyboard

Use the up and down arrows, Tab, or Shift+Tab to cycle through the visible options. The selection wraps at either end, including when a failed save adds **Quit without saving**. Quit confirmation still starts with **Cancel** selected.

Verified keyboard and simulated controller navigation in the Windows package at 800×450 and 1280×800, including resizing with the save warning open and restoring raid focus when resuming. Standalone startup, all five packaged raids, and all four Godot test suites passed. Steam Input and Steam Deck hardware testing remain pending.

## December 19, 2026 — Clear an unreadable checkpoint from the raid

If an old checkpoint cannot load, Thornlings explains how to clear it. Choose **Retry** or **New raid** and confirm. The confirmation also warns you about loot in the current raid. **Cancel** keeps both the checkpoint and your loot.

![New raid warns about the unreadable checkpoint and the secured loot in the current raid](docs/changelog/godot-unreadable-checkpoint.jpg)

The Windows package verified a malformed file in 42-100 and an unsupported version in 682-100. A locked file stayed intact until retry after unlocking. After clearing, the next launch went straight to a fresh raid. Standalone startup, all five packaged raids, and all four Godot test suites passed. Steam installation and hardware controller testing remain pending.

## December 17, 2026 — Recover from a locked checkpoint after capture

Getting caught still ends the raid. If the game cannot clear the checkpoint, it pauses to explain. On quit, you can retry clearing the checkpoint or choose **Quit anyway** after seeing that the saved raid may return next time.

![The quit confirmation warns that the captured raid may return and focuses Retry clearing checkpoint](docs/changelog/godot-capture-checkpoint-recovery.jpg)

In the Windows package, a real file lock reproduced the failure in cottage 682-100. Retrying after unlocking cleared the checkpoint and the next launch started fresh. The separate Quit anyway test preserved the checkpoint. An ordinary capture cleared its checkpoint directly. All five packaged raids, all four Godot test suites, and standalone startup passed. Physical-controller and Steam installation testing remain pending.

## December 17, 2026 — Keep Windows build checks out of player profiles

The Windows build now gives its headless checks a temporary player profile. A clean build preserved an existing checkpoint, raid setup, display and audio settings, and the startup log in a simulated player profile. The package passed all five raid checks and standalone startup. All four Godot smoke suites passed. A forced verification failure restored the caller’s Windows app data path and kept the build in staging. Steam installation testing remains pending.

## December 17, 2026 — Check Windows startup before finishing the build

Each Windows build now launches the exported game and checks that it reaches the cottage before creating the final release folder. If startup fails, the package stays in staging with a log path for troubleshooting.

The new Windows build passed the standalone launch and all five packaged raids. All four Godot smoke suites passed. A test package that passed the packaged raid checks and then opened the wrong scene stayed in staging. Steam installation and Steam Deck hardware testing remain pending.

## December 17, 2026 — Verify the standalone Windows launch

The release check opens the packaged Windows game from a folder with spaces and verifies that it reaches the cottage in a fresh player profile. It saves the startup log for troubleshooting.

The current build passed the standalone launch check, all five packaged raid checks, and all four Godot smoke suites. The launch check rejected a package with missing game data and a test package that opened a different scene. Steam installation and Steam Deck hardware testing remain pending.

## December 16, 2026 — Mute game sound from Pause

Choose **Mute sound** or **Unmute sound** in Pause. Thornlings remembers the choice across launches. The HUD still shows directional footstep cues when game sound is muted.

![The pause menu shows the Unmute sound action after muting the game](docs/changelog/godot-pause-audio-setting.jpg)

The Windows package verified controller mute, keyboard unmute, both settings across relaunches, and a visible footstep cue while muted. The standalone executable launched, all five packaged raid checks passed, and all four Godot smoke suites passed. Listening on physical output and Steam installation testing remain pending.

## December 16, 2026 — Switch fullscreen with F11

Press **F11** during a raid or in Pause to switch display modes. Thornlings remembers the selected mode and returns to your previous window size when leaving fullscreen.

The Windows package passed the shortcut, key repeat, menu focus, and relaunch checks. The standalone executable accepted a native F11 key message from a folder with spaces in its path. All five packaged cottages and all four Godot smoke suites passed. Steam installation testing is pending.

## December 16, 2026 — Keep the scout still when resuming with the stick held

A stick tilt used to select **Resume** can no longer send the scout walking as soon as the menu closes. Release held movement controls to move again. If the controls are already idle, your next move works immediately.

The 1280×800 Windows package passed simulated controller checks in 682-100 and 42-100 and a fresh keyboard movement check. The standalone executable launched, all five packaged raid checks passed, and all four Godot smoke suites passed. Physical-controller and Steam Input testing are pending.

## December 16, 2026 — Protect loot before the first save

**Retry** and **New raid** now ask before discarding loot in an active raid, including loot already unloaded at the green exit. **Cancel** is selected first and returns you to the same raid. An early retry with an empty pack and no secured loot stays immediate.

![New raid asks before discarding loot secured at the exit in 42-100](docs/changelog/godot-unsaved-loot-confirmation.jpg)

The Windows package passed tests with carried loot in 682-100 and secured loot in 42-100. It also passed the saved-checkpoint flow, all five packaged cottage raids, and all four Godot smoke suites. Steam installation testing is pending.

## December 16, 2026 — Recover if a saved checkpoint blocks extraction

If Windows blocks Thornlings from clearing a checkpoint, **End raid** pauses and explains the problem. Your secured loot stays in the current raid. Choose **Resume**, then **End raid** again once the file is available.

![End raid paused at the green exit because the active checkpoint could not be cleared](docs/changelog/godot-extraction-checkpoint-recovery.jpg)

The Windows build passed under a real file lock in cottages 682-100 and 42-100. Retrying finished the raid after unlocking, and relaunching started fresh. All five cottages and all four Godot smoke suites passed. Steam installation testing is pending.

## December 16, 2026 — Give a fresh raid a search objective

A fresh raid starts with **Find something to steal**. After you pick up loot, the HUD points you back to the green exit. At the exit it prompts you to unload, then lets you decide whether to leave or go back for more.

![The empty-handed scout starts with a search objective at the green exit](docs/changelog/godot-first-raid-objective.jpg)

![After picking up loot in the kitchen, the objective points back to the green exit](docs/changelog/godot-return-with-loot-objective.jpg)

The rendered Windows package passed the route in cottages 682-100 and 42-100. The packed smoke suite checked the full loop in all five cottages, and all four source suites passed. First-time player comprehension and timing still need a playtest.

## December 16, 2026 — Play through the exported raid before finalizing a Windows build

The Windows builder now runs the generated raid smoke suite against the exported game data. This checks that the scout can reach loot, unload at the exit, and finish a raid with controller input. The suite also checks pursuit, capture, and pause and quit actions.

The new package passed the raid suite, loaded all five cottages, and launched as a standalone Windows game. A deliberate test error kept a second package in staging. All four source smoke suites passed. Physical input and Steam installation testing are pending.

## December 16, 2026 — Fill taller Windows displays

The raid and HUD now use the full height of a 16:10 Windows window. The view keeps its proportions and the pause menu stays centered.

![The raid uses the full 1280×800 frame](docs/changelog/godot-raid-1280x800.jpg)

![The pause menu stays centered in the taller window](docs/changelog/godot-pause-1280x800.jpg)

Verified the rendered frame, HUD bounds, and controller pause and resume at 1280×800 and after resizing to 800×450. The standalone Windows executable launched, all five cottages loaded, and all four source smoke suites passed. Steam Deck and Proton testing are pending.

## December 16, 2026 — Confirm before discarding a saved raid

With a saved checkpoint active, **Retry** and **New raid** ask before discarding it. **Cancel** returns to the current raid. Confirming **Retry** restarts the same cottage, while confirming **New raid** opens a different one.

![New raid waits for confirmation, with Cancel selected and the current raid visible behind the prompt](docs/changelog/godot-saved-raid-restart-confirmation.jpg)

The Windows package passed keyboard and simulated controller checks for cancel, confirm, and window close while the prompt was open. A locked checkpoint stayed intact and the raid could continue. All five cottages loaded and all four Godot smoke suites passed. Steam installation testing is pending.

## December 16, 2026 — Use the left stick in pause menus

Tilt the left stick up or down to select a Pause or Quit option, then press **A / Cross** to choose it. Return the stick to center between moves in the same direction. If the stick is held while opening a menu, the initial choice stays focused.

The Windows package passed simulated stick navigation and confirmed quit at 1280×800. All five cottages loaded and all four Godot smoke suites passed. Physical-controller and Steam Input testing are pending.

## December 16, 2026 — Show when a saved raid cannot load

If Thornlings finds a damaged or incompatible checkpoint, it pauses before the fresh raid begins. Choose **Resume** to play in your preferred cottage. The original checkpoint remains on disk.

![The startup notice explains that the saved raid could not be restored and a fresh raid is ready](docs/changelog/godot-checkpoint-startup-notice.jpg)

The Windows package passed missing, valid, corrupt, and unsupported-version checkpoint checks. Keyboard and simulated controller input could start the fresh raid, and both unusable files stayed byte for byte intact. The standalone game launched and all four Godot smoke suites passed. Steam installation testing is pending.

## December 15, 2026 — Recover when a checkpoint save fails

If **Save and quit** cannot write your checkpoint, the raid stays paused with **Retry save** selected. You can cancel and return to the raid or choose **Quit without saving**. Any earlier checkpoint remains available.

![After a locked file prevents saving, the quit confirmation focuses Retry save](docs/changelog/godot-checkpoint-save-recovery.jpg)

Verified with a locked checkpoint file in an isolated Windows profile. Quitting without saving preserved the previous file byte for byte, and retrying after release saved the updated raid. All four Godot smoke suites passed. Steam installation testing is pending.

## December 15, 2026 — Give the Windows preview a Thornlings icon

The Windows executable and game window now show the goggled scout. Windows file details list the product as **Thornlings**. The preview uses `0.0.0.0` until a release version is assigned.

![Goggled scout icon extracted from the running Windows game window](docs/changelog/godot-windows-scout-icon.png)

Verified the file icon, running window icon, and file details on Windows. The standalone game launched, all five packaged cottages loaded, and all four Godot smoke suites passed. Steam installation is pending.

## December 15, 2026 — Remember the Windows window size

Resize the window, then quit normally to keep that size for your next launch. You can also switch to fullscreen and return to the same window size. If the saved window is too large for the current display, Thornlings fits it to the available space.

![The raid reopened in its saved 1100×660 window](docs/changelog/godot-restored-window-size.jpg)

The standalone Windows EXE restored a 1100×660 client area. The package also passed a fullscreen round trip across launches, legacy and invalid preference checks, and a test with a window larger than the screen. All four Godot smoke suites passed. Steam Deck testing is pending.

## December 15, 2026 — Open and close the backpack from a controller

Press **Y / Triangle** to open the backpack. **B / Circle** cancels a pending move or closes the pack. The HUD shows the applicable shortcuts when a controller is in use.

![Y or Triangle opens the backpack without changing the selected action](docs/changelog/godot-controller-open-backpack.jpg)

![B or Circle cancels the spoon placement preview and returns to the open pack](docs/changelog/godot-controller-cancel-backpack-move.jpg)

The Windows package passed simulated controller and keyboard checks, and the standalone EXE launched. All five packaged cottages loaded and all four Godot smoke suites passed. Physical-controller and Steam Input tests are pending.

## December 15, 2026 — Pause when switching away from the game

Switch to another window or minimize Thornlings during a raid and the scout and human freeze in place. On return, select **Resume** to continue. A quit confirmation stays open if you were already looking at it.

![The Windows raid waits at Resume after the game window is restored](docs/changelog/godot-window-focus-paused.jpg)

The Windows package passed native minimize, restore, and window focus transfer checks. All four Godot smoke suites passed and the standalone EXE launched. Steam overlay and Steam Deck behavior are pending verification.

## December 15, 2026 — Pause when the active controller disconnects

If the controller you are using disconnects during a raid, the scout and human freeze in place. Reconnect and select **Resume**, or use the keyboard to continue. Disconnecting an unused controller leaves the raid running.

![The raid is paused after a controller disconnect, with Resume ready to select](docs/changelog/godot-controller-disconnected.jpg)

All four Godot smoke suites passed. The Windows executable launched from a separate folder, and the exported game passed simulated disconnect, reconnect, and keyboard resume checks. Physical-controller and Steam testing are pending.

## December 15, 2026 — Confirm before closing the Windows game

Use the window close button or **Alt+F4** to open the quit confirmation. **Cancel** returns to Pause. After unloading at the green exit, the confirmation offers **Save and quit**.

![A close request at the green exit offers Save and quit](docs/changelog/godot-window-close-save.jpg)

A native Windows close message left the standalone game waiting for a choice. In the exported game, the window-close path saved at the exit and restored the raid after relaunch. All four Godot smoke suites passed. Steam installation and Steam Deck testing are pending.

## December 15, 2026 — Check the game data before finalizing a Windows build

The Windows build command now opens the packaged game data and checks that the default scene is the playable cottage and every map loads with its patrol and loot art. A build takes its final folder name after these checks pass.

The verified package launched from a second directory. A deliberately incomplete package stayed in staging with a missing-map error. All four Godot smoke suites passed. Steam installation and Steam Deck testing are pending.

## December 15, 2026 — Save a raid at the green exit

Unload your backpack at the green exit, open **Pause**, and confirm **Save and quit**. Relaunching returns your scout to the exit with secured loot, dropped items, and spent tools preserved. The human begins a fresh patrol.

![Save and quit is ready after unloading one item at the exit](docs/changelog/godot-raid-save-confirmation.jpg)

![A relaunch restores the same cottage and scout with one item secured and the powder spent](docs/changelog/godot-raid-checkpoint-restored.jpg)

All four Godot smoke suites passed. A staged Windows pack check verified canceling, saving, restoring from another build folder, clearing the checkpoint after extraction, and ignoring invalid data. The standalone EXE launched cleanly. Physical-controller, Steam installation, and Steam Deck testing are pending.

## December 14, 2026 — Package the Windows preview with Godot notices

The Windows build command now puts the executable, game data, and Godot license notices in one folder. Launch **Thornlings.exe** from that folder to play the cottage raid.

The packaged executable launched cleanly. The data loaded all five cottages and their loot art, the notes include the engine and component licenses, and all four Godot smoke suites passed. Game asset attribution and Steam installation checks are pending.

## December 14, 2026 — Keep your scout and cottage between launches

Choose a scout appearance or start a **New raid** and the Windows preview remembers both choices. The next launch opens a fresh attempt in the saved cottage with the same scout. A new profile starts with the Goggled scout in cottage 682-100.

All four Godot smoke suites passed. The exported game restored both choices from a second install folder and fell back to defaults for unknown saved IDs. The rebuilt Windows executable launched cleanly. Steam installation and Steam Deck testing are pending.

## December 14, 2026 — Confirm the highlighted controller action

Use the D-pad to choose an action and **A / Cross** to confirm it. When no action is highlighted, **A / Cross** highlights the first choice. After unloading loot, this gives you a chance to see **End raid** before confirming it. You can still return for more loot.

![One item is secured and the controller has highlighted End raid while the raid stays active](docs/changelog/godot-controller-end-raid.jpg)

All four Godot smoke suites passed. A simulated controller completed a full loot pickup and extraction from cottage 682-100 using the exported game data. The rebuilt Windows executable launched cleanly. Physical-controller, Steam installation, and Steam Deck tests are pending.

## December 14, 2026 — Remember the desktop display mode

The Windows build remembers the last windowed or fullscreen choice from the pause menu. It restores the choice on the next launch, even if you move the build to another folder. New profiles start windowed.

All four Godot smoke suites passed. The exported data restored fullscreen across separate launches, saved the switch back to windowed, and opened windowed with an invalid preference. The rebuilt standalone executable launched cleanly. Steam installation and Steam Deck testing are pending.

## December 14, 2026 — Switch between windowed and fullscreen play

Pause the Windows build and choose **Enter fullscreen**. Choose **Return to windowed** to restore the window, then resume the same raid. The display choice applies to the current session.

![The keyboard and controller can focus Enter fullscreen in the pause menu](docs/changelog/godot-display-windowed.jpg)

![The pause menu stays open in fullscreen and offers Return to windowed](docs/changelog/godot-display-fullscreen.jpg)

All four Godot smoke suites passed. A test using the exported game data switched to fullscreen with simulated controller input, restored a 1280×800 window with the keyboard, and resumed the raid. The rebuilt Windows executable launched successfully. Physical-controller and Steam Deck testing are pending.

## December 14, 2026 — Pause or quit from a raid

Use **Pause**, **Escape**, or the controller's **Menu/Start** button to pause the cottage raid. **Resume** picks up where you left off. **Quit to desktop** asks for confirmation before closing the game.

![The pause menu over the frozen raid with Resume focused](docs/changelog/godot-windows-pause.jpg)

![The quit confirmation explains that the current raid will be lost and focuses Cancel](docs/changelog/godot-windows-quit.jpg)

All four Godot smoke suites passed. Keyboard, controller, and touch inputs were simulated. The rebuilt Windows executable launched successfully, and the menu screenshots and confirmed exit came from the exported game data. Physical-controller and Steam installation tests are pending.

## December 14, 2026 — Standalone Windows preview

The Windows build opens directly into the generated cottage raid. The executable and its game data run together from a standalone folder. Desktop launch and the packaged cottage layouts passed local checks. Testing through Steam is pending.

## December 14, 2026 — Find sugar on the kitchen worktop

Climb up to collect the sugar. The cottage seed puts it on the tabletop or in one of two spots on the counter, and Retry brings it back to the same place. Pick it up when you're on the worktop, then bring it down to the green exit. The other four items are still available from the floor.

![Sugar on the tabletop in cottage 42-100, with the Take sugar action visible](docs/changelog/godot-cottage-sugar-table.jpg)

![Sugar beside the counter towel in cottage 682-100](docs/changelog/godot-cottage-sugar-counter.jpg)

All four Godot smoke suites passed. The generated raid test collects the sugar in all five cottages, rejects a pickup from below, and carries sugar down to unload in 682-100. The screenshots show staged desktop play. Physical-device playtests are pending.

## December 14, 2026 — Climb above the kitchen floor

In a generated cottage, move toward the chair rungs to climb. Follow the tablecloth to the tabletop, cross the breadboard to the counter, and take the towel back down. Each climb works in both directions. The human can still see the Thornling up high, but his floor-level attacks cannot reach the raised route.

![The Thornling climbs the cloth from the chair seat to the tabletop](docs/changelog/godot-cottage-climb-cloth.jpg)

![The Thornling crosses the breadboard toward the counter](docs/changelog/godot-cottage-climb-breadboard.jpg)

All four Godot smoke suites passed. The generated raid test traverses the route in all five layouts, including mirrored kitchens, checks floor attack reach and raised loot drops, and retries during a climb. The screenshots show staged desktop play. Physical-device playtests are pending.

## December 14, 2026 — Unload loot and make another trip

Bring loot to the green exit and choose **Unload pack**. It empties and closes the backpack, adds the items to the **Secured** total, and keeps the raid running. Head back inside for more loot or choose **End raid** at the exit once the backpack is empty. The final message counts everything you unloaded during that raid.

![The green exit offers Unload pack while the backpack holds an apple and a spoon](docs/changelog/godot-cottage-exit-unload.jpg)

![Both items are secured and the scout can head back inside or choose End raid](docs/changelog/godot-cottage-exit-secured.jpg)

All four Godot smoke suites passed. The generated raid test unloads and extracts in all five cottages and verifies that two trips count toward the same total. The screenshots show a staged desktop raid. Physical-device playtests are pending.

## December 14, 2026 — Drag pickups straight into the backpack

Drag a loot button with your mouse or a finger to open the backpack and choose an exact slot. A click or tap still packs automatically, and the keyboard and controller pickup actions still work. Releasing over occupied cells drops the item with a clatter nearby humans can investigate. Return to the pickup button or release outside the grid to cancel quietly.

![The apple previews an open two-by-two space before the scout picks it up](docs/changelog/godot-cottage-pickup-preview.jpg)

![The cloth overlaps a packed apple and the HUD warns that releasing it will clatter](docs/changelog/godot-cottage-pickup-blocked.jpg)

All four Godot smoke suites passed. The generated raid test exercises exact mouse and touch placement, blocked drops, quiet cancellation, and moving out of reach during a drag. The screenshots show a staged desktop raid. Physical-device playtests are pending.

## December 14, 2026 — Drag packed loot with mouse or touch

Drag an item inside the open backpack to preview a new spot. Release over a valid rectangle to place it. A blocked slot or interrupted drag leaves it where it was. On touch, one finger can move the Thornling with the left joystick while another rearranges the pack.

![The cloth previews a new slot while the left joystick stays active](docs/changelog/godot-cottage-drag-touch.jpg)

![The cloth has moved and the spoon fills the cleared column](docs/changelog/godot-cottage-drag-fits.jpg)

All four Godot smoke suites passed. The screenshots are from staged desktop play with simulated touch. Dragging items from the pickup button and physical-device playtests are pending.

## December 13, 2026 — Rearrange loot in the backpack

Choose **Next item** and then **Move** for the highlighted loot. **Next slot** cycles through valid places for its shape, and **Place** confirms your choice. You can cancel quietly. The human keeps moving while you reorganize. Moving a folded cloth can open the full column a spoon needs.

![The cloth previews a new space on the bottom row with controller prompts on the right](docs/changelog/godot-cottage-repack-preview.jpg)

![The spoon fits in the newly cleared column after the cloth moves](docs/changelog/godot-cottage-repack-spoon.jpg)

All four Godot smoke suites passed. They verify overlap rejection, slot previews, quiet cancellation, ongoing movement, and the newly usable spoon slot. The screenshots show staged desktop pickups with simulated controller input. Drag placement and physical-device playtests are pending.

## December 13, 2026 — Dropping loot makes noise

Open **Backpack**, use **Next item** to highlight what you want to leave behind, and select its **Drop** action. It frees those slots and puts the item where the Thornling is standing. A nearby human can wake and investigate the clatter. You can pick the item up again if you have room.

![The spoon is highlighted in the backpack while the human rests across the doorway](docs/changelog/godot-cottage-drop-selection.jpg)

![The dropped spoon can be picked up again as the human investigates the clatter](docs/changelog/godot-cottage-drop-clatter.jpg)

All four Godot smoke suites passed. The new check verifies selection, drop, recollection, sound investigation through a doorway, and Retry. The screenshots show a staged desktop encounter. Manual placement and physical-device testing are pending.

## December 13, 2026 — Shaped loot fills a real backpack

The generated Godot raid uses the browser prototype's 4×3 backpack. Taking loot fills the first group of cells that fits. The apple fills a 2×2 square, the spoon needs a three-cell column, and folded cloth takes a two-cell row. Select **Backpack** to see the layout while the raid continues. An item stays on the floor if its shape cannot fit.

![An apple, spoon, and folded cloth fill nine cells on the desktop backpack](docs/changelog/godot-cottage-backpack-packed.jpg)

![The spoon remains available while the backpack has four empty cells but no clear column, shown with touch controls](docs/changelog/godot-cottage-backpack-fit.jpg)

All four Godot smoke suites passed. The tests check overlapping and duplicate placements, the missing-column case, movement with the panel open, and Retry. The screenshots show staged desktop pickups and simulated touch. Manual placement and physical-device playtests are pending.

## December 13, 2026 — See what you're stealing

Apples, spoons, buttons, cloth, and sugar have their own Sprite Rig art in the generated Godot raid. Their frames follow the proportions of their backpack footprints. Look toward an item and get close to see its named pickup action.

![The Thornling spots an apple and the right-side action reads Take apple](docs/changelog/godot-cottage-loot-apple.jpg)

![The tall, narrow spoon keeps its shape and gives a separate Take spoon action](docs/changelog/godot-cottage-loot-spoon.jpg)

![The short, wide folded cloth appears with Take cloth](docs/changelog/godot-cottage-loot-cloth.jpg)

All four Godot smoke suites passed. They verify the art and proportions across all five maps and check that a sprite appears in view, disappears on pickup, and returns on Retry. The captures use staged pickups from the desktop build. Physical-device readability testing is pending.

## December 13, 2026 — Drop the quilt in generated kitchens

Find the brass loop in the kitchen aisle. **Drop quilt** appears when the human passes beneath the quilt. Pull it to knock him out for six seconds and save your sleep powder for later. The quilt stays down after he wakes. Retry puts it back in the same place.

![The Thornling reaches the brass loop and Drop quilt appears as the human passes below](docs/changelog/godot-cottage-quilt-action.jpg)

![The patchwork quilt lies on the floor and the human is marked Knocked out](docs/changelog/godot-cottage-quilt-down.jpg)

All four Godot smoke suites passed. The generated raid check covers placement and reachability in all five layouts, the timed action in both kitchen orientations, and recovery and Retry. The screenshots show a staged desktop encounter. Timing balance and physical phone and controller playtests are pending.

## December 13, 2026 — Sleep powder in generated cottages

Every raid starts with one charge. Get close behind the human and face him to reveal **Use sleep powder**. It appears beside any other available actions. The human slumps for 4.5 seconds, giving you a short chance to grab loot or get away before he wakes. Retry restores the charge.

![Use sleep powder and Take loot appear as separate options when the Thornling approaches from behind](docs/changelog/godot-cottage-powder-action.jpg)

![A purple cloud appears as the human grows drowsy and the powder count drops to zero](docs/changelog/godot-cottage-powder-cloud.jpg)

![The human slumps after the cloud disperses and Take loot stays available](docs/changelog/godot-cottage-powder-slumped.jpg)

All four Godot smoke suites passed. The generated raid check covers where powder can be used, queued inputs that become invalid, charge consumption, the guard's recovery, and extraction in all five cottages. The screenshots show a staged desktop encounter. Balance and physical phone and controller playtests are pending.

## December 13, 2026 — Dodge the human's stomp in generated cottages

The human can stomp when he spots the Thornling just beyond grabbing distance. Step outside the warning ring before the foot lands. A stomp slows the Thornling for just under a second. The human can follow up with a grab, and getting caught ends the raid.

![The human winds up a stomp and the warning ring marks where it will land](docs/changelog/godot-cottage-stomp-warning.jpg)

![The Thornling is dazed after staying in the ring and can still move](docs/changelog/godot-cottage-stomp-dazed.jpg)

All four Godot smoke suites passed, including stepping out of the ring, slowing on impact, follow-up grab capture, and extraction in all five cottages. The screenshots come from a staged encounter in the running desktop raid. Physical phone and controller playtests are pending.

## December 13, 2026 — Household clutter can wake the human

- Every room in the five generated cottages has a marked spoon, stack of saucers, or tin lid. Go around the ring to pass quietly. Step inside and the object clatters once until you leave and step back in.
- The human pauses on patrol and rests in the kitchen. A clatter within earshot wakes him. He walks to the object, checks the area, and returns to patrol if he finds nobody. While he stands still, his footstep cues stop.

![The Thornling approaches a loose spoon while the human rests in cottage 682-100](docs/changelog/godot-cottage-clatter-resting.jpg)

![The spoon clatters as the Thornling steps inside the ring, and the human begins investigating](docs/changelog/godot-cottage-clatter-investigating.jpg)

All four Godot smoke suites passed. They cover both kitchen door orientations, trap placement and extraction on all five maps, quiet rest, and patrol recovery. These desktop captures use a staged encounter in the running raid. Physical phone and controller playtests are pending.

## December 12, 2026 — The human follows across rooms

- In the generated cottage raid, the human can follow the Thornling through doorways. He moves slower than the Thornling and starts anticipating visible movement during a sustained chase.
- Break line of sight to leave him searching the last spot he saw you. If he loses you, he returns to his patrol.
- Keyboard hints now fit on the right from the moment a raid starts. Footstep and pursuit captions stay readable when both appear.

![The human crosses the kitchen doorway with Spotted visible in cottage 682-100](docs/changelog/godot-cottage-pursuit-spotted.jpg)

![The human searches the last sighting across the doorway in cottage 42-100](docs/changelog/godot-cottage-pursuit-searching.jpg)

All four Godot smoke suites passed, including pursuit, search, and patrol recovery with the kitchen on either side. The desktop captures use staged encounters in the running Godot raid. Physical phone and controller playtests are pending.

## December 10, 2026 — HUD follows the active controls

- Keyboard and mouse show numbered action choices and keyboard hints on the right. Controller input shows the left-stick, D-pad, and confirm hints in the same area.
- Touch shows larger buttons along the right edge. The movement stick still appears under the left thumb, and a second finger can use the actions.
- You can switch between inputs during a raid. The first tap or click still uses the button visible at the start of that input.

![Keyboard and mouse show numbered actions and shortcuts on the right](docs/changelog/godot-hud-keyboard.jpg)

![Controller input shows a focused action and D-pad and confirm hints](docs/changelog/godot-hud-controller.jpg)

![Touch input shows bigger action buttons on the right and a floating joystick on the left](docs/changelog/godot-hud-touch.jpg)

All four Godot smoke suites passed. The screenshots came from the running kitchen raid using simulated inputs. Physical phone and controller testing is pending.

## December 10, 2026 — Playable generated cottage raid

The Godot cottage raid test lets you sneak through five generated houses, hide in a basket, take floor loot, and return to the green mat. The human patrols between rooms and telegraphs a grab up close. **New Raid** rolls another cottage, and **Retry** restores the current map code and its loot.

![The Thornling reaches kitchen loot in 682-100 while a footstep cue points toward the human](docs/changelog/godot-generated-raid-loot.jpg)

![The Thornling returns to the green mat and extracts one piece of loot in cottage 42-100](docs/changelog/godot-generated-raid-exit.jpg)

All three Godot smoke suites passed. Scripted desktop runs verified a pickup and extraction in each kitchen orientation. This test scene covers floor routes. Climbing, pursuit, equipment, and physical phone testing are pending in generated raids.

## December 10, 2026 — The human patrols the whole cottage

The Godot cottage preview now shows the human walking the red route, crossing doorways, and pausing in each room. The route changes with the floor plan and steers around the baskets and kitchen furniture.

![The human crosses into the right-side kitchen along the red patrol route](docs/changelog/godot-cottage-patrol-682.jpg)

![The human crosses the mirrored kitchen doorway in cottage 42-100](docs/changelog/godot-cottage-patrol-42.jpg)

Both Godot smoke suites passed. Tests verified a closed patrol through every room and guard-width clearance on all five layouts. The screenshots came from the running preview. Live stealth raids through these cottages are pending.

## December 10, 2026 — Kitchens fit generated cottages

Each cottage in the Godot preview now has a furnished kitchen. The chair, table, breadboard, counter, and climbing cloths fit the room and mirror when the doorway is on the opposite side. The red kitchen patrol marker sits in an open aisle.

![The chair, table, and counter in the right-side kitchen of cottage 682-100](docs/changelog/godot-fitted-kitchen-682.jpg)

![The same arrangement mirrored in the left-side kitchen of cottage 42-100](docs/changelog/godot-fitted-kitchen-42.jpg)

Both Godot smoke suites passed. All five cottage previews had open doorways and continuous support across the table-to-counter route. Playable raid integration is pending.

## December 10, 2026 — Generated cottage preview in Godot

The cottage preview loads five floor plans from Claude's generator. **Roll layout** picks a different cottage. The map-code selector brings back the same room sizes, doors, hiding baskets, loot markers, and patrol points.

![Cottage 682-100 with the kitchen to the right of the main room](docs/changelog/godot-cottage-preview-682.jpg)

![Cottage 42-100 with the kitchen on the opposite side and a deeper floor plan](docs/changelog/godot-cottage-preview-42.jpg)

Both Godot smoke suites passed. The preview checks covered five footprints, clear doorways, and collision after swapping layouts. The screenshots are from the running preview scene. Playable raids across these layouts are pending.

## December 9, 2026 — Sleep powder

- Each raid starts with one dose. Approach the human closely from behind and face him to reveal **Use sleep powder**. The action spends the dose and gives you 4.5 seconds to slip away.
- A lavender cloud appears and the human sinks to his hands and knees. The **Drowsy**, **Knocked out**, and **Waking up** cues follow the reaction.

![A lavender cloud appears as the human starts to slump](docs/changelog/godot-powder-cloud.jpg)

![The human is on his hands and knees after the powder dissipates](docs/changelog/godot-powder-slump.jpg)

Both Godot smoke suites passed. A scripted desktop run captured the [powder use and recovery](docs/changelog/godot-powder-knockout.gif). Phone controls and balance still need a physical playtest.

## December 9, 2026 — Quilt knockout animation

The quilt swings down and the human throws up his arms, stumbles, and topples. As **Waking up** appears, he braces himself and pushes back to his feet. The sequence uses the painted guard poses and runs within the six-second knockout window.

![The guard topples as the patchwork quilt drops to the floor](docs/changelog/godot-quilt-fall.jpg)

![The guard pushes himself up while the Waking up cue is visible](docs/changelog/godot-quilt-rise.jpg)

Both Godot smoke suites passed. A scripted desktop run from the normal raid entrance captured the [full animation](docs/changelog/godot-quilt-knockout.gif) and verified that patrol resumes at the end. Physical phone testing is pending.

## December 9, 2026 — The hanging quilt

- Approach the brass loop beside the kitchen table and face the quilt. **Drop quilt** appears when the human is visible and steps underneath it.
- The quilt works once per raid. It stops an attack in progress and leaves the human unconscious for six seconds. **Waking up** appears in the last second before the human can see and move again.

![The Drop quilt action appears while the human passes under the hanging quilt](docs/changelog/godot-quilt-ready.jpg)

![The quilt lies on the floor and the human is marked Knocked out](docs/changelog/godot-quilt-down.jpg)

Both Godot smoke suites passed. A scripted desktop playtest walked from the normal raid entrance and used the contextual button with the human active. Timing and controls on a physical phone are pending.

## December 9, 2026 — Furniture fades around the Thornling

- The fixed three-quarter camera shows more of the floor in the direction of travel. The goggled Thornling projects to about 37 pixels tall at 960×540 and has a small foot outline to help you see its position.
- Furniture and wall sections fade when they block the camera's view of the Thornling. They return to full opacity as the Thornling moves clear. Faded furniture still blocks sight and movement. **In cover** appears when shelter blocks the human's view, and **Hidden** marks a scout inside the mug or basket.
- A visible human shows **Investigating** after hearing a noise, **Spotted** while pursuing a scout in sight, or **Searching** while following up on a lost sighting. The grayscale view and directional footstep cue still work.

![The Thornling and its foot outline are visible through the faded tabletop, with the In cover label beneath them](docs/changelog/godot-camera-cover.jpg)

![The human reaches toward the Thornling, with the Spotted cue and grab warning visible](docs/changelog/godot-camera-spotted.jpg)

Both Godot smoke suites passed. A rendered desktop raid verified the fade, the [loose spoon investigation](docs/changelog/godot-camera-investigating.jpg), and a successful grab dodge. Physical phone testing is pending.

## December 9, 2026 — 2b sprites and the guard chase

- The kitchen uses the 2b animation preview sprites. The appearance button cycles through the six Thornlings. The goggled scout and guard use their directional walk animation, and the guard uses the original grab and stomp poses.
- The human patrols and pursues at a slower pace than the scout. During a sustained chase he starts leading toward the scout's observed movement. Breaking line of sight sends him to the last spot he saw.
- A gold ring marks the grab or stomp target before the attack lands. A grab ends the raid if the scout stays inside its reach. A stomp briefly dazes and slows the scout. Getting caught is the raid's only failure condition.

![The guard kneels and reaches toward a Thornling inside a marked grab area](docs/changelog/godot-guard-grab.jpg)

![The guard's boot lands beside a dazed Thornling inside the stomp radius](docs/changelog/godot-guard-stomp.jpg)

Both Godot raid suites passed. Tests covered all six appearances, missed and successful grabs, stomp timing, evasion, and chase prediction through loss of sight. The screenshots were rendered from the running raid.

## December 9, 2026 — Grayscale sight and floating touch control

- The scout's view stays in color. Unseen parts of the kitchen fade through grayscale, with walls, furniture, and fixed props still visible. The guard and loot stay hidden whenever the scout can't see them.
- The camera is closer again. The scout now projects to about 49 pixels tall at 960×540, or 9.1% of the frame height.
- On touch, press the left half of the screen to place the joystick at your thumb. Drag to move and release to hide it. A second finger can still use action buttons.

![Closer Godot view with the scout in color and the surrounding kitchen in grayscale](docs/changelog/godot-grayscale-vision.jpg)

![The joystick appears at a left-side touch and the knob follows a drag](docs/changelog/godot-floating-joystick.jpg)

The Godot renderer verified color inside the scout's view and readable grayscale outside. Both raid suites passed, including line of sight, action visibility, and simulated two-finger input. Phone testing is pending.

## December 9, 2026 — Closer stealth camera and sound traps

- The camera follows the Thornling more closely. The scout is now about 30 pixels tall at 960×540, up from about 12, at the same size relative to the kitchen and the human.
- The green cone shows where the scout is looking. Walls and furniture clip the cone, and the guard appears when the scout has a clear view in that direction.
- Moving guards make positional footsteps. Near or beyond the edge of the view, a **Footsteps** arrow points toward the sound. The cue clears when the guard stops.
- The guard pauses during patrol and rests by the hearth until a nearby sound wakes him. Six circled spoons, saucer stacks, and tin lids can clatter on the floor and worktops. Move around the marked space to stay quiet.

![Close Godot view of the Thornling facing a circled spoon inside its green sight cone](docs/changelog/godot-close-vision.jpg)

*The closer camera frames the Thornling, its sight cone, and a loose spoon across the kitchen floor.*

![A Footsteps arrow points toward the guard after the scout bumps a stack of saucers](docs/changelog/godot-edge-footsteps.jpg)

*The saucers clatter and the footsteps arrow points toward the moving guard outside the frame.*

Both Godot raid smoke suites passed. Desktop rendering verified the two views, and a Windows audio check detected the footsteps while the guard moved and confirmed silence at rest. Phone testing is pending.

## December 9, 2026 — Playable Godot kitchen raid

The cup-sized scout can slip under the table or climb the chair, tablecloth, and counter towel. A breadboard bridges the table and counter. The guard patrols while the scout climbs and checks sightlines at the scout's actual height. Each seed places floor loot, an elevated prize, and a secret in one of two nooks.

![Godot scout on the kitchen table beside the climbable cloth, under a patrolling guard](docs/changelog/godot-kitchen-raid.jpg)

Nearby actions appear as separate buttons. Near the basket, you can pick up a crumb or hide when the guard looks away. Use WASD, the arrow keys, or the controller left stick to move. Click or tap a button, press its number, or use the D-pad and **A** or **Cross** to choose it. **E** uses the first available action.

![The Hide in basket and Take crumb buttons are visible at the same time in Godot](docs/changelog/godot-kitchen-actions.jpg)

Godot smoke tests completed ground and raised routes with the guard active and verified mouse, keyboard, simulated controller, and simulated two-finger input. Open the [Godot project](godot/project.godot) and press **F5**. Physical phone and controller testing are pending.

## December 9, 2026 — First cottage in Godot

Godot opens a five-room cottage from browser seed `682-100` with an isometric camera. Walls and baskets have collision. Colored markers show where the loot, guard patrol points, and exit will be.

![Screenshot of the first Godot cottage showing five rooms connected by doorways](docs/changelog/godot-cottage-682-100.jpg)

*Screenshot from Godot. Gold marks loot, red marks patrol points, and green marks the exit. The two large ochre boxes are baskets.*

The main scene rendered on desktop. Headless checks passed for all 15 wall and basket colliders and all four doorways. Player movement and raid interactions are still to come. [Godot project and test changes](https://github.com/Fradinine/Thornlings/pull/8)

## December 9, 2026 — Action choices and desktop controls

- Nearby actions now get their own buttons. Picking up an item no longer shares a single prompt with hiding, unloading, or using powder. Multiple reachable items can each be selected.
- Use **WASD** or the **arrow keys** to move, **E** for the first interaction, or the displayed number to pick a specific action. Mouse and touch can drag loot into the backpack.
- On a standard controller, use the **left stick** to move, **D-pad up and down** to highlight a choice, and **A** or **Cross** to select it. The controller also works in camp and at the exit. Keyboard and controller selections automatically fit loot into the backpack when space is available.
- Every knockout from behind spends one charge of sleep powder. A hanging quilt offers a separate, one-use knockout when the guard walks underneath. That option preserves powder and depends on timing the patrol.

![The Spoon button is highlighted while the Apple and Knock out buttons also appear](docs/changelog/contextual-actions.jpg)

*Browser playtest with a simulated controller. The D-pad can highlight the spoon while the apple and powder knockout remain visible.*

Chrome passed mouse, keyboard, standard controller emulation, and touch checks in landscape and rotated portrait. Tests also checked a reachable quilt approach in 1,000 cottage seeds. Physical controller and phone playtests are pending. [Play the browser prototype](https://fradinine.github.io/Thornlings/)

## December 8–9, 2026 — Browser prototype v0.6.2

- Loot art stretches across its backpack footprint during dragging and after placement. The apple takes a 2×2 space, the spoon takes 1×3, and the cloth takes 2×1.
- One **Interact** button handles nearby actions. It offers **Knock Out** when the scout is close behind a guard with a clear approach. An alerted guard also requires powder.
- Each raid draws a connected cottage from the tabletop map generator. Two hiding baskets let the scout break contact when the guard can't see or reach them. The guard passes through doorways on patrol.
- Sprite Rig Studio now bakes art for characters, loot, scenery, effects, and menus. The browser build uses the baked character sprites, loot art, timber walls, wagon, and camp interface.

![Browser playtest screenshot showing an apple being dragged over four highlighted backpack cells](docs/changelog/browser-shaped-loot.jpg)

*Browser playtest. Four green cells show where the apple will fit before release.*

Chrome touch emulation verified the backpack placement and contextual knockout. Automated checks covered 1,000 cottage layouts and 80 guard patrols. Physical phone testing is pending. [Play the browser prototype](https://fradinine.github.io/Thornlings/)
