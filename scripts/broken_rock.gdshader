shader_type spatial;
render_mode cull_back, diffuse_burley, specular_schlick_ggx;
// Broken rock of a deposit, a mine or a quarry. The stone keeps its pattern wherever it
// lies; moss and soil follow the ground around it.
uniform sampler2D rock_face : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D rock_shape : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 stone_dark : source_color = vec3(0.35);
uniform vec3 stone_light : source_color = vec3(0.66);
uniform vec3 ore_tint : source_color = vec3(0.5,0.3,0.2);
uniform float ore_patch = 0.0;     // stains and crusts of the mineral
uniform float ore_vein = 0.0;      // clean veins through the rock
uniform float ore_shine = 0.0;
uniform float moss = 0.5;
uniform float metres = 1.0;       // size of a metre in this picture
uniform vec3 soil : source_color = vec3(0.29,0.23,0.16);
global uniform float founders_snow;
varying vec3 lie;                  // metres, fixed to the stone
varying vec3 out_normal;
varying float level;               // metres above the ground beside it
varying vec4 own;
varying flat mat3 turn;

float h31(vec3 p){p=fract(p*vec3(.1031,.1030,.0973));p+=dot(p,p.yxz+33.33);return fract((p.x+p.y)*p.z);}
float n3(vec3 p){
 vec3 i=floor(p),f=fract(p);f=f*f*(3.-2.*f);
 return mix(mix(mix(h31(i),h31(i+vec3(1,0,0)),f.x),mix(h31(i+vec3(0,1,0)),h31(i+vec3(1,1,0)),f.x),f.y),
  mix(mix(h31(i+vec3(0,0,1)),h31(i+vec3(1,0,1)),f.x),mix(h31(i+vec3(0,1,1)),h31(i+vec3(1,1,1)),f.x),f.y),f.z);
}
void vertex(){
 own=INSTANCE_CUSTOM;              // r shade, g seed, b height of the ground, a fresh
 vec3 size=vec3(length(MODEL_MATRIX[0].xyz),length(MODEL_MATRIX[1].xyz),length(MODEL_MATRIX[2].xyz));
 lie=VERTEX*size/metres+own.g*vec3(37.1,11.7,23.9);
 out_normal=NORMAL;
 level=((MODEL_MATRIX*vec4(VERTEX,1.)).y-own.b)/metres;
 turn=mat3(MODEL_MATRIX[0].xyz/size.x,MODEL_MATRIX[1].xyz/size.y,MODEL_MATRIX[2].xyz/size.z);
}
void fragment(){
 vec3 n=normalize(out_normal);
 vec3 w=pow(abs(n),vec3(5.));w/=w.x+w.y+w.z;
 const float D=.3846;
 vec2 a=lie.zy*D,b=lie.xz*D+.37,c=lie.xy*D+.71;
 vec3 face=texture(rock_face,a).rgb*w.x+texture(rock_face,b).rgb*w.y+texture(rock_face,c).rgb*w.z;
 vec3 sa=texture(rock_shape,a).rgb,sb=texture(rock_shape,b).rgb,sc=texture(rock_shape,c).rgb;
 float hollow=sa.b*w.x+sb.b*w.y+sc.b*w.z;
 sa.xy=sa.xy*2.-1.;sb.xy=sb.xy*2.-1.;sc.xy=sc.xy*2.-1.;
 vec3 bent=normalize(n+vec3(0.,sa.y,sa.x)*w.x+vec3(sb.x,0.,-sb.y)*w.y+vec3(sc.x,sc.y,0.)*w.z);
 vec3 world=normalize(turn*bent);
 float open=COLOR.r,worn=COLOR.g;
 float value=dot(face,vec3(.30,.55,.15));
 vec3 stone=mix(stone_dark,stone_light,clamp(value*1.75-.30+(n3(lie*.55)-.5)*.30+(own.r-.5)*.34,0.,1.))*mix(vec3(1.),face/max(value,.05),.8);
 stone=mix(stone,stone_light*1.06,worn*.34);
 // Mineral: crusts gather in the hollows, veins cut through everything.
 float crust=smoothstep(.56,.74,n3(lie*1.05+5.)*.72+n3(lie*4.1)*.28+(.5-hollow)*.22)*ore_patch;
 vec3 bend=lie+(vec3(n3(lie*2.3),n3(lie*2.3+9.),n3(lie*2.3+17.))-.5)*.30;
 float path=n3(bend*vec3(.55,1.25,.7)+19.),twig=n3(bend*vec3(1.5,2.6,1.7)+53.);
 float thick=.006+.022*n3(lie*3.1+71.);
 float vein=max(1.-smoothstep(thick,thick+.012,abs(path-.5)),(1.-smoothstep(thick*.6,thick*.6+.012,abs(twig-.5)))*smoothstep(.55,.68,n3(lie*.9+88.)));
 vein*=smoothstep(.40,.58,n3(lie*.8+41.))*ore_vein*mix(.55,1.,hollow);
 float ore=clamp(max(crust*.85,vein),0.,1.);
 stone=mix(stone,ore_tint*mix(.62,1.32,value*1.3),ore);
 // Rain leaves the undersides pale and dusty, moss holds the shaded tops.
 float up=world.y;
 float old=1.-own.a;
 float green=smoothstep(.45,.85,up+(n3(lie*1.6+7.)-.5)*.9+(.5-hollow)*.35-worn*.4)*smoothstep(.40,.66,n3(lie*.72+13.))*moss*old;
 stone=mix(stone,mix(vec3(.105,.125,.045),vec3(.235,.250,.095),hollow),green*.86);
 stone=mix(stone,stone*vec3(1.10,1.08,.92)+.018,smoothstep(.62,.72,n3(lie*3.3+3.))*old*.5);
 float dirt=(1.-smoothstep(.0,.34,level+(n3(lie*2.7)-.5)*.30))*.72;
 stone=mix(stone,soil*mix(.7,1.2,hollow),dirt);
 float shade=mix(.55,1.,open)*mix(.80,1.,hollow);
 ALBEDO=stone*mix(.80,1.06,open);
 AO=shade;AO_LIGHT_AFFECT=.15;
 ALBEDO=mix(ALBEDO,vec3(.80,.85,.89),founders_snow*smoothstep(.45,.80,up));
 NORMAL=normalize((VIEW_MATRIX*vec4(world,0.)).xyz);
 ROUGHNESS=mix(.90,.52,ore*ore_shine);
 SPECULAR=mix(.24,.55,ore*ore_shine);
}
