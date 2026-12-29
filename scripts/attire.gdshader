// Clothes, armour, weapons and hair from the Stone Age to the Middle Ages.
// UV is in metres along the cloth. UV2.x is the distance to the nearest hem, UV2.y the rest-pose x.
// COLOR.r is shade, .g wear, .b the material code in eighths, .a the rest-pose height in halves of a metre.
shader_type spatial;
render_mode cull_disabled, specular_schlick_ggx;
uniform sampler2DArray surface_maps : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2DArray normal_maps : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 uC1 = vec3(.6); uniform vec3 uC2 = vec3(.3); uniform vec3 uC3 = vec3(.85);
uniform int uPat = 0; uniform float uScale = .06; uniform int uLayer = 0;
uniform int uTrim = 0; uniform float uTrimW = .03; uniform vec3 uT1 = vec3(.2,.3,.45); uniform vec3 uT2 = vec3(.85,.8,.7);
uniform int uStitch = 0; uniform vec3 uStC = vec3(.8,.72,.58);
uniform float uWear = .1;
uniform int uFinish = 0;
uniform vec3 uMetal = vec3(.72,.52,.26); uniform vec3 uStrap = vec3(.23,.14,.08); uniform vec3 uTuft = vec3(.10,.08,.07); uniform vec3 uCord = vec3(.55,.45,.32); uniform vec3 uWood = vec3(.42,.28,.16);
uniform int uBadge = 0; uniform vec3 uBadgeC = vec3(.9,.85,.7);
uniform vec4 uHide = vec4(9.,0.,0.,0.);
// Only the hero's first-person material copies opt into a near depth slice.
uniform float uCameraDepth = 0.;
uniform float uMud = 1.; uniform int uField = 0; uniform float uHideFace = 0.;
varying flat int code; varying vec2 rest; varying float edge;
const float TILE[16]={.16,.16,.20,.30,.30,.22,.128,.40,.50,.25,.25,.24,.20,.30,.20,.40};
// Slightly lifted: hides and dark wools must still read in the shade of a street.
vec3 lin(vec3 c){return pow(max(c,vec3(0.)),vec3(1.80));}
void vertex(){
  code=int(COLOR.b*8.+.5);rest=vec2(abs(UV2.y),COLOR.a*2.);edge=UV2.x;
  if(uCameraDepth>0.){
    PROJECTION_MATRIX[2].z=mix(PROJECTION_MATRIX[2].z,PROJECTION_MATRIX[2].w,uCameraDepth);
    PROJECTION_MATRIX[3].z=mix(PROJECTION_MATRIX[3].z,PROJECTION_MATRIX[3].w,uCameraDepth);
  }
}
float line(float x,float w,float f){return smoothstep(w+f,w-f*.3,abs(x));}
vec3 dye(vec2 uv){
  float s=max(uScale,.006);vec2 q=uv/s;float f=max(fwidth(q.x),fwidth(q.y));
  if(uPat==1){float y=fract(q.y);return y<.5?uC1:(y<.75?uC2:uC3);}
  if(uPat==2){float y=fract(q.x);return y<.55?uC1:(y<.8?uC2:uC3);}
  if(uPat==3){vec2 a=fract(q);vec2 b=step(vec2(.62),a)*.6+step(vec2(.84),a)*.4;vec3 c=mix(uC1,uC2,.55*min(1.,b.x+b.y));return mix(c,uC3,clamp(line(a.x-.3,.03,f)+line(a.y-.3,.03,f),0.,1.)*.8);}
  if(uPat==4){vec2 c=floor(q);return mod(c.x+c.y,2.)<1.?uC1:uC2;}
  if(uPat==5){float c=floor(q.x*2.);float d=fract(q.y*3.+(mod(c,2.)<1.?q.x*2.:-q.x*2.));return mix(uC1,uC2,smoothstep(.35,.5,d)*.55);}
  if(uPat==6){vec2 r=abs(fract(q)-.5);float d=r.x+r.y;return d>.42&&d<.5?uC2:(d<.12?uC3:uC1);}
  if(uPat==7){vec2 r=fract(q+vec2(.5*floor(q.y),0.))-.5;return length(r)<.18?uC2:uC1;}
  if(uPat==8){float y=fract(q.y+q.x*.7);return y<.6?uC1:(y<.85?uC2:uC3);}
  if(uPat==13)return fract(q.x+.5)<.5?uC1:uC2;
  return uC1;
}
// Tablet-woven and embroidered bands along the hems.
vec4 band(vec2 uv,float e){
  if(uTrim==0||e>uTrimW)return vec4(0.);
  float t=e/uTrimW,x=uv.x/uTrimW;vec3 c=uT1;float f=fwidth(x)+.001;
  if(uTrim==2)c=mix(c,uT2,smoothstep(.13+f,.13-f,abs(t-.5-.30*(abs(fract(x)*2.-1.)*2.-1.))));
  if(uTrim==3){float d=abs(fract(x)-.5)+abs(t-.5);c=mix(c,uT2,smoothstep(.40+f,.40-f,d)*smoothstep(.20-f,.20+f,d));c=mix(c,uT2,smoothstep(.09+f,.09-f,d));}
  if(uTrim==4){vec2 p=vec2(fract(x*.8)-.5,t-.5);float r=length(p),a=atan(p.y,p.x);c=mix(c,uT2,step(r,.42)*smoothstep(.36,.5,abs(fract(r*4.8-a/6.2832)-.5)*2.*.9));}
  if(uTrim==1||uTrim>=2)c=mix(c,uT2,step(abs(abs(t-.5)-.44),.045)*.85);
  return vec4(c,uTrim==6?step(abs(t-.5),.12)*step(fract(x*1.6),.6):1.);
}
float badge(vec2 p){
  // simple charges about .16 m wide: cross, chevron, disc, boar-tusk bars, tower, star
  vec2 q=p/.085;
  if(uBadge==1)return step(max(abs(q.x),abs(q.y)),1.)*step(min(abs(q.x),abs(q.y)),.27);
  if(uBadge==2)return step(abs(q.y+.55*abs(q.x)-.1),.26)*step(abs(q.x),1.);
  if(uBadge==3)return step(length(q),.72)*(1.-step(length(q),.42))+step(length(q),.20);
  if(uBadge==4)return step(abs(q.x),1.)*step(abs(q.y),1.)*step(.5,fract(q.y*1.25+.25));
  if(uBadge==5)return step(abs(q.x),.55)*step(abs(q.y+.15),.85)*(1.-step(q.y,-.6)*step(.5,fract(q.x*2.3+.25)))*(1.-step(length(vec2(q.x*1.6,max(0.,.55-q.y)*1.)),.36));
  if(uBadge==6){float a=atan(q.x,-q.y);return step(length(q)*(1.+.42*cos(a*6.+3.14159)),.72);}
  return 0.;
}
float uv_edge(vec2 p){return smoothstep(.0,.001,max(abs(p.x)/.26,abs(p.y+.02)/.34)-.72);}
vec3 field(vec2 p){
  float r=length(p),a=atan(p.y,p.x);bool b=false;
  if(uField==2)b=p.x<0.;
  if(uField==3)b=p.x*p.y<0.;
  if(uField==4)b=fract(p.x/.14+.25)<.5;
  if(uField==5)b=fract(a/6.28319*8.)<.5;
  if(uField==6)b=fract(a/6.28319*3.+r*2.6)<.42||r<.115;
  if(uField==7)b=uv_edge(p)>0.;
  if(uField==8)b=fract((p.y+abs(p.x)*.8)/.18)<.45;
  return b?uC2:uC1;
}
void fragment(){
  float y=rest.y,x=rest.x;
  if((COLOR.g<.5&&y>uHide.x&&y<uHide.y)||(COLOR.g>.5&&x<uHide.z)||y<uHide.w)discard;
  int L=uLayer;vec3 c;float metal=0.;vec2 uv=UV;bool cloth=code==0||code==1;
  if(code==0)c=uField>0?field(uv):uPat==14||uPat==15?uC1:dye(uv);
  else if(code==1){c=uC2;if(uLayer==7)L=3;}
  else if(code==2){c=uStrap;L=3;}
  else if(code==3){c=uMetal;L=7;}
  else if(code==4){c=uLayer==5?uC1:uTuft;L=uLayer==5?5:14;}
  else if(code==5){c=vec3(.86,.80,.66);L=9;}
  else if(code==6){c=uWood;L=8;}
  else {c=uCord;L=0;}
  if(L==7&&uPat==14&&code==0)L=6;
  vec2 st=uv/TILE[L];vec3 m=texture(surface_maps,vec3(st,float(L))).rgb;vec3 far=textureLod(surface_maps,vec3(st*.23,float(L)),3.).rgb;
  c=lin(c);c=mix(vec3(dot(c,vec3(.30,.59,.11))),c,code==3||L==7?.80:.74);
  float rough=m.g,shade=m.r,strength=1.;
  bool hard=L==7||L==6;
  if(hard){
    metal=L==6?step(m.g,.62):1.;
    c*=1.25;
    float tarnish=clamp(uWear*1.5+.12,0.,1.)*smoothstep(.45,.85,L==6?texture(surface_maps,vec3(uv*1.1,7.)).b:m.b);
    if(uFinish==2){tarnish*=.2;rough*=.7;}
    if(uFinish==3){c*=.30;rough=min(1.,rough+.12);}
    c=mix(c,c*vec3(.42,.40,.38),tarnish);rough=mix(rough,.75,tarnish*.7);
    c*=L==6?mix(.06,1.55,m.r*metal):.65+.68*m.r;
  }else{
    c*=(.34+1.05*shade)*(L==8?1.9:L==5?1.9:L==3?1.6:mix(1.45,.82,smoothstep(.05,.60,dot(c,vec3(.33)))));
    // sun-bleached folds, slight unevenness of a natural dye
    c*=1.+.20*(far.b-.5);
    c=mix(c,vec3(dot(c,vec3(.3,.5,.2)))*vec3(1.10,1.02,.90),clamp(uWear*1.4,0.,.65)*smoothstep(.35,.9,m.b));
    if(L==5)c*=mix(.65,1.35,m.b);
    if(uFinish==1)c*=.72;
    if(uFinish==4)rough*=.62;
  }
  if(code==0&&!hard){
    vec4 b=band(uv,edge);c=mix(c,lin(b.rgb)*(.45+.95*shade),b.a);
    if(uStitch>0&&edge<.05){float a=uv.x/.011;float s=line(edge-.0085-(uTrim>0?uTrimW:0.),.0011,fwidth(edge));s*=uStitch==1||uStitch==2?step(fract(a),.62):1.;if(uStitch>=3)s=line(edge-.007-(uTrim>0?uTrimW:0.)+.007*(fract(a*.6)-.5),.0014,fwidth(edge)*1.2);c=mix(c,lin(uStC)*.9,clamp(s,0.,1.));}
    if(uHideFace>.5){float s=smoothstep(.52,.60,textureLod(surface_maps,vec3(uv*.9,13.),4.).b);c=mix(c,lin(vec3(.80,.74,.62))*(.45+.9*shade),s*.85);}
    if(uBadge>0&&uField>0){float g=badge(vec2(uv.x,uv.y+.0)*.52);float ring=step(.105,length(uv));c=mix(c,lin(uBadgeC)*(.45+.9*shade),g*ring);}
    if(uBadge>0&&uField==0){float g=badge(vec2(uv.x,1.285-y))*step(abs(uv.x),.12)*step(abs(y-1.285),.12)*step(1.,2.-step(.13,x));c=mix(c,lin(uBadgeC)*(.4+.95*shade),g);}
  }
  // road dust and mud climb from the ground
  float mud=uMud*(1.-smoothstep(.0,.34,y+.10*(m.b-.5)))*step(.001,y)*(hard?.25:.55);c=mix(c,vec3(.095,.072,.048),mud);rough=mix(rough,.95,mud);
  c*=mix(.38,1.,COLOR.r);
  if(!FRONT_FACING)c*=uMud>0.?.42:.85;
  ALBEDO=c;METALLIC=metal*.62;ROUGHNESS=clamp(rough,.12,1.);SPECULAR=hard?.6:(L==3||L==14?.45:.18);
  NORMAL_MAP=texture(normal_maps,vec3(st,float(L))).rgb;NORMAL_MAP_DEPTH=L==6?1.25:1.;AO=mix(.45,1.,COLOR.r);
  if(L==1||L==2||L==5){RIM=.22;RIM_TINT=.7;}
}
