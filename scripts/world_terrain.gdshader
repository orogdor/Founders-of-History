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

void fragment() {
 // The two-sided campaign mesh can expose its back face. Use the same
 // authored upward normal as the clipmap instead of flipping the sunlight.
 vec3 shaped_normal=normalize(mat3(VIEW_MATRIX)*terrain_normal);
 ALBEDO=paint_world(terrain_pos,terrain_normal,COLOR.rgb,source_height,UV.y,VERTEX,shaped_normal);
 NORMAL=shaped_normal;
 ROUGHNESS=1.0;METALLIC=0.0;
}
