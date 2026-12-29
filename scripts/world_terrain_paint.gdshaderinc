global uniform vec4 founders_wind;
#include "res://scripts/coastal_pigment.gdshaderinc"
#include "res://scripts/landscape_pasture.gdshaderinc"
float h149(vec2 p){p=fract(p*vec2(123.34,456.21));p+=dot(p,p+45.32);return fract(p.x*p.y);}
float n149(vec2 p){vec2 i=floor(p),f=fract(p);f=f*f*(3.0-2.0*f);return mix(mix(h149(i),h149(i+vec2(1.0,0.0)),f.x),mix(h149(i+vec2(0.0,1.0)),h149(i+vec2(1.0,1.0)),f.x),f.y);}
float f149(vec2 p){return n149(p)*0.55+n149(p*2.07+17.3)*0.30+n149(p*4.31+41.9)*0.15;}

vec3 paint_world(vec3 surface_pos, vec3 surface_normal, vec3 base_color, float raw_height,
                 float cliff_exposure, vec3 view_vertex, inout vec3 normal) {

 vec2 lp=surface_pos.xz;float elev=surface_pos.y;
 float slope=1.0-clamp(abs(normalize(surface_normal).y),0.0,1.0);
 vec2 pasture=pasture_fields(lp);
 float broad=pasture.x,mid=pasture.y,fine=n149(lp*0.55);
 vec3 land=base_color*(0.87+broad*0.09+mid*0.04+fine*0.016);
 float earth=smoothstep(0.62,0.84,n149(lp*0.065+vec2(5.2,2.8))*0.64+n149(lp*0.19+8.7)*0.36);
 land=mix(land,land*vec3(0.79,0.72,0.59),earth*0.26);
 float alpine=smoothstep(70.0,105.0,elev+broad*18.0);
 land=mix(land,land*vec3(0.86,0.90,0.72)+vec3(0.02,0.025,0.0),alpine*0.6);
 float grassy=smoothstep(0.0,0.05,land.g-land.r)*(1.0-alpine*0.5);
 float meadow=broad*.76+mid*.24;
 vec3 lush=land*vec3(0.84,1.0,0.82),dry=land*vec3(1.13,1.05,0.76)+vec3(0.035,0.02,0.0);
 land=mix(land,mix(lush,dry,smoothstep(.30,.75,meadow))*pasture_sunlight(broad),grassy*.80);
 // Bend the paint coordinates over whole valleys. Cell boundaries no longer
 // line up with the swatches, even on uninterrupted grassland.
 vec2 pigment_uv=lp+vec2(n149(lp*0.0041+19.0),n149(lp*0.0037-8.0))*68.0;
 // One pixel may cover metres of the atlas. Soften the small painted
 // marks rather than letting relief strokes compete with real ridgelines.
 float atlas_pixel=max(length(dFdx(lp)),length(dFdy(lp)));
 float brush_read=(1.0-smoothstep(0.65,4.0,atlas_pixel));
 // Gradients must be taken before neighbouring pixels choose different biomes.
 vec2 brush_dx=dFdx(pigment_uv),brush_dy=dFdy(pigment_uv);
 float surface_height=0.5;
 if(grassy>0.02){
  float shade=1.0-smoothstep(.105,.195,base_color.g);
  vec4 paint=vec4(0.0);
  if(shade<1.0){
   paint=painted_regions(painted_meadow,pigment_uv/84.0,lp/310.0,brush_dx/84.0,brush_dy/84.0);
  }
  if(shade>0.0){
   vec4 forest=painted_regions(painted_forest,pigment_uv/65.0,lp/270.0,brush_dx/65.0,brush_dy/65.0);
   paint=mix(paint,forest,shade);
  }
  float brush=dot(paint.rgb,vec3(0.30,0.59,0.11));
  float daylight=smoothstep(0.10,0.46,brush);
  vec3 ground=mix(land*vec3(0.87,0.92,0.98),land*vec3(1.16,1.12,0.93),daylight);
  land=mix(land,mix(ground,paint.rgb,mix(0.30,0.58,brush_read)),grassy);
  surface_height=mix(surface_height,mix(0.5,paint.a,0.62),grassy);
 }
 float heath=smoothstep(0.62,0.80,n149(lp*0.034+8.0));land=mix(land,land*vec3(0.94,0.90,0.97),heath*grassy*0.25);
 float rock_at=mix(0.42,0.20,smoothstep(30.0,95.0,elev));
 float rock=smoothstep(rock_at-0.07,rock_at+0.09,slope+(mid-0.5)*0.16)*smoothstep(16.0,34.0,elev);
 rock=max(rock,smoothstep(0.70,0.86,slope));
 float fissure=1.0-abs(2.0*n149(vec2(lp.x*0.21+elev*0.09,lp.y*0.21-elev*0.05))-1.0);
 vec3 rock_col=mix(vec3(0.15,0.15,0.145),vec3(0.31,0.29,0.265),clamp(broad*0.7+fine*0.5-0.1,0.0,1.0));
 rock_col=mix(rock_col,vec3(0.20,0.23,0.17),smoothstep(0.55,0.80,n149(lp*0.07+9.0))*(1.0-smoothstep(0.45,0.75,slope))*0.55);
 rock_col*=0.80+0.20*smoothstep(0.15,0.55,fissure);rock_col=mix(rock_col,rock_col*vec3(0.98,0.92,0.84),smoothstep(0.55,0.85,mid)*0.6);
 float scree_cover=smoothstep(rock_at-0.20,rock_at-0.06,slope)*(1.0-rock)*smoothstep(26.0,44.0,elev);
 float exposed=max((0.30+0.70*earth)*(1.0-grassy),scree_cover);
 if(exposed>0.05){
  vec4 dirt=painted_regions(painted_soil,pigment_uv/115.0,lp/405.0,brush_dx/115.0,brush_dy/115.0);
  land=mix(land,mix(land,dirt.rgb,0.47)*(0.91+dot(dirt.rgb,vec3(0.30,0.59,0.11))*0.32),exposed);
  surface_height=mix(surface_height,dirt.a,exposed);
 }
 if(rock>0.05){
  vec4 stone=painted_regions(painted_stone,pigment_uv/92.0,lp/385.0,brush_dx/92.0,brush_dy/92.0);
  rock_col=mix(rock_col,stone.rgb,0.72);
  surface_height=mix(surface_height,stone.a,rock);
 }
 vec3 col=mix(land,mix(land,vec3(0.31,0.27,0.25),0.37)*(0.90+mid*0.16),scree_cover*0.75);col=mix(col,rock_col,rock);
 // Exposed atlas slopes carry sun-cured turf; the opposite aspect stays
 // cooler. The atlas UV stores the sculpted height itself (not a separate
 // underlying bed), so rely on its actual normal rather than subtracting
 // two identical heights. Level meadows remain untouched at this scale.
 float aspect=dot(normalize(surface_normal).xz,vec2(.82,-.57));
 float drained=smoothstep(.04,.31,aspect+(.5-mid)*.06);
 float damp=smoothstep(.06,.30,-aspect+(.5-mid)*.05);
 col=pasture_drainage(col,drained,damp,grassy*(1.-rock)*smoothstep(4.,14.,raw_height)*.80);
 float open_ground=grassy*smoothstep(.115,.224,base_color.g)*(1.-rock)*smoothstep(3.,10.,raw_height);
 col=pasture_paint_patches(col,pasture_cover_zones(lp,pasture),open_ground*.65);
 vec2 coast_uv=(lp+vec2(broad,mid)*2.0)/18.0;
 vec2 coast_dx=dFdx(coast_uv),coast_dy=dFdy(coast_uv);
 vec4 coast_info=coastal_climate(lp);
 float proximity=raw_height<22.0 ? smoothstep(.004,.19,coast_info.r) : 0.0;
 float width=coastal_width(lp);
 float beach=(1.0-smoothstep(2.1*width,6.45*width,raw_height))*proximity;
 if(beach>0.001){
  vec4 coast=coastal_paint(lp,coast_uv,coast_dx,coast_dy,smoothstep(.7,3.5,raw_height),broad*.66+mid*.34);
  col=mix(col,coast.rgb,beach);
  surface_height=mix(surface_height,coast.a,beach);
 }
 vec3 geometric=cross(dFdx(surface_pos),dFdy(surface_pos));
 float steep=1.0-abs(geometric.y)/max(length(geometric),0.00001);
 float shore_face=raw_height<22.0 ? proximity*coastal_bedrock(lp)*(1.0-smoothstep(8.0,22.0,raw_height)) : 0.0;
 float exposure=max(cliff_exposure,shore_face)*smoothstep(0.09,0.36,max(slope,steep));
 vec2 strata=vec2(dot(lp,vec2(0.034,0.023)),-elev*0.036);
 vec2 strata_dx=dFdx(strata),strata_dy=dFdy(strata);
 if(exposure>0.001){
  vec3 face_color=mix(vec3(0.25,0.24,0.20),textureGrad(painted_stone,strata,strata_dx,strata_dy).rgb,0.42);
  float bedding=sin(elev*0.82+lp.x*0.105+lp.y*0.058+2.0*broad);
  face_color*=.90+.16*smoothstep(-.46,.38,bedding);
  col=mix(col,face_color*(0.78+0.29*mid),exposure);
 }
 // Use the simulation clock, including after a pause or a reload.
 float phase=mod(founders_wind.w/4320.,4.);
 float enabled=step(.001,coast_info.a);
 float deciduous=enabled*smoothstep(.22,.40,coast_info.a)*(1.-smoothstep(.59,.72,coast_info.a))*(1.-exposure);
 col*=mix(vec3(1.),pasture_season(coast_info.a,founders_wind.w,mid),grassy*(1.-exposure));
 float autumn=smoothstep(1.55,2.3,phase)*(1.-smoothstep(3.,4.,phase));
 col*=mix(vec3(1.),vec3(1.23,.87,.61),autumn*deciduous*smoothstep(.2,.72,mid));
 float summer=cos((phase-1.5)*1.57079633);
 float winter=enabled*(1.-smoothstep(.145,.32,coast_info.a+summer*.225));
 float snow_line=118.0+broad*22.0;float snow=smoothstep(snow_line,snow_line+12.0,elev)*(1.0-smoothstep(0.40,0.68,slope+fine*0.1));
 float drift=max(coast_info.b,winter*.87)+.30*(mid-.5)+.19*(fine-.5);
 float tundra=smoothstep(.14,.79,drift)*smoothstep(.72,3.8,raw_height);
 snow=max(snow,tundra*(1.-smoothstep(.20,.66,steep)*.84));
 col=mix(col,vec3(0.84,0.86,0.90)*(0.95+fine*0.06),snow);
 vec2 cw=lp*0.0035+vec2(TIME*0.010,TIME*0.004);float cloud=smoothstep(0.52,0.78,n149(cw)*0.65+n149(cw*2.3+4.0)*0.35);
 normal=painted_relief(view_vertex,normal,surface_height,mix(0.0007,0.0026,brush_read));
 float luminance=dot(col,vec3(0.25,0.62,0.13));
 col=mix(vec3(luminance)*vec3(1.035,1.01,0.94),col,0.72);
 return col*(1.0-cloud*0.10);

}
