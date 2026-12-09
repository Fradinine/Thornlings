# Sprite Rig Studio

A pixel-art character tool built by Claude. You describe a character as JSON (body, clothes, colours, extras like wings or weapons). The engine builds a 3D rig of smooth shapes and renders it as pixel-art sprites, so every direction and animation frame stays consistent. It also renders close-up dialogue portraits with expressions, and animals or monsters through a "creature" rig.

**Purpose in Thornlings:** this is how the game's character art gets made. The game should use **baked sprite sheets** (PNG + JSON) made with this tool. It should **not** run the 3D engine during gameplay: rendering is slow (about 0.5 s for one small sheet), which would hurt phones.

The v0.6.2 game loads baked eight-direction sheets for the Thornling scout and cottage guard. The example sheets remain available for testing the studio.

## Files

| File | What it is |
|---|---|
| `index.html` | The studio app. Open it in a browser, or visit `/tools/sprite-rig/` on the GitHub Pages site. Edit the spec, preview animations, build and download sheets, frames and portraits. |
| `engine.js` | The renderer. Works in the browser (`window.SpriteRig`) and in Node (`require('./engine.js')`). No dependencies. |
| `bake.js` | Command-line baker: spec in, `name.png` + `name.json` out. Uses only Node built-ins. |
| `specs/` | Character specs (JSON). Keep every game character's spec here so its art can be rebuilt or changed later. |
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
- `view.mode`: `top`, `side` or `34` (three-quarter). `dirs`: 4 or 8. `size`: frame size in pixels.
- `animations`: humanoids have idle, walk, run, attack, hurt, hop, cheer, bounce. Creatures have idle, walk, run, fly, attack, hurt. Custom keyframed animations are supported too.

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
