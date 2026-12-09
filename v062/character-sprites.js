import * as Three from 'https://cdn.jsdelivr.net/npm/three@0.170.0/build/three.module.js';

const directions = ['down', 'down-right', 'right', 'up-right', 'up', 'up-left', 'left', 'down-left'];

export function spriteDirection(dx, dz) {
  // In the cottage camera, +X points down-right and +Z points down-left.
  const angle = Math.atan2(dx - dz, dx + dz);
  return directions[(Math.round(angle / (Math.PI / 4)) + directions.length) % directions.length];
}

function groundSprite(scene, camera, height) {
  const normal = new Three.Vector3(0, 1, 0);
  const up = camera.getWorldDirection(new Three.Vector3());
  const depth = height / Math.abs(up.y);
  up.setY(0).normalize();
  const right = up.clone().cross(normal);
  const mesh = new Three.Mesh(new Three.PlaneGeometry(1, 1), new Three.MeshBasicMaterial({alphaTest: .5}));
  mesh.quaternion.setFromRotationMatrix(new Three.Matrix4().makeBasis(right, up, normal));
  mesh.visible = false;
  scene.add(mesh);
  return {mesh, up, depth};
}

export function createCharacterSprite(scene, name, height, groundCamera) {
  const material = new Three.SpriteMaterial({alphaTest: .5, transparent: false});
  const sprite = new Three.Sprite(material);
  sprite.visible = false;
  scene.add(sprite);
  const ground = groundCamera ? groundSprite(scene, groundCamera, height) : null;
  const character = {sprite, ground, sheet: null, tags: null, currentFrame: null};

  const metadataUrl = new URL(`./assets/sprites/${name}.json`, import.meta.url);
  async function load() {
    const response = await fetch(metadataUrl);
    if (!response.ok) throw new Error(`Could not load ${name} sprite data (${response.status})`);
    const sheet = await response.json();
    const texture = await new Three.TextureLoader().loadAsync(new URL(sheet.meta.image, metadataUrl).href);
    texture.colorSpace = Three.SRGBColorSpace;
    texture.magFilter = texture.minFilter = Three.NearestFilter;
    texture.generateMipmaps = false;
    const [width, frameHeight] = sheet.meta.rig.frameSize;
    const worldWidth = height * width / frameHeight;
    sprite.scale.set(worldWidth, height, 1);
    sprite.center.set(.5, 3 / frameHeight);
    material.map = texture;
    material.needsUpdate = true;
    if (ground) {
      ground.mesh.scale.set(worldWidth, ground.depth, 1);
      ground.mesh.material.map = texture;
      ground.mesh.material.needsUpdate = true;
    }
    character.tags = new Map(sheet.meta.frameTags.map(tag => [tag.name, tag]));
    character.sheet = sheet;
  }
  // Keep the basic actor visible if its optional artwork cannot load.
  load().catch(error => console.warn(error));
  return character;
}

export function characterAnimationDuration(character, animation, direction) {
  const tag = character.tags?.get(`${animation}_${direction}`);
  if (!tag) return 0;
  return (tag.to - tag.from + 1) / character.sheet.meta.rig.fps[animation];
}

export function hideCharacter(character) {
  character.sprite.visible = false;
  if (character.ground) character.ground.mesh.visible = false;
}

export function showCharacter(character, position, animation, direction, seconds) {
  const tag = character.tags?.get(`${animation}_${direction}`);
  if (!tag) {
    hideCharacter(character);
    return false;
  }

  const {sprite, sheet, ground} = character;
  const frames = tag.to - tag.from + 1;
  const elapsedFrames = Math.floor(seconds * sheet.meta.rig.fps[animation]);
  const offset = sheet.meta.rig.loop[animation] ? elapsedFrames % frames : Math.min(elapsedFrames, frames - 1);
  const index = tag.from + offset;
  if (index !== character.currentFrame) {
    const frame = sheet.frames[index].frame;
    const {w, h} = sheet.meta.size;
    // Sample between texel centers so adjacent atlas frames cannot bleed in.
    sprite.material.map.repeat.set((frame.w - 1) / w, (frame.h - 1) / h);
    sprite.material.map.offset.set((frame.x + .5) / w, 1 - (frame.y + frame.h - .5) / h);
    character.currentFrame = index;
  }
  const prone = animation === 'down' && ground;
  sprite.visible = !prone;
  if (ground) ground.mesh.visible = Boolean(prone);
  if (prone) {
    // The baked prone pose is raised to fit inside its frame. Draw it on the floor
    // at the same screen scale as the standing sprite, with the pose's center over the guard.
    const groundOffset = ground.depth * (.5 - 19 / sheet.meta.rig.frameSize[1]);
    ground.mesh.position.set(position.x, .03, position.z).addScaledVector(ground.up, groundOffset);
  } else {
    sprite.position.set(position.x, .03, position.z);
  }
  return true;
}
