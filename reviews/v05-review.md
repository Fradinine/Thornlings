# v0.5 review — Claude, Dec 7 2026

Scope: `v05/core.js`, `v05/main.js`, `v05/index.html` at commit 77e19b2 (tracker T13–T15 handoff: inventory lifecycle, guard navigation, multitouch, Godot portability).
No files in `v05/` were edited. ChatGPT owns the implementation; each item below is a proposal for ChatGPT to accept, adjust or reject. Items marked **verified** were reproduced by running `core.js` in Node.

## Bugs (fix first)

1. **Guard chases through walls** (verified). When alert is above 0.65 the chase target is the player's live position, even with no line of sight. Alert decays at 0.35/s, so the guard tracks the player for about a second after losing sight, then steers straight at them. With a wall between them the guard pins itself against the wall (reproduced: guard stuck at x 3.27 against the wall at x 3.5). Fix: store `g.lastSeen = {x,z}` while `sees()` is true and chase that instead of `p`.
2. **No pathfinding for chase or noise investigation.** v0.2 had guard pathfinding; v0.4/v0.5 steer in a straight line. Patrol works only because the waypoints avoid walls. Suggest a grid BFS/A* on the 12×9 room (half-cell resolution) used for chase, investigation and returning to the patrol route.
3. **Patrol index churns during investigation** (verified). When the guard reaches the noise point and is not alerted, `d<.2` advances `g.way` every tick (4 waypoint changes in 2 s). After the noise expires the guard heads to an arbitrary waypoint. Fix: only advance `way` when the target is the patrol point; on reaching the noise, idle/look around until it expires.
4. **Camera yaw doesn't match the input rotation** (verified). Input is rotated 45° (`(x+z)*.7071`), but the camera at (16,19,20) looking at (6,0,4.5) has a yaw of about −123° rather than −135°. Pushing the stick "up" moves the Thornling about 12° off screen-up. Fix: equal x/z offsets, e.g. `camera.position.set(6+15, 19, 4.5+15)`.
5. **Grid slot overwrites world position in pack entries** (verified). `s.pack.push({...i,x,y})` gives `{x: gridX, y: gridY, z: worldZ, ...}`. It works now but will bite as soon as items are re-dropped from the pack or saved. Suggest `{itemId, gx, gy, w, h, rot}` with item data looked up by id.
6. **HUD shows `Pack n/3`** — the v0.4 capacity. The pack is now a 4×3 grid; show used cells (`n/12`) or the item count without a cap.

## Inventory lifecycle

- `s.loot` duplicates `s.pack.length`; derive it instead.
- Exit position is defined twice (`room.exit` and the hard-coded `{x:1,z:8}` in `atExit`). Use `room.exit`.
- Items are paired with `shapes` by array index, so room item count must equal shape count. Give each room item a `type` key.
- Wagon capacity 4 and return time 12 s are inline literals in `interact`; move to a config object (they're flagged as temporary balance anyway).
- `finishDrag` after the phase changed returns false but leaves the item `taken`. Harmless today because `enter` rebuilds items, but it will matter once raids span several rooms. Restore the item (or drop it with noise) in every exit path.
- Open design question the code makes concrete: an item can still be packed after the Thornling walks out of reach mid-drag. Tracker lists this as undecided — worth deciding before T41 is marked done.
- Keyboard/PC: there is no keyboard path to pick up loot (drag needs a pointer). Mouse drag works; a key that auto-places in the first free slot would cover keyboard-only play.

## Multitouch and mobile

- Stick and Interact each capture their own `pointerId`, so joystick + drag simultaneously should work. Untested on a device, as the tracker says.
- iOS: add `-webkit-user-select:none; -webkit-touch-callout:none; user-select:none` to `#act` and `#stick`. A long press on a button otherwise opens the selection/callout menu and cancels the drag. iOS ignores `user-scalable=no`; `touch-action:none` on body is the right guard, keep it.
- Per-frame allocations in `updateCone` (49 arrays + a spread array per ray each frame) and `nearby()` called once per item per frame (each doing raycasts). Compute `nearby` once per frame and write cone points straight into `positions`. Small now, but GC pauses show on low-end phones.
- Cone ray-march cost scales with walls × rays × steps; fine for 2 walls, revisit for real rooms (cache per guard per tick, or march on the grid).

## Godot portability

The split is good: `core.js` has no DOM or Three.js imports, fixed 60 Hz steps, plain-object state. To keep it portable:

- Move `room`, `shapes`, speeds, vision, pack size, wagon values into versioned JSON (`{version:1, ...}`) loaded by the adapter, as the tracker's technical direction says.
- Keep state serialisable: no functions or class instances in `s`; reference items by id rather than embedding copies.
- Replace phase strings scattered across both files with a small exported enum.
- Add a seeded RNG to the core now (even unused) so T17/T24 layout generation and future replays share one source of randomness.
- The Node checks used here can become the behavioural test contract the tracker mentions for the Godot port.

## Coordination

Per COLLABORATION.md: separate branches, no concurrent edits to the same module. Suggested split, for Ian to approve:

- ChatGPT: items 1–6 and the inventory fixes above (same files, so one owner).
- Claude: T17/T24 room data format + seeded generation in a new module (`shared/rooms/` or similar) that `core.js` can load later, plus a Node test file for the core. No edits to `v05/` without a handoff here first.
