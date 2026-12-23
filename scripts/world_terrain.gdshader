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

vec3 strategic_ground(vec3 painted,vec3 biome,vec2 lp,float raw,float elev,float slope,float pixel) {
 float broad=f149(lp*.021+vec2(3.1,7.7));
 float patches=f149(lp*.085+vec2(21.0,4.0));
 float tufts=n149(lp*1.45)*.6+n149(lp*3.1+8.0)*.4;
 float close=1.0-smoothstep(.12,.85,pixel);
 float grey=dot(biome,vec3(.30,.59,.11));
 vec3 land=mix(vec3(grey),biome,1.22);
 float green=smoothstep(.0,.07,biome.g-max(biome.r,biome.b));
 land*=mix(vec3(1.0),vec3(.80,.97,.74),green);
 land*=.78+.40*broad;
 land=mix(land,land*vec3(1.24,1.10,.74)+vec3(.022,.012,.0),smoothstep(.52,.74,patches)*.62*green);
 land=mix(land,land*vec3(.72,.88,.80),(1.0-smoothstep(.27,.46,patches))*.62*green);
 land*=mix(1.0,.84+.32*tufts,close*.75);
 // Higher ground is lighter and drier, hollows stay deep: height reads without shadows.
 float high=smoothstep(6.0,46.0,elev);
 land=mix(land,land*vec3(1.17,1.10,.92)+vec3(.016,.012,.004),high*.8);
 float stone=max(smoothstep(.13,.33,slope+(patches-.5)*.10)*smoothstep(9.0,30.0,elev),smoothstep(50.0,86.0,elev+(patches-.5)*26.0)*.82);
 float bands=.5+.5*sin(elev*.62+broad*7.0);
 vec3 cliff=mix(vec3(.245,.215,.185),vec3(.47,.425,.355),bands*.30+patches*.62);
 land=mix(land,cliff,stone);
 float cap=smoothstep(88.0,112.0,elev+(patches-.5)*34.0)*(1.0-smoothstep(.42,.70,slope));
 land=mix(land,vec3(.86,.89,.93),cap);
 // Seasonal, coastal and snow pigments still come from the shared painting.
 float shared=dot(painted,vec3(.30,.59,.11));
 float pale=smoothstep(.42,.66,shared)*(1.0-smoothstep(.0,.10,max(painted.r,painted.g)-painted.b));
 float shore=1.0-smoothstep(1.7,4.4,raw);
 return mix(land,painted,clamp(max(pale,shore),.14,1.0));
}

// Open country is almost level. A gentle roll gives it body under the low sun
// without inventing hills that the campaign or the detail map does not have.
vec2 country_roll(vec2 lp) {
 const float e=2.0;
 float here=f149(lp*.017+31.0);
 return vec2(f149((lp+vec2(e,0.0))*.017+31.0)-here,f149((lp+vec2(0.0,e))*.017+31.0)-here)/e;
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
 if(atlas_view>.001){
  vec2 roll=country_roll(terrain_pos.xz)*atlas_view*smoothstep(1.5,5.0,source_height);
  bold=normalize(bold-vec3(roll.x,0.0,roll.y)*9.0);
 }
 vec3 shaped_normal=normalize(mat3(VIEW_MATRIX)*bold);
 vec3 upright=shaped_normal;
 float pixel=max(length(dFdx(terrain_pos.xz)),length(dFdy(terrain_pos.xz)));
 ALBEDO=paint_world(terrain_pos,terrain_normal,COLOR.rgb,source_height,UV.y,VERTEX,shaped_normal);
 if(atlas_view>.001){
  float slope=1.0-clamp(abs(normalize(terrain_normal).y),0.0,1.0);
  ALBEDO=mix(ALBEDO,strategic_ground(ALBEDO,biome_at(terrain_pos.xz,COLOR.rgb),terrain_pos.xz,source_height,terrain_pos.y,slope,pixel),atlas_view);
  shaped_normal=normalize(mix(shaped_normal,upright,atlas_view*.8));
 }
 vec3 lamplight;
 ALBEDO=town_ground(ALBEDO,terrain_pos.xz,dFdx(terrain_pos.xz),dFdy(terrain_pos.xz),source_height,lamplight);
 EMISSION=lamplight*.55;
 ALBEDO=realm_marks(ALBEDO,terrain_pos.xz,pixel,source_height);
 ALBEDO=tile_lines(ALBEDO,terrain_pos.xz,pixel);
 NORMAL=shaped_normal;
 ROUGHNESS=1.0;METALLIC=0.0;
}
