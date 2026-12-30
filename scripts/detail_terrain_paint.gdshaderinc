#include "res://scripts/close_surface.gdshaderinc"
#include "res://scripts/coastal_pigment.gdshaderinc"
#include "res://scripts/landscape_pasture.gdshaderinc"
global uniform float founders_autumn;
#include "res://scripts/ground_micro_patch.gdshaderinc"
#include "res://scripts/rain_rings.gdshaderinc"
#include "res://scripts/ground_layers.gdshaderinc"
global uniform vec4 founders_wind;
global uniform float founders_snow;

float h(vec2 p){p=fract(p*vec2(123.34,456.21));p+=dot(p,p+45.32);return fract(p.x*p.y);}
float n(vec2 p){vec2 i=floor(p),f=fract(p);f=f*f*(3.0-2.0*f);return mix(mix(h(i),h(i+vec2(1.0,0.0)),f.x),mix(h(i+vec2(0.0,1.0)),h(i+vec2(1.0,1.0)),f.x),f.y);}
float fractal(vec2 p){return n(p)*0.55+n(p*2.07+17.3)*0.30+n(p*4.31+41.9)*0.15;}

vec4 detail_atlas_tap(sampler2D art,vec2 uv,vec2 dx,vec2 dy,vec4 stamp) {
 return painted_atlas_grad(art,micro_turn(uv,stamp.xy)+stamp.zw,floor(stamp.w*8.),
                          micro_turn(dx,stamp.xy),micro_turn(dy,stamp.xy));
}
vec4 detail_atlas(sampler2D art,vec2 uv,vec2 dx,vec2 dy,GroundStamps s) {
 vec4 col=vec4(0.);
 if(s.weights.x>0.) col+=s.weights.x*detail_atlas_tap(art,uv,dx,dy,s.a);
 if(s.weights.y>0.) col+=s.weights.y*detail_atlas_tap(art,uv,dx,dy,s.b);
 if(s.weights.z>0.) col+=s.weights.z*detail_atlas_tap(art,uv,dx,dy,s.c);
 return col;
}

vec3 paint_detail(vec4 local_ground, vec2 point, vec2 surface_tile, float surface_slope, float raw_height,
                  float surface_height, float shore_variation, float scarp_exposure, float stand_cover, vec3 view_vertex,
                  mat3 view, inout vec3 normal, out float roughness, out float reflectance, out float occlusion) {
 vec2 atlas=point/vec2(4.5,3.9)+vec2(-625.0,-525.0);
 vec2 pasture=pasture_fields(atlas);
 float broad=pasture.x;
 vec3 cover_zones=pasture_cover_zones(atlas,pasture);
 // Keep the small marks separate from the wash; rotating them avoids N/S bands.
 vec2 brush_point=vec2(dot(point,vec2(.81,.59)),dot(point,vec2(-.59,.81)));
 float brush=n(brush_point*.18+vec2(7.7,20.1));
 float distance_to_camera=length(view_vertex);
 float fine_detail=1.0-smoothstep(24.0,91.0,distance_to_camera);
 float fine=mix(0.5,n(point*0.93+vec2(19.0,4.0)),fine_detail);
 // A substantial wooded tile gets continuous litter, broken by glades rather
 // than a regular camouflage pattern. The interpolated factor crosses tile edges.
 float tree_stand=smoothstep(.22,.69,stand_cover);
 float forest_core=smoothstep(.15,.83,local_ground.a);
 float woodland=mix(.13*smoothstep(.55,.78,stand_cover),.20+.80*tree_stand,forest_core);
 woodland*=.84+.16*smoothstep(.21,.72,pasture.y*.82+brush*.18);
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

 // In open meadows, broad damp greens and straw-colored shoulders
 // survive strategy distance instead of relying on tiny grass textures.
 float open_meadow=temperate*(1.-forest_core)*smoothstep(2.4,6.1,raw_height);
 float grasses=smoothstep(.40,.69,broad*.61+pasture.y*.32+brush*.07);
 float hollows=1.-smoothstep(.19,.42,broad*.73+brush*.27);
 distant=mix(distant,distant*vec3(.75,.91,.80),hollows*open_meadow*.57);
 distant=mix(distant,distant*vec3(1.30,1.13,.77)+vec3(.025,.013,.005),
             grasses*open_meadow*(1.-bare*.72)*.66);

 // Short tongues of loose stone trail out of the outcrops; avoid
 // painting all slopes gray or putting rubble on the wet shore.
 float talus_pattern=n(vec2(dot(atlas,vec2(.73,.68))*.10,dot(atlas,vec2(-.68,.73))*.27)+vec2(23.,17.));
 float talus=smoothstep(.22,.62,talus_pattern*.77+pasture.y*.23)
             *smoothstep(.032,.16,surface_slope)*smoothstep(2.4,6.8,raw_height)
             *(1.-woodland*.76);
 distant=mix(distant,distant*vec3(1.13,1.08,.97),talus*.45);
 vec4 ground=vec4(distant,0.5);
 // The same stamps drive the painted colour AND the relief. Bend their
 // outlines a little using the existing fields; do not introduce new noise
 // lookups or let the camera decide a patch's position or orientation.
 vec2 stamp_warp=vec2(brush,pasture.y)-vec2(.5);
 GroundStamps stamps=micro_stamps(brush_point+stamp_warp*2.7);
 vec2 offset=vec2(pasture.y-.5,broad-.5);
 vec2 bent_pigment=vec2(cover_zones.z+.45*cover_zones.x-.36*cover_zones.y,
                        .31*cover_zones.z-.53*cover_zones.x+.68*cover_zones.y);
 vec2 uv=brush_point*.25+offset*1.9+bent_pigment*1.58;
 vec2 ux=dFdx(uv),uy=dFdy(uv);
 vec2 grass_uv=vec2(-uv.y,uv.x)*.69+vec2(brush*.17,pasture.y*.24);
 float mip_softness=mix(2.4,1.0,fine_detail);
 vec2 gx=dFdx(grass_uv)*mip_softness,gy=dFdy(grass_uv)*mip_softness;
 if(near_amount>0.02){
  if(temperate>0.025){
   vec4 meadow=detail_atlas(painted_meadow,uv,ux,uy,stamps);
   vec4 grass=micro_texture(wild_grass,grass_uv,gx,gy,stamps);
   // Some handfuls show mostly fine meadow strokes; others hold a thick
   // clump of clover. Alpha (painted height) follows the exact same blend.
   float tuft=dot(vec3(stamps.a.z,stamps.b.z,stamps.c.z),stamps.weights);
   meadow=mix(meadow,grass,(.20+.50*smoothstep(.22,.80,tuft)+.17*brush)*mix(.44,1.,fine_detail));
   // Restore the earlier daylight pigment without the close-up yellow cast.
   float meadow_value=dot(meadow.rgb,vec3(.25,.62,.13));
   meadow.rgb=mix(vec3(meadow_value)*vec3(.91,.995,.94),meadow.rgb,.61);
   meadow.rgb*=mix(vec3(.81,.88,.94),vec3(.95,.97,.99),broad)*pasture_sunlight(broad);
   ground=mix(ground,meadow,temperate*0.93);
   if(woodland>0.025){
    vec4 litter=detail_atlas(painted_forest,uv*.86+vec2(1.4,.2),ux*.86,uy*.86,stamps);
    litter.rgb*=vec3(.89,.99,.96);
    ground=mix(ground,litter,woodland*.80);
   }
  } else {
   vec4 earth=detail_atlas(painted_soil,uv,ux,uy,stamps);
   ground=vec4(distant*(0.75+0.78*dot(earth.rgb,vec3(.30,.59,.11))),earth.a);
  }
  float rocky=smoothstep(0.09,0.28,surface_slope+(brush-0.5)*0.10);
  float exposed_patch=cover_zones.z*(1.-woodland)*smoothstep(2.4,6.1,raw_height)*temperate;
  float gravel=max(max(bare*(.33+.67*smoothstep(.37,.69,brush))*(1.-woodland*.65),talus*.63),exposed_patch*.67);
  rocky*=.73+.27*smoothstep(.40,.64,brush*.38+talus_pattern*.62);
  if(gravel>0.025){
   vec4 dirt=detail_atlas(painted_soil,uv*.73,ux*.73,uy*.73,stamps);
   vec4 grit=micro_texture(scree,uv*.85,ux*.85,uy*.85,stamps);
   vec4 soil_cover=mix(dirt,grit,0.42);
   // Pigment and height change together in the mottled transition.
   // Taller clumps break up the soil edge, but the biome mask still wins.
   float soil_weight=gravel*.73;
   float height_edge=(soil_cover.a-ground.a)*smoothstep(.02,.24,soil_weight)*(1.-soil_weight);
   ground=mix(ground,soil_cover,clamp(soil_weight+height_edge*.39,0.,1.));
  }
  if(rocky>0.025){
   vec4 rock=texture(limestone,vec2(point.x*.12+point.y*.067,surface_height*.42+point.y*.09));
   ground=mix(ground,rock,rocky*0.87);
  }
 }
 // The signed height of the actual rendered land above its original coloured
 // bed distinguishes exposed crowns from shaded hollows; roads and coastal
 // pigment are still painted by their existing layers. No per-tile origin.
 float topsoil=surface_height-raw_height;
 float grassy_dry=temperate*smoothstep(.95,3.8,raw_height)*(1.-woodland*.67);
 float exposed=smoothstep(.27,2.50,topsoil+(brush-.5)*.49);
 float sheltered=(1.-smoothstep(-.48,.13,topsoil))*(.60+.40*pasture.y);
 vec3 surface=pasture_drainage(mix(distant,ground.rgb,near_amount),exposed,sheltered,grassy_dry);
 vec3 ground_cover=cover_zones*vec3(.75+.25*sheltered,.77+.23*exposed, .84+.16*exposed);
 surface=pasture_paint_patches(surface,ground_cover,open_meadow);
 // Under trees, broad beds of cool moss give way to ochre leaf mould.
 // Keep these changes in the underpainting as well as the near textures;
 // a whole valley of uniformly olive ground used to appear at RTS distance.
 float floor_cover=woodland*temperate*smoothstep(.70,2.4,raw_height);
 float floor_patch=.33*broad+.28*pasture.y+.16*brush+.23*(1.-tree_stand);
 float moss=(1.-smoothstep(.31,.53,floor_patch+.08*exposed));
 float leafbed=smoothstep(.47,.71,floor_patch+.065*exposed);
 vec3 floor_pigment=surface*mix(vec3(1.),vec3(.80,.97,.80),moss);
 floor_pigment=mix(floor_pigment,
    surface*vec3(1.29,.95,.71)+vec3(.012,.006,.003),leafbed*.90);
 // Kaugelt vaadates (kui lähitekstuurid on kadunud) jääb metsaalune muidu ühtlaselt
 // sinakasroheliseks. Suured heledamad ja tumedamad laigud ning soojem lehekõdu
 // hoiavad selle elavana; lähedal ei muutu midagi.
 float far_floor=(1.-near_amount)*floor_cover;
 float mottle=fractal(point*.043+vec2(5.3,11.7));
 floor_pigment*=mix(1.,.80+.42*mottle,far_floor*.85);
 floor_pigment=mix(floor_pigment,floor_pigment*vec3(1.10,.97,.80),far_floor*.55);
 surface=mix(surface,floor_pigment,floor_cover);
 // Carry the actual grass, litter and soil paint through overview zoom,
 // projected as metre-scale marks rather than upscaling the tiny relief or
 // tinting the whole map. Keep both bands continuous in world coordinates.
 float town_distance=smoothstep(83.,153.,distance_to_camera);
 float town_mix=town_distance*temperate*smoothstep(.72,2.50,raw_height);
 float town_relief=0.;
 vec2 stain=vec2(n(point*.087+vec2(4.,17.)),n(point*.097+vec2(28.,15.)));
 vec2 town_uv=vec2(brush_point.x*.194,brush_point.y*.232)+(stain-.5)*1.47;
 vec2 town_dx=dFdx(town_uv),town_dy=dFdy(town_uv);
 float mark_size=max(length(dFdx(brush_point)),length(dFdy(brush_point)));
 float town_resolution=1.-smoothstep(.70,1.66,mark_size);
 if(town_mix>.002){
  vec4 turf=painted_atlas_grad(painted_meadow,town_uv,2.,town_dx,town_dy);
  vec4 litter=painted_atlas_grad(painted_forest,town_uv*.85+vec2(.31,.67),5.,
                                 town_dx*.85,town_dy*.85);
  vec2 dirt_uv=vec2(-town_uv.y,town_uv.x)*.71+vec2(.17,.61);
  vec4 earth=painted_atlas_grad(painted_soil,dirt_uv,1.,
                               vec2(-town_dx.y,town_dx.x)*.71,vec2(-town_dy.y,town_dy.x)*.71);
  const vec3 luma=vec3(.26,.64,.10);
  // Soft glades and narrower exposed trails of soil, not flat clouds of color.
  float mottled=fractal(brush_point*.29+vec2(13.5,29.4));
  float forest_ink=clamp(woodland*(.46+.33*moss+.24*leafbed)+tree_stand*.30,0.,.94);
  float exposed_ink=smoothstep(.46,.79,mottled*.68+stain.y*.14+bare*.18);
  float soil_ink=clamp(exposed_ink*(.65+.22*exposed)*(1.-forest_ink*.57)+leafbed*floor_cover*.13,0.,.78);
  vec4 ink=mix(mix(turf,litter,forest_ink),earth,soil_ink);
  float old_value=dot(surface,luma);
  float ink_value=dot(ink.rgb,luma);
  // Match average exposure rather than matching each pixel's luminance;
  // the latter erased the texture from the first overview pass.
  float reference=mix(mix(.120,.082,forest_ink),.106,soil_ink);
  vec3 pigment=ink.rgb*clamp(old_value/reference,.55,2.15);
  pigment=mix(pigment,vec3(dot(pigment,luma)),.20);
  // Cooler moss pockets balance the warm earth without bringing back teal.
  pigment*=mix(vec3(.88,.96,.91),vec3(1.09,.97,.87),soil_ink);
  float grain=clamp(.94+(mottled-.5)*.51+(brush-.5)*.16,.71,1.19);
  pigment*=mix(1.,grain,town_resolution);
  surface=mix(surface,pigment,town_mix*.64);
  town_relief=clamp((ink.a-.48)*.82+(ink_value-reference)*.76,-.24,.24)
              *town_mix*town_resolution;
 }
 // Occasional slivers of limestone pavement, not stripes around every hill:
 // fractured light lips alternate with a mossy seam. Fade out when the
 // pattern becomes smaller than a pixel, independently of camera tilt.
 float chip_relief=0.;
 float lip_field=smoothstep(.49,.74,.56*talus_pattern+.44*broad);
 float outcrop=grassy_dry*lip_field*smoothstep(.28,.92,exposed)*(1.-woodland);
 if(outcrop>.025){
  vec2 bed_uv=vec2(dot(point,vec2(.165,.102)),dot(point,vec2(-.091,.139)));
  float seam=sin(bed_uv.x+brush*3.1+pasture.y*1.2);
  float fracture=n(bed_uv*.64+vec2(16.2,4.7));
  float width=max(.045,fwidth(seam)*1.6);
  float pixel_read=1.-smoothstep(.18,.65,max(length(dFdx(bed_uv)),length(dFdy(bed_uv))));
  float broken=smoothstep(.44,.67,fracture*.70+brush*.30)*outcrop*pixel_read;
  float lip=(1.-smoothstep(.075,.075+width,abs(seam-.16)))*broken;
  float joint=(1.-smoothstep(.09,.09+width,abs(seam+.19)))*broken;
  vec3 limestone_lip=surface*.72+vec3(.11,.097,.068);
  surface=mix(surface,limestone_lip,lip*.66)*(1.-joint*.15);
  chip_relief=(lip-joint)*.24;
 }
 const float coast_repeat = 5.8;
 vec2 shoreline_warp=vec2(fractal(point*.064+4.1),fractal(point*.055+16.7));
 vec2 coast_uv=(point+shoreline_warp*4.6+vec2(brush,broad)*.55)/coast_repeat;
 vec2 coast_dx=dFdx(coast_uv), coast_dy=dFdy(coast_uv);
 vec4 coast_info=coastal_climate(atlas);
 float proximity=raw_height<6.0 ? smoothstep(.004,.19,coast_info.r) : 0.0;
 float width=coastal_width(atlas);
 float sand=(1.0-smoothstep(.62*width+shore_variation,1.88*width+shore_variation,raw_height))*proximity;
 // Turf and dune grass reach down onto the upper beach in tongues and islands
 // (near_meadow.gd beach_turf plants its blades by the same field).
 float turf_field=sin(point.x*.083+1.9*sin(point.y*.051))*sin(point.y*.097+1.7*sin(point.x*.043));
 float beach_turf=smoothstep(-.10,.26,turf_field*.55+(.32-coast_info.r)*5.0+(brush-.5)*.42+(fine-.5)*.30+(n(point*.47+vec2(3.,8.))-.5)*.75)*smoothstep(.55,.80,raw_height);
 // The banks of a mouth carry the beach upstream, and no lawn lies under water.
 vec2 wet_edge=beach_factor(atlas)*mix(vec2(.86,1.50),vec2(.55,1.04),proximity);
 sand=max(sand,1.-smoothstep(wet_edge.x,wet_edge.y,raw_height+shore_variation*.30+(brush-.5)*.34));
 sand*=1.-.94*beach_turf;
 float relief=mix(0.5,ground.a,near_amount)+chip_relief;
 float tide=smoothstep(.02,.84,raw_height+(brush-.5)*.18);
 if(sand>0.001){
  vec4 beach=coastal_paint(atlas,coast_uv,coast_dx,coast_dy,tide,broad*.64+brush*.36);
  // No shore is one material: drifts of pale sand lie among stones and mud.
  float drifts=smoothstep(.47,.60,fractal(point*vec2(.047,.061)+vec2(3.7,22.1))+(brush-.5)*.30+(fine-.5)*.16+(fractal(point*.61)-.5)*.20);
  vec4 fine_sand=coast_swatch(0,coast_uv*.83+.37,coast_dx*.83,coast_dy*.83);
  beach=mix(beach,vec4(fine_sand.rgb*mix(vec3(.80,.82,.80),vec3(1.05,1.,.92),tide),fine_sand.a),drifts*.72);
  beach.rgb*=vec3(1.045,1.,.93)*(.90+.20*fractal(point*.11+vec2(9.,4.)));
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
 float relief_scale=mix(.024,.043,max(gravel_relief,face));
 float micro_fade=(1.-smoothstep(28.,111.,distance_to_camera))
                  *smoothstep(.95,3.8,raw_height)*(1.-sand)*(1.-face);
 float grit_mix=clamp(gravel_relief*.78+talus*.38,0.,1.);
 // Derive the continuous projection before the per-stamp sample branches.
 vec2 plate_uv=brush_point/vec2(6.8,7.3)+vec2(broad,pasture.y)*1.12;
 vec2 plate_dx=dFdx(plate_uv), plate_dy=dFdy(plate_uv);
 if(micro_fade>.008){
  vec3 height_plate=micro_height(plate_uv,plate_dx,plate_dy,stamps)-vec3(.48,.44,.42);
  float grain=mix(mix(height_plate.r,height_plate.g,clamp(bare*.72+woodland*.51,0.,1.)),height_plate.b,grit_mix);
  float exposed_grain=clamp(grain*1.35,-.24,.34);
  relief+=exposed_grain*micro_fade*(2.65+grit_mix*1.05);
  // Small pits hold a little cool pigment; dry crowns catch warmer light.
  surface*=1.+grain*micro_fade*(.25+grit_mix*.28);
  surface+=vec3(.054,.044,.024)*smoothstep(.065,.30,grain)*micro_fade*(.47+.53*grit_mix);
 }
 // Eye level: real blades, leaves and pebbles take over from the brush marks.
 // They keep the hue of the place and share its soil and woodland masks.
 float eye_level=(1.-smoothstep(16.,58.,distance_to_camera))*(1.-sand)*(1.-face)*smoothstep(.5,1.9,raw_height);
 vec2 ground_lean=vec2(0.);
 float bed_rough=.95;
 float bed_shade=1.;
 vec2 point_dx=dFdx(point),point_dy=dFdy(point);
 if(eye_level>.01){
  float where=n(point*.105+vec2(3.1,8.7));
  float where_b=n(point*.131+vec2(31.,5.));
  float stony=clamp(max(grit_mix*.85,talus*.7),0.,1.);
  float loam=clamp(max(bare*.95*(1.-woodland*.6),(1.-temperate)*.9)+cover_zones.z*.35*(1.-woodland),0.,1.);
  vec4 share=vec4(1.-loam,0.,loam,0.);
  // Leaves gather in drifts under the crowns; light places stay green.
  float drift_bed=smoothstep(.46,.74,woodland*.50+tree_stand*.12+pasture.y*.34+brush*.24);
  share=mix(share,vec4(.46,.86,.24,0.),drift_bed*smoothstep(.12,.45,woodland)*temperate);
  share=mix(share,vec4(.12,0.,.35,1.),stony*.8);
  vec3 bed_colour=vec3(0.);
  vec3 bed_mean=vec3(0.);
  float bed_height=0.,sum=.0001,top=-1.;
  GroundSample beds[4];
  float lift[4];
  for(int i=0;i<4;i++){
   lift[i]=-1.;
   if(share[i]<.06) continue;
   beds[i]=layer_loose(float(i),point,point_dx,point_dy,i==2?where_b:where);
   lift[i]=share[i]+beds[i].height*.42;
   top=max(top,lift[i]);
  }
  for(int i=0;i<4;i++){
   if(lift[i]<0.) continue;
   float w=max(lift[i]-top+.16,0.);
   bed_colour+=beds[i].colour*(i==1?vec3(.60,.60,.62):vec3(1.))*w; bed_mean+=layer_mean(float(i))*w;
   bed_height+=beds[i].height*w; ground_lean+=beds[i].lean*w;
   bed_rough+=(beds[i].rough-.95)*w; bed_shade+=(beds[i].shade-1.)*w; sum+=w;
  }
  bed_colour/=sum; bed_mean/=sum; bed_height/=sum; ground_lean/=sum;
  bed_rough=clamp(.95+(bed_rough-.95)/sum,.2,1.); bed_shade=clamp(1.+(bed_shade-1.)/sum,.2,1.);
  // Relative light of the modelled bed on the pigment of the place, and part
  // of its own colour, so that leaves stay brown and clover green.
  float value=dot(surface,vec3(.26,.64,.10))/max(dot(bed_mean,vec3(.26,.64,.10)),.01);
  vec3 own=bed_colour*clamp(value,.70,1.25);
  vec3 lit=surface*clamp(dot(bed_colour,vec3(.26,.64,.10))/max(dot(bed_mean,vec3(.26,.64,.10)),.02),.12,2.6);
  surface=mix(surface,mix(lit,own,.70),eye_level*.94);
  relief=mix(relief,bed_height,eye_level*.8);
  ground_lean*=eye_level;
  relief_scale*=1.-.8*eye_level;
 }
 // Vihma ajal (founders_rain): maa tumeneb ja läigib, tasastes lohkudes ja paljal mullal
 // tekivad lombid, kuhu langevad vihmarõngad. Kuival ajal ei muutu midagi.
 float wet=0.,puddle=0.;
 if(founders_rain>.01){
  float flat_ground=1.-smoothstep(.035,.12,max(surface_slope,steep));
  wet=founders_rain*(1.-face*.45)*(1.-sand*(1.-tide)*.5);
  float hollow=1.-smoothstep(.30,.62,relief);
  float puddle_field=fractal(point*.19+vec2(31.,9.))*.62+hollow*.24+bare*.22;
  puddle=smoothstep(.56,.66,puddle_field)*flat_ground*smoothstep(.30,.85,founders_rain)
        *(1.-sand)*(1.-face)*(1.-woodland*.55)*max(near_amount,.65*(1.-smoothstep(42.,92.,length(view_vertex))));
  relief=mix(relief,.36,puddle);
 }
 // Coarse bumps survive an overview; sand/cliff shaders still own their surfaces.
 relief+=town_relief*(1.-sand)*(1.-face);
 float normal_band=max(max(fine_detail,micro_fade*.89),town_mix*town_resolution*.46);
 normal=painted_relief(view_vertex,normal,relief,relief_scale*normal_band);
 normal=ground_normal(view,normal,ground_lean*(1.-puddle),1.15);
 // Reflectance is a surface property, not another sun painted onto the texture.
 float wet_sand=sand*(1.-tide);
 float stone_share=max(face,gravel_relief*.76)*(1.-sand);
 roughness=mix(mix(.98,.89,stone_share),.67,wet_sand);
 roughness=mix(roughness,bed_rough,eye_level);
 reflectance=mix(mix(.105,.18,stone_share),.25,wet_sand);
 // The near height plate already contains the grain; no extra texture reads.
 float recess=1.-smoothstep(.24,.56,relief);
 occlusion=1.-recess*max(near_amount,micro_fade)*mix(.09,.17,stone_share)*(1.-wet_sand*.55);
 occlusion*=mix(1.,bed_shade,eye_level*.7);
 if(wet>0.){
  surface*=1.-.27*wet;
  float grazing=1.-clamp(dot(normal,-normalize(view_vertex)),0.,1.);
  surface=rain_pool(surface,puddle,grazing,windrow,rain_rings(point,founders_wind.w));
  roughness=mix(mix(roughness,.52,wet*.65),.07,puddle);
  reflectance=mix(mix(reflectance,.30,wet*.5),.48,puddle);
  occlusion=mix(occlusion,1.,puddle);
 }
 // Sunlit pasture kept climbing to a bleached lime; hold its lightest greens back.
 float glare=smoothstep(.15,.34,dot(surface,vec3(.26,.64,.10)))*temperate*(1.-sand)*(1.-face);
 surface=mix(surface,surface*vec3(.68,.80,.86),glare);
 surface*=mix(vec3(1.),pasture_season(coast_info.a,founders_wind.w,windrow),temperate*(1.-sand)*(1.-face));
 // Neighbouring turf layers met as emerald patches in olive grass; keep them in one family.
 float family=.85*temperate*(1.-sand)*(1.-face);
 surface.r=mix(surface.r,max(surface.r,surface.g*.61),family);
 surface.b=mix(surface.b,min(surface.b,surface.g*.42),family);
 float seasonal_mix=founders_autumn*temperate*(1.0-sand)*(1.0-face)*smoothstep(0.22,0.72,windrow);
 surface*=mix(vec3(1.0),vec3(1.12,0.91,0.74),seasonal_mix);
 float snow_cover=max(founders_snow,coast_info.b);
 // Same world scale as the yard and its approaches in both terrain renderers.
 float soil_grain=close_grain(point*1.07,mix(EARTH_FIELD,MINERAL_FIELD,face),length(view_vertex));
 soil_grain*=(1.-puddle)*(1.-.9*snow_cover)*(.54+.46*max(bare,grit_mix));
 surface=worn_tint(surface,soil_grain,1.21);
 normal=close_normal(view_vertex,normal,soil_grain*.0045);
 roughness=clamp(roughness-soil_grain*.29,.07,1.);
 occlusion*=1.-.38*max(-soil_grain,0.);
 if(snow_cover>.001){
  float drift=snow_cover+(windrow-.5)*.49+(brush-.5)*.32+(relief-.5)*.18;
  float cover=smoothstep(.04,.91,drift)*smoothstep(0.,.21,snow_cover)*(1.-face*.9)*tide;
  vec3 powder=mix(vec3(.48,.61,.77),vec3(.90,.95,1.),smoothstep(.28,.92,drift));
  surface=mix(surface,powder*(.77+.24*brush+.19*relief),cover*.94);
  // Shallow hollows stay blue and shaded as the top of a drift brightens.
  occlusion=mix(occlusion,1.,cover*.73);
  roughness=mix(roughness,.93,cover);
 }
 return surface;

}
