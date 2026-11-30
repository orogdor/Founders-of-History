shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
#include "res://scripts/painted_relief.gdshaderinc"

uniform sampler2D painted_meadow : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D painted_forest : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D painted_soil : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D painted_sand : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D wild_grass : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D limestone : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D scree : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float forest_factor = 0.0;
uniform vec4 base_color : source_color = vec4(0.4,0.5,0.3,1.0);
uniform vec4 sand_color : source_color = vec4(0.698,0.631,0.486,1.0);
uniform vec4 wet_sand_color : source_color = vec4(0.561,0.510,0.4,1.0);
instance uniform vec2 painted_world_origin = vec2(0.0);
instance uniform bool blend_neighbours = false;
instance uniform vec4 ground_w : source_color = vec4(0.0);
instance uniform vec4 ground_e : source_color = vec4(0.0);
instance uniform vec4 ground_n : source_color = vec4(0.0);
instance uniform vec4 ground_s : source_color = vec4(0.0);
instance uniform vec4 ground_nw : source_color = vec4(0.0);
instance uniform vec4 ground_ne : source_color = vec4(0.0);
instance uniform vec4 ground_sw : source_color = vec4(0.0);
instance uniform vec4 ground_se : source_color = vec4(0.0);
varying float ground_height;
varying float relief_height;
varying float beach_wobble;
varying vec2 tile_uv;
varying float slope;
varying float scarp_band;

void vertex() {
 scarp_band=COLOR.a;
 ground_height=UV2.x;
	 relief_height=VERTEX.y;
 beach_wobble=UV2.y;
 tile_uv=UV;
 slope=1.0-abs(NORMAL.y);
}

float h(vec2 p){p=fract(p*vec2(123.34,456.21));p+=dot(p,p+45.32);return fract(p.x*p.y);}
float n(vec2 p){vec2 i=floor(p),f=fract(p);f=f*f*(3.0-2.0*f);return mix(mix(h(i),h(i+vec2(1.0,0.0)),f.x),mix(h(i+vec2(0.0,1.0)),h(i+vec2(1.0,1.0)),f.x),f.y);}
float fractal(vec2 p){return n(p)*0.55+n(p*2.07+17.3)*0.30+n(p*4.31+41.9)*0.15;}
void fragment(){
 vec4 local_ground=vec4(base_color.rgb,forest_factor);
 if(blend_neighbours){
  float x=clamp(abs(tile_uv.x)/225.0,0.0,0.5),z=clamp(abs(tile_uv.y)/195.0,0.0,0.5);
  vec4 horizontal=tile_uv.x<0.0?ground_w:ground_e;
  vec4 vertical=tile_uv.y<0.0?ground_n:ground_s;
  vec4 diagonal=tile_uv.x<0.0?(tile_uv.y<0.0?ground_nw:ground_sw):(tile_uv.y<0.0?ground_ne:ground_se);
  local_ground=mix(mix(local_ground,horizontal,x),mix(vertical,diagonal,x),z);
 }
 vec2 point=tile_uv+painted_world_origin;
 float broad=fractal(point*0.040+vec2(2.7,5.3));
 float brush=fractal(point*0.21+vec2(7.7,20.1));
 float fine=n(point*0.93+vec2(19.0,4.0));
 float woodland=local_ground.a*smoothstep(0.29,0.68,broad*0.48+brush*0.52);
 float bare=smoothstep(0.55,0.79,broad*0.58+(1.0-brush)*0.32+fine*0.10);
 float grassiness=local_ground.g-local_ground.r;
 float temperate=smoothstep(-0.045,0.025,grassiness)
                 *(1.0-smoothstep(0.30,0.54,local_ground.b));
 float near_amount=(1.0-smoothstep(95.0,235.0,length(VERTEX)))*smoothstep(0.35,1.7,ground_height);
 vec3 deep=local_ground.rgb*vec3(0.73,0.88,0.82);
 vec3 sunny=local_ground.rgb*vec3(1.11,1.06,0.86);
 vec3 distant=mix(deep,sunny,smoothstep(0.18,0.78,broad));
 distant=mix(distant,vec3(0.175,0.127,0.081),bare*0.57*temperate);
 distant=mix(distant,vec3(0.082,0.095,0.051),woodland*0.55*temperate);
 distant*=0.94+0.12*brush+0.035*fine;

 vec4 ground=vec4(distant,0.5);
 if(near_amount>0.02){
  vec2 uv=point*0.29;
  if(temperate>0.025){
   vec4 meadow=painted_regions(painted_meadow,uv,point/24.0);
   vec4 grass=texture(wild_grass,uv*0.64+vec2(brush*0.38,broad*0.54));
   meadow=mix(meadow,grass,0.37+0.38*brush);
   meadow.rgb*=mix(vec3(0.86,0.96,0.96),vec3(1.05,1.03,0.98),broad);
   ground=mix(ground,meadow,temperate*0.93);
   if(woodland>0.025){
    vec4 litter=painted_regions(painted_forest,uv*0.86+vec2(1.4,0.2),point/27.0);
    ground=mix(ground,litter,woodland*0.70);
   }
  } else {
   vec4 earth=painted_regions(painted_soil,uv,point/27.0);
   ground=vec4(distant*(0.75+0.78*dot(earth.rgb,vec3(.30,.59,.11))),earth.a);
  }
  float rocky=smoothstep(0.09,0.28,slope+(brush-0.5)*0.10);
  float gravel=bare*(0.36+0.64*smoothstep(0.42,0.68,brush));
  if(gravel>0.025){
   vec4 dirt=painted_regions(painted_soil,uv*0.73,point/27.0);
   vec4 grit=texture(scree,uv*0.85+vec2(broad,brush));
   ground=mix(ground,mix(dirt,grit,0.42),gravel*0.73);
  }
  if(rocky>0.025){
   vec4 rock=texture(limestone,vec2(point.x*.12+point.y*.067,relief_height*.42+point.y*.09));
   ground=mix(ground,rock,rocky*0.87);
  }
 }
 vec3 surface=mix(distant,ground.rgb,near_amount);
 float sand=1.0-smoothstep(0.4+beach_wobble,1.15+beach_wobble,ground_height);
 float relief=mix(0.5,ground.a,near_amount);
 if(sand>0.01){
  float coastal_detail=1.0-smoothstep(55.0,130.0,length(VERTEX));
  vec4 grain=vec4(0.25,0.25,0.25,0.5);
  if(coastal_detail>0.02){grain=painted_regions(painted_sand,point*0.59,point/17.0);}
  surface=mix(surface,sand_color.rgb*(0.65+(dot(grain.rgb,vec3(0.30,0.59,0.11))-0.25)*0.24*coastal_detail),sand);
  relief=mix(relief,mix(0.5,grain.a,coastal_detail*0.32),sand);
 }
 surface=mix(surface,wet_sand_color.rgb*0.55,(1.0-smoothstep(-0.05,0.35,ground_height))*0.55);
 vec3 bed=vec3(tile_uv.x,relief_height,tile_uv.y);
 vec3 geometric=cross(dFdx(bed),dFdy(bed));
 float steep=1.0-abs(geometric.y)/max(length(geometric),0.00001);
 float face=scarp_band*smoothstep(0.055,0.28,max(slope,steep));
 if(face>0.001){
  vec2 strata=vec2(dot(point,vec2(0.018,0.013)),-relief_height*0.023);
  strata+=vec2(fractal(strata*0.46+7.0),fractal(strata*0.62))*0.33;
  vec3 stone=texture(limestone,strata).rgb;
  stone=mix(stone,texture(limestone,strata*0.44+vec2(0.52,0.18)).rgb,0.37);
  surface=mix(surface,stone*vec3(0.88,0.88,0.81),face);
 }
 ALBEDO=surface;
 NORMAL=painted_relief(VERTEX,NORMAL,relief,0.036);
 ROUGHNESS=mix(0.96,0.88,bare);
 SPECULAR=0.19;
}
