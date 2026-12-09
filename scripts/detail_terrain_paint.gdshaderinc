#include "res://scripts/coastal_pigment.gdshaderinc"
#include "res://scripts/landscape_pasture.gdshaderinc"
global uniform float founders_autumn;

float h(vec2 p){p=fract(p*vec2(123.34,456.21));p+=dot(p,p+45.32);return fract(p.x*p.y);}
float n(vec2 p){vec2 i=floor(p),f=fract(p);f=f*f*(3.0-2.0*f);return mix(mix(h(i),h(i+vec2(1.0,0.0)),f.x),mix(h(i+vec2(0.0,1.0)),h(i+vec2(1.0,1.0)),f.x),f.y);}
float fractal(vec2 p){return n(p)*0.55+n(p*2.07+17.3)*0.30+n(p*4.31+41.9)*0.15;}

vec3 paint_detail(vec4 local_ground, vec2 point, vec2 surface_tile, float surface_slope, float raw_height,
                  float surface_height, float shore_variation, float scarp_exposure, vec3 view_vertex,
                  inout vec3 normal, out float roughness) {
 vec2 atlas=point/vec2(4.5,3.9)+vec2(-625.0,-525.0);
 vec2 pasture=pasture_fields(atlas);
 float broad=pasture.x;
 // Keep the small marks separate from the wash; rotating them avoids N/S bands.
 vec2 brush_point=vec2(dot(point,vec2(.81,.59)),dot(point,vec2(-.59,.81)));
 float brush=n(brush_point*.18+vec2(7.7,20.1));
 float distance_to_camera=length(view_vertex);
 float fine_detail=1.0-smoothstep(24.0,91.0,distance_to_camera);
 float fine=mix(0.5,n(point*0.93+vec2(19.0,4.0)),fine_detail);
 // A substantial wooded tile gets continuous litter, broken by glades rather
 // than a regular camouflage pattern. The interpolated factor crosses tile edges.
 float woodland=smoothstep(.15,.83,local_ground.a)*(.53+.47*smoothstep(.21,.72,pasture.y*.82+brush*.18));
 float windrow=broad*.55+pasture.y*.29+(1.-brush)*.12+fine*.04;
 // Original restored meadow (ecb4f8f): narrow soil patches; low and gentle
 // land stays grassy. Do not scatter gravel equally across the whole meadow.
 float bare=smoothstep(.57,.81,windrow+smoothstep(.035,.18,surface_slope)*.085);
 float grassiness=local_ground.g-local_ground.r;
 float temperate=smoothstep(-0.045,0.025,grassiness)
                 *(1.0-smoothstep(0.30,0.54,local_ground.b));
 float near_amount=(1.0-smoothstep(59.0,155.0,distance_to_camera))*smoothstep(0.35,1.7,raw_height);
 vec3 deep=local_ground.rgb*vec3(0.73,0.88,0.82);
 vec3 sunny=local_ground.rgb*vec3(1.11,1.06,0.86);
 vec3 distant=mix(deep,sunny,smoothstep(0.18,0.78,broad));
 distant=mix(distant,vec3(0.175,0.127,0.081),bare*0.57*temperate);
 distant=mix(distant,vec3(0.082,0.095,0.051),woodland*0.55*temperate);
 distant*=mix(vec3(1.0),pasture_sunlight(broad),temperate)*(0.97+0.055*brush+0.015*fine);

 // Short tongues of loose stone trail out of the outcrops; avoid
 // painting all slopes gray or putting rubble on the wet shore.
 float talus_pattern=n(vec2(dot(atlas,vec2(.73,.68))*.10,dot(atlas,vec2(-.68,.73))*.27)+vec2(23.,17.));
 float talus=smoothstep(.22,.62,talus_pattern*.77+pasture.y*.23)
             *smoothstep(.032,.16,surface_slope)*smoothstep(2.4,6.8,raw_height)
             *(1.-woodland*.76);
 distant=mix(distant,distant*vec3(1.13,1.08,.97),talus*.45);
 vec4 ground=vec4(distant,0.5);
 if(near_amount>0.02){
  // Use one warped, rotated continuous projection for the small fibres. Region
  // selection is independently curved and anchored in world metres, never per tile.
  vec2 offset=vec2(pasture.y-.5,broad-.5);
  vec2 uv=brush_point*.25+offset*1.9;
  vec2 region=brush_point+offset*17.;
  if(temperate>0.025){
   vec4 meadow=painted_regions(painted_meadow,uv,region/27.0);
   vec2 grass_uv=vec2(-uv.y,uv.x)*.69+vec2(brush*.17,pasture.y*.24);
   float mip_softness=mix(2.4,1.0,fine_detail);
   // The old grass plate has a recognisable clover cluster. In large patches
   // use another orientation / scale of the same art, and soften the blend.
   vec2 axis=vec2(.78,.626);
   vec2 grass_alt=vec2(dot(grass_uv,axis),dot(grass_uv,vec2(-axis.y,axis.x)))*1.24+vec2(.34,.71);
   vec2 dx_a=dFdx(grass_uv)*mip_softness, dy_a=dFdy(grass_uv)*mip_softness;
   vec2 dx_b=dFdx(grass_alt)*mip_softness, dy_b=dFdy(grass_alt)*mip_softness;
   float turn=smoothstep(.35,.68,pasture.y*.65+brush*.35);
   vec4 grass;
   if(turn>=1.) grass=textureGrad(wild_grass,grass_alt,dx_b,dy_b);
   else {
    grass=textureGrad(wild_grass,grass_uv,dx_a,dy_a);
    if(turn>0.) grass=mix(grass,textureGrad(wild_grass,grass_alt,dx_b,dy_b),turn);
   }
   meadow=mix(meadow,grass,(.37+.38*brush)*mix(.44,1.,fine_detail));
   // Restore the earlier daylight pigment without the close-up yellow cast.
   float meadow_value=dot(meadow.rgb,vec3(.25,.62,.13));
   meadow.rgb=mix(vec3(meadow_value)*vec3(.91,.995,.94),meadow.rgb,.61);
   meadow.rgb*=mix(vec3(.81,.88,.94),vec3(.95,.97,.99),broad)*pasture_sunlight(broad);
   ground=mix(ground,meadow,temperate*0.93);
   if(woodland>0.025){
    vec4 litter=painted_regions(painted_forest,uv*0.86+vec2(1.4,0.2),region/32.0);
    litter.rgb*=vec3(.89,.99,.96);
    ground=mix(ground,litter,woodland*.80);
   }
  } else {
   vec4 earth=painted_regions(painted_soil,uv,region/28.0);
   ground=vec4(distant*(0.75+0.78*dot(earth.rgb,vec3(.30,.59,.11))),earth.a);
  }
  float rocky=smoothstep(0.09,0.28,surface_slope+(brush-0.5)*0.10);
  float gravel=max(bare*(.33+.67*smoothstep(.37,.69,brush))*(1.-woodland*.65),talus*.63);
  rocky*=.73+.27*smoothstep(.40,.64,brush*.38+talus_pattern*.62);
  if(gravel>0.025){
   vec4 dirt=painted_regions(painted_soil,uv*0.73,region/28.0);
   vec4 grit=texture(scree,uv*0.85+vec2(broad,brush));
   ground=mix(ground,mix(dirt,grit,0.42),gravel*0.73);
  }
  if(rocky>0.025){
   vec4 rock=texture(limestone,vec2(point.x*.12+point.y*.067,surface_height*.42+point.y*.09));
   ground=mix(ground,rock,rocky*0.87);
  }
 }
 vec3 surface=mix(distant,ground.rgb,near_amount);
 const float coast_repeat = 5.8;
 vec2 shoreline_warp=vec2(fractal(point*.064+4.1),fractal(point*.055+16.7));
 vec2 coast_uv=(point+shoreline_warp*4.6+vec2(brush,broad)*.55)/coast_repeat;
 vec2 coast_dx=dFdx(coast_uv), coast_dy=dFdy(coast_uv);
 float proximity=raw_height<6.0 ? coast_proximity(atlas) : 0.0;
 float width=coastal_width(atlas);
 float sand=(1.0-smoothstep(.95*width+shore_variation,2.70*width+shore_variation,raw_height))*proximity;
 float relief=mix(0.5,ground.a,near_amount);
 float tide=smoothstep(.02,.84,raw_height+(brush-.5)*.18);
 if(sand>0.001){
  vec4 beach=coastal_paint(atlas,coast_uv,coast_dx,coast_dy,tide,broad*.64+brush*.36);
  surface=mix(surface,beach.rgb,sand);
  relief=mix(relief,beach.a,sand);
 }
 vec3 bed=vec3(surface_tile.x,surface_height,surface_tile.y);
 vec3 geometric=cross(dFdx(bed),dFdy(bed));
 float steep=1.0-abs(geometric.y)/max(length(geometric),0.00001);
 float shore_face=raw_height<6.0 ? proximity*coastal_bedrock(atlas)*(1.0-smoothstep(2.0,6.0,raw_height)) : 0.0;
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
 // Larger grains of gravel can catch the light; a lawn cannot look hammered.
 // Reduce slope detail with distance rather than letting it sparkle at RTS zoom.
 float gravel_relief=smoothstep(.40,.82,max(bare,talus*.86)*.64+surface_slope*.80);
 float relief_scale=mix(.021,.040,max(gravel_relief,face));
 normal=painted_relief(view_vertex,normal,relief,relief_scale*fine_detail);
 roughness=mix(mix(0.96,0.88,bare),mix(.63,.95,tide),sand);
 float seasonal_mix=founders_autumn*temperate*(1.0-sand)*(1.0-face)*smoothstep(0.22,0.72,windrow);
 return surface*mix(vec3(1.0),vec3(1.12,0.91,0.74),seasonal_mix);

}
