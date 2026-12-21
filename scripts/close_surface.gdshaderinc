#ifndef FOUNDERS_CLOSE_SURFACE
#define FOUNDERS_CLOSE_SURFACE
// Linear heights in R (mineral), G (along-grain), B (loose aggregate)
// and A (lime). Filter all channels together, independent of sRGB.
uniform sampler2D surface_fields : hint_default_black, filter_linear_mipmap_anisotropic, repeat_enable;
const vec4 MINERAL_FIELD = vec4(1.,0.,0.,0.);
const vec4 TIMBER_FIELD = vec4(0.,1.,0.,0.);
const vec4 EARTH_FIELD = vec4(0.,0.,1.,0.);
const vec4 LIME_FIELD = vec4(0.,0.,0.,1.);

// UV derivatives must be evaluated before the distance branch. At grazing
// angles, fade the signal before a minor movement can change a whole row.
float close_grain(vec2 uv, vec4 weights, float metres) {
	vec2 dx = dFdx(uv);
	vec2 dy = dFdy(uv);
	float visible = (1. - smoothstep(3.2, 12., metres)) *
		(1. - smoothstep(.009, .039, max(length(dx),length(dy))));
	if (textureSize(surface_fields,0).x < 8 || visible <= .0) { return .0; }
	vec4 samples = textureGrad(surface_fields,uv,dx,dy);
	return dot(samples - vec4(.502),weights) * visible;
}

// Keep fine wear independent of parallax and relief on the main surface.
// The supplied displacement is in metres. Clamp at UV breaks and tiny bevels.
vec3 close_normal(vec3 pos, vec3 n, float displacement) {
	if (dot(pos,pos)>169.) { return n; }
	vec3 dx = dFdx(pos);
	vec3 dy = dFdy(pos);
	vec3 a = cross(dy,n);
	vec3 b = cross(n,dx);
	float area = dot(dx,a);
	vec3 grain_gradient = (a*dFdx(displacement)+b*dFdy(displacement)) *
		(sign(area) / max(abs(area),1.e-12));
	return normalize(n - grain_gradient*inversesqrt(1.+5.*dot(grain_gradient,grain_gradient)));
}

vec3 worn_tint(vec3 color, float height, float contrast) {
	// Same perceived wear in Compatibility and linear renderers.
	float scale = OUTPUT_IS_SRGB ? .51 : 1.;
	float trough = max(-height,0.);
	vec3 stain = vec3(.90,1.,1.13) * trough;
	return color * max(vec3(.24), vec3(1.) + (max(height,0.) - stain)*scale*contrast);
}
#endif
