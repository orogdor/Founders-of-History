shader_type spatial;
render_mode cull_disabled, diffuse_burley;
#include "res://scripts/scene_place.gdshaderinc"
#include "res://scripts/painted_relief.gdshaderinc"
#include "res://scripts/ground_layers.gdshaderinc"
// Mineral deposits of the detail map. The vertex colour names the mineral; the grain of
// stone or earth, the damp foot and the moss come from the materials of the land.
uniform sampler2D grain_map : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform bool earthy = false; // clay: a dug bank that runs out into the turf
uniform vec2 half_size = vec2(2.6, 2.2);
global uniform float founders_rain;
global uniform float founders_snow;
varying vec3 local;
varying vec3 place;
varying vec3 facing;

void vertex() {
	local = VERTEX;
	place = ground_place((MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz);
	facing = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}

void fragment() {
	vec3 w = pow(abs(facing), vec3(3.0)); w /= max(0.001, w.x + w.y + w.z);
	vec3 p = place * 0.34;
	vec4 stone = texture(grain_map, p.zy) * w.x + texture(grain_map, p.xy) * w.z + texture(grain_map, p.xz) * w.y;
	float value = dot(stone.rgb, vec3(0.29, 0.54, 0.17));
	vec3 mineral = COLOR.rgb;
	float up = clamp(facing.y, 0.0, 1.0);
	float relief = value;
	ROUGHNESS = 0.92;
	if (earthy) {
		vec2 gx = dFdx(place.xz), gy = dFdy(place.xz);
		GroundSample bed = layer_loose(EARTH, place.xz, gx, gy, fract(place.x * 0.07 + place.z * 0.05));
		float rim = length(local.xz / half_size);
		float wobble = texture(grain_map, place.xz * 0.11).g;
		float fine = texture(grain_map, place.xz * 0.47).r;
		rim += 0.20 * sin(atan(local.z, local.x) * 3.0 + place.x) + 0.10 * sin(atan(local.z, local.x) * 7.0 + place.z);
		if (rim + (wobble - 0.3) * 0.55 + (fine - 0.3) * 0.16 > 0.80) { discard; }
		// Buff clay in the cut, rusty stains in the dry crust, wet grey in the hollows.
		vec3 buff = mix(vec3(0.355, 0.205, 0.115), vec3(0.47, 0.315, 0.185), smoothstep(0.15, 0.5, wobble));
		buff = mix(buff, vec3(0.38, 0.13, 0.055), smoothstep(0.30, 0.55, fine) * 0.55);
		float spade = smoothstep(0.30, 0.95, sin(local.y * 26.0 + local.x * 1.7 + wobble * 6.0)) * (1.0 - up * 0.8);
		mineral = buff * (0.55 + 0.75 * dot(bed.colour, vec3(0.3, 0.55, 0.15)) / 0.139 * 0.6) * (1.0 - 0.28 * spade);
		mineral = mix(mineral, vec3(0.115, 0.095, 0.066), smoothstep(0.45, 0.80, rim) * 0.7);
		mineral = mix(mineral, vec3(dot(mineral, vec3(0.3, 0.58, 0.12))) * vec3(1.16, 0.98, 0.76), 0.55);
		mineral *= 0.60 * mix(0.70, 1.10, smoothstep(0.02, 0.42, local.y));
		relief = bed.height;
	} else {
		float light = smoothstep(0.04, 0.55, value);
		mineral = mix(mineral, vec3(dot(mineral, vec3(0.3, 0.58, 0.12))), 0.40) * (0.52 + 0.85 * light);
		float moss = smoothstep(0.42, 0.72, stone.a * 0.5 + up * 0.42 + (value - 0.3) * 0.4) * smoothstep(0.5, 0.95, up);
		mineral = mix(mineral, mineral * vec3(0.72, 0.86, 0.48) + vec3(0.010, 0.016, 0.0), moss * 0.55);
		mineral *= mix(0.60, 1.0, smoothstep(-0.05, 0.55, local.y));
	}
	ALBEDO = mix(mineral * (1.0 - 0.25 * founders_rain), vec3(0.80, 0.85, 0.89), founders_snow * smoothstep(0.45, 0.85, up) * 0.85);
	ROUGHNESS -= 0.35 * founders_rain;
	SPECULAR = 0.16;
	NORMAL = painted_relief(VERTEX, NORMAL, relief, 0.040 * (1.0 - smoothstep(30.0, 75.0, length(VERTEX))));
}
