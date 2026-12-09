import '../tools/map-generator/generator.js?v=1';

const {generateBuilding, edgeList, cellsOf, mul} = globalThis.ThornlingsMapGenerator;
const size = 100;
const wallThickness = .16;

function wallsForFloor(floor) {
  const walls = [];
  const lines = new Map();
  for (const edge of edgeList(floor, {keepWindows: true})) {
    const line = edge.v ? edge.x : edge.y;
    const axis = edge.v ? 'x' : 'z';
    const key = `${axis}:${line}`;
    if (!lines.has(key)) lines.set(key, {line, vertical: edge.v, exterior: edge.o, segments: []});
    lines.get(key).segments.push(edge.v ? edge.y : edge.x);
  }
  for (const {line, vertical, exterior, segments} of lines.values()) {
    segments.sort((a, b) => a - b);
    let start = segments[0];
    for (let i = 0; i < segments.length; i++) {
      const end = segments[i] + 1;
      if (segments[i + 1] === end) continue;
      const center = (start + end) / 2;
      const length = end - start;
      walls.push(vertical
        ? [line, center, wallThickness, length, exterior]
        : [center, line, length, wallThickness, exterior]);
      start = segments[i + 1];
    }
  }
  return walls;
}

const cellKey = ([x, y]) => `${x},${y}`;
const cellCenter = ([x, y]) => [x + .5, y + .5];

export function buildCottage(seed, lootCount) {
  const [floor] = generateBuilding('house', seed, size).floors;
  const random = mul(seed ^ 0x299f31d0);
  const entranceCell = [floor.front.x, floor.H - 1];
  const openDoorCells = floor.doors.flatMap(({x, y, v}) => [[x, y], v ? [x - 1, y] : [x, y - 1]]);
  const reserved = new Set([entranceCell, ...openDoorCells].map(cellKey));

  const hidingSpots = [floor.rooms[0], floor.rooms.find(room => room.kind === 'bed')].map(room => {
    const basket = floor.props.find(prop => prop.room === room.id && prop.k === 'basket');
    const furnitureCell = basket && [basket.x, basket.y];
    const wallCells = cellsOf(room).filter(([x, y]) =>
      (x === room.x || x === room.x + room.w - 1 || y === room.y || y === room.y + room.h - 1) && !reserved.has(cellKey([x, y])));
    const cell = furnitureCell && !reserved.has(cellKey(furnitureCell))
      ? furnitureCell : wallCells[Math.floor(random() * wallCells.length)];
    reserved.add(cellKey(cell));
    const [x, z] = cellCenter(cell);
    return {x, z, width: .68, depth: .58};
  });
  const items = [];

  for (let type = 0; type < lootCount; type++) {
    const room = floor.rooms[type % floor.rooms.length];
    const stashes = floor.props.filter(prop => prop.room === room.id && prop.cozy).map(({x, y}) => [x, y]);
    let choices = stashes.filter(cell => !reserved.has(cellKey(cell)));
    if (!choices.length) choices = cellsOf(room).filter(cell => !reserved.has(cellKey(cell)));
    const cell = choices[Math.floor(random() * choices.length)];
    reserved.add(cellKey(cell));
    items.push([...cellCenter(cell), type]);
  }

  const patrol = [...floor.rooms.slice(1), floor.rooms[0]].map(room => {
    const centerX = room.x + room.w / 2;
    const centerZ = room.y + room.h / 2;
    const choices = cellsOf(room).filter(cell => !reserved.has(cellKey(cell))).map(cellCenter);
    choices.sort((a, b) => Math.hypot(a[0] - centerX, a[1] - centerZ) - Math.hypot(b[0] - centerX, b[1] - centerZ));
    return choices[0] ?? [centerX, centerZ];
  });

  const walls = wallsForFloor(floor);
  return {
    seed,
    code: `${seed}-${size}`,
    width: floor.W,
    depth: floor.H,
    rooms: floor.rooms,
    doors: floor.doors,
    walls,
    hidingSpots,
    solids: [...walls, ...hidingSpots.map(({x, z, width, depth}) => [x, z, width, depth])],
    exit: cellCenter(entranceCell),
    items,
    patrol,
  };
}
