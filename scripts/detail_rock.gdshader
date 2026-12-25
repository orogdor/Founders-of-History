shader_type spatial;
render_mode diffuse_burley;
#include "res://scripts/scene_place.gdshaderinc"
#include "res://scripts/painted_relief.gdshaderinc"
#include "res://scripts/ground_layers.gdshaderinc"

uniform sampler2D limestone : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D moss : source_color, filter_linear_mipmap, repeat_enable;
uniform bool object_paint = false;
uniform bool weathered_patina = false;
varying vec3 world_position;
varying vec3 stone_normal;
varying vec3 local_position;

void vertex() {
	local_position = VERTEX;
	world_position = ground_place((MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz);
	stone_normal = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}

void fragment() {
	vec3 p = object_paint ? local_position * 3.2 : world_position;
	vec3 face = abs(stone_normal);
	vec2 ledge_uv = vec2(p.x * step(0.39, face.z) + p.z * step(0.39, face.x), -p.y);
	vec4 cliff = texture(limestone, ledge_uv * 0.42);
	vec4 surface = texture(limestone, p.xz * 0.32);
	vec4 rock = mix(cliff, surface, smoothstep(0.38, 0.83, face.y));
	float moss_height = texture(moss, p.xz * 0.31).a;
	float moss_cover = smoothstep(0.61, 0.88, moss_height + stone_normal.y * 0.20) * smoothstep(0.08, 0.82, stone_normal.y);
	vec3 green_stone = rock.rgb * vec3(0.74, 0.90, 0.58);
	float footing = 0.72 + 0.28 * smoothstep(-0.16, 0.60, local_position.y);
	ALBEDO = mix(rock.rgb, green_stone, moss_cover * 0.83) * footing;
	if (object_paint) {
		float light = dot(rock.rgb,vec3(.27,.58,.15));
		float stratum = sin(local_position.y * 16.0 + local_position.x * 2.6 + sin(local_position.z * 3.7));
		vec3 stone = mix(vec3(.12,.115,.105),vec3(.38,.37,.31),smoothstep(.10,.74,light + .065 * stratum));
		ALBEDO = mix(stone,stone*vec3(.78,.93,.62),moss_cover*.64)*footing;
	}
	if (weathered_patina) {
		// In the new meshes the vertex pigments follow the individual strata.
		// Darken damp feet rather than painting the whole boulder uniformly.
		float dry = smoothstep(0.01, 0.41, local_position.y);
		float striae = 0.96 + 0.04 * sin(local_position.y * 22.0 + local_position.x * 2.9);
		ALBEDO *= mix(vec3(0.69,0.78,0.78),vec3(1.13,1.11,1.05),dry) * striae * (COLOR.rgb * 0.67 + 0.35);
		ROUGHNESS = mix(0.67, 0.94, dry);
	} else {
		ROUGHNESS = 0.91;
	}
	// Crystals and pits at arm's length, from the modelled earth and gravel.
	float metres = length(VERTEX);
	float close = 1.0 - smoothstep(9.0, 30.0, metres);
	if (close > 0.01) {
		vec2 fine_uv = (face.y > 0.6 ? p.xz : ledge_uv) * 0.55;
		vec4 fine = texture(ground_colour, vec3(fine_uv, EARTH));
		float value = dot(fine.rgb, vec3(0.3, 0.55, 0.15)) / 0.139;
		ALBEDO *= mix(1.0, clamp(value, 0.5, 1.6), close * 0.7);
	}
	ALBEDO *= vec3(1.02, 0.99, 0.93);
	NORMAL = painted_relief(VERTEX, NORMAL, mix(rock.a, moss_height, moss_cover * 0.25), 0.043);
	SPECULAR = 0.18;
}
