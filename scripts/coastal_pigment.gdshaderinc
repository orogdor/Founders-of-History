#ifndef FOUNDERS_COASTAL_PIGMENT
#define FOUNDERS_COASTAL_PIGMENT
global uniform float founders_coast_phase;
uniform sampler2D coastal_ground : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D coastal_water_cells : hint_default_black, filter_linear, repeat_disable;

// Grid texels represent cell centres. Linear filtering measures nearby sea on both maps.
float coast_proximity(vec2 atlas) {
	vec2 cell = (atlas - vec2(-650.0, -550.0)) / 50.0;
	float water = textureLod(coastal_water_cells, cell / vec2(textureSize(coastal_water_cells, 0)), 0.0).r;
	return smoothstep(0.004, 0.19, water);
}

float coastal_band(vec2 p) {
	float s=founders_coast_phase;
	float field=p.x*0.009+p.y*0.005+2.15*sin(p.y*0.014+s)+1.25*sin(p.x*0.013-p.y*0.009+s*0.31)+s;
	return field+.94*sin(field*.61+s*1.29)+.25*sin(field*1.17+s*.83);
}

// Headlands, pocket beaches and broad flats share the same atlas coordinates in both views.
float coastal_width(vec2 p) {
	float s=founders_coast_phase;
	return 1.0+.39*sin(dot(p,vec2(.0063,.0091))+s)+.21*sin(dot(p,vec2(.018,-.011))-s*.73);
}

float coastal_bedrock(vec2 p) {
	float b=coastal_band(p);
	float near_ledge=min(abs(mod(b-4.0+4.5,9.0)-4.5),abs(mod(b-6.0+4.5,9.0)-4.5));
	return 1.0-smoothstep(.31,.69,near_ledge);
}

// Each swatch has a 256px core and a wrapped 16px apron on all sides.
// Limit the filter footprint to the apron; distant views fade to the swatch mean.
vec4 coast_swatch(int kind, vec2 uv, vec2 dx, vec2 dy) {
	vec2 tile = vec2(float(kind % 3), float(kind / 3));
	const float span = 256.0 / 864.0;
	vec2 start = tile / 3.0 + vec2(16.0 / 864.0);
	float footprint = max(length(dx), length(dy)) * 256.0;
	float limit = min(1.0, 12.0 / max(footprint, 0.001));
	vec4 paint = textureGrad(coastal_ground, start + fract(uv) * span, dx * span * limit, dy * span * limit);
	if (footprint > 8.0) {
		vec4 mean = textureLod(coastal_ground, (tile + 0.5) / 3.0, 6.0);
		paint = mix(paint, mean, smoothstep(8.0, 40.0, footprint));
	}
	return paint;
}

vec4 coastal_paint(vec2 atlas, vec2 uv, vec2 dx, vec2 dy, float tide, float mottle) {
	float band = coastal_band(atlas);
	int layer = int(mod(floor(band), 9.0));
	float join = smoothstep(.31, .69, fract(band));
	vec4 paint;
	if (join >= 1.0) {
		paint = coast_swatch((layer + 1) % 9, uv, dx, dy);
	} else {
		paint = coast_swatch(layer, uv, dx, dy);
		if (join > 0.0) paint = mix(paint, coast_swatch((layer + 1) % 9, uv, dx, dy), join);
	}
	// Wet sand, wrack and dry strands blend into the existing nine habitats.
	// Keep the lowest band irregular. An unbroken dark outline looks painted
	// on top of the map and hides the gently sloped approach to the sea.
	float wash=.50+.5*sin(dot(atlas,vec2(.056,-.092))+1.8*sin(atlas.y*.088));
	float tide_wash=clamp(tide+(wash-.5)*.13,0.,1.);
	float damp=1.-smoothstep(.07,.62,tide_wash);
	float wrack=smoothstep(.33,.80,mottle*.76+wash*.24)
	            *smoothstep(.19,.37,tide_wash)*(1.-smoothstep(.45,.64,tide_wash));
	paint.rgb *= mix(vec3(.73,.80,.81),vec3(1.07,1.04,.98),tide_wash)*(.91+.20*mottle);
	paint.rgb = mix(paint.rgb,paint.rgb*vec3(.67,.72,.69),wrack*.23);
	paint.a = mix(paint.a,.48,damp*.34);
	return paint;
}
#endif
