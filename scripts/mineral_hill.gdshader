shader_type spatial;
render_mode cull_back, diffuse_burley, specular_schlick_ggx;
#include "res://scripts/painted_relief.gdshaderinc"
// The rise of the ground under a mineral. It carries the same painted country as the
// land around it, so its foot has no outline; only cut banks show earth and stone.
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
uniform sampler2D rock_face : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 rock_dark : source_color = vec3(0.42);
uniform vec3 rock_light : source_color = vec3(0.70);
uniform float dust = 0.2;          // how much broken stone whitens the yard
varying vec2 tile_uv;
varying float ground_height;
varying float beach_wobble;
varying vec3 at;
varying vec3 facing;
varying float trodden;             // the yard of the works

void vertex() {
 tile_uv=UV;
 ground_height=UV2.x;
 beach_wobble=UV2.y;
 at=(MODEL_MATRIX*vec4(VERTEX,1.0)).xyz;
 facing=normalize(MODEL_NORMAL_MATRIX*NORMAL);
 trodden=COLOR.b;
}
#include "res://scripts/detail_terrain_paint.gdshaderinc"

void fragment() {
 vec4 local_ground=vec4(base_color.rgb,forest_factor);
 if(blend_neighbours){
  float x=clamp(abs(tile_uv.x)/225.0,0.0,0.5),z=clamp(abs(tile_uv.y)/195.0,0.0,0.5);
  vec4 horizontal=tile_uv.x<0.0?ground_w:ground_e;
  vec4 vertical=tile_uv.y<0.0?ground_n:ground_s;
  vec4 diagonal=tile_uv.x<0.0?(tile_uv.y<0.0?ground_nw:ground_sw):(tile_uv.y<0.0?ground_ne:ground_se);
  local_ground=mix(mix(local_ground,horizontal,x),mix(vertical,diagonal,x),z);
 }
 vec2 point=tile_uv+painted_world_origin;
 vec3 lie=normalize(facing);
 vec3 turf_normal=NORMAL;
 float roughness,reflectance,occlusion;
 vec3 turf=paint_detail(local_ground,point,tile_uv,min(.10,1.-lie.y),ground_height,ground_height+.2,
   beach_wobble,0.0,forest_factor*.8,VERTEX,mat3(VIEW_MATRIX),turf_normal,roughness,reflectance,occlusion);

 vec3 metres=vec3(point.x,at.y,point.y);
 vec3 w=pow(abs(lie),vec3(4.));w/=max(.001,w.x+w.y+w.z);
 vec3 stone=texture(rock_face,metres.zy*.31).rgb*w.x+texture(rock_face,metres.xz*.31).rgb*w.y+texture(rock_face,metres.xy*.31).rgb*w.z;
 float value=dot(stone,vec3(.30,.55,.15));
 stone=mix(rock_dark,rock_light,clamp(value*1.45-.30,0.,1.));
 vec3 broken=texture(scree,metres.xz*.46).rgb*.6+texture(scree,metres.xz*1.35+vec2(.37,.11)).rgb*.4;
 float lump=dot(broken,vec3(.29,.54,.17));
 // Trodden earth with stone chips, darker where water stands, worn thin at its edge.
 float patch=n(metres.xz*.23+5.)*.6+n(metres.xz*.9)*.4;
 vec3 earth=mix(vec3(.150,.112,.074),vec3(.262,.212,.150),clamp(patch*.9+lump*.5-.2,0.,1.))*mix(.74,1.24,smoothstep(.2,.7,lump));
 earth=mix(earth,mix(rock_dark,rock_light,lump)*mix(.62,.92,lump),dust*smoothstep(.30,.70,patch+lump*.3));
 float worn=smoothstep(.28,.72,trodden+(n(metres.xz*.42+3.)-.5)*.75+(lump-.4)*.35)*smoothstep(.0,.14,trodden);
 vec3 ground=mix(turf,earth,worn);
 // A cut bank shows its soil, and stone below.
 float steep=1.-lie.y;
 float bare=smoothstep(.25,.42,steep+(value-.45)*.20+(n(metres.xz*.6)-.5)*.14);
 vec3 bank=mix(vec3(.205,.155,.102)*mix(.7,1.3,lump),stone*.8,.45*smoothstep(.40,.90,n(vec2(dot(metres.xz,vec2(.7,.7))*.9,metres.y*1.3))+value*.5-.1));
 ALBEDO=mix(ground,bank,bare);
 float near=1.-smoothstep(7.,48.,length(VERTEX));
 vec3 rough_normal=painted_relief(VERTEX,NORMAL,mix(lump,value,bare),.05*near);
 NORMAL=normalize(mix(turf_normal,rough_normal,max(bare,worn)));
 ROUGHNESS=mix(roughness,.92,max(bare,worn));
 SPECULAR=mix(reflectance,.18,max(bare,worn));
 AO=mix(occlusion,1.,max(bare,worn));
 ALBEDO=mix(ALBEDO,vec3(.80,.85,.89),founders_snow*smoothstep(.60,.90,lie.y)*max(bare,worn)*.8);
}
