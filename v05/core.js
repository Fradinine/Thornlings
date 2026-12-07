// Engine-independent simulation: x,z ground plane, seconds, plain JSON.
export function createRun(){return {day:1,maxDays:3,supplies:0,goal:5,phase:"camp",health:3,gear:2,loot:0,year:1,prosperity:20}}
export const room={width:12,depth:9,walls:[[4,2,1,4],[8,6,3,1]],items:[[2,2],[6,2],[10,2],[2,7],[10,7]],exit:[1,8],patrol:[[10,1],[10,8],[6,8],[6,1]]};
export const shapes=[{name:"Apple",icon:"🍎",w:2,h:2},{name:"Spoon",icon:"🥄",w:1,h:3},{name:"Button",icon:"🔘",w:1,h:1},{name:"Cloth",icon:"🧣",w:2,h:1},{name:"Sugar",icon:"🧊",w:1,h:1}];
export function enter(s){if(s.phase!=="camp")return;s.phase="raid";s.player={x:1,z:8};s.guard={x:10,z:1,way:1,heading:Math.PI/2,alert:0,down:false};s.items=room.items.map(([x,z],id)=>({x,z,id,...shapes[id],taken:false}));s.pack=[];s.wagon=0;s.away=0;s.drag=null;s.noise=null;s.loot=0;s.cooldown=0}
export const dist=(a,b)=>Math.hypot(a.x-b.x,a.z-b.z);
export function blocked(x,z,r=.22){return x<r||z<r||x>room.width-r||z>room.depth-r||room.walls.some(([a,b,w,h])=>Math.abs(x-a)<w/2+r&&Math.abs(z-b)<h/2+r)}
export function visible(a,b){let n=Math.ceil(dist(a,b)*12);for(let i=1;i<n;i++)if(blocked(a.x+(b.x-a.x)*i/n,a.z+(b.z-a.z)*i/n,0))return false;return true}
function move(p,x,z){if(!blocked(p.x+x,p.z))p.x+=x;if(!blocked(p.x,p.z+z))p.z+=z}
export const vision={range:3.1,halfAngle:Math.PI/3};
export function sees(g,p){let d=dist(g,p);return d<vision.range&&(d<.15||((p.x-g.x)*Math.cos(g.heading)+(p.z-g.z)*Math.sin(g.heading))/d>=Math.cos(vision.halfAngle))&&visible(g,p)}
export function tick(s,dt,input){if(s.phase!=="raid")return;let p=s.player,g=s.guard;let n=Math.max(1,Math.hypot(input.x,input.z));move(p,input.x/n*dt*2.6,input.z/n*dt*2.6);s.cooldown=Math.max(0,s.cooldown-dt);if(s.away>0){s.away=Math.max(0,s.away-dt);if(!s.away){s.supplies+=s.wagon;s.wagon=0}}if(s.noise){s.noise.time-=dt;if(s.noise.time<=0)s.noise=null}if(g.down)return;let seen=sees(g,p);g.alert=Math.max(0,Math.min(1,g.alert+dt*(seen?1.6:-.35)));let t=g.alert>.65?p:s.noise&&dist(g,s.noise)<5?s.noise:{x:room.patrol[g.way][0],z:room.patrol[g.way][1]};let d=dist(g,t);if(d<.2&&g.alert<=.65)g.way=(g.way+1)%room.patrol.length;else if(d>.05){g.heading=Math.atan2(t.z-g.z,t.x-g.x);move(g,(t.x-g.x)/d*dt*(g.alert>.65?2.1:1.15),(t.z-g.z)/d*dt*(g.alert>.65?2.1:1.15));}if(dist(p,g)<.65&&s.cooldown===0){s.health--;s.cooldown=1.4;if(s.health<=0){s.phase="lost";s.loot=0}}}
export const packSize={w:4,h:3};
export function nearby(s){if(s.phase!=="raid"||s.drag)return null;return s.items.filter(i=>!i.taken&&dist(i,s.player)<1.2&&visible(i,s.player)).sort((a,b)=>dist(a,s.player)-dist(b,s.player))[0]||null}
export function fits(s,i,x,y){return Number.isInteger(x)&&Number.isInteger(y)&&x>=0&&y>=0&&x+i.w<=packSize.w&&y+i.h<=packSize.h&&!s.pack.some(p=>x<p.x+p.w&&x+i.w>p.x&&y<p.y+p.h&&y+i.h>p.y)}
export function beginDrag(s){let i=nearby(s);if(!i)return null;i.taken=true;s.drag=i;return i}
export function finishDrag(s,x,y,quiet=false){let i=s.drag;if(!i)return false;s.drag=null;if(s.phase!=="raid")return false;if(!quiet&&fits(s,i,x,y)){s.pack.push({...i,x,y});s.loot=s.pack.length;return true}i.taken=false;i.x=s.player.x;i.z=s.player.z;if(!quiet)s.noise={x:i.x,z:i.z,time:5};return false}
export function atExit(s){return s.phase==="raid"&&dist(s.player,{x:1,z:8})<1.2}
export function interact(s){if(!atExit(s)||s.drag||s.away>0)return false;let n=Math.min(s.pack.length,4-s.wagon);s.pack.splice(0,n);s.loot=s.pack.length;s.wagon+=n;if(s.wagon===4)s.away=12;return n>0}
export function leave(s){if(!atExit(s)||s.drag||s.pack.length||s.away>0)return false;s.supplies+=s.wagon;s.wagon=0;s.day++;s.phase=s.day>s.maxDays?(s.supplies>=s.goal?"winter":"lost"):"camp";return true}
export function knockout(s){if(s.phase!=="raid"||s.guard.down||dist(s.player,s.guard)>1.15||!visible(s.player,s.guard))return;if(s.guard.alert>=.35){if(!s.gear)return;s.gear--}s.guard.down=true}
export function retire(s){if(s.phase==="camp"&&s.supplies>=s.goal)s.phase="winter"}
