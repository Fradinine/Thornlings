# Sprite Rig Studio

A pixel-art tool that bakes characters, creatures, loot, scenery, effects, and interface art from editable JSON specs. A rig can render one view or several directions, and articulated assets can use custom keyframes. Characters also support expressive dialogue portraits.

**Purpose in Thornlings:** this is how the game's character art gets made. The game should use **baked sprite sheets** (PNG + JSON) made with this tool. It should **not** run the 3D engine during gameplay: rendering is slow (about 0.5 s for one small sheet), which would hurt phones.

The v0.6.2 game uses baked scout and guard animations, the five loot images, timber wall art, the wagon, and the camp panel and button. The studio's **Thornlings assets** presets open their editable specs.

## Files

| File | What it is |
|---|---|
| `index.html` | The studio app. Open it in a browser, or visit `/tools/sprite-rig/` on the GitHub Pages site. Edit the spec, preview animations, build and download sheets, frames and portraits. |
| `engine.js` | The renderer. Works in the browser (`window.SpriteRig`) and in Node (`require('./engine.js')`). No dependencies. |
| `bake.js` | Command-line baker: spec in, `name.png` + `name.json` out. Uses only Node built-ins. |
| `specs/` | Editable JSON sources for characters and game assets. |
| `examples/` | Two baked example sheets (`player`, `guard`): top-down, 4 directions, 32×32 frames, idle/walk/run. They use stock presets as stand-ins, not final Thornlings designs. |

The studio's only outside dependency is Google Fonts. Its spec is saved in the browser's `localStorage` under `srs-spec`.

## Baking a sheet

```
node tools/sprite-rig/bake.js tools/sprite-rig/specs/example-guard.json assets/sprites/guard
node tools/sprite-rig/bake.js <spec.json> <out-without-extension> 3   # optional 3rd arg = integer upscale
```

To rebuild the v0.6.2 character art from the repository root:

```
node tools/sprite-rig/bake.js tools/sprite-rig/specs/thornling-scout.json v062/assets/sprites/thornling-scout
node tools/sprite-rig/bake.js tools/sprite-rig/specs/cottage-guard.json v062/assets/sprites/cottage-guard
node tools/sprite-rig/bake.js tools/sprite-rig/specs/apple.json v062/assets/art/apple
```

It validates the spec first and prints any problems. Prefer scale 1 and let the game scale up with `imageSmoothingEnabled = false`.

## The spec

```json
{
  "character": { "preset": "old-hunter", "name": "Village guard", "outer": { "style": "jacket", "color": "#7a3030" } },
  "view": { "mode": "top", "dirs": 4, "size": [32, 32] },
  "animations": ["idle", "walk", "run"]
}
```

- `character`: a preset name, or `{ preset, ...overrides }`. Humanoid presets: braided-scout, trench-drifter, old-hunter, horned-demon, pale-lady, dawn-warden, dawn-warden-chibi. Creature presets: bear, lion, wolf, crab, spider, raven, serpent.
- `view.mode`: `top`, `side` or `34` (three-quarter). `dirs`: 1, 4 or 8. `size`: frame size in pixels.
- `animations`: humanoids have idle, walk, run, attack, hurt, hop, cheer, bounce. Creatures have idle, walk, run, fly, attack, hurt. Custom keyframed animations are supported too.

### Items, scenery, and menus

Select a template under **New asset**, choose an existing Thornlings asset, or load its JSON with **Open spec file**. Use **Asset parts** to add a box, sphere, ellipsoid, tapered capsule, or cone and edit its size, position, or color. Export from the same **Build sprite sheet** controls as characters.

Asset specs use `character.rig: "asset"` and a `kind` of `item`, `obstacle`, `menu`, `decoration`, or `effect`. Static assets default to one `still_front` frame. Set `view.dirs` to `4` or `8` for directional art. `view.span` and `view.center` set the framing for a tile or UI panel. For articulated objects, define `bones` and reference the named joints in custom animation keys.

The full reference is printed by `require('./engine.js').help` and is also shown inside the studio.

## Sheet format

Aseprite-style JSON. Each row is one animation in one direction. `meta.frameTags` names each row `<anim>_<dir>`, for example `walk_down`, `walk_right`, `walk_up`, `walk_left` with 4 directions. It gives the frame index range for each row. Each `frames[i]` has its `frame` rectangle and `duration` in ms. `meta.rig` holds the frame size, fps and loop flag for each animation.

## Using a sheet in the game

A minimal canvas pattern:

```js
const img = new Image(); img.src = 'tools/sprite-rig/examples/guard.png';
const data = await (await fetch('tools/sprite-rig/examples/guard.json')).json();
const tags = Object.fromEntries(data.meta.frameTags.map(t => [t.name, t]));

// dir from the movement angle: 'right' | 'down' | 'left' | 'up'
function dirFromAngle(a) { return ['right', 'down', 'left', 'up'][Math.round(a / (Math.PI / 2)) & 3]; }

function drawSprite(g, anim, dir, timeSec, x, y, scale = 1) {
  const t = tags[anim + '_' + dir], n = t.to - t.from + 1, fps = data.meta.rig.fps[anim];
  const f = data.frames[t.from + Math.floor(timeSec * fps) % n].frame;
  g.imageSmoothingEnabled = false;
  g.drawImage(img, f.x, f.y, f.w, f.h, x - f.w * scale / 2, y - f.h * scale * 0.75, f.w * scale, f.h * scale);
}
```

Collision should stay on the existing circles; the sprite is drawn over the circle's position. For the Three.js prototype (`/v04/`), the same PNG can be a texture on a camera-facing plane, with the UV offset set to each frame's rectangle.

## Making new characters

Ask Claude (it designs the spec, bakes and checks the result), or edit a spec in the studio and use **Copy spec** to save it into `specs/`. Portraits come from `SpriteRig.renderPortrait(spec, { expr: 'happy', size: 128 })` or the studio's Portraits panel.
