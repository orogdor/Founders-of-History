shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
#include "res://scripts/close_surface.gdshaderinc"

global uniform float founders_rain;

// Independent linear height fields. R limewash, G chipped stone, B timber.
// All three occupy the complete 4096-square sheet at every mip level.
uniform sampler2D craft_height : filter_linear_mipmap_anisotropic, repeat_enable;
uniform float relief_gain = 1.0;
varying vec3 surface_position;
varying vec3 pigment;
varying float up;

void vertex() {
	surface_position = VERTEX;
	up = NORMAL.y;
	pigment = COLOR.rgb;
	if (!OUTPUT_IS_SRGB) {
		pigment = pow(max((pigment + vec3(0.055)) / 1.055,vec3(0.0)),vec3(2.4));
	}
}

// A continuous blend of three different parts of the sheet. Shifting the
// samples keeps timber fibres parallel to the beam, even on a diagonal.
vec2 wall_offset(vec2 point) {
	vec3 v = fract(point.xyx * vec3(0.1371,0.1777,0.1531));
	v += dot(v,v.yzx + 31.32);
	return fract((v.xx+v.yz)*v.zy);
}

vec3 grain(vec2 uv, vec2 dx, vec2 dy) {
	vec2 grid = vec2(uv.x*0.88+uv.y*0.27,uv.y*0.73-uv.x*0.14);
	vec2 origin = floor(grid);
	vec2 f = grid-origin;
	float side = step(1.,f.x+f.y);
	vec3 w = mix(vec3(1.-f.x-f.y,f),vec3(f.x+f.y-1.,1.-f.y,1.-f.x),side);
	w = w*w*(3.-2.*w);
	w /= max(dot(w,vec3(1.)),0.00001);
	vec3 a = textureGrad(craft_height,uv+wall_offset(origin+vec2(side)),dx,dy).rgb;
	vec3 b = textureGrad(craft_height,uv+wall_offset(origin+vec2(1.,0.)),dx,dy).rgb;
	vec3 c = textureGrad(craft_height,uv+wall_offset(origin+vec2(0.,1.)),dx,dy).rgb;
	return (a*w.x+b*w.y+c*w.z-0.5)*inversesqrt(dot(w,w))+0.5;
}


// Convert the measured height slope to view space. Bound it on thin
// bevels and at grazing angles. A fixed pixel-area cutoff would flatten
// the surface exactly when the camera resolves individual 4K texels.
vec3 wall_normal(vec3 p, vec3 n, vec2 slope, float strength) {
	vec3 dx = dFdx(p);
	vec3 dy = dFdy(p);
	vec3 u = cross(dy, n);
	vec3 v = cross(n, dx);
	float area = dot(dx, u);
	vec3 grad = (slope.x*u + slope.y*v) * (sign(area)*strength / max(abs(area), 1.e-12));
	return normalize(n - grad * inversesqrt(1.0 + dot(grad, grad)*1.25));
}

void fragment() {
	vec3 n = normalize(NORMAL);
	float range_m = length(VERTEX);
	float close_up = 1.-smoothstep(8.,29.,range_m);
	vec2 dx = dFdx(UV);
	vec2 dy = dFdy(UV);
	// See wall_craft_batch.gd. Keep porosity, metal and weather effects
	// independent of the pigment, even for dark wood or painted masonry.
	float outside = 1.-step(7.5, UV2.x);
	float kind = UV2.x-8.*(1.-outside);
	float wood = step(1.5,kind)*(1.-step(3.5,kind));
	float metal = step(3.5,kind)*(1.-step(4.5,kind));
	float lime = 1.-step(.5,kind);
	float stone = 1.-lime-wood;
	vec3 channels = vec3(lime,stone,wood);
	float dry = COLOR.a;

	vec2 anchor = vec2(surface_position.x+surface_position.z*0.83,surface_position.y);
	vec3 patina = texture(craft_height,anchor*vec2(.123,.193)+UV2.yy).rgb;
	vec2 brush_uv = UV*.271+vec2(.19,.31);
	vec3 brush = texture(craft_height,brush_uv).rgb;
	float base = dot(brush,channels);
	float fine = 0.5;
	if (close_up>0.) {
		fine = dot(grain(UV,dx,dy),channels);
	}
	// Keep rings on end grain clear at arm's length and band limit them
	// before they can become thinner than two screen pixels.
	float radius = length(UV*vec2(.93,1.08));
	float visible = 1.-smoothstep(.0018,.0054,fwidth(radius));
	if (kind>2.5 && kind<3.5) {
		float ring = sin((radius+.008*(base-.5))*580.+fine*1.6)*visible;
		base = .55+.52*(base-.5)-.071*ring*close_up;
		fine -= ring*.029;
	}
	float height = mix(base, fine, .69*close_up);
	float relief = dot(channels,vec3(.0068,.0125,.0085));
	// Polished marble is much flatter than rough split fieldstone.
	float tooth = mix(.36,1.,smoothstep(.42,.82,dry));
	float strength = relief*tooth*relief_gain*(.25+.75*close_up);
	// Under extreme magnification a 2x2 pixel derivative can sparkle.
	// Use a symmetric four-texel stencil on the broad layer and retain
	// some fine slope. No extra reads at normal play distances.
	vec2 slope = vec2(dFdx(height),dFdy(height));
	float footprint = max(length(dx),length(dy));
	float macro = 1.-smoothstep(.00045,.00145,footprint);
	if (macro>0.) {
		float step_uv = 1. / float(textureSize(craft_height,0).x);
		vec2 h = vec2(step_uv,0.);
		vec3 u = textureLod(craft_height,brush_uv+h.xy,0.).rgb - textureLod(craft_height,brush_uv-h.xy,0.).rgb;
		vec3 v = textureLod(craft_height,brush_uv+h.yx,0.).rgb - textureLod(craft_height,brush_uv-h.yx,0.).rgb;
		vec2 grad = vec2(dot(u,channels),dot(v,channels))*(.271/(2.*step_uv));
		vec2 central = vec2(dot(dx,grad),dot(dy,grad));
		slope = mix(slope,central*.42+slope*.1,macro);
	}
	NORMAL = wall_normal(VERTEX,n,slope,strength);

	float foot = (1.-smoothstep(.04,.61,surface_position.y))*(1.-step(1.5,UV2.y))*outside;
	float splash = foot*(.42+patina.r);
	float brush_mark = (base-.5)*(.72+wood*.47)+(fine-.5)*(.79+wood*.32)*close_up;
	float touch = (patina.g-.54)*.59+(patina.r-.51)*.39;
	float gain = dot(channels,vec3(.86,.91,1.00));
	if (!OUTPUT_IS_SRGB) {gain *= gain;}
	vec3 tone = pigment*gain*(1.+brush_mark*(.7+.34*wood+.25*stone)+touch*(.58-.22*wood));
	tone *= mix(vec3(1.),vec3(.75,.72,.68),splash);
	tone += vec3(.035,.024,.011)*(patina.r-.4)*(1.-wood);

	// Damp changes reflection and absorption together. Retain the dry
	// interior finish and avoid coating the underside of ledges.
	float exposure = smoothstep(-.77,.16,up)*(.68+.32*max(0.,up));
	float film = clamp(exposure + .26*foot + .76*(patina.r-.5),0.,1.);
	float wet = clamp(founders_rain,0.,1.)*outside*film*smoothstep(-.9,-.35,up);
	float pit = smoothstep(.02,.23,base-height);
	float crest = smoothstep(.015,.205,height-base);
	float grain_gloss = (crest*.14 - pit*.105)*close_up;
	float rough = dry - grain_gloss + .18*(.52-base) + .11*(.5-patina.g);
	float wet_rough = mix(.29,.50,dry) + .085*pit;
	float unresolved = smoothstep(.002,.016,footprint);
	ALBEDO = max(tone*(1.-wet*(.21+.08*wood)),vec3(.002));
	AO = clamp(.98-.20*pit*close_up-.065*(.6-base),.69,1.);
	ROUGHNESS = clamp(mix(rough,wet_rough,wet)+.055*unresolved,.31,.98);
	METALLIC = .76*metal;
	SPECULAR = mix(dot(channels,vec3(.29,.40,.37)),.49,wet)+.06*metal;
	// WallPanel UVs are in fitted metres. Preserve the existing end rings.
	float fibre = wood * (1.-step(2.5,kind));
	vec4 weights = mix(mix(MINERAL_FIELD,LIME_FIELD,lime),TIMBER_FIELD,fibre);
	float grain_height = close_grain(UV*vec2(1.17,1.31)+UV2.yy,weights,range_m);
	grain_height *= mix(.64,1.,tooth)*(1.-.4*wet);
	NORMAL = close_normal(VERTEX,NORMAL,grain_height*relief_gain*mix(.0031,.00165,fibre));
	ALBEDO = worn_tint(ALBEDO,grain_height,mix(1.26,1.65,fibre));
	ROUGHNESS = clamp(ROUGHNESS - grain_height*.32,.28,.99);
	AO *= 1.-max(-grain_height,0.)*.47;
}
