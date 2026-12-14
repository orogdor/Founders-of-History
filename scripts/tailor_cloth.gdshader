// Native tailor shader with period cloth and armour finishes.
// UV = kanga koordinaadid meetrites, UV2 = (kaugus õmblusest, koht piki õmblust), COLOR.r = kaugus servast / 0.25.
shader_type spatial;
render_mode cull_disabled, diffuse_toon, specular_schlick_ggx;
#include "res://scripts/costume_brushwork.gdshaderinc"
#include "res://scripts/character_palette.gdshaderinc"
#include "res://scripts/armour_devices.gdshaderinc"
uniform vec3 uC1 = vec3(0.6); uniform vec3 uC2 = vec3(0.3); uniform vec3 uC3 = vec3(0.85);
uniform int uPat = 0; uniform float uScale = 0.06; uniform int uMat = 0;
uniform int uTrim = 0; uniform float uTrimW = 0.03; uniform vec3 uT1 = vec3(0.2,0.3,0.45); uniform vec3 uT2 = vec3(0.85,0.8,0.7);
uniform int uStitch = 0; uniform vec3 uStC = vec3(0.8,0.72,0.58); uniform vec4 uExtra = vec4(0.0); uniform vec4 uFab = vec4(0.0);
uniform float uGain = 1.0;
uniform int uCut = 0;
uniform vec2 uBuild;
uniform int uFinish=0;
uniform int uPaint=0;
uniform sampler2D costume_paint : filter_linear_mipmap, repeat_disable;
uniform sampler2D cut_details : filter_linear_mipmap,repeat_disable;
uniform sampler2D facings : filter_linear_mipmap,repeat_disable;
varying vec3 cut_vertex;
varying float v_height; varying float v_edge; varying vec2 v_seam;
void vertex(){
  if(uArmourFit>0.)VERTEX=fit_armour(VERTEX,UV);
  v_height=VERTEX.y;
  v_edge=COLOR.r*.25;
  v_seam=uPaint>0?vec2(v_edge,UV.x+UV.y):UV2;
  cut_vertex=COLOR.gba;
}
float h21(vec2 p){ p=fract(p*vec2(123.34,456.21)); p+=dot(p,p+45.32); return fract(p.x*p.y); }
float vnoise(vec2 p){ vec2 i=floor(p), f=fract(p); f=f*f*(3.0-2.0*f);
  return mix(mix(h21(i),h21(i+vec2(1.0,0.0)),f.x),mix(h21(i+vec2(0.0,1.0)),h21(i+vec2(1.0,1.0)),f.x),f.y); }
float fbm(vec2 p){ float a=0.5, s=0.0; for(int i=0;i<4;i++){ s+=a*vnoise(p); p*=2.03; a*=0.5; } return s; }
// kanga põhimuster (u ümber keha, v pikkuses, meetrites)
vec3 pattern(vec2 uv){
  float s=max(uScale,0.005); vec2 q=uv/s;
  if(uPat==24){
    float island=vnoise(q*0.68)+0.23*vnoise(q*2.7);
    return mix(mix(uC1,uC2,smoothstep(.43,.48,island)),uC3,smoothstep(.76,.80,island));
  }
  if(uPat==1){ float f=fract(q.y); return f<0.5?uC1:(f<0.75?uC2:uC3); }                      // põiktriibud
  if(uPat==2){ float f=fract(q.x); return f<0.55?uC1:(f<0.8?uC2:uC3); }                      // pikitriibud
  if(uPat==3){ float a=fract(q.x), b=fract(q.y);                                              // ruuduline (tartan)
    float sa=step(0.62,a)*0.6+step(0.84,a)*0.4, sb=step(0.62,b)*0.6+step(0.84,b)*0.4;
    vec3 c=uC1; c=mix(c,uC2,0.55*min(1.0,sa+sb)); float thin=step(abs(a-0.3),0.03)+step(abs(b-0.3),0.03);
    return mix(c,uC3,clamp(thin,0.0,1.0)*0.8); }
  if(uPat==4){ vec2 f=floor(q); return mod(f.x+f.y,2.0)<1.0?uC1:uC2; }                       // malev
  if(uPat==5){ float col=floor(q.x*2.0); float d=fract(q.y*3.0+(mod(col,2.0)<1.0?q.x*2.0:-q.x*2.0)); // kalasaba
    return mix(uC1,uC2,smoothstep(0.35,0.5,d)*0.55); }
  if(uPat==6){ vec2 r=abs(fract(q)-0.5); float d=r.x+r.y; return d>0.42&&d<0.5?uC2:(d<0.12?uC3:uC1); } // rombid
  if(uPat==7){ vec2 r=fract(q+vec2(0.5*floor(q.y),0.0))-0.5; return length(r)<0.18?uC2:uC1; }       // täpid
  if(uPat==8){ float f=fract(q.y+q.x*0.7); return f<0.6?uC1:(f<0.85?uC2:uC3); }                     // spiraaltriibud (mähised)
  if(uPat==9){ return uv.x<0.0?uC1:uC2; }                                                              // kilp: pooleks
  if(uPat==10){ return uv.x*uv.y<0.0?uC1:uC2; }                                                        // kilp: neljaks
  if(uPat==11){ float r=length(uv); return fract(r/max(uScale,0.02))<0.5?uC1:uC2; }                    // kilp: ringid
  if(uPat==12){ float r=length(uv), a=atan(uv.y,uv.x); return fract(r/max(uScale,0.02)*1.0-a/6.2832*2.0)<0.5?uC1:uC2; } // kilp: spiraal
  if(uPat==13){ return fract(uv.x+0.5)<0.5?uC1:uC2; }                                                  // helmed vaheldumisi
  if(uPat==14){
    float links=fabric_marks(1,uv/vec2(s*2.,s*1.44)).b;
    float detail=1.-smoothstep(.32,.85,max(fwidth(uv.x)/s,fwidth(uv.y)/(s*.72)));
    float bright=.35+.95*smoothstep(.20,.75,links);
    if(uDevice.x>.5){
      // A folded fitted sleeve can turn edge-on to its planar projection.
      // Fade the links there instead of stretching them into long stripes.
      vec2 dx=dFdx(uv),dy=dFdy(uv);
      float area=2.*abs(dx.x*dy.y-dx.y*dy.x);
      float aspect=area/max(.00000001,dot(dx,dx)+dot(dy,dy));
      detail*=smoothstep(.10,.51,aspect);
      bright=.59+.53*smoothstep(.22,.78,links);
    }
    return uC1*mix(.73,bright,detail);
  }
  if(uPat==15){
    vec2 grid=uv/vec2(s,s*3.2);
    float plate=fabric_marks(3,grid*.5).b;
    vec2 cell=fract(vec2(grid.x+.5*mod(floor(grid.y),2.),grid.y));
    float pixel=max(fwidth(grid.x),fwidth(grid.y));
    float cord=(1.-smoothstep(.014,.030+pixel*.35,abs(cell.y-.20-.095*(cell.x-.5))))*
               smoothstep(.27,.34,cell.x)*(1.-smoothstep(.66,.73,cell.x))*(1.-smoothstep(.16,.60,pixel));
    return mix(uC1*(.38+.90*plate),uC2*.90,cord);
  }
  if(uPat==16){
    float quilting=fabric_marks(0,uv/s).b;
    return uC1*(.55+.72*quilting);
  }
  if(uPat==17){ vec2 c1=vec2(abs(uv.x)-0.075,uv.y-0.2); float d=length(c1);                                     // pronksist rinnaturvis
    float rib=step(0.75,fract(d/0.018))*step(d,0.09); float sp=abs(fract(d/0.02-atan(c1.y,c1.x)/6.2832)-0.5); float spi=(d<0.07&&sp<0.12)?1.0:0.0;
    return uC1*(0.85+0.35*max(rib,spi)); }
  if(uPat==18){
    float scale_paint=fabric_marks(2,uv/vec2(s*2.,s*1.6)).b;
    return uC1*(.38+.96*scale_paint);
  }
  if(uPat==19){ float per=s; float bx=abs(fract(uv.x/per+0.5)-0.5)*per;                                           // raamkiiver (spangenhelm)
    vec3 c=uC1; if(bx<0.009){ c=uC2; if(abs(fract(uv.y/0.025)-0.5)<0.14&&bx<0.004) c=uC2*1.4; } return c; }
  if(uPat==20){ float w=uExtra.x*0.13; return (abs(uv.x)<w||abs(uv.y)<w)?uC2:uC1; }                            // kilp: rist
  if(uPat==21){ float a=atan(uv.y,uv.x); return fract(a/6.2832*8.0)<0.5?uC1:uC2; }                              // kilp: kiired
  if(uPat==22){ float r=length(uv)/max(uExtra.x,0.1), a=atan(uv.y,uv.x);                                         // kilp: kolmikspiraal
    float t=fract((a*3.0/6.2832)+r*1.6); return (r<0.92&&abs(t-0.5)<0.16)?uC2:uC1; }
  if(uPat==23){ float R=max(uExtra.x,0.1); float r=length(uv); float a=atan(uv.y,uv.x);                           // kilp: täpiring
    vec2 p2=vec2(cos(floor(a/6.2832*16.0+0.5)*6.2832/16.0),sin(floor(a/6.2832*16.0+0.5)*6.2832/16.0))*R*0.68; return (length(uv-p2)<R*0.06||r<R*0.2)?uC2:uC1; }
  return uC1;
}
// materjali pinnaviimistlus (maalitud mulje)
vec3 material(vec3 c, vec2 uv, out float spec){
  spec=0.04;
  if(uMat==0){ float w=vnoise(uv*vec2(260.0,260.0)); float t=sin(uv.x*900.0)*sin(uv.y*900.0); c*=0.9+0.12*w+0.05*t; c*=0.92+0.16*fbm(uv*14.0); } // vill
  else if(uMat==1){ float t=abs(sin(uv.x*1400.0))*abs(sin(uv.y*1400.0)); c*=0.95+0.08*t; c*=0.95+0.1*fbm(uv*10.0); spec=0.07; }   // lina
  else if(uMat==2){ float g=fbm(uv*55.0); c*=0.78+0.36*g; c*=0.9+0.18*fbm(uv*6.0); spec=0.16; }                                     // nahk
  else if(uMat==3){ float st=vnoise(vec2(uv.x*170.0,uv.y*22.0)); float cl=fbm(uv*vec2(9.0,4.0)); c*=0.55+0.6*st*cl+0.15*cl; spec=0.02; } // karusnahk
  else if(uMat==4){ c*=0.86+0.22*fbm(uv*30.0); spec=0.02; }                                                                          // vilt
  else if(uMat==5){ float f=vnoise(vec2(uv.x*240.0,uv.y*8.0)); c*=0.75+0.4*f; spec=0.05; }                                           // niin/taimekiud
  else if(uMat==6){ c*=0.85+0.25*fbm(uv*12.0); spec=0.85; }                                                                          // metall
  else if(uMat==7){ float gr=sin((uv.y+fbm(uv*vec2(6.0,40.0))*0.08)*160.0)*0.5+0.5; c*=0.72+0.3*gr; spec=0.08; }                    // puit
  else if(uMat==8){ c*=0.8+0.3*fbm(uv*40.0); spec=0.1; }                                                                             // kivi/luu
  else if(uMat==9){ c*=0.94+0.10*vnoise(uv*200.0); spec=0.07; }
  else if(uMat==10){ float weft=sin((uv.y+uv.x*.19)*530.0); c*=0.94+.10*weft; spec=.56; }
  else if(uMat==11){ c*=.81+.20*vnoise(uv*115.0); spec=.26; }
  else if(uMat==12){ c*=.91+.09*sin((uv.x+uv.y)*630.0); spec=.11; }
  else if(uMat==13){ float rib=abs(sin(uv.x*235.0+sin(uv.y*290.0))); c*=.81+.24*rib; spec=.045; }
  else if(uMat==14){ c*=.91+.11*fbm(uv*11.0); spec=.46; }
  else if(uMat==15){ c*=.94+.09*vnoise(uv*170.0); spec=.20; }
  else if(uMat==16){ vec2 cell=abs(fract(uv*75.0)-.5); c*=.95+.10*smoothstep(.42,.49,max(cell.x,cell.y)); spec=.25; }
  else if(uMat==17){ c*=.89+.14*vnoise(uv*95.0); spec=.21; }
  return c;
}
// kudumisviis: niitide üle-ja-alt muster (uFab.x), sumbub kaugelt vaadates, et ei tekiks virvendust
float pxSize(vec2 uv){ vec2 fw=fwidth(uv); return max(fw.x,fw.y); }
vec3 weave(vec3 c, vec2 uv){
  int w=int(uFab.x+0.5); if(w==0||(uMat!=0&&uMat!=1&&uMat!=9&&uMat!=12)) return c;
  float th=uMat==1?0.0016:0.0026; vec2 q=uv/th, i=floor(q), f=fract(q); float over;
  if(w==1) over=mod(i.x+i.y,2.0);                                                                   // labane
  else if(w==2) over=step(mod(i.x+i.y,4.0),1.5);                                                    // toimne (2/2)
  else if(w==3){ float ax=abs(mod(i.x,20.0)-10.0), ay=abs(mod(i.y,20.0)-10.0); over=step(mod(ax+ay,4.0),1.5); } // rombitoimne
  else { float blk=mod(floor(i.x/6.0),2.0); over=step(mod(blk<1.0?i.x+i.y:i.x-i.y,4.0),1.5); }       // kalasaba
  float prof=over>0.5?sin(f.x*3.1416):sin(f.y*3.1416);
  float fine=1.0-smoothstep(th*0.35,th*0.9,pxSize(uv));
  float sh=mix(1.0,0.8+0.26*prof+(over>0.5?0.035:-0.035),fine);
  // kaugelt nähtav makromuster (rombid, siksakid, diagonaalid)
  float mc=1.0-smoothstep(th*3.0,th*7.0,pxSize(uv));
  if(w==3){ vec2 m=uv/(th*20.0); vec2 g=abs(fract(m)-0.5); float d=abs(g.x+g.y-0.5); sh*=mix(1.0,0.9+0.1*smoothstep(0.02,0.08,d),1.0-fine*0.7); }
  if(w==4){ float bx=uv.x/(th*6.0); float z=fract(bx); float dir=mod(floor(bx),2.0)<1.0?1.0:-1.0; float dd=abs(fract((uv.y/th+dir*uv.x/th)/4.0)-0.5); sh*=mix(1.0,0.93+0.1*smoothstep(0.1,0.3,dd),mc*(1.0-fine)); }
  if(w==2){ float dd=abs(fract((uv.x+uv.y)/(th*4.0))-0.5); sh*=mix(1.0,0.95+0.08*smoothstep(0.1,0.3,dd),mc*(1.0-fine)); }
  return c*sh;
}
// kulumine (uFab.y): pleekimine, mustus allääres ja servades, plekid; metallil rooste/patiin
vec3 wear(vec3 c, vec2 uv, float edge, float resolution, inout float spec){
  float w=uFab.y; if(w<=0.001) return c;
  vec3 handling=vec3(.50,0.,.50);
  if(resolution>.002) handling=mix(handling,fabric_marks(4,uv*2.7+vec2(.17,.61)),resolution);
  float n=handling.b, n2=.22*handling.r+.78*handling.b;
  if(uMat==6){ bool br=c.r>c.b*1.3; vec3 cor=br?vec3(0.30,0.55,0.45):vec3(0.45,0.25,0.12);
    float m=smoothstep(0.7-0.2*w,0.86-0.16*w,n*0.55+n2*0.55)*min(1.0,w*1.3); c=mix(c,cor*(0.45+0.9*dot(c,vec3(0.33))),m); spec*=1.0-0.8*m; return c; }
  if(uMat==7||uMat==8){ c=mix(c,c*vec3(0.8,0.76,0.7),w*0.5*smoothstep(0.4,0.7,n)); return c; }
  float lum=dot(c,vec3(0.3,0.59,0.11)); c=mix(c,vec3(lum)*vec3(1.08,1.0,0.86)*1.18+0.03,0.48*w);
  float low=1.-smoothstep(0.0,0.6,v_height), ed=1.0-smoothstep(0.0,0.035,edge);
  float dirt=w*(0.75*low+0.45*ed)*(0.55+0.7*n2); c=mix(c,c*vec3(0.5,0.45,0.37),clamp(dirt,0.0,0.85));
  c=mix(c,c*0.8,smoothstep(0.64,0.74,n)*w*0.6);
  if(uMat==2){ c=mix(c,c*1.22+0.04,smoothstep(0.62,0.78,n2)*w*0.55); spec*=1.0-0.5*w; }
  if(uMat==3){ c*=1.0-0.25*w*smoothstep(0.5,0.8,n2); }
  return c;
}
// äärepael: d = kaugus servast (m), u = mööda serva
vec3 shieldExtra(vec3 c, vec2 uv){
  if(uExtra.x<=0.0) return c; float R=uExtra.x;
  if(uExtra.y>0.5){ float w=2.0*R/uExtra.y; float lx=abs(fract(uv.x/w)-0.5)*w; if(lx<0.0025) c*=0.55; }
  if(uExtra.z>0.5){ float r=length(uv), a=atan(uv.y,uv.x); vec2 p2=vec2(cos(floor(a/6.2832*24.0+0.5)*6.2832/24.0),sin(floor(a/6.2832*24.0+0.5)*6.2832/24.0))*(R-0.03); if(length(uv-p2)<0.0075) c=vec3(0.55,0.55,0.57); }
  return c;
}
vec3 trim(vec3 c, float d, float u, inout float spec){
  if(uTrim==0 || d>uTrimW) return c;
  float t=d/uTrimW; float q=u/max(uTrimW,0.004);
  vec3 b=uT1;
  if(uTrim==5){
    float st=vnoise(vec2(u*160.0,d*30.0));
    b=uT1*(0.55+0.6*st); // fur, never embossed
  }else if(uTrim==2 || uTrim==3 || uTrim==4 || uTrim==6){
    float tile=uTrim==6?3.:float(uTrim-2);
    float repeat_length=q*(uTrim==4?.8:(uTrim==6?.375:.5));
    float footprint=max(fwidth(repeat_length),fwidth(t)*.77);
    float near_band=1.-smoothstep(.12,.39,footprint);
    vec3 thread=uTrim==4?vec3(.78,.55,.26):uT2;
    vec3 wool=mix(uT1,thread,.20);
    if(near_band>.001){
      vec3 cuts=house_sample(vec2(tile,1.),vec2(fract(repeat_length),.115+.77*t),footprint);
      vec3 relief=uT1*(1.-.56*cuts.r);
      relief=mix(relief,mix(uT1,thread,.37),cuts.g);
      relief=mix(relief,thread*(.52+.58*cuts.b),min(1.,cuts.b*1.58));
      b=mix(wool,relief,near_band);
      if(uTrim==4)spec=max(spec,.70*cuts.b*near_band);
    }else b=wool;
  }
  float seam_light=1.-smoothstep(.015,.078,abs(t-.119));
  b*=.69+.31*smoothstep(.02,.105,min(t,1.-t))+.13*seam_light;
  return b;
}
// õmblused: v_seam.x = märgiga kaugus õmblusest (m), v_seam.y = koht piki õmblust
vec3 seam(vec3 c, inout float spec){
  float s=v_seam.x, a=v_seam.y; bool edge=false; if(s>5.0&&s<20.0){ s-=10.0; edge=true; } float asd=abs(s);
  if(uCut>0) asd=max(asd,min(cut_vertex.z,1.0-cut_vertex.z)*.11);
  if(asd>0.05) return c;
  if(edge){ return (uTrim>0 && asd<uTrimW) ? trim(c, asd, a, spec) : c*(1.0-0.25*(1.0-smoothstep(0.0,0.004,asd))); }
  if(uStitch==0) return c;
  c*=1.0-0.2*(1.0-smoothstep(0.0,0.0035,asd));
  if(uStitch==1){ if(asd<0.0017&&fract(a/0.012)<0.55) c=uStC; }
  else if(uStitch==2){ if(asd<0.0013) c=uStC*(0.82+0.18*step(0.5,fract(a/0.006))); }
  else if(uStitch==3){ float t=fract((a+s*1.2)/0.009); if(asd<0.0045&&t<0.32) c=uStC; }
  else if(uStitch==4){ float t1=abs(fract(a/0.03+s/0.026)-0.5), t2=abs(fract(a/0.03-s/0.026)-0.5); float t=min(t1,t2);
    if(asd<0.013&&t<0.09) c=uStC*(0.8+0.35*(1.0-t/0.09)); vec2 hh=vec2(fract(a/0.03)-0.5,(asd-0.013)/0.03); if(length(hh)<0.09) c=vec3(0.08); }
  else if(uStitch==5){ float z=abs(fract(a/0.012)-0.5)*4.0-1.0; if(abs(s/0.004-z)<0.38&&asd<0.0045) c=uStC; if(asd<0.0008) c=uStC*0.8; }
  else if(uStitch==6){ float t=fract((a+s*0.8)/0.02); if(asd<0.0075&&t<0.42) c=uStC*(0.8+0.4*t); }
  return c;
}

vec3 construction(vec3 c,vec2 uv,float edge,float px,bool front_face,inout float spec){
  int fastening=int(uBuild.x+.5), lining=int(uBuild.y+.5);
  if(lining>0){
    vec3 fc=lining==1?vec3(.49,.39,.29):(lining==2?vec3(.78,.74,.62):
            (lining==4?uC2*1.25:mix(uC2,uC1,.40)));
    float band=1.0-smoothstep(.008,.015,edge);
    if(lining==1)fc*=.83+.28*vnoise(uv*vec2(180.,40.));
    if(lining==5)fc*=.88+.12*smoothstep(.08,.2,abs(sin((uv.y+uv.x)*110.)*sin((uv.y-uv.x)*110.)));
    c=mix(c,fc,front_face?band:.90);
    if(lining==4)spec=max(spec,(front_face?band:1.0)*.46);
  }
  if(fastening==0)return c;
  float front=uCut>0?smoothstep(.45,.90,cut_vertex.y):1.;
  float h=uCut>0?cut_vertex.z:clamp((v_height-.78)/.75,0.,1.);
  if(h<.28||front<.01)return c;
  float x=uCut>0?uv.x:mod(uv.x+.31,.62)-.31;
  float w=max(.001,px*.52);
  if(abs(x)>.051||h>.97)return c;
  c*=1.0-front*.27*(1.0-smoothstep(.002,.003+w,abs(x)));
  float repeat=fastening==5?.018:.139;
  float y=(fract((h-.30)/repeat+.5)-.5)*repeat*.65;
  vec3 trimColor=fastening==3?vec3(.69,.53,.27):fastening==2||fastening==4?vec3(.44,.33,.23):uT2;
  float mask;
  if(fastening==1)mask=1.0-smoothstep(.002,.002+w,abs(abs(x)*.37-abs(y))+.4*max(abs(x)-.024,0.));
  else if(fastening==2)mask=1.0-smoothstep(.006,.006+w,length(vec2(x*.45,y)));
  else if(fastening==3){mask=1.0-smoothstep(.003,.003+w,abs(length(vec2(x,(h-.8)*.58))-.018));}
  else if(fastening==4)mask=1.0-smoothstep(.009,.009+w,length(vec2(x-.009,y)));
  else mask=(1.-smoothstep(.003,.003+w,abs(x)))*(.65+.35*step(0.,y));
  c=mix(c,trimColor,mask*front);if(fastening==3||fastening==5)spec=max(spec,.58*mask*front);
  return c;
}

void fragment(){
  vec2 uv = UV; float spec = 0.04;
  if(uFab.y>0.25&&(uMat<=1||uMat==4||uMat==5)&&v_edge<0.03){ float fr=vnoise(vec2(uv.x*420.0,1.7))*0.7+vnoise(vec2(uv.x*90.0,4.2))*0.6; if(v_edge<0.011*(uFab.y-0.2)*fr) discard; }
  // kaugelt vaadates sumbuvad peened detailid (lõngad, pisted), et pilt ei virvendaks
  float px = pxSize(uv), near_fine = 1.0-smoothstep(0.0015,0.006,px), near_seam = 1.0-smoothstep(0.003,0.012,px);
  float distance_detail=1.-smoothstep(12.,32.,length(VERTEX));
  near_fine*=distance_detail;
  near_seam*=distance_detail;
  vec3 base=pattern(uv);
  if(uPat>=1 && uPat<=8){
    float resolved=1.0-smoothstep(uScale*.30,uScale*.90,px);
    vec3 averaged=uPat==4?mix(uC1,uC2,.5):mix(uC1,uC2,uPat==7?.11:.32);
    base=mix(averaged,base,resolved);
  }
  base=shieldExtra(base,uv); if(distance_detail>.002)base=weave(base,uv);
  vec3 pre=base;
  if(near_fine>0.001){base=material(base,uv,spec);base=mix(pre*0.94,base,near_fine);}
  else {base*=.94;spec=uMat==6?.85:(uMat==10?.56:(uMat==14?.46:.09));}
  float hem=uCut>0?max(v_edge,min(cut_vertex.z,1.0-cut_vertex.z)*.11):v_edge;
  base=trim(base,hem,uv.x,spec); if(near_seam>.002)base=mix(base,seam(base,spec),near_seam); base=wear(base,uv,v_edge,distance_detail,spec);
  if(uCut>0){
    // UVs and vertex channels live in the garment bind pose. Facing,
    // height and painted folds follow the garment throughout the animation.
    int index=uCut-1;
    vec2 cell=vec2(float(index%5),float(index/5));
    float across=uv.x/.54+.5;
    vec2 local=clamp(vec2(across,1.0-cut_vertex.z),vec2(.008),vec2(.992));
    vec3 detail=texture(cut_details,(cell+local)/5.0).rgb;
    float front=smoothstep(.35,.8,cut_vertex.y)*(1.0-smoothstep(.47,.52,abs(across-.5)));
    base*=mix(.67,1.07,cut_vertex.x);
    base*=1.0-detail.r*.73*front;
    vec3 facing=mix(base*.63,base*1.35+vec3(.06,.046,.026),.68);
    if(uCut==24)facing=vec3(.80,.84,.72);
    base=mix(base,facing,detail.g*front);
    vec3 fittings=uMat==6?vec3(.65,.61,.52):vec3(.68,.53,.32);
    base=mix(base,fittings,detail.b*front);
    spec=max(spec,.72*detail.b*front);
  }
  if(uBuild.x>0.0||uBuild.y>0.0)base=construction(base,uv,hem,px,FRONT_FACING,spec);
  // Pigment swatches are stored as sRGB HTML colours in the order.
  // Compatibility shades in sRGB; the mobile and forward renderers need
  // the linear equivalent. Applying the same gamma twice blacks out wool.
  float metal_zone=uMat==6?1.:0.;
  float finish_zone=1.;
  if(uPaint>0){
    int tile=uPaint-1;
    vec2 cell=vec2(float(tile%2),float(tile/2));
    vec4 art=texture(costume_paint,.5*(cell+clamp(UV2,.002,.998)));
    base=art.rgb*.90+.052;
    if(uPaint==1){
      metal_zone=clamp((art.a-.502)*2.01,0.,1.);
      spec=mix(.14,.76,metal_zone);
      finish_zone=metal_zone;
    }
  }
  // One skinned surface for the crown, turnback and fasteners. The green
  // vertex channel identifies the Blender pattern piece, even on a tilted rim.
  if(uFab.z>.5){
    float band=smoothstep(.22,.38,cut_vertex.x);
    float stud=smoothstep(.70,.93,cut_vertex.x);
    vec3 ribbon=uTrim==0?base*.80:uT1;
    float stripe=1.-smoothstep(.030,.055+px*1.6,abs(cut_vertex.z-.245));
    if(uFab.z==2. || uFab.z==3.)ribbon=mix(ribbon,uT2,stripe*.76);
    if(uFab.z==1. || uFab.z==8.)ribbon*=.80+.42*fabric_marks(3,uv*7.).r;
    base=mix(base,ribbon,band*.90);
    if(uFab.z==7. || uFab.z==14.)base*=.94+.08*cos(uv.x*686.)*near_fine;
    base=mix(base,uT2,stud);
    spec=mix(spec,.52,stud);
  }
  // The signed embroidery index selects the neckline height of each rig.
  // Keep the new front separate from dye, wear and the folds painted over it.
  if(abs(uFab.w)>.5 && distance_detail>.002) {
    int index=clamp(int(abs(uFab.w))-1,0,20);
    vec2 cell=vec2(float(index/3),float(index%3));
    float across=uPlate<0?(cut_vertex.x-.5)*1.8:uv.x;
    float shoulder=uFab.w<0.?1.485:1.52;
    vec2 local=vec2(across/.47+.5,(shoulder-v_height)/.50);
    vec2 border=abs(local-.5);
    float show=1.-smoothstep(.404,.476,max(border.x,border.y));
    show*=smoothstep(.44,.81,cut_vertex.y)*distance_detail;
    vec3 inlay=texture(facings,(cell+clamp(local,.025,.975))/vec2(7.,3.)).rgb*show;
    base*=1.-inlay.r*.72;
    base=mix(base,uT1*.9,inlay.g*.84);
    base=mix(base,uT2,inlay.b*.93);
  }
  base=illustrate_costume(base,uv,cut_vertex,px,uMat,v_edge,metal_zone,distance_detail);
  vec3 unfinished=base;
  if(uFinish==1){base=mix(base,base*vec3(.69,.55,.44),.76);spec*=.64;}
  else if(uFinish==2){base=mix(base,vec3(.93,.90,.82),.12);spec=max(spec,.89);}
  else if(uFinish==3){base=base*vec3(.43,.48,.54);spec=clamp(spec,.35,.64);}
  else if(uFinish==4){base=base*.83;spec=max(spec,.72);}
  else if(uFinish==5){base=base*.93;spec=min(spec,.17);}
  base=mix(unfinished,base,finish_zone);
  if(uDevice.x>.5 && metal_zone>.5) {
    // Oxide in recessed planes, cooler reflections for steel. Do not lose
    // the engraved light edge when the preview turns towards the key.
    bool copper=uC1.r>uC1.b*1.25;
    vec3 falloff=copper?vec3(.85,.72,.69):vec3(.62,.705,.815);
    float sides=1.-smoothstep(.0,.155,abs(uv.x+.024));
    base*=falloff*(.85+.22*sides);
    if(uPat==14)base*=vec3(.92,.96,1.);
    spec=min(.72,spec);
  }
  if(uDevice.x>.5 && distance_detail>.002)base=armour_device(base,uv,cut_vertex.y,px,distance_detail,spec);
  vec3 pigment=clamp(base*uGain*.93+.027,0.,1.);
  // Compress strong highlights while keeping the hue of the dye. In full
  // sunlight pale linen used to clip to the same white as polished metal.
  float peak=max(pigment.r,max(pigment.g,pigment.b));
  float excess=max(0.,peak-.39);
  pigment*=1.-(1.-metal_zone)*(.047+excess*.47);
  ALBEDO=pigment_to_renderer(pigment);
  float metal=metal_zone;
  ROUGHNESS = mix(0.95, 0.38, clamp(spec,0.0,1.0));
  if(uFinish==2)ROUGHNESS=mix(ROUGHNESS,.29,finish_zone);
  if(uFinish==5)ROUGHNESS=.97;
  METALLIC = 0.45*metal*clamp(spec,0.0,1.0);
  SPECULAR = mix(0.2, 0.55, clamp(spec,0.0,1.0));
  if(uDevice.x>.5 && metal_zone>.5) {
    ROUGHNESS=max(ROUGHNESS,uFinish==2?.40:.50);
    SPECULAR=min(SPECULAR,.38);
  }
  if(!FRONT_FACING) NORMAL = -NORMAL;
}
