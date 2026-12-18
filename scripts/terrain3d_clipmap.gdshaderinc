// Copyright © 2023-2026 Cory Petkovsek, Roope Palmroos, and Contributors.
// Inline Functions
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
    #define fma(a, b, c) ((a) * (b) + (c))
    #define dFdxCoarse(a) dFdx(a)
    #define dFdyCoarse(a) dFdy(a)
#endif

// Private uniforms
// Commented uniforms aren't needed for this shader, but are available for your own needs.
group_uniforms private;
uniform vec3 _target_pos = vec3(0.f);
uniform float _mesh_size = 48.f;
uniform float _subdiv = 1.f;
uniform uint _background_mode = 1u; // NONE = 0, FLAT = 1, NOISE = 2
uniform uint _mouse_layer = 0x80000000u; // Layer 32
uniform float _vertex_spacing = 1.0;
uniform float _vertex_density = 1.0; // = 1./_vertex_spacing
uniform float _region_size = 1024.0;
uniform float _region_texel_size = 0.0009765625; // = 1./region_size
uniform int _region_map_size = 32;
uniform int _region_map[1024];
uniform highp sampler2DArray _height_maps : repeat_disable;

group_uniforms;

// Public uniforms


#include "res://scripts/painted_relief.gdshaderinc"
uniform sampler2D map_tint : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D map_attributes : filter_linear, repeat_disable;
uniform sampler2D map_normal : filter_linear_mipmap, repeat_disable;
uniform vec2 map_pixel_offset;
uniform vec2 map_size;
uniform vec2 atlas_offset;
uniform sampler2D painted_meadow : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D painted_forest : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D painted_soil : source_color, filter_linear_mipmap_anisotropic, repeat_enable;

// Varyings & Types
// Some are required for editor functions
varying vec3 v_vertex;

////////////////////////
// Vertex
////////////////////////

// Takes in world space XZ (UV) coordinates
// Returns ivec3 with:
// XY: (0 to _region_size - 1) coordinates within a region
// Z: layer index used for texturearrays, -1 if not in a region
ivec3 get_index_coord(const vec2 uv) {
	vec2 r_uv = round(uv);
	ivec2 pos = ivec2(floor(r_uv * _region_texel_size)) + (_region_map_size / 2);
	ivec2 pixel = ivec2(mod(r_uv, _region_size));
	if (_region_map_size <= 0 || _region_map_size > 32 ||
			any(lessThan(pos, ivec2(0))) || any(greaterThanEqual(pos, ivec2(_region_map_size)))) {
		return ivec3(pixel, -1);
	}
	int layer = _region_map[pos.y * _region_map_size + pos.x] - 1;
	return ivec3(pixel, layer);
}

// Clipmap rings can cross the edge of the imported image, even while their
// centre is on land. Check each sample, including both ends of a LOD morph.
float ground_height(ivec3 coord) {
	ivec3 size = textureSize(_height_maps, 0);
	if (any(lessThan(coord, ivec3(0))) || any(greaterThanEqual(coord, size))) {
		return -40.0;
	}
	return texelFetch(_height_maps, coord, 0).r;
}

float interpolated_height(vec2 pos) {
	const vec2 offsets = vec2(0, 1);
	vec2 index_id = floor(pos);
	ivec3 index[4];
	index[0] = get_index_coord(index_id + offsets.xy);
	index[1] = get_index_coord(index_id + offsets.yy);
	index[2] = get_index_coord(index_id + offsets.yx);
	index[3] = get_index_coord(index_id + offsets.xx);
	float h0 = ground_height(index[0]);
	float h1 = ground_height(index[1]);
	float h2 = ground_height(index[2]);
	float h3 = ground_height(index[3]);
	vec2 f = fract(pos);
	vec2 i = 1.0 - f;
	vec4 w = vec4(i.x * f.y, f.x * f.y, f.x * i.y, i.x * i.y);
	float h = h0 * w[0] + h1 * w[1] + h2 * w[2] + h3 * w[3];
	return h;
}

void vertex() {
	// Get vertex of flat plane in world coordinates and set world UV
	v_vertex = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;

	// Geomorph vertex across clipmap LODs, set end and start for linear height interpolate
	float scale = MODEL_MATRIX[0][0];
	float inv_scale = 1.0 / scale;
	float max_xz = max(abs(v_vertex.x - _target_pos.x), abs(v_vertex.z - _target_pos.z));
	float vertex_lerp = smoothstep(0.0, 1.0, (max_xz * inv_scale - _mesh_size - 4.0) / (_mesh_size - 4.0));
	vec2 vertex_fract = fract(VERTEX.xz * 0.5) * 2.0;
	// For LOD0 morph from a regular grid to an alternating grid to align with LOD1+
	vec2 shift = (scale < _vertex_spacing / _subdiv + 1e-6) ? // LOD0 or not
		// Shift from regular to symmetric
		mix(vertex_fract, vec2(vertex_fract.x, -vertex_fract.y),
			round(fract(round(mod(v_vertex.z * inv_scale, 4.0)) *
			round(mod(v_vertex.x * inv_scale, 4.0)) * 0.25))) :
		// Symmetric shift
		vertex_fract * round((fract(v_vertex.xz * 0.25 * inv_scale) - 0.5) * 4.0);
	vec2 start_pos = v_vertex.xz * _vertex_density;
	vec2 end_pos = (v_vertex.xz - shift * scale) * _vertex_density;
	v_vertex.xz -= shift * scale * vertex_lerp;

	// UV coordinates in region space. 0-1 covers 1 region, 1-2 is the next region, etc.
	UV = v_vertex.xz * _vertex_density;

	// UV coordinates in region space + texel offset. Values are 0 to 1 within regions
	UV2 = fma(UV, vec2(_region_texel_size), vec2(0.5 * _region_texel_size));

	// Our imports have no control-map holes. Keep off-map vertices finite
	// and below the water, without reading an unallocated control layer.
	if (scale < _vertex_spacing) {
		v_vertex.y = interpolated_height(UV);
	} else {
		float start_h = ground_height(get_index_coord(start_pos));
		float end_h = ground_height(get_index_coord(end_pos));
		v_vertex.y = mix(start_h, end_h, vertex_lerp);
	}

	// Convert model space to view space w/ skip_vertex_transform render mode
	VERTEX = (VIEW_MATRIX * vec4(v_vertex, 1.0)).xyz;
	NORMAL = normalize((MODELVIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	BINORMAL = normalize((MODELVIEW_MATRIX * vec4(BINORMAL, 0.0)).xyz);
	TANGENT = normalize((MODELVIEW_MATRIX * vec4(TANGENT, 0.0)).xyz);
}

////////////////////////
// Fragment
////////////////////////
void clipmap_data(vec2 uv, out vec3 w_normal, out vec4 tint, out vec4 attributes) {
	vec2 map_uv = (uv - map_pixel_offset + vec2(0.5)) / map_size;
	if (any(lessThan(map_uv, vec2(0.0))) || any(greaterThan(map_uv, vec2(1.0)))) {
		discard;
	}
	// This is the original ground's smooth normal. Sampling it avoids both clipmap
	// seam lighting and repeated elevation texture fetches in the fragment shader.
	vec2 normal_xz = texture(map_normal, map_uv).rg * 2.0 - 1.0;
	w_normal = normalize(vec3(normal_xz.x, sqrt(max(0.0, 1.0 - dot(normal_xz, normal_xz))), normal_xz.y));
	tint = texture(map_tint, map_uv);
	attributes = texture(map_attributes, map_uv);
}
