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
varying float sampled_canopy;

void vertex() {
 scarp_band=COLOR.a;
 sampled_canopy=COLOR.r;
 ground_height=UV2.x;
	 relief_height=VERTEX.y;
 beach_wobble=UV2.y;
 tile_uv=UV;
 slope=1.0-abs(NORMAL.y);
}

#include "res://scripts/detail_terrain_paint.gdshaderinc"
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

 vec3 shaped_normal=NORMAL;
 float roughness,reflectance,occlusion;
 ALBEDO=paint_detail(local_ground,point,tile_uv,slope,ground_height,relief_height,
   beach_wobble,scarp_band,sampled_canopy,VERTEX,mat3(VIEW_MATRIX),shaped_normal,roughness,reflectance,occlusion);
 NORMAL=shaped_normal;
 ROUGHNESS=roughness;
 SPECULAR=reflectance;
 AO=occlusion;
}
