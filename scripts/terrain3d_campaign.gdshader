// Copyright © 2023-2026 Cory Petkovsek, Roope Palmroos, and Contributors.
// Painted projection over the Terrain3D clipmap.

shader_type spatial;
render_mode blend_mix,depth_draw_opaque,cull_back,diffuse_burley,specular_schlick_ggx,skip_vertex_transform;

#include "res://scripts/terrain3d_clipmap.gdshaderinc"
uniform sampler2D painted_stone : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
#include "res://scripts/world_terrain_paint.gdshaderinc"

void fragment() {
	vec3 w_normal;
	vec4 tint, attributes;
	clipmap_data(UV, w_normal, tint, attributes);
	vec3 shaped_normal = mat3(VIEW_MATRIX) * w_normal;
	vec3 atlas_point = vec3(v_vertex.x * 25.0 + atlas_offset.x,
	                       v_vertex.y / 0.04 + 0.7,
	                       v_vertex.z * 25.0 + atlas_offset.y);
	ALBEDO = paint_world(atlas_point, w_normal, tint.rgb, attributes.x, attributes.z, VERTEX, shaped_normal);
	ROUGHNESS = 1.0;
	NORMAL = shaped_normal;
}
