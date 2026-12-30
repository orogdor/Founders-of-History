#ifndef FOUNDERS_RIVER_PAINT
#define FOUNDERS_RIVER_PAINT
#include "res://scripts/founders_wind.gdshaderinc"
#include "res://scripts/river_tone.gdshaderinc"

uniform sampler2D river_climate : hint_default_black, filter_linear, repeat_disable;
// Short divergent wrinkles over the shallow, rough run. The local frame is
// based on the centre of one cell rather than the atlas origin; points on a
// bend cannot fly sideways as the tangent turns. The envelope is zero
// before every cell boundary, including the corners for diagonal reaches.
float reach_riffle(vec2 atlas,vec2 axis,float detail,float t) {
	vec2 cell=atlas*.26+vec2(17.23,63.15);
	vec2 id=floor(cell);
	float n=fluvial_hash(id);
	vec2 local=fract(cell)-.5-(vec2(n,fluvial_hash(id+vec2(37.,12.)))-.5)*.18;
	float along=dot(local,axis);
	float across=abs(dot(local,vec2(-axis.y,axis.x)));
	float gate=smoothstep(-.21,-.105,along)*(1.-smoothstep(.14,.28,along))
	           *(1.-smoothstep(.15,.26,across));
	float arm=(along+.145)*.53;
	float run=(along-.58*across)*41.+n*9.-t*2.7;
	float broken=.57+.43*sin(run);
	float line=1.-smoothstep(.011,.045,abs(across-arm));
	return gate*line*broken*smoothstep(.21,.79,n)*detail;
}

// Two distinct properties of a moving current: broad shading along a face
// and a thin interrupted glint along one fold. Sharpen the fold *before*
// mixing the two flow phases; thresholding their broad sum creates bright
// blobs in a row down a narrow channel.
vec2 reach_strokes(vec2 p,float variation) {
	float bend=.85*sin(p.y*.38)+.58*sin(p.x*.62-p.y*.27);
	float a=dot(p,vec2(1.12,-.63))+bend;
	float b=dot(p,vec2(2.84,1.66))+1.1*sin(a*.91)+bend*.78;
	float face=sin(a)*.64+sin(b)*.36;
	float pen=1.-smoothstep(.048,.22,abs(sin(b)));
	float skip=smoothstep(.22,.80,.49+.36*sin(a+.38*bend)+(variation-.5)*.24);
	return vec2(face,pen*skip);
}

// Stable absolute coordinates across a curved reach; only the drift vector
// follows the local tangent. Rotating atlas coordinates directly would swing
// the pigment kilometers sideways when the tangent turns a few degrees.
vec3 reach_water(vec3 paint,float edge,vec2 atlas,vec3 profile,vec2 flow_dir,vec2 fw,out float foam) {
	float rapid=profile.x,silt=profile.y,ford=profile.z;
	float bank=smoothstep(.25,1.,edge);
	float variation=fluvial_grain(atlas*.16+vec2(9.,11.));
	// Silt warms the water a little; it never turns the whole river brown.
	vec3 ink=river_tone(atlas,edge);
	ink=mix(ink,mix(vec3(.112,.232,.196),vec3(.318,.352,.246),bank),silt*.42);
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
	vec2 first=reach_strokes(p,variation);
	vec2 second=reach_strokes(q,variation);
	vec2 strokes=mix(first,second,blend);
	float detail=1.-smoothstep(.13,1.02,max(fw.x,fw.y));
	float mirror=smoothstep(-.40,.77,strokes.x);
	float glass=(.024+.047*silt)*(1.-bank*.49);
	ink*=1.-(1.-mirror)*glass;
	ink+=vec3(.011,.028,.027)*mirror*(.50+.50*variation)*detail;
	float broken_run=clamp(rapid*.74+bar*.66,0.,1.)*(1.-silt*.72);
	float curls=0.;
	if (broken_run>.001 && detail>.002) curls=reach_riffle(atlas,axis,detail,founders_wind.w);
	// Vary width *and* length with local submerged roughness. These are
	// broken strokes, not regular parallel lines spanning the channel.
	float split=smoothstep(.27,.69,.74*pebbles+.26*variation);
	float tongues=strokes.y*detail*(.20+.80*split)*(.33+.67*variation)*(1.-bank*.69);
	// Calm bends get low-contrast reflected strokes. Gravel shoals instead
	// show local split wakes; muddy pools do not turn into white water.
	ink+=vec3(.035,.073,.068)*tongues*(1.-silt*.72);
	float lace=rapid*.34*tongues*(1.-silt*.79);
	foam=max(lace,curls*broken_run*.72)*(1.-bank*.37);
	// Submerged gravel shows through at the margin, with flecks of reflected sky
	// breaking up over the current. Both maps use the same flow and ice mask.
	float shallows=bank*split*(1.-silt*.66);
	ink=mix(ink,vec3(.18,.34,.27),shallows*.31);
	ink+=vec3(.065,.098,.12)*smoothstep(.59,.96,strokes.x)*detail*(1.-bank*.75);
	foam=max(foam,shallows*detail*strokes.y*(.14+.27*rapid));
	vec2 climate_uv=(atlas-vec2(-650.,-550.))/(50.*vec2(textureSize(river_climate,0)));
	float heat=textureLod(river_climate,climate_uv,0.).a;
	float summer=cos((founders_wind.w/4320.-1.5)*1.57079633);
	float ice=step(.001,heat)*(1.-smoothstep(.09,.235,heat+summer*.225));
	float skin=ice*smoothstep(.06,.68,edge+.22*variation+.16*ice)*(1.-rapid*.73);
	ink=mix(ink,vec3(.61,.79,.84)*(.78+.3*variation),skin);
	foam*=1.-skin;
	return mix(ink,vec3(.64,.77,.703),foam);
}
#endif
