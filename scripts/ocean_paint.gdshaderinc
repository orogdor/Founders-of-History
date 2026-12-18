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

// Prevailing swell belongs to the seed, not to the camera or the instantaneous
// wind. Rotating a wave vector against a large absolute coordinate used to
// make the distant end of the map slide sideways whenever the breeze turned.
global uniform float founders_coast_phase;

// Both ocean meshes use atlas coordinates. A zero scale preserves the
// ice-free ocean in earlier saves. Floes leave open leads for shipping.
uniform vec2 polar_axis = vec2(0.);
uniform bool planet_depth = false;
uniform sampler2D shelf_map : hint_default_black, filter_linear, repeat_disable;

// Read from the same world coordinates in detail and overview mode.
// This is pigment only. Wave heights and shipping still use local depth.
vec3 offshore_color(vec2 atlas, vec3 water) {
	vec2 cell=(atlas-vec2(-650.,-550.))/50.;
	vec4 shelf_cell=textureLod(shelf_map,cell/vec2(textureSize(shelf_map,0)),0.);
	float basin=shelf_cell.g;
	float polar=smoothstep(.39,.86,abs(atlas.y-polar_axis.x)*polar_axis.y);
	vec3 shelf=mix(vec3(.045,.309,.303),vec3(.079,.21,.241),polar);
	vec3 deep=vec3(.010,.060,.131);
	vec3 open_sea=mix(vec3(.015,.140,.235),deep,smoothstep(.33,.9,basin));
	vec3 pigment=mix(shelf,open_sea,smoothstep(.005,.40,basin));
	float summer=cos((founders_wind.w/4320.-1.5)*1.57079633);
	float freeze=step(.001,shelf_cell.a)*(1.-smoothstep(.015,.14,shelf_cell.a+summer*.225));
	return mix(mix(water,pigment,.81),vec3(.53,.71,.78),freeze*(1.-smoothstep(.05,.46,basin)));
}
vec4 pack_ice(vec2 atlas) {
	float latitude=abs(atlas.y-polar_axis.x)*polar_axis.y;
	if (latitude<.775) return vec4(0.);
	// Break up the ice edge into wind-sheared plates. The nearest two
	// centres give a narrow lead, without sampling a repeating ice atlas.
	vec2 p=mat2(vec2(.8,.6),vec2(-.6,.8))*atlas*.012+founders_coast_phase;
	float edge=sea_field(p*.31)*.72+sea_field(p*.84)*.28;
	float pack=smoothstep(.79,.963,latitude+(edge-.5)*.11);
	if (pack<.035) return vec4(0.);
	float grain=sea_field(p*3.17);
	p+=vec2(edge,grain*.07)+vec2(sea_field(p*1.6),sea_field(p*1.81+4.))*.13;
	vec2 base=floor(p);
	vec2 local=fract(p);
	float first=8., second=8., island=0.;
	for (int x=-1;x<=1;x++){
		for (int y=-1;y<=1;y++){
			vec2 cell=vec2(float(x),float(y));
			vec2 drift=vec2(sea_hash(base+cell),sea_hash(base+cell+17.));
			vec2 delta=cell+.11+.78*drift-local;
			float d=dot(delta,delta);
			if (d<first){
				second=first;
				first=d;
				island=drift.x;
			} else {second=min(d,second);}
		}
	}
	float gap=sqrt(second)-sqrt(first);
	float width=mix(.19,.012,pack)*(.58+edge);
	float interior=smoothstep(width*.45,width+.036,gap);
	float cover=smoothstep(.31,.44,pack+(island-.5)*.48+(grain-.5)*.19);
	vec3 ice=mix(vec3(.21,.46,.59),vec3(.85,.93,.97),clamp(pack*.29+grain*.25+island*.18+interior*.34,0.,1.));
	return vec4(ice,cover*mix(smoothstep(.63,1.,pack)*.53,1.,interior));
}

vec2 sea_heading() {
	float a=founders_coast_phase+.57;
	return vec2(cos(a),sin(a));
}

float sea_swell_phase(vec2 atlas,vec2 axis) {
	vec2 cross_axis=vec2(-axis.y,axis.x);
	return .335*dot(atlas,axis)+.82*sin(dot(atlas,cross_axis)*.152+founders_coast_phase)-founders_wind.w*.93;
}

// Zero by the waterline; the small vertical swell is visual, not a tide.
// Its scale is in detail-scene metres and is never used for navigation.
float sea_surface_height(vec2 atlas,float depth) {
	float a=sea_swell_phase(atlas,sea_heading());
	float lift=sin(a);
	return (.38*lift+.085*(2.*lift*lift-1.))*smoothstep(.20,1.45,depth)
	       *(.61+.39*clamp(founders_wind.z,0.,1.));
}

// Shared by the atlas and detail shaders. Asymmetric swells, broken
// shoreward crests, and thin backwash are different readings of the same sea.
vec3 sea_ink_with_outflow(vec2 atlas,float depth,vec3 paint,float obstruction,out vec2 tilt,out float foam,out float shallows) {
	float t=founders_wind.w;
	float strength=clamp(founders_wind.z,.20,1.);
	vec2 axis=sea_heading(),cross_axis=vec2(-axis.y,axis.x);
	float stilling=1.-clamp(obstruction,0.,1.);
	float exposure=.68+.32*abs(dot(axis,founders_wind.xy));
	float bands=sea_field(atlas*.082+vec2(15.,73.));
	float swell=sea_field(atlas*.213+vec2(38.,64.));
	float bend=(bands-.5)*2.65+(swell-.5)*.51;
	float a=sea_swell_phase(atlas,axis);
	vec2 k2=axis*.80-cross_axis*.41;
	// An oblique shorter wind sea rides over the smooth rolling swell.
	// Its height and curvature come and go in broader patches.
	float b=dot(atlas,k2)+bend+1.12*sin(dot(atlas,cross_axis)*.087-t*.11)-t*1.38;
	float fade_a=1.-smoothstep(.81,2.4,fwidth(a));
	float fade_b=1.-smoothstep(.72,2.1,fwidth(b));
	float ha=sin(a),hb=sin(b);
	float broad=(ha+.24*(2.*ha*ha-1.))*.66*fade_a;
	float chop=(hb+.13*(2.*hb*hb-1.))*(.21+.30*swell)*fade_b;
	float wave=(broad+chop)*mix(.37,1.,stilling);
	shallows=1.-smoothstep(.13,2.21,depth);
	float shelf=1.-smoothstep(.03,.93,depth);
	vec2 ray=.335*axis+.125*cross_axis*cos(dot(atlas,cross_axis)*.152+founders_coast_phase);
	tilt=(ray*cos(a)*(1.+.96*ha)*fade_a*.29+k2*cos(b)*(1.+.52*hb)*fade_b*.083)
	     *(.67+.33*strength)*(1.-shelf*.69);

	vec3 offshore=mix(vec3(.026,.106,.183),vec3(.049,.201,.266),bands);
	if (planet_depth) offshore=offshore_color(atlas,offshore);
	vec3 nearshore=mix(vec3(.102,.366,.397),vec3(.164,.490,.451),bands);
	vec3 ink=mix(offshore,nearshore,shallows);
	ink=mix(ink,vec3(.212,.429,.397),shelf*.34);
	ink=mix(ink,paint,.076+shallows*.031);
	float trough=smoothstep(.03,.83,-wave);
	ink*=1.-trough*(.154-.058*shelf);
	// A soft cool facing plane and a narrow, intermittent crest accent.
	float cover=sea_field(atlas*.34+vec2(113.,72.));
	float face=smoothstep(-.17,.92,wave)*(.46+.54*cover);
	ink+=face*vec3(.021,.069,.070)*(.48+strength*.52)*(1.-shelf*.69);
	float fleck=smoothstep(.52,.92,cover*.70+swell*.30);
	float glint=smoothstep(.60,1.02,wave)*fleck;
	ink=mix(ink,vec3(.30,.57,.60),glint*.49*exposure*(1.-shallows*.85));

	// Small, broken calligraphic strokes over the long dark swells. Use
	// a fresh phase, not a second threshold of the same sinusoidal hill.
	float ripple_phase=dot(atlas,axis*2.7+cross_axis*.86)+1.85*hb+2.15*swell-.91*t;
	float ripple_aa=1.-smoothstep(.72,2.4,fwidth(ripple_phase));
	float whisker=smoothstep(.70,.99,sin(ripple_phase))*
	              smoothstep(.34,.75,swell*.36+cover*.64)*ripple_aa;
	ink+=vec3(.039,.070,.073)*whisker*face*(1.-.79*shelf);
	// Meter-scale short windlets interrupt the broad swell at a low camera.
	// Use a pixel-frequency gate rather than a fixed distance, especially
	// at the horizon where the projected footprint stretches into a line.
	float cat_phase=dot(atlas,axis*14.2+cross_axis*3.4)+
	                1.51*sin(dot(atlas,cross_axis)*1.79+.61*t)+2.35*swell-3.63*t;
	float cat_read=1.-smoothstep(.46,2.36,fwidth(cat_phase));
	float wind_patch=smoothstep(.23,.74,cover*.68+swell*.32);
	float short_scale=cat_read*wind_patch*strength*(1.-shelf*.62);
	tilt+=(axis+cross_axis*.23)*cos(cat_phase)*.036*short_scale;
	float small_face=smoothstep(.81,.985,sin(cat_phase))*.85-.12;
	ink+=vec3(.043,.061,.061)*small_face*short_scale;
	// All later work is shoreline foam. An offshore tile must not pay
	// for its extra noise field and filament lattice or a dummy foam sample.
	if (depth>=1.55) {
		foam=0.;
		return ink;
	}
	// In the shallows compressed swells reveal a braided band of backwash,
	// then flatten out into a quieter wash at the slope rather than a white rim.
	float stretch=dot(atlas,cross_axis);
	float contour=depth*7.15+2.9*(1.-exp(-3.8*depth))+t*1.32+bend+.49*sin(stretch*.49+t*.18);
	float crest=smoothstep(.88,.996,sin(contour));
	float lace_field=sea_field(atlas*.91+vec2(23.1,19.1));
	float gaps=smoothstep(.13,.68,cover*.73+bands*.27);
	float coast=smoothstep(.015,.095,depth)*(1.-smoothstep(.62,1.55,depth))*stilling;
	float contour_aa=1.-smoothstep(.66,2.9,fwidth(contour));
	float lace=smoothstep(.23,.72,lace_field);
	float veil=smoothstep(.32,.94,sin(contour-.57))*(.30+.70*lace);
	ink+=coast*contour_aa*veil*vec3(.029,.096,.092);
	// A deeper teal lee immediately behind the breaking face lets foam
	// read as the top of a wave instead of a light stripe on the sand.
	float lee=smoothstep(.38,.93,sin(contour+.69));
	ink*=1.-.12*coast*lee*contour_aa;

	// Small irregular openings in the foam sheet, not a row of white blobs.
	// Across the full planet the fine network is filtered back to its mean.
	// These are *cells* per atlas unit, not radians. An earlier crossed-sine
	// grid made conspicuous ten-metre ribbons around the foot of a cliff.
	vec2 mesh_uv=vec2(dot(atlas,axis)*3.35,dot(atlas,cross_axis)*2.65);
	float footprint=max(fwidth(mesh_uv.x),fwidth(mesh_uv.y));
	float read=1.-smoothstep(.19,.86,footprint);
	mesh_uv+=vec2(lace_field*1.65-.31*t,cover*1.40+.17*t);
	float bubbles=sea_field(mesh_uv);
	float cell_edge=abs(bubbles-.48);
	float strand=1.-smoothstep(.025,.075+.10*min(footprint,.45),cell_edge);
	float broken=smoothstep(.22,.67,lace_field*.68+cover*.32);
	float net=mix(.19,strand*(.26+.74*broken),read);
	float remnants=smoothstep(.61,.96,sin(contour-.63+.47*lace_field));
	float fold=smoothstep(.91,.999,sin(2.*contour+.84+2.15*lace_field));
	foam=coast*gaps*contour_aa*(crest*(.22+.48*net+.19*lace)+
	     remnants*net*(.40+.21*lace)+fold*(.06+.20*net));
	float residue=smoothstep(.014,.054,depth)*(1.-smoothstep(.076,.18,depth))*stilling;
	foam=max(foam,residue*gaps*(.20+.22*strength)*contour_aa);
	return mix(ink,vec3(.77,.85,.803),clamp(foam*.94,0.,.95));
}
// World map and ordinary sea keep exactly the unblocked reference.
vec3 sea_ink(vec2 atlas,float depth,vec3 paint,out vec2 tilt,out float foam,out float shallows) {
	return sea_ink_with_outflow(atlas,depth,paint,0.,tilt,foam,shallows);
}

#endif
