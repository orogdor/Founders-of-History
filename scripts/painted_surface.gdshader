shader_type spatial;
render_mode cull_disabled, diffuse_burley;
#include "res://scripts/close_surface.gdshaderinc"

#include "res://scripts/painted_relief.gdshaderinc"

#include "res://scripts/roof_weather.gdshaderinc"

uniform sampler2D albedo_map : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D height_map : filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec4 tint : source_color = vec4(1.0);
uniform bool use_vertex_tint = false;
uniform bool triplanar = false;
uniform vec3 texture_scale = vec3(1.0);
uniform vec3 texture_offset = vec3(0.0);
uniform float material_roughness = 0.9;
uniform float material_metallic = 0.0;
uniform float depth_m = 0.0;
uniform bool roof_pigment = false;
uniform int detail_grain = 0;
uniform bool weathered_plaster = false;
// How far bare boards and posts have gone grey.
uniform float bleached_wood = 0.0;

varying vec3 object_position;
varying vec3 object_normal;

void vertex() {
	object_position = VERTEX;
	object_normal = NORMAL;
}

float height_at(vec2 uv, vec2 gradient_x, vec2 gradient_y) {
	return textureGrad(height_map, uv, gradient_x, gradient_y).r;
}

vec2 trace_height(vec2 uv, vec2 delta, vec2 gradient_x, vec2 gradient_y) {
	float previous_gap = 1.0 - height_at(uv, gradient_x, gradient_y);
	const float steps = 8.0;
	for (int step = 1; step <= 8; step++) {
		float layer = float(step) / steps;
		float gap = 1.0 - height_at(uv - delta * layer, gradient_x, gradient_y) - layer;
		if (gap <= 0.0) {
			float fraction = previous_gap / max(previous_gap - gap, 0.00001);
			return uv - delta * (layer - (1.0 - fraction) / steps);
		}
		previous_gap = gap;
	}
	return uv - delta;
}

vec4 sample_paint(vec2 uv, vec2 slope, float depth, float softness, bool read_height) {
	vec2 gradient_x = dFdx(uv) * softness;
	vec2 gradient_y = dFdy(uv) * softness;
	if (!read_height) {
		return vec4(textureGrad(albedo_map, uv, gradient_x, gradient_y).rgb, 0.5);
	}
	vec2 travel = (gradient_x * slope.x + gradient_y * slope.y) * depth;
	travel *= min(1.0, 0.075 / max(length(travel), 0.00001));
	vec2 hit = length(travel) > 0.008 ? trace_height(uv, travel, gradient_x, gradient_y) : uv;
	return vec4(textureGrad(albedo_map, hit, gradient_x, gradient_y).rgb, height_at(hit, gradient_x, gradient_y));
}

void fragment() {
	vec3 normal = normalize(NORMAL);
	float distance_to_camera = length(VERTEX);
	// Relief normals and occlusion still matter at a middle-distance camera,
 // without tracing parallax rays past the original close-up range.
 float depth = depth_m * (1.0 - smoothstep(15.0, 34.0, distance_to_camera));
 float grain_fade = 1.0 - smoothstep(23.0, 56.0, distance_to_camera);
 bool read_height = depth_m > 0.0 && grain_fade > 0.0;
	float roof_distance = roof_pigment ? smoothstep(22.0, 105.0, distance_to_camera) : 0.0;
	float softness = 1.0 + roof_distance * 2.0;
	vec3 view_x = dFdx(VERTEX);
	vec3 view_y = dFdy(VERTEX);
	vec3 basis_x = cross(view_y, normal);
	vec3 basis_y = cross(normal, view_x);
	float area = dot(view_x, basis_x);
	vec2 slope = vec2(0.0);
	if (abs(area) > 0.0000001) {
		float view_angle = max(abs(dot(VIEW, normal)), 0.27);
		slope = vec2(dot(basis_x, VIEW), dot(basis_y, VIEW)) / (area * view_angle);
	}
	vec4 painted;
	if (triplanar) {
		vec3 coords = object_position * texture_scale + texture_offset;
		vec3 weights = pow(abs(normalize(object_normal)), vec3(4.0));
		weights /= max(weights.x + weights.y + weights.z, 0.00001);
		painted = sample_paint(vec2(coords.z, -coords.y), slope, depth, softness, read_height) * weights.x;
		painted += sample_paint(vec2(coords.x, coords.z), slope, depth, softness, read_height) * weights.y;
		painted += sample_paint(vec2(coords.x, -coords.y), slope, depth, softness, read_height) * weights.z;
	} else {
		vec2 coords = UV * texture_scale.xy + texture_offset.xy;
		painted = sample_paint(coords, slope, depth, softness, read_height);
	}
	ALBEDO = painted.rgb * tint.rgb;
	if (use_vertex_tint) {
		ALBEDO *= mix(COLOR.rgb, vec3(0.90, 0.83, 0.77), roof_distance * 0.62);
	}
	if (bleached_wood > 0.0) {
		ALBEDO = mix(ALBEDO, vec3(dot(ALBEDO, vec3(0.30, 0.58, 0.12))) * vec3(1.10, 1.02, 0.88), bleached_wood);
	}
	vec2 detail_coord = UV*texture_scale.xy;
	if (triplanar) {
		vec3 axis = abs(object_normal);
		detail_coord = axis.y>max(axis.x,axis.z) ? object_position.xz :
			vec2(axis.x>axis.z ? object_position.z : object_position.x,object_position.y);
	} else if (roof_pigment) {
		detail_coord *= vec2(1.93,1.75);
	}
	vec4 fields = detail_grain==1 ? TIMBER_FIELD : (detail_grain==2 ? LIME_FIELD : MINERAL_FIELD);
	float tooth = close_grain(detail_grain==1 ? detail_coord.yx : detail_coord,fields,distance_to_camera);
	ALBEDO = worn_tint(ALBEDO,tooth,1.14);
	if (roof_pigment) {
		float kiln_tone = sin(object_position.x * 0.87 + object_position.z * 0.65);
		ALBEDO *= 1.0 + kiln_tone * 0.045;
		float upward = (INV_VIEW_MATRIX * vec4(normal, 0.0)).y;
		ALBEDO = roof_weather(ALBEDO, painted.a, upward, (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xz);
	}
	if (weathered_plaster) {
		float towards_foot = 1.0 - smoothstep(0.08, 0.82, object_position.y);
		float splash = 0.66 + 0.34 * sin(object_position.x * 4.1 + object_position.z * 3.4);
		float wall = 1.0 - smoothstep(0.1, 0.65, abs(normalize(object_normal).y));
		ALBEDO *= mix(vec3(1.0), vec3(0.75, 0.70, 0.59), towards_foot * wall * splash * 0.65);
	}
	float ridge = smoothstep(0.18, 0.76, painted.a);
	NORMAL = painted_relief(VERTEX, normal, painted.a, depth_m * 0.78 * grain_fade);
	AO = 1.0 - (1.0 - ridge) * 0.16 * grain_fade;
	METALLIC = material_metallic;
	ROUGHNESS = clamp(material_roughness + (0.50 - ridge) * 0.11 * grain_fade, 0.69, 0.99);
	if (roof_pigment) {
		ROUGHNESS = mix(ROUGHNESS, 0.43, founders_rain * smoothstep(0.18, 0.72, (INV_VIEW_MATRIX * vec4(normal, 0.0)).y));
	}
	SPECULAR = mix(0.24, 0.14, smoothstep(0.77, 0.93, material_roughness));
	tooth *= roof_pigment ? 1.-.91*founders_snow : 1.;
	NORMAL = close_normal(VERTEX,NORMAL,tooth*.00235);
	AO *= 1.-.31*max(-tooth,0.);
	ROUGHNESS = clamp(ROUGHNESS-.32*tooth,.27,.99);
}
