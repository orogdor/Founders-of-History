#ifndef FOUNDERS_DETAIL_OUTLET
#define FOUNDERS_DETAIL_OUTLET
#include "res://scripts/ocean_paint.gdshaderinc"

uniform int outlet_count=0;
uniform vec4 outlet_axes[4];
uniform vec2 outlet_sizes[4];
uniform vec4 outlet_banks[4]; // approach, phase, marine morphology, dominant bank
uniform vec4 outlet_form[4]; // bend, spread, sediment, speed; per physical mouth

// Along/across coordinates follow the widening, turning discharge. The
// pockets at the sides are deliberately irregular, not a four-corner decal.
vec4 outlet_flow(vec2 atlas,out vec4 art) {
	vec4 best=vec4(0.);
	art=vec4(0.);
	for(int i=0;i<4;i++) {
		if(i>=outlet_count)break;
		vec4 entry=outlet_axes[i];
		vec2 size=outlet_sizes[i];
		vec4 shape=outlet_form[i];
		vec4 banks=outlet_banks[i];
		vec2 d=atlas-entry.xy;
		float along=dot(d,entry.zw);
		if(along< -banks.x-6. || along>size.y)continue;
		float reach=clamp(along/size.y,0.,1.);
		float turn=shape.x*smoothstep(0.,size.y,along);
		float across=dot(d,vec2(-entry.w,entry.z))-turn;
		float spread=size.x*(.78+shape.y*reach+.12*sin(reach*4.7));
		float side=abs(across)/spread;
		// In the throat use the same local width and taper as the terrain.
		// Cull only after both masks are at zero. The visible channel can
		// be wider than the plume upstream; culling on plume width alone
		// draws an artificial straight line down the edge of the current.
		float length=max(21.,min(45.,size.y*.62));
		float swell=smoothstep(-6.,length*.72,along);
		float gain=banks.z<.5 ? .22 : banks.z<1.5 ? .52 : .79;
		float channel_width=max(2.4,size.x*(1.+swell*gain)+1.02*sin(along*.15+banks.y)
		                   *smoothstep(-banks.x,3.,along));
		float core_fraction=abs(across)/channel_width;
		if (side>1.59 && core_fraction>1.30)continue;
		float slow_time=founders_wind.w*.11;
		float asym=sea_field(vec2(along*.14-slow_time,across*.16)+entry.xy*.13);
		float lobes=sea_field(vec2(along*.064-slow_time*.31,across*.099)+entry.xy*.063);
		float edge=.98+(asym-.5)*.24+(lobes-.5)*.45*reach;
		float envelope=smoothstep(-banks.x-6.,-banks.x*.58,along)*(1.-smoothstep(.20,1.,reach))
		              *(1.-smoothstep(edge-.44,edge+.22,side));
		float neck=smoothstep(-banks.x-6.,-banks.x*.44,along)*(1.-smoothstep(2.,length*.91,along))
		           *(1.-smoothstep(.67,1.30,core_fraction));
		if (max(neck,envelope)>max(best.w,art.w)) {
			best=vec4(along,across,reach,envelope);
			art=vec4(shape.z,shape.w,sea_hash(entry.xy),neck);
		}
	}
	return best;
}

float outlet_handoff(vec4 jet,vec4 art) {
	// Return 1 outside the channel: these fragments are all ocean.
	// Inside, start farther inland on the overlapping river surface.
	return 1.-art.w*(1.-smoothstep(-9.,11.,jet.x));
}

// Suspended silt is a broad, soft stain. Two shorter time offsets make
// eddies that tear apart as they drift. A sparse foam fleck is emphatically
// not the same texture as the larger sediment mark below it.
vec3 outlet_ink(vec4 jet,vec4 art,vec3 paint,out float thread) {
	float distance=max(jet.x+20.,0.);
	// Travel time is the integral of 1/speed. A quadratic coordinate
	// gives outward transport that decelerates as the plume widens.
	float travel=distance*(1.+.013*distance);
	float motion=travel-founders_wind.w*art.y;
	vec2 stretch=vec2(motion*.18,jet.y*(.29-.11*jet.z));
	vec2 seed=vec2(13.71,17.92)+art.z*vec2(57.7,23.1);
	vec2 curl=vec2(sea_field(stretch*.79+seed),sea_field(stretch*.73+seed.yx+9.4))-.5;
	float folds=sea_field(stretch*.67+seed+curl*.92);
	float grit=sea_field(stretch*vec2(.96,1.28)+seed.yx+curl*.41);
	float fleck=sea_field(vec2(motion*.51,jet.y*.55)+seed+curl*.48);
	float aa=1.-smoothstep(.31,1.15,max(fwidth(stretch.x),fwidth(stretch.y))*3.);
	float mixing=smoothstep(.15,.80,abs(jet.y)*.055);
	float breakup=smoothstep(.43,.75,folds*.63+grit*.37);
	thread=aa*smoothstep(.64,.87,fleck*.74+grit*.26)*breakup*(.44+mixing*.56);
	vec3 teal=mix(vec3(.065,.181,.171),vec3(.124,.292,.239),folds);
	vec3 silt=mix(vec3(.212,.269,.184),vec3(.374,.417,.289),folds);
	vec3 current=mix(teal,silt,art.x*(.29+.65*smoothstep(-6.,17.,jet.x))*(1.-jet.z*.32));
	current=mix(current,paint,.105);
	return mix(current,vec3(.56,.65,.545),thread*.24);
}

// Short crests on the flanks continue landwards while the coloured river
// plume moves seaward. They break up on the shear front, not across the
// protected throat as a new straight wave barrier.
float outlet_mixing_ripple(vec4 jet,vec4 art) {
	float spread=smoothstep(.04,.19,jet.z)*(1.-smoothstep(.41,.78,jet.z));
	float u=jet.x;
	float v=abs(jet.y);
	float t=founders_wind.w;
	float disturbance=sea_field(vec2(u*.18+t*.16,v*.24)+vec2(34.1,17.41));
	float phase=u*.68+v*.29+v*v*.010+t*.91+disturbance*1.9;
	float aa=1.-smoothstep(.64,1.9,fwidth(phase));
	float slip=smoothstep(.30,.73,disturbance);
	float crease=smoothstep(.82,.996,sin(phase));
	return jet.w*spread*aa*crease*slip*(1.-art.w)*smoothstep(2.4,8.,v);
}

#endif
