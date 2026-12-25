shader_type spatial;
render_mode cull_disabled, depth_draw_never;
#include "res://scripts/scene_place.gdshaderinc"
#include "res://scripts/close_surface.gdshaderinc"

#include "res://scripts/weather_brush.gdshaderinc"
#include "res://scripts/ground_layers.gdshaderinc"

uniform sampler2D earth : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D gravel : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform vec4 soil : source_color;
uniform bool painted_yard = false;
uniform float earth_tone = 0.45;
uniform float turf_tone = 1.0;
uniform float bed_layer = 2.0;
uniform vec2 tile_offset = vec2(0.0);
global uniform float founders_rain;
global uniform float founders_snow;

varying vec2 world_ground;
void vertex() {
	// UV2 unfolds earth that leans against a wall, so that its grain does not run in streaks.
	world_ground = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz + founders_origin + UV2;
}

void fragment() {
	float grain;
	vec2 lean = vec2(0.0);
	float metres = length(VERTEX);
	vec2 gx = dFdx(world_ground), gy = dFdy(world_ground);
	float detail = close_grain(world_ground*1.07,EARTH_FIELD,length(VERTEX));
	float rock = smoothstep(.12,.39,detail);
	detail *= (1.-.73*founders_snow)*(1.-.25*founders_rain);
	if (painted_yard) {
		vec4 pigment = texture(earth, UV * 0.456 + tile_offset);
		ALBEDO = soil.rgb * pigment.rgb * (bed_layer < 0.5 ? vec3(0.34, 0.60, 0.25) : vec3(0.74, 0.68, 0.62));
		ALPHA = soil.a * pigment.a * COLOR.a;
		grain = pigment.r;
	} else {
		float coarse = texture(earth, UV * 0.8).r;
		// Substrate follows the ground. Fine grit runs through the worn
		// path and the yard without repeating along the clay brush strokes.
		vec2 stones = mat2(vec2(0.39, 0.21), vec2(-0.21, 0.39)) * world_ground;
		float grit = texture(gravel, stones).r;
		// Compatibility samples the swatch in sRGB. Avoid clipping the
		// packed earth to white at sunlit thresholds on that renderer.
		float shading = OUTPUT_IS_SRGB ? (0.37 + 0.37 * coarse + 0.55 * grit)
			: (0.50 + 0.42 * coarse + 1.07 * grit);
		ALBEDO = soil.rgb * shading * mix(0.91, 1.10, COLOR.r);
		ALPHA = COLOR.a;
		grain = mix(coarse, grit, 0.75);
	}
	float eye_level = 1.0 - smoothstep(18.0, 60.0, metres);
	if (eye_level > 0.01) {
		// Swept earth with pebbles and chaff, or the turf of a green yard.
		GroundSample bed = layer_loose(bed_layer, world_ground + 5.3, gx, gy, weather_patch(world_ground * 0.17 + 9.0));
		float value = dot(ALBEDO, vec3(0.26, 0.64, 0.10)) / dot(layer_mean(bed_layer), vec3(0.26, 0.64, 0.10));
		vec3 own = mix(ALBEDO * dot(bed.colour, vec3(0.26, 0.64, 0.10)) / dot(layer_mean(bed_layer), vec3(0.26, 0.64, 0.10)), bed.colour * clamp(value, 0.6, 1.5), 0.6);
		ALBEDO = mix(ALBEDO, own, eye_level * 0.88);
		grain = mix(grain, bed.height, eye_level * 0.7);
		lean = bed.lean * eye_level;
		AO = mix(1.0, bed.shade, eye_level);
	}
	// Break up the shoulder with clumps in ground coordinates. Preserve
	// fully clear samples at fences, the gate and the ends of worn paths.
	float clump = weather_patch(world_ground * 1.53);
	float broken = (clump - 0.5) * 1.64 + (grain - 0.36) * 0.46;
	// Trodden earth ends in tongues and islands of turf, never in an even haze.
	float ragged = smoothstep(0.30, 0.56, COLOR.a + (clump - 0.5) * 0.62 + (grain - 0.42) * 0.42);
	ALPHA = min(ALPHA * (1.0 + broken * (1.0 - COLOR.a)) + 0.45 * ragged, 1.0) * ragged * smoothstep(0.0, 0.10, COLOR.a);
	ALBEDO *= (0.945 + 0.11 * clump) * (1.0 - 0.28 * founders_rain);
	// Trampled earth is darker than plaster; full sun used to bleach it to white.
	ALBEDO = mix(ALBEDO, ALBEDO.ggg * vec3(1.20, 1.0, 0.76), 0.35) * (bed_layer > 0.5 ? earth_tone + 0.15 * weather_patch(world_ground * 0.37 + 4.0) : turf_tone);
	// Earth against a wall never dries.
	ALBEDO *= 1.0 - 0.52 * clamp((COLOR.b - COLOR.r) * 2.0, 0.0, 1.0);
	// Ways and thresholds are trodden dry.
	float trodden = clamp(COLOR.g - COLOR.r, 0.0, 0.5);
	ALBEDO *= mix(vec3(1.0), vec3(1.86, 1.66, 1.33), trodden * 2.0);
	ROUGHNESS = 1.0 - 0.39 * founders_rain;
	ALBEDO = worn_tint(ALBEDO,detail,1.62);
	ALBEDO = mix(ALBEDO,ALBEDO.ggg*vec3(1.18,1.10,1.03),rock*.55);
	NORMAL = close_normal(VERTEX,normalize(NORMAL),detail*.0064);
	NORMAL = ground_normal(mat3(VIEW_MATRIX),NORMAL,lean,.9);
	ROUGHNESS = clamp(ROUGHNESS-.084-.32*detail,.36,1.);
	AO *= 1.-.44*max(-detail,0.);
	SPECULAR = 0.14 + 0.16 * founders_rain;
	// Let the terrain below show through in winter. Retain patches of
	// trampled earth without drawing another surface over the plot.
	ALPHA *= 1.0 - smoothstep(0.0, 0.92, founders_snow) * (0.72 + 0.26 * grain);
}
