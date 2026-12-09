import assert from 'node:assert/strict';
import {test} from 'node:test';
import {atExit, autoPack, beginDrag, blocked, canDropQuilt, createRun, dropQuilt, emerge, enter, hide, hidingSpotNearby, knockout, knockoutMethod, leave, finishDrag, nearby, nearbyItems, routeTo, tick, visible} from './core.js';

const point = ([x, z]) => ({x, z});
const approaches = ({x, z}) => [[x + .74, z], [x - .74, z], [x, z + .74], [x, z - .74]].map(point);
const approachFrom = (run, basket) => approaches(basket).find(candidate =>
  !blocked(run.house, candidate.x, candidate.z, .24) &&
  visible(run.house, candidate, basket) && routeTo(run.house, run.player, candidate).length);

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
    assert.equal(house.hidingSpots.length, 2);
    for (const basket of house.hidingSpots) {
      assert.ok(blocked(house, basket.x, basket.z));
      assert.ok(approachFrom(run, basket), `basket approach in seed ${seed}`);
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

test('baskets conceal the scout from guard search after an unseen entry', () => {
  const run = createRun(682);
  enter(run);
  const basket = run.house.hidingSpots[0];
  const entry = approachFrom(run, basket);
  assert.ok(entry);
  run.player = {...entry};
  Object.assign(run.guard, entry);
  assert.equal(hidingSpotNearby(run), null);
  assert.equal(hide(run), false);

  run.guard.down = true;
  assert.equal(hidingSpotNearby(run), basket);
  assert.ok(hide(run));
  assert.equal(nearby(run), null);
  assert.equal(atExit(run), false);
  assert.equal(leave(run), false);
  assert.equal(hide(run), false);

  Object.assign(run.guard, {down: false, alert: 1, mode: 'chase', lastSeen: entry});
  for (let i = 0; i < 180; i++) tick(run, 1 / 60, {x: 1, z: 0});
  assert.deepEqual(run.player, entry);
  assert.equal(run.health, 3);
  assert.equal(run.guard.alert, 0);
  assert.equal(run.guard.mode, 'patrol');
  assert.ok(emerge(run));
  assert.equal(run.hidingSpot, null);
  assert.equal(emerge(run), false);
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

test('drag and auto-pack respect the chosen reachable item', () => {
  const run = createRun(682);
  enter(run);
  for (const item of run.items) item.taken = true;
  const [apple, spoon, button] = run.items;
  const [x, z] = run.house.exit;
  Object.assign(apple, {x, z, taken: false});
  Object.assign(spoon, {x, z, taken: false});
  assert.equal(nearby(run), apple);
  assert.deepEqual(nearbyItems(run), [apple, spoon]);
  assert.equal(beginDrag(run, button.id), null);
  assert.equal(beginDrag(run, spoon.id), spoon);
  assert.deepEqual(nearbyItems(run), []);
  assert.equal(autoPack(run, apple.id), false);
  assert.ok(finishDrag(run, 0, 0));
  assert.equal(run.pack[0].itemId, spoon.id);
  assert.ok(autoPack(run, apple.id));
  assert.equal(run.pack[1].itemId, apple.id);
});

test('knockout requires powder even behind an unaware guard', () => {
  const run = createRun(682);
  enter(run);
  const room = run.house.rooms[0];
  const x = room.x + room.w / 2, z = room.y + room.h / 2;
  Object.assign(run.guard, {x, z, heading: 0, alert: 0});
  run.player = {x: x - 1, z};
  run.gear = 0;
  assert.equal(knockoutMethod(run), null);
  assert.equal(knockout(run), false);
  run.gear = 1;
  assert.equal(knockoutMethod(run), 'powder');
  assert.ok(knockout(run));
  assert.equal(run.gear, 0);
});

test('a hanging quilt is a one-use knockout when the guard walks under it', () => {
  const run = createRun(682);
  enter(run);
  const {x, z} = run.quilt;
  run.player = {x: x - 1, z};
  Object.assign(run.guard, {x: x + 1, z});
  assert.equal(canDropQuilt(run), false);
  Object.assign(run.guard, {x, z});
  assert.ok(canDropQuilt(run));
  const powder = run.gear;
  assert.ok(dropQuilt(run));
  assert.ok(run.guard.down);
  assert.equal(run.gear, powder);
  run.guard.down = false;
  assert.equal(dropQuilt(run), false);
});
