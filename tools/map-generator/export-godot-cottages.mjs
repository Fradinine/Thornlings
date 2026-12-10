import { writeFileSync } from 'node:fs';
import { buildCottage } from '../../v062/cottage.js';

// Exercise both kitchen orientations and several footprints in the Godot viewer.
const seeds = [1, 2, 42, 1407];
const layouts = seeds.map(seed => buildCottage(seed, 5));
const destination = new URL('../../godot/fixtures/cottage-variants.json', import.meta.url);
writeFileSync(destination, JSON.stringify(layouts, null, 2) + '\n');
console.log(`Exported ${layouts.map(layout => layout.code).join(', ')}.`);
