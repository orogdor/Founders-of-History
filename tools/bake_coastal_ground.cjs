// Bake nine periodic swatches. RGB is surface pigment, alpha is linear relief.
// Run from the project root with Node and sharp, just like bake_hd_textures.cjs.
const sharp = require('sharp');
const path = require('path');
const size = 256;
const gutter = 16;
const pitch = size + 2 * gutter;
const width = pitch * 3;
const tau = 2 * Math.PI;
const atlas = Buffer.alloc(width * width * 4);
const wrap = (v, n) => ((v % n) + n) % n;
const clamp = v => Math.max(0, Math.min(1, v));
const mix = (a, b, t) => a + (b - a) * t;
function hash(x, y, salt) {
  let bits = Math.imul(x + 123, 374761393) ^ Math.imul(y - 91, 668265263) ^ Math.imul(salt, 1274126177);
  bits = Math.imul(bits ^ (bits >>> 13), 2246822519);
  return ((bits ^ (bits >>> 15)) >>> 0) / 4294967296;
}
function noise(u, v, cells, seed) {
  const x = u * cells, y = v * cells;
  const ix = Math.floor(x), iy = Math.floor(y);
  const fx = x - ix, fy = y - iy;
  const get = (a, b) => hash(wrap(ix+a, cells), wrap(iy+b, cells), seed);
  return mix(mix(get(0,0), get(1,0), fx*fx*(3-2*fx)),
             mix(get(0,1), get(1,1), fx*fx*(3-2*fx)), fy*fy*(3-2*fy));
}
// Distance to the boundary and pigment of the nearest stone or silt plate.
function cells(u, v, scale, seed) {
  const x = u * scale, y = v * scale, ix = Math.floor(x), iy = Math.floor(y);
  let nearest = Infinity, second = Infinity, tint = 0;
  for (let b = -1; b <= 1; b++) for (let a = -1; a <= 1; a++) {
    const cx = wrap(ix+a,scale), cy = wrap(iy+b,scale);
    const dx = ix+a+.12+.76*hash(cx,cy,seed)-x;
    const dy = iy+b+.12+.76*hash(cx,cy,seed+1)-y;
    const d = dx*dx+dy*dy;
    if (d < nearest) { second = nearest; nearest = d; tint = hash(cx,cy,seed+2); }
    else second = Math.min(second,d);
  }
  return {edge:Math.sqrt(second)-Math.sqrt(nearest), tint};
}
const bases = [[212,183,130],[123,119,108],[105,93,76],[94,87,63],[178,172,154],
               [224,197,146],[111,120,123],[108,125,75],[153,145,124]];
function bake(kind) {
  const tile = Buffer.alloc(size*size*4);
  for (let y=0;y<size;y++) for (let x=0;x<size;x++) {
    const u=x/size,v=y/size, seed=59+13*kind;
    const broad=noise(u,v,4,seed)-.5, fine=noise(u,v,38,seed+1)-.5;
    const grain=hash(x,y,seed+2)-.5;
    let light=(kind===0 || kind===5 ? 13 : 22)*broad+12*fine+9*grain, relief=.48+.11*broad+.09*fine;
    let ochre=0;
    const wave = (count,skew) => Math.cos(tau*(count*v+skew*u)+4.5*broad);
    if (kind===0 || kind===5) {
      // Several banks of alternating dry and wind-packed sand, not a complete
      // stripe across the whole swatch. Every phase still wraps at the apron.
      const drift=noise(u,v,3,seed+11)-.5;
      const gust=noise(u,v,7,seed+14)-.5;
      const cut=clamp(.42+1.76*gust+.75*drift);
      const slip=clamp(.20+1.54*drift-.55*gust);
      const ridge=Math.cos(tau*((kind===5?7:13)*v+(kind===5?2:4)*u)+3.3*drift+1.2*gust);
      const windward=Math.cos(tau*(5*v-3*u)+2.4*gust-1.6*drift);
      const stagger=cut*ridge+.56*slip*windward;
      const brushed=noise(u,v,9,seed+16)-.5;
      light+=5.2*stagger+7*brushed+grain*14+15*drift;
      relief+=stagger*(kind===5?.106:.083)+grain*.045+.06*brushed;
      ochre=drift*10.-brushed*4.;
    } else if (kind===2) {
      const plate=cells(u+.025*broad,v+.024*fine,13,seed+9);
      const cracks=(1-clamp(plate.edge/.13))*clamp(.42+2*broad);
      const rill=wave(6,2);
      light+=5*rill-22*cracks+8*plate.tint;
      relief+=.045*rill-.19*cracks;
    } else if (kind===4 || kind===6) {
      const limestone=kind===4;
      const plate=cells(u+.060*broad,v+.04*broad,7,seed+8);
      const bedding=Math.abs(Math.sin(Math.PI*(u+3*v)+1.7*broad));
      const cross=Math.abs(Math.sin(Math.PI*(2*u-v)+2.3*broad));
      const broken=clamp(.32+2.7*noise(u,v,3,seed+6)-.92);
      const joint=limestone ? Math.max(1-clamp(bedding/.12),(1-clamp(cross/.12))*broken)
                            : (1-clamp(plate.edge/.15))*(.43+.57*broken);
      const veil=limestone ? .14 : .72;
      const vein=wave(limestone?16:12,limestone?2:9);
      light+=28*veil*(plate.tint-.5)-37*joint+4*vein;
      relief+=.16*veil*(plate.tint-.5)-.24*joint+.035*vein;
    } else if (kind===7 || kind===3) {
      const hollow=clamp(.3+2.8*broad);
      light-=hollow*16;
      relief-=hollow*.14;
    }
    const idx=(y*size+x)*4;
    for(let k=0;k<3;k++)tile[idx+k]=Math.round(bases[kind][k]+light+ochre*[1.0,.62,-.52][k]);
    tile[idx+3]=Math.round(clamp(relief)*255);
  }
  // Periodic oriented ellipses lay stone crowns, drift stems and salt-turf blades.
  function stamp(id, rx, ry, color, bulb, strength) {
    const cx=hash(id,2,kind)*size, cy=hash(id,3,kind)*size;
    const angle=hash(id,4,kind)*Math.PI, co=Math.cos(angle), si=Math.sin(angle);
    const extentX=Math.ceil(Math.abs(rx*co)+Math.abs(ry*si));
    const extentY=Math.ceil(Math.abs(rx*si)+Math.abs(ry*co));
    for(let y=Math.floor(cy)-extentY;y<=cy+extentY;y++) for(let x=Math.floor(cx)-extentX;x<=cx+extentX;x++) {
      const dx=x-cx, dy=y-cy, a=(dx*co+dy*si)/rx, b=(-dx*si+dy*co)/ry;
      const d=a*a+b*b;
      if(d>=1) continue;
      const core=Math.sqrt(1-d), opacity=clamp(core*3.4)*strength;
      const shading=bulb*(core*.42-.40-(dx*.50+dy*.70)/Math.max(rx,ry)*.50);
      const index=(wrap(y,size)*size+wrap(x,size))*4;
      for(let k=0;k<3;k++)tile[index+k]=mix(tile[index+k],color[k]+shading+5*(hash(wrap(x,size),wrap(y,size),id)-.5),opacity);
      tile[index+3]=mix(tile[index+3],112+core*bulb,opacity);
    }
  }
  if(kind===0 || kind===5){
    // Sparse salt-bleached shell chips and small wrack caught just in the lee.
    const fragments=[[215,200,165],[179,154,117],[200,168,122],[228,213,181]];
    for(let i=0;i<280;i++){
      const u=hash(i,2,kind),v=hash(i,3,kind);
      if(noise(u,v,7,58+kind)<.46)continue;
      const length=1.1+Math.pow(hash(i,6,kind),2.0)*3.1;
      stamp(i,length,.54+hash(i,8,kind)*1.02,fragments[i%4],17,.49);
    }
  }
  if(kind===1 || kind===8){
    const shingle=kind===1, count=shingle?1600:260;
    const stones=[[154,149,135],[119,126,127],[169,151,130],[114,105,98],[136,129,125],[163,163,150]];
    for(let i=0;i<count;i++){
      const r=(shingle?2.0:2.8)+Math.pow(hash(i,5,kind),1.4)*(shingle?6.9:12);
      stamp(i,r,r*(.45+.47*hash(i,7,kind)),stones[Math.floor(hash(i,9,kind)*stones.length)],85,.98);
    }
  }
  if(kind===3 || kind===7){
    const reed=kind===3, count=reed?440:4200;
    const palette=reed?[[149,127,75],[104,88,54],[171,150,92],[123,108,64]]:
                       [[86,102,57],[113,129,68],[143,144,79],[114,117,69]];
    for(let i=0;i<count;i++){
      const length=(reed?4.5:2.5)+(reed?14:5)*hash(i,6,kind);
      stamp(i,length,(reed?.54:.38)+hash(i,8,kind)*.53,palette[i%4],25,.86);
    }
  }
  for(let y=-gutter;y<size+gutter;y++)for(let x=-gutter;x<size+gutter;x++){
    const dst=((Math.floor(kind/3)*pitch+y+gutter)*width+(kind%3)*pitch+x+gutter)*4;
    const src=(wrap(y,size)*size+wrap(x,size))*4;
    tile.copy(atlas,dst,src,src+4);
  }
}
async function main(){
  for(let layer=0;layer<9;layer++)bake(layer);
  await sharp(atlas,{raw:{width,height:width,channels:4}}).webp({quality:95,alphaQuality:92,effort:6})
    .toFile(path.resolve('assets/painted/nature/coastal_ground.webp'));
}
main().catch(error=>{console.error(error);process.exitCode=1;});
