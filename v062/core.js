// Engine-independent simulation: x,z ground plane, seconds, plain JSON.
export function createRun(){return {day:1,maxDays:3,supplies:0,goal:5,phase:"camp",health:3,gear:2,year:1,prosperity:20}}
export const room={width:12,depth:9,walls:[[4,2,1,4],[8,6,3,1]],items:[[2,2,0],[6,2,1],[10,2,2],[2,7,3],[10,7,4]],exit:[1,8],patrol:[[10,1],[10,8],[6,8],[6,1]]};
export const shapes=[{name:"Apple",icon:"🍎",w:2,h:2},{name:"Spoon",icon:"🥄",w:1,h:3},{name:"Button",icon:"🔘",w:1,h:1},{name:"Cloth",icon:"🧣",w:2,h:1},{name:"Sugar",icon:"🧊",w:1,h:1}];
export function enter(s){if(s.phase!=="camp")return;s.phase="raid";s.player={x:room.exit[0],z:room.exit[1]};s.guard={x:10,z:1,way:1,lastSeen:null,route:[],repath:0,heading:Math.PI/2,alert:0,down:false};s.items=room.items.map(([x,z,type],id)=>({x,z,id,type,...shapes[type],taken:false}));s.pack=[];s.wagon=0;s.away=0;s.drag=null;s.noise=null;s.cooldown=0}
export const dist=(a,b)=>Math.hypot(a.x-b.x,a.z-b.z);
export function blocked(x,z,r=.22){return x<r||z<r||x>room.width-r||z>room.depth-r||room.walls.some(([a,b,w,h])=>Math.abs(x-a)<w/2+r&&Math.abs(z-b)<h/2+r)}
export function visible(a,b){let n=Math.ceil(dist(a,b)*12);for(let i=1;i<n;i++)if(blocked(a.x+(b.x-a.x)*i/n,a.z+(b.z-a.z)*i/n,0))return false;return true}
function move(p,x,z){if(!blocked(p.x+x,p.z))p.x+=x;if(!blocked(p.x,p.z+z))p.z+=z}
export const vision={range:3.1,halfAngle:Math.PI/3};
export function sees(g,p){let d=dist(g,p);return d<vision.range&&(d<.15||((p.x-g.x)*Math.cos(g.heading)+(p.z-g.z)*Math.sin(g.heading))/d>=Math.cos(vision.halfAngle))&&visible(g,p)}
const navigationStep = .5;
const navigationClearance = .24;
function clearPath(a, b) {
  const samples = Math.max(1, Math.ceil(dist(a, b) / .1));
  for (let i = 1; i <= samples; i++) {
    const x = a.x + (b.x - a.x) * i / samples;
    const z = a.z + (b.z - a.z) * i / samples;
    if (blocked(x, z, navigationClearance)) return false;
  }
  return true;
}

function buildNavigation() {
  const columns = Math.ceil(room.width / navigationStep);
  const rows = Math.ceil(room.depth / navigationStep);
  const points = Array.from({length: columns * rows}, (_, index) => ({
    x: (index % columns + .5) * navigationStep,
    z: (Math.floor(index / columns) + .5) * navigationStep,
  }));
  const walkable = points.map(({x, z}) => !blocked(x, z, navigationClearance));
  const neighbors = points.map((point, index) => {
    if (!walkable[index]) return [];
    const column = index % columns;
    const adjacent = [index - 1, index + 1, index - columns, index + columns];
    if (column === 0) adjacent[0] = -1;
    if (column === columns - 1) adjacent[1] = -1;
    return adjacent.filter(next => walkable[next] && clearPath(point, points[next]));
  });
  return {points, walkable, neighbors};
}

// The cottage's walls stay fixed throughout the prototype.
const navigation = buildNavigation();

function nearestNavigationPoint(position) {
  const {points, walkable} = navigation;
  let best = -1;
  let bestDistance = Infinity;
  for (let i = 0; i < points.length; i++) {
    if (!walkable[i]) continue;
    const dx = position.x - points[i].x;
    const dz = position.z - points[i].z;
    const distance = dx * dx + dz * dz;
    if (distance < bestDistance && clearPath(position, points[i])) {
      best = i;
      bestDistance = distance;
    }
  }
  return best;
}

export function routeTo(guard, target) {
  const {points, neighbors} = navigation;
  const start = nearestNavigationPoint(guard);
  const end = nearestNavigationPoint(target);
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
  if (clearPath(points[end], target)) route.push({x: target.x, z: target.z});
  return route;
}
export function tick(s,dt,input){if(s.phase!=="raid")return;let p=s.player,g=s.guard;let n=Math.max(1,Math.hypot(input.x,input.z));move(p,input.x/n*dt*2.6,input.z/n*dt*2.6);s.cooldown=Math.max(0,s.cooldown-dt);if(s.away>0){s.away=Math.max(0,s.away-dt);if(!s.away){s.supplies+=s.wagon;s.wagon=0}}if(s.noise){s.noise.time-=dt;if(s.noise.time<=0)s.noise=null}if(g.down)return;let seen=sees(g,p);if(seen)g.lastSeen={x:p.x,z:p.z};g.alert=Math.max(0,Math.min(1,g.alert+dt*(seen?1.6:-.35)));let mode=g.lastSeen&&(g.alert>.65||g.mode==="chase")?"chase":s.noise&&dist(g,s.noise)<5?"noise":"patrol";let t=mode==="chase"?g.lastSeen:mode==="noise"?s.noise:{x:room.patrol[g.way][0],z:room.patrol[g.way][1]};let d=dist(g,t);if(d<.2){if(mode==="patrol")g.way=(g.way+1)%room.patrol.length;else if(mode==="chase"&&!seen){g.lastSeen=null;mode="search";}g.route=[];g.repath=0}else{g.repath-=dt;if(g.mode!==mode||g.repath<=0){g.route=clearPath(g,t)?[{x:t.x,z:t.z}]:routeTo(g,t);g.repath=.3}while(g.route.length&&dist(g,g.route[0])<.07)g.route.shift();let next=g.route[0];if(next){let len=dist(g,next),step=Math.min(len,dt*(mode==="chase"?2.1:1.15));g.heading=Math.atan2(next.z-g.z,next.x-g.x);move(g,(next.x-g.x)/len*step,(next.z-g.z)/len*step)}}g.mode=mode;if(dist(p,g)<.65&&visible(g,p)&&s.cooldown===0){s.health--;s.cooldown=1.4;if(s.health<=0){finishDrag(s,-1,-1,true);s.phase="lost";s.pack=[]}}}
export const wagonConfig={capacity:4,returnSeconds:12};
export const packSize={w:4,h:3};
export function nearby(s){if(s.phase!=="raid"||s.drag)return null;return s.items.filter(i=>!i.taken&&dist(i,s.player)<1.2&&visible(i,s.player)).sort((a,b)=>dist(a,s.player)-dist(b,s.player))[0]||null}
export function fits(s,i,x,y){return Number.isInteger(x)&&Number.isInteger(y)&&x>=0&&y>=0&&x+i.w<=packSize.w&&y+i.h<=packSize.h&&!s.pack.some(p=>x<p.gx+p.w&&x+i.w>p.gx&&y<p.gy+p.h&&y+i.h>p.gy)}
export function beginDrag(s){let i=nearby(s);if(!i)return null;i.taken=true;s.drag=i;return i}
export function finishDrag(s,x,y,quiet=false){let i=s.drag;if(!i)return false;s.drag=null;if(s.phase!=="raid"){i.taken=false;return false}if(!quiet&&fits(s,i,x,y)){s.pack.push({itemId:i.id,gx:x,gy:y,w:i.w,h:i.h,rot:0});return true}i.taken=false;i.x=s.player.x;i.z=s.player.z;if(!quiet)s.noise={x:i.x,z:i.z,time:5};return false}
export function atExit(s){return s.phase==="raid"&&dist(s.player,{x:room.exit[0],z:room.exit[1]})<1.2}
export function interact(s){if(!atExit(s)||s.drag||s.away>0)return false;let n=Math.min(s.pack.length,wagonConfig.capacity-s.wagon);s.pack.splice(0,n);s.wagon+=n;if(s.wagon===wagonConfig.capacity)s.away=wagonConfig.returnSeconds;return n>0}
export function leave(s){if(!atExit(s)||s.drag||s.pack.length||s.away>0)return false;s.supplies+=s.wagon;s.wagon=0;s.day++;s.phase=s.day>s.maxDays?(s.supplies>=s.goal?"winter":"lost"):"camp";return true}
export function knockoutMethod(s) {
  if (s.phase !== 'raid' || s.drag || s.guard.down) return null;
  const {player, guard} = s;
  const dx = player.x - guard.x;
  const dz = player.z - guard.z;
  const distance = Math.hypot(dx, dz);
  if (distance === 0 || distance > 1.15) return null;

  // The player must be within 60 degrees of directly behind the guard.
  const towardFront = dx * Math.cos(guard.heading) + dz * Math.sin(guard.heading);
  if (towardFront > -.5 * distance || !visible(player, guard)) return null;
  if (guard.alert < .35) return 'stealth';
  return s.gear > 0 ? 'powder' : null;
}
export function knockout(s) {
  const method = knockoutMethod(s);
  if (!method) return false;
  if (method === 'powder') s.gear--;
  s.guard.down = true;
  return true;
}
export function retire(s){if(s.phase==="camp"&&s.supplies>=s.goal)s.phase="winter"}

export function usedCells(s){return (s.pack||[]).reduce((n,p)=>n+p.w*p.h,0)}
export function autoPack(s){let i=nearby(s);if(!i)return false;for(let y=0;y<packSize.h;y++)for(let x=0;x<packSize.w;x++)if(fits(s,i,x,y)){beginDrag(s);return finishDrag(s,x,y)}return false}
