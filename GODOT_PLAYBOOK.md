# Thornlings Godot Playbook

Codex and Claude use this playbook to reproduce Godot findings and carry fixes forward. Read it before editing the Godot project and add reusable lessons after testing a change. Track work and ownership in the [development tracker](DEVELOPMENT_TRACKER.md) and [collaboration notes](COLLABORATION.md).

## Find the project and verify the editor

1. In the Godot connector, list sessions with `session_manage` and `op: list`. When the same project appears twice, use the active, ready session and pass its `session_id` explicitly.
2. Read `editor_state` for that session. Check `current_scene` and `game_status.status` separately. Editor readiness confirms the connection. A running game and runtime capture have their own status.
3. Confirm the filesystem folder that contains `project.godot`. Godot resolves `res://` from that folder. The connected editor project and the shared Git checkout currently live in separate folders. Confirm where a change lands before handing it off.
4. Check the saved main scene in Project Settings before running the project with F5. Use F6 to run the open scene while building it. When a run fails, read the first relevant parser, resource, or runtime error before editing the scene.

## Run a quick local check

From the folder with `project.godot`, substitute the path to the installed Godot editor executable for `godot` if needed. Run the last command after setting a main scene. Review engine output for import, parse, and startup errors. Verify visuals in the editor and touch behavior on a phone. [Godot command line reference](https://docs.godotengine.org/en/stable/tutorials/editor/command_line_tutorial.html)

```sh
godot --version
godot --headless --path . --import
godot --headless --path . --quit-after 120
```

When the Godot project moves into the shared repo, commit the project settings, scenes, scripts, source assets, and needed import settings. Keep the generated `.godot/` cache out of Git. Use paths relative to `res://` so another checkout can load the same scenes. [Godot version control guide](https://docs.godotengine.org/en/stable/tutorials/best_practices/version_control_systems.html)

## Build the first raid

T32 starts with one reproducible cottage, one Thornling, one patrolling human, a hiding basket, loot, and an exit. Use the current browser build as the behavior reference. [Development tracker](DEVELOPMENT_TRACKER.md) · [Browser playtest](https://fradinine.github.io/Thornlings/)

- **World and movement.** Preserve the prototype’s X/Z ground plane and Y-up coordinates. Start with an orthographic `Camera3D` and a `CharacterBody3D` using `move_and_slide()` in `_physics_process()`. Compare camera-relative movement and wall collision against the prototype. [Browser simulation](v062/core.js) · [Camera3D](https://docs.godotengine.org/en/stable/classes/class_camera3d.html) · [CharacterBody3D](https://docs.godotengine.org/en/stable/classes/class_characterbody3d.html)
- **Cottage data.** Export one reproducible result from `buildCottage` as JSON before implementing generation in Godot. Preserve room and door geometry, collision walls, patrol points, loot, hiding spots, and exit placement. Use the same fixture to check that the guard and player can pass through doorways and reach their destinations. [Cottage adapter](v062/cottage.js) · [Cottage regression cases](v062/cottage.test.mjs) · [Shared map generator](tools/map-generator/README.md) · [Godot JSON API](https://docs.godotengine.org/en/stable/classes/class_json.html)
- **Sprites and menus.** Bake character, item, scenery, and UI art with Sprite Rig Studio. For a first import, use one PNG sheet and its Aseprite-style JSON. Map each frame rectangle to an `AtlasTexture` region and use the frame tags and durations to build a test animation. Check one animation, one backpack item, and one UI asset before importing whole sets. [Sprite Rig format](tools/sprite-rig/README.md) · [Rig specifications](tools/sprite-rig/specs/) · [Baked sprites](v062/assets/sprites/) · [AtlasTexture](https://docs.godotengine.org/en/stable/classes/class_atlastexture.html)
- **Touch and interaction.** Use one Interact control. Offer Knock Out while the player can use it from behind. Track the joystick finger by touch index so a second finger can tap Interact or drag loot. Clear each held input on release or cancellation. Check landscape play with two fingers on a phone. [Screen touch events](https://docs.godotengine.org/en/stable/classes/class_inputeventscreentouch.html) · [Screen drag events](https://docs.godotengine.org/en/stable/classes/class_inputeventscreendrag.html)

Run the same raid with a keyboard and on a phone. Check that walls block the guard’s view, the guard follows the route through doors, and the player can hide unseen, collect loot, and reach the exit. As backpack and wagon features land, retest quiet drag cancellation and verify that unloading preserves the option to continue the raid.

## Test export targets

For a browser build, use GDScript and the Compatibility renderer with a single-threaded Web export as the initial setup. Godot 4 Web exports use WebGL 2. Check the export on the intended host and on a phone before sharing a new playtest link. For native testing, Android requires a JDK and Android SDK. iOS export requires macOS and Xcode. [Web](https://docs.godotengine.org/en/stable/tutorials/export/exporting_for_web.html) · [Android](https://docs.godotengine.org/en/stable/tutorials/export/exporting_for_android.html) · [iOS](https://docs.godotengine.org/en/stable/tutorials/export/exporting_for_ios.html)

## Record what we learn

Add findings that would save the next developer a repeat investigation. Include the date, engine version, renderer or platform if relevant, shortest reproduction, expected and observed behavior, and the fix or next check. Link the affected file, commit, or PR. Note whether the result came from an editor run, a headless check, a Web export, or an actual device. Update the steps above when a finding changes the workflow.

### 2026-12-09 · Editor connection verified

The connector listed two editor sessions for the same Thornlings folder. The active, ready session reported Godot `4.7.2-stable (official)`, with an empty `current_scene` and `game_status.status` of `stopped`. The local `project.godot` listed Forward Plus and had no main scene configured. When the first raid scene is saved, confirm it is the main scene, run it, and record the result here.
