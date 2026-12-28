// Copyright © 2023-2026 Cory Petkovsek, Roope Palmroos, and Contributors.
// Painted projection over the Terrain3D clipmap.

shader_type spatial;
render_mode blend_mix,depth_draw_opaque,cull_disabled,diffuse_burley,specular_schlick_ggx,skip_vertex_transform;

#include "res://scripts/terrain3d_clipmap.gdshaderinc"
uniform sampler2D painted_stone : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
#include "res://scripts/world_terrain_paint.gdshaderinc"

#define TERRAIN_CLIPMAP
#include "res://scripts/world_atlas.gdshaderinc"
