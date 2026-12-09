#ifndef FOUNDERS_RIVER_PAINT
#define FOUNDERS_RIVER_PAINT
// Shared atlas-space pigment. Ripples retain their phase as the detail tile
// changes; distance attenuates the narrow white flecks before they shimmer.
vec3 reach_water(vec3 original, float edge, vec2 atlas, vec3 profile, vec2 flow_dir, vec2 fw) {
	float rapid=profile.x, silt=profile.y, ford=profile.z;
	vec3 ink=mix(original,vec3(.195,.295,.212),silt*.66);
	// Even a shallow ford is water: preserve movement over the gravel
	// instead of flattening a rectangular patch to a solid olive color.
	float braid=.5+.5*sin(dot(atlas,vec2(.31,-.42))+.84*sin(atlas.y*.23));
	float bar=ford*mix(.56,1.,braid);
	ink=mix(ink,vec3(.37,.438,.392),bar*.47);
	float bank=max(pow(edge,2.),ford*.75);
	ink=mix(ink,vec3(.423,.425,.308),bank*(.08+.22*bar));
	// Do not rotate absolute atlas coordinates by the interpolated tangent:
	// on a curved reach that would multiply small angle changes by kilometres.
	// Drift stable world-space noise downstream instead.
	vec2 axis=length(flow_dir)>.1 ? normalize(flow_dir) : vec2(.85,.52);
	float f=fract(TIME*.24);
	vec2 p=atlas-axis*f*3.1, q=atlas-axis*fract(f+.5)*3.1;
	float blend=abs(2.*f-1.);
	float adj=mix(sin(p.y*1.7+sin(p.x*.63)*.8),sin(q.y*1.7+sin(q.x*.63)*.8),blend);
	float slip=mix(sin(dot(p,vec2(1.04,-.73))+sin(p.y*.53)),sin(dot(q,vec2(1.04,-.73))+sin(q.y*.53)),blend);
	float fleck=smoothstep(.72,1.29,adj*.66+slip*.7);
	float aa=1.-smoothstep(.15,1.3,max(fw.x,fw.y));
	return mix(ink,vec3(.63,.74,.66),rapid*(.048+fleck*.42*aa)*(1.-silt*.8));
}
#endif
