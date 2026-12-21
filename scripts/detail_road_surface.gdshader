shader_type spatial;
render_mode blend_mix, cull_disabled, diffuse_burley;
#include "res://scripts/close_surface.gdshaderinc"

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
	float clumps = weather_patch(world * 1.53) - 0.5;
	if (joined_paving || cut_below_paving) {
		mask_uv = (world - paving_rect.xy) / paving_rect.zw;
		float in_bounds = step(0.0, min(mask_uv.x, mask_uv.y)) * step(max(mask_uv.x, mask_uv.y), 1.0);
		float city_coverage = texture(paving_mask, mask_uv).a * in_bounds;
		// Worn paving dissolves into soil at its outer edge only. The same
		// world-space breakup cuts the underlying trail at the junction.
		city_coverage += 1.64 * clumps * city_coverage * (1.0 - city_coverage);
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
	float edge = across + (sweep * 0.070 + chips * 0.035 + clumps * 0.15) * shoulder_roughness;
	float bank = smoothstep(0.58, 0.72, edge) * UV2.y;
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
		road = mix(road, mix(rim, shoulder_color.rgb, 0.54) * rim_shading * 0.70, bank);
		height = mix(height, rim_height * shoulder_relief, bank) + crest * 0.041;
	}
	ALBEDO = road * (1.0 + sweep * 0.045);
	ALPHA = paving_alpha;
	if (!joined_paving) {
		float start = dirt_track ? 0.18 : 0.64;
		// Red is one at every through connection and falls only at an
		// exposed end. Round the corners and disperse the last gravel.
		float tip = 1.0 - smoothstep(0.0, 0.56 + clumps * 0.2, COLOR.r);
		float chipped = edge + (0.5 - body_height) * 0.085 + tip * across * .36;
		ALPHA *= 1.0 - tip;
		ALPHA *= (1.0 - smoothstep(start, 1.0, chipped)) * (1.0 - smoothstep(0.90, 1.0, across));
	}
	// World UVs make scuffs continuous through trimmed strips; vertex alpha
	// suppresses arm-specific stripes at a joined three- or four-way crossing.
	float lane = smoothstep(.10,.87,COLOR.a);
	float rubbed = (1.0 - smoothstep(.24,.74,across+sweep*.035)) * traffic_wear.x * lane;
	float rut = (1.0-smoothstep(.058,.185,abs(across-.49+sweep*.025))) * traffic_wear.y * lane;
	ALBEDO *= 1.0 + rubbed*.14 - rut*(.17+.035*chips);
	height -= rubbed*.009 + rut*.014;
	if (dirt_track) {
		float sprigs = smoothstep(-.30,.62,sweep+chips*.20+clumps*.86);
		// Verge covers the edges of a footpath, leaving its centre trodden.
		// A cart track may grow a raised grassy strip between the two wheels.
		float verge = smoothstep(.32,.94,edge) * (.46+.45*(1.-traffic_wear.x));
		float ridge = (1.0-smoothstep(.06,.29,across)) * traffic_wear.y*.87;
		// Adjacent trampled lanes can overlap at a gate. Continue the
		// same sparse grass and grit across their hub, only fading the
		// directional wheel furrows there.
		float tufts = smoothstep(.12, .48, clumps + .26 * (body_height - .5) + .11 * chips);
		float soil = .17 + .32 * (1.0 - traffic_wear.x) + .25 * across;
		ALPHA *= 1.0 - min(.94, sprigs*(verge + ridge*lane) + tufts*soil);
		ALPHA *= (.78 + .20 * traffic_wear.x) * COLOR.g;
	}
	// Vihmas muutub tee tumedaks ja libedaks, rööbastesse ja tallatud keskele kogunevad lombid.
	float wet = founders_rain;
	float puddle = 0.0;
	if (wet > 0.01) {
		float dips = weather_patch(world * vec2(.48,.63) + vec2(.37,2.1));
		float silt = weather_patch(world * 2.45 + 7.4);
		float basin = 0.66 * dips + 0.19 * silt + 0.15 * (1. - body_height);
		basin += 0.21 * rut + 0.08 * rubbed + 0.055 * chips;
		puddle = smoothstep(0.575, 0.67, basin) * (1.0 - bank) * smoothstep(0.18, 0.96, wet);
		float grazing = 1. - clamp(dot(normal, VIEW),0.,1.);
		float reflected_cloud = 0.5 + 0.24 * sweep + 0.16 * chips + 0.2 * (silt - 0.5);
		ALBEDO *= 1.0 - 0.32 * wet;
		ALBEDO += vec3(.035,.056,.076) * wet * (body_height * 0.7 + grazing);
		ALBEDO = rain_pool(ALBEDO, puddle, grazing, reflected_cloud, rain_rings(world, founders_wind.w));
		height *= 1. - 0.86 * puddle;
	}
	if (founders_snow > 0.001) {
		float packed = clamp(rubbed + rut, 0.0, 1.0);
		float fleck = weather_patch(world * 1.08);
		float drift = founders_snow + bank * 0.34 + chips * 0.055 + sweep * 0.12;
		drift += (fleck - 0.5) * 0.31 + (0.5 - body_height) * 0.28;
		float cover = smoothstep(0.12, 0.95, drift) * smoothstep(0.0, 0.21, founders_snow);
		vec3 powder = mix(vec3(0.48,0.56,0.66),vec3(0.87,0.92,0.99),clamp(fleck * 0.4 + bank + cover * 0.36,0.,1.));
		ALBEDO = mix(ALBEDO, powder, cover * (0.74 + 0.15 * bank - 0.51 * packed));
		height *= 1. - 0.65 * cover;
	}
	float height_strength = 1.0 - smoothstep(35.0, 92.0, distance_to_camera);
	NORMAL = painted_relief(VERTEX, normal, height, 0.64 * height_strength);
	ROUGHNESS = mix(mix(0.96, 0.55, wet * 0.7), 0.07, puddle);
	SPECULAR = mix(mix(0.13, 0.3, wet * 0.5), 0.48, puddle);
	float loose = dirt_track ? 1. : clamp(bank+.12,.0,1.);
	float grain = close_grain(world*1.07,mix(MINERAL_FIELD,EARTH_FIELD,loose),distance_to_camera);
	grain *= (1.-puddle)*(1.-.94*founders_snow);
	ALBEDO = worn_tint(ALBEDO,grain,1.43);
	NORMAL = close_normal(VERTEX,NORMAL,grain*mix(.0034,.0064,loose));
	ROUGHNESS = clamp(ROUGHNESS-grain*.35,.07,1.);
	AO = 1.-.48*max(-grain,0.);
}
