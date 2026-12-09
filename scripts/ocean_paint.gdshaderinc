#ifndef FOUNDERS_OCEAN_PAINT
#define FOUNDERS_OCEAN_PAINT
#include "res://scripts/founders_wind.gdshaderinc"

float sea_hash(vec2 p) {
	vec3 v=fract(vec3(p.xyx)*vec3(.1031,.1030,.0973));
	v+=dot(v,v.yzx+33.33);
	return fract((v.x+v.y)*v.z);
}
float sea_field(vec2 p) {
	vec2 i=floor(p),f=fract(p);f=f*f*(3.-2.*f);
	return mix(mix(sea_hash(i),sea_hash(i+vec2(1.,0.)),f.x),
	           mix(sea_hash(i+vec2(0.,1.)),sea_hash(i+vec2(1.,1.)),f.x),f.y);
}

// Same atlas coordinates and depth convention in both views. The breakers
// travel toward decreasing depth and fragment along the actual contour.
vec3 sea_ink(vec2 atlas,float depth,vec3 paint,out vec2 tilt,out float foam,out float shallows) {
	float wind_time=founders_wind.w;
	float strength=clamp(founders_wind.z,.20,1.);
	vec2 wind=length(founders_wind.xy)>.1 ? normalize(founders_wind.xy) : vec2(.91,.42);
	vec2 across=vec2(-wind.y,wind.x);
	float bands=sea_field(atlas*.082+vec2(15.,73.));
	float swell=sea_field(atlas*.213+vec2(38.,64.));
	float bend=(bands-.5)*2.65+(swell-.5)*.51;
	vec2 k1=wind*.60+across*.16;
	vec2 k2=wind*.95-across*.72;
	float phase_a=dot(atlas,k1)-wind_time*1.16+bend;
	float phase_b=dot(atlas,k2)-wind_time*1.83-bend*.38;
	float fade_a=1.-smoothstep(.8,2.4,fwidth(phase_a));
	float fade_b=1.-smoothstep(.70,2.0,fwidth(phase_b));
	float wave=sin(phase_a)*.59*fade_a+sin(phase_b)*.41*fade_b;
	shallows=1.-smoothstep(.13,2.13,depth);
	float shelf=1.-smoothstep(.03,.78,depth);
	tilt=(k1*cos(phase_a)*fade_a*.10+k2*cos(phase_b)*fade_b*.052)*strength*(1.-shelf*.71);

	vec3 offshore=mix(vec3(.033,.122,.222),vec3(.052,.214,.302),bands);
	vec3 nearshore=mix(vec3(.101,.349,.338),vec3(.182,.442,.377),bands);
	vec3 ink=mix(offshore,nearshore,shallows);
	ink=mix(ink,vec3(.317,.433,.349),shelf*.48);
	ink=mix(ink,paint,.105+shallows*.075);
	ink*=.98+wave*.061*(1.-shelf*.56);

	float contour=depth*7.9+wind_time*(.89+strength*.67)+bend;
	float stripe=sin(contour);
	float crest=smoothstep(.75,.989,stripe);
	float cover=sea_field(atlas*.34+vec2(113.,72.));
	float gaps=smoothstep(.24,.76,cover*.73+bands*.27);
	float coast=smoothstep(.028,.12,depth)*(1.-smoothstep(.48,1.21,depth));
	float contour_aa=1.-smoothstep(.66,2.9,fwidth(contour));
	float lacing=smoothstep(.29,.76,sea_field(atlas*.92+vec2(23.1,19.1)));
	foam=crest*gaps*coast*(.25+.75*lacing)*contour_aa;
	// Thin remnants of spent waves at the water's edge; never on dry land.
	float residue=smoothstep(.014,.041,depth)*(1.-smoothstep(.052,.135,depth));
	foam=max(foam,residue*gaps*(.20+.22*strength)*contour_aa);
	float glint=smoothstep(.66,.93,wave)*smoothstep(.26,.77,cover*.55+swell*.45)*(1.-shallows*.80);
	ink+=glint*vec3(.061,.098,.116)*strength;
	return mix(ink,vec3(.69,.78,.721),foam*.86);
}
#endif
