import assert from 'node:assert/strict';
import {test} from 'node:test';
import {atExit, blocked, createRun, enter, leave, routeTo, tick, visible} from './core.js';

const point = ([x, z]) => ({x, z});

test('seeded cottages vary across raids and keep loot and patrol waypoints reachable', () => {
  const layouts = new Set();
  for (let seed = 1; seed <= 1000; seed++) {
    const run = createRun(seed);
    enter(run);
    const {house} = run;
    layouts.add(JSON.stringify(house.rooms));
    assert.ok(atExit(run));
    assert.equal(house.items.length, 5);
    for (const cell of [...house.items, ...house.patrol]) {
      const destination = point(cell);
      assert.equal(blocked(house, destination.x, destination.z, .24), false);
      assert.deepEqual(routeTo(house, run.player, destination).at(-1), destination);
    }
    for (const {x, y, v} of house.doors) {
      const [a, b] = v ? [{x: x - .5, z: y + .5}, {x: x + .5, z: y + .5}]
        : [{x: x + .5, z: y - .5}, {x: x + .5, z: y + .5}];
      assert.ok(visible(house, a, b, .24));
    }
    assert.ok(leave(run));
    enter(run);
    assert.notDeepEqual(run.house.rooms, house.rooms);
  }
  assert.ok(layouts.size > 20);
});

test('guards follow every patrol waypoint through doors without turning back at grid cells', () => {
  for (let seed = 1; seed <= 80; seed++) {
    const run = createRun(seed);
    enter(run);
    run.player = {x: -100, z: -100};
    const waypoints = new Set();
    for (let i = 0; i < 60 * 90 && waypoints.size < run.house.patrol.length; i++) {
      tick(run, 1 / 60, {x: 0, z: 0});
      waypoints.add(run.guard.way);
    }
    assert.equal(waypoints.size, run.house.patrol.length, `seed ${seed}`);
  }
});
