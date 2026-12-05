#include "res://scripts/coastal_pigment.gdshaderinc"
float h(vec2 p){p=fract(p*vec2(123.34,456.21));p+=dot(p,p+45.32);return fract(p.x*p.y);}
float n(vec2 p){vec2 i=floor(p),f=fract(p);f=f*f*(3.0-2.0*f);return mix(mix(h(i),h(i+vec2(1.0,0.0)),f.x),mix(h(i+vec2(0.0,1.0)),h(i+vec2(1.0,1.0)),f.x),f.y);}
float fractal(vec2 p){return n(p)*0.55+n(p*2.07+17.3)*0.30+n(p*4.31+41.9)*0.15;}

vec3 paint_detail(vec4 local_ground, vec2 point, vec2 surface_tile, float surface_slope, float raw_height,
                  float surface_height, float shore_variation, float scarp_exposure, vec3 view_vertex,
                  inout vec3 normal, out float roughness) {
 float broad=fractal(point*0.040+vec2(2.7,5.3));
 float brush=fractal(point*0.21+vec2(7.7,20.1));
 float distance_to_camera=length(view_vertex);
 float fine_detail=1.0-smoothstep(24.0,91.0,distance_to_camera);
 float fine=mix(0.5,n(point*0.93+vec2(19.0,4.0)),fine_detail);
 float woodland=local_ground.a*smoothstep(0.29,0.68,broad*0.48+brush*0.52);
 float windrow=broad*0.71+(1.0-brush)*0.23+fine*0.06;
 float bare=smoothstep(0.48,0.72,windrow);
 float grassiness=local_ground.g-local_ground.r;
 float temperate=smoothstep(-0.045,0.025,grassiness)
                 *(1.0-smoothstep(0.30,0.54,local_ground.b));
 float near_amount=(1.0-smoothstep(59.0,155.0,distance_to_camera))*smoothstep(0.35,1.7,raw_height);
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
   vec2 grass_uv=uv*0.64+vec2(brush*0.38,broad*0.54);
   float mip_softness=mix(2.4,1.0,fine_detail);
   vec4 grass=textureGrad(wild_grass,grass_uv,dFdx(grass_uv)*mip_softness,dFdy(grass_uv)*mip_softness);
   meadow=mix(meadow,grass,(0.37+0.38*brush)*mix(0.48,1.0,fine_detail));
   // Mute the close-up grass pigment to match the campaign map's olive greens.
   float meadow_value=dot(meadow.rgb,vec3(0.25,0.62,0.13));
   meadow.rgb=mix(vec3(meadow_value)*vec3(0.94,1.00,0.88),meadow.rgb,0.66);
   meadow.rgb*=mix(vec3(0.64,0.73,0.71),vec3(0.92,0.88,0.82),smoothstep(0.22,0.73,broad));
   ground=mix(ground,meadow,temperate*0.93);
   if(woodland>0.025){
    vec4 litter=painted_regions(painted_forest,uv*0.86+vec2(1.4,0.2),point/27.0);
    ground=mix(ground,litter,woodland*0.70);
   }
  } else {
   vec4 earth=painted_regions(painted_soil,uv,point/27.0);
   ground=vec4(distant*(0.75+0.78*dot(earth.rgb,vec3(.30,.59,.11))),earth.a);
  }
  float rocky=smoothstep(0.09,0.28,surface_slope+(brush-0.5)*0.10);
  float gravel=bare*(0.36+0.64*smoothstep(0.42,0.68,brush));
  if(gravel>0.025){
   vec4 dirt=painted_regions(painted_soil,uv*0.73,point/27.0);
   vec4 grit=texture(scree,uv*0.85+vec2(broad,brush));
   ground=mix(ground,mix(dirt,grit,0.42),gravel*0.73);
  }
  if(rocky>0.025){
   vec4 rock=texture(limestone,vec2(point.x*.12+point.y*.067,surface_height*.42+point.y*.09));
   ground=mix(ground,rock,rocky*0.87);
  }
 }
 vec3 surface=mix(distant,ground.rgb,near_amount);
 vec2 atlas=point/vec2(4.5,3.9)+vec2(-625.0,-525.0);
 float sand=1.0-smoothstep(0.66+shore_variation,2.3+shore_variation,raw_height);
 float relief=mix(0.5,ground.a,near_amount);
 if(sand>0.01){
  float coastal_detail=1.0-smoothstep(60.0,145.0,length(view_vertex));
  vec4 grain=vec4(0.25,0.25,0.25,0.5);
  if(coastal_detail>0.02){grain=painted_regions(painted_sand,point*0.59,point/17.0);}
  float sand_tone=mix(0.58,0.73,broad*0.48+brush*0.42+fine*0.10);
  float grain_tone=(dot(grain.rgb,vec3(0.30,0.59,0.11))-0.25)*0.30*coastal_detail;
  float bedding=.5+.5*sin(point.x*.74+point.y*.31+brush*2.7);
  vec3 coastal_rock=texture(scree,point*.49).rgb;
  vec3 beach=coastal_paint(atlas,sand_color.rgb*(sand_tone+grain_tone),coastal_rock,
    clamp(brush*.54+fine*.46,0.0,1.0),smoothstep(.08,.86,raw_height),bedding);
  surface=mix(surface,beach,sand);
  relief=mix(relief,mix(0.5,grain.a,coastal_detail*0.32),sand);
 }
 float damp=1.0-smoothstep(0.11,0.61+shore_variation*0.16,raw_height);
 surface=mix(surface,mix(surface,wet_sand_color.rgb,0.35)*0.63,damp*sand*0.85);
 vec3 bed=vec3(surface_tile.x,surface_height,surface_tile.y);
 vec3 geometric=cross(dFdx(bed),dFdy(bed));
 float steep=1.0-abs(geometric.y)/max(length(geometric),0.00001);
 float shore_face=raw_height<6.0 ? coastal_bedrock(atlas)*(1.0-smoothstep(2.0,6.0,raw_height)) : 0.0;
 float face=max(scarp_exposure,shore_face)*smoothstep(0.055,0.28,max(surface_slope,steep));
 if(face>0.001){
  vec2 strata=vec2(dot(point,vec2(0.018,0.013)),-surface_height*0.023);
  strata+=vec2(fractal(strata*0.46+7.0),fractal(strata*0.62))*0.33;
  vec3 stone=texture(limestone,strata).rgb;
  stone=mix(stone,texture(limestone,strata*0.44+vec2(0.52,0.18)).rgb,0.37);
  float bedding=sin(surface_height*1.57+point.x*.115+point.y*.064+1.8*broad);
  stone*=.87+.22*smoothstep(-.65,.38,bedding);
  surface=mix(surface,stone*vec3(0.88,0.88,0.81),face);
 }
 normal=painted_relief(view_vertex,normal,relief,0.036*mix(0.13,1.0,fine_detail));
 roughness=mix(0.96,0.88,bare);
 return surface;

}
