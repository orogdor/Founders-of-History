shader_type spatial;
render_mode diffuse_burley;
#include "res://scripts/close_surface.gdshaderinc"
#include "res://scripts/roof_weather.gdshaderinc"
// Baked coverings of the heritage houses. The surface map packs height,
// roughness and shade. COLOR.a is 0 under a roof, else .5 at the ground rising to
// 1 above the reach of splashed earth (heritage_mesh.gd).

uniform sampler2D albedo_map : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D normal_map : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D surface_map : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
// Relief in repeats of the map: metres of depth over metres of pattern.
uniform float relief = 0.0;
uniform float normal_depth = 1.0;
uniform float gloss = 0.16;
uniform bool roof = false;
uniform float growth = 1.0;
uniform int grain = 0;

varying vec3 place;
varying vec3 facing;

void vertex() {
	place = ground_place((MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz);
	facing = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	if (!OUTPUT_IS_SRGB) {
		COLOR.rgb = mix(pow((COLOR.rgb + vec3(0.055)) * (1.0 / 1.055), vec3(2.4)), COLOR.rgb * (1.0 / 12.92), lessThan(COLOR.rgb, vec3(0.04045)));
	}
}

float sunk(vec2 uv, vec2 dx, vec2 dy) {
	return 1.0 - textureGrad(surface_map, uv, dx, dy).r;
}

vec2 trace(vec2 uv, vec2 travel, vec2 dx, vec2 dy, float steps) {
	// A slightly blurred height keeps the grain out of the silhouettes.
	dx *= 2.5;
	dy *= 2.5;
	float over = 0.0, under = 1.0;
	for (float i = 1.0; i <= steps; i += 1.0) {
		float layer = i / steps;
		if (sunk(uv - travel * layer, dx, dy) <= layer) {
			under = layer;
			break;
		}
		over = layer;
	}
	for (int k = 0; k < 4; k++) {
		float mid = (over + under) * 0.5;
		if (sunk(uv - travel * mid, dx, dy) <= mid) under = mid; else over = mid;
	}
	return uv - travel * (over + under) * 0.5;
}

void fragment() {
	float metres = length(VERTEX);
	float open = step(0.25, COLOR.a);
	float low = open * (1.0 - clamp(COLOR.a * 2.0 - 1.0, 0.0, 1.0));
	vec2 uv = UV;
	vec2 dx = dFdx(UV), dy = dFdy(UV);
	if (relief > 0.0 && metres < 34.0) {
		// The binormal points up the picture, v runs down it.
		vec3 eye = vec3(dot(VIEW, TANGENT), -dot(VIEW, BINORMAL), dot(VIEW, NORMAL));
		float fade = 1.0 - smoothstep(16.0, 34.0, metres);
		vec2 travel = eye.xy / max(eye.z, 0.36) * relief * fade;
		if (length(travel) > 0.0008) {
			uv = trace(UV, travel, dx, dy, mix(mix(38.0, 14.0, clamp(eye.z, 0.0, 1.0)), 9.0, smoothstep(9.0, 26.0, metres)));
		}
	}
	vec3 paint = textureGrad(albedo_map, uv, dx, dy).rgb * COLOR.rgb;
	vec3 surface = textureGrad(surface_map, uv, dx, dy).rgb;
	vec3 bump = textureGrad(normal_map, uv, dx, dy).rgb;

	// Weather stains wider than one repeat, so that no wall shows its tile.
	vec2 across = abs(facing.y) > 0.6 ? place.xz : vec2(place.x + place.z, place.y);
	float broad = weather_patch(across * vec2(0.33, 0.21)) - 0.5;
	float run = weather_patch(across * vec2(2.7, 0.24) + 7.3) - 0.5;
	paint *= 1.0 + open * (broad * 0.22 + (roof ? run * 0.07 : run * 0.15));
	float wall = roof ? 0.0 : open * (1.0 - smoothstep(0.45, 0.8, abs(facing.y)));
	if (grain == 2) {
		// Coats of plaster of different age, dirty runs below the eaves and fine cracks.
		float coat = 0.04 + weather_patch(across * vec2(0.74, 1.05) + 31.7);
		float hand = weather_patch(across * vec2(3.1, 4.4) + 3.9) * 0.6 + weather_patch(across * vec2(8.3, 7.1)) * 0.4;
		paint *= mix(vec3(1.0), vec3(0.88, 0.85, 0.80), open * smoothstep(0.52, 0.66, coat + (hand - 0.5) * 0.35));
		paint *= 1.0 + open * (hand - 0.5) * 0.15;
		float drip = smoothstep(0.62, 0.95, weather_patch(across * vec2(5.1, 0.31) + 17.0) + (hand - 0.5) * 0.30);
		paint *= mix(vec3(1.0), vec3(0.74, 0.71, 0.66), wall * drip * 0.55);
		float net = min(abs(weather_patch(across * vec2(1.35, 1.1) + 5.0 + hand * 0.35) - 0.5), abs(weather_patch(across * vec2(1.05, 1.6) - 9.0 - hand * 0.3) - 0.46));
		float crack = (1.0 - smoothstep(0.002, 0.006 + 0.0006 * metres, net)) * smoothstep(0.42, 0.62, weather_patch(across * 0.63 + 40.0));
		paint *= 1.0 - open * crack * wall * 0.13 * (1.0 - smoothstep(9.0, 26.0, metres));
	}
	if (!roof && low > 0.0) {
		// The house takes on the ground it stands on: earth thrown up by the rain, then algae.
		float rag = weather_patch(across * vec2(2.6, 1.3) + 11.0) * 0.6 + weather_patch(across * vec2(9.7, 5.2)) * 0.4;
		float mud = smoothstep(0.42, 0.98, low + (rag - 0.5) * 0.62);
		float value = dot(paint, vec3(0.3, 0.59, 0.11));
		paint = mix(paint, vec3(0.165, 0.118, 0.073) * (0.55 + 1.15 * sqrt(value)), mud * (0.22 + 0.52 * wall));
		float green = smoothstep(0.50, 0.86, low * 0.72 + weather_patch(across * 1.15 + 23.0) * 0.62 - 0.10 * facing.z) * smoothstep(0.30, 0.62, rag);
		paint = mix(paint, vec3(0.085, 0.112, 0.036) * (0.55 + 1.2 * sqrt(value)), green * (0.12 + 0.50 * wall) * growth);
	}

	vec4 kind = grain == 1 ? TIMBER_FIELD : (grain == 2 ? LIME_FIELD : MINERAL_FIELD);
	vec2 tooth_uv = (grain == 1 ? UV.yx : UV) * 6.3;
	float tooth = close_grain(tooth_uv, kind, metres);
	// The same grain once more, twice as fine, for a face within arm's reach.
	float fine = close_grain(tooth_uv.yx * 2.63 + 0.37, kind, metres * 1.7);
	paint = worn_tint(paint, tooth + fine * 0.7, 0.60);

	float up = facing.y;
	// Green growth where water stands: shaded, level and low places.
	float damp = weather_patch(place.xz * 1.9 + place.y * 0.7) * 0.6 + weather_patch(across * 5.3) * 0.4;
	float moss = growth * smoothstep(0.58, 0.88, damp + (1.0 - surface.r) * 0.16) * open;
	moss *= roof ? smoothstep(0.2, 0.8, up) * (0.44 - 0.16 * facing.z) : smoothstep(0.75, 0.98, up) * 0.35;
	paint = mix(paint, vec3(0.115, 0.135, 0.045) * (0.6 + surface.r * 0.9), moss);
	paint = mix(paint, roof_weather(paint, surface.r, up, place.xz - founders_origin), open);
	float wet = founders_rain * open * smoothstep(-0.4, 0.5, up);

	ALBEDO = paint;
	NORMAL_MAP = bump;
	NORMAL_MAP_DEPTH = normal_depth;
	ROUGHNESS = clamp(surface.g + (tooth + fine * 0.6) * 0.25 - wet * 0.38, 0.08, 1.0);
	SPECULAR = gloss + wet * 0.25;
	AO = surface.b;
	AO_LIGHT_AFFECT = 0.32;
}
