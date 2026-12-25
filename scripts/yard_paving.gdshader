shader_type spatial;
render_mode cull_disabled, depth_draw_never;
// Paving of a court or an apron along a house. COLOR.a falls from the paving to the property
// line; turf and earth creep into the joints there, so that it never ends on a ruled line.
#include "res://scripts/scene_place.gdshaderinc"
#include "res://scripts/weather_brush.gdshaderinc"

uniform sampler2D albedo_map : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D normal_map : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D height_map : hint_default_white, repeat_enable, filter_linear_mipmap_anisotropic;
uniform vec4 tint : source_color = vec4(1.0);
uniform vec2 repeats = vec2(1.0);
uniform vec2 offset = vec2(0.0);
// Finishes without a layout of their own are mapped by their place in the model.
uniform bool by_place = false;
uniform float rough = 0.9;
uniform float relief = 0.8;
global uniform float founders_rain;
global uniform float founders_snow;

varying vec2 ground;
varying vec2 flat_uv;

void vertex() {
	ground = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz + founders_origin;
	flat_uv = (by_place ? VERTEX.xz : UV) * repeats + offset;
	TANGENT = vec3(1.0, 0.0, 0.0);
	BINORMAL = vec3(0.0, 0.0, 1.0);
}

void fragment() {
	vec4 stone = texture(albedo_map, flat_uv);
	float height = texture(height_map, flat_uv).r;
	float wide = weather_patch(ground * 0.83 + 3.7);
	float clump = weather_patch(ground * 2.9);
	float fine = weather_patch(ground * 11.0);
	// Joints and low corners go first; whole stones stay on as islands.
	float hold = COLOR.a + (wide - 0.5) * 0.62 + (clump - 0.5) * 0.34 + (fine - 0.5) * 0.12 + (height - 0.55) * 0.55;
	float kept = smoothstep(0.36, 0.50, hold) * smoothstep(0.0, 0.05, COLOR.a);
	vec3 pigment = stone.rgb * tint.rgb * mix(vec3(1.0), COLOR.rgb, 0.6);
	// The finishes are those of clean walls. Under feet and weather none stays that bright.
	float mean = dot(textureLod(albedo_map, vec2(0.5), 9.0).rgb * tint.rgb, vec3(0.26, 0.64, 0.10));
	pigment *= clamp((OUTPUT_IS_SRGB ? 0.50 : 0.215) / max(mean, 0.01), 0.35, 1.0);
	pigment = mix(pigment, dot(pigment, vec3(0.26, 0.64, 0.10)) * vec3(1.06, 1.0, 0.90), 0.55);
	// Earth trodden over the rim, and washed into the joints.
	float soiled = (1.0 - smoothstep(0.44, 0.95, hold)) * (0.55 + 0.45 * clump);
	pigment = mix(pigment, dot(pigment, vec3(0.3, 0.6, 0.1)) * vec3(0.92, 0.72, 0.50), soiled * 0.62);
	pigment *= mix(1.0, 0.72, soiled) * (0.93 + 0.12 * wide) * (1.0 - 0.26 * founders_rain);
	ALBEDO = pigment;
	NORMAL_MAP = texture(normal_map, flat_uv).rgb;
	NORMAL_MAP_DEPTH = relief;
	ROUGHNESS = clamp(rough - 0.42 * founders_rain * (1.0 - 0.6 * soiled), 0.3, 1.0);
	SPECULAR = 0.2 + 0.18 * founders_rain;
	ALPHA = kept * (1.0 - smoothstep(0.0, 0.92, founders_snow) * (0.80 + 0.18 * (1.0 - height)));
}
