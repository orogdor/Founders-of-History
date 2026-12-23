shader_type spatial;
render_mode cull_disabled;
#include "res://scripts/painted_relief.gdshaderinc"
varying vec3 terrain_pos;
varying vec3 terrain_normal;
varying float source_height;
uniform vec4 beach_color : source_color = vec4(0.8745,0.8078,0.6275,1.0);
uniform sampler2D painted_meadow : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D painted_forest : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D painted_soil : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D painted_stone : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D painted_sand : source_color, filter_linear_mipmap, repeat_enable;
uniform vec2 world_center=vec2(4850.0,3575.0);
void vertex(){
 terrain_pos=vec3(VERTEX.x*25.0+world_center.x,VERTEX.y/0.04+0.7,VERTEX.z*25.0+world_center.y);
 terrain_normal=normalize(NORMAL);
 source_height=UV.x;
}
#include "res://scripts/world_terrain_paint.gdshaderinc"

// Painted plans of the towns in view: x and y give the centre in atlas units, z the
// enlargement of the plan, w whether the layer is in use.
uniform vec4 town_places[20];
uniform sampler2DArray town_plans : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
// Hearths and lanterns after dark, 0 by day.
uniform float town_lights = 0.0;
vec3 town_ground(vec3 land,vec2 spot,vec2 spot_dx,vec2 spot_dy,float level,out vec3 glow) {
 glow=vec3(0.0);
 for(int i=0;i<20;i++){
  if(town_places[i].w<.5)continue;
  vec2 fit=vec2(4.5,3.9)/(town_places[i].z*256.0);
  vec2 uv=(spot-town_places[i].xy)*fit;
  vec2 rim=abs(uv);
  if(max(rim.x,rim.y)>.495)continue;
  vec4 plan=textureGrad(town_plans,vec3(uv+.5,float(i)),spot_dx*fit,spot_dy*fit);
  float grain=.90+.20*n149(spot*1.7)*(1.0-smoothstep(.2,1.4,length(spot_dx)));
  float dry=plan.a*smoothstep(.9,1.7,level);
  land=mix(land,plan.rgb*grain,dry);
  if(town_lights>.01){
   float lamps=smoothstep(.60,.88,n149(uv*62.0+float(i)*9.0));
   glow+=vec3(1.0,.50,.17)*dry*smoothstep(.85,.95,plan.a)*(.16+1.25*lamps)*town_lights;
  }
 }
 return land;
}

// 0 beside the detail map, 1 on the strategic map. The strategic picture keeps the
// same biomes and landforms, but reads as one clean relief instead of brush marks.
uniform float atlas_view : hint_range(0.0,1.0) = 0.0;
// Tile edges, faint in normal view and clear while an order is given.
uniform float tile_grid : hint_range(0.0,1.0) = 0.0;

// The colour of every tile, read with wandering coordinates: woods, steppe and
// sand meet in tongues and bays instead of along the squares of the map.
uniform sampler2D biome_map : source_color, filter_linear, repeat_disable;
vec3 biome_at(vec2 lp,vec3 fallback) {
 vec2 size=vec2(textureSize(biome_map,0));
 if(size.x<8.0)return fallback;
 vec2 cell=(lp-vec2(-650.0,-550.0))/50.0;
 vec2 drift=vec2(f149(lp*.017+11.0)-.5,f149(lp*.017+57.0)-.5)*2.3+vec2(n149(lp*.13+3.0)-.5,n149(lp*.13+29.0)-.5)*.42;
 vec2 at=cell+drift;
 // A second reading rounds the corners that one linear filter leaves.
 vec3 sum=texture(biome_map,at/size).rgb*.40;
 sum+=texture(biome_map,(at+vec2(.42,.18))/size).rgb*.15+texture(biome_map,(at+vec2(-.18,.42))/size).rgb*.15;
 sum+=texture(biome_map,(at+vec2(-.42,-.18))/size).rgb*.15+texture(biome_map,(at+vec2(.18,-.42))/size).rgb*.15;
 return sum;
}

// Painted ground of the campaign map. Eight swatches: meadow, steppe, desert, red rock,
// tundra, woodland floor, bare rock and snow; their alpha is the height of the paint.
uniform sampler2DArray land_swatches : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
// Slope in xy, height in z and gathered water in w of one eroded country.
uniform sampler2D land_relief : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D land_wear_a : filter_linear, repeat_disable;
uniform sampler2D land_wear_b : filter_linear, repeat_disable;

// Two places of the sheet, chosen by slow noise, so that the swatch never repeats visibly.
vec4 swatch(int kind,vec2 lp,vec2 lp_dx,vec2 lp_dy,float pixel,float wander) {
 float at=wander*7.0;float step_at=floor(at);
 vec2 first=vec2(h149(vec2(step_at,3.1)),h149(vec2(step_at,8.7)));
 vec2 second=vec2(h149(vec2(step_at+1.0,3.1)),h149(vec2(step_at+1.0,8.7)));
 vec4 a=textureGrad(land_swatches,vec3(lp/200.0+first,float(kind)),lp_dx/200.0,lp_dy/200.0);
 vec4 b=textureGrad(land_swatches,vec3(lp/200.0+second,float(kind)),lp_dx/200.0,lp_dy/200.0);
 vec4 near=mix(a,b,smoothstep(.25,.75,at-step_at+(b.a-a.a)*.5));
 // From afar the same paint is laid on larger, as a map maker would.
 float afar=smoothstep(.55,2.4,pixel)*.72;
 if(afar<.01)return near;
 vec2 wide=mat2(vec2(.891,.454),vec2(-.454,.891))*lp/690.0;
 return mix(near,textureGrad(land_swatches,vec3(wide,float(kind)),lp_dx/690.0,lp_dy/690.0),afar);
}

vec3 strategic_ground(vec3 painted,vec3 biome,vec2 lp,float raw,float elev,float slope,float pixel,vec3 facing,out vec2 lean) {
 vec2 lp_dx=dFdx(lp),lp_dy=dFdy(lp);
 vec2 far_at=mat2(vec2(.956,.292),vec2(-.292,.956))*lp/820.0;
 vec2 near_at=mat2(vec2(.695,-.719),vec2(.719,.695))*lp/310.0;
 vec4 far_form=textureGrad(land_relief,far_at,lp_dx/820.0,lp_dy/820.0);
 vec4 near_form=textureGrad(land_relief,near_at,lp_dx/310.0,lp_dy/310.0);
 vec2 far_lean=(far_form.xy*2.0-1.0)*mat2(vec2(.956,.292),vec2(-.292,.956));
 vec2 near_lean=(near_form.xy*2.0-1.0)*mat2(vec2(.695,-.719),vec2(.719,.695));
 float rise=far_form.z*.68+near_form.z*.32;

 vec2 size=vec2(textureSize(land_wear_a,0));
 vec2 cell=(lp-vec2(-650.0,-550.0))/50.0;
 vec2 drift=vec2(f149(lp*.017+11.0)-.5,f149(lp*.017+57.0)-.5)*4.2+vec2(n149(lp*.075+3.0)-.5,n149(lp*.075+29.0)-.5)*.85;
 vec4 wa=vec4(0.0),wb=vec4(0.0);
 for(int i=0;i<4;i++){
  vec2 at=(cell+drift+vec2(float(i&1)-.5,float(i>>1)-.5)*.62)/size;
  wa+=texture(land_wear_a,at)*.25;wb+=texture(land_wear_b,at)*.25;
 }
 float share[8];
 share[0]=wa.r;share[1]=wa.g;share[2]=wa.b;share[3]=wa.a;share[4]=wb.r;share[5]=wb.g;share[6]=wb.b;share[7]=wb.a;
 float wander=f149(lp*.0125+vec2(4.4,1.7));
 // Steep and high ground bares its rock; snow lies above and fills the gullies first.
 float bare=max(smoothstep(.10,.27,slope+(rise-.5)*.20)*smoothstep(24.0,44.0,elev),smoothstep(44.0,80.0,elev+(rise-.5)*50.0));
 bare*=1.0-share[3]*.75;
 float cap=smoothstep(84.0,108.0,elev-(rise-.5)*46.0)*(1.0-smoothstep(.30,.54,slope));
 // Mixed country keeps its two paints apart in patches instead of one muddy tone.
 float patches=f149(lp*.055+vec2(21.0,4.0));
 share[0]*=.45+1.1*patches;share[1]*=1.55-1.1*patches;
 for(int k=0;k<8;k++)share[k]=pow(share[k],1.7)*(1.0-bare)*(1.0-cap);
 share[6]+=bare*(1.0-cap);share[7]+=cap;

 float wall=smoothstep(.36,.60,slope);float elev_dx=dFdx(elev),elev_dy=dFdy(elev);
 vec4 paint[8];float top=0.0;
 for(int k=0;k<8;k++){
  if(share[k]<.02){share[k]=0.0;continue;}
  paint[k]=swatch(k,lp,lp_dx,lp_dy,pixel,wander);
  // A sheer wall takes its rock from the side, or the paint would run down it.
  if(k==6 && wall>.01){
   vec2 along=abs(facing.x)>abs(facing.z) ? lp.yx : lp;
   vec2 side=vec2(along.x,elev*1.4)/200.0;
   vec2 side_dx=vec2(dot(lp_dx,abs(facing.x)>abs(facing.z) ? vec2(0.0,1.0) : vec2(1.0,0.0)),elev_dx*1.4)/200.0;
   vec2 side_dy=vec2(dot(lp_dy,abs(facing.x)>abs(facing.z) ? vec2(0.0,1.0) : vec2(1.0,0.0)),elev_dy*1.4)/200.0;
   paint[k]=mix(paint[k],textureGrad(land_swatches,vec3(side,6.0),side_dx,side_dy),wall);
  }
  // The higher paint wins at a border: tufts stand in the sand, stones in the grass.
  share[k]=share[k]*(.35+paint[k].a);top=max(top,share[k]);
 }
 vec3 land=vec3(0.0);float sum=0.0;
 for(int k=0;k<8;k++){
  if(share[k]<=0.0)continue;
  float keep=max(0.0,share[k]-top*.62);land+=paint[k].rgb*keep;sum+=keep;
 }
 land/=max(sum,.0001);
 float open_land=1.0-clamp(bare+cap,0.0,1.0);
 // The climate of the tile still tints its paint.
 float grey=max(dot(land,vec3(.30,.59,.11)),.001);
 vec3 climate=biome/max(dot(biome,vec3(.30,.59,.11)),.02);
 land=mix(land,climate*grey,.20*open_land);
 // Lush hollows, dry backs, and long swathes of both.
 float lushness=smoothstep(.0,.06,land.g-land.r);
 float swathe=f149(lp*.0085+vec2(3.1,7.7));
 land=mix(land,land*vec3(1.22,1.09,.76)+vec3(.012,.007,.0),smoothstep(.48,.74,swathe*.6+rise*.4)*.60*open_land*(.35+.65*lushness));
 land=mix(land,land*vec3(.70,.88,.78),(1.0-smoothstep(.26,.50,swathe*.6+rise*.4))*.60*open_land*(.35+.65*lushness));
 float runs=smoothstep(.30,.85,far_form.w)*.6+smoothstep(.35,.9,near_form.w)*.4;
 land*=mix(vec3(1.0),vec3(.80,.90,.82),runs*.55*open_land);

 float level_ground=smoothstep(1.6,5.0,raw);
 float strength=level_ground*(.46+.50*bare+.28*share[3]*open_land)*(1.0-cap*.35);
 lean=(far_lean*1.05+near_lean*.62)*strength;
 // Part of the light is painted in: the country keeps its shape at noon and in haze.
 land*=clamp(1.0+dot(lean,vec2(-.62,-.66))*.80,.45,1.45);

 float shared=dot(painted,vec3(.30,.59,.11));
 float pale=smoothstep(.42,.66,shared)*(1.0-smoothstep(.0,.10,max(painted.r,painted.g)-painted.b));
 float shore=1.0-smoothstep(1.7,4.4,raw);
 return mix(land,painted,max(pale,shore));
}

// Owner colour per tile. The border follows the half-way line between tiles and the
// tint fades inward, so a realm reads as one shape and its inside stays natural.
uniform sampler2D realms : source_color, hint_default_transparent, filter_nearest, repeat_disable;
vec3 realm_marks(vec3 land,vec2 lp,float pixel,float level) {
 vec2 cell=(lp-vec2(-650.0,-550.0))/50.0-.5;
 ivec2 at=ivec2(floor(cell));vec2 f=fract(cell);f=f*f*(3.0-2.0*f);
 ivec2 last=textureSize(realms,0)-1;
 vec4 near[4];float share[4];
 near[0]=texelFetch(realms,clamp(at,ivec2(0),last),0);share[0]=(1.0-f.x)*(1.0-f.y);
 near[1]=texelFetch(realms,clamp(at+ivec2(1,0),ivec2(0),last),0);share[1]=f.x*(1.0-f.y);
 near[2]=texelFetch(realms,clamp(at+ivec2(0,1),ivec2(0),last),0);share[2]=(1.0-f.x)*f.y;
 near[3]=texelFetch(realms,clamp(at+ivec2(1,1),ivec2(0),last),0);share[3]=f.x*f.y;
 float best=0.0;vec3 ink=vec3(0.0);
 for(int i=0;i<4;i++){
  if(near[i].a<.5)continue;
  float sum=0.0;
  for(int j=0;j<4;j++)if(near[j].a>.5 && distance(near[i].rgb,near[j].rgb)<.02)sum+=share[j];
  if(sum>best){best=sum;ink=near[i].rgb;}
 }
 if(best<.5)return land;
 float depth=(best-.5)*2.0;
 float reach=clamp(pixel*.17,.075,.42);
 float line=1.0-smoothstep(reach*.75,reach,depth);
 float glow=pow(1.0-smoothstep(0.0,.95,depth),1.6);
 float dry=smoothstep(.5,1.3,level);
 land=mix(land,ink*.95,(.10+.46*glow)*dry);
 return mix(land,mix(ink,vec3(1.0),.16),line*.92*dry);
}

float tile_edge(vec2 cell,float width) {
 vec2 rim=min(fract(cell),1.0-fract(cell));
 return 1.0-smoothstep(width*.35,width,min(rim.x,rim.y));
}

vec3 tile_lines(vec3 land,vec2 lp,float pixel) {
 vec2 cell=(lp-vec2(-650.0,-550.0))/50.0;
 float width=max(.010,pixel*.045);
 land=mix(land,land*.60,tile_edge(cell,width)*tile_grid);
 return land;
}

void fragment() {
 // The two-sided campaign mesh can expose its back face. Use the same
 // authored upward normal as the clipmap instead of flipping the sunlight.
 // Relief is drawn stronger from afar, where a hill covers only a few pixels.
 vec3 bold=normalize(vec3(terrain_normal.x*(1.0+1.5*atlas_view),terrain_normal.y,terrain_normal.z*(1.0+1.5*atlas_view)));
 vec3 shaped_normal=normalize(mat3(VIEW_MATRIX)*bold);
 vec3 upright=shaped_normal;
 float pixel=max(length(dFdx(terrain_pos.xz)),length(dFdy(terrain_pos.xz)));
 // The brush painting of the detail map is needed for shores and for winter; elsewhere
 // the strategic picture covers it and the work is saved.
 vec4 climate=coastal_climate(terrain_pos.xz);
 float cold=climate.b+step(.001,climate.a)*(1.0-smoothstep(.145,.32,climate.a+cos((mod(founders_wind.w/4320.0,4.0)-1.5)*1.57079633)*.225));
 ALBEDO=vec3(0.0);
 if(atlas_view<.999 || source_height<4.6 || cold>.01 || terrain_pos.y>112.0)ALBEDO=paint_world(terrain_pos,terrain_normal,COLOR.rgb,source_height,UV.y,VERTEX,shaped_normal);
 if(atlas_view>.001){
  float slope=1.0-clamp(abs(normalize(terrain_normal).y),0.0,1.0);
  vec2 lean;
  ALBEDO=mix(ALBEDO,strategic_ground(ALBEDO,biome_at(terrain_pos.xz,COLOR.rgb),terrain_pos.xz,source_height,terrain_pos.y,slope,pixel,terrain_normal,lean),atlas_view);
  upright=normalize(mat3(VIEW_MATRIX)*normalize(bold+vec3(lean.x,0.0,lean.y)));
  shaped_normal=normalize(mix(shaped_normal,upright,atlas_view));
 }
 vec3 lamplight;
 ALBEDO=town_ground(ALBEDO,terrain_pos.xz,dFdx(terrain_pos.xz),dFdy(terrain_pos.xz),source_height,lamplight);
 EMISSION=lamplight*.55;
 ALBEDO=realm_marks(ALBEDO,terrain_pos.xz,pixel,source_height);
 ALBEDO=tile_lines(ALBEDO,terrain_pos.xz,pixel);
 NORMAL=shaped_normal;
 ROUGHNESS=1.0;METALLIC=0.0;
}
