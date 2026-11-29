shader_type spatial;
render_mode diffuse_burley;
#include "res://scripts/painted_relief.gdshaderinc"

uniform sampler2D limestone : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D moss : source_color, filter_linear_mipmap, repeat_enable;
varying vec3 world_position;
varying vec3 stone_normal;
varying vec3 local_position;

void vertex() {
	local_position = VERTEX;
	world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	stone_normal = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}

void fragment() {
	vec3 face = abs(stone_normal);
	vec2 ledge_uv = vec2(world_position.x * step(0.39, face.z) + world_position.z * step(0.39, face.x), -world_position.y);
	vec4 cliff = texture(limestone, ledge_uv * 0.42);
	vec4 surface = texture(limestone, world_position.xz * 0.32);
	vec4 rock = mix(cliff, surface, smoothstep(0.38, 0.83, face.y));
	float moss_height = texture(moss, world_position.xz * 0.31).a;
	float moss_cover = smoothstep(0.61, 0.88, moss_height + stone_normal.y * 0.20) * smoothstep(0.08, 0.82, stone_normal.y);
	vec3 green_stone = rock.rgb * vec3(0.74, 0.90, 0.58);
	float footing = 0.72 + 0.28 * smoothstep(-0.16, 0.60, local_position.y);
	ALBEDO = mix(rock.rgb, green_stone, moss_cover * 0.83) * footing;
	NORMAL = painted_relief(VERTEX, NORMAL, mix(rock.a, moss_height, moss_cover * 0.25), 0.043);
	ROUGHNESS = 0.91;
	SPECULAR = 0.18;
}
