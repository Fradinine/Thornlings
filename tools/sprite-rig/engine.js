/* SpriteRig engine: a 3D rig of smooth shapes rendered to pixel-art sprites.
   Works in the browser (window.SpriteRig) and in Node (module.exports).
   Everything is driven by one JSON "spec": { character, view, animations }. */
(function (root) {
'use strict';
const D2R = Math.PI / 180;

/* ---------------- math ---------------- */
function m3(a, b) { const r = new Array(9); for (let i = 0; i < 3; i++) for (let j = 0; j < 3; j++) r[i*3+j] = a[i*3]*b[j] + a[i*3+1]*b[3+j] + a[i*3+2]*b[6+j]; return r; }
function mv(m, v) { return [m[0]*v[0]+m[1]*v[1]+m[2]*v[2], m[3]*v[0]+m[4]*v[1]+m[5]*v[2], m[6]*v[0]+m[7]*v[1]+m[8]*v[2]]; }
function tr(m) { return [m[0],m[3],m[6],m[1],m[4],m[7],m[2],m[5],m[8]]; }
function rotM(rx, ry, rz) { // R = Ry * Rx * Rz
  const cx = Math.cos(rx*D2R), sx = Math.sin(rx*D2R), cy = Math.cos(ry*D2R), sy = Math.sin(ry*D2R), cz = Math.cos(rz*D2R), sz = Math.sin(rz*D2R);
  return m3(m3([cy,0,sy, 0,1,0, -sy,0,cy], [1,0,0, 0,cx,-sx, 0,sx,cx]), [cz,-sz,0, sz,cz,0, 0,0,1]);
}
const add3 = (a, b) => [a[0]+b[0], a[1]+b[1], a[2]+b[2]];
const sub3 = (a, b) => [a[0]-b[0], a[1]-b[1], a[2]-b[2]];
const dot3 = (a, b) => a[0]*b[0] + a[1]*b[1] + a[2]*b[2];
const len3 = a => Math.sqrt(dot3(a, a));
const sc3 = (a, s) => [a[0]*s, a[1]*s, a[2]*s];
const norm3 = a => sc3(a, 1 / (len3(a) || 1));
const clamp = (v, a, b) => Math.max(a, Math.min(b, v));
const smin = (a, b, k) => { const h = Math.max(k - Math.abs(a - b), 0) / k; return Math.min(a, b) - h*h*k*0.25; };

/* ---------------- colour ---------------- */
function hex2rgb(h) { h = String(h || '#888').replace('#', ''); if (h.length === 3) h = h.split('').map(c => c + c).join(''); const n = parseInt(h, 16) || 0; return [(n>>16)&255, (n>>8)&255, n&255]; }
function rgb2hex(c) { return '#' + c.map(v => v.toString(16).padStart(2, '0')).join(''); }
function rgb2hsl([r, g, b]) { r/=255; g/=255; b/=255; const mx = Math.max(r,g,b), mn = Math.min(r,g,b); let h = 0, s = 0; const l = (mx+mn)/2, d = mx-mn;
  if (d) { s = l > .5 ? d/(2-mx-mn) : d/(mx+mn); h = mx === r ? (g-b)/d + (g<b?6:0) : mx === g ? (b-r)/d + 2 : (r-g)/d + 4; h *= 60; } return [h, s, l]; }
function hsl2rgb([h, s, l]) { h = (((h % 360) + 360) % 360) / 360; if (!s) { const v = Math.round(l*255); return [v,v,v]; }
  const f = (p, q, t) => { t = (t + 1) % 1; return t < 1/6 ? p + (q-p)*6*t : t < .5 ? q : t < 2/3 ? p + (q-p)*(2/3-t)*6 : p; };
  const q = l < .5 ? l*(1+s) : l + s - l*s, p = 2*l - q; return [f(p,q,h+1/3), f(p,q,h), f(p,q,h-1/3)].map(v => Math.round(v*255)); }
function hueToward(h, tg, amt) { const d = ((tg - h + 540) % 360) - 180; return h + clamp(d, -amt, amt); }
function mixRGB(a, b, t) { return a.map((v, i) => Math.round(v + (b[i] - v) * t)); }
/* 4-step pixel-art ramp with hue shifting: [highlight, base, shade, deep] */
function ramp(hex) { const [h, s, l] = rgb2hsl(hex2rgb(hex)); const cl = v => clamp(v, .03, .97);
  return [hsl2rgb([hueToward(h,55,7), s*.95, cl(l+.11)]), hsl2rgb([h,s,l]),
          hsl2rgb([hueToward(h,250,7), s*.9, cl(l-.12)]), hsl2rgb([hueToward(h,260,14), s*.75, cl(l-.25)])]; }

/* ---------------- SDF shapes (local space) ---------------- */
function sdEll(x, y, z, c, r) { const px = (x-c[0])/r[0], py = (y-c[1])/r[1], pz = (z-c[2])/r[2];
  const k0 = Math.sqrt(px*px+py*py+pz*pz), qx = px/r[0], qy = py/r[1], qz = pz/r[2], k1 = Math.sqrt(qx*qx+qy*qy+qz*qz); return k1 ? k0*(k0-1)/k1 : -Math.min(r[0],r[1],r[2]); }
function prepRC(p) { p.ba = sub3(p.b, p.a); p.l2 = dot3(p.ba, p.ba) || 1e-6; p.rr = p.r1 - p.r2; p.a2 = p.l2 - p.rr*p.rr; p.il2 = 1/p.l2; }
function sdRC(p, x, y, z) { // round cone (iq)
  const pa = [x-p.a[0], y-p.a[1], z-p.a[2]], ba = p.ba, l2 = p.l2, rr = p.rr, a2 = p.a2, il2 = p.il2;
  const yy = dot3(pa, ba), zz = yy - l2; const v = [pa[0]*l2 - ba[0]*yy, pa[1]*l2 - ba[1]*yy, pa[2]*l2 - ba[2]*yy];
  const x2 = dot3(v, v), y2 = yy*yy*l2, z2 = zz*zz*l2, k = Math.sign(rr)*rr*rr*x2;
  if (Math.sign(zz)*a2*z2 > k) return Math.sqrt(x2+z2)*il2 - p.r2;
  if (Math.sign(yy)*a2*y2 < k) return Math.sqrt(x2+y2)*il2 - p.r1;
  return (Math.sqrt(x2*a2*il2) + yy*rr)*il2 - p.r1; }
function sdBox(x, y, z, c, b, r) { const qx = Math.abs(x-c[0])-b[0], qy = Math.abs(y-c[1])-b[1], qz = Math.abs(z-c[2])-b[2];
  const ox = Math.max(qx,0), oy = Math.max(qy,0), oz = Math.max(qz,0); return Math.sqrt(ox*ox+oy*oy+oz*oz) + Math.min(Math.max(qx,qy,qz),0) - r; }
function sdCone(p, x, y, z) { // capped cone (iq), a/b centres, ra/rb radii
  const a = p.a, b = p.b, rba = p.rb - p.ra, bav = sub3(b, a), baba = dot3(bav, bav), pav = [x-a[0], y-a[1], z-a[2]];
  const papa = dot3(pav, pav), paba = dot3(pav, bav) / baba, xx = Math.sqrt(Math.max(0, papa - paba*paba*baba));
  const cax = Math.max(0, xx - (paba < .5 ? p.ra : p.rb)), cay = Math.abs(paba - .5) - .5, k = rba*rba + baba;
  const f = clamp((rba*(xx - p.ra) + paba*baba) / k, 0, 1), cbx = xx - p.ra - f*rba, cby = paba - f;
  const s = (cbx < 0 && cay < 0) ? -1 : 1; return s*Math.sqrt(Math.min(cax*cax + cay*cay*baba, cbx*cbx + cby*cby*baba)); }
function sdf(p, x, y, z) {
  let zs = 1; if (p.zs) { zs = p.zs; z /= zs; }
  let d;
  switch (p.shape) {
    case 'sph': { const dx = x-p.c[0], dy = y-p.c[1], dz = z-p.c[2]; d = Math.sqrt(dx*dx+dy*dy+dz*dz) - p.r; break; }
    case 'ell': d = sdEll(x, y, z, p.c, p.r); break;
    case 'cap': d = sdRC(p, x, y, z); break;
    case 'box': d = sdBox(x, y, z, p.c, p.b, p.rad || 0); break;
    case 'cone': d = sdCone(p, x, y, z); break;
    default: d = 1e9;
  }
  if (p.cutFront) { const q = p.cutFront; const cut = Math.max(q.z - z, y - (q.y + q.s*x)); d = Math.max(d, -cut); }
  if (p.minY != null) d = Math.max(d, p.minY - y);
  if (p.maxY != null) d = Math.max(d, y - p.maxY);
  if (p.minZ != null) d = Math.max(d, p.minZ - z);
  if (p.gap) { const g = p.gap, gw = g.w + Math.max(0, -y)*g.s; d = Math.max(d, -Math.max(Math.abs(x) - gw, -z)); }
  return d * Math.min(1, zs);
}
function prepShape(p) {
  if (p.shape === 'cap') prepRC(p);
  let c, r;
  switch (p.shape) {
    case 'sph': c = p.c; r = p.r; break;
    case 'ell': c = p.c; r = Math.max(...p.r); break;
    case 'box': c = p.c; r = len3(p.b) + (p.rad || 0); break;
    case 'cap': c = sc3(add3(p.a, p.b), .5); r = len3(p.ba)/2 + Math.max(p.r1, p.r2); break;
    case 'cone': c = sc3(add3(p.a, p.b), .5); r = len3(sub3(p.b, p.a))/2 + Math.max(p.ra, p.rb); break;
    default: c = [0,0,0]; r = 0;
  }
  p.bc = c; p.br = r + .5; return p;
}

/* ---------------- skeleton ---------------- */
const JOINTS = ['pelvis','chest','neck','head','shR','elR','wrR','shL','elL','wrL','hipR','knR','anR','hipL','knL','anL','skirt'];
function skeleton(c) {
  const b = c.body, H = b.height, fem = b.build === 'fem', sw = b.shoulders * (fem ? .92 : 1.06), hw = fem ? 1.1 : 1, tH = H*(b.torso||1), lH = H*(b.legs||1), aH = H*(b.arms||1);
  const J = [], idx = {}; const add = (n, p, o) => { idx[n] = J.length; J.push({ n, p: p ? idx[p] : -1, o }); };
  add('pelvis', null, [0, 28*lH + 3*H, 0]); add('chest', 'pelvis', [0, 2*tH, 0]); add('neck', 'chest', [0, 14*tH, 0]); add('head', 'neck', [0, 2.5*tH, 0]);
  for (const [s, sg] of [['R', -1], ['L', 1]]) {
    add('sh'+s, 'chest', [sg*6.3*sw, 12.3*tH, 0]); add('el'+s, 'sh'+s, [0, -9.5*aH, 0]); add('wr'+s, 'el'+s, [0, -8.4*aH, 0]);
    add('hip'+s, 'pelvis', [sg*3.5*hw, -1.5*lH, 0]); add('kn'+s, 'hip'+s, [0, -13.5*lH, 0]); add('an'+s, 'kn'+s, [0, -13*lH, 0]);
  }
  add('skirt', 'pelvis', [0, 1*tH, 0]);
  return J;
}
function solve(J, pose, yaw) {
  const W = [], out = {}, G = { R: rotM(0, yaw, 0), t: [0, 0, 0] };
  J.forEach((j, i) => {
    const P = j.p < 0 ? G : W[j.p]; let o = j.o;
    if (j.n === 'pelvis') o = add3(o, pose.root || [0,0,0]);
    const a = pose.j[j.n] || [0,0,0];
    const w = { R: m3(P.R, rotM(a[0], a[1], a[2])), t: add3(mv(P.R, o), P.t) };
    W[i] = w; out[j.n] = w;
  });
  return out;
}

/* ---------------- character → shapes ---------------- */
function buildShapes(c, sec) {
  const S = []; const b = c.body, fem = b.build === 'fem', hs = b.head * 1.12, th = b.limbs, H = b.height, tH = H*(b.torso||1), lH = H*(b.legs||1), aH = H*(b.arms||1), es = b.eyes || 1;
  const sw = b.shoulders * (fem ? .92 : 1.06), hw = fem ? 1.1 : 1, add = o => { S.push(o); return o; };
  const hairStyle = c.hair.style, outer = c.outer.style;
  /* head + face */
  const ey = 4.75*hs, ex = 1.7*hs, stub = c.facial.style === 'stubble';
  const X = sec.expr;
  const faceHi = (x, y, z) => { /* expression-driven face for close-up portraits (units of head scale) */
    if (z < 1.6*hs) return 'skin'; const u = x/hs, v = y/hs, au = Math.abs(u), side = u < 0 ? -1 : 1;
    const E = X.eye, B = X.brow, Mo = X.mouth, eyY = 4.6, eyX = 1.78, fs = X.featureScale || 1.25, ew = 1.0*fs*Math.sqrt(es);
    const t = (au - eyX) / ew; /* -1 inner corner, +1 outer corner */
    const dy = v - eyY - .12*t;
    const top = .6*fs*E.open*Math.sqrt(es), bot = .5*fs*E.open*(1 - (E.smile || 0))*Math.sqrt(es);
    if (Math.abs(t) < 1) { const w = 1 - t*t, ht = top*Math.sqrt(w), hb = bot*Math.sqrt(w);
      if (dy < ht + .2 && dy > -hb) {
        if (dy > ht - .16 || (t > .55 && dy > ht - .3)) return 'lid';
        const ix = au - (eyX + side*(E.look ? E.look[0] : 0)*0 + (E.look ? E.look[0]*side : 0)), iy = v - eyY - (E.look ? E.look[1] : 0), ir = (E.small ? .34 : .5)*fs*Math.sqrt(es);
        const id = Math.sqrt(ix*ix + iy*iy);
        if (Math.hypot(ix + .16, iy - .18) < .13*Math.sqrt(es) + .03) return 'shine';
        if (id < ir*.48) return 'pupil'; if (id < ir) return id > ir*.82 ? 'irisrim' : 'iris';
        return dy < -hb + .14 ? 'eyeshade' : 'eyewhite'; }
      if (dy <= -hb && dy > -hb - .14 && Math.abs(t) < .8) return 'lidlow'; }
    /* brows */
    const bt = (au - eyX) / (1.2*fs);
    if (Math.abs(bt) < 1) { const yb = eyY + 1.25*fs + (B.raise || 0) + (B.tilt || 0)*bt*.6 - .25*bt*bt, th = .26 - .09*bt;
      if (Math.abs(v - yb) < th) return 'brow'; }
    /* nose */
    if (Math.hypot(au - .36, v - 3.05) < .16) return 'nostril';
    /* mouth */
    const mw = 1.1*(Mo.width || 1), m = u / mw, my = 2.05;
    if (Mo.round) { if (Math.hypot(u/.5, (v - (my - .15))/(.32 + .5*Mo.open)) < 1) return Math.hypot(u/.5, (v - (my - .15))/(.32 + .5*Mo.open)) > .78 ? 'mouthline' : 'mouthin'; }
    else if (Math.abs(m) < 1) { const base = my + (Mo.curve || 0)*(m*m - .35), q = 1 - m*m, up = base + (Mo.open || 0)*.22*q, lo = base - (Mo.open || 0)*.62*q;
      if (Mo.open > .05 && v < up && v > lo) return (v > up - .24 && Mo.teeth !== false && Math.abs(m) < .8) ? 'teeth' : 'mouthin';
      if (Math.abs(v - base) < .1 + (Mo.open > .05 ? 0 : .02) && (Mo.open <= .05 || Math.abs(m) > .85)) return 'mouthline';
      if (v < lo - .1 && v > lo - .34 && Math.abs(m) < .55) return 'lip'; }
    if (X.blush && Math.hypot((au - 2.1)/.75, (v - 3.3)/.3) < 1) return 'blush';
    if (stub && v < 3.0 && au < 3.7) return 'stubble';
    return 'skin';
  };
  const face = X ? faceHi : (x, y, z) => {
    if (z < 1.6*hs) return 'skin'; const ax = Math.abs(x);
    const exx = ax - ex, eyy = y - ey;
    if (Math.abs(exx) < .66*hs*es && Math.abs(eyy) < .7*hs*es) return (es > 1.25 && eyy > .1*hs*es && exx < -.05*hs) ? 'shine' : 'eye';
    if (b.blush && Math.abs(exx - .3*hs) < .9*hs && eyy < -1.0*hs*es && eyy > -1.0*hs*es - 1.0*hs) return 'blush';
    if (Math.abs(ax-ex) < 1.05*hs && y > ey + (.3 + .7*es)*hs && y < ey + (1.05 + .7*es)*hs) return 'brow';
    if (ax < .95*hs/Math.sqrt(es) && y > 1.55*hs && y < 2.25*hs && z > 2.6*hs) return 'mouth';
    if (stub && y < 3.0*hs && ax < 3.7*hs) return 'stubble';
    return 'skin';
  };
  add({ j:'head', shape:'ell', c:[0,4.6*hs,0], r:[4.2*hs,4.9*hs,4.4*hs], g:'head', k:1.4, mf:face });
  add({ j:'head', shape:'ell', c:[0,2.5*hs,1.1*hs], r:[3.2*hs,2.6*hs,3.3*hs], g:'head', mf:face });
  add({ j:'head', shape:'sph', c:[0,3.4*hs,4.45*hs], r:.85*hs, g:'head', mat:'skin' });
  for (const sg of [-1, 1]) add({ j:'head', shape:'ell', c:[sg*4.1*hs,4.2*hs,0], r:[.7*hs,1.2*hs,.9*hs], g:'head', mat:'skin' });
  add({ j:'neck', shape:'cap', a:[0,-.5,0], b:[0,3,0], r1:1.75*th, r2:1.55*th, g:'torso', mat:'skin' });
  /* hair */
  if (hairStyle !== 'none') {
    const longish = hairStyle === 'long' || hairStyle === 'braid';
    add({ j:'head', shape:'ell', c:[0,5.1*hs,-.25*hs], r:[4.75*hs,5.5*hs,4.95*hs], cutFront:{ z:1.0*hs, y:6.6*hs, s: longish ? .32 : .15 },
          minY: (hairStyle === 'short' || hairStyle === 'messy') ? 3.0*hs : null, g:'hair', k:1, mat:'hair' });
    if (hairStyle === 'messy') for (const q of [[2,9.8,1],[-1.8,9.9,.2],[0,10.2,-1.6],[-1,9.4,2.6],[2.4,8.6,-2.4]])
      add({ j:'head', shape:'sph', c:sc3(q, hs), r:1.6*hs, g:'hair', mat:'hair' });
    if (longish) {
      const end = hairStyle === 'long' ? -7.5 : -2.5;
      add({ j:'head', shape:'cap', a:[0,4*hs,-2.6*hs], b:[0,end*hs,-3.1*hs], r1:4.4*hs, r2:3.7*hs, g:'hair', mat:'hair' });
      const sides = hairStyle === 'long' ? [-1, 1] : [1];
      for (const sg of sides) add({ j:'head', shape:'cap', a:[sg*4.2*hs,4.6*hs,.3*hs], b:[sg*4.5*hs,(end+2)*hs,-.4*hs], r1:1.5*hs, r2:1.25*hs, g:'hair', mat:'hair' });
    }
    if (hairStyle === 'braid') { // braid hangs over the character's right shoulder (screen left when facing you)
      const base = [[-3.3,13.6,1.6],[-3.9,11.6,3.3],[-3.8,9.5,4.4],[-3.5,7.4,4.5],[-3.2,5.4,4.3],[-3.0,3.6,4.1]].map(p => [p[0], p[1]*tH, p[2]]);
      const pts = []; for (let i = 0; i < base.length - 1; i++) { const a = base[i], bb = base[i+1], L = len3(sub3(bb, a)), n = Math.max(1, Math.round(L / 1.15));
        for (let k = 0; k < n; k++) pts.push(add3(a, sc3(sub3(bb, a), k/n))); }
      pts.push(base[base.length-1]);
      pts.forEach((p, i) => { const f = Math.pow(i / pts.length, 1.3), q = [p[0] + (i%2 ? .35 : -.35) + sec.braid[0]*f, p[1], p[2] + sec.braid[1]*f];
        add({ j:'chest', shape:'sph', c:q, r:1.2 - .35*i/pts.length, g:'braid', k:.6, mat:'hair', alt: i % 2 }); });
      const e = pts[pts.length-1], eo = [e[0] + sec.braid[0], e[1] - 1.0, e[2] + sec.braid[1]];
      add({ j:'chest', shape:'sph', c:eo, r:.75, g:'braid', mat:'tie' });
      add({ j:'chest', shape:'cap', a:[eo[0], eo[1]-.6, eo[2]], b:[eo[0]+.2, eo[1]-2.2, eo[2]+.2], r1:.85, r2:.45, g:'braid', mat:'hair' });
    }
  }
  if (c.facial.style === 'beard') {
    add({ j:'head', shape:'ell', c:[0,1.9*hs,1.6*hs], r:[3.7*hs,3.0*hs,3.1*hs], maxY:3.3*hs, minZ:-1*hs, g:'beard', k:.6, mat:'beard' });
    add({ j:'head', shape:'ell', c:[0,2.6*hs,4.1*hs], r:[1.7*hs,.5*hs,.7*hs], g:'beard', mat:'beard' });
  }
  if (c.hat.on) {
    add({ j:'head', shape:'ell', c:[0,6.0*hs,-.2*hs], r:[5.05*hs,3.8*hs,5.25*hs], minY:5.4*hs, g:'hat', k:.5, mat:'hat' });
    add({ j:'head', shape:'box', c:[0,5.6*hs,5.1*hs], b:[3.0*hs,.25,1.9*hs], rad:.3, g:'hat', mat:'hat' });
  }
  if (c.horns.on) for (const sg of [-1, 1]) {
    const a = [sg*2.6*hs,8.0*hs,1.2*hs], m = [sg*4.4*hs,10.2*hs,.6*hs], t = [sg*4.0*hs,12.4*hs,1.0*hs];
    add({ j:'head', shape:'cap', a, b:m, r1:1.05*hs, r2:.7*hs, g:'horn'+sg, k:.6, mat:'horn' });
    add({ j:'head', shape:'cap', a:m, b:t, r1:.7*hs, r2:.2*hs, g:'horn'+sg, mat:'horn' });
  }
  /* torso */
  const neckFn = (x, y, z) => { if (z < 1.0) return false; const ax = Math.abs(x);
    if (c.top.neck === 'scoop') return ax < 2.5 && y > 12.0*tH; if (c.top.neck === 'collar') return ax < (y - 10.6*tH)*.9; return false; };
  const torso = (x, y, z) => { if (neckFn(x, y, z)) return 'skin'; if (outer === 'none') return 'top';
    const gap = 1.3 + Math.max(0, y - 8.5*tH)*.45; if (z > 1.0 && Math.abs(x) < gap) return 'top';
    if (z > .8 && Math.abs(x) < gap + .7) return 'outer2'; return 'outer'; };
  add({ j:'chest', shape:'box', c:[0,9.4*tH,0], b:[5.0*sw,3.9*tH,2.5], rad:1.8, g:'torso', k:1.2, mf:torso });
  add({ j:'chest', shape:'ell', c:[0,3.6*tH,0], r:[4.3*(fem?.92:1),4.6*tH,3.4], g:'torso', mf:torso });
  if (fem) for (const sg of [-1, 1]) add({ j:'chest', shape:'sph', c:[sg*1.8,9.2*tH,2.5], r:1.55, g:'torso', mf:torso });
  const pelvisMat = c.lower.style === 'dress' ? 'dress' : 'pants';
  add({ j:'pelvis', shape:'ell', c:[0,-.6,0], r:[4.5*hw,3.4,3.4], g:'hips', k:1.2,
        mf:(x, y, z) => (c.belt.on && y > .9 && y < 2.3) ? (Math.abs(x) < .65 && z > 1.5 ? 'buckle' : 'belt') : pelvisMat });
  /* coat hem / long coat / dress */
  const edge = (x, y, z) => (z > .5 && Math.abs(x) < 1.3 + Math.max(0, -y)*.14 + .7) ? 'outer2' : 'outer';
  if (outer === 'jacket') add({ j:'skirt', shape:'cone', a:[0,1.2,0], b:[0,-5.2*tH,0], ra:4.9*hw, rb:5.3*hw, zs:.72, gap:{ w:1.3, s:.15 }, g:'coat', k:.6, mf:edge });
  if (outer === 'longcoat') add({ j:'skirt', shape:'cone', a:[0,1.2,0], b:[0,-18*lH,0], ra:4.9*hw, rb:6.8*hw, zs:.72, gap:{ w:1.2, s:.14 }, g:'coat', k:.6, mf:edge });
  if (c.lower.style === 'dress') add({ j:'skirt', shape:'cone', a:[0,1.2,0], b:[0,-27.5*lH,0], ra:4.4*hw, rb:7.6*hw, zs:.8, g:'dress', mat:'dress' });
  /* arms + legs */
  const sleeve = outer !== 'none' ? 'outer' : 'top';
  for (const s of ['R', 'L']) {
    add({ j:'sh'+s, shape:'cap', a:[0,0,0], b:[0,-9.5*aH,0], r1:2.1*th*(fem?.9:1), r2:1.75*th*(fem?.9:1), g:'torso', mat:sleeve });
    add({ j:'el'+s, shape:'cap', a:[0,0,0], b:[0,-8.3*aH,0], r1:1.75*th*(fem?.9:1), r2:1.4*th*(fem?.9:1), g:'fore'+s, k:.7,
          mf:(x, y) => y < -7.0*aH ? (outer !== 'none' ? 'outer2' : 'top') : sleeve });
    add({ j:'wr'+s, shape:'ell', c:[0,-1.3,.2], r:[1.15*th,1.55,.9*th], g:'fore'+s, mat:'skin' });
    add({ j:'hip'+s, shape:'cap', a:[0,0,0], b:[0,-13.5*lH,0], r1:2.75*th*(fem?1.05:1), r2:2.05*th, g:'hips', mat:pelvisMat });
    add({ j:'kn'+s, shape:'cap', a:[0,0,0], b:[0,-13*lH,0], r1:2.05*th, r2:1.65*th, g:'leg'+s, k:.8,
          mf:(x, y) => y < -8.6*lH ? 'boots' : pelvisMat });
    add({ j:'an'+s, shape:'box', c:[0,-1.55,1.1], b:[1.35*th,1.0,2.4], rad:.6, g:'leg'+s, mf:(x, y) => y < -2.35 ? 'sole' : 'boots' });
  }
  /* extra shapes from the spec: props, pouches, scarves, weapons... */
  (c.extras || []).forEach((e, i) => { const o = Object.assign({}, e); o.j = e.joint || e.j || 'chest'; o.g = e.group || ('x' + i); o.mat = e.mat || ('x' + i); o.extraColor = e.color; add(o); });
  S.forEach(prepShape);
  return S;
}

/* ---------------- animation ---------------- */
function mirrorKey(k, t) { const sw = n => n.endsWith('R') ? n.slice(0,-1) + 'L' : n.endsWith('L') ? n.slice(0,-1) + 'R' : n;
  const j = {}; for (const n in k.j) { const a = k.j[n]; j[sw(n)] = [a[0], -a[1], -a[2]]; }
  return { t, root: [-(k.root||[0,0,0])[0], (k.root||[0,0,0])[1], (k.root||[0,0,0])[2]], j }; }
function cycle(c, p) { return [c, p, mirrorKey(c, .5), mirrorKey(p, .75)]; }
const ANIMS = {
  hop: { fps: 12, frames: 8, loop: true, style: 'bouncy', keys: cycle(
    { t: 0, root: [0,-1.2,0], squash: .82, j: { hipR:[-12,0,0], knR:[22,0,0], anR:[-8,0,0], hipL:[10,0,0], knL:[24,0,0], anL:[-30,0,0], shR:[10,0,-35], shL:[-10,0,35], elR:[-20,0,0], elL:[-20,0,0], chest:[8,-6,0], head:[4,0,0] } },
    { t: .25, root: [0,3.2,0], squash: 1.12, j: { hipR:[-28,0,0], knR:[12,0,0], hipL:[18,0,0], knL:[40,0,0], anL:[-15,0,0], shR:[25,0,-12], shL:[-30,0,12], elR:[-30,0,0], elL:[-40,0,0], chest:[-2,0,0], head:[-4,0,0] } }) },
  cheer: { fps: 8, frames: 6, loop: true, style: 'bouncy', keys: [
    { t: 0, root: [0,0,0], squash: 1.06, j: { shR:[-10,0,-150], shL:[-10,0,150], elR:[-20,0,0], elL:[-20,0,0], head:[-6,0,0] } },
    { t: .5, root: [0,-1,0], squash: .88, j: { shR:[0,0,-120], shL:[0,0,120], elR:[-50,0,0], elL:[-50,0,0], knR:[18,0,0], knL:[18,0,0], hipR:[-10,0,0], hipL:[-10,0,0], head:[6,0,8], chest:[6,0,0] } } ] },
  bounce: { fps: 6, frames: 4, loop: true, style: 'bouncy', keys: [
    { t: 0, root: [0,0,0], squash: 1.04, j: { shR:[0,0,-8], shL:[0,0,8], elR:[-15,0,0], elL:[-15,0,0] } },
    { t: .5, root: [0,-.6,0], squash: .93, j: { shR:[0,0,-14], shL:[0,0,14], elR:[-25,0,0], elL:[-25,0,0], head:[3,0,5], knR:[8,0,0], knL:[8,0,0], hipR:[-4,0,0], hipL:[-4,0,0] } } ] },
  idle: { fps: 4, frames: 4, loop: true, keys: [
    { t: 0, root: [0,0,0], j: { shR:[2,0,-5], shL:[2,0,5], elR:[-8,0,0], elL:[-8,0,0] } },
    { t: .5, root: [0,-.4,0], j: { chest:[2,0,0], head:[-2,0,0], shR:[4,0,-7], shL:[4,0,7], elR:[-12,0,0], elL:[-12,0,0] } } ] },
  walk: { fps: 10, frames: 8, loop: true, keys: cycle(
    { t: 0, root: [0,-1.4,0], j: { hipR:[-24,0,0], knR:[6,0,0], anR:[16,0,0], hipL:[20,0,0], knL:[14,0,0], anL:[-8,0,0],
      shR:[18,0,-4], elR:[-8,0,0], shL:[-20,0,4], elL:[-22,0,0], chest:[3,-7,0], pelvis:[0,6,0] } },
    { t: .25, root: [0,.3,0], j: { hipR:[2,0,0], knR:[3,0,0], anR:[-2,0,0], hipL:[-8,0,0], knL:[42,0,0], anL:[-12,0,0],
      shR:[0,0,-4], elR:[-12,0,0], shL:[0,0,4], elL:[-12,0,0], chest:[3,0,0] } }) },
  run: { fps: 12, frames: 8, loop: true, keys: cycle(
    { t: 0, root: [0,-2.6,0], j: { hipR:[-45,0,0], knR:[22,0,0], anR:[18,0,0], hipL:[32,0,0], knL:[48,0,0], anL:[-10,0,0],
      shR:[40,0,-6], elR:[-70,0,0], shL:[-45,0,6], elL:[-80,0,0], chest:[12,-10,0], pelvis:[0,8,0], head:[-8,0,0] } },
    { t: .25, root: [0,1.4,0], j: { hipR:[8,0,0], knR:[18,0,0], hipL:[-22,0,0], knL:[95,0,0], anL:[-15,0,0],
      shR:[5,0,-6], elR:[-75,0,0], shL:[-5,0,6], elL:[-75,0,0], chest:[12,0,0], head:[-8,0,0] } }) },
  attack: { fps: 12, frames: 6, loop: false, keys: [
    { t: 0, root: [0,-.5,0], j: { hipR:[-12,0,0], hipL:[14,0,0], knL:[8,0,0], shR:[5,0,-6], shL:[-10,0,8], elR:[-30,0,0], elL:[-40,0,0] } },
    { t: .35, root: [0,-.8,-.5], j: { hipR:[-12,0,0], hipL:[16,0,0], knL:[12,0,0], chest:[-4,-28,0], pelvis:[0,-8,0], shR:[35,0,-15], elR:[-100,0,0], shL:[-30,0,10], elL:[-60,0,0] } },
    { t: .6, root: [0,-1.2,1.2], j: { hipR:[-22,0,0], knR:[12,0,0], hipL:[18,0,0], knL:[6,0,0], chest:[10,28,0], pelvis:[0,10,0], shR:[-88,0,-4], elR:[-4,0,0], shL:[15,0,12], elL:[-50,0,0], head:[4,-10,0] } },
    { t: 1, root: [0,-.5,0], j: { hipR:[-12,0,0], hipL:[14,0,0], knL:[8,0,0], chest:[2,6,0], shR:[-10,0,-6], elR:[-35,0,0], shL:[-6,0,8], elL:[-40,0,0] } } ] },
  hurt: { fps: 10, frames: 4, loop: false, keys: [
    { t: 0, root: [0,0,0], j: {} },
    { t: .3, root: [0,-.8,-1.4], j: { chest:[-16,6,0], head:[-14,0,4], shR:[-25,0,-28], shL:[-25,0,28], elR:[-30,0,0], elL:[-30,0,0], knR:[12,0,0], knL:[12,0,0], hipR:[-8,0,0], hipL:[-6,0,0] } },
    { t: 1, root: [0,-.3,-.6], j: { chest:[-6,0,0], head:[-4,0,0], shR:[-5,0,-10], shL:[-5,0,10], elR:[-15,0,0], elL:[-15,0,0], knR:[4,0,0], knL:[4,0,0] } } ] },
};
function poseAt(anim, t) {
  const K = (anim.keys || []).slice().sort((a, b) => a.t - b.t); if (!K.length) return { root:[0,0,0], j:{} };
  const n = K.length, loop = !!anim.loop; t = loop ? ((t % 1) + 1) % 1 : clamp(t, 0, 1);
  let i = loop ? n - 1 : 0; for (let k = 0; k < n; k++) if (K[k].t <= t) i = k;
  if (!loop && t <= K[0].t) return copyKey(K[0]); if (n === 1) return copyKey(K[0]);
  let i1 = i + 1, span;
  if (i1 >= n) { if (!loop) return copyKey(K[n-1]); i1 = 0; span = 1 - K[i].t + K[0].t; } else span = K[i1].t - K[i].t;
  const u = span > 0 ? (((t - K[i].t) + (loop ? 1 : 0)) % (loop ? 1 : Infinity)) / span : 0;
  const i0 = loop ? (i - 1 + n) % n : Math.max(0, i - 1), i3 = loop ? (i1 + 1) % n : Math.min(n - 1, i1 + 1);
  const ks = [K[i0], K[i], K[i1], K[i3]], names = new Set(); ks.forEach(k => Object.keys(k.j || {}).forEach(x => names.add(x)));
  const cr = (p0, p1, p2, p3) => .5*(2*p1 + (-p0+p2)*u + (2*p0-5*p1+4*p2-p3)*u*u + (-p0+3*p1-3*p2+p3)*u*u*u);
  const g = (k, nm, a) => ((k.j || {})[nm] || [0,0,0])[a], gr = (k, a) => (k.root || [0,0,0])[a];
  const j = {}; names.forEach(nm => { j[nm] = [0,1,2].map(a => cr(g(ks[0],nm,a), g(ks[1],nm,a), g(ks[2],nm,a), g(ks[3],nm,a))); });
  const sq = k => k.squash == null ? 1 : k.squash;
  return { root: [0,1,2].map(a => cr(gr(ks[0],a), gr(ks[1],a), gr(ks[2],a), gr(ks[3],a))), j, squash: cr(sq(ks[0]), sq(ks[1]), sq(ks[2]), sq(ks[3])) };
}
function copyKey(k) { return { root: (k.root || [0,0,0]).slice(), j: JSON.parse(JSON.stringify(k.j || {})), squash: k.squash == null ? 1 : k.squash }; }
function frameT(anim, f) { const n = anim.frames || 1; return anim.loop ? f / n : (n > 1 ? f / (n - 1) : 0); }
function animate(anim, t, strength) {
  const p0 = poseAt(anim, t), p1 = poseAt(anim, t - .14), S = strength == null ? 1 : strength;
  const g = (P, n, a) => (P.j[n] || [0,0,0])[a], both = (P, a) => g(P,'chest',a) + g(P,'pelvis',a);
  const dRx = both(p0,0) - both(p1,0), dRy = both(p0,1) - both(p1,1), dRz = both(p0,2) - both(p1,2);
  const dY = p0.root[1] - p1.root[1], dZ = p0.root[2] - p1.root[2];
  const braid = [clamp((-dRz*.07 - dRy*.05)*S, -3, 3), clamp((-dRx*.06 + dY*.5 - dZ*.4)*S, -3, 3)];
  const hm = Math.min(g(p0,'hipR',0), g(p0,'hipL',0), 0), hM = Math.max(g(p0,'hipR',0), g(p0,'hipL',0), 0);
  p0.j.skirt = [ (.5*hm + .25*hM - dRx*.3 + dZ*3) * S, 0, -dRz*.5*S ];
  return { pose: p0, sec: { braid } };
}

/* ---------------- views ---------------- */
const DIRS8 = [['down',0],['down-right',45],['right',90],['up-right',135],['up',180],['up-left',-135],['left',-90],['down-left',-45]];
function directions(v) {
  if (v.dirs === 1) return [['front', v.yaw || 0]];
  if (v.mode === 'side') { const a = v.sideAngle || 90; return [['right', a], ['left', -a]]; }
  return v.dirs === 4 ? DIRS8.filter((d, i) => i % 2 === 0) : DIRS8;
}
function pitchOf(v) { return v.pitch != null ? v.pitch : v.mode === 'side' ? 0 : v.mode === 'top' ? 50 : 22; }

/* ---------------- defaults & presets ---------------- */
const BASE = { name:'Unnamed', body:{ build:'fem', height:1, head:1, shoulders:1, limbs:1 }, skin:'#e8b48c', eyes:'#3a3028',
  hair:{ style:'short', color:'#6a4a30' }, facial:{ style:'none', color:'#6a4a30' }, top:{ color:'#d8d0c4', neck:'crew' },
  outer:{ style:'none', color:'#5f6b34' }, lower:{ style:'pants', color:'#465273' }, belt:{ on:true, color:'#3b2a1e' },
  boots:'#6a4a30', hat:{ on:false, color:'#4a4a3c' }, horns:{ on:false, color:'#2e2420' }, outline:'#1a1418', extras:[] };
const PRESETS = {
  'braided-scout': { name:'Braided scout', body:{ build:'fem', height:.98, head:1.05, shoulders:.95, limbs:.95 }, skin:'#e8b48c', eyes:'#4d5a2e',
    hair:{ style:'braid', color:'#d9a64c' }, top:{ color:'#dcd4c4', neck:'scoop' }, outer:{ style:'jacket', color:'#5f6b34' },
    lower:{ style:'pants', color:'#465273' }, belt:{ on:true, color:'#3b2a1e' }, boots:'#6a4a30' },
  'trench-drifter': { name:'Trench-coat drifter', body:{ build:'masc', height:1.02, head:1, shoulders:1.05, limbs:1.05 }, skin:'#e2b08a', eyes:'#3a4a5a',
    hair:{ style:'messy', color:'#4a3426' }, facial:{ style:'stubble', color:'#3a2a20' }, top:{ color:'#2b2f3e', neck:'collar' },
    outer:{ style:'longcoat', color:'#7a5532' }, lower:{ style:'pants', color:'#2e2d33' }, boots:'#4a3424' },
  'old-hunter': { name:'Old hunter', body:{ build:'masc', height:.98, head:1.02, shoulders:1.08, limbs:1.08 }, skin:'#d9a684', eyes:'#3a3a3a',
    hair:{ style:'short', color:'#9a948c' }, facial:{ style:'beard', color:'#d6d2ca' }, top:{ color:'#3a4060', neck:'collar' },
    outer:{ style:'jacket', color:'#6a4a32' }, lower:{ style:'pants', color:'#3c4660' }, boots:'#5a3c26', hat:{ on:true, color:'#4a4a3c' } },
  'horned-demon': { name:'Horned demon', body:{ build:'masc', height:1.05, head:1, shoulders:1.1, limbs:1.05 }, skin:'#b8322a', eyes:'#ffcc33',
    hair:{ style:'none', color:'#2a1a1a' }, top:{ color:'#8a1f1f', neck:'collar' }, outer:{ style:'longcoat', color:'#2a2224' },
    lower:{ style:'pants', color:'#262428' }, boots:'#2e2420', horns:{ on:true, color:'#3a2a26' } },
  'pale-lady': { name:'Pale lady', body:{ build:'fem', height:.97, head:1.05, shoulders:.92, limbs:.9 }, skin:'#ddd4d0', eyes:'#2a2028',
    hair:{ style:'long', color:'#1e1a1e' }, top:{ color:'#b0a89c', neck:'scoop' }, outer:{ style:'none', color:'#b0a89c' },
    lower:{ style:'dress', color:'#b0a89c' }, belt:{ on:true, color:'#4a4440' }, boots:'#3a3034' },
};
PRESETS['dawn-warden'] = {"name":"Dawn warden","body":{"build":"masc","height":1.02,"head":1,"shoulders":1.05,"limbs":1},"skin":"#c08a64","eyes":"#f2c94c","hair":{"style":"messy","color":"#cfc6b4"},"facial":{"style":"none","color":"#cfc6b4"},"top":{"color":"#2f4a7a","neck":"collar"},"outer":{"style":"none","color":"#2f4a7a"},"lower":{"style":"dress","color":"#2f4a7a"},"belt":{"on":true,"color":"#b5803c"},"boots":"#3a2e2a","extras":[{"shape":"cap","joint":"chest","a":[-2.0,11,-2.8],"b":[-8.5,17.5,-4.6],"r1":1.6,"r2":1.2,"color":"#eeebe4","mat":"wing","group":"wing-1"},{"shape":"cap","joint":"chest","a":[-8.5,17.5,-4.6],"b":[-13.5,19.5,-5.4],"r1":1.2,"r2":0.8,"color":"#eeebe4","mat":"wing","group":"wing-1"},{"shape":"cap","joint":"chest","a":[-3.7249999999999996,12.275,-3.5],"b":[-5.225,7.275,-3.9],"r1":1.6,"r2":1.0,"color":"#eeebe4","mat":"wing","group":"wing-1"},{"shape":"cap","joint":"chest","a":[-6.0249999999999995,13.975,-3.9000000000000004],"b":[-7.5249999999999995,8.975,-4.3],"r1":1.6,"r2":1.0,"color":"#eeebe4","mat":"wing","group":"wing-1"},{"shape":"cap","joint":"chest","a":[-8.325,15.675,-4.300000000000001],"b":[-9.825,10.675,-4.7],"r1":1.6,"r2":1.0,"color":"#eeebe4","mat":"wing","group":"wing-1"},{"shape":"cap","joint":"chest","a":[-10.625,17.375,-4.7],"b":[-12.125,12.375,-5.1],"r1":1.6,"r2":1.0,"color":"#eeebe4","mat":"wing","group":"wing-1"},{"shape":"cap","joint":"chest","a":[-12.924999999999999,19.075,-5.1],"b":[-14.424999999999999,14.075,-5.5],"r1":1.6,"r2":1.0,"color":"#eeebe4","mat":"wing","group":"wing-1"},{"shape":"cap","joint":"chest","a":[-4.7,11.1,-4.0],"b":[-7.4,1.4999999999999996,-4.6000000000000005],"r1":1.35,"r2":0.55,"color":"#d6d2de","mat":"wmid","group":"wing-1"},{"shape":"cap","joint":"chest","a":[-6.46,12.379999999999999,-4.32],"b":[-9.72,2.299999999999999,-4.92],"r1":1.35,"r2":0.55,"color":"#d6d2de","mat":"wmid","group":"wing-1"},{"shape":"cap","joint":"chest","a":[-8.22,13.66,-4.640000000000001],"b":[-12.040000000000001,3.1,-5.24],"r1":1.35,"r2":0.55,"color":"#d6d2de","mat":"wmid","group":"wing-1"},{"shape":"cap","joint":"chest","a":[-9.98,14.940000000000001,-4.96],"b":[-14.360000000000001,3.9000000000000012,-5.5600000000000005],"r1":1.35,"r2":0.55,"color":"#d6d2de","mat":"wmid","group":"wing-1"},{"shape":"cap","joint":"chest","a":[-11.74,16.22,-5.28],"b":[-16.68,4.699999999999999,-5.88],"r1":1.35,"r2":0.55,"color":"#a9a3c2","mat":"wtip","group":"wing-1"},{"shape":"cap","joint":"chest","a":[-13.5,17.5,-5.6],"b":[-19.0,5.5,-6.2],"r1":1.35,"r2":0.55,"color":"#a9a3c2","mat":"wtip","group":"wing-1"},{"shape":"cap","joint":"chest","a":[2.0,11,-2.8],"b":[8.5,17.5,-4.6],"r1":1.6,"r2":1.2,"color":"#eeebe4","mat":"wing","group":"wing1"},{"shape":"cap","joint":"chest","a":[8.5,17.5,-4.6],"b":[13.5,19.5,-5.4],"r1":1.2,"r2":0.8,"color":"#eeebe4","mat":"wing","group":"wing1"},{"shape":"cap","joint":"chest","a":[3.7249999999999996,12.275,-3.5],"b":[5.225,7.275,-3.9],"r1":1.6,"r2":1.0,"color":"#eeebe4","mat":"wing","group":"wing1"},{"shape":"cap","joint":"chest","a":[6.0249999999999995,13.975,-3.9000000000000004],"b":[7.5249999999999995,8.975,-4.3],"r1":1.6,"r2":1.0,"color":"#eeebe4","mat":"wing","group":"wing1"},{"shape":"cap","joint":"chest","a":[8.325,15.675,-4.300000000000001],"b":[9.825,10.675,-4.7],"r1":1.6,"r2":1.0,"color":"#eeebe4","mat":"wing","group":"wing1"},{"shape":"cap","joint":"chest","a":[10.625,17.375,-4.7],"b":[12.125,12.375,-5.1],"r1":1.6,"r2":1.0,"color":"#eeebe4","mat":"wing","group":"wing1"},{"shape":"cap","joint":"chest","a":[12.924999999999999,19.075,-5.1],"b":[14.424999999999999,14.075,-5.5],"r1":1.6,"r2":1.0,"color":"#eeebe4","mat":"wing","group":"wing1"},{"shape":"cap","joint":"chest","a":[4.7,11.1,-4.0],"b":[7.4,1.4999999999999996,-4.6000000000000005],"r1":1.35,"r2":0.55,"color":"#d6d2de","mat":"wmid","group":"wing1"},{"shape":"cap","joint":"chest","a":[6.46,12.379999999999999,-4.32],"b":[9.72,2.299999999999999,-4.92],"r1":1.35,"r2":0.55,"color":"#d6d2de","mat":"wmid","group":"wing1"},{"shape":"cap","joint":"chest","a":[8.22,13.66,-4.640000000000001],"b":[12.040000000000001,3.1,-5.24],"r1":1.35,"r2":0.55,"color":"#d6d2de","mat":"wmid","group":"wing1"},{"shape":"cap","joint":"chest","a":[9.98,14.940000000000001,-4.96],"b":[14.360000000000001,3.9000000000000012,-5.5600000000000005],"r1":1.35,"r2":0.55,"color":"#d6d2de","mat":"wmid","group":"wing1"},{"shape":"cap","joint":"chest","a":[11.74,16.22,-5.28],"b":[16.68,4.699999999999999,-5.88],"r1":1.35,"r2":0.55,"color":"#a9a3c2","mat":"wtip","group":"wing1"},{"shape":"cap","joint":"chest","a":[13.5,17.5,-5.6],"b":[19.0,5.5,-6.2],"r1":1.35,"r2":0.55,"color":"#a9a3c2","mat":"wtip","group":"wing1"},{"shape":"sph","joint":"head","c":[3.8,13.4,-1.3],"r":0.5,"color":"#f0c85a","mat":"halo","group":"halo"},{"shape":"sph","joint":"head","c":[3.5708319589864517,13.74202014332567,-0.00032345536245892426],"r":0.5,"color":"#f0c85a","mat":"halo","group":"halo"},{"shape":"sph","joint":"head","c":[2.9109688838521164,14.04278760968654,1.1425929168088491],"r":0.5,"color":"#f0c85a","mat":"halo","group":"halo"},{"shape":"sph","joint":"head","c":[1.9000000000000004,14.26602540378444,1.9908965343808667],"r":0.5,"color":"#f0c85a","mat":"halo","group":"halo"},{"shape":"sph","joint":"head","c":[0.6598630751343355,14.384807753012208,2.44226946144639],"r":0.5,"color":"#f0c85a","mat":"halo","group":"halo"},{"shape":"sph","joint":"head","c":[-0.6598630751343352,14.384807753012208,2.44226946144639],"r":0.5,"color":"#f0c85a","mat":"halo","group":"halo"},{"shape":"sph","joint":"head","c":[-1.899999999999999,14.26602540378444,1.9908965343808671],"r":0.5,"color":"#f0c85a","mat":"halo","group":"halo"},{"shape":"sph","joint":"head","c":[-2.910968883852116,14.04278760968654,1.14259291680885],"r":0.5,"color":"#f0c85a","mat":"halo","group":"halo"},{"shape":"sph","joint":"head","c":[-3.5708319589864512,13.74202014332567,-0.0003234553624582581],"r":0.5,"color":"#f0c85a","mat":"halo","group":"halo"},{"shape":"sph","joint":"head","c":[-3.8,13.4,-1.2999999999999996],"r":0.5,"color":"#f0c85a","mat":"halo","group":"halo"},{"shape":"sph","joint":"head","c":[-3.5708319589864517,13.057979856674331,-2.599676544637541],"r":0.5,"color":"#f0c85a","mat":"halo","group":"halo"},{"shape":"sph","joint":"head","c":[-2.9109688838521177,12.75721239031346,-3.7425929168088476],"r":0.5,"color":"#f0c85a","mat":"halo","group":"halo"},{"shape":"sph","joint":"head","c":[-1.9000000000000017,12.533974596215561,-4.590896534380866],"r":0.5,"color":"#f0c85a","mat":"halo","group":"halo"},{"shape":"sph","joint":"head","c":[-0.6598630751343352,12.415192246987793,-5.0422694614463905],"r":0.5,"color":"#f0c85a","mat":"halo","group":"halo"},{"shape":"sph","joint":"head","c":[0.6598630751343338,12.415192246987793,-5.0422694614463905],"r":0.5,"color":"#f0c85a","mat":"halo","group":"halo"},{"shape":"sph","joint":"head","c":[1.8999999999999975,12.533974596215561,-4.590896534380868],"r":0.5,"color":"#f0c85a","mat":"halo","group":"halo"},{"shape":"sph","joint":"head","c":[2.9109688838521155,12.75721239031346,-3.7425929168088503],"r":0.5,"color":"#f0c85a","mat":"halo","group":"halo"},{"shape":"sph","joint":"head","c":[3.5708319589864517,13.057979856674331,-2.599676544637541],"r":0.5,"color":"#f0c85a","mat":"halo","group":"halo"},{"shape":"cap","joint":"chest","a":[-4.6,12.8,3.9],"b":[3.8,2.2,4.1],"r1":0.8,"r2":0.8,"color":"#b5803c","mat":"sash","group":"sash"}]};
PRESETS['dawn-warden-chibi'] = {"name":"Dawn warden (chibi)","body":{"build":"masc","height":1,"head":1.9,"shoulders":0.85,"limbs":1.3,"torso":0.6,"legs":0.45,"arms":0.55,"eyes":1.35,"blush":true},"skin":"#c08a64","eyes":"#9a6414","hair":{"style":"short","color":"#ebe4d4"},"facial":{"style":"none","color":"#cfc6b4"},"top":{"color":"#2f4a7a","neck":"collar"},"outer":{"style":"none","color":"#2f4a7a"},"lower":{"style":"dress","color":"#2f4a7a"},"belt":{"on":true,"color":"#b5803c"},"boots":"#3a2e2a","extras":[{"shape":"cap","joint":"chest","a":[-2.0,9.12,-2.8],"b":[-8.5,13.799999999999999,-4.6],"r1":1.52,"r2":1.14,"color":"#eeebe4","mat":"wing","group":"wing-1"},{"shape":"cap","joint":"chest","a":[-8.5,13.799999999999999,-4.6],"b":[-13.5,15.239999999999998,-5.4],"r1":1.14,"r2":0.76,"color":"#eeebe4","mat":"wing","group":"wing-1"},{"shape":"cap","joint":"chest","a":[-3.7249999999999996,10.037999999999998,-3.5],"b":[-5.225,6.438000000000001,-3.9],"r1":1.52,"r2":0.95,"color":"#eeebe4","mat":"wing","group":"wing-1"},{"shape":"cap","joint":"chest","a":[-6.0249999999999995,11.261999999999999,-3.9000000000000004],"b":[-7.5249999999999995,7.662,-4.3],"r1":1.52,"r2":0.95,"color":"#eeebe4","mat":"wing","group":"wing-1"},{"shape":"cap","joint":"chest","a":[-8.325,12.485999999999999,-4.300000000000001],"b":[-9.825,8.886,-4.7],"r1":1.52,"r2":0.95,"color":"#eeebe4","mat":"wing","group":"wing-1"},{"shape":"cap","joint":"chest","a":[-10.625,13.709999999999999,-4.7],"b":[-12.125,10.11,-5.1],"r1":1.52,"r2":0.95,"color":"#eeebe4","mat":"wing","group":"wing-1"},{"shape":"cap","joint":"chest","a":[-12.924999999999999,14.933999999999997,-5.1],"b":[-14.424999999999999,11.333999999999998,-5.5],"r1":1.52,"r2":0.95,"color":"#eeebe4","mat":"wing","group":"wing-1"},{"shape":"cap","joint":"chest","a":[-4.7,9.191999999999998,-4.0],"b":[-7.4,2.2799999999999994,-4.6000000000000005],"r1":1.2825,"r2":0.5225,"color":"#d6d2de","mat":"wmid","group":"wing-1"},{"shape":"cap","joint":"chest","a":[-6.46,10.113599999999998,-4.32],"b":[-9.72,2.855999999999999,-4.92],"r1":1.2825,"r2":0.5225,"color":"#d6d2de","mat":"wmid","group":"wing-1"},{"shape":"cap","joint":"chest","a":[-8.22,11.0352,-4.640000000000001],"b":[-12.040000000000001,3.4319999999999995,-5.24],"r1":1.2825,"r2":0.5225,"color":"#d6d2de","mat":"wmid","group":"wing-1"},{"shape":"cap","joint":"chest","a":[-9.98,11.9568,-4.96],"b":[-14.360000000000001,4.008000000000001,-5.5600000000000005],"r1":1.2825,"r2":0.5225,"color":"#d6d2de","mat":"wmid","group":"wing-1"},{"shape":"cap","joint":"chest","a":[-11.74,12.878399999999997,-5.28],"b":[-16.68,4.584,-5.88],"r1":1.2825,"r2":0.5225,"color":"#a9a3c2","mat":"wtip","group":"wing-1"},{"shape":"cap","joint":"chest","a":[-13.5,13.799999999999999,-5.6],"b":[-19.0,5.16,-6.2],"r1":1.2825,"r2":0.5225,"color":"#a9a3c2","mat":"wtip","group":"wing-1"},{"shape":"cap","joint":"chest","a":[2.0,9.12,-2.8],"b":[8.5,13.799999999999999,-4.6],"r1":1.52,"r2":1.14,"color":"#eeebe4","mat":"wing","group":"wing1"},{"shape":"cap","joint":"chest","a":[8.5,13.799999999999999,-4.6],"b":[13.5,15.239999999999998,-5.4],"r1":1.14,"r2":0.76,"color":"#eeebe4","mat":"wing","group":"wing1"},{"shape":"cap","joint":"chest","a":[3.7249999999999996,10.037999999999998,-3.5],"b":[5.225,6.438000000000001,-3.9],"r1":1.52,"r2":0.95,"color":"#eeebe4","mat":"wing","group":"wing1"},{"shape":"cap","joint":"chest","a":[6.0249999999999995,11.261999999999999,-3.9000000000000004],"b":[7.5249999999999995,7.662,-4.3],"r1":1.52,"r2":0.95,"color":"#eeebe4","mat":"wing","group":"wing1"},{"shape":"cap","joint":"chest","a":[8.325,12.485999999999999,-4.300000000000001],"b":[9.825,8.886,-4.7],"r1":1.52,"r2":0.95,"color":"#eeebe4","mat":"wing","group":"wing1"},{"shape":"cap","joint":"chest","a":[10.625,13.709999999999999,-4.7],"b":[12.125,10.11,-5.1],"r1":1.52,"r2":0.95,"color":"#eeebe4","mat":"wing","group":"wing1"},{"shape":"cap","joint":"chest","a":[12.924999999999999,14.933999999999997,-5.1],"b":[14.424999999999999,11.333999999999998,-5.5],"r1":1.52,"r2":0.95,"color":"#eeebe4","mat":"wing","group":"wing1"},{"shape":"cap","joint":"chest","a":[4.7,9.191999999999998,-4.0],"b":[7.4,2.2799999999999994,-4.6000000000000005],"r1":1.2825,"r2":0.5225,"color":"#d6d2de","mat":"wmid","group":"wing1"},{"shape":"cap","joint":"chest","a":[6.46,10.113599999999998,-4.32],"b":[9.72,2.855999999999999,-4.92],"r1":1.2825,"r2":0.5225,"color":"#d6d2de","mat":"wmid","group":"wing1"},{"shape":"cap","joint":"chest","a":[8.22,11.0352,-4.640000000000001],"b":[12.040000000000001,3.4319999999999995,-5.24],"r1":1.2825,"r2":0.5225,"color":"#d6d2de","mat":"wmid","group":"wing1"},{"shape":"cap","joint":"chest","a":[9.98,11.9568,-4.96],"b":[14.360000000000001,4.008000000000001,-5.5600000000000005],"r1":1.2825,"r2":0.5225,"color":"#d6d2de","mat":"wmid","group":"wing1"},{"shape":"cap","joint":"chest","a":[11.74,12.878399999999997,-5.28],"b":[16.68,4.584,-5.88],"r1":1.2825,"r2":0.5225,"color":"#a9a3c2","mat":"wtip","group":"wing1"},{"shape":"cap","joint":"chest","a":[13.5,13.799999999999999,-5.6],"b":[19.0,5.16,-6.2],"r1":1.2825,"r2":0.5225,"color":"#a9a3c2","mat":"wtip","group":"wing1"},{"shape":"sph","joint":"head","c":[7.22,23.96,-2.4699999999999998],"r":0.75,"color":"#f0c85a","mat":"halo","group":"halo"},{"shape":"sph","joint":"head","c":[6.784580722074258,24.609838272318772,-0.0006145651886719561],"r":0.75,"color":"#f0c85a","mat":"halo","group":"halo"},{"shape":"sph","joint":"head","c":[5.530840879319021,25.181296458404425,2.1709265419368133],"r":0.75,"color":"#f0c85a","mat":"halo","group":"halo"},{"shape":"sph","joint":"head","c":[3.6100000000000003,25.605448267190432,3.7827034153236463],"r":0.75,"color":"#f0c85a","mat":"halo","group":"halo"},{"shape":"sph","joint":"head","c":[1.2537398427552373,25.831134730723193,4.640311976748141],"r":0.75,"color":"#f0c85a","mat":"halo","group":"halo"},{"shape":"sph","joint":"head","c":[-1.2537398427552369,25.831134730723193,4.640311976748141],"r":0.75,"color":"#f0c85a","mat":"halo","group":"halo"},{"shape":"sph","joint":"head","c":[-3.609999999999998,25.605448267190432,3.782703415323647],"r":0.75,"color":"#f0c85a","mat":"halo","group":"halo"},{"shape":"sph","joint":"head","c":[-5.53084087931902,25.181296458404425,2.170926541936815],"r":0.75,"color":"#f0c85a","mat":"halo","group":"halo"},{"shape":"sph","joint":"head","c":[-6.784580722074257,24.609838272318772,-0.0006145651886706904],"r":0.75,"color":"#f0c85a","mat":"halo","group":"halo"},{"shape":"sph","joint":"head","c":[-7.22,23.96,-2.4699999999999993],"r":0.75,"color":"#f0c85a","mat":"halo","group":"halo"},{"shape":"sph","joint":"head","c":[-6.784580722074258,23.310161727681226,-4.939385434811328],"r":0.75,"color":"#f0c85a","mat":"halo","group":"halo"},{"shape":"sph","joint":"head","c":[-5.530840879319023,22.738703541595573,-7.11092654193681],"r":0.75,"color":"#f0c85a","mat":"halo","group":"halo"},{"shape":"sph","joint":"head","c":[-3.610000000000003,22.314551732809566,-8.722703415323645],"r":0.75,"color":"#f0c85a","mat":"halo","group":"halo"},{"shape":"sph","joint":"head","c":[-1.2537398427552369,22.088865269276805,-9.580311976748142],"r":0.75,"color":"#f0c85a","mat":"halo","group":"halo"},{"shape":"sph","joint":"head","c":[1.2537398427552342,22.088865269276805,-9.580311976748142],"r":0.75,"color":"#f0c85a","mat":"halo","group":"halo"},{"shape":"sph","joint":"head","c":[3.609999999999995,22.314551732809566,-8.72270341532365],"r":0.75,"color":"#f0c85a","mat":"halo","group":"halo"},{"shape":"sph","joint":"head","c":[5.530840879319019,22.738703541595573,-7.1109265419368155],"r":0.75,"color":"#f0c85a","mat":"halo","group":"halo"},{"shape":"sph","joint":"head","c":[6.784580722074258,23.310161727681226,-4.939385434811328],"r":0.75,"color":"#f0c85a","mat":"halo","group":"halo"},{"shape":"cap","joint":"chest","a":[-4.0,9.4,4.25],"b":[3.2,1.6,4.25],"r1":0.7,"r2":0.7,"color":"#b5803c","mat":"sash","group":"sash"}]};
const VIEW = { mode:'34', dirs:8, size:[48,64], pitch:null, sideAngle:90, zoom:1, shades:4, outline:'selout', lines:true, light:'left', dither:false, secondary:1 };
function isObj(o) { return o && typeof o === 'object' && !Array.isArray(o); }
function merge(a, b) { const o = JSON.parse(JSON.stringify(a)); for (const k in (b || {})) if (b[k] !== undefined) o[k] = isObj(o[k]) && isObj(b[k]) ? merge(o[k], b[k]) : JSON.parse(JSON.stringify(b[k])); return o; }
/* spec.character may be a preset name, an object, or an object with "preset" + overrides */
const STILL = {fps: 1, frames: 1, loop: false, keys: []};
const ASSET_ANIMS = {still: STILL};
const ASSET_KINDS = ['item', 'obstacle', 'menu', 'decoration', 'effect'];
const ASSET_BASE = {rig: 'asset', name: 'Untitled asset', kind: 'item', colors: {}, outline: '#25201c', parts: []};

function resolve(spec) {
  spec = spec || {}; let ch = spec.character || 'braided-scout';
  if (typeof ch === 'string') ch = { preset: ch };
  const pre = ch.preset ? PRESETS[ch.preset] : null;
  const rig = ch.rig || pre?.rig;
  const isC = rig === 'creature', isAsset = rig === 'asset';
  const character = merge(merge(isAsset ? ASSET_BASE : isC ? CBASE : BASE, pre || {}), Object.assign({}, ch, { preset: undefined }));
  delete character.preset; if (isC && Array.isArray(ch.bones)) character.bones = JSON.parse(JSON.stringify(ch.bones));
  if (isAsset && !character.bones) character.bones = [{name: 'root', shape: 'none', seg: [0, 0, 0], parts: character.parts}];
  const assetView = character.kind === 'menu' ? {mode: 'side', dirs: 1, size: [96, 64]} : {mode: '34', dirs: 1, size: [64, 64]};
  const view = merge(isAsset ? merge(VIEW, assetView) : VIEW, spec.view || {});
  const AN = isAsset ? ASSET_ANIMS : isC ? CANIMS : ANIMS;
  const defaults = isAsset ? ['still'] : ['idle', 'walk', 'run', 'attack', 'hurt'];
  if (isC && (character.bones || []).some(b => b && b.role === 'wing')) defaults.push('fly');
  const anims = {}; const list = spec.animations || defaults;
  for (const a of list) {
    if (typeof a === 'string') { if (AN[a]) anims[a] = merge(AN[a], {}); }
    else if (a && a.name) anims[a.name] = merge(a.base && AN[a.base] ? AN[a.base] : { fps:8, frames:4, loop:true, keys:[] }, a);
  }
  if (!Object.keys(anims).length) anims[defaults[0]] = merge(AN[defaults[0]], {});
  return { character, view, anims };
}
function validate(spec) {
  const out = []; const R = resolve(spec), c = R.character, v = R.view;
  if (spec && typeof spec.character === 'string' && !PRESETS[spec.character]) out.push('Unknown preset "' + spec.character + '". Presets: ' + Object.keys(PRESETS).join(', '));
  if (spec && isObj(spec.character) && spec.character.preset && !PRESETS[spec.character.preset]) out.push('Unknown preset "' + spec.character.preset + '"');
  if (c.rig === 'asset') {
    if (!ASSET_KINDS.includes(c.kind)) out.push('Asset kind must be ' + ASSET_KINDS.join('|'));
    if (!Array.isArray(c.parts)) out.push('Asset parts must be an array');
    else if (c.bones.length === 1 && c.bones[0]?.parts === c.parts && !c.parts.length) out.push('An asset needs at least one shape');
    if (Array.isArray(c.bones)) for (const bone of c.bones) {
      if (!Array.isArray(bone?.parts)) continue;
      bone.parts.forEach((part, i) => {
        if (!part || !PSHAPES.includes(part.shape)) return;
        const vector = (name, minimum = -Infinity) => {
          const values = part[name];
          if (!Array.isArray(values) || values.length !== 3 || values.some(n => !Number.isFinite(n) || n < minimum)) out.push(`Shape ${i + 1} ${name} must contain three valid coordinates`);
        };
        const number = (name, minimum, optional = false) => {
          const n = part[name];
          if (optional && n == null) return;
          if (!Number.isFinite(n) || n < minimum) out.push(`Shape ${i + 1} ${name} must be at least ${minimum}`);
        };
        if (part.shape === 'cap' || part.shape === 'cone') {
          vector('a'); vector('b');
          if (part.shape === 'cap') { number('r1', .01); number('r2', .01); }
          else { number('ra', .01); number('rb', 0); }
        } else {
          vector('c');
          if (part.shape === 'box') { vector('b', .01); number('rad', 0, true); }
          else if (part.shape === 'sph') number('r', .01);
          else vector('r', .01);
        }
      });
    }
    if (!Array.isArray(v.size) || v.size.length !== 2 || v.size.some(n => !Number.isInteger(n) || n < 8 || n > 512)) out.push('Asset view.size must be two pixel dimensions from 8 to 512');
    if (![1, 4, 8].includes(v.dirs)) out.push('Asset view.dirs must be 1, 4 or 8');
    if (v.span != null && (!Array.isArray(v.span) || v.span.length !== 2 || v.span.some(n => !Number.isFinite(n) || n <= 0))) out.push('view.span must be [width, height] in positive rig units');
    if (v.center != null && (!Array.isArray(v.center) || v.center.length !== 3 || v.center.some(n => !Number.isFinite(n)))) out.push('view.center must be [x,y,z] in rig units');
    if (v.yaw != null && !Number.isFinite(v.yaw)) out.push('view.yaw must be an angle in degrees');
    validateCreature(spec, c, out, ASSET_ANIMS);
  } else if (c.rig === 'creature') { validateCreature(spec, c, out); }
  else {
  if (!['none','short','messy','long','braid'].includes(c.hair.style)) out.push('hair.style must be none|short|messy|long|braid');
  if (!['none','stubble','beard'].includes(c.facial.style)) out.push('facial.style must be none|stubble|beard');
  if (!['none','jacket','longcoat'].includes(c.outer.style)) out.push('outer.style must be none|jacket|longcoat');
  if (!['pants','dress'].includes(c.lower.style)) out.push('lower.style must be pants|dress');
  if (!['side','top','34'].includes(v.mode)) out.push('view.mode must be side|top|34');
  if (!Array.isArray(v.size) || v.size.length !== 2) out.push('view.size must be [width,height]');
  if (c.rig !== 'creature') (spec && spec.animations || []).forEach(a => { if (typeof a === 'string' && !ANIMS[a]) out.push('Unknown animation "' + a + '". Built in: ' + Object.keys(ANIMS).join(', '));
    if (isObj(a)) { (a.keys || []).forEach(k => Object.keys(k.j || {}).forEach(n => { if (!JOINTS.includes(n)) out.push('Animation "' + a.name + '": unknown joint "' + n + '"'); })); } });
  (c.extras || []).forEach((e, i) => { if (!['sph','ell','cap','box','cone'].includes(e.shape)) out.push('extras[' + i + '].shape must be sph|ell|cap|box|cone');
    if (e.joint && !JOINTS.includes(e.joint)) out.push('extras[' + i + '].joint unknown: ' + e.joint); });
  }
  return out;
}
function validateCreature(spec, c, out, builtIn = CANIMS) {
  const bs = c.bones;
  if (!Array.isArray(bs) || !bs.length) { out.push('A creature needs at least one bone in "bones"'); return; }
  const names = new Set(), by = {};
  bs.forEach((b, i) => { if (!b || typeof b.name !== 'string' || !b.name) { out.push('bones[' + i + '] needs a name'); return; }
    if (names.has(b.name)) out.push('Two bones are named "' + b.name + '"'); names.add(b.name); by[b.name] = b;
    if (b.role && !ROLES.includes(b.role)) out.push('Bone "' + b.name + '": role must be ' + ROLES.join('|'));
    if (b.shape && !CSHAPES.includes(b.shape)) out.push('Bone "' + b.name + '": shape must be ' + CSHAPES.join('|'));
    for (const k of ['at', 'seg']) if (b[k] != null && !nz(b[k])) out.push('Bone "' + b.name + '": ' + k + ' must be [x,y,z]');
    if (b.parts != null && !Array.isArray(b.parts)) out.push('Bone "' + b.name + '" parts must be an array');
    (Array.isArray(b.parts) ? b.parts : []).forEach((p, j) => { if (!p || !PSHAPES.includes(p.shape)) out.push('Bone "' + b.name + '" parts[' + j + '].shape must be ' + PSHAPES.join('|')); }); });
  bs.forEach(b => { if (b && b.parent && !names.has(b.parent)) out.push('Bone "' + b.name + '": parent "' + b.parent + '" does not exist'); });
  bs.forEach(b => { if (!b || !b.name) return; const seen = new Set(); for (let p = b; p && p.parent; p = by[p.parent]) { if (seen.has(p.name)) { out.push('Bones loop back on themselves at "' + b.name + '"'); break; } seen.add(p.name); } });
  if (!bs.some(b => b && !b.parent)) out.push('One bone must have no parent: it is the root of the skeleton');
  const jn = new Set(expandBones(bs).map(b => b.name));
  (spec && spec.animations || []).forEach(a => { if (typeof a === 'string' && !builtIn[a]) out.push('Animation "' + a + '" is unavailable for this rig. Built in: ' + Object.keys(builtIn).join(', '));
    if (isObj(a)) { if (a.base && !builtIn[a.base]) out.push('Animation "' + a.name + '": base must be one of ' + Object.keys(builtIn).join(', '));
      (a.keys || []).forEach(k => Object.keys(k.j || {}).forEach(n => { if (!jn.has(n)) out.push('Animation "' + a.name + '": unknown bone "' + n + '" (mirrored bones end in L or R)'); })); } });
  (c.extras || []).forEach((e, i) => { if (!PSHAPES.includes(e.shape)) out.push('extras[' + i + '].shape must be ' + PSHAPES.join('|'));
    if (!jn.has(e.joint || e.j)) out.push('extras[' + i + '].joint must be a bone name'); });
}

/* ---------------- creatures: custom skeletons ----------------
   A creature is { rig:'creature', name, colors{...}, eyes, outline, bones:[...] }.
   bone = { name, parent, role, at:[x,y,z] (joint offset from the parent's joint; default = parent's segment end),
            seg:[x,y,z] (the bone's own length and direction), shape cap|ell|sph|cone|box|none, r:[r1,r2(,r3)],
            mat, mirror (makes a Left and Right copy of this bone and everything under it), phase, amp, bend,
            belly, pattern none|stripes|spots, patternMat, parts:[extra shapes in bone space, each may be mirror:true] }
   Axes: x = the creature's left, y = up, z = forward (the way the head faces). */
const ROLES = ['spine','neck','head','jaw','tail','leg','foot','arm','pincer','wing','ear','none'];
const CSHAPES = ['cap','ell','sph','cone','box','none'];
const PSHAPES = ['sph','ell','cap','box','cone'];
const BODY_ROLES = { spine:1, neck:1, head:1, tail:1 };
const CBASE = { rig:'creature', name:'Creature', colors:{ body:'#8a6a4a', belly:'#cdb48c', accent:'#5a4030', dark:'#2e221c', horn:'#e6dcc6', claw:'#3a2e2a' },
  eyes:'#141010', outline:'#1a1418', extras:[], bones:[{ name:'body', role:'spine', at:[0,8,-5], seg:[0,0,10], r:[5,5] }] };
const nz = v => Array.isArray(v) && v.length === 3 ? v.map(x => isFinite(+x) ? +x : 0) : null;
const flipX = v => v ? [-v[0], v[1], v[2]] : v;
function flipShape(p) { const o = JSON.parse(JSON.stringify(p)); for (const k of ['c','a','b']) if (Array.isArray(o[k])) o[k] = flipX(o[k]); return o; }
function expandBones(list) {
  const src = (list || []).filter(b => b && b.name).map(b => JSON.parse(JSON.stringify(b)));
  const by = {}; src.forEach(b => { if (!by[b.name]) by[b.name] = b; });
  const mirrored = b => { const seen = new Set(); for (let p = b; p && !seen.has(p.name); p = by[p.parent]) { seen.add(p.name); if (p.mirror) return true; } return false; };
  const order = [], placed = new Set();
  for (let pass = 0; pass <= src.length && order.length < src.length; pass++)
    for (const b of src) if (!placed.has(b.name) && (!b.parent || !by[b.parent] || placed.has(b.parent))) { placed.add(b.name); order.push(b); }
  for (const b of src) if (!placed.has(b.name)) { placed.add(b.name); b.parent = null; order.push(b); }
  const out = [];
  for (const b of order) {
    const base = Object.assign({}, b, { src: b.name, side: 0, mir: false });
    if (!mirrored(b)) { out.push(base); continue; }
    const pm = b.parent && by[b.parent] && mirrored(by[b.parent]);
    for (const [suf, side] of [['L', 1], ['R', -1]]) {
      const o = Object.assign({}, base, { name: b.name + suf, side, mir: side < 0, parent: pm ? b.parent + suf : b.parent });
      if (b.group) o.group = b.group + suf;
      if (side < 0) { if (o.at) o.at = flipX(nz(o.at)); if (o.seg) o.seg = flipX(nz(o.seg)); o.parts = (o.parts || []).map(flipShape); o.phase = (+o.phase || 0) + .5; }
      out.push(o);
    }
  }
  return out;
}
function patternFn(b, seg, rr, mat) {
  const pat = b.pattern && b.pattern !== 'none' ? b.pattern : null; if (!b.belly && !pat) return null;
  const L = len3(seg) || 1, sn = sc3(seg, 1 / L), pm = b.patternMat || 'dark', ps = +b.patternScale || 1, horiz = Math.abs(sn[1]) < .75;
  return (x, y, z) => {
    if (b.belly && horiz && y < -rr * .38) return 'belly';
    if (pat === 'stripes') { const u = x*sn[0] + y*sn[1] + z*sn[2]; if (Math.sin(u * 1.3 * ps + y * .5 + Math.abs(x) * .25) > .5) return pm; }
    else if (pat === 'spots') { const q = 2.6 / ps, ix = Math.floor(x/q), iy = Math.floor(y/q), iz = Math.floor(z/q), h = Math.abs(Math.sin(ix*127.1 + iy*311.7 + iz*74.7) * 43758.5) % 1;
      if (h > .45 && Math.hypot(x - (ix+.5)*q, y - (iy+.5)*q, z - (iz+.5)*q) < q * .34) return pm; }
    return mat; };
}
function boneShapes(b, sec, grp, kk) {
  const S = [], seg = nz(b.seg) || [0,-4,0], rr = b.r == null ? [2,1.6] : (Array.isArray(b.r) ? b.r.map(Number) : [Number(b.r)]), sh = b.shape || 'cap', mat = b.mat || 'body';
  const r0 = Math.max(.1, rr[0] || 1), r1 = Math.max(.05, rr[1] != null ? rr[1] : r0), r2 = Math.max(.05, rr[2] != null ? rr[2] : r0), mid = sc3(seg, .5);
  const base = { j: b.name, g: grp, k: kk, mat, mf: patternFn(b, seg, Math.max(r0, r1), mat) };
  if (sh === 'cap') S.push(Object.assign({ shape:'cap', a:[0,0,0], b:seg, r1:r0, r2:r1 }, base));
  else if (sh === 'ell') S.push(Object.assign({ shape:'ell', c:mid, r:[r0, r1, r2] }, base));
  else if (sh === 'sph') S.push(Object.assign({ shape:'sph', c:mid, r:r0 }, base));
  else if (sh === 'cone') S.push(Object.assign({ shape:'cone', a:[0,0,0], b:seg, ra:r0, rb:r1 }, base));
  else if (sh === 'box') S.push(Object.assign({ shape:'box', c:mid, b:[r0, r1, r2], rad:Math.min(r0, r1, r2) * .35 }, base));
  const solids = S.concat((b.parts || []).filter(p => PSHAPES.includes(p.shape) && p.mat !== 'eye' && !p.snap)).map(p => prepShape(JSON.parse(JSON.stringify(p))));
  for (const p0 of b.parts || []) for (let p of (p0.mirror ? [p0, flipShape(p0)] : [p0])) {
    if (!PSHAPES.includes(p.shape)) continue;
    if ((p.mat === 'eye' ? p.snap !== false : p.snap) && solids.length && (p.shape === 'sph' || p.shape === 'ell')) p = snapPart(JSON.parse(JSON.stringify(p)), solids);
    const o = JSON.parse(JSON.stringify(p)); delete o.mirror;
    o.j = b.name; o.g = p.group ? p.group + (b.side > 0 ? 'L' : b.side < 0 ? 'R' : '') : grp; o.k = p.k != null ? +p.k : kk;
    o.mat = p.mat || (p.color ? 'col' + p.color : mat);
    if (o.mat === 'eye' && sec && (o.shape === 'sph' || o.shape === 'ell')) {
      const r3 = o.shape === 'sph' ? [o.r, o.r, o.r] : o.r.slice(), open = sec.eyeOpen == null ? 1 : clamp(sec.eyeOpen, .15, 1.5);
      if (open !== 1) { o.shape = 'ell'; o.r = [r3[0], r3[1] * open, r3[2]]; }
      if (sec.portrait) { const c = o.c, e = r3[0]; o.mf = (x, y, z) => Math.hypot(x - c[0], y - c[1] - e*.4, z - c[2] - e*.6) < e * .38 ? 'shine' : 'eye'; }
    }
    S.push(o);
  }
  return S;
}
/* slide a part (eyes by default) along its outward direction until it sits on the bone's skin, half sunk in */
function snapPart(o, solids) {
  const rr = o.shape === 'sph' ? +o.r : Math.max(...o.r), c = o.c, base = solids[0];
  let ax; if (base.shape === 'cap' || base.shape === 'cone') { const ab = sub3(base.b, base.a), t = clamp(dot3(sub3(c, base.a), ab) / (dot3(ab, ab) || 1), 0, 1); ax = add3(base.a, sc3(ab, t)); } else ax = base.c || base.bc;
  let dir = sub3(c, ax); dir = len3(dir) < 1e-3 ? [0,0,1] : norm3(dir); dir = norm3(add3(dir, [0, 0, .9]));
  const f = p => { let m = 1e9; for (const s of solids) m = Math.min(m, sdf(s, p[0], p[1], p[2])); return m; };
  const o0 = add3(c, sc3(dir, 40)); let t = 0, hit = false;
  for (let i = 0; i < 120 && t < 80; i++) { const d = f(add3(o0, sc3(dir, -t))); if (d < .01) { hit = true; break; } t += d; }
  if (hit) o.c = add3(add3(o0, sc3(dir, -t)), sc3(dir, -rr * .45));
  return o;
}
const lowY = s => s.shape === 'sph' ? s.c[1] - s.r : s.shape === 'ell' ? s.c[1] - s.r[1] : s.shape === 'box' ? s.c[1] - s.b[1] - (s.rad || 0)
  : s.shape === 'cap' ? Math.min(s.a[1] - s.r1, s.b[1] - s.r2) : s.shape === 'cone' ? Math.min(s.a[1] - s.ra, s.b[1] - s.rb) : s.bc[1];
const highY = s => s.shape === 'sph' ? s.c[1] + s.r : s.shape === 'ell' ? s.c[1] + s.r[1] : s.shape === 'box' ? s.c[1] + s.b[1] + (s.rad || 0)
  : s.shape === 'cap' ? Math.max(s.a[1] + s.r1, s.b[1] + s.r2) : s.shape === 'cone' ? Math.max(s.a[1] + s.ra, s.b[1] + s.rb) : s.bc[1];
/* expand mirrors, work out rest positions, then stand the creature on y=0 and centre it on the turning axis */
function creatureRig(c) {
  const bones = expandBones(c.bones), by = {};
  for (const b of bones) { const p = b.parent && by[b.parent]; if (!p) b.parent = null; by[b.name] = b;
    b.at = nz(b.at) || (p ? (nz(p.seg) || [0,-4,0]).slice() : [0,0,0]);
    b.role = ROLES.includes(b.role) ? b.role : 'none';
    b.grp = b.group || (BODY_ROLES[b.role] ? 'body' : (p && p.role === b.role) ? p.grp : b.name);
    b.kk = b.k != null ? +b.k : BODY_ROLES[b.role] ? .9 : .55;
    b.lvl = p && p.role === b.role ? p.lvl + 1 : 0;
    b.wp = add3(p ? p.wp : [0,0,0], b.at); }
  let x0 = 1e9, x1 = -1e9, y0 = 1e9, y1 = -1e9, z0 = 1e9, z1 = -1e9; const blobs = [];
  const extras = (c.extras || []).filter(e => by[e.joint || e.j]);
  for (const b of bones) { const ss = boneShapes(b, null, b.grp, b.kk); extras.filter(e => (e.joint || e.j) === b.name).forEach(e => ss.push(JSON.parse(JSON.stringify(e))));
    for (const s of ss) { if (!PSHAPES.includes(s.shape)) continue; prepShape(s); const w = add3(b.wp, s.bc), r = s.br - .5;
      x0 = Math.min(x0, w[0] - r); x1 = Math.max(x1, w[0] + r); z0 = Math.min(z0, w[2] - r); z1 = Math.max(z1, w[2] + r);
      y0 = Math.min(y0, b.wp[1] + lowY(s)); y1 = Math.max(y1, b.wp[1] + highY(s)); blobs.push({ bone: b.name, c: w, r, mat: s.mat || b.mat || 'body' }); } }
  if (!blobs.length) { x0 = z0 = y0 = -1; x1 = z1 = y1 = 1; }
  const shift = [-(x0 + x1) / 2, -y0, -(z0 + z1) / 2];
  for (const b of bones) { if (!b.parent) b.at = add3(b.at, shift); b.wp = add3(b.wp, shift); }
  let R = 1; for (const o of blobs) { o.c = add3(o.c, shift); R = Math.max(R, Math.hypot(o.c[0], o.c[2]) + o.r); }
  return { bones, by, blobs, shift, top: Math.max(1, y1 - y0), R };
}
function creatureShapes(CR, c, sec) {
  const S = [];
  for (const b of CR.bones) boneShapes(b, sec, b.grp, b.kk).forEach(s => S.push(s));
  (c.extras || []).forEach((e, i) => { const j = e.joint || e.j; if (!CR.by[j] || !PSHAPES.includes(e.shape)) return; const o = JSON.parse(JSON.stringify(e)); o.j = j; o.g = e.group || ('x' + i); o.mat = e.mat || (e.color ? 'col' + e.color : 'body'); S.push(o); });
  S.forEach(prepShape); return S;
}
function solveCreature(CR, pose, yaw) {
  const G = { R: rotM(0, yaw, 0), t: [0,0,0] }, out = {};
  for (const b of CR.bones) { const P = b.parent ? out[b.parent] : G, o = b.parent ? b.at : add3(b.at, pose.root || [0,0,0]), a = pose.j[b.name] || [0,0,0];
    out[b.name] = { R: m3(P.R, rotM(a[0], a[1], a[2])), t: add3(mv(P.R, o), P.t) }; }
  return out;
}
function cmaterials(c, shapes) {
  const col = Object.assign({}, CBASE.colors, c.colors || {}), M = {};
  for (const k in col) M[k] = { r: ramp(col[k]) };
  M.skin = M.body; M.eye = { f: hex2rgb(c.eyes) }; M.pupil = { f: mixRGB(hex2rgb(c.eyes), [8,6,6], .75) }; M.shine = { f: [255,255,255] };
  M.teeth = { f: [240,234,222] }; M.tongue = { r: ramp('#c0505a') };
  shapes.forEach(p => { const m = p.mat; if (!m || M[m]) return; M[m] = { r: ramp(m.startsWith('col#') ? m.slice(3) : '#888888') }; });
  return M;
}
/* procedural motion: every bone moves by its role, so any skeleton you build can walk, run, fly, attack and get hurt */
const GAIT = {
  idle: { sw:0, lift:0, bob:.25, tail:7, wing:0, fold:1, head:3, arm:3, sway:1, breathe:.025 },
  walk: { sw:20, lift:32, bob:.55, tail:10, wing:4, fold:1, head:2, arm:14, sway:3 },
  run:  { sw:36, lift:58, bob:1.3, tail:14, wing:18, fold:.6, head:4, arm:26, sway:3, pitch:5 },
  fly:  { sw:0, lift:0, bob:0, tail:6, wing:50, fold:0, head:3, arm:6, sway:1, tuck:1, rise:1 },
  shot: { sw:0, lift:0, bob:0, tail:4, wing:8, fold:1, head:0, arm:0, sway:0 },
};
const CANIMS = {
  idle:   { fps: 6, frames: 6, loop: true, proc: 'idle' },
  walk:   { fps: 10, frames: 8, loop: true, proc: 'walk' },
  run:    { fps: 12, frames: 8, loop: true, proc: 'run' },
  fly:    { fps: 12, frames: 8, loop: true, proc: 'fly' },
  attack: { fps: 12, frames: 7, loop: false, proc: 'attack' },
  hurt:   { fps: 10, frames: 4, loop: false, proc: 'hurt' },
};
const bump = (t, a, b) => t <= a || t >= b ? 0 : Math.sin(Math.PI * (t - a) / (b - a));
function animateCreature(CR, anim, t) {
  const TAU = Math.PI * 2, P = { root:[0,0,0], j:{}, squash:1 }, kind = anim.proc || 'none';
  const gk = GAIT[kind] || GAIT.shot, s1 = Math.sin(TAU*t), c1 = Math.cos(TAU*t), c2 = Math.cos(2*TAU*t);
  const wind = kind === 'attack' ? bump(t, 0, .5) : 0, hit = kind === 'attack' ? bump(t, .35, .9) : 0;
  const hurt = kind === 'hurt' ? (t < .3 ? Math.sin(t / .3 * Math.PI / 2) : 1 - .75 * (t - .3) / .7) : 0;
  if (kind !== 'none') {
    P.root[1] = kind === 'idle' ? -gk.bob * (1 - c1) / 2 : -gk.bob * (1 - c2) / 2;
    if (gk.breathe) P.squash = 1 + gk.breathe * c1;
    if (gk.rise) P.root[1] += 2 + .8 * Math.sin(TAU*t + 1);
    P.root[2] += -1.0*wind + 2.0*hit - 1.6*hurt; P.root[1] += -.4*wind - .5*hurt; P.squash *= 1 - .06*wind + .04*hit - .1*hurt;
  }
  const add = (n, e) => { const o = P.j[n] || (P.j[n] = [0,0,0]); o[0] += e[0]; o[1] += e[1]; o[2] += e[2]; };
  const acc = {};
  for (const b of CR.bones) {
    if (kind === 'none') break;
    const amp = b.amp == null ? 1 : +b.amp, role = b.role, lvl = b.lvl, bend = b.bend == null ? 1 : +b.bend;
    const sg = b.mir ? flipX(nz(b.seg) || [0,-4,0]) : (nz(b.seg) || [0,-4,0]), th = TAU * (t + (+b.phase || 0));
    let e = [0,0,0];
    if (!b.parent) e = add3(e, sc3([(gk.pitch || 0) * Math.sin(2*TAU*t) - 6*wind + 8*hit - 12*hurt, 0, 4*hurt], b.rootAmp == null ? 1 : +b.rootAmp));
    if (role === 'leg' || role === 'arm') {
      const sn = norm3(sg); let S = [sn[1], -sn[0], 0]; const sl = len3(S); S = sl < .2 ? [-1,0,0] : sc3(S, 1 / sl);
      const L = [-sn[2], 0, sn[0]], vert = Math.abs(sn[1]), arm = role === 'arm', swing = Math.sin(th), lift = Math.max(0, Math.cos(th));
      if (lvl === 0) {
        e = add3(e, add3(sc3(S, (arm ? gk.arm : gk.sw) * amp * swing), sc3(L, gk.lift * amp * (arm ? .3 : .6) * lift)));
        if (gk.tuck && !arm) e = add3(e, add3(sc3(S, -35), sc3(L, 25)));
        if (arm) e = add3(e, add3(sc3(L, (55*wind - 10*hit + 25*hurt) * amp), sc3(S, (40*wind - 25*hit) * amp)));
        else e = add3(e, sc3(L, 8*hurt));
      } else {
        const K = gk.lift * amp * (arm ? .3 : 1) * (lvl === 1 ? 1 : .5);
        e = add3(e, add3(sc3(S, -bend * K * lift * vert), sc3(L, .5 * K * lift)));
        if (gk.tuck && !arm) e = add3(e, sc3(S, -bend * 60 * vert));
        if (arm) e = add3(e, sc3(S, -bend * (30*wind - 10*hit) * amp * Math.max(vert, .4)));
      }
      const pa = b.parent && CR.by[b.parent]; acc[b.name] = (pa && (pa.role === 'leg' || pa.role === 'arm') ? acc[pa.name] || 0 : 0) + (b.mir ? e[0] : e[0]);
    }
    else if (role === 'foot') { const pa = b.parent && CR.by[b.parent]; e[0] -= (acc[b.parent] || 0) * .85; }
    else if (role === 'spine') { if (b.parent) e[1] += (gk.sway || 0) * amp * Math.sin(TAU*t - lvl*.9); else e[1] += (gk.sway || 0) * .5 * amp * s1; }
    else if (role === 'tail') { e[1] += gk.tail * amp * Math.sin(TAU*t - lvl*.9); if (lvl === 0) e[0] += (15*wind - 8*hurt) * (b.lift == null ? 1 : +b.lift); }
    else if (role === 'neck') e[0] += gk.head * .5 * c2 + (12*hit - 10*wind - 12*hurt) * amp;
    else if (role === 'head') { e[0] += gk.head * .6 * Math.sin(TAU*t + 1) + (10*hit - 8*wind - 14*hurt) * amp; if (kind === 'idle') e[1] += 5 * amp * s1; e[2] += 5 * hurt; }
    else if (role === 'jaw') e[0] += bend * amp * (38*wind + 18*hurt + (kind === 'run' ? 8 : kind === 'idle' ? 2 * (1 + s1) : 0));
    else if (role === 'pincer') e[1] += bend * amp * (kind === 'idle' ? 8 + 8*s1 : kind === 'attack' ? 35*wind : kind === 'hurt' ? 20*hurt : 6 + 6*Math.sin(2*TAU*t));
    else if (role === 'wing') {
      const fold = b.fold == null ? 75 : +b.fold, flap = Math.sin(TAU*t - lvl*.9);
      if (lvl === 0) { e[1] += (kind === 'attack' ? (1 - wind) * fold * .4 : kind === 'hurt' ? fold * (1 - .5*hurt) : gk.fold * fold); e[2] += gk.wing * amp * flap + (40*wind - 20*hit + 25*hurt) * amp; }
      else e[2] += .6 * gk.wing * amp * flap;
    }
    else if (role === 'ear') { e[2] += 5 * amp * Math.sin(2*TAU*t + lvl) * (kind === 'idle' ? 1 : .5); e[0] -= 20 * hurt; }
    if (b.mir) e = [e[0], -e[1], -e[2]];
    if (e[0] || e[1] || e[2]) add(b.name, e);
  }
  if (anim.keys && anim.keys.length) { const kp = poseAt(anim, t);
    for (const n in kp.j) add(n, kp.j[n]); P.root = add3(P.root, kp.root); P.squash *= kp.squash == null ? 1 : kp.squash; }
  return { pose: P, sec: {} };
}
function renderPortraitCreature(R, opt) {
  const c = R.character, size = opt.size || [96, 96], CR = creatureRig(c);
  const ex = typeof opt.expr === 'string' ? EXPRESSIONS[opt.expr] : Object.assign({}, EXPRESSIONS.neutral, opt.expr || {});
  const yaw = opt.yaw != null ? opt.yaw : 30, pitch = opt.pitch != null ? opt.pitch : 6;
  const hb = CR.bones.find(b => b.role === 'head') || CR.bones[0], mo = ex.mouth || {}, pose = { root:[0,0,0], j:{}, squash:1 };
  pose.j[hb.name] = (ex.head || [0,0,0]).slice();
  CR.bones.filter(b => b.role === 'jaw').forEach(b => { pose.j[b.name] = [(b.bend == null ? 1 : +b.bend) * (40 * (mo.open || 0) + (mo.round ? 8 : 0)), 0, 0]; });
  CR.bones.filter(b => b.role === 'ear').forEach(b => { pose.j[b.name] = [(ex.brow && ex.brow.tilt > .4) ? -25 : (ex.brow && ex.brow.raise > .3) ? 10 : 0, 0, 0]; });
  const T = solveCreature(CR, pose, yaw), sub = new Set([hb.name]); if (hb.role === 'head') CR.bones.forEach(b => { if (b.parent && sub.has(b.parent)) sub.add(b.name); });
  let u0 = 1e9, u1 = -1e9, v0 = 1e9, v1 = -1e9; const pit = pitch * D2R, up = [0, Math.cos(pit), -Math.sin(pit)];
  for (const s of creatureShapes(CR, c, null)) { if (!sub.has(s.j)) continue; const tf = T[s.j], w = add3(mv(tf.R, s.bc), tf.t), r = s.br - .5, u = w[0], v = dot3(w, up);
    u0 = Math.min(u0, u - r); u1 = Math.max(u1, u + r); v0 = Math.min(v0, v - r); v1 = Math.max(v1, v + r); }
  const span = opt.span || Math.max(u1 - u0, v1 - v0) * 1.5 + 2, cu = (u0 + u1) / 2, cv = (v0 + v1) / 2 - span * .04;
  const center = [cu, cv * Math.cos(pit), -cv * Math.sin(pit)];
  return renderFrame(R, { size, pose, expr: ex, yaw, camera: { center, scale: size[1] / span, pitch } });
}
const CPRESETS = {
  bear: { rig:'creature', name:'Brown bear', size:[64,48], colors:{ body:'#7a5236', belly:'#a37650', accent:'#4e3322', dark:'#24180f', horn:'#e8dcc4', claw:'#e8dcc4' }, eyes:'#140c08',
    bones:[
      { name:'body', role:'spine', at:[0,13,-7], seg:[0,1.5,13], r:[7.2,7.6], belly:true },
      { name:'neck', parent:'body', role:'neck', seg:[0,1,4], r:[5.6,4.6] },
      { name:'head', parent:'neck', role:'head', seg:[0,-.5,3], r:[4.2,3.4], parts:[
        { shape:'cap', a:[0,-1.2,3], b:[0,-1.8,7], r1:2.4, r2:1.8, mat:'belly' }, { shape:'sph', c:[0,-1.4,8.6], r:1, mat:'dark', snap:true },
        { shape:'sph', c:[3,3.4,.8], r:1.5, mirror:true }, { shape:'sph', c:[3.1,3.5,1.3], r:.75, mat:'dark', mirror:true }, { shape:'sph', c:[1.9,1,3.9], r:.7, mat:'eye', mirror:true } ] },
      { name:'jaw', parent:'head', role:'jaw', at:[0,-2.3,2.6], seg:[0,-.3,3.4], r:[1.6,1.2], mat:'belly' },
      { name:'frontLeg', parent:'body', role:'leg', mirror:true, phase:.25, at:[4.6,-2,12], seg:[0,-6.5,0], r:[3.3,2.8] },
      { name:'frontShin', parent:'frontLeg', role:'leg', seg:[0,-5.5,.3], r:[2.8,2.5] },
      { name:'frontPaw', parent:'frontShin', role:'foot', seg:[0,-.6,2.2], r:[2.6,2.3], mat:'accent', parts:[{ shape:'cone', a:[0,-1.6,2.6], b:[0,-2.2,4], ra:.5, rb:.1, mat:'claw' }] },
      { name:'hindLeg', parent:'body', role:'leg', mirror:true, phase:0, at:[4.6,-1,1], seg:[0,-6.8,-1], r:[3.8,3] },
      { name:'hindShin', parent:'hindLeg', role:'leg', seg:[0,-6.2,1], r:[2.9,2.5] },
      { name:'hindPaw', parent:'hindShin', role:'foot', seg:[0,-.6,2.2], r:[2.6,2.3], mat:'accent' },
      { name:'tail', parent:'body', role:'tail', at:[0,1,-.5], seg:[0,.5,-2.4], r:[1.5,1.1] } ] },
  lion: { rig:'creature', name:'Lion', size:[64,48], colors:{ body:'#c89a52', belly:'#e4c88e', accent:'#7a4a22', dark:'#3a2418', horn:'#e8dcc4', claw:'#e8dcc4' }, eyes:'#2a1a0a',
    bones:[
      { name:'body', role:'spine', at:[0,15,-8], seg:[0,1,15], r:[5.4,6], belly:true },
      { name:'neck', parent:'body', role:'neck', seg:[0,2.5,3.5], r:[4.6,4], parts:[{ shape:'sph', c:[0,1.8,1.4], r:6.2, mat:'accent', k:1.2 }] },
      { name:'head', parent:'neck', role:'head', seg:[0,-.5,4], r:[3.8,3.2], parts:[
        { shape:'sph', c:[0,1.2,-.4], r:5.2, mat:'accent', k:1.2 }, { shape:'cap', a:[0,-1,3], b:[0,-1.6,6.2], r1:2.2, r2:1.7, mat:'belly' },
        { shape:'sph', c:[0,-.9,6.4], r:.8, mat:'dark' }, { shape:'sph', c:[2.7,3.6,.8], r:1.1, mirror:true }, { shape:'sph', c:[1.7,.8,3.4], r:.6, mat:'eye', mirror:true } ] },
      { name:'jaw', parent:'head', role:'jaw', at:[0,-1.9,2.8], seg:[0,-.2,3], r:[1.5,1.1], mat:'belly' },
      { name:'frontLeg', parent:'body', role:'leg', mirror:true, phase:.25, at:[3.6,-2,14], seg:[0,-7.5,0], r:[2.6,2.1] },
      { name:'frontShin', parent:'frontLeg', role:'leg', seg:[0,-7,.3], r:[2,1.8] },
      { name:'frontPaw', parent:'frontShin', role:'foot', seg:[0,-.4,2], r:[1.9,1.7] },
      { name:'hindLeg', parent:'body', role:'leg', mirror:true, phase:0, at:[3.6,-1,1], seg:[0,-7.5,-1.5], r:[3.2,2.3] },
      { name:'hindShin', parent:'hindLeg', role:'leg', seg:[0,-8,1.5], r:[2.1,1.8] },
      { name:'hindPaw', parent:'hindShin', role:'foot', seg:[0,-.4,2], r:[1.9,1.7] },
      { name:'tail1', parent:'body', role:'tail', at:[0,1.5,-.8], seg:[0,-2,-4], r:[1,.8] },
      { name:'tail2', parent:'tail1', role:'tail', seg:[0,-3,-3], r:[.8,.7] },
      { name:'tail3', parent:'tail2', role:'tail', seg:[0,-2,-3], r:[.7,.6], parts:[{ shape:'sph', c:[0,-2.2,-3.4], r:1.4, mat:'accent' }] } ] },
  wolf: { rig:'creature', name:'Grey wolf', size:[64,48], colors:{ body:'#7c7f86', belly:'#d6d2c8', accent:'#4a4c52', dark:'#202024', horn:'#e8e4da', claw:'#2a2a2e' }, eyes:'#e0b030',
    bones:[
      { name:'body', role:'spine', at:[0,14,-7], seg:[0,1,13], r:[4.6,5.2], belly:true },
      { name:'neck', parent:'body', role:'neck', seg:[0,3,3.5], r:[3.8,3.2] },
      { name:'head', parent:'neck', role:'head', seg:[0,0,3.5], r:[3.4,2.6], parts:[
        { shape:'cap', a:[0,-.8,2.5], b:[0,-1.2,7], r1:1.9, r2:1.1 }, { shape:'sph', c:[0,-1,7.1], r:.7, mat:'dark' },
        { shape:'cone', a:[1.8,2.2,0], b:[2.4,5.6,-.4], ra:1.3, rb:.15, mirror:true, mat:'accent' }, { shape:'sph', c:[1.5,.9,3], r:.55, mat:'eye', mirror:true } ] },
      { name:'jaw', parent:'head', role:'jaw', at:[0,-1.7,2.4], seg:[0,-.4,4], r:[1.2,.8], mat:'belly' },
      { name:'frontLeg', parent:'body', role:'leg', mirror:true, phase:.25, at:[3,-2,12], seg:[0,-7,0], r:[2.1,1.7] },
      { name:'frontShin', parent:'frontLeg', role:'leg', seg:[0,-6.5,.3], r:[1.6,1.4] },
      { name:'frontPaw', parent:'frontShin', role:'foot', seg:[0,-.3,1.8], r:[1.5,1.3], mat:'accent' },
      { name:'hindLeg', parent:'body', role:'leg', mirror:true, phase:0, at:[3,-1,.5], seg:[0,-6.5,-2], r:[2.8,1.9] },
      { name:'hindShin', parent:'hindLeg', role:'leg', seg:[0,-8,2], r:[1.7,1.4] },
      { name:'hindPaw', parent:'hindShin', role:'foot', seg:[0,-.3,1.8], r:[1.5,1.3], mat:'accent' },
      { name:'tail1', parent:'body', role:'tail', at:[0,1,-.5], seg:[0,-1,-4], r:[1.6,2] },
      { name:'tail2', parent:'tail1', role:'tail', seg:[0,-3,-3.5], r:[2,1.1], mat:'accent' } ] },
  crab: { rig:'creature', name:'Red crab', size:[64,48], colors:{ body:'#c8442c', belly:'#eab07c', accent:'#e0703c', dark:'#4a1610', horn:'#f0d8b8', claw:'#7a2418' }, eyes:'#141010',
    bones:[
      { name:'body', role:'spine', at:[0,6,0], seg:[0,0,1], shape:'ell', r:[8,3.4,6.2], belly:true, parts:[
        { shape:'cap', a:[1.6,2.4,4.4], b:[2,5,5.2], r1:.55, r2:.45, mirror:true }, { shape:'sph', c:[2,5.3,5.3], r:.85, mat:'eye', mirror:true, snap:false },
        { shape:'sph', c:[3.4,2.2,1.6], r:1.1, mat:'accent', mirror:true }, { shape:'sph', c:[0,2.8,-.5], r:1.3, mat:'accent' } ] },
      ...[0,1,2,3].flatMap(i => [
        { name:'leg' + (i+1), parent:'body', role:'leg', mirror:true, phase: i % 2 ? .5 : 0, at:[6.4,-.6,2.6 - i*2.2], seg:[4.2,2.2,(1.5 - i)*.8], r:[1,.85] },
        { name:'leg' + (i+1) + 'Tip', parent:'leg' + (i+1), role:'leg', seg:[3,-7.2,(1.5 - i)*.9], r:[.85,.35] } ]),
      { name:'claw', parent:'body', role:'arm', mirror:true, phase:.25, at:[5.2,0,4.4], seg:[2.6,.8,1.4], r:[1.3,1.1] },
      { name:'clawFore', parent:'claw', role:'arm', seg:[.4,.6,2.2], r:[1.15,1.4] },
      { name:'clawHand', parent:'clawFore', role:'none', seg:[0,0,2.2], shape:'ell', r:[2.2,1.8,2.2], mat:'accent', parts:[{ shape:'cone', a:[.9,0,2], b:[.7,0,4.4], ra:1, rb:.2, mat:'claw' }] },
      { name:'pincer', parent:'clawHand', role:'pincer', bend:-1, at:[-.8,0,1.6], seg:[-.3,0,2.8], shape:'cone', r:[.85,.15], mat:'claw' } ] },
  spider: { rig:'creature', name:'Cave spider', size:[64,48], colors:{ body:'#34303a', belly:'#5a3a4a', accent:'#b0303a', dark:'#161418', horn:'#d8d0c0', claw:'#161418' }, eyes:'#ff4050',
    bones:[
      { name:'body', role:'spine', at:[0,7,0], seg:[0,0,4], shape:'ell', r:[3.2,2.4,3], parts:[
        { shape:'sph', c:[.9,1.3,3.8], r:.45, mat:'eye', mirror:true }, { shape:'sph', c:[.4,1.6,4.1], r:.35, mat:'eye', mirror:true },
        { shape:'cone', a:[.6,-.8,3.6], b:[.5,-2.2,4.2], ra:.5, rb:.1, mat:'claw', mirror:true } ] },
      { name:'abdomen', parent:'body', role:'tail', amp:.3, at:[0,.6,-.4], seg:[0,1,-6], shape:'ell', r:[4.4,3.8,5], pattern:'stripes', patternMat:'accent', patternScale:.7 },
      ...[0,1,2,3].flatMap(i => [
        { name:'leg' + (i+1), parent:'body', role:'leg', mirror:true, phase: i % 2 ? .5 : 0, at:[2.2,.2,3.2 - i*1.5], seg:[5,4,(1.5 - i)*1.8], r:[.7,.6] },
        { name:'leg' + (i+1) + 'Tip', parent:'leg' + (i+1), role:'leg', seg:[3,-9.5,(1.5 - i)*1.2], r:[.6,.3] } ]) ] },
  raven: { rig:'creature', name:'Raven', size:[48,48], colors:{ body:'#26262e', belly:'#383848', accent:'#3a3a5a', dark:'#101014', horn:'#2c2c32', claw:'#4a4038' }, eyes:'#e8c860',
    bones:[
      { name:'body', role:'spine', at:[0,7,-2], seg:[0,1.5,5], shape:'ell', r:[3.4,3.6,4.8], belly:true },
      { name:'neck', parent:'body', role:'neck', at:[0,2.8,4.3], seg:[0,2,.8], r:[2.2,2] },
      { name:'head', parent:'neck', role:'head', seg:[0,.4,.8], shape:'sph', r:[2.4], parts:[
        { shape:'cone', a:[0,.2,2.2], b:[0,-.3,5.4], ra:1, rb:.1, mat:'horn' }, { shape:'sph', c:[1.4,.9,1.4], r:.45, mat:'eye', mirror:true } ] },
      { name:'wing', parent:'body', role:'wing', mirror:true, at:[2.4,2.6,3.2], seg:[5,.6,-1], r:[1.4,1], parts:[{ shape:'ell', c:[2.6,.2,-1.8], r:[3,.5,2.4] }] },
      { name:'wingTip', parent:'wing', role:'wing', seg:[4.5,-.2,-1.4], r:[1,.4], mat:'accent', parts:[{ shape:'ell', c:[2.4,0,-2], r:[2.8,.4,2.4], mat:'accent' }] },
      { name:'tail', parent:'body', role:'tail', amp:.4, at:[0,1.2,-.8], seg:[0,-1,-4.5], shape:'ell', r:[1.8,.5,2.6], mat:'accent' },
      { name:'leg', parent:'body', role:'leg', mirror:true, phase:0, at:[1.3,-2.4,2.4], seg:[0,-2.4,.2], r:[.9,.6] },
      { name:'shin', parent:'leg', role:'leg', seg:[0,-2.6,0], r:[.45,.4], mat:'claw' },
      { name:'foot', parent:'shin', role:'foot', seg:[0,0,1.6], r:[.45,.35], mat:'claw', parts:[{ shape:'cap', a:[0,0,0], b:[.9,0,1.2], r1:.35, r2:.25, mat:'claw', mirror:true }] } ] },
  serpent: { rig:'creature', name:'Jungle serpent', size:[64,48], colors:{ body:'#4a7a3a', belly:'#d8c87a', accent:'#2e5a26', dark:'#1a2a14', horn:'#f0ead8', claw:'#1a2a14' }, eyes:'#e8c030',
    bones:[
      { name:'body1', role:'spine', rootAmp:.1, at:[0,2.3,0], seg:[0,0,-4], r:[2.3,2.1], belly:true, pattern:'stripes', patternMat:'accent', patternScale:.8 },
      { name:'neck', parent:'body1', role:'neck', at:[0,0,0], seg:[0,1.8,4], r:[2.1,2], belly:true },
      { name:'head', parent:'neck', role:'head', seg:[0,.3,3.5], r:[2.4,1.8], parts:[{ shape:'sph', c:[1.4,1.2,1.4], r:.55, mat:'eye', mirror:true }] },
      { name:'jaw', parent:'head', role:'jaw', at:[0,-1,.4], seg:[0,-.2,3.2], r:[1.7,1.1], mat:'belly' },
      ...[1,2,3,4,5,6].map(i => ({ name:'body' + (i+1), parent:'body' + i, role:'tail', amp:1.5, lift:0, seg:[0,0,-4], r:[2.1 - (i-1)*.28, 2.1 - i*.28], belly:true, pattern:'stripes', patternMat:'accent', patternScale:.8 })) ] },
};

Object.assign(PRESETS, CPRESETS);

/* ---------------- renderer ---------------- */
function materials(c) {
  const R = { skin:ramp(c.skin), hair:ramp(c.hair.color), beard:ramp(c.facial.color), top:ramp(c.top.color), outer:ramp(c.outer.color),
    pants:ramp(c.lower.color), belt:ramp(c.belt.color), buckle:ramp('#c9ad6a'), boots:ramp(c.boots), hat:ramp(c.hat.color), horn:ramp(c.horns.color) };
  const M = { skin:{r:R.skin}, hair:{r:R.hair,n:1}, beard:{r:R.beard,n:1}, stubble:{r:ramp(rgb2hex(mixRGB(hex2rgb(c.skin), hex2rgb(c.facial.color), .35)))},
    top:{r:R.top}, outer:{r:R.outer}, outer2:{r:R.outer,o:1}, pants:{r:R.pants}, dress:{r:R.pants}, belt:{r:R.belt}, buckle:{r:R.buckle},
    boots:{r:R.boots}, sole:{r:R.boots,o:2}, hat:{r:R.hat}, horn:{r:R.horn}, tie:{r:R.hair,o:2},
    eye:{f:hex2rgb(c.eyes)}, brow:{f:mixRGB((c.hair.style === 'none' ? R.beard : R.hair)[3], hex2rgb(c.outline), .35)}, mouth:{f:mixRGB(R.skin[2], [140,60,60], .35)}, shine:{f:[255,255,255]}, blush:{f:mixRGB(R.skin[1], [235,110,120], .45)},
    lid:{f:mixRGB(hex2rgb(c.outline), R.skin[3], .25)}, lidlow:{f:R.skin[2]}, eyewhite:{f:[240,236,228]}, eyeshade:{f:[206,200,198]},
    iris:{f:hex2rgb(c.eyes)}, irisrim:{f:ramp(c.eyes)[3]}, pupil:{f:mixRGB(ramp(c.eyes)[3], [10,8,8], .6)},
    nostril:{f:R.skin[3]}, mouthin:{f:[74,30,34]}, teeth:{f:[240,234,222]}, mouthline:{f:mixRGB(R.skin[3], [90,30,30], .3)}, lip:{f:R.skin[2]} };
  (c.extras || []).forEach((e, i) => { const k = e.mat || ('x' + i); if (!M[k]) M[k] = { r: ramp(e.color || '#888888') }; });
  return M;
}
function renderFrame(spec, opt) {
  const R = spec.character && spec.view && spec.anims ? spec : resolve(spec); opt = opt || {};
  const c = R.character, v = R.view, W = opt.size ? opt.size[0] : v.size[0], H = opt.size ? opt.size[1] : v.size[1];
  const animName = opt.anim || Object.keys(R.anims)[0] || 'idle'; const anim = R.anims[animName] || ANIMS.idle;
  const dirs = directions(v), dir = typeof opt.dir === 'number' ? dirs[opt.dir] : (dirs.find(d => d[0] === opt.dir) || dirs[v.mode === 'side' ? 0 : 1] || dirs[0]);
  const t = opt.t != null ? opt.t : frameT(anim, opt.frame || 0);
  const isAsset = c.rig === 'asset', isC = c.rig === 'creature' || isAsset;
  const CR = isC ? creatureRig(c) : null, yawv = opt.yaw != null ? opt.yaw : dir[1];
  let cam = opt.camera;
  if (!cam && isAsset && v.span) {
    const center = mv(rotM(0, yawv, 0), add3(v.center || [0, 0, 0], CR.shift));
    cam = {center, scale: Math.min(W / v.span[0], H / v.span[1]) * v.zoom, pitch: pitchOf(v)};
  }
  const am = opt.pose ? { pose: Object.assign({ root:[0,0,0], j:{}, squash:1 }, JSON.parse(JSON.stringify(opt.pose))), sec: { braid:[0,0] } } : isC ? animateCreature(CR, anim, t) : animate(anim, t, v.secondary);
  const pose = am.pose, sec = am.sec; if (opt.expr) sec.expr = opt.expr;
  if (isC) { sec.eyeOpen = opt.expr && opt.expr.eye ? opt.expr.eye.open : 1; sec.portrait = !!cam; }
  const shapes = isC ? creatureShapes(CR, c, sec) : buildShapes(c, sec), T = isC ? solveCreature(CR, pose, yawv) : solve(skeleton(c), pose, yawv), M = isC ? cmaterials(c, shapes) : materials(c);
  const T0 = T.chest || T[Object.keys(T)[0]];
  const matKeys = Object.keys(M), matIdx = {}; matKeys.forEach((k, i) => matIdx[k] = i);
  const groups = {}; let ng = 0;
  for (const p of shapes) { const tf = T[p.j] || T0; p.R = tf.R; p.t = tf.t; p.iR = tr(tf.R); if (!(p.g in groups)) groups[p.g] = { id: ng++, k: p.k || .001 }; p.gi = groups[p.g].id; p.wc = add3(mv(tf.R, p.bc), tf.t); }
  const gk = new Float64Array(ng); for (const g in groups) gk[groups[g].id] = groups[g].k;
  const pit = (cam && cam.pitch != null ? cam.pitch : pitchOf(v)) * D2R, fwd = [0, -Math.sin(pit), -Math.cos(pit)], up = [0, Math.cos(pit), -Math.sin(pit)], right = [1, 0, 0];
  let s, ay;
  if (cam) { s = cam.scale; ay = H/2; }
  else if (isC) { const sp = Math.abs(Math.sin(pit)), cp = Math.cos(pit), top = CR.top * 1.08, RR = CR.R * 1.04;
    s = Math.min((H - 6) / (top*cp + 2*RR*sp), (W - 4) / (2*RR)) * v.zoom;
    ay = isAsset ? H / 2 + CR.top / 2 * cp * s : H - 3 - RR*sp*s; }
  else { const hb = c.body, Hh = hb.height, tot = 28*Hh*(hb.legs||1) + 3*Hh + 18.5*Hh*(hb.torso||1) + 10.2*hb.head*1.12; s = (H - 6) / tot * v.zoom; ay = H - 3; }
  const ox = cam ? dot3(cam.center, right) : 0, oy = cam ? dot3(cam.center, up) : 0, sqY = clamp(pose.squash || 1, .5, 1.6), sqX = 1 / Math.sqrt(sqY), sqD = Math.min(sqX, sqY);
  let Lc = cam ? norm3([v.light === 'right' ? .4 : -.4, .55, .75]) : norm3([v.light === 'right' ? .55 : -.55, .7, .45]); const Lw = norm3(add3(add3(sc3(right, Lc[0]), sc3(up, Lc[1])), sc3(fwd, -Lc[2])));
  for (const p of shapes) { const w = [p.wc[0]*sqX, p.wc[1]*sqY, p.wc[2]*sqX]; p.sx = dot3(w, right); p.sy = dot3(w, up); p.sz = dot3(w, fwd); p.br2 = p.br * Math.max(sqX, sqY); }
  const N = W * H, mat = new Int16Array(N).fill(-1), lvl = new Int8Array(N), dep = new Float32Array(N), grp = new Int16Array(N).fill(-1);
  const gD = new Float64Array(ng), cand = [];
  let hitK = -1;
  const scene = (px, py, pz, n) => { px /= sqX; py /= sqY; pz /= sqX; gD.fill(1e9); let best = 1e9;
    for (let k = 0; k < n; k++) { const p = cand[k], dx = px - p.t[0], dy = py - p.t[1], dz = pz - p.t[2], iR = p.iR;
      const d = sdf(p, iR[0]*dx + iR[1]*dy + iR[2]*dz, iR[3]*dx + iR[4]*dy + iR[5]*dz, iR[6]*dx + iR[7]*dy + iR[8]*dz);
      if (d < best) { best = d; hitK = k; } const gi = p.gi, a = gD[gi]; gD[gi] = a > 1e8 ? d : smin(a, d, gk[gi]); }
    let m = 1e9; for (let g = 0; g < ng; g++) if (gD[g] < m) m = gD[g]; return m * sqD; };
  const thr = v.shades === 3 ? [.45, -.2] : [.55, .05, -.42];
  for (let j = 0; j < H; j++) for (let i = 0; i < W; i++) {
    const sx = (i + .5 - W/2) / s + ox, sy = (ay - (j + .5)) / s + oy; let n = 0, t0 = 1e9, t1 = -1e9;
    const o = add3(add3(sc3(right, sx), sc3(up, sy)), sc3(fwd, -120));
    for (const p of shapes) { const dx = p.sx - sx, dy = p.sy - sy; if (dx*dx + dy*dy < p.br2*p.br2) { cand[n++] = p; const tc = p.sz + 120; t0 = Math.min(t0, tc - p.br2); t1 = Math.max(t1, tc + p.br2); } }
    if (!n) continue;
    let tt = t0, hit = false;
    for (let it = 0; it < 110 && tt < t1; it++) { const d = scene(o[0] + fwd[0]*tt, o[1] + fwd[1]*tt, o[2] + fwd[2]*tt, n); if (d < .02) { hit = true; break; } tt += Math.max(d * .85, .02); }
    if (!hit) continue;
    const P = [o[0] + fwd[0]*tt, o[1] + fwd[1]*tt, o[2] + fwd[2]*tt]; scene(P[0], P[1], P[2], n); const hp = cand[hitK];
    const e = .04, ks = [[1,-1,-1],[-1,-1,1],[-1,1,-1],[1,1,1]]; let nr = [0,0,0];
    for (const kk of ks) { const d = scene(P[0] + kk[0]*e, P[1] + kk[1]*e, P[2] + kk[2]*e, n); nr = add3(nr, sc3(kk, d)); }
    nr = norm3(nr);
    const dx = P[0]/sqX - hp.t[0], dy = P[1]/sqY - hp.t[1], dz = P[2]/sqX - hp.t[2], iR = hp.iR;
    const lx = iR[0]*dx + iR[1]*dy + iR[2]*dz, ly = iR[3]*dx + iR[4]*dy + iR[5]*dz, lz = iR[6]*dx + iR[7]*dy + iR[8]*dz;
    const mk = hp.mf ? hp.mf(lx, ly, lz) : hp.mat, md = M[mk] || M.skin;
    let val = dot3(nr, Lw); if (md.n) val += cam ? .2 * Math.sin(lx*5.5 + ly*1.1 + lz*3.3) + .08*Math.sin(lx*13 - lz*7) : .16 * Math.sin(lx*2.7 + ly*.8 + lz*1.9); if (hp.alt) val -= .4;
    if (cam) { /* ambient occlusion: darker in creases (under chin, eye sockets, hairline) */
      let occ = 0; for (const [k, w] of [[.6, 1], [1.4, .5]]) { const d = scene(P[0] + nr[0]*k, P[1] + nr[1]*k, P[2] + nr[2]*k, n); occ += w * Math.max(0, k - d) / k; }
      val -= occ * .9; }
    if (v.dither || cam) val += ((i + j) & 1) ? .045 : -.045;
    let L = 0; while (L < thr.length && val <= thr[L]) L++; if (v.shades === 3 && L === 2) L = 2;
    const idx = j*W + i; mat[idx] = matIdx[mk] != null ? matIdx[mk] : 0; lvl[idx] = Math.min(3, L + (md.o || 0)); dep[idx] = tt; grp[idx] = hp.gi;
  }
  /* interior lines: a pixel just behind a nearer part of a different group gets the deep shade */
  if (v.lines) { const L2 = lvl.slice();
    for (let j = 0; j < H; j++) for (let i = 0; i < W; i++) { const a = j*W + i; if (mat[a] < 0) continue;
      for (const [di, dj] of [[1,0],[-1,0],[0,1],[0,-1]]) { const x = i + di, y = j + dj; if (x < 0 || y < 0 || x >= W || y >= H) continue; const b = y*W + x;
        if (mat[b] >= 0 && grp[b] !== grp[a] && dep[b] < dep[a] - 2.2) { L2[a] = 3; break; } } }
    lvl.set(L2); }
  const rgba = new Uint8ClampedArray(N * 4), oc = hex2rgb(c.outline), col = (m, l) => { const md = M[matKeys[m]]; return md.f || md.r[l]; };
  for (let a = 0; a < N; a++) if (mat[a] >= 0) { const cc = col(mat[a], lvl[a]); rgba[a*4] = cc[0]; rgba[a*4+1] = cc[1]; rgba[a*4+2] = cc[2]; rgba[a*4+3] = 255; }
  if (v.outline !== 'none') for (let j = 0; j < H; j++) for (let i = 0; i < W; i++) { const a = j*W + i; if (mat[a] >= 0) continue;
    for (const [di, dj] of [[1,0],[-1,0],[0,1],[0,-1]]) { const x = i + di, y = j + dj; if (x < 0 || y < 0 || x >= W || y >= H) continue; const b = y*W + x;
      if (mat[b] >= 0) { const cc = v.outline === 'black' ? oc : mixRGB(col(mat[b], 3), oc, .55); rgba[a*4] = cc[0]; rgba[a*4+1] = cc[1]; rgba[a*4+2] = cc[2]; rgba[a*4+3] = 255; break; } } }
  return { w: W, h: H, rgba, anim: animName, dir: dir[0], t };
}
/* close-up portraits with expressions */
const EXPRESSIONS = {
  neutral:   { eye:{ open:1, look:[.12,0] }, brow:{ tilt:0, raise:0 }, mouth:{ curve:.02, open:0, width:1 }, head:[0,0,0] },
  happy:     { eye:{ open:.8, look:[.12,0], smile:.35 }, brow:{ tilt:-.15, raise:.18 }, mouth:{ curve:.42, open:.38, width:1.15 }, blush:true, head:[-3,0,4] },
  stern:     { eye:{ open:.78, look:[.22,0] }, brow:{ tilt:.5, raise:-.18 }, mouth:{ curve:-.12, open:0, width:.9 }, head:[4,0,0] },
  sad:       { eye:{ open:.72, look:[.06,-.18] }, brow:{ tilt:-.55, raise:.18 }, mouth:{ curve:-.3, open:0, width:.85 }, head:[9,0,-4] },
  surprised: { eye:{ open:1.25, look:[0,0], small:true }, brow:{ tilt:-.1, raise:.6 }, mouth:{ round:true, open:.8 }, head:[-6,0,0] },
  angry:     { eye:{ open:.85, look:[.2,0] }, brow:{ tilt:.8, raise:-.32 }, mouth:{ curve:-.32, open:.5, width:1.05 }, head:[5,0,2] },
};
function renderPortrait(spec, opt) {
  const R = resolve(spec); opt = opt || {};
  if (R.character.rig === 'asset') return renderFrame(R, {size: opt.size, yaw: opt.yaw});
  if (R.character.rig === 'creature') return renderPortraitCreature(R, opt);
  const c = R.character, size = opt.size || [96, 96];
  const ex = typeof opt.expr === 'string' ? EXPRESSIONS[opt.expr] : Object.assign({}, EXPRESSIONS.neutral, opt.expr || {});
  const yaw = opt.yaw != null ? opt.yaw : 22, pitch = opt.pitch != null ? opt.pitch : 4;
  const pose = { root:[0,0,0], j:{ head: ex.head || [0,0,0], neck:[(ex.head||[0])[0]*.3,0,0], shR:[0,0,-6], shL:[0,0,6] } };
  const T = solve(skeleton(c), pose, yaw), hs = c.body.head*1.12, hc = add3(T.head.t, mv(T.head.R, [0, 3.2*hs, 0]));
  const span = opt.span || (17.5*hs + 6), scale = size[1] / span;
  return renderFrame(R, { size, pose, expr: ex, yaw, camera: { center: hc, scale, pitch } });
}
/* full sprite sheet: one row per (animation, direction), one column per frame, plus Aseprite-style JSON */
function renderSheet(spec, opt) {
  const R = resolve(spec); opt = opt || {}; const v = R.view, W = v.size[0], H = v.size[1];
  const names = opt.anims || Object.keys(R.anims), dirs = opt.dirs ? directions(v).filter(d => opt.dirs.includes(d[0])) : directions(v);
  const cols = Math.max(...names.map(n => R.anims[n].frames)), rows = names.length * dirs.length;
  const SW = cols * W, SH = rows * H, rgba = new Uint8ClampedArray(SW * SH * 4), frames = [], tags = []; let row = 0, idx = 0;
  for (const n of names) for (const d of dirs) { const a = R.anims[n], from = idx;
    for (let f = 0; f < a.frames; f++) { const fr = renderFrame(R, { anim: n, dir: d[0], frame: f });
      for (let y = 0; y < H; y++) rgba.set(fr.rgba.subarray(y*W*4, (y+1)*W*4), ((row*H + y)*SW + f*W)*4);
      frames.push({ filename: n + '_' + d[0] + '_' + f, frame: { x: f*W, y: row*H, w: W, h: H }, rotated: false, trimmed: false,
        spriteSourceSize: { x: 0, y: 0, w: W, h: H }, sourceSize: { w: W, h: H }, duration: Math.round(1000 / a.fps) }); idx++; }
    tags.push({ name: n + '_' + d[0], from, to: idx - 1, direction: a.loop ? 'forward' : 'forward' }); row++; }
  const meta = { app: 'SpriteRig', version: '1', image: (opt.image || 'sheet.png'), format: 'RGBA8888', size: { w: SW, h: SH }, scale: '1', frameTags: tags,
    rig: { character: R.character.name, view: v.mode, frameSize: [W, H], fps: Object.fromEntries(names.map(n => [n, R.anims[n].fps])), loop: Object.fromEntries(names.map(n => [n, !!R.anims[n].loop])) } };
  if (R.character.rig === 'asset') meta.rig.assetKind = R.character.kind;
  return { w: SW, h: SH, rgba, json: { frames, meta } };
}
/* text preview so a frame can be checked without looking at an image */
function ascii(fr) {
  const chars = '#@%&$ABCDEFGHJKLMNPQRSTUVWXYZabcdefghjkmnpqrstuvwxyz0123456789'.split(''); const map = {}, legend = []; let out = '';
  for (let y = 0; y < fr.h; y++) { let line = ''; for (let x = 0; x < fr.w; x++) { const a = (y*fr.w + x)*4; if (!fr.rgba[a+3]) { line += '.'; continue; }
      const hx = rgb2hex([fr.rgba[a], fr.rgba[a+1], fr.rgba[a+2]]); if (!map[hx]) { map[hx] = chars[legend.length % chars.length]; legend.push(map[hx] + ' ' + hx); } line += map[hx]; }
    out += line + '\n'; }
  return out + legend.join('  ');
}
const HELP = `SpriteRig: describe a character or asset in JSON, get pixel-art sprites.
spec = { character, view, animations }
 character: preset name, or { preset, ...overrides }. Presets: ${Object.keys(PRESETS).join(', ')}
   body{build fem|masc, height, head, shoulders, limbs, torso, legs, arms, eyes (size), blush} skin eyes hair{style none|short|messy|long|braid, color}
   facial{style none|stubble|beard, color} top{color, neck crew|scoop|collar} outer{style none|jacket|longcoat, color}
   lower{style pants|dress, color} belt{on,color} boots hat{on,color} horns{on,color} outline
   extras: [{shape sph|ell|cap|box|cone, joint, color, ...shape params in joint space}] e.g. sword on wrR:
     {shape:'cap', joint:'wrR', a:[0,-1.5,0], b:[0,-1.5,12], r1:.5, r2:.3, color:'#c0c8d0'}
 view: mode side|top|34, dirs 1|4|8, size [w,h], pitch, yaw (single direction), sideAngle, zoom, shades 3|4, outline selout|black|none, lines, light left|right, dither, secondary
 animations: names (${Object.keys(ANIMS).join(', ')}) or {name, base?, fps, frames, loop, keys:[{t, root:[x,y,z], squash (1 normal, <1 squashed, >1 stretched), j:{joint:[rx,ry,rz]}}]}
 joints: ${JOINTS.join(' ')}. Legs/arms: negative rx swings forward. Knee +rx bends, elbow -rx bends.
CREATURES (animals, monsters, anything): character { rig:'creature', name, colors{body,belly,accent,dark,horn,claw}, eyes, outline, bones:[...] }
  Creature presets: ${Object.keys(CPRESETS).join(', ')}. Axes: x = creature's left, y = up, z = forward (where the head faces).
  bone { name, parent (none = root), role ${ROLES.join('|')}, at:[x,y,z] joint offset from parent joint (default: parent's segment end),
         seg:[x,y,z] length+direction, shape ${CSHAPES.join('|')}, r:[r1,r2] (ell/box: [rx,ry,rz]), mat (a colour name, eye, or col#hex),
         mirror (true: makes nameL and nameR copies of the bone and everything under it), phase 0-1 (gait timing; R side adds .5),
         amp (motion amount, 1 normal), lift (tails: how far they rise in attack), rootAmp (root: how far the whole body tilts), bend (+1/-1: which way knees, jaws and pincers fold), fold (wing fold angle), belly, pattern none|stripes|spots, patternMat, patternScale,
         parts:[{shape, mat, mirror, ...shape params in bone space}] for eyes, ears, horns, snouts, claws }
  Roles drive the motion: legs step in gait order, tails and spines wave, wings fold and flap, jaws and pincers open to attack, feet stay flat.
  Creature animations: ${Object.keys(CANIMS).join(', ')}, or {name, base, keys:[{t, root, j:{boneName:[rx,ry,rz]}}]} added on top of the base motion.
ASSETS: character {rig:'asset', kind:${ASSET_KINDS.join('|')}, name, colors, outline, parts:[{shape, color, ...shape dimensions}]}
 Shapes: sph {c,r}, ell {c,r:[rx,ry,rz]}, box {c,b:[halfWidth,halfHeight,halfDepth],rad}, cap {a,b,r1,r2}, cone {a,b,ra,rb}.
 Add view.span:[width,height] and view.center:[x,y,z] for exact texture and UI framing. The default still animation bakes one frame per direction. For moving objects use bones with named joints and custom keys.
API: resolve(spec) validate(spec) renderFrame(spec,{anim,dir,frame|t}) renderSheet(spec,{anims,dirs}) renderPortrait(spec,{expr,size,yaw,pitch,span}) ascii(frame) directions(view)\n expressions: neutral happy stern sad surprised angry, or {eye{open,look[x,y],smile,small}, brow{tilt,raise}, mouth{curve,open,width,round,teeth}, blush, head[rx,ry,rz]}`;

const API = { resolve, validate, renderFrame, renderSheet, renderPortrait, expressions: EXPRESSIONS, ascii, directions, presets: PRESETS, anims: ANIMS, joints: JOINTS, help: HELP, ramp, creatureRig, creatureAnims: CANIMS, roles: ROLES, boneShapes: CSHAPES, creatureBase: CBASE, assetKinds: ASSET_KINDS, version: '1.2' };
if (typeof module !== 'undefined' && module.exports) module.exports = API; else root.SpriteRig = API;
})(typeof window !== 'undefined' ? window : this);
