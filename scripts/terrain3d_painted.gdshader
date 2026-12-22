// Copyright © 2023-2026 Cory Petkovsek, Roope Palmroos, and Contributors.
// Painted projection over the Terrain3D clipmap.

shader_type spatial;
render_mode blend_mix,depth_draw_opaque,cull_back,diffuse_burley,specular_schlick_ggx,skip_vertex_transform;

#include "res://scripts/terrain3d_clipmap.gdshaderinc"
uniform sampler2D wild_grass : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D limestone : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D scree : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
#include "res://scripts/detail_terrain_paint.gdshaderinc"

void fragment() {
	vec3 w_normal;
	vec4 tint, attributes;
	clipmap_data(UV, w_normal, tint, attributes);
	vec3 shaped_normal = mat3(VIEW_MATRIX) * w_normal;
	float roughness,reflectance,occlusion;
	ALBEDO = paint_detail(tint, v_vertex.xz + atlas_offset, v_vertex.xz,
	    1.0 - abs(w_normal.y), attributes.x, v_vertex.y, attributes.y, attributes.z, attributes.a,
	    VERTEX,mat3(VIEW_MATRIX), shaped_normal, roughness, reflectance, occlusion);
	ROUGHNESS = roughness;
	SPECULAR = reflectance;
	AO = occlusion;
	NORMAL = shaped_normal;
}
