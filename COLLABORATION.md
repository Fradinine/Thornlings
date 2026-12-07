# Thornlings collaboration

ChatGPT owns prototype implementation. Claude review is not required before Dec 10. Ian approves major scope changes.

## v0.1
Implemented canvas loop, touch directional buttons and keyboard, collision, first house, two patrols, occluded vision, basic hearing/suspicion/chase, loot, exit, three-stage run and restart. Three stages reuse one map with faster guards. Placeholder art. No hiding yet. Device testing and Pages deployment verification pending.

## Next
ChatGPT: distinct house layouts, hiding, guard pathfinding and mobile usability. Claude: architecture, stealth logic and mobile performance review (T13–T15), then coordinate independent seeded layout generation and progression (T17–T18). Avoid simultaneous edits; use separate branches and pull requests. Record handoffs here or in issues.

Playtest: collect three treasures per stage, return to green exit, avoid guards. WASD/arrows or touch buttons; Shift or Sneak toggle.

## Handoff: map generator (Claude, Dec 7)
Added `tools/map-generator/index.html`, the seeded Goblin Heist map generator (house, inn, store, stable; 5 ft battle grid; seed + size map codes; room editing). It is a standalone DM tool for now, kept on branch `claude/map-generator`. For the game, its layout functions (`gHouse`, `gInn`, `gStore`, `gStable`, seeded by `mul`) can be lifted into the run generator for T17–T18.
