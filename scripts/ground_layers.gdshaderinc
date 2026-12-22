#ifndef FOUNDERS_GROUND_LAYERS
#define FOUNDERS_GROUND_LAYERS
// Turf, litter, earth, gravel, basalt and setts modelled piece by piece, see
// tools/heritage/bake_ground.py. Colour with height in alpha; normal, roughness
// and shade in the second array. Layer order follows LAYERS in that script.
uniform sampler2DArray ground_colour : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2DArray ground_shape : filter_linear_mipmap_anisotropic, repeat_enable;
const float MEADOW = 0., LITTER = 1., EARTH = 2., GRAVEL = 3., BASALT = 4., SETTS = 5.;

struct GroundSample {
	vec3 colour;
	float height;
	vec2 lean;
	float rough;
	float shade;
};

// Metres of one repeat and the mean colour of a layer.
float layer_metres(float layer) {
	return layer == GRAVEL ? 2.2 : (layer == BASALT ? 4.0 : 2.6);
}
vec3 layer_mean(float layer) {
	if (layer == MEADOW) { return vec3(.092,.103,.030); }
	if (layer == LITTER) { return vec3(.098,.063,.024); }
	if (layer == EARTH) { return vec3(.208,.131,.063); }
	return vec3(.219,.174,.119);
}

GroundSample layer_at(float layer, vec2 uv, vec2 dx, vec2 dy) {
	vec4 c = textureGrad(ground_colour, vec3(uv, layer), dx, dy);
	vec4 s = textureGrad(ground_shape, vec3(uv, layer), dx, dy);
	return GroundSample(c.rgb, c.a, s.rg * 2. - 1., s.b, s.a);
}

// The same bed shifted from place to place, so that no leaf returns in rows.
GroundSample layer_loose(float layer, vec2 metres, vec2 mx, vec2 my, float field) {
	float size = layer_metres(layer);
	vec2 uv = metres / size, dx = mx / size, dy = my / size;
	float k = field * 9.;
	float i = floor(k), f = fract(k);
	GroundSample a = layer_at(layer, uv + sin(vec2(3.,7.) * i) * 4.3, dx, dy);
	float w = smoothstep(.25,.75,f);
	if (w <= .002) { return a; }
	GroundSample b = layer_at(layer, uv + sin(vec2(3.,7.) * (i + 1.)) * 4.3, dx, dy);
	w = clamp(w + (b.height - a.height) * 1.6 * w * (1. - w) * 2., 0., 1.);
	return GroundSample(mix(a.colour,b.colour,w), mix(a.height,b.height,w), mix(a.lean,b.lean,w), mix(a.rough,b.rough,w), mix(a.shade,b.shade,w));
}

// Lean of a map lying on the ground: u runs east, the picture's up is north.
vec3 ground_normal(mat3 view, vec3 normal, vec2 lean, float strength) {
	vec3 east = view[0], north = -view[2];
	return normalize(normal + (east * lean.x + north * lean.y) * strength);
}
#endif
