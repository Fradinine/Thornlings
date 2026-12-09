// Engine-independent simulation: x,z ground plane, seconds, plain JSON.
import {buildCottage} from './cottage.js?v=062-hide';

const seedLimit = 999999;
export function createRun(seed = 1 + Math.floor(Math.random() * seedLimit)) {
  return {seed, day: 1, maxDays: 3, supplies: 0, goal: 5, phase: 'camp', health: 3, gear: 2, year: 1, prosperity: 20};
}
export const shapes = [
  {name: 'Apple', w: 2, h: 2},
  {name: 'Spoon', w: 1, h: 3},
  {name: 'Button', w: 1, h: 1},
  {name: 'Cloth', w: 2, h: 1},
  {name: 'Sugar', w: 1, h: 1},
];

const layoutKey = house => house?.rooms.map(({kind, x, y, w, h}) => `${kind}:${x},${y},${w},${h}`).join('|');
export function enter(s) {
  if (s.phase !== 'camp') return;
  const previous = layoutKey(s.house);
  let seed = 1 + ((s.seed - 1 + (s.day - 1) * 104729) % seedLimit);
  let house = buildCottage(seed, shapes.length);
  while (layoutKey(house) === previous) {
    seed = 1 + seed % seedLimit;
    house = buildCottage(seed, shapes.length);
  }
  s.house = house;
  const [quiltX, quiltZ] = house.patrol[0];
  s.quilt = {x: quiltX, z: quiltZ, dropped: false};
  s.phase = 'raid';
  s.player = {x: house.exit[0], z: house.exit[1]};
  const [[x, z], [nextX, nextZ]] = house.patrol;
  s.guard = {x, z, way: 1, lastSeen: null, route: [], repath: 0, heading: Math.atan2(nextZ - z, nextX - x), alert: 0, down: false};
  s.items = house.items.map(([x, z, type], id) => ({x, z, id, type, ...shapes[type], taken: false}));
  s.pack = [];
  s.wagon = 0;
  s.away = 0;
  s.drag = null;
  s.hidingSpot = null;
  s.noise = null;
  s.cooldown = 0;
}
export const dist=(a,b)=>Math.hypot(a.x-b.x,a.z-b.z);
export function blocked(house, x, z, r = .22) {
  return x < r || z < r || x > house.width - r || z > house.depth - r ||
    (house.solids ?? house.walls).some(([a, b, w, h]) => Math.abs(x - a) < w / 2 + r && Math.abs(z - b) < h / 2 + r);
}
export function rayDistance(house, x, z, dx, dz, range, r = 0) {
  // Clip the ray to the house and then to the nearest axis-aligned wall.
  const edgeX = dx === 0 ? Infinity : ((dx > 0 ? house.width - r : r) - x) / dx;
  const edgeZ = dz === 0 ? Infinity : ((dz > 0 ? house.depth - r : r) - z) / dz;
  let distance = Math.max(0, Math.min(range, edgeX, edgeZ));
  const obstacles = r > 0 ? house.solids ?? house.walls : house.walls;
  for (const [wallX, wallZ, width, depth] of obstacles) {
    const halfWidth = width / 2 + r, halfDepth = depth / 2 + r;
    const offsetX = wallX - x, offsetZ = wallZ - z;
    if ((dx === 0 && Math.abs(offsetX) >= halfWidth) || (dz === 0 && Math.abs(offsetZ) >= halfDepth)) continue;
    const x1 = dx === 0 ? -Infinity : (offsetX - halfWidth) / dx;
    const x2 = dx === 0 ? Infinity : (offsetX + halfWidth) / dx;
    const z1 = dz === 0 ? -Infinity : (offsetZ - halfDepth) / dz;
    const z2 = dz === 0 ? Infinity : (offsetZ + halfDepth) / dz;
    const firstHit = Math.max(0, Math.min(x1, x2), Math.min(z1, z2));
    if (firstHit < distance && firstHit < Math.min(Math.max(x1, x2), Math.max(z1, z2))) distance = firstHit;
  }
  return distance;
}
export function visible(house, a, b, clearance = 0) {
  const length = dist(a, b);
  return length === 0 || rayDistance(house, a.x, a.z, (b.x - a.x) / length, (b.z - a.z) / length, length, clearance) >= length - 1e-8;
}
function move(house, p, x, z, clearance) {
  if (!blocked(house, p.x + x, p.z, clearance)) p.x += x;
  if (!blocked(house, p.x, p.z + z, clearance)) p.z += z;
}
export const vision={range:3.1,halfAngle:Math.PI/3};
export function sees(house,g,p){let d=dist(g,p);return d<vision.range&&(d<.15||((p.x-g.x)*Math.cos(g.heading)+(p.z-g.z)*Math.sin(g.heading))/d>=Math.cos(vision.halfAngle))&&visible(house,g,p)}

export function hidingSpotNearby(s) {
  if (s.phase !== 'raid' || s.drag || s.hidingSpot) return null;
  const {house, player, guard} = s;
  let nearest = null, distance = .86;
  for (const spot of house.hidingSpots ?? []) {
    const range = dist(spot, player);
    if (range < distance && visible(house, player, spot)) {
      nearest = spot;
      distance = range;
    }
  }
  if (nearest && !guard.down && (sees(house, guard, player) || (dist(guard, player) < .65 && visible(house, guard, player)))) return null;
  return nearest;
}

export function hide(s) {
  const spot = hidingSpotNearby(s);
  if (!spot) return false;
  s.hidingSpot = spot;
  return true;
}

export function emerge(s) {
  if (s.phase !== 'raid' || !s.hidingSpot) return false;
  s.hidingSpot = null;
  return true;
}

const navigationStep = .5;
const navigationClearance = .24;
function clearPath(house, a, b) {
  return !blocked(house, b.x, b.z, navigationClearance) && visible(house, a, b, navigationClearance);
}

function buildNavigation(house) {
  // The grid includes doorway centers so a guard can fit through a one-cell opening.
  const columns = Math.ceil(house.width / navigationStep) - 1;
  const rows = Math.ceil(house.depth / navigationStep) - 1;
  const points = Array.from({length: columns * rows}, (_, index) => ({
    x: (index % columns + 1) * navigationStep,
    z: (Math.floor(index / columns) + 1) * navigationStep,
  }));
  const walkable = points.map(({x, z}) => !blocked(house, x, z, navigationClearance));
  const neighbors = points.map((point, index) => {
    if (!walkable[index]) return [];
    const column = index % columns;
    const adjacent = [index - 1, index + 1, index - columns, index + columns];
    if (column === 0) adjacent[0] = -1;
    if (column === columns - 1) adjacent[1] = -1;
    return adjacent.filter(next => walkable[next] && visible(house, point, points[next], navigationClearance));
  });
  return {points, walkable, neighbors};
}

const navigationByHouse = new WeakMap();

function nearestNavigationPoint(house, navigation, position, clearance) {
  const {points, walkable} = navigation;
  let best = -1;
  let bestDistance = Infinity;
  for (let i = 0; i < points.length; i++) {
    if (!walkable[i]) continue;
    const dx = position.x - points[i].x;
    const dz = position.z - points[i].z;
    const distance = dx * dx + dz * dz;
    if (distance < bestDistance && visible(house, position, points[i], clearance)) {
      best = i;
      bestDistance = distance;
    }
  }
  return best;
}

export function routeTo(house, guard, target) {
  let navigation = navigationByHouse.get(house);
  if (!navigation) {
    navigation = buildNavigation(house);
    navigationByHouse.set(house, navigation);
  }
  const {points, neighbors} = navigation;
  const start = nearestNavigationPoint(house, navigation, guard, navigationClearance);
  // A noise that lands beside a wall can still be approached from the nearest safe point.
  const end = nearestNavigationPoint(house, navigation, target, 0);
  if (start < 0 || end < 0) return [];

  const previous = new Int32Array(points.length).fill(-1);
  const queue = [start];
  previous[start] = start;
  for (let i = 0; i < queue.length && previous[end] < 0; i++) {
    const current = queue[i];
    for (const next of neighbors[current]) {
      if (previous[next] >= 0) continue;
      previous[next] = current;
      queue.push(next);
    }
  }
  if (previous[end] < 0) return [];

  const route = [];
  for (let index = end; ; index = previous[index]) {
    route.push({...points[index]});
    if (index === start) break;
  }
  route.reverse();
  if (dist(points[end], target) > 1e-8 && clearPath(house, points[end], target)) route.push({x: target.x, z: target.z});
  return route;
}
export function tick(s, dt, input) {
  if (s.phase !== 'raid') return;
  const {player, guard, house} = s;
  const speed = dt * 2.6 / Math.max(1, Math.hypot(input.x, input.z));
  if (!s.hidingSpot) move(house, player, input.x * speed, input.z * speed);
  s.cooldown = Math.max(0, s.cooldown - dt);
  if (s.away > 0) {
    s.away = Math.max(0, s.away - dt);
    if (!s.away) {
      s.supplies += s.wagon;
      s.wagon = 0;
    }
  }
  if (s.noise) {
    s.noise.time -= dt;
    if (s.noise.time <= 0) s.noise = null;
  }
  if (guard.down) return;

  const seen = !s.hidingSpot && sees(house, guard, player);
  if (seen) guard.lastSeen = {...player};
  guard.alert = Math.max(0, Math.min(1, guard.alert + dt * (seen ? 1.6 : -.35)));
  if (s.hidingSpot && guard.alert === 0) guard.lastSeen = null;
  let mode = 'patrol';
  let target = {x: house.patrol[guard.way][0], z: house.patrol[guard.way][1]};
  if (guard.lastSeen && (guard.alert > .65 || guard.mode === 'chase')) {
    mode = 'chase';
    target = guard.lastSeen;
  } else if (s.noise && dist(guard, s.noise) < 5) {
    mode = 'noise';
    target = s.noise;
  }
  if (dist(guard, target) < .2) {
    if (mode === 'patrol') guard.way = (guard.way + 1) % house.patrol.length;
    else if (mode === 'chase' && !seen) {
      guard.lastSeen = null;
      mode = 'search';
    }
    guard.route = [];
    guard.pathTarget = null;
    guard.repath = 0;
  } else {
    guard.repath -= dt;
    if (guard.mode !== mode || !guard.pathTarget || (guard.repath <= 0 && dist(guard.pathTarget, target) > .15)) {
      guard.route = clearPath(house, guard, target) ? [{x: target.x, z: target.z}] : routeTo(house, guard, target);
      guard.pathTarget = {x: target.x, z: target.z};
      guard.repath = .3;
    }
    while (guard.route.length && (dist(guard, guard.route[0]) < .001 ||
      (guard.route.length > 1 && clearPath(house, guard, guard.route[1])))) guard.route.shift();
    const next = guard.route[0];
    if (next) {
      const length = dist(guard, next);
      const step = Math.min(length, dt * (mode === 'chase' ? 2.1 : 1.15)) / length;
      guard.heading = Math.atan2(next.z - guard.z, next.x - guard.x);
      const x = guard.x + (next.x - guard.x) * step;
      const z = guard.z + (next.z - guard.z) * step;
      if (!blocked(house, x, z, navigationClearance)) Object.assign(guard, {x, z});
    }
  }
  guard.mode = mode;
  if (!s.hidingSpot && dist(player, guard) < .65 && visible(house, guard, player) && s.cooldown === 0) {
    s.health--;
    s.cooldown = 1.4;
    if (s.health <= 0) {
      finishDrag(s, -1, -1, true);
      s.phase = 'lost';
      s.pack = [];
    }
  }
}
export const wagonConfig={capacity:4,returnSeconds:12};
export const packSize={w:4,h:3};
export function nearbyItems(s) {
  if (s.phase !== 'raid' || s.drag || s.hidingSpot) return [];
  return s.items.filter(item => !item.taken && dist(item, s.player) < 1.2 && visible(s.house, item, s.player));
}

export function nearby(s) {
  return nearbyItems(s).sort((a, b) => dist(a, s.player) - dist(b, s.player))[0] ?? null;
}

function selectableLoot(s, itemId) {
  if (itemId === undefined) return nearby(s);
  return nearbyItems(s).find(item => item.id === itemId) ?? null;
}
export function fits(s,i,x,y){return Number.isInteger(x)&&Number.isInteger(y)&&x>=0&&y>=0&&x+i.w<=packSize.w&&y+i.h<=packSize.h&&!s.pack.some(p=>x<p.gx+p.w&&x+i.w>p.gx&&y<p.gy+p.h&&y+i.h>p.gy)}
export function beginDrag(s, itemId) {
  const item = selectableLoot(s, itemId);
  if (!item) return null;
  item.taken = true;
  s.drag = item;
  return item;
}
export function finishDrag(s,x,y,quiet=false){let i=s.drag;if(!i)return false;s.drag=null;if(s.phase!=="raid"){i.taken=false;return false}if(!quiet&&fits(s,i,x,y)){s.pack.push({itemId:i.id,gx:x,gy:y,w:i.w,h:i.h,rot:0});return true}i.taken=false;i.x=s.player.x;i.z=s.player.z;if(!quiet)s.noise={x:i.x,z:i.z,time:5};return false}
export function atExit(s) {
  if (s.phase !== 'raid' || s.hidingSpot) return false;
  const [x, z] = s.house.exit;
  const exit = {x, z};
  return dist(s.player, exit) < 1.2 && visible(s.house, s.player, exit);
}
export function interact(s){if(!atExit(s)||s.drag||s.away>0)return false;let n=Math.min(s.pack.length,wagonConfig.capacity-s.wagon);s.pack.splice(0,n);s.wagon+=n;if(s.wagon===wagonConfig.capacity)s.away=wagonConfig.returnSeconds;return n>0}
export function leave(s){if(!atExit(s)||s.drag||s.pack.length||s.away>0)return false;s.supplies+=s.wagon;s.wagon=0;s.day++;s.phase=s.day>s.maxDays?(s.supplies>=s.goal?"winter":"lost"):"camp";return true}
export function knockoutMethod(s) {
  if (s.phase !== 'raid' || s.drag || s.hidingSpot || s.guard.down || s.gear <= 0) return null;
  const {player, guard} = s;
  const dx = player.x - guard.x;
  const dz = player.z - guard.z;
  const distance = Math.hypot(dx, dz);
  if (distance === 0 || distance > 1.15) return null;

  // The player must be within 60 degrees of directly behind the guard.
  const towardFront = dx * Math.cos(guard.heading) + dz * Math.sin(guard.heading);
  if (towardFront > -.5 * distance || !visible(s.house, player, guard)) return null;
  return 'powder';
}
export function knockout(s) {
  const method = knockoutMethod(s);
  if (!method) return false;
  s.gear--;
  s.guard.down = true;
  return true;
}
// The player pulls the hanging quilt from outside the guard's drop zone.
export function canDropQuilt(s) {
  if (s.phase !== 'raid' || s.drag || s.hidingSpot || s.guard.down || s.quilt.dropped) return false;
  const {player, guard, house, quilt} = s;
  const reach = dist(player, quilt);
  return reach >= .8 && reach <= 1.5 && dist(guard, quilt) <= .45 && visible(house, player, quilt);
}

export function dropQuilt(s) {
  if (!canDropQuilt(s)) return false;
  s.quilt.dropped = true;
  s.guard.down = true;
  return true;
}

export function retire(s){if(s.phase==="camp"&&s.supplies>=s.goal)s.phase="winter"}

export function usedCells(s){return (s.pack||[]).reduce((n,p)=>n+p.w*p.h,0)}
export function autoPack(s, itemId) {
  const item = selectableLoot(s, itemId);
  if (!item) return false;
  for (let y = 0; y < packSize.h; y++) {
    for (let x = 0; x < packSize.w; x++) {
      if (!fits(s, item, x, y)) continue;
      beginDrag(s, item.id);
      return finishDrag(s, x, y);
    }
  }
  return false;
}
