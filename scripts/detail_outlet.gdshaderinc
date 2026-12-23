#ifndef FOUNDERS_DETAIL_OUTLET
#define FOUNDERS_DETAIL_OUTLET
#include "res://scripts/ocean_paint.gdshaderinc"
#include "res://scripts/river_tone.gdshaderinc"

uniform int outlet_count=0;
uniform vec4 outlet_axes[4]; // origin and direction of each mouth, atlas units
uniform vec2 outlet_sizes[4]; // width, reach
uniform vec4 outlet_banks[4]; // approach, phase, form, side
uniform vec4 outlet_form[4]; // bend, spread, sediment, speed

// How far the water still belongs to the river: 1 inside the mouth, 0 at sea.
// The same formula as river_mouth.gd. x is that share, y the distance out to sea
// along the current, z the sediment and w the speed of the nearest mouth.
vec4 outlet_water(vec2 atlas,out vec2 current) {
	vec4 found=vec4(0.,-1000.,0.,0.);
	current=vec2(1.,0.);
	for(int i=0;i<4;i++) {
		if(i>=outlet_count)break;
		vec4 entry=outlet_axes[i];
		float width=outlet_sizes[i].x;
		vec2 rel=atlas-entry.xy;
		float along=dot(rel,entry.zw);
		float across=dot(rel,vec2(-entry.w,entry.z));
		if(along>74. || along<-78.)continue;
		// The plume drifts and frays; near the banks it keeps a calm outline.
		float drift=founders_wind.w*.05*outlet_form[i].w;
		float frayed=sea_field(vec2(along*.075-drift,across*.10)+entry.xy*.17)-.5
		            +.5*(sea_field(vec2(along*.21-drift*2.3,across*.27)+entry.xy*.31)-.5);
		float loose=smoothstep(-8.,26.,along);
		float reach=along+frayed*26.*loose;
		float sea=1.-smoothstep(-6.,30.+width*1.7,reach);
		float room=width*1.25+6.+max(0.,along)*.55+max(0.,-along)*.30;
		float share=sea*(1.-smoothstep(room*.62,room*1.45,abs(across)*(1.+frayed*.55*loose)));
		if(share>found.x || found.y<-900.) {
			float aside=max(0.,abs(across)-width*.8);
			// Measured round the last bend, as in river_mouth.gd.
			float stage=along>0. ? along-aside : -length(vec2(along,aside));
			found=vec4(share,stage,outlet_form[i].z,outlet_form[i].w);
			current=entry.zw;
		}
	}
	return found;
}

// The river strip thins out over the mouth, where the sea surface already shows
// the same fresh water. Far from any mouth it keeps its full body.
float outlet_strip(vec4 mouth) {
	return mouth.y<-900. ? 1. : 1.-smoothstep(-34.,-3.,mouth.y);
}

// Water of the mouth: the same surface as the river above it, with a little pale
// silt where the flow slackens and spreads.
vec3 outlet_ink(vec2 atlas,vec2 current,vec4 mouth,float shallow) {
	float pixel=max(length(dFdx(atlas)),length(dFdy(atlas)));
	vec3 ink=river_surface(atlas,current,shallow,mouth.w,founders_wind.w,pixel);
	float drift=sea_field(vec2(dot(atlas,current)*.11-founders_wind.w*.07,dot(atlas,vec2(-current.y,current.x))*.31)+19.);
	float silt=mouth.z*smoothstep(-10.,22.,mouth.y)*smoothstep(.30,.78,drift);
	return mix(ink,vec3(.200,.392,.372),silt*.46);
}
#endif
