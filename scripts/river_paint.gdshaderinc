#ifndef FOUNDERS_RIVER_PAINT
#define FOUNDERS_RIVER_PAINT
#include "res://scripts/founders_wind.gdshaderinc"

float fluvial_hash(vec2 p) {
	vec3 v=fract(vec3(p.xyx)*vec3(.1031,.1030,.0973));
	v+=dot(v,v.yzx+33.33);
	return fract((v.x+v.y)*v.z);
}
float fluvial_grain(vec2 p) {
	vec2 i=floor(p),f=fract(p);f=f*f*(3.-2.*f);
	return mix(mix(fluvial_hash(i),fluvial_hash(i+vec2(1.,0.)),f.x),
	           mix(fluvial_hash(i+vec2(0.,1.)),fluvial_hash(i+vec2(1.,1.)),f.x),f.y);
}

// Stable absolute coordinates across a curved reach; only the drift vector
// follows the local tangent. Rotating atlas coordinates directly would swing
// the pigment kilometers sideways when the tangent turns a few degrees.
vec3 reach_water(vec3 paint,float edge,vec2 atlas,vec3 profile,vec2 flow_dir,vec2 fw,out float foam) {
	float rapid=profile.x,silt=profile.y,ford=profile.z;
	float bank=smoothstep(.25,1.,edge);
	float variation=fluvial_grain(atlas*.16+vec2(9.,11.));
	vec3 depth=mix(vec3(.087,.257,.269),vec3(.140,.282,.224),variation);
	depth=mix(depth,vec3(.192,.253,.168),silt*.66);
	vec3 shelf=mix(vec3(.305,.448,.343),vec3(.414,.381,.251),silt);
	vec3 ink=mix(depth,shelf,bank*.69);
	float pebbles=fluvial_grain(atlas*1.72+vec2(7.9,42.));
	float braid=.5+.5*sin(dot(atlas,vec2(.31,-.42))+.84*sin(atlas.y*.23));
	float bar=ford*mix(.56,1.,braid);
	ink=mix(ink,vec3(.333,.426,.364)*(.89+.22*pebbles),bar*.57);
	ink=mix(ink,paint,.105+bank*.055);

	vec2 axis=length(flow_dir)>.1 ? normalize(flow_dir) : vec2(.85,.52);
	float f=fract(founders_wind.w*.24);
	float drift=mix(2.4,5.2,rapid);
	vec2 p=atlas-axis*f*drift,q=atlas-axis*fract(f+.5)*drift;
	float blend=abs(2.*f-1.);
	float plane=mix(sin(p.y*1.45+sin(p.x*.62)*1.25),sin(q.y*1.45+sin(q.x*.62)*1.25),blend);
	float crosslet=mix(sin(dot(p,vec2(1.05,-.78))+sin(p.y*.59)),sin(dot(q,vec2(1.05,-.78))+sin(q.y*.59)),blend);
	float detail=1.-smoothstep(.13,1.35,max(fw.x,fw.y));
	float current=plane*.63+crosslet*.63;
	float white=smoothstep(.52,1.11,current)*(.30+.70*variation);
	float fast=rapid*(.062+white*.63*detail)*(1.-silt*.83);
	float stones=bar*white*detail*.19;
	float trails=smoothstep(.77,1.14,current)*(1.-bank*.64)*(1.-silt*.61)*detail;
	ink+=vec3(.09,.145,.131)*trails;
	foam=max(fast,stones)*(1.-bank*.33);
	return mix(ink,vec3(.64,.77,.703),foam);
}
#endif
