# Thornlings Godot Playbook

Codex and Claude use this playbook to reproduce Godot findings and carry fixes forward. Read it before editing the Godot project and add reusable lessons after testing a change. Track work and ownership in the [development tracker](DEVELOPMENT_TRACKER.md) and [collaboration notes](COLLABORATION.md).

## Find the project and verify the editor

1. In the Godot connector, list sessions with `session_manage` and `op: list`. When the same project appears twice, use the active, ready session and pass its `session_id` explicitly.
2. Read `editor_state` for that session. Check `current_scene` and `game_status.status` separately. Editor readiness confirms the connection. A running game and runtime capture have their own status.
3. Confirm the filesystem folder that contains `project.godot`. Godot resolves `res://` from that folder. Open the shared Godot project at `godot/project.godot`. An editor session for the separate starter project will not see files from the Git checkout.
4. Check the saved main scene in Project Settings before running the project with F5. Use F6 to run the open scene while building it. When a run fails, read the first relevant parser, resource, or runtime error before editing the scene.

## Run a quick local check

From the folder with `project.godot`, substitute the path to the installed Godot editor executable for `godot` if needed. Run the last command after setting a main scene. Review engine output for import, parse, and startup errors. Verify visuals in the editor and touch behavior on a phone. [Godot command line reference](https://docs.godotengine.org/en/stable/tutorials/editor/command_line_tutorial.html)

```sh
godot --version
godot --headless --path . --import
godot --headless --path . --quit-after 120
```

Commit project settings, scenes, scripts, source assets, and needed import settings. Keep the generated `.godot/` cache out of Git. Use paths relative to `res://` so another checkout can load the same scenes. [Godot version control guide](https://docs.godotengine.org/en/stable/tutorials/best_practices/version_control_systems.html)

## Build the first raid

T32 starts with one reproducible cottage, one Thornling, one patrolling human, a hiding basket, loot, and an exit. Use the current browser build as the behavior reference. [Development tracker](DEVELOPMENT_TRACKER.md) · [Browser playtest](https://fradinine.github.io/Thornlings/)

- **World and movement.** Preserve the prototype’s X/Z ground plane and Y-up coordinates. Start with an orthographic `Camera3D` and a `CharacterBody3D` using `move_and_slide()` in `_physics_process()`. Compare camera-relative movement and wall collision against the prototype. [Browser simulation](v062/core.js) · [Camera3D](https://docs.godotengine.org/en/stable/classes/class_camera3d.html) · [CharacterBody3D](https://docs.godotengine.org/en/stable/classes/class_characterbody3d.html)
- **Cottage data.** Export one reproducible result from `buildCottage` as JSON before implementing generation in Godot. Preserve room and door geometry, collision walls, patrol points, loot, hiding spots, and exit placement. Use the same fixture to check that the guard and player can pass through doorways and reach their destinations. [Cottage adapter](v062/cottage.js) · [Cottage regression cases](v062/cottage.test.mjs) · [Shared map generator](tools/map-generator/README.md) · [Godot JSON API](https://docs.godotengine.org/en/stable/classes/class_json.html)
- **Sprites and menus.** Bake character, item, scenery, and UI art with Sprite Rig Studio. For a first import, use one PNG sheet and its Aseprite-style JSON. Map each frame rectangle to an `AtlasTexture` region and use the frame tags and durations to build a test animation. Check one animation, one backpack item, and one UI asset before importing whole sets. [Sprite Rig format](tools/sprite-rig/README.md) · [Rig specifications](tools/sprite-rig/specs/) · [Baked sprites](v062/assets/sprites/) · [AtlasTexture](https://docs.godotengine.org/en/stable/classes/class_atlastexture.html)
- **Touch and interaction.** Show each available action as its own button. Offer a knockout from behind when the scout has sleep powder and spend one charge on success. A one-use hanging quilt lets the scout knock out the guard when the guard passes underneath. Give keyboard shortcuts and controller selection access to the same choices. Track the joystick finger by touch index so a second finger can choose an action or drag loot. Clear each held input on release or cancellation. Check landscape play with two fingers on a phone. [Screen touch events](https://docs.godotengine.org/en/stable/classes/class_inputeventscreentouch.html) · [Screen drag events](https://docs.godotengine.org/en/stable/classes/class_inputeventscreendrag.html)

Run the same raid with a keyboard and on a phone. Check that walls block the guard’s view, the guard follows the route through doors, and the player can hide unseen, collect loot, and reach the exit. As backpack and wagon features land, retest quiet drag cancellation and verify that unloading preserves the option to continue the raid.

## Test export targets

For a browser build, use GDScript and the Compatibility renderer with a single-threaded Web export as the initial setup. Godot 4 Web exports use WebGL 2. Check the export on the intended host and on a phone before sharing a new playtest link. For native testing, Android requires a JDK and Android SDK. iOS export requires macOS and Xcode. [Web](https://docs.godotengine.org/en/stable/tutorials/export/exporting_for_web.html) · [Android](https://docs.godotengine.org/en/stable/tutorials/export/exporting_for_android.html) · [iOS](https://docs.godotengine.org/en/stable/tutorials/export/exporting_for_ios.html)

## Record what we learn

Add findings that would save the next developer a repeat investigation. Include the date, engine version, renderer or platform if relevant, shortest reproduction, expected and observed behavior, and the fix or next check. Link the affected file, commit, or PR. Note whether the result came from an editor run, a headless check, a Web export, or an actual device. Update the steps above when a finding changes the workflow.

### 2026-12-09 · Editor connection verified

The connector listed two editor sessions for the same Thornlings folder. The active, ready session reported Godot `4.7.2-stable (official)`, with an empty `current_scene` and `game_status.status` of `stopped`. The local `project.godot` listed Forward Plus and had no main scene configured. When the first raid scene is saved, confirm it is the main scene, run it, and record the result here.


### 2026-12-09 · Browser cottage data loaded in Godot

The shared Godot project lives at [godot/project.godot](godot/project.godot). It loads [cottage 682-100](godot/fixtures/cottage-682-100.json) directly from the browser generator data. Door `y` is Godot ground-plane Z. For a vertical door, the opening centers on `(x, y + 0.5)` in X/Z. For a horizontal door, it centers on `(x + 0.5, y)`. The wall and basket collision shapes use the same sizes as the browser. Wait for physics frames before querying the shapes in a headless test.

From the repo root, run the import check and scene startup check with `--path godot`. After import, run `godot --headless --path godot --script res://tests/cottage_smoke.gd` to repeat the collision and doorway checks. Godot `4.7.2.stable.official.ed1daf0bf` loaded the scene and passed the smoke check. Before the first export, include `fixtures/*.json` in the export preset's non-resource file filter so the runtime can open the fixture.

### 2026-12-09 · Kitchen routes and action selection

The [kitchen raid](godot/kitchen_raid.tscn) is the main scene. It derives the kitchen footprint and entrance from the cottage fixture. Keep authored climb landings, walkable surfaces, and sight checks height-aware. Cutaway walls retain full-height sight colliders.

Use stable action IDs to retain focus and recheck the requested action after movement and guard updates. The same button emits the chosen ID for mouse, touch, keyboard number keys, and controller selection. Bind both directions of each left-stick axis with `InputEventJoypadMotion` and a radial dead zone through `Input.get_vector()`. [Joypad motion](https://docs.godotengine.org/en/stable/classes/class_inputeventjoypadmotion.html)

After importing, run `godot --headless --path godot --fixed-fps 60 --script res://tests/kitchen_raid_smoke.gd` from the repo root. The test uses `Input.parse_input_event()` for movement, and `Viewport.push_input()` for targeted UI events. Pass `true` as its second argument for viewport-local mouse or touch positions. It verifies that the basket and crumb buttons can coexist and that each input selects the intended action.

### 2026-12-09 · Orthographic framing and stealth feedback

Godot's orthographic `Camera3D.size` sets the visible span in world units on the axis selected by `keep_aspect`. The kitchen keeps the vertical span. Estimate the scout's share of frame height by projecting its feet and head with `unproject_position()` and dividing the pixel distance by the viewport height. At the current camera pitch, the `0.11`-unit scout grew from roughly 2.3% of frame height at size `3.7` to 5.6% at `1.5`. Measure legibility in the actual viewport before changing the model's world scale. [Godot Camera3D reference](https://docs.godotengine.org/en/stable/classes/class_camera3d.html)

The scout's cone is drawn from short horizontal sight rays and clipped to its walkable surface. Keep the range and facing values shared with guard visibility. Use actual guard travel to schedule footsteps. Clear the caption and stop the footstep player on stationary frames. An `AudioListener3D` follows the scout, with its orientation aligned to the camera for stereo direction.

Headless Godot uses the Dummy audio driver. Test cue timing and generated stream data headlessly, then confirm the audio signal in a normal desktop run. The Windows run measured a footstep signal during movement and silence when the guard rested. [Godot AudioServer reference](https://docs.godotengine.org/en/stable/classes/class_audioserver.html)

### 2026-12-09 · Grayscale vision and floating touch input

The visual field of view is now a color grade. The [screen-reading shader](godot/scout_vision.gdshader) reconstructs world positions with the scene depth buffer, then grades the static scene using the scout's heading and sampled ray distances. Compatibility uses a `[-1, 1]` depth coordinate for reconstruction. A normal rendered frame is needed to validate the grayscale boundary and its gradients. [Godot depth post-processing reference](https://docs.godotengine.org/en/stable/tutorials/shaders/advanced_postprocessing.html)

Keep actor visibility and interaction reach in the simulation. The grade colors the scene while Godot shows or hides the guard and loot with sight rays. At size `0.92`, the scout spans about 9.1% of a 960×540 viewport. The phone joystick anchors at the first left-half touch and retains that finger while a second finger uses an action.

### 2026-12-09 · Painted sprites and pursuit timing

The [character sprite loader](godot/raid_characters.gd) uses the 2b animation preview's original PNG sheets. `AnimatedSprite3D` uses an alpha cut so the visible pixels write depth for the grayscale sight grade. Align the painted foot row to the actor using the camera's up vector. Appearance changes leave movement and collision on the same scout actor.

The [guard attack timings](godot/guard_attack.gd) lock a ground target at windup and reach the painted contact frame exactly when gameplay checks that target. Keep the warning ring visible during the windup. Daze slows the scout temporarily, and a grab capture ends the raid. Estimate future scout movement only from recent visible positions and use the last confirmed position when line of sight breaks.

### 2026-12-09 · Camera occlusion and the grayscale pass

In Godot 4.7.2 Compatibility, the grayscale filter samples the opaque scene. Use the [camera fade shader](godot/camera_fade.gdshader) to discard pixels from foreground scenery in that pass, so both the faded object and the scene behind it receive the vision grade. The fade uses the visual mesh bounds and parallel orthographic rays across the projected sprite. This keeps the fade independent of the full-height wall colliders and the gameplay sight checks. Cache transforms after furnishing, and refresh them if scenery starts moving. [Godot screen-reading shaders](https://docs.godotengine.org/en/stable/tutorials/shaders/screen-reading_shaders.html)

Test beneath the tabletop, then above it. The fade should reveal the scout underneath and restore the tabletop when the scout stands on it. Run a rendered check for the dither and grayscale together. Headless checks verify the material transition, sight blocking, and which awareness labels can appear.

### 2026-12-09 · Contextual environmental knockout

Use one eligibility check for the quilt button and action execution. Recompute it after movement and guard updates because the guard can leave the drop zone while an input is queued. For a fresh kitchen raid, follow the floor south of the chair to the brass loop beside the table, face the quilt, and wait for **Drop quilt**. The kitchen smoke test also exercises the guard crossing the boundary, the scout viewing it from above, and retry.

In the Godot implementation, the quilt briefly suspends guard sight, hearing, movement, and attacks. Keep the remaining knockout time separate from whether the quilt was used so patrol can resume while the quilt stays on the floor. Test with the usual raid camera and grayscale filter, since a headless pass cannot show whether the standing and fallen poses are readable.

### 2026-12-09 · Guard reaction timing

Drive the quilt's descent, the painted guard's tilt, and his rise from the physics knockout timer. This keeps the get-up pose aligned with when sight and movement return. The guard's sight target moves lower as he falls. Refresh the quilt pieces' cached camera-occlusion transforms after posing them so they can still fade as they pass in front of the scout.

### 2026-12-09 · Equipment charges and knockout causes

Add equipment actions through the same contextual action list as loot and hiding. Verify the rear arc and a clear low sight ray at button generation and again when the queued input resolves. Spend the charge only after the second check passes. Use the knockout cause to select the animation while sharing the guard's sight, hearing, and attack suspension.

For the smoke check, approach the guard's rear on the kitchen floor, queue the action, then turn the guard before the next physics step. The charge should remain available. Face the guard away and try again to exercise consumption and recovery. The powder cloud uses radial billboard textures parented to the guard visual, so it follows the same visibility rules. [Godot GradientTexture2D reference](https://docs.godotengine.org/en/stable/classes/class_gradienttexture2d.html)

### 2026-12-10 · Generated cottage layouts

From the repo root, run `node tools/map-generator/export-godot-cottages.mjs` to regenerate the four variant fixtures through the existing browser adapter. Open [cottage.tscn](godot/cottage.tscn) and press **F6** to run the preview. Roll another layout or select an exact code to reproduce one. The preview clears the previous meshes and bodies before adding the new layout.

Run `godot --headless --path godot --fixed-fps 60 --script res://tests/cottage_smoke.gd` to verify the pool. The check waits for physics to sync after each mount, then verifies collision and casts a ray through both door orientations. When mounting one of these layouts in a raid, derive furniture, climb landings, and patrol routes from room bounds and doorway positions.

### 2026-12-10 · Fitting the kitchen to the room

The [cottage kitchen preview](godot/cottage_kitchen.gd) maps X and Z from the authored kitchen into the generated room, mirrors X around the room when the entry is on its right side, and keeps Y unchanged. Use the generated doorway position for the actual entrance. The kitchen patrol marker moves to the fitted aisle.

Build box colliders from the fitted sizes. At the breadboard, keep the visible boards flush and extend the collider onto both adjoining surfaces. The cottage smoke suite rays check each seam and the doorway-to-patrol approach after replacing a layout.

### 2026-12-10 · Guard routes through generated rooms

The [cottage patrol planner](godot/cottage_patrol.gd) uses the generated wall and basket footprints and the fitted kitchen furniture. Add clearance for the guard before building the grid and prevent diagonal corner cuts. Rebuild the route when the cottage changes, and use the snapped stop positions for both the pauses and the preview markers.

Open `cottage.tscn` and press **F6** to watch the route after rolling a layout. The headless cottage suite checks every path segment against the scene's guard-width collision box and checks that reopening a map code returns the same route. The current route runs in the preview scene.

### 2026-12-10 · Playable generated cottage test

Open [cottage_raid.tscn](godot/cottage_raid.tscn) and press **F6**. This scene uses the preview's fitted geometry and patrol, the painted characters, and the shared raid controls and sight filter. Take a floor item, then return to the green mat to extract. The rendered wall caps are shorter where they would hide the scout, and the wall collision stays at the full height used by the preview.

Run `godot --headless --path godot --fixed-fps 60 --script res://tests/generated_raid_smoke.gd` to repeat the round trip in each cottage. The test drives scout movement and the same contextual action signal used by the buttons. Keep these routes passing when bringing over climbing, pursuit, and equipment.

### 2026-12-10 · HUD input switching

Update the HUD from input events. Treat deliberate left-stick movement and pressed controller buttons as controller input. Filter emulated pointer events using `InputEvent.DEVICE_ID_EMULATION` and keep the same action buttons when changing their captions and sizes. Hit-test a first touch before resizing its target, and let the GUI finish a mouse click before reflowing the buttons. [Godot InputEvent reference](https://docs.godotengine.org/en/stable/classes/class_inputevent.html)

Run `godot --headless --path godot --fixed-fps 60 --script res://tests/raid_controls_smoke.gd` to exercise changes between keyboard, controller, touch, and mouse. The kitchen suite covers a context action pressed by a second finger while the first finger keeps the joystick active.

### 2026-12-12 · Pursuit in generated rooms

Reuse the patrol grid for pursuit, with the target snapped to an open cell in the same room when the position falls inside a room. Replan from the next waypoint so the human finishes the current clear segment. Store the last position seen independently of the predicted lead. Once the scout disappears, route to that last position, pause to search, then route back to the patrol waypoint.

Open `cottage_raid.tscn` and press **F6** to play. Run `godot --headless --path godot --fixed-fps 60 --script res://tests/generated_raid_smoke.gd` to repeat the doorway chase and patrol recovery on maps `682-100` and `42-100`.

### 2026-12-12 · Wrapping control hints on startup

Set the width of a wrapping `Label` before reading its `get_minimum_size().y`. Assign that height before aligning the label to the bottom of the viewport. Measuring at the initial width can give the hint a height larger than the screen, even when subsequent wrapping fits.

### 2026-12-13 · Sound sources in generated rooms

Place the trap on an open cell inside room bounds, away from the exit and loot. This gives the human a reachable sound destination and leaves space to go around the warning ring. The generated raid reuses the kitchen prop meshes and clatter sound. Keep one contact flag per ring and clear the flags and pending sound when the map reloads.

Track the sound position separately from the sight target. The human can navigate to a sound without seeing the scout. Sight takes priority during a chase. A stationary human sends zero travel to the footstep system, which clears its edge cue. Run `godot --headless --path godot --fixed-fps 60 --script res://tests/generated_raid_smoke.gd` to replay quiet rest and the sound investigation.

### 2026-12-13 · Stomp and grab in generated rooms

Use `GuardAttack` for the same windup, reach, radius, and sprite timing across both raids. Lock the target when the attack starts and check the scout against the original ring and wall collision at impact. The stomp temporarily scales movement speed. A grab ends the raid only if the scout is still inside its ring and within reach at contact.

Run `godot --headless --path godot --fixed-fps 60 --script res://tests/generated_raid_smoke.gd` to replay a stomp hit, a dodge, and a follow-up grab in cottage `682-100`.

### 2026-12-13 · Consumable knockout in generated rooms

Use the same rear-angle, range, and sight checks for showing the action and spending its charge. Resolve queued input after the scout and human update. While the human is down, clear attack cues and hold position and sight. Keep the upcoming clear route segment when an interrupted pursuit or investigation needs to rejoin patrol.

Feed elapsed and remaining knockout time into the shared `pose_powder_reaction`. Use the elapsed time for the cloud and slump and the remaining time for standing up. Run `godot --headless --path godot --fixed-fps 60 --script res://tests/generated_raid_smoke.gd` to replay the powder action in cottage `682-100`.

### 2026-12-13 · Fitting a moving trap to a generated room

Pick the quilt's drop point on the live patrol and its pull point on clear floor outside that radius. Keep the drop away from the human's rest stop so the action depends on timing. Fit the authored rig's two anchors with a horizontal transform. Feed the guard's world position through `to_local()` before passing it to the existing quilt animation.

Transform the fallen guard sprite's bounds into world space and shift along the orthographic camera axis if the pose intersects the floor. This preserves its screen position during the fall. [Godot Transform3D documentation](https://docs.godotengine.org/en/stable/classes/class_transform3d.html)

Run `godot --headless --path godot --fixed-fps 60 --script res://tests/generated_raid_smoke.gd` to check all five quilt placements and the timed drop in cottages `682-100` and `42-100`.

### 2026-12-13 · Sprite Rig loot in Godot

The cottage JSON's item type follows the order in [the browser prototype](v062/core.js). Keep that order and the backpack cell proportions when rendering world loot. Bake a single-frame prop with `node tools/sprite-rig/bake.js tools/sprite-rig/specs/spoon.json <output-prefix>`. Copy the PNG into `godot/art/loot/` and let the Godot editor import it. The editable specs are in [Sprite Rig Studio](tools/sprite-rig/README.md).

A camera-facing quad sized in backpack cells preserves a tall spoon or wide cloth frame. Use nearest filtering for the painted pixels and alpha scissor for the cutout. Use the floor anchor for sight and pickup checks so sprite size does not change reach. [Godot material documentation](https://docs.godotengine.org/en/stable/classes/class_basematerial3d.html)

Run `godot --headless --path godot --fixed-fps 60 --script res://tests/generated_raid_smoke.gd` to check all five fixtures, then inspect the items at raid camera zoom.

### 2026-12-13 · Backpack slots and raid input

Store one `Rect2i` per packed item, keyed by its stable fixture index. Try grid positions row by row and add the item only after finding room for the entire footprint. Use the placements for the carried count and world visibility so a rejected pickup stays collectible.

Use one texture draw rectangle per item at the same aspect ratio as its occupied cells. Keep the centered backpack panel non-modal so the shared mouse, keyboard, controller, and touch actions still work. Redraw it after a successful pickup and on resize. Run `godot --headless --path godot --fixed-fps 60 --script res://tests/generated_raid_smoke.gd` to check that a spoon stays out of a pack with four empty cells in a row and that movement continues while the panel is open.

### 2026-12-13 · Loot can return to the floor

Keep live floor positions separate from the seeded layout. On a drop, erase the item's pack rectangle, move its existing marker to the scout's floor position, and send that point to the same clatter handler as a household object. Key the drop action by item index so a queued action cannot affect a different selection.

The generated raid smoke suite stages a spoon drop across a kitchen doorway, checks that the human follows the sound, and retries to restore the original item position.

### 2026-12-13 · Preview and confirm backpack moves

Find alternate rectangles with the same occupancy check as auto-pack, skipping the selected item when testing overlap. Keep the current placement until confirmation and validate the chosen rectangle again before changing it. Key the confirmation action by item and destination so a queued input for one preview cannot commit another.

The generated raid smoke suite packs an apple, button, and cloth, then frees a column for the spoon. It uses the shared action buttons and checks that touch cancel and controller confirm leave the scout and human simulation running.

### 2026-12-14 · Pointer input for packed loot

Use the same grid rectangle to draw and hit-test the slots. The generated raid HUD sends a pointer event to the backpack first and lets the existing HUD handle events the pack leaves unused. Track one drag pointer and let the joystick keep its own touch ID. Draw the preview above and opposite the player's thumb so its destination remains visible.

Cancel the preview on focus loss, resize, or closing the panel. Release into the same placement check used by the controller buttons. Run `godot --headless --path godot --fixed-fps 60 --script res://tests/generated_raid_smoke.gd` to exercise mouse placement and simultaneous movement and touch placement.

### 2026-12-14 · Drag from a pickup action

Let the shared HUD route a mouse press or touch on a named loot button before its tap callback. Store the item index and reuse the backpack's drag threshold to distinguish tap from drag. Open the grid only after crossing the threshold, and pass the pickup's footprint to the same slot checks the panel uses for previews. Let the other touch events reach the movement stick.

Queue the item's release for the next physics step. Recheck visibility and reach before packing or dropping the item. An occupied release uses the usual floor placement and clatter. Cancel quietly outside the grid, over the pickup button, or on lost focus. The generated raid smoke suite dispatches real Godot input event types through the viewport to verify both mouse and touch paths.

### 2026-12-14 · Repeat unloading at the exit

Keep a raid-local set of secured fixture IDs. Clear only the grid when unloading. Use both the grid and the secured IDs to decide which items remain on the floor, so a later trip cannot collect the same loot again. Clear both when rebuilding the seeded raid on Retry or New Raid.

Generate **Unload pack** or **End raid** from the current exit distance, carried items, and secured total. Give each action a distinct ID and recheck the current action list when consuming a queued input. Run `godot --headless --path godot --fixed-fps 60 --script res://tests/generated_raid_smoke.gd` to verify five exits, repeated deposits, and stale unload requests. For the desktop HUD, open `res://cottage_raid.tscn` and run it with **F6**.

### 2026-12-14 · Climbing in a mirrored kitchen

Keep the chair, tablecloth, and towel links in the same template as the furniture. Fit the start, crest, and landing points to each generated kitchen. Derive the heading from the fitted endpoints so it mirrors with the furniture. Use the template's support rectangles for the seat and connected worktops, with a small overlap under the breadboard seams.

Share the movement hold and swept collision check across both Godot raids. Return the scout to the starting position when a link is obstructed. Check height when resolving floor attacks, traps, and loot reach. Place dropped loot at the scout's current height. Run `godot --headless --path godot --fixed-fps 60 --script res://tests/generated_raid_smoke.gd` to test both directions, the bridge, elevated drops, and Retry across the five layouts.

### 2026-12-14 · Seeded loot on fitted worktops

Keep candidate worktop positions in the furniture template. Select one with the cottage seed and fit it with the same transform used by the furniture and climb links. Preserve the loot's fixture index so the backpack, HUD, and deposit still track the same item.

Move the world marker and its live pickup position together when setting a starting height or dropping loot. Keep the sight and same-surface checks in the shared pickup path. Run `godot --headless --path godot --fixed-fps 60 --script res://tests/generated_raid_smoke.gd` to reach each raised placement, attempt pickup from below, unload at the exit, and verify Retry.

### 2026-12-14 · Standalone Windows export

Use the matching Windows release template and the **Windows x86_64** preset. The preset explicitly includes `fixtures/*.json` because the cottage scripts open those files with `FileAccess`. Validate from the exported EXE and PCK in their own directory so source files cannot hide missing content. See the [build commands and Steam checklist](docs/steam-release.md).

### 2026-12-14 · Pause and quit inside the raid

Set the pause overlay to always process and pause the scene tree so the scout, AI, and raid timers freeze together. Cancel an active pointer drag and clear held touch movement when opening. Give Resume and Cancel focus when their screens open. Keep the production quit signal connected to the scene tree, and test menu input through the viewport. The generated raid smoke suite also exercises simulated controller and touch. Run the packaged scene to check the actual release menu and its exit signal.

### 2026-12-14 · Desktop display switching while paused

Apply display mode to the main Godot window. Keep the pause overlay processing during the switch, read the window mode for the action label, and use the visible button list for controller navigation so the quit confirmation skips the hidden display choice. The fullscreen option uses Godot's borderless, non-exclusive mode. [Godot Window modes](https://docs.godotengine.org/en/stable/classes/class_window.html)

Test both modes from the exported pack with a desktop renderer. Verify focus, the paused raid clock, and the restored window size.

### 2026-12-14 · Remember the display choice

Store the fullscreen boolean in `user://display.cfg`, so the preference follows the Windows user across install folders. Write to a process-specific temporary file in the same directory and replace the previous preference after the write succeeds. Use the normal windowed startup when the value is absent or invalid. [Godot data paths](https://docs.godotengine.org/en/stable/tutorials/io/data_paths.html)

For a release check, toggle fullscreen, quit, and relaunch from a second folder containing the exported build. Switch back to windowed and relaunch again. To isolate automated checks, set the custom user directory in an `override.cfg` beside a scratch copy of the pack before the renderer starts. Verify that the scratch profile is active before writing preferences. [Godot project settings overrides](https://docs.godotengine.org/en/stable/classes/class_projectsettings.html)

### 2026-12-14 · Controller extraction through the shared HUD

The contextual action list keeps focus by action ID when a choice remains available. When it disappears, leave the selection empty. The next controller confirm gives the first button focus, so replacing Unload pack with End raid requires a new visible selection.

The generated raid smoke suite sends left-stick axes through the input map and D-pad and A presses through the viewport. It runs the 682-100 kitchen round trip through normal physics, opens and closes the backpack, unloads, and verifies the selected End raid action before confirming it. Run the same case against the Windows pack with the desktop renderer for a release check.

### 2026-12-14 · Remember the raid setup

The playable cottage writes `user://raid_setup.cfg` when the player chooses New raid or changes scout appearance. Store the cottage code and scout asset key so changes to the list order keep existing profiles working. Resolve the saved code against the loaded maps before instantiating the first cottage. The editor map preview opens its usual first layout.

Test by choosing a new cottage and scout, quitting, then launching from another folder with the same user profile. Verify that the chosen cottage starts a fresh raid. For stale-save testing, use a separate test profile and put unknown IDs in its setup file. Both raid setup and display settings use the same temporary-file replacement routine.

### 2026-12-14 · Package the Windows release folder

Run `tools/build-windows.ps1` with the matching Godot console executable and a new output path. It imports Godot assets, builds with the Windows x86_64 preset, and writes `GODOT_NOTICES.txt` using the engine's copyright and license metadata. Keep the EXE, PCK, and notices together when staging the release. [Godot license guidance](https://docs.godotengine.org/en/stable/about/complying_with_licenses.html)

Verify from the output folder. Launch the standalone EXE, load the five cottage layouts from the PCK, and check that the notices name the exported engine version. Audit game assets separately before distribution.

### 2026-12-15 · Save an in-progress raid at the exit

Offer Save and quit at the green exit after the player secures loot and empties the backpack. Write a versioned `user://raid_checkpoint.cfg` with the same temporary-file replacement routine as other settings. Validate the map code, fixture indexes, and item positions before selecting a saved layout. Restore the cottage first, then apply saved item states and equipment use. Bump the save version if a layout's fixture item indexes change.

To verify a package, unload at the exit, cancel once, then confirm Save and quit. Relaunch from a second install folder under the same profile. Check the secured count, dropped loot, and spent tools, then end the raid and relaunch again. The checkpoint should be gone and setup preferences should still apply. Use a separate test profile for invalid checkpoint data.

### 2026-12-15 · Verify the pack before finalizing a Windows build

The Windows build script first writes a sibling staging folder. It then mounts its PCK using `--main-pack` and runs `tools/verify-release-pack.gd` from that folder. The check loads the packaged entry scene and exercises every bundled cottage. It checks the scout's starting position, guard patrol, and loot textures. The explicit success message distinguishes completed verification from an engine timeout.

The requested output folder appears after verification passes. On failure, inspect the staging folder named in the build output. Test rejection with a throwaway export that omits the cottage fixtures. Use a separate desktop launch to verify the Windows executable and renderer.

### 2026-12-15 · Confirm a desktop window close

Disable the scene tree's auto-accept setting while the desktop cottage raid is active. Route the main window's close request to the same confirmation as the pause menu, so the raid can offer a checkpoint when available. Restore the prior tree setting and disconnect the signal when the raid leaves the tree. [Godot SceneTree](https://docs.godotengine.org/en/stable/classes/class_scenetree.html) · [Godot Window](https://docs.godotengine.org/en/stable/classes/class_window.html)

The generated raid smoke suite checks opening the prompt, repeating the request, and canceling back to the raid. For a Windows build, send a native close request in a fresh profile and check that the game waits. Unload at the exit, open the close confirmation, save, and relaunch to check the checkpoint.

### 2026-12-15 · Pause on controller disconnect

Track the device ID from the HUD's meaningful controller input. Filter Godot's connection signal by that ID and the latest input mode. Clear the disconnected device's stick history so a reused ID registers fresh movement. Use the existing pause menu to freeze the raid and preserve its focus and quit behavior. [Godot connection signal](https://docs.godotengine.org/en/stable/classes/class_input.html#class-input-signal-joy-connection-changed) · [Godot input device ID](https://docs.godotengine.org/en/stable/classes/class_inputevent.html#class-inputevent-property-device)

The generated raid smoke suite sends a stick event through the viewport and emits the connection signal. Check that a second device can disappear without interrupting play, then disconnect the active device and confirm that the raid clock stops. Reconnect and explicitly resume. For keyboard fallback through the focused button, send both Enter press and release. Repeat the hardware check on Windows and through Steam Input before claiming physical-controller support.

### 2026-12-15 · Pause when the desktop window goes inactive

Route the native game's `Window.focus_exited` signal to the existing pause menu. Check minimized mode before advancing physics in a real desktop window. The Windows build can report `MODE_MINIMIZED` while still reporting focus, and the headless display driver can report minimized without a real window. Keeping Resume explicit preserves the existing quit confirmation and prevents a focus change from restarting play. [Godot Window focus signals and modes](https://docs.godotengine.org/en/stable/classes/class_window.html#signals)

Verify by minimizing and restoring the Windows pack, then transferring focus to a second native window. The raid timer should freeze in both cases, stay frozen when focus returns, and advance only after Resume. The generated raid smoke suite also checks that the pending interaction is cleared and the quit confirmation survives focus loss.

### 2026-12-15 · Controller shortcuts for the backpack

Handle the controller buttons through the cottage HUD after the shared HUD has registered controller input. Send the same contextual action IDs used by the buttons, so the live raid still validates availability. Use the action caption for the relevant prompt. B cancels a pending placement first and closes the pack on the next press.

In the generated raid smoke suite, open with Y and close with B during the controller's loot-to-exit route. Start a relocation and cancel with B, then verify that the item remains in the same cells and creates no noise. In the Windows package, check the prompts at handheld-size resolution and switch to keyboard input to verify that the shortcut captions clear.

### 2026-12-15 · Remember desktop window dimensions

Save the windowed client size in the existing display preferences. Capture it when the window is actually in windowed mode. Defer the resize callback so a native fullscreen transition can finish updating the reported mode before the callback records the size. When restoring, allow for the window decorations and fit the frame within the current screen's usable rectangle. Apply the saved dimensions before entering fullscreen so the game can return to that window size. [Godot Window](https://docs.godotengine.org/en/stable/classes/class_window.html) · [Godot DisplayServer work area](https://docs.godotengine.org/en/stable/classes/class_displayserver.html#class-displayserver-method-screen-get-usable-rect)

Test with an isolated profile. Resize, confirm quit, relaunch from a second folder, enter fullscreen, quit, and relaunch again. Returning to windowed should restore the exact previous client dimensions. Also verify old fullscreen-only preferences, invalid sizes, and an oversized size. When measuring through Win32 with display scaling enabled, use a per-monitor DPI-aware test thread and restore its previous setting after measurement. [Win32 DPI context](https://learn.microsoft.com/en-us/windows/win32/api/winuser/nf-winuser-setthreaddpiawarenesscontext)

### 2026-12-15 · Set the Windows preview icon and file identity

The project icon is a 112×112 crop of the goggled scout’s first frame, at pixel position (57, 15) in `godot/art/characters/goggled.png`. Extract the crop with Godot's `Image.get_region()` to preserve alpha. Set it as the project icon and enable resource modification in the Windows preset. Godot 4.7.2 builds the executable icon from the PNG and uses the project version for the Windows version fields. [Godot project icon](https://docs.godotengine.org/en/stable/classes/class_projectsettings.html#class-projectsettings-property-application-config-icon) · [Godot Windows export properties](https://docs.godotengine.org/en/stable/classes/class_editorexportplatformwindows.html)

Check the file icon from the exported EXE and the window icon after launching it. File icons can be extracted with `System.Drawing.Icon.ExtractAssociatedIcon()`. Inspect the running window's native icon with `WM_GETICON`. The Windows build command checks the executable's product name and file description before moving the package out of staging.

### 2026-12-15 · Recover from a checkpoint write failure

Keep the pause menu open when the checkpoint write fails and focus Retry save. Offer Quit without saving as a separate action after the failure. Leave the previous checkpoint in place. Cancel clears the failure choices so the next attempt uses the normal confirmation.

For a Windows package test, create a checkpoint through Save and quit in an isolated profile. Open the file with a Windows read-only share from a separate process. Launch with that profile, change the raid state, and attempt Save and quit. Verify explicit quit leaves the checkpoint bytes unchanged. For the retry case, release the handle after the error appears, select Retry save, and verify that the file contains the updated raid state.

### 2026-12-16 · Explain when a saved raid cannot load

Distinguish a missing checkpoint from an existing file that fails to load or match the raid fixtures. Load the player's preferred cottage on failure. Open the existing pause menu after the scene is ready so physics waits for the player. Leave the checkpoint bytes available.

Verify a missing file, a valid file, malformed content, and an unsupported version in separate Windows profiles. Use a preferred cottage different from the saved one so the fallback is observable. Check that keyboard and controller confirmation start the fresh raid, and compare the checkpoint hash before and after. A deliberately malformed `ConfigFile` can log a parser error even when the game handles the failure.

### 2026-12-16 · Navigate pause menus with an analog stick

Track the vertical left-stick direction per controller while the menu is open and during gameplay. Use separate thresholds for moving focus and returning to neutral. A held stick then produces one move and retains the opening focus when a menu appears. The same focus function handles the D-pad.

Verify with a small tilt, a full tilt, and a held tilt that briefly weakens. Open Pause and then the quit confirmation with the stick still held. Resume and Cancel should keep focus on entry. After releasing and tilting again, verify the stick can reach Quit and that confirming still requires a button press.

### 2026-12-16 · Confirm restarting a raid that has a checkpoint

Use the existing pause menu for a checkpoint discard confirmation. Focus Cancel and restore the previous HUD focus when returning to the raid. Keep the current raid intact if deleting the checkpoint fails. A desktop close request should replace the restart prompt with quit confirmation and perform neither action until the player confirms.

In an isolated Windows profile, load a valid checkpoint and compare its hash before and after Cancel. Confirm Retry and New raid in separate profiles. Verify that Retry retains the cottage, New raid changes it, and both clear the checkpoint only after confirmation. Hold an external read share on the file to check the failed deletion path.

### 2026-12-16 · Fill a 16:10 desktop display

Use `window/stretch/aspect.pc="expand"` with the existing `canvas_items` stretch mode. The desktop viewport can grow to fit the window's aspect ratio. The shared HUD anchors to the viewport and the pause panel uses a center container. [Godot stretch settings](https://docs.godotengine.org/en/stable/classes/class_projectsettings.html#class-projectsettings-property-display-window-stretch-aspect) · [Godot feature tags](https://docs.godotengine.org/en/stable/tutorials/export/feature_tags.html)

Set a Windows pack to 1280×800 and compare the root texture dimensions to the window dimensions. Verify the scout and HUD are in view. Resize to 800×450, then check HUD bounds and open and close Pause with a controller at both sizes. A Windows test at a handheld resolution covers layout. Check Steam Deck inputs and Proton behavior on the device.

### 2026-12-16 · Playtest the staged Windows pack

After checking the entry scene and fixtures, run `godot/tests/generated_raid_smoke.gd` as an external script with `--main-pack`. Use the staging folder as the working directory so game resources come from the export. The same source suite verifies a loot-to-exit loop and controller controls against the shipped scenes. It stays outside the exported pack.

Check the test's exit code and completion message, and treat Godot errors as failures even when the process exits successfully. A failed test leaves the package in staging. Verify the standalone executable with a separate launch. The headless run covers player actions through simulated input. Physical controls, Steam installation, and unaided player comprehension require playtests.

### 2026-12-16 · Check the first objective through extraction

Keep the opening objective in the existing raid status message. A player carrying or banking loot gets the relevant exit instruction. Threat, climbing, and pack feedback can take priority. This lets the current objective follow the player's state while using the existing HUD.

Start an isolated Windows build at the green exit. Check the search objective with an empty pack, then reach and take floor loot. Read the return objective, unload at the exit, and verify the offer to leave or return for more. Run the route in 682-100 and a second layout. Measure first pickup and first bank with unfamiliar players separately from automated checks.

### 2026-12-16 · Keep the exit recoverable when a checkpoint cannot clear

Clear the checkpoint before marking the raid escaped. A failed clear leaves the scout at the exit with the secured loot intact. Use the pause menu for the failure notice and restore the End raid focus on Resume.

In an isolated Windows profile, load a valid checkpoint at an eligible exit. Hold a read-only share on the file from a separate process and activate End raid. Check the notice, secured count, and checkpoint hash. Release the file, resume, and activate End raid again. Verify the escape result and relaunch using the same profile to check that the completed raid does not return.

### 2026-12-16 · Protect loot before the first checkpoint

Check for carried or secured loot before restarting a live raid. Reuse the existing restart confirmation with a message that describes what the player will lose. Keep Cancel focused by default. Keep the checkpoint-specific warning when a saved raid exists.

Use separate tests for an empty raid, an active raid with carried loot, an active raid after unloading, and a saved checkpoint. Cancel should leave the scout in the same cottage with the same items. Confirm Retry and New raid to check that the chosen action resets the loot and selects the expected cottage.

### 2026-12-16 · Release held movement after Pause

Check the mapped movement actions when the pause menu closes. If any are held, let raid physics run and wait for the controls to return to neutral before moving the scout. Snapshot the state on the actual resume so a fresh press after an idle resume takes effect immediately.

Send stick motion through the Godot input singleton so the movement action state updates as well as menu focus. Navigate away from Resume and back with the stick, then confirm while holding it. Check that the scout stays in the same place, center the stick, and verify a fresh tilt moves the scout. Repeat after returning from an idle pause with a fresh keyboard press.

### 2026-12-16 · Use a keyboard shortcut for the existing display switch

Handle F11 in the desktop pause menu's always-processing input handler so it works during play and Pause. Ignore key repeat. Route the shortcut through the same fullscreen toggle and save routine as the menu button.

Verify a fresh press and a repeated press at the native window. Test entering fullscreen during a raid, restoring it on launch, and leaving fullscreen while a pause button has focus. Check both the saved mode and original client dimensions. A standalone launch from a folder with spaces also verifies that the PCK loads beside the executable.

### 2026-12-16 · Remember the game mute setting

Use the Master audio bus for the game's mute control. Keep footstep indicators independent of the bus so players can still see the guard's direction. Store the preference in `user://audio.cfg` with the existing settings writer and restore it when the pause menu is created. [Godot AudioServer mute](https://docs.godotengine.org/en/stable/classes/class_audioserver.html#class-audioserver-method-set-bus-mute)

In an isolated profile, mute with controller input, start a fresh process, and unmute with the keyboard. Start again to verify both saved states. While muted, move the guard within hearing range outside the view and check for the footstep indicator. A Dummy audio driver run verifies the game's bus state and HUD. Check audible output on hardware separately.

### 2026-12-17 · Verify the standalone Windows executable

After building the package, run this from the repository root with the actual Windows output folder.

```powershell
.\tools\test-windows-launch.ps1 -PackageDirectory 'C:\path\to\Thornlings-Windows'
```

The check copies the package to a temporary folder with spaces. A local `override.cfg` sets a unique profile for the test. Launch the exported executable with verbose logging and a frame limit. The script checks the exit code, Godot errors, and the cottage scene load in `launch.log`. It reports the log path and removes the copied game files on success. On failure, inspect the reported temporary directory. [Godot command-line options](https://docs.godotengine.org/en/stable/tutorials/editor/command_line_tutorial.html)

The Windows builder runs the packaged raid suite and this standalone launch check before naming the final output folder. Run the builder in a Windows session where the release renderer can start. Run the command above on its own to recheck an existing package. The standalone launcher uses the Dummy audio driver. Verify audio output and Steam Input on hardware during Steam installation testing.

### 2026-12-17 · Isolate the headless Windows package checks

Windows Godot uses `APPDATA` to resolve `user://`. Set a fresh process-level `APPDATA` around the package checks and restore it in `finally`. Keep the original value during editor import and export so Godot can find the installed templates. The standalone release test uses its own temporary profile. The builder prints the location of the temporary data and leaves it available for troubleshooting. [Godot data paths](https://docs.godotengine.org/en/stable/tutorials/io/data_paths.html)

To verify the isolation, create a pretend Windows app data directory with the matching Windows export templates. Populate its Thornlings profile with a checkpoint, display, audio, and raid setup files, plus a startup log. Compare their hashes and the profile’s file list before and after the build. Confirm a new Godot log appeared in the temporary profile. Force the pack verifier to fail in a disposable checkout and check that the builder restores the original process environment and retains staging.

### 2026-12-17 · Recover from a locked checkpoint after capture

Keep capture terminal even if its checkpoint cannot be removed. Pause with an explanation and retry clearing on confirmed quit. A failed retry keeps the quit menu open and focused on Retry. Offer Quit anyway alongside the warning that the saved raid may return.

In an isolated profile, save a checkpoint at the exit, relaunch and hold the checkpoint open in another process with read sharing only. In 682-100, let a human grab end the raid. Use the desktop close request to open confirmation, check Cancel initially has focus, and confirm with a controller input. Check the warning and confirm the file hash is unchanged. Release the lock and retry, then launch again to verify a fresh raid. In a separate locked run, choose Quit anyway and verify the original checkpoint is still present.

### 2026-12-19 · Clear an unreadable checkpoint on confirmed restart

The startup fallback can preserve an unreadable checkpoint while offering a fresh raid. Keep that state separate from a checkpoint the current raid successfully loaded. Retry and New raid can clear the unreadable file after confirmation. If the player has loot in the active raid, include the loot warning. Give Cancel initial focus. Capture and extraction keep their normal valid-checkpoint cleanup.

Use isolated Windows profiles with a malformed config and a future checkpoint version. In one profile confirm New raid with the keyboard and in another confirm Retry with a controller event. Check that Cancel preserves the file hash and current raid. Test a read-sharing lock, unlock, confirm again, and relaunch to verify that the startup warning clears.

### 2026-12-19 · Keep keyboard focus inside the current Pause dialog

Derive the keyboard focus neighbors from the same visible button list used by the controller. Set the up/down and Tab neighbors when the confirmation changes or a failure reveals the extra quit button. Assign the current row as its own horizontal neighbor for this vertical menu. Keep initial focus on Resume or Cancel. [Godot Control focus properties](https://docs.godotengine.org/en/stable/classes/class_control.html#class-control-property-focus-neighbor-top)

In the rendered Windows game, cycle both directions with arrows and Tab or Shift+Tab. Confirm Quit skips hidden settings. Force a failed save, resize between 800×450 and 1280×800, and verify the additional quit option is reachable. Cancel and resume, then check that focus returns to the previous raid control.

### 2026-12-20 · Remember a maximized desktop window

Remember the last normal client size separately from whether the last desktop window was maximized. In fullscreen, preserve the choice to use when returning to the desktop. Apply the saved normal dimensions before switching to the saved mode. Accept the optional `windowed_maximized` preference only when it is a boolean. [Godot Window modes](https://docs.godotengine.org/en/stable/classes/class_window.html#enum-window-mode)

In a Windows test profile, resize to 1060×630, maximize and quit. Verify maximized mode on relaunch, then use Restore Down and check the normal dimensions. Repeat with F11 before quitting so the next launch starts fullscreen. Exit fullscreen and check that it returns to maximized. Try an older config with only fullscreen and window size, plus a config with an invalid maximized value.

### 2026-12-20 · Carry the active input across Pause

The pause menu processes input while the raid is paused. Send the input device to the adaptive HUD before Resume or another menu action runs. Reuse the raid controller tracking so the controller used in Pause also becomes the device checked for disconnects. Change device after a deliberate stick tilt passes the menu threshold.

Open Pause with Escape and resume with controller A. Check for the left-stick hint before sending any raid input. Open Pause with Start and resume with Escape to check the keyboard hint. Check mouse and touch clicks, stick drift, and disconnect after controller Resume. Repeat in the rendered Windows build at 1280×800 and 800×450.

### 2026-12-20 · Keep controller actions in the active window

Use the native window’s focus and minimized state before applying controller buttons to the pause menu. Keep recording up/down stick direction while the game is in the background. This preserves the current selection when the window returns with the stick already tilted.

In a rendered Windows test profile, bring a second native window forward and send simulated controller A, Start, and stick events to Thornlings. Verify the raid clock and selection stay fixed. Restore focus and check that a held stick waits for a fresh tilt and A can resume. Repeat with the game minimized. Steam overlay behavior needs a separate check.

### 2026-12-20 · Explain the checkpoint path from Quit

Build the quit detail from the raid state when Pause opens. Offer the green-exit instruction during an active raid without a save action and describe loss since the checkpoint if there is one. Keep Save and quit and checkpoint file errors in their existing confirmation paths.

Try closing the rendered game with secured loot while away from the exit. Check the guidance and Cancel focus at 800×450, then cancel and return to the exit. Check that Save and quit is offered. Write a checkpoint in the isolated profile, move away, and check the progress warning. Check the ending text after escape and capture.

### 2026-12-20 · Show a controller disconnect alongside a confirmation

Give the controller warning its own label in the pause panel. A disconnect opens Pause during a raid and updates the label when a confirmation is already visible. Clear the label on actual Resume so Cancel can return to Pause with the notice still present.

Open Pause with a simulated controller and open the quit confirmation. Disconnect that device and check the save warning and focus. Cancel, resume with the keyboard, then reopen Pause to check that the old notice has cleared. Repeat with a disconnect during active play and during ordinary Pause.
