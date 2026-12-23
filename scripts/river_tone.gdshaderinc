#ifndef FOUNDERS_RIVER_TONE
#define FOUNDERS_RIVER_TONE
// The colour of fresh water. The river strip and the sea both read it, so the two
// surfaces show one and the same water where they overlap in a mouth.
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
// Marks that follow the current. A pattern turned by the tangent itself is swept
// into whorls wherever a river bends, so it is drawn along the two nearest of
// sixteen fixed directions and cross-faded between them.
float current_marks(vec2 atlas,vec2 current,vec2 scale,float drift,float seed) {
	const float sector=.392699082; // TAU/16
	float turn=(length(current)>.1 ? atan(current.y,current.x) : .55)/sector;
	float base=floor(turn);
	float part=smoothstep(.30,.70,turn-base);
	float mark=0.;
	for(int i=0;i<2;i++) {
		float share=i==0 ? 1.-part : part;
		if(share<=.001)continue;
		float angle=(base+float(i))*sector;
		vec2 axis=vec2(cos(angle),sin(angle));
		mark+=share*fluvial_grain(vec2(dot(atlas,axis)*scale.x-drift,dot(atlas,vec2(-axis.y,axis.x))*scale.y)+seed);
	}
	return mark;
}
// `shallow` is 1 at the waterline and 0 over the channel.
vec3 river_tone(vec2 atlas,float shallow) {
	float variation=fluvial_grain(atlas*.16+vec2(9.,11.));
	vec3 deep=mix(vec3(.058,.246,.318),vec3(.082,.302,.352),variation);
	vec3 shelf=mix(vec3(.165,.415,.415),vec3(.225,.450,.405),variation);
	return mix(deep,shelf,smoothstep(.05,1.,shallow)*.88);
}
// Close view: soft current lines and small cross ripples over slow changes of depth.
// `shallow` as above, `pixel` the size of a screen pixel in atlas units.
vec3 river_surface(vec2 atlas,vec2 current,float shallow,float speed,float t,float pixel) {
	float pace=.55+.9*speed;
	float broad=fluvial_grain(atlas*.13+vec2(41.,17.));
	vec3 ink=river_tone(atlas,shallow)*(.90+.20*broad);
	// Two sizes of marks, each filtered out before it becomes noise.
	float read_wide=1.-smoothstep(.12,.40,pixel);
	float read_fine=1.-smoothstep(.04,.14,pixel);
	float wide=current_marks(atlas,current,vec2(.42,1.55),t*pace*.34,7.);
	ink+=vec3(.012,.024,.026)*(smoothstep(.50,.92,wide)-.55*smoothstep(.50,.92,1.-wide))*read_wide;
	if(read_fine>.01) {
		// Up close: wandering threads of light between low cross ripples.
		vec2 sway=vec2(fluvial_grain(atlas*1.3+vec2(3.,t*.21)),fluvial_grain(atlas*1.3+vec2(61.,-t*.17)))-.5;
		vec2 at=atlas+sway*.62;
		float ripple=current_marks(at,current,vec2(4.2,2.0),t*pace*1.5,53.);
		float weave=current_marks(at+sway.yx*.34,current,vec2(2.3,4.4),t*pace*.9,23.);
		float thread=1.-abs(2.*weave-1.);
		float width=clamp(pixel*5.,.0,.35);
		ink+=vec3(.022,.034,.036)*(ripple-.5)*read_fine;
		ink+=vec3(.034,.050,.052)*smoothstep(.80-width,1.,thread)*smoothstep(.30,.72,ripple)*read_fine;
	}
	return ink;
}
// The clearer ribbon of the strategic map.
// It carries long glints along the current and a slow change of depth.
vec3 river_ribbon(vec2 atlas,vec2 current,float shallow,float t,float pixel) {
	float broad=fluvial_grain(atlas*.052+vec2(3.,8.));
	vec3 water=mix(vec3(.052,.262,.402),vec3(.074,.330,.452),broad);
	water=mix(water,vec3(.150,.455,.500),smoothstep(.40,1.,shallow)*.80);
	float glint=smoothstep(.58,.86,current_marks(atlas,current,vec2(.17,1.05),t*.15,0.));
	return water+vec3(.040,.075,.080)*glint*(1.-smoothstep(.7,2.6,pixel));
}
#endif
