// A soft-edged wash between the lit plane and a cooler halftone. Ambient
// light, the sun's colour, point-light falloff and real shadows stay live.
vec3 plane_irradiance(float cosine) {
	float n=clamp(cosine,0.,1.);
	float half_light=.32*smoothstep(.03,.38,n);
	float broad_light=.42*smoothstep(.32,.68,n);
	float accent=.26*smoothstep(.65,.97,n);
	vec3 temperature=mix(vec3(.94,.89,.98),vec3(1.035,1.,.965),smoothstep(.20,.77,n));
	return temperature*mix(n,half_light+broad_light+accent,.72)/PI;
}
