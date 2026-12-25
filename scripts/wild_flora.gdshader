shader_type spatial;
render_mode cull_disabled, diffuse_burley;
#include "res://scripts/founders_wind.gdshaderinc"
global uniform float founders_autumn;
global uniform float founders_rain;
global uniform float founders_snow;
// Flowers, mushrooms, fallen leaves and shore plants of wild_flora.gd.
// COLOR.rgb is linear paint and COLOR.a the way up the plant.
uniform float sway = 0.11;
uniform float glow = 0.3;
// Share of the plant that snow covers.
uniform float wilts = 1.0;
// Fallen leaves are fresh and bright in autumn; COLOR.a tells them apart.
uniform float turns = 0.0;
// Colonies around the camera sink into the turf at this distance; 0 keeps them everywhere.
uniform float reach = 0.0;
varying float tip;
varying float rare;

void vertex() {
	vec3 root = MODEL_MATRIX[3].xyz;
	float roll = fract(sin(dot(root.xz, vec2(12.9898, 78.233))) * 43758.5453);
	rare = roll;
	tip = COLOR.a;
	float stand = 1.0 - wilts * smoothstep(0.10 + 0.25 * roll, 0.35 + 0.30 * roll, founders_snow);
	if (reach > 0.0) {
		float metres = length((VIEW_MATRIX * vec4(root, 1.0)).xyz);
		stand *= 1.0 - smoothstep(reach * (0.55 + 0.30 * roll), reach * (0.70 + 0.30 * roll), metres);
	}
	VERTEX += local_wind(MODEL_MATRIX, wind_at(root.xz + VERTEX.xz * 4.0)) * sway * tip * tip;
	VERTEX *= stand;
}

void fragment() {
	vec3 paint = COLOR.rgb;
	if (turns > 0.5) {
		vec3 fresh = mix(vec3(0.50, 0.17, 0.035), vec3(0.62, 0.40, 0.07), fract(tip * 5.3 + rare));
		paint = mix(paint, fresh, founders_autumn * step(tip, 0.72) * 0.85);
	}
	paint *= mix(vec3(1.0), vec3(1.06, 0.94, 0.74), founders_autumn * (1.0 - turns) * 0.8);
	paint *= 1.0 - 0.22 * founders_rain;
	vec3 facing = FRONT_FACING ? NORMAL : -NORMAL;
	vec3 up = (VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz;
	NORMAL = normalize(mix(facing, up, 0.30));
	ALBEDO = mix(paint, vec3(0.70, 0.77, 0.84), founders_snow * 0.45);
	BACKLIGHT = paint * glow;
	ROUGHNESS = mix(0.80, 0.42, founders_rain);
	SPECULAR = 0.22;
}
