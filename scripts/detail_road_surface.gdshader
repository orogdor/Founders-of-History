shader_type spatial;
render_mode blend_mix, cull_disabled, diffuse_burley;

#include "res://scripts/painted_relief.gdshaderinc"
#include "res://scripts/rain_rings.gdshaderinc"
global uniform vec4 founders_wind;
global uniform float founders_snow;

uniform sampler2D albedo_map : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D height_map : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D shoulder_map : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D shoulder_height_map : filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec4 surface_color : source_color;
uniform vec4 shoulder_color : source_color;
uniform float surface_frequency;
uniform float shoulder_frequency;
uniform bool dirt_track = false;
// The two channels are separately driven by road rank and historical age.
uniform vec2 traffic_wear = vec2(0.0);
uniform float relief_metres;
uniform float surface_reflectance;
uniform float shoulder_relief;
uniform float shoulder_roughness;
uniform bool joined_paving = false;
uniform bool cut_below_paving = false;
uniform sampler2D paving_mask : filter_linear, repeat_disable;
uniform vec4 paving_rect;

// Trace the height texture in view direction. Limit travel to preserve
// legibility of the paving and to avoid unstable grazing-angle samples.
vec2 relief_uv(sampler2D map, vec2 uv, vec2 dx, vec2 dy, vec2 travel) {
	float previous = 1.0 - textureGrad(map, uv, dx, dy).r;
	for (int i = 1; i <= 8; i++) {
		float layer = float(i) * 0.125;
		float next = 1.0 - textureGrad(map, uv - travel * layer, dx, dy).r - layer;
		if (next <= 0.0) {
			float weight = previous / max(previous - next, 0.00001);
			return uv - travel * (layer - 0.125 * (1.0 - weight));
		}
		previous = next;
	}
	return uv - travel;
}

vec2 material_uv(sampler2D map, vec2 uv, vec2 dx, vec2 dy, vec2 slope, float depth) {
	vec2 travel = (dx * slope.x + dy * slope.y) * depth;
	float shift = length(travel);
	if (shift < 0.002) {
		return uv;
	}
	travel *= min(1.0, 0.062 / shift);
	return relief_uv(map, uv, dx, dy, travel);
}

void fragment() {
	vec2 world = UV;
	vec2 mask_uv = vec2(0.0);
	float paving_alpha = 1.0;
	if (joined_paving || cut_below_paving) {
		mask_uv = (world - paving_rect.xy) / paving_rect.zw;
		float in_bounds = step(0.0, min(mask_uv.x, mask_uv.y)) * step(max(mask_uv.x, mask_uv.y), 1.0);
		float city_coverage = texture(paving_mask, mask_uv).a * in_bounds;
		paving_alpha = joined_paving ? city_coverage : 1.0 - city_coverage;
		if (paving_alpha < 0.015) {
			discard;
		}
	}
	vec3 normal = normalize(NORMAL);
	float distance_to_camera = length(VERTEX);
	float near_view = 1.0 - smoothstep(13.0, 38.0, distance_to_camera);
	vec3 view_dx = dFdx(VERTEX);
	vec3 view_dy = dFdy(VERTEX);
	vec3 across_x = cross(view_dy, normal);
	vec3 across_y = cross(normal, view_dx);
	float area = dot(view_dx, across_x);
	vec2 slope = vec2(0.0);
	if (abs(area) > 0.0000001) {
		float view_angle = max(abs(dot(VIEW, normal)), 0.28);
		slope = vec2(dot(across_x, VIEW), dot(across_y, VIEW)) / (area * view_angle);
	}

	// The edge occupies a separate band on both sides. The junction discs
	// fill crossings without drawing a circular border across the road.
	float across = abs(UV2.x);
	float sweep = sin(dot(world, vec2(0.67, 0.93))) * sin(dot(world, vec2(-0.31, 0.61)));
	float chips = sin(dot(world, vec2(3.12, -2.38))) * sin(dot(world, vec2(1.36, 4.23)));
	// Broken verge follows the terrain at two scales without a hard outline.
	float drift = sin(dot(world, vec2(0.19, 0.29)) + sweep * 1.5) * 0.042;
	float edge = across + (drift + sweep * 0.073 + chips * 0.044) * shoulder_roughness;
	float bank = smoothstep(0.56, 0.82, edge) * UV2.y;
	float crest = bank * (1.0 - smoothstep(0.82, 1.0, edge));
	if (joined_paving) {
		// Read the actual edge of the complete paved footprint. Overlapping
		// streets share an interior, so their shoulders cannot cross it.
		vec2 step_uv = vec2(0.32 + sweep * 0.035) / paving_rect.zw;
		float interior = min(
			min(texture(paving_mask, mask_uv + vec2(step_uv.x, 0.0)).a, texture(paving_mask, mask_uv - vec2(step_uv.x, 0.0)).a),
			min(texture(paving_mask, mask_uv + vec2(0.0, step_uv.y)).a, texture(paving_mask, mask_uv - vec2(0.0, step_uv.y)).a));
		bank = 0.78 * (1.0 - smoothstep(0.1, 0.98, interior));
		crest = bank * paving_alpha * 0.5;
	}

	vec2 main_uv = world * surface_frequency;
	vec2 main_dx = dFdx(main_uv);
	vec2 main_dy = dFdy(main_uv);
	vec2 edge_uv = world * shoulder_frequency + vec2(0.43, 0.71);
	vec2 edge_dx = dFdx(edge_uv);
	vec2 edge_dy = dFdy(edge_uv);
	vec2 body_hit = material_uv(height_map, main_uv, main_dx, main_dy, slope, relief_metres * near_view * (1.0 - bank));
	vec3 body = textureGrad(albedo_map, body_hit, main_dx, main_dy).rgb;
	float body_height = textureGrad(height_map, main_uv, main_dx, main_dy).r;
	float body_shading = mix(0.79, 1.06, smoothstep(0.16, 0.84, body_height));
	vec3 road = mix(body, surface_color.rgb, 0.43) * body_shading * surface_reflectance;
	float height = body_height * relief_metres;
	if (bank > 0.001) {
		vec2 edge_hit = material_uv(shoulder_height_map, edge_uv, edge_dx, edge_dy, slope, shoulder_relief * near_view);
		vec3 rim = textureGrad(shoulder_map, edge_hit, edge_dx, edge_dy).rgb;
		float rim_height = textureGrad(shoulder_height_map, edge_uv, edge_dx, edge_dy).r;
		float rim_shading = mix(0.77, 1.09, smoothstep(0.13, 0.87, rim_height));
		road = mix(road, mix(rim, shoulder_color.rgb, 0.54) * rim_shading * (0.78 + chips * 0.045), bank);
		height = mix(height, rim_height * shoulder_relief, bank) + crest * 0.041;
	}
	ALBEDO = road * (1.0 + sweep * 0.045);
	ALPHA = paving_alpha;
	if (!joined_paving) {
		ALPHA *= (1.0 - smoothstep(0.81, 1.04, edge)) * (1.0 - smoothstep(0.95, 1.0, across));
	}
	// World UVs make scuffs continuous through trimmed strips; vertex alpha
	// suppresses arm-specific stripes at a joined three- or four-way crossing.
	float lane = smoothstep(.10,.87,COLOR.a) * (joined_paving ? 0.0 : 1.0);
	float rubbed = (1.0 - smoothstep(.24,.74,across+sweep*.035)) * traffic_wear.x * lane;
	float rut = (1.0-smoothstep(.058,.185,abs(across-.49+sweep*.025))) * traffic_wear.y * lane;
	ALBEDO *= 1.0 + rubbed*.14 - rut*(.17+.035*chips);
	// A little exposed mineral in the tread gives dark road paint some diffuse
	// return under the existing moon and sky. This is a material property, not
	// emission or a night-only outline; borders and weather still blend away.
	float tread = 1.0 - bank * 0.82;
	float road_value = dot(ALBEDO, vec3(0.2126, 0.7152, 0.0722));
	float mineral = clamp(0.34 - road_value, 0.0, 0.108) * tread;
	mineral *= (0.86 + 0.11 * sweep + 0.045 * chips) * (1.0 - rut * 0.28);
	ALBEDO += mineral * vec3(1.0, 0.96, 0.90);
	height -= rubbed*.009 + rut*.014;
	if (dirt_track) {
		float sprigs = smoothstep(-.30,.62,sweep+chips*.20);
		// Verge covers the edges of a footpath, leaving its centre trodden.
		// A cart track may grow a raised grassy strip between the two wheels.
		float verge = smoothstep(.59,.96,edge) * (.41+.45*(1.-traffic_wear.x));
		float ridge = (1.0-smoothstep(.06,.29,across)) * traffic_wear.y*.87;
		ALPHA *= 1.0-sprigs*(verge+ridge)*lane;
	}
	// Vihmas muutub tee tumedaks ja libedaks, rööbastesse ja tallatud keskele kogunevad lombid.
	float wet = founders_rain;
	float puddle = 0.0;
	if (wet > 0.01) {
		float dips = sin(dot(world, vec2(0.41, 0.23))) * sin(dot(world, vec2(-0.19, 0.37))) * 0.5 + 0.5;
		puddle = smoothstep(0.55, 0.68, dips * 0.55 + rut * 0.45 + rubbed * 0.25 + (1.0 - body_height) * 0.2)
			* (1.0 - bank) * smoothstep(0.3, 0.85, wet);
		ALBEDO *= 1.0 - 0.30 * wet;
		ALBEDO = mix(ALBEDO, ALBEDO * 0.5 + vec3(0.02, 0.025, 0.03), puddle * 0.85);
		ALBEDO += vec3(0.10, 0.11, 0.12) * rain_rings(world, founders_wind.w) * puddle;
		height = mix(height, 0.0, puddle);
	}
	if (founders_snow > 0.001) {
		float packed = clamp(rubbed + rut, 0.0, 1.0);
		float drift = founders_snow + bank * 0.3 + chips * 0.09 + sweep * 0.16;
		float cover = smoothstep(0.08, 0.97, drift) * smoothstep(0.0, 0.25, founders_snow);
		ALBEDO = mix(ALBEDO, vec3(0.62, 0.71, 0.81), cover * (0.79 - 0.51 * packed));
	}
	float height_strength = 1.0 - smoothstep(35.0, 92.0, distance_to_camera);
	NORMAL = painted_relief(VERTEX, normal, height, 0.64 * height_strength);
	ROUGHNESS = mix(mix(0.96, 0.55, wet * 0.7), 0.07, puddle);
	SPECULAR = mix(mix(0.13, 0.3, wet * 0.5), 0.48, puddle);
}
