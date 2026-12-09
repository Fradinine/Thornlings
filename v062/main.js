import * as T from 'https://cdn.jsdelivr.net/npm/three@0.170.0/build/three.module.js';
import {createRun,shapes,enter,tick,interact,knockout,knockoutMethod,canDropQuilt,dropQuilt,retire,vision,rayDistance,nearbyItems,beginDrag,finishDrag,fits,atExit,leave,packSize,usedCells,autoPack,wagonConfig,hidingSpotNearby,hide,emerge} from './core.js?v=062-controls';
import {characterAnimationDuration, createCharacterSprite, hideCharacter, showCharacter, spriteDirection} from './character-sprites.js';
const $=id=>document.getElementById(id);let s=createRun();const scene=new T.Scene();scene.background=new T.Color(0x263a2b);const camera=new T.OrthographicCamera(-8,8,5,-5,.1,100);camera.position.set(21,19,19.5);camera.lookAt(6,0,4.5);const renderer=new T.WebGLRenderer({antialias:true});renderer.setPixelRatio(Math.min(devicePixelRatio,1.5));$('view').appendChild(renderer.domElement);scene.add(new T.HemisphereLight(0xfff2cc,0x46523a,2));const light=new T.DirectionalLight(0xffe5bc,2);light.position.set(3,10,5);scene.add(light);
function box(x,y,z,w,h,d,c){const m=new T.Mesh(new T.BoxGeometry(w,h,d),new T.MeshStandardMaterial({color:c}));m.position.set(x,y,z);scene.add(m);return m}
const assetUrl = name => new URL(`./assets/art/${name}.png`, import.meta.url).href;
const textureLoader = new T.TextureLoader();
function artTexture(name) {
  const texture = textureLoader.load(assetUrl(name));
  texture.colorSpace = T.SRGBColorSpace;
  texture.magFilter = texture.minFilter = T.NearestFilter;
  texture.generateMipmaps = false;
  return texture;
}
function propSprite(name, width, height) {
  const sprite = new T.Sprite(new T.SpriteMaterial({map: artTexture(name), alphaTest: .5, transparent: false}));
  sprite.scale.set(width, height, 1);
  sprite.center.set(.5, .16);
  sprite.visible = false;
  scene.add(sprite);
  return sprite;
}
const player = box(1, .25, 8, .35, .5, .35, 0x83be59);
const guard = box(10, 1, 1, .75, 2, .75, 0xc18464);
const lootSizes = [[.58,.58], [.32,.73], [.46,.46], [.76,.38], [.46,.46]];
const items = shapes.map((item, index) => propSprite(item.name.toLowerCase(), ...lootSizes[index]));
const wagon = propSprite('loot-wagon', 1.2, .9);
const quilt = propSprite('cloth', 1.04, .62);

const cottage = new T.Group();
scene.add(cottage);
const unitBox = new T.BoxGeometry(1, 1, 1);
const timber = new T.MeshStandardMaterial({map: artTexture('timber-wall'), roughness: .95});
const willow = new T.SpriteMaterial({map: artTexture('hiding-basket'), alphaTest: .5, transparent: false});
const cottageMaterials = new Map();
const roomColors = {main: 0xaf8a60, kitchen: 0xb0a187, pantry: 0xa2825b, bed: 0x8c9290};
let drawnHouse;

function cottageBox(x, y, z, width, height, depth, surface) {
  if (typeof surface === 'number') {
    if (!cottageMaterials.has(surface)) cottageMaterials.set(surface, new T.MeshStandardMaterial({color: surface}));
    surface = cottageMaterials.get(surface);
  }
  const mesh = new T.Mesh(unitBox, surface);
  mesh.scale.set(width, height, depth);
  mesh.position.set(x, y, z);
  cottage.add(mesh);
}

function drawCottage(house) {
  if (drawnHouse === house) return;
  drawnHouse = house;
  cottage.clear();
  if (house) {
    const {width, depth} = house;
    cottageBox(width / 2, -.17, depth / 2, width, .25, depth, 0x704c35);
    for (const room of house.rooms) {
      cottageBox(room.x + room.w / 2, -.028, room.y + room.h / 2, room.w, .056, room.h, roomColors[room.kind]);
    }
    for (const [x, z, w, d, exterior] of house.walls) {
      const height = exterior ? .48 : .94;
      cottageBox(x, height / 2, z, w, height, d, timber);
    }
    for (const door of house.doors) {
      cottageBox(door.x + (door.v ? 0 : .5), .005, door.y + (door.v ? .5 : 0), door.v ? .18 : 1, .01, door.v ? 1 : .18, 0xdac18d);
    }
    for (const spot of house.hidingSpots) {
      const basket = new T.Sprite(willow);
      basket.scale.set(1.18, .95, 1);
      basket.center.set(.5, .16);
      basket.position.set(spot.x, .06, spot.z);
      cottage.add(basket);
    }
    const [x, z] = house.exit;
    cottageBox(x, .01, z, .85, .02, .7, 0x8eb56c);
    cottageBox(x, -.04, depth + .2, .9, .084, .46, 0x826446);
    wagon.position.set(x, .04, depth + .78);
  }
  resize();
}
const scoutArt = createCharacterSprite(scene, 'thornling-scout', 1.33);
const guardArt = createCharacterSprite(scene, 'cottage-guard', 2.48, camera);
let scoutDirection = 'down', scoutMoving = false, guardMoving = false;
let attackStart = -Infinity, attackDirection = 'down';
const stage=$('stage');const coneGeo=new T.BufferGeometry();const rays=48;const positions=new Float32Array(rays*9);coneGeo.setAttribute('position',new T.BufferAttribute(positions,3));const cone=new T.Mesh(coneGeo,new T.MeshBasicMaterial({color:0xffd45c,transparent:true,opacity:.27,side:T.DoubleSide,depthWrite:false}));cone.frustumCulled=false;scene.add(cone);
function updateCone(house, guard) {
  let previousX, previousZ;
  for (let i = 0; i <= rays; i++) {
    const angle = guard.heading - vision.halfAngle + 2 * vision.halfAngle * i / rays;
    const dx = Math.cos(angle), dz = Math.sin(angle);
    const radius = rayDistance(house, guard.x, guard.z, dx, dz, vision.range);
    const x = guard.x + dx * radius, z = guard.z + dz * radius;
    if (i) {
      const index = (i - 1) * 9;
      positions[index] = guard.x;
      positions[index + 1] = .035;
      positions[index + 2] = guard.z;
      positions[index + 3] = previousX;
      positions[index + 4] = .035;
      positions[index + 5] = previousZ;
      positions[index + 6] = x;
      positions[index + 7] = .035;
      positions[index + 8] = z;
    }
    previousX = x;
    previousZ = z;
  }
  coneGeo.attributes.position.needsUpdate = true;
  cone.material.color.set(guard.alert > .65 ? 0xff5145 : 0xffd45c);
}
function resize() {
  const width = drawnHouse?.width ?? 12, depth = drawnHouse?.depth ?? 9;
  const aspect = stage.clientWidth / stage.clientHeight;
  const halfHeight = Math.max((width + depth) * .236 + 1.15, ((width + depth) * .354 + 1) / aspect);
  camera.position.set(width / 2 + 15, 19, depth / 2 + 15);
  camera.lookAt(width / 2, 0, depth / 2);
  camera.left = -(camera.right = halfHeight * aspect);
  camera.bottom = -(camera.top = halfHeight);
  camera.updateProjectionMatrix();
  renderer.setSize(stage.clientWidth, stage.clientHeight);
}
addEventListener('resize', resize);
resize();
let keys={},joy={x:0,z:0},pid=null;const stick=$('stick');function reset(){pid=null;joy={x:0,z:0};$('knob').style.transform='none';keys={}}function drag(e){let b=stick.getBoundingClientRect(),dx=e.clientX-b.left-b.width/2,dy=e.clientY-b.top-b.height/2,portrait=innerHeight>innerWidth,x=(portrait?dy:dx)/34,z=(portrait?-dx:dy)/34,n=Math.max(1,Math.hypot(x,z));joy={x:x/n,z:z/n};$('knob').style.transform='translate('+joy.x*34+'px,'+joy.z*34+'px)'}stick.onpointerdown=e=>{if(pid!==null)return;pid=e.pointerId;stick.setPointerCapture(pid);drag(e)};stick.onpointermove=e=>{if(e.pointerId===pid)drag(e)};for(let k of ['pointerup','pointercancel','lostpointercapture'])stick.addEventListener(k,e=>{if(e.pointerId===pid)reset()});
const options = $('action-options'), cells = $('cells'), ghost = $('ghost');
let dragId = null, dragSource = null, noticeUntil = 0;
let gamepadActive = false, selectedControl = null, previousPadButtons = 0;
let suppressPadPress = false;
let shownActions = [];
let shownActionSignature = '';

addEventListener('keydown', event => {
  if (event.altKey || event.ctrlKey || event.metaKey) return;
  const key = event.key.toLowerCase();
  gamepadActive = false;
  keys[key] = true;
  if (['arrowleft', 'arrowright', 'arrowup', 'arrowdown'].includes(key) && s.phase === 'raid') {
    event.preventDefault();
  }
  if (event.repeat) return;
  if (key === 'enter' && s.phase !== 'raid' && !event.target.closest?.('button')) {
    $('panel').querySelector('button')?.click();
  } else if (key === 'e') {
    activateInteraction(shownActions.find(action => action.kind !== 'leave')?.id);
  } else if (/^[1-9]$/.test(key)) {
    activateInteraction(shownActions[Number(key) - 1]?.id);
  }
});
addEventListener('keyup', event => { keys[event.key.toLowerCase()] = false; });
addEventListener('pointerdown', () => { gamepadActive = false; });
const packCells = Array.from({length: packSize.w * packSize.h}, (_, index) => {
  const cell = document.createElement('div');
  cell.className = 'cell';
  cell.style.gridColumnStart = index % packSize.w + 1;
  cell.style.gridRowStart = Math.floor(index / packSize.w) + 1;
  cells.append(cell);
  return cell;
});
function message(t){$('notice').textContent=t;$('notice').hidden=false;noticeUntil=performance.now()+2200}
function local(e){return innerHeight>innerWidth?{x:e.clientY,y:innerWidth-e.clientX}:{x:e.clientX,y:e.clientY}}
function rectLocal(el){let r=el.getBoundingClientRect();return innerHeight>innerWidth?{x:r.top,y:innerWidth-r.right,w:r.height,h:r.width}:{x:r.left,y:r.top,w:r.width,h:r.height}}
function dragPoint(event) {
  const point = local(event);
  if (event.pointerType === 'mouse') return point;
  return {x: point.x - 56, y: point.y - 72};
}
function slot(point, grid) {
  return {
    x: Math.floor((point.x - grid.x) / grid.w * packSize.w),
    y: Math.floor((point.y - grid.y) / grid.h * packSize.h),
  };
}
function lootPicture(item) {
  const picture = document.createElement('img');
  picture.src = assetUrl(item.name.toLowerCase());
  picture.alt = item.name;
  picture.draggable = false;
  return picture;
}
function drawPackedLoot() {
  cells.querySelectorAll('.packed-loot').forEach(picture => picture.remove());
  for (const item of s.pack) {
    const picture = lootPicture(s.items[item.itemId]);
    picture.className = 'packed-loot';
    picture.style.gridColumn = `${item.gx + 1} / span ${item.w}`;
    picture.style.gridRow = `${item.gy + 1} / span ${item.h}`;
    cells.append(picture);
  }
}
function dragMove(e) {
  const item = s.drag;
  const point = dragPoint(e);
  const grid = rectLocal(cells);
  const {x, y} = slot(point, grid);
  const overGrid = x >= 0 && x < packSize.w && y >= 0 && y < packSize.h;
  const cell = rectLocal(packCells[overGrid ? y * packSize.w + x : 0]);
  const firstCell = rectLocal(packCells[0]);
  const columnStep = (grid.w - firstCell.w) / (packSize.w - 1);
  const rowStep = (grid.h - firstCell.h) / (packSize.h - 1);
  ghost.style.left = `${overGrid ? cell.x : point.x - cell.w / 2}px`;
  ghost.style.top = `${overGrid ? cell.y : point.y - cell.h / 2}px`;
  ghost.style.width = `${cell.w + (item.w - 1) * columnStep}px`;
  ghost.style.height = `${cell.h + (item.h - 1) * rowStep}px`;

  const valid = fits(s, item, x, y);
  packCells.forEach((packCell, index) => {
    const column = index % packSize.w;
    const row = Math.floor(index / packSize.w);
    const covered = column >= x && column < x + item.w && row >= y && row < y + item.h;
    packCell.classList.toggle('valid', covered && valid);
    packCell.classList.toggle('invalid', covered && !valid);
  });
}
function closeDrag() {
  const pointerId = dragId;
  const source = dragSource;
  dragId = null;
  dragSource = null;
  $('pack').hidden = ghost.hidden = true;
  if (pointerId !== null && source.hasPointerCapture(pointerId)) source.releasePointerCapture(pointerId);
}
function cancelDrag() {
  if (dragId === null) return;
  finishDrag(s, -1, -1, true);
  closeDrag();
}
function resetInput() {
  reset();
  cancelDrag();
  suppressPadPress = true;
}
addEventListener('blur', resetInput);
document.addEventListener('visibilitychange', () => {
  if (document.hidden) resetInput();
});
function currentActions(loot = nearbyItems(s)) {
  if (s.phase !== 'raid' || s.drag) return [];
  if (s.hidingSpot) return [{id: 'emerge', kind: 'emerge', label: 'Climb out'}];

  const actions = [];
  if (knockoutMethod(s)) {
    actions.push({id: 'knockout-powder', kind: 'knockout', label: 'Knock out (powder)'});
  }
  if (canDropQuilt(s)) {
    actions.push({id: 'drop-quilt', kind: 'drop-quilt', label: 'Drop quilt'});
  }

  const exit = atExit(s);
  if (exit && s.pack.length && !s.away) {
    actions.push({id: 'unload', kind: 'unload', label: 'Unload pack'});
  }
  if (hidingSpotNearby(s)) {
    actions.push({id: 'hide', kind: 'hide', label: 'Hide in basket'});
  }
  for (const item of loot) {
    actions.push({id: 'loot-' + item.id, kind: 'loot', label: item.name, item});
  }
  if (exit) actions.push({id: 'leave', kind: 'leave', label: 'End raid'});
  return actions;
}

function activateInteraction(id, pointer) {
  if (!id) return;
  const action = currentActions().find(choice => choice.id === id);
  if (!action) return;

  switch (action.kind) {
    case 'hide':
      if (hide(s)) message('Hidden');
      break;
    case 'emerge':
      emerge(s);
      break;
    case 'knockout':
      if (knockout(s)) {
        attackDirection = spriteDirection(s.guard.x - s.player.x, s.guard.z - s.player.z);
        scoutDirection = attackDirection;
        attackStart = performance.now();
        message('Human knocked out');
      }
      break;
    case 'drop-quilt':
      if (dropQuilt(s)) message('The quilt knocked out the guard');
      break;
    case 'unload':
      if (interact(s)) message('Loot deposited');
      break;
    case 'leave':
      if (!leave(s)) message('Unload pack and wait for wagon first');
      break;
    case 'loot':
      if (pointer) startLootDrag(action.item.id, pointer);
      else message(autoPack(s, action.item.id) ? 'Packed!' : 'No room in pack');
      break;
  }
}

function startLootDrag(itemId, pointer) {
  const item = beginDrag(s, itemId);
  if (!item) return;
  dragId = pointer.pointerId;
  dragSource = pointer.currentTarget;
  dragSource.setPointerCapture(dragId);
  $('pack').hidden = ghost.hidden = false;
  drawPackedLoot();
  ghost.replaceChildren(lootPicture(item));
  dragMove(pointer);
}

function releaseLoot(event) {
  if (event.pointerId !== dragId) return;
  const bounds = dragSource.getBoundingClientRect();
  const quiet = event.clientX >= bounds.left && event.clientX <= bounds.right &&
    event.clientY >= bounds.top && event.clientY <= bounds.bottom;
  const {x, y} = slot(dragPoint(event), rectLocal(cells));
  const packed = finishDrag(s, x, y, quiet);
  closeDrag();
  message(packed ? 'Packed!' : quiet ? 'Placed quietly' : 'Dropped! Noise!');
}

addEventListener('pointermove', event => {
  if (event.pointerId === dragId) dragMove(event);
});
addEventListener('pointerup', releaseLoot);
addEventListener('pointercancel', event => {
  if (event.pointerId === dragId) cancelDrag();
});
addEventListener('lostpointercapture', event => {
  if (event.pointerId === dragId && event.target === dragSource) cancelDrag();
});

function createActionButton(action, index) {
  const button = document.createElement('button');
  button.type = 'button';
  button.dataset.action = action.id;
  button.className = 'context-action';
  button.textContent = action.label;
  button.setAttribute('aria-keyshortcuts', String(index + 1));

  const key = document.createElement('span');
  key.className = 'action-key';
  key.textContent = index + 1;
  key.setAttribute('aria-hidden', 'true');
  button.prepend(key);

  if (action.item) {
    const picture = lootPicture(action.item);
    picture.alt = '';
    button.insertBefore(picture, key.nextSibling);
    button.title = 'Drag into the backpack';
    button.onpointerdown = event => {
      if (event.button === 0) activateInteraction(action.id, event);
    };
  }
  button.onclick = event => {
    if (!action.item || event.detail === 0) activateInteraction(action.id);
  };
  return button;
}

function drawActions(actions) {
  const signature = actions.map(action => action.id).join(',');
  if (signature === shownActionSignature) return;
  const active = document.activeElement;
  const focusedAction = options.contains(active) ? active.dataset.action : null;
  shownActions = actions;
  shownActionSignature = signature;
  options.replaceChildren(...actions.map(createActionButton));
  if (focusedAction) {
    [...options.children].find(button => button.dataset.action === focusedAction)?.focus({preventScroll: true});
  }
}

function selectableControls() {
  return [...(s.phase === 'raid' ? options : $('panel')).querySelectorAll('button')];
}

function gamepadMovement() {
  const pad = !document.hidden && navigator.getGamepads &&
    Array.from(navigator.getGamepads()).find(device => device?.connected && device.mapping === 'standard');
  if (!pad) {
    gamepadActive = false;
    previousPadButtons = 0;
    return {x: 0, z: 0};
  }

  const buttons = (pad.buttons[0]?.pressed ? 1 : 0) |
    (pad.buttons[12]?.pressed ? 2 : 0) | (pad.buttons[13]?.pressed ? 4 : 0);
  const pressed = suppressPadPress ? 0 : buttons & ~previousPadButtons;
  previousPadButtons = buttons;
  suppressPadPress = !document.hasFocus();
  if (suppressPadPress) return {x: 0, z: 0};

  const x = pad.axes[0] ?? 0, z = pad.axes[1] ?? 0;
  const magnitude = Math.hypot(x, z);
  const strength = Math.min(1, Math.max(0, (magnitude - .18) / .82));
  if (buttons || strength) gamepadActive = true;

  if (pressed && !s.drag) {
    const controls = selectableControls();
    const index = Math.max(0, controls.findIndex(button => button.dataset.action === selectedControl));
    const step = Number(Boolean(pressed & 4)) - Number(Boolean(pressed & 2));
    const control = controls[(index + step + controls.length) % controls.length];
    if (control) {
      selectedControl = control.dataset.action;
      if (pressed & 1) control.click();
    }
  }
  return strength ? {x: x * strength / magnitude, z: z * strength / magnitude} : {x: 0, z: 0};
}

function showGamepadSelection() {
  const previous = stage.querySelector('.gamepad-selected');
  stage.classList.toggle('gamepad-active', gamepadActive);
  if (!gamepadActive || s.drag) {
    previous?.classList.remove('gamepad-selected');
    return;
  }
  const controls = selectableControls();
  const selected = controls.find(button => button.dataset.action === selectedControl) ?? controls[0];
  if (previous !== selected) previous?.classList.remove('gamepad-selected');
  selected?.classList.add('gamepad-selected');
}

let lastPhase = '';
function ui(loot) {
  const raid = s.phase === 'raid';
  $('stick').hidden = $('actions').hidden = !raid;
  $('panel').hidden = raid;
  $('hud').textContent = `v0.6.2 | Day ${Math.min(s.day, s.maxDays)}/${s.maxDays} | Supplies ${s.supplies}/${s.goal} | Pack ${usedCells(s)}/${packSize.w * packSize.h} | HP ${s.health} | Powder ${s.gear}`;
  if (raid) {
    if (!s.drag) drawActions(currentActions(loot));
    $('hud').textContent += ` | Alert ${Math.round(s.guard.alert * 100)}% | Wagon ${s.wagon}/${wagonConfig.capacity}${s.away ? ` (${Math.ceil(s.away)}s)` : ''} | Map ${s.house.code}`;
    if (s.hidingSpot) $('hud').textContent += ' | Hidden';
  } else {
    if (dragId !== null) closeDrag();
    drawActions([]);
  }
  if (performance.now() > noticeUntil) $('notice').hidden = true;
  if (lastPhase === s.phase) return;
  lastPhase = s.phase;
  reset();
  selectedControl = null;

  const panel = $('panel');
  panel.replaceChildren();
  if (raid) return;
  const title = document.createElement('h2');
  title.textContent = s.phase === 'camp' ? 'Thorn bush camp' : s.phase === 'winter' ? 'A warm winter!' : 'Run lost';
  const description = document.createElement('p');
  description.textContent = s.phase === 'camp'
    ? 'Explore a cottage, hide from the guard, and unload loot at the green exit.'
    : s.phase === 'winter' ? 'Your Thornling survived the winter.' : 'Captured or insufficient winter supplies.';
  panel.append(title, description);
  function button(id, label, action) {
    const control = document.createElement('button');
    control.type = 'button';
    control.dataset.action = id;
    control.textContent = label;
    control.onclick = action;
    panel.append(control);
  }
  if (s.phase === 'camp') {
    button('raid', 'Raid cottage', () => enter(s));
    if (s.supplies >= s.goal) button('retire', 'Retire for winter', () => retire(s));
  } else {
    button('new-run', 'New run', () => { s = createRun(); lastPhase = ''; });
  }
  const help = document.createElement('p');
  help.className = 'controls-help';
  help.textContent = 'Keyboard: WASD or arrows, E or number keys. Controller: left stick, D-pad ↑/↓, A (Cross).';
  panel.append(help);
}

let previousFrame = performance.now(), accumulator = 0;
const timeStep = 1 / 60;
function frame(now) {
  requestAnimationFrame(frame);
  const dt = Math.min(.1, (now - previousFrame) / 1000);
  previousFrame = now;
  const pad = gamepadMovement();
  const x = joy.x + pad.x + (keys.d || keys.arrowright ? 1 : 0) - (keys.a || keys.arrowleft ? 1 : 0);
  const z = joy.z + pad.z + (keys.s || keys.arrowdown ? 1 : 0) - (keys.w || keys.arrowup ? 1 : 0);
  const input = {x: (x + z) * .7071, z: (z - x) * .7071};
  if (!document.hidden) {
    accumulator += dt;
    const startPlayerX = s.player?.x, startPlayerZ = s.player?.z;
    const startGuardX = s.guard?.x, startGuardZ = s.guard?.z;
    const advanced = accumulator >= timeStep;
    while (accumulator >= timeStep) {
      tick(s, timeStep, input);
      accumulator -= timeStep;
    }
    if (advanced && s.phase === 'raid') {
      const dx = s.player.x - startPlayerX;
      const dz = s.player.z - startPlayerZ;
      scoutMoving = dx !== 0 || dz !== 0;
      if (scoutMoving) scoutDirection = spriteDirection(dx, dz);
      guardMoving = s.guard.x !== startGuardX || s.guard.z !== startGuardZ;
    }
  } else {
    accumulator = 0;
  }

  const raid = s.phase === 'raid';
  drawCottage(s.house);
  cone.visible = raid && !s.guard.down;
  if (raid) {
    if (!s.guard.down) updateCone(s.house, s.guard);
    const attackSeconds = (now - attackStart) / 1000;
    const attacking = attackSeconds >= 0 && attackSeconds < characterAnimationDuration(scoutArt, 'attack', attackDirection);
    const scoutAnimation = attacking ? 'attack' : scoutMoving ? 'walk' : 'idle';
    const guardAnimation = s.guard.down ? 'down' : guardMoving ? (s.guard.mode === 'chase' ? 'run' : 'walk') : 'idle';
    const guardDirection = spriteDirection(Math.cos(s.guard.heading), Math.sin(s.guard.heading));
    if (s.hidingSpot) {
      hideCharacter(scoutArt);
      player.visible = false;
    } else {
      player.visible = !showCharacter(scoutArt, s.player, scoutAnimation, attacking ? attackDirection : scoutDirection, attacking ? attackSeconds : now / 1000);
    }
    guard.visible = !showCharacter(guardArt, s.guard, guardAnimation, guardDirection, now / 1000);

    if (player.visible) player.position.set(s.player.x, .25, s.player.z);
    if (guard.visible) {
      guard.position.set(s.guard.x, s.guard.down ? .25 : 1, s.guard.z);
      guard.rotation.set(0, -s.guard.heading, s.guard.down ? Math.PI / 2 : 0);
      guard.material.color.set(s.guard.alert > .65 ? 0xd64e42 : 0xc18464);
    }
  } else {
    player.visible = guard.visible = false;
    hideCharacter(scoutArt);
    hideCharacter(guardArt);
    scoutDirection = 'down';
    scoutMoving = guardMoving = false;
    attackStart = -Infinity;
  }

  wagon.visible = raid && !s.away;
  quilt.visible = raid;
  if (raid) quilt.position.set(s.quilt.x, s.quilt.dropped ? .12 : 2.05, s.quilt.z);
  const loot = nearbyItems(s);
  items.forEach((mesh, i) => {
    mesh.visible = raid && !s.items[i].taken;
    if (!raid) return;
    mesh.position.set(s.items[i].x, .08, s.items[i].z);
    mesh.material.color.set(loot.some(item => item.id === i) ? 0xffffff : 0xe6ddc9);
  });
  ui(loot);
  showGamepadSelection();
  renderer.render(scene, camera);
}
requestAnimationFrame(frame);
