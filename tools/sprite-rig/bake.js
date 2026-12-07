#!/usr/bin/env node
/* Bake a Sprite Rig spec into a game-ready sprite sheet: <out>.png + <out>.json
   Usage: node tools/sprite-rig/bake.js <spec.json> <out-path-without-extension> [scale]
   Example: node tools/sprite-rig/bake.js tools/sprite-rig/specs/example-guard.json assets/sprites/guard
   No dependencies: uses only Node's built-in zlib to write the PNG. */
'use strict';
const fs = require('fs'), path = require('path'), zlib = require('zlib');
const SR = require('./engine.js');

const [specPath, outBase, scaleArg] = process.argv.slice(2);
if (!specPath || !outBase) { console.error('Usage: node bake.js <spec.json> <out-path-without-extension> [scale]'); process.exit(1); }
const k = Math.max(1, parseInt(scaleArg || '1', 10));
const spec = JSON.parse(fs.readFileSync(specPath, 'utf8'));
const problems = SR.validate(spec);
if (problems.length) { console.error('Spec problems:\n - ' + problems.join('\n - ')); process.exit(1); }

const name = path.basename(outBase);
const sheet = SR.renderSheet(spec, { image: name + '.png' });

// nearest-neighbour upscale so pixels stay crisp
const W = sheet.w * k, H = sheet.h * k, px = Buffer.alloc(W * H * 4);
for (let y = 0; y < H; y++) for (let x = 0; x < W; x++) {
  const s = ((y / k | 0) * sheet.w + (x / k | 0)) * 4, d = (y * W + x) * 4;
  px[d] = sheet.rgba[s]; px[d + 1] = sheet.rgba[s + 1]; px[d + 2] = sheet.rgba[s + 2]; px[d + 3] = sheet.rgba[s + 3];
}

// minimal PNG encoder (RGBA8, no filter)
const crcTable = new Int32Array(256).map((_, n) => { let c = n; for (let i = 0; i < 8; i++) c = c & 1 ? 0xedb88320 ^ (c >>> 1) : c >>> 1; return c; });
const crc = b => { let c = -1; for (const v of b) c = crcTable[(c ^ v) & 255] ^ (c >>> 8); return (c ^ -1) >>> 0; };
const chunk = (type, data) => { const len = Buffer.alloc(4), body = Buffer.concat([Buffer.from(type), data]), c = Buffer.alloc(4);
  len.writeUInt32BE(data.length); c.writeUInt32BE(crc(body)); return Buffer.concat([len, body, c]); };
const ihdr = Buffer.alloc(13); ihdr.writeUInt32BE(W, 0); ihdr.writeUInt32BE(H, 4); ihdr[8] = 8; ihdr[9] = 6;
const raw = Buffer.alloc((W * 4 + 1) * H);
for (let y = 0; y < H; y++) px.copy(raw, y * (W * 4 + 1) + 1, y * W * 4, (y + 1) * W * 4);
const png = Buffer.concat([Buffer.from([137, 80, 78, 71, 13, 10, 26, 10]), chunk('IHDR', ihdr), chunk('IDAT', zlib.deflateSync(raw, { level: 9 })), chunk('IEND', Buffer.alloc(0))]);

// scale the frame rectangles to match
const json = JSON.parse(JSON.stringify(sheet.json));
if (k > 1) { for (const f of json.frames) for (const o of [f.frame, f.spriteSourceSize, f.sourceSize]) for (const key in o) o[key] *= k;
  json.meta.size.w *= k; json.meta.size.h *= k; json.meta.scale = String(k); json.meta.rig.frameSize = json.meta.rig.frameSize.map(v => v * k); }

fs.mkdirSync(path.dirname(path.resolve(outBase)), { recursive: true });
fs.writeFileSync(outBase + '.png', png);
fs.writeFileSync(outBase + '.json', JSON.stringify(json, null, 1));
console.log(`Wrote ${outBase}.png (${W}x${H}, ${json.frames.length} frames) and ${outBase}.json. Rows: ${json.meta.frameTags.map(t => t.name).join(', ')}`);
