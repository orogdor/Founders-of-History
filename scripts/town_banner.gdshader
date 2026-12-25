shader_type spatial;
render_mode cull_disabled, diffuse_burley;
#include "res://scripts/founders_wind.gdshaderinc"
#include "res://scripts/roof_weather.gdshaderinc"
// Cloth of the town: hung from a pole (flag) or down a wall (hanging). UV.x runs from the
// fixed edge outwards on a flag, UV.y down a hanging. COLOR is the colour of the owner.
uniform bool flying = false;
uniform sampler2D weave : filter_linear_mipmap_anisotropic, repeat_enable;
varying vec3 dye;

void vertex() {
	vec2 spot = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xz;
	float force = clamp(length(wind_at(spot)) * 1.3, 0.12, 1.0);
	float phase = founders_wind.w * (flying ? 5.2 : 2.3) + (spot.x + founders_origin.x) * 1.7 + (spot.y + founders_origin.y) * 2.3;
	dye = COLOR.rgb;
	if (flying) {
		float t = UV.x;
		VERTEX.z += sin(t * 6.5 - phase) * 0.17 * t * (0.45 + force);
		VERTEX.y -= (1.0 - force) * t * t * 0.55;
		NORMAL = normalize(vec3(-cos(t * 6.5 - phase) * 0.7 * t, 0.0, 1.0));
		vec2 lee = normalize(founders_wind.xy + vec2(0.0001, 0.0));
		mat3 turn = mat3(vec3(lee.x, 0.0, lee.y), vec3(0.0, 1.0, 0.0), vec3(-lee.y, 0.0, lee.x));
		vec3 size = vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz), 1.0);
		VERTEX = inverse(mat3(MODEL_MATRIX)) * (turn * (VERTEX * size));
		NORMAL = normalize(turn * NORMAL);
	} else {
		float t = UV.y;
		VERTEX.z += (0.5 + 0.5 * sin(t * 3.4 - phase + UV.x * 1.2)) * 0.13 * t * force;
		NORMAL = normalize(vec3(sin(UV.x * 9.0) * 0.22, 0.12 * sin(t * 3.4 - phase), 1.0));
	}
}

void fragment() {
	vec3 cloth = dye;
	vec3 pale = OUTPUT_IS_SRGB ? vec3(0.87, 0.81, 0.66) : vec3(0.73, 0.62, 0.39);
	vec2 q = UV;
	// A plain field, two pale bands and a lozenge: bold enough to read from the hill.
	float along = flying ? q.x : q.y;
	float across = flying ? q.y : q.x;
	float band = step(0.12, along) * step(along, 0.18) + step(0.80, along) * step(along, 0.86);
	vec2 d = abs(vec2((along - 0.48) * (flying ? 1.5 : 2.6), across - 0.5));
	float sign_ = step(d.x + d.y, 0.34) * step(0.20, d.x + d.y) + step(d.x + d.y, 0.10);
	cloth = mix(cloth, pale, clamp(band + sign_, 0.0, 1.0));
	float thread = texture(weave, q * vec2(3.0, 5.0)).r;
	float fold = 0.86 + 0.22 * sin(across * 12.0 + along * 2.0);
	cloth *= mix(0.72, 1.16, thread) * fold;
	cloth *= 1.0 - 0.28 * smoothstep(0.72, 1.0, along) * weather_patch(q * 9.0);
	if (!FRONT_FACING) NORMAL = -NORMAL;
	ALBEDO = roof_weather(cloth, thread, 0.1, q);
	BACKLIGHT = cloth * 0.25;
	ROUGHNESS = 0.92;
	SPECULAR = 0.12;
	// Frayed hem.
	if (along > 0.94 + 0.06 * weather_hash(vec2(floor(across * 14.0), 3.0))) discard;
}
