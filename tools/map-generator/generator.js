// Seeded building layouts shared by the tabletop map tool and Thornlings.
(function (root) {
  const mul=a=>()=>{a|=0;a=a+0x6D2B79F5|0;let t=Math.imul(a^a>>>15,1|a);t=t+Math.imul(t^t>>>7,61|t)^t;return((t^t>>>14)>>>0)/4294967296;};
  const hash=s=>{let h=2166136261;for(const c of s)h=Math.imul(h^c.charCodeAt(0),16777619);return h;};

  const key=e=>(e.v?'v':'h')+e.x+','+e.y;

  const NAMES={main:'Main room',kitchen:'Kitchen',bed:'Bedroom',pantry:'Pantry',tap:'Taproom',cellar:'Cellar stores',stair:'Stair hall',guest:'Guest room',landing:'Landing',hall:'Hallway',wine:'Wine cellar',shop:'Shop floor',store:'Storeroom',office:"Owner's nook",stalls:'Stalls',pen:"Bodacious's pen",tack:'Tack room',feed:'Feed store',loft:'Hay loft'};

  const clamp=(v,a,b)=>Math.max(a,Math.min(b,v));
  const DIRS=[[1,0],[0,1],[-1,0],[0,-1]], BACK=[[0,-1],[1,0],[0,1],[-1,0]];
  const pcells=p=>Array.from({length:p.w||1},(_,k)=>[p.x+DIRS[p.r||0][0]*k,p.y+DIRS[p.r||0][1]*k]);
  const covers=(p,x,y)=>pcells(p).findIndex(([a,b])=>a===x&&b===y);
  const bbox=p=>{ const cs=pcells(p),xs=cs.map(c=>c[0]),ys=cs.map(c=>c[1]),x=Math.min(...xs),y=Math.min(...ys); return {x,y,w:Math.max(...xs)-x+1,h:Math.max(...ys)-y+1}; };

  const cellsOf=r=>{const a=[];for(let y=r.y;y<r.y+r.h;y++)for(let x=r.x;x<r.x+r.w;x++)a.push([x,y]);return a;};

  function rotFor(r,x,y){ if(y===r.y) return 0; if(x===r.x+r.w-1) return 1; if(y===r.y+r.h-1) return 2; if(x===r.x) return 3; return 0; }

  function edgeList(F, {keepWindows = false} = {}){
    const m=new Map(), add=(v,x,y)=>m.set(key({v,x,y}),{v,x,y});
    F.rooms.forEach(r=>{ for(let i=r.x;i<r.x+r.w;i++){add(false,i,r.y);add(false,i,r.y+r.h);} for(let j=r.y;j<r.y+r.h;j++){add(true,r.x,j);add(true,r.x+r.w,j);} });
    const skip=new Set([...F.doors.map(key),...(keepWindows ? [] : F.windows.map(key)),...(F.front?[key(F.front)]:[])]);
    return [...m.values()].filter(e=>!skip.has(key(e))).map(e=>({...e,o:e.v?(e.x===0||e.x===F.W):(e.y===0||e.y===F.H)}));
  }

  function generateBuilding(type, seed, size) {
    const R = mul(seed ^ hash(type));
    const ri=(a,b)=>a+Math.floor(R()*(b-a+1));
    const pick=a=>a[Math.floor(R()*a.length)];
    const ch=p=>R()<p;
    const shuffle=a=>{for(let i=a.length-1;i>0;i--){const j=Math.floor(R()*(i+1));[a[i],a[j]]=[a[j],a[i]];}return a;};

    const sz=(n,min)=>Math.max(min,Math.round(n*size/100));
    const occ=(F,x,y)=>F.occ.add(x+','+y);
    const free=(F,x,y)=>!F.occ.has(x+','+y);
    function block(F,e){ if(e.v){occ(F,e.x-1,e.y);occ(F,e.x,e.y);}else{occ(F,e.x,e.y-1);occ(F,e.x,e.y);} }
    const mir=(rooms,W)=>rooms.forEach(r=>r.x=W-r.x-r.w);
    function parts(len,n){
      const b=Math.floor(len/n), a=Array(n).fill(b); let rem=len-b*n; for(let i=0;rem>0;i=(i+1)%n,rem--) a[i]++;
      for(let k=0;k<n;k++){ const i=ri(0,n-1),j=ri(0,n-1); if(i!==j&&a[i]>3){a[i]--;a[j]++;} }
      return a;
    }
    function mkFloor(name,W,H,level,rooms){
      const cnt={},seen={};
      rooms.forEach((r,i)=>{ r.id=i; cnt[r.kind]=(cnt[r.kind]||0)+1; });
      rooms.forEach(r=>{ const b=NAMES[r.kind]; r.name=cnt[r.kind]>1?`${b} ${seen[r.kind]=(seen[r.kind]||0)+1}`:b; });
      return {name,W,H,level,rooms,doors:[],props:[],tokens:[],windows:[],occ:new Set(),front:null,ox:0};
    }
    function door(F,a,b){
      const A=F.rooms[a],B=F.rooms[b]; if(!A||!B||a===b) return false;
      if(F.doors.some(o=>(o.a===a&&o.b===b)||(o.a===b&&o.b===a))) return true;
      let d=null;
      if(A.x+A.w===B.x||B.x+B.w===A.x){ const X=A.x+A.w===B.x?B.x:A.x, lo=Math.max(A.y,B.y), hi=Math.min(A.y+A.h,B.y+B.h); if(hi-lo>=1) d={x:X,y:hi-lo>2?ri(lo+1,hi-2):ri(lo,hi-1),v:true}; }
      if(!d&&(A.y+A.h===B.y||B.y+B.h===A.y)){ const Y=A.y+A.h===B.y?B.y:A.y, lo=Math.max(A.x,B.x), hi=Math.min(A.x+A.w,B.x+B.w); if(hi-lo>=1) d={x:hi-lo>2?ri(lo+1,hi-2):ri(lo,hi-1),y:Y,v:false}; }
      if(!d) return false;
      d.a=a; d.b=b; F.doors.push(d); block(F,d); return true;
    }
    function connect(F,start=0){
      for(let g=0;g<40;g++){
        const seen=new Set([start]); let grow=true;
        while(grow){ grow=false; F.doors.forEach(d=>{ if(seen.has(d.a)!==seen.has(d.b)){ seen.add(d.a); seen.add(d.b); grow=true; } }); }
        const un=F.rooms.filter(r=>!seen.has(r.id)); if(!un.length) return;
        let done=false; for(const u of un){ for(const s of seen) if(door(F,s,u.id)){ done=true; break; } if(done) break; }
        if(!done) return;
      }
    }
    function outer(F,r){
      const e=[];
      if(r.y+r.h===F.H) for(let i=r.x;i<r.x+r.w;i++) e.push({x:i,y:F.H,v:false,side:'s'});
      if(r.y===0) for(let i=r.x;i<r.x+r.w;i++) e.push({x:i,y:0,v:false,side:'n'});
      if(r.x===0) for(let j=r.y;j<r.y+r.h;j++) e.push({x:0,y:j,v:true,side:'w'});
      if(r.x+r.w===F.W) for(let j=r.y;j<r.y+r.h;j++) e.push({x:F.W,y:j,v:true,side:'e'});
      return e;
    }
    function front(F,r,locked){
      let c=outer(F,r).filter(e=>e.side==='s'); if(!c.length) c=outer(F,r);
      const mid=c.length>2?c.slice(1,-1):c;
      const e=mid[clamp(Math.floor(mid.length/2)+ri(-1,1),0,mid.length-1)];
      F.front={...e,room:r.id,locked}; block(F,e);
    }
    function windows(F){
      const f=F.front;
      F.rooms.forEach(r=>{
        let es=outer(F,r).filter(e=>!f||!(e.side===f.side&&Math.abs((e.v?e.y:e.x)-(f.v?f.y:f.x))<=1));
        es=es.filter(e=>e.v?(e.y>0&&e.y<F.H-1):(e.x>0&&e.x<F.W-1));
        const k=Math.min(es.length,ri(1,2));
        for(let i=0;i<k;i++){ const e=es.splice(Math.floor(R()*es.length),1)[0]; F.windows.push(e); block(F,e); }
      });
    }
    function place(F,r,k,o={}){
      const all=cellsOf(r).filter(([x,y])=>free(F,x,y));
      const T={outer:([x,y])=>x===0||y===0||x===F.W-1||y===F.H-1, wall:([x,y])=>x===r.x||y===r.y||x===r.x+r.w-1||y===r.y+r.h-1, mid:([x,y])=>x>r.x&&y>r.y&&x<r.x+r.w-1&&y<r.y+r.h-1};
      const order=o.outer?['outer','wall']:o.wall?['wall']:o.mid?['mid']:[];
      let cs=[]; for(const t of order){ cs=all.filter(T[t]); if(cs.length) break; }
      if(!cs.length) cs=all; if(!cs.length) return null;
      const [x,y]=pick(cs); occ(F,x,y);
      const p={x,y,k,room:r.id,cozy:o.cozy||null,w:1,r:o.mid?0:rotFor(r,x,y)}; if(o.to!=null) p.to=o.to;
      F.props.push(p); return p;
    }
    function line(F,r,k,len,o={}){
      if(o.len0==null) o={...o,len0:len};
      if(len<1) return null;
      const inR=(x,y)=>x>=r.x&&y>=r.y&&x<r.x+r.w&&y<r.y+r.h, inner=(x,y)=>x>r.x&&y>r.y&&x<r.x+r.w-1&&y<r.y+r.h-1, c=[];
      for(let rot=0;rot<4;rot++) for(let y=r.y;y<r.y+r.h;y++) for(let x=r.x;x<r.x+r.w;x++){
        const cs=pcells({x,y,w:len,r:rot});
        if(!cs.every(([a,b])=>inR(a,b)&&(o.under||free(F,a,b)))) continue;
        if(o.mid){ if(rot>1||!cs.every(([a,b])=>inner(a,b))) continue; }
        else { const bk=BACK[rot]; if(!cs.every(([a,b])=>!inR(a+bk[0],b+bk[1]))) continue; }
        c.push([x,y,rot]);
      }
      if(!c.length){ if(len>1) return line(F,r,k,len-1,o); if(o.mid) return line(F,r,k,o.len0,{...o,mid:false}); return null; }
      const [x,y,rot]=pick(c), p={x,y,k,room:r.id,cozy:o.cozy||null,w:len,r:rot,under:!!o.under}; if(o.to!=null) p.to=o.to;
      if(!o.under) pcells(p).forEach(([a,b])=>occ(F,a,b));
      F.props.push(p); return p;
    }
    function near(F,r,x,y){ const cs=cellsOf(r).filter(([a,b])=>free(F,a,b)); if(!cs.length) return null; cs.sort((p,q)=>Math.hypot(p[0]-x,p[1]-y)-Math.hypot(q[0]-x,q[1]-y)); return cs[0]; }
    function tok(F,r,k,o={}){
      let c=o.at?[o.at.x,o.at.y]:null;
      if(!c){ if(o.nx!=null) c=near(F,r,o.nx,o.ny); else { const cs=cellsOf(r).filter(([a,b])=>free(F,a,b)); c=cs.length?pick(cs):null; } if(!c) return null; occ(F,c[0],c[1]); }
      const t={x:c[0],y:c[1],k,room:r.id,slot:o.slot||0,a:!!o.a}; F.tokens.push(t); return t;
    }
    function table(F,r,chairs,k='table',len=1){
      const t=len>1?line(F,r,k,len,{mid:1}):place(F,r,k,{mid:1}); if(!t) return null;
      const ns=[];
      pcells(t).forEach(([cx,cy])=>BACK.forEach(([dx,dy],bi)=>{ const a=cx+dx,b=cy+dy; if(a>=r.x&&b>=r.y&&a<r.x+r.w&&b<r.y+r.h&&free(F,a,b)&&covers(t,a,b)<0) ns.push([a,b,bi]); }));
      for(let i=0;i<chairs&&ns.length;i++){ const [a,b,bi]=ns.splice(Math.floor(R()*ns.length),1)[0]; if(!free(F,a,b)){ i--; continue; } occ(F,a,b); F.props.push({x:a,y:b,k:'chair',room:r.id,w:1,r:bi}); }
      return t;
    }
    function nearProp(F,r,anchor,k,cozy){ if(!anchor) return null; const c=near(F,r,anchor.x,anchor.y); if(!c) return null; occ(F,c[0],c[1]); const p={x:c[0],y:c[1],k,room:r.id,w:1,r:rotFor(r,c[0],c[1]),cozy:cozy||null}; F.props.push(p); return p; }

    /* ---- room kits ---- */
    function furnishMain(F,r){
      const h=place(F,r,'hearth',{outer:1});
      line(F,r,'rug',2,{mid:1,under:1,cozy:'Fluffy rug'});
      nearProp(F,r,h,'rocker');
      line(F,r,'couch',2,{cozy:'Couch cushions'});
      table(F,r,2);
      place(F,r,'chest',{wall:1,cozy:'Spare blanket'});
      place(F,r,'basket',{wall:1,cozy:'Knitted blankets'});
    }
    function furnishKitchen(F,r,extra){
      place(F,r,'stove',{outer:1});
      table(F,r,2,'prep',2);
      line(F,r,'kcounter',2);
      place(F,r,'larder',{wall:1,cozy:'Snikkety snacks'});
      place(F,r,'barrel',{wall:1});
      place(F,r,'sack',{wall:1});
      if(extra) place(F,r,'crate',{wall:1,cozy:extra});
    }
    function furnishPantry(F,r){
      place(F,r,'larder',{wall:1,cozy:'Snikkety snacks'}); place(F,r,'larder',{wall:1});
      place(F,r,'sack',{wall:1}); place(F,r,'barrel',{wall:1}); place(F,r,'crate',{wall:1,cozy:'Hot chocolate tin'});
    }
    function furnishBed(F,r,beds){
      const out=[]; for(let i=0;i<beds;i++){ const b=place(F,r,'bed',{wall:1,cozy:'Blanket + 2 pillows'}); if(b) out.push(b); }
      if(out[0]) nearProp(F,r,out[0],'stand');
      place(F,r,'chest',{wall:1,cozy:'Spare blanket'});
      if(ch(.6)) place(F,r,'wardrobe',{wall:1,cozy:'Warm socks & a bathrobe'});
      return out;
    }

    /* ---- buildings ---- */
    function gHouse(){
      const W=sz(ri(10,13),8), H=sz(ri(8,10),6), hb=Math.max(3,Math.round(H*.42)), hf=H-hb;
      const kw=clamp(Math.round(W*.45),4,W-4), pw=clamp(kw-1,2,3), BW=W-pw;
      const sx=Math.min(Math.round(BW/2)+ri(-1,1),W-kw-1), two=sx>=3&&BW-sx>=3;
      const rooms=[{x:0,y:hb,w:W-kw,h:hf,kind:'main'},{x:W-kw,y:hb,w:kw,h:hf,kind:'kitchen'},{x:W-pw,y:0,w:pw,h:hb,kind:'pantry'}];
      if(two) rooms.push({x:0,y:0,w:sx,h:hb,kind:'bed'},{x:sx,y:0,w:BW-sx,h:hb,kind:'bed'}); else rooms.push({x:0,y:0,w:BW,h:hb,kind:'bed'});
      if(ch(.5)) mir(rooms,W);
      const F=mkFloor('Ground floor',W,H,0,rooms);
      door(F,0,1); door(F,1,2); F.rooms.slice(3).forEach(r=>{ if(!door(F,0,r.id)) door(F,1,r.id); }); connect(F);
      const res=ri(1,6), allAwake=ch(.19), locked=ch(.55);
      front(F,F.rooms[0],locked); windows(F);
      furnishMain(F,F.rooms[0]); furnishKitchen(F,F.rooms[1]); furnishPantry(F,F.rooms[2]);
      const brs=F.rooms.slice(3), nb=Math.ceil(res/2), beds=[];
      brs.forEach((r,i)=>beds.push(...furnishBed(F,r,Math.max(1,Math.floor(nb/brs.length)+(i<nb%brs.length?1:0)))));
      for(let i=0;i<res;i++){
        if(allAwake) tok(F,ch(.6)?F.rooms[0]:pick(F.rooms),'awake',{a:1});
        else { const b=beds[Math.floor(i/2)]||beds[0]; if(b) F.tokens.push({x:b.x,y:b.y,k:'sleep',room:b.room,slot:i%2,a:false}); }
      }
      return {type:'house',title:'House',floors:[F],summary:`${res} resident${res>1?'s':''}, ${allAwake?'ALL AWAKE':'asleep'} · ${locked?'door locked':'unlocked'}`};
    }
    function gInn(){
      const W=sz(ri(16,19),10), H=sz(ri(11,13),8), hb=Math.max(3,Math.round(H*.38)), sw=2, pw=clamp(Math.round(W*.16),2,3), kw=W-sw-pw, mr=ch(.5);
      const g=[{x:0,y:hb,w:W,h:H-hb,kind:'tap'},{x:0,y:0,w:kw,h:hb,kind:'kitchen'},{x:kw,y:0,w:pw,h:hb,kind:'pantry'},{x:W-sw,y:0,w:sw,h:hb,kind:'stair'}];
      const u=[{x:W-sw,y:0,w:sw,h:hb,kind:'landing'},{x:0,y:hb,w:W,h:1,kind:'hall'}];
      const nB=clamp(Math.floor((W-sw)/4),1,3), nF=clamp(Math.floor(W/4),1,4), back=[], fr=[];
      let x=0; parts(W-sw,nB).forEach(w=>{ const r={x,y:0,w,h:hb,kind:'guest'}; u.push(r); back.push(r); x+=w; });
      x=0; parts(W,nF).forEach(w=>{ const r={x,y:hb+1,w,h:H-hb-1,kind:'guest'}; u.push(r); fr.push(r); x+=w; });
      const cw=kw+pw, chh=hb+ri(1,2);
      const cl=cw>=7?[{x:0,y:0,w:cw-3,h:chh,kind:'cellar'},{x:cw-3,y:0,w:3,h:chh,kind:'wine'}]:[{x:0,y:0,w:cw,h:chh,kind:'cellar'}];
      if(mr){ mir(g,W); mir(u,W); mir(cl,cw); }
      const G=mkFloor('Ground floor',W,H,0,g), U=mkFloor('Upstairs',W,H,1,u), K=mkFloor('Cellar',cw,chh,-1,cl);
      K.ox=mr?sw:0;
      door(G,0,1); door(G,1,2); door(G,0,3); connect(G);
      door(U,0,1); U.rooms.slice(2).forEach(r=>door(U,1,r.id));
      [back,fr].forEach(row=>row.forEach((r,i)=>{ if(i&&ch(.15)) door(U,row[i-1].id,r.id); }));
      connect(U,0);
      if(K.rooms.length>1) door(K,0,1);
      front(G,G.rooms[0],false); windows(G); windows(U);
      // stairs: stair hall up, landing down, kitchen down to the cellar
      const st=line(G,G.rooms[3],'stairs',Math.min(2,hb),{to:1});
      if(st){ const p={...st,room:0,to:0}; U.props.push(p); pcells(p).forEach(([a,b])=>occ(U,a,b)); }
      const ks=place(G,G.rooms[1],'stairs',{wall:1,to:2});
      if(ks){ const kx=ks.x-K.ox, ky=Math.min(ks.y,chh-1), r=roomAtGen(K,kx,ky)||K.rooms[0]; K.props.push({x:kx,y:ky,k:'stairs',w:1,r:ks.r,room:r.id,to:0}); occ(K,kx,ky); }
      // taproom
      const tap=G.rooms[0];
      const hh=place(G,tap,'hearth',{outer:1});
      nearProp(G,tap,hh,'toy','Stuffed owlbear toy');
      const bar=line(G,tap,'bar',Math.min(4,tap.w-2));
      if(bar){ const c=pcells(bar)[1]||pcells(bar)[0], bk=BACK[bar.r]; tok(G,tap,'barman',{nx:c[0]-bk[0],ny:c[1]-bk[1],a:1}); }
      line(G,tap,'bench',2);
      const tabs=[], nt=clamp(Math.floor(tap.w*tap.h/14),1,3); for(let i=0;i<nt;i++){ const t=table(G,tap,2); if(t) tabs.push(t); }
      const pat=ri(2,clamp(Math.floor(tap.w*tap.h/7),3,8));
      for(let i=0;i<pat;i++){ const t=tabs.length?tabs[i%tabs.length]:{x:tap.x+1,y:tap.y+1}; tok(G,tap,'awake',{nx:t.x,ny:t.y,a:1}); }
      place(G,tap,'barrel',{wall:1});
      furnishKitchen(G,G.rooms[1],'Hot water bottles'); furnishPantry(G,G.rooms[2]);
      // upstairs
      line(U,U.rooms[1],'rug',Math.min(5,W-2),{under:1});
      const gs=U.rooms.filter(r=>r.kind==='guest'), occN=Math.min(gs.length,ri(1,4)), od=shuffle([...gs]).slice(0,occN);
      gs.forEach(r=>{ r.dc=ri(1,10)+ri(1,10)+2; const b=furnishBed(U,r,1)[0]; if(b&&od.includes(r)) tok(U,r,'sleep',{at:b}); });
      // cellar
      const c0=K.rooms[0]; for(let i=0;i<4;i++) place(K,c0,'barrel',{wall:1});
      place(K,c0,'crate',{wall:1,cozy:'Spare bedding'}); place(K,c0,'crate',{wall:1}); place(K,c0,'sack',{wall:1}); place(K,c0,'sack',{wall:1});
      if(K.rooms[1]){ place(K,K.rooms[1],'rack',{wall:1}); place(K,K.rooms[1],'rack',{wall:1}); place(K,K.rooms[1],'barrel',{wall:1}); }
      return {type:'inn',title:'Hooting Owlbear Inn',floors:[G,U,K],summary:`Barman + ${pat} patrons in the taproom · ${occN} of ${gs.length} guest rooms asleep upstairs`};
    }
    const roomAtGen=(F,x,y)=>F.rooms.find(r=>x>=r.x&&x<r.x+r.w&&y>=r.y&&y<r.y+r.h);
    function gStore(){
      const W=sz(ri(12,15),8), H=sz(ri(8,10),6), hb=Math.max(3,Math.round(H*.45)), ow=3;
      const rooms=[{x:0,y:hb,w:W,h:H-hb,kind:'shop'},{x:0,y:0,w:W-ow,h:hb,kind:'store'},{x:W-ow,y:0,w:ow,h:hb,kind:'office'}];
      if(ch(.5)) mir(rooms,W);
      const F=mkFloor('Ground floor',W,H,0,rooms);
      door(F,0,1); if(ch(.5)) door(F,1,2); else door(F,0,2); connect(F);
      front(F,F.rooms[0],true); windows(F);
      const sh=F.rooms[0]; line(F,sh,'counter',3);
      for(let i=0;i<5;i++) place(F,sh,'shelf',{wall:1,cozy:i<2?'Winter gear':null});
      place(F,sh,'barrel',{wall:1}); place(F,sh,'basket',{wall:1,cozy:'Shiny mittens'});
      const st=F.rooms[1]; line(F,st,'sled',2,{cozy:'Big wooden sled'}); for(let i=0;i<3;i++) place(F,st,'crate',{wall:1,cozy:i===0?'Fur coats':null}); place(F,st,'sack',{wall:1});
      const of=F.rooms[2]; place(F,of,'desk',{wall:1}); place(F,of,'chair',{wall:1}); place(F,of,'chest',{wall:1,cozy:'Wool socks & mittens'});
      for(let i=0;i<3;i++) tok(F,pick(F.rooms),'cat',{a:1});
      return {type:'store',title:'General Store',floors:[F],summary:'Locked tight · This, That and It (three cats) on patrol'};
    }
    function gStable(){
      const W=sz(ri(14,17),9), H=sz(ri(8,10),6), sw=clamp(Math.round(W*.6),5,W-3), n=H>=9?3:2, hs=parts(H,n);
      const kinds=n===3?['feed','tack','pen']:['feed','pen'], rooms=[{x:0,y:0,w:sw,h:H,kind:'stalls'}];
      let y=0; hs.forEach((h,i)=>{ rooms.push({x:sw,y,w:W-sw,h,kind:kinds[i]}); y+=h; });
      if(ch(.5)) mir(rooms,W);
      const F=mkFloor('Ground floor',W,H,0,rooms);
      F.rooms.slice(1).forEach(r=>door(F,0,r.id)); connect(F);
      const locked=ch(.5); front(F,F.rooms[0],locked); windows(F);
      const sl=F.rooms[0], by=k=>F.rooms.find(r=>r.kind===k);
      const lad=place(F,sl,'ladder',{wall:1,to:1});
      const hz=ri(2,8); let horses=0;
      for(let i=0;i<hz;i++){ const s=place(F,sl,'stall',{wall:1}); if(s){ tok(F,sl,'horse',{at:s,a:1}); horses++; } }
      const pen=by('pen'), pigA=ch(.5);
      const bl=place(F,pen,'blanket',{mid:1,cozy:"Bodacious's thick blanket"}); if(bl) tok(F,pen,'pig',{at:bl,a:pigA});
      place(F,pen,'hay',{wall:1});
      const tk=by('tack'); if(tk){ place(F,tk,'saddle',{wall:1}); place(F,tk,'saddle',{wall:1}); place(F,tk,'chest',{wall:1,cozy:'Horse blankets'}); }
      const fd=by('feed'); for(let i=0;i<3;i++) place(F,fd,'hay',{wall:1,cozy:i===0?'Hay (itchy bedding)':null}); place(F,fd,'barrel',{wall:1,cozy:'Apples & carrots'});
      if(!tk) place(F,fd,'saddle',{wall:1});
      tok(F,sl,'dog',{nx:F.front.x,ny:Math.min(F.H-1,F.front.y),a:1});
      const hand=ch(.3);
      if(hand){ const r=tk||sl, t=tok(F,r,'hand',{a:1}); if(t) nearProp(F,r,t,'lantern'); }
      const U=mkFloor('Hay loft',W,H,1,[{x:0,y:0,w:W,h:H,kind:'loft'}]); windows(U);
      if(lad){ U.props.push({x:lad.x,y:lad.y,k:'ladder',w:1,r:lad.r,room:0,to:0}); occ(U,lad.x,lad.y); }
      for(let i=0;i<8;i++) place(U,U.rooms[0],'hay',{wall:1,cozy:i<2?'Loose hay':null});
      return {type:'stable',title:'The Stable',floors:[F,U],summary:`${locked?'Locked':'Unlocked'} · ${horses} horses & mules · Bodacious ${pigA?'is AWAKE':'is snoring'}${hand?' · stablehand working late':' · dark inside'}`};
    }
    const GEN={house:gHouse,inn:gInn,store:gStore,stable:gStable};
    return GEN[type]();
  }

  root.ThornlingsMapGenerator = {generateBuilding, mul, clamp, pcells, covers, bbox, rotFor, edgeList, cellsOf};
})(globalThis);
