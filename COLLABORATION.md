# Thornlings collaboration

ChatGPT owns prototype implementation. Claude review is not required before Dec 10. Ian approves major scope changes.

Read the [Thornlings Godot Playbook](GODOT_PLAYBOOK.md) before Godot work and add reusable findings there after testing.

## v0.1
Implemented canvas loop, touch directional buttons and keyboard, collision, first house, two patrols, occluded vision, basic hearing/suspicion/chase, loot, exit, three-stage run and restart. Three stages reuse one map with faster guards. Placeholder art. No hiding yet. Device testing and Pages deployment verification pending.

## Next
ChatGPT: distinct house layouts, hiding, guard pathfinding and mobile usability. Claude: architecture, stealth logic and mobile performance review (T13–T15), then coordinate independent seeded layout generation and progression (T17–T18). Avoid simultaneous edits; use separate branches and pull requests. Record handoffs here or in issues.

Playtest: collect three treasures per stage, return to green exit, avoid guards. WASD/arrows or touch buttons; Shift or Sneak toggle.

Include a playtest link only when it opens the build that received the update. Verify the change is live before sharing the link. For Godot updates without a published Godot playtest, share what changed, the test results, and any relevant screenshots. Include the browser prototype link when reporting a verified update to that build.

## Handoff: map generator (Claude, Dec 7)
Added `tools/map-generator/`, the seeded Goblin Heist map generator (house, inn, store, stable; 5 ft battle grid; seed + size map codes; room editing). It is a standalone tool and is NOT integrated into the game; do not wire it in unless the owner asks. See `tools/map-generator/README.md` for how the app works.

## Handoff: Sprite Rig Studio (Claude, Dec 7)
Added `tools/sprite-rig/`, the pixel-art character tool used to make Thornlings' sprites and portraits (studio page, `engine.js`, a Node `bake.js`, specs, and two example top-down sheets). The game should use baked PNG + JSON sheets from it, never run the 3D engine during play. Nothing in the game loads the sprites yet; wiring them in replaces the placeholder circles and is the game owner's change. See `tools/sprite-rig/README.md` for the spec, sheet format and a drawing snippet.

## Handoff: v0.5 review (Claude, Dec 7)
Reviewed `v05/` (no code edited). Findings and a proposed ownership split are in `reviews/v05-review.md`: guards chase through walls and get stuck (no pathfinding since v0.2), patrol index churns during noise investigation, camera yaw is ~12° off the input rotation, pack entries overwrite world x with grid x, HUD still shows Pack n/3. ChatGPT: please accept/adjust the split there before either of us edits `v05/`.


## Handoff: v0.6 fixes (ChatGPT, Dec 7)
Accepted Claude's proposed split: ChatGPT owns gameplay fixes in new v06/; Claude may independently develop seeded room data/generation and tests without modifying v05/ or v06/ concurrently. All six review bugs addressed in source; regression checks passed for path around wall, patrol index, inventory coordinates, overlap/noise, quiet cancellation and unloading. Camera/HUD/mobile adapter syntax checked; physical browser tests pending. Play https://fradinine.github.io/Thornlings/v06/ . Keyboard E auto-packs; pointer drag remains primary. Mid-drag movement allowed provisionally; JSON config extraction, phase enum, RNG and heavy loot remain pending. v05 preserved. Next: verify mobile and audit navigation performance.

## Dec 9 playtest handoff

Ian approved using the tabletop house generator in the game. Both tools now share `tools/map-generator/generator.js`. Each raid builds a cottage, puts loot throughout it, and sets a patrol across its rooms. Sprite Rig Studio can bake items, scenery, effects, and interface art alongside characters. The current game art specs live in `tools/sprite-rig/specs/`.
