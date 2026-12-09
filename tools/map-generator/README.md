# Goblin Heist Map Generator

A standalone tabletop web app that generates seeded battle-grid maps. Thornlings also uses its house layout generator to make a new cottage for each raid.

## Running it

Open `tools/map-generator/index.html` in a browser, or visit `/tools/map-generator/` on GitHub Pages. Keep the adjacent `generator.js` with the HTML when running it locally. There is no build step.

## What the app does

- **Four building types:** House, Inn (Hooting Owlbear Inn, 3 floors: ground, upstairs, cellar), Store (General Store), Stable (ground plus hay loft).
- **Seeded generation:** each building has its own seed and a size from 50 to 100%. The *map code* is `seed-size`, for example `4821-70`. The same code always gives the same layout.
- **Rendering:** an SVG battle grid where 1 square is 5 ft. It shows rooms with floor textures, walls, doors, windows, the front door (padlock if locked), furniture ("props") and creatures ("tokens").
- **Room info:** tapping a room opens a bottom sheet with its size, a Stealth DC, exits, "cozies" (lootable comfort items) and everyone and everything in it.
- **Edit mode:** move, rotate, add or remove props and tokens, and wake or sleep villagers. Edits are stored as a diff on top of the seed, with undo and reset.
- **Overlays:** grid, room labels, cozy outlines, and hearing rings (15 ft) around tokens.
- **Lock:** locks a building's code so it can't be rerolled by accident.
- **Persistence:** state is saved to `localStorage` under the key `ghMapMock2`.

## Code map

| Section | Key names | Purpose |
|---|---|---|
| RNG | `mul(seed)` (mulberry32), `R`, `ri`, `pick`, `ch`, `shuffle`, `hash` | `generateBuilding(type, seed, size)` in `generator.js` starts a fresh seeded random stream for each layout. |
| Floor model | `mkFloor`, `door`, `connect`, `front`, `windows` | Creates a floor, adds doors between adjacent rooms, makes sure every room is reachable, picks the front door, adds windows. |
| Placement | `place`, `line`, `table`, `tok`, `nearProp` | Puts single-square props, multi-square props (`w` = length, `r` = rotation 0–3), tables with chairs, and tokens on free cells. `F.occ` tracks occupied cells. |
| Room kits | `furnishMain`, `furnishKitchen`, `furnishPantry`, `furnishBed` | Furniture sets for each room type. |
| Buildings | `gHouse`, `gInn`, `gStore`, `gStable`, table `GEN` | Each returns `{type, title, floors:[F...], summary}`. |
| Description | `desc(F, room)` | Who is in a room, cozies, and counts for the Stealth DC. |
| Drawing | `gridSVG`, `pTop` (prop art), `tokSVG`, `edgeList`, `dRect` | SVG output. `C = 24` px per grid cell. |
| Edits | `build()`, `edit()`, `relocate`, `canProp`, `canTok` | Regenerates from the seed, then replays the stored edits (`S.edits[type|seed|size|floor]` = `{m: moves, del, add, st: wake states}`). |
| UI | `render`, `roomCard`, `edBar`, `seedRow`, actions in `A`, `tapCell` | DOM rendering and event handling (`data-act` attributes). |

### Data shapes

- **Floor `F`:** `{name, W, H, level, rooms, doors, windows, props, tokens, front, occ, ox}`. Sizes are in grid cells, and `level` is 0 for ground, 1 for up, -1 for cellar.
- **Room:** `{id, x, y, w, h, kind, name}`. `kind` is a key of `NAMES` (for example `main`, `kitchen`, `tap`, `guest`, `stalls`).
- **Door / window edge:** `{x, y, v}`. `v: true` means a vertical wall segment at the left edge of cell x. Doors also have `a` and `b` room ids. `front` also has `side` and `locked`.
- **Prop:** `{id, x, y, k, w, r, room, cozy, under, to}`. `k` is a key of `PN`. `under` means it's drawn below other props (rugs). `to` is the floor index for stairs and ladders.
- **Token:** `{id, x, y, k, room, a, slot}`. `k` is one of `sleep`, `awake`, `barman`, `cat`, `dog`, `pig`, `horse`, `hand`. `a` means awake. `slot` separates two sleepers sharing a bed.

Debug handle: `globalThis.__mm` exposes `{S, render, build, tapCell, A}`.

## Notes for collaborators

- Preserve determinism so existing map codes and edits still load the same layout.
- Wording and setting details (Bodacious the pig, the three cats This, That and It, cozies) come from the user's Goblin Heist tabletop game.
- A raid shows its `seed-100` code in the game HUD. Load that code with **House** selected in the tabletop tool to inspect the matching room and door layout.
