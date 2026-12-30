#ifndef FOUNDERS_COASTAL_PIGMENT
#define FOUNDERS_COASTAL_PIGMENT
global uniform float founders_coast_phase;
uniform sampler2D coastal_ground : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D coastal_water_cells : hint_default_black, filter_linear, repeat_disable;

// Grid texels represent cell centres. Linear filtering measures nearby sea on both maps.
vec4 coastal_climate(vec2 atlas) {
	vec2 cell = (atlas - vec2(-650.0, -550.0)) / 50.0;
	return textureLod(coastal_water_cells, cell / vec2(textureSize(coastal_water_cells, 0)), 0.0);
}

// Fresh shoots in spring and yellowing pasture during dry summers.
// The heat channel is zero on maps created before the living atlas.
vec3 pasture_season(float heat,float time_seconds,float variation) {
 float phase=mod(time_seconds/4320.,4.);
 float spring=max(0.,1.-abs(phase-.54)*1.6);
 float summer=max(0.,1.-abs(phase-1.55)*1.52);
 float temperate=smoothstep(.15,.38,heat)*(1.-smoothstep(.68,.86,heat));
 float sun=smoothstep(.26,.65,heat)*(1.-smoothstep(.73,.88,heat));
 vec3 tint=vec3(1.)+vec3(-.055,.17,.10)*spring*temperate;
 return tint+vec3(.23,.015,-.17)*summer*sun*(.57+.43*variation);
}

float coastal_band(vec2 p) {
	float s=founders_coast_phase;
	float field=p.x*0.009+p.y*0.005+2.15*sin(p.y*0.014+s)+1.25*sin(p.x*0.013-p.y*0.009+s*0.31)+s;
	return field+.94*sin(field*.61+s*1.29)+.25*sin(field*1.17+s*.83);
}

// Headlands, pocket beaches and broad flats share the same atlas coordinates in both views.
float beach_factor(vec2 p) {
	float bend=dot(p,vec2(.127,.081))+founders_coast_phase;
	float pocket=sin(bend+1.6*sin(dot(p,vec2(-.087,.115))))+.46*sin(dot(p,vec2(.24,-.26)));
	return mix(.34,1.,smoothstep(-1.12,1.08,pocket));
}

float coastal_width(vec2 p) {
	float s=founders_coast_phase;
	return beach_factor(p)*(1.0+.39*sin(dot(p,vec2(.0063,.0091))+s)+.21*sin(dot(p,vec2(.018,-.011))-s*.73));
}

float coastal_bedrock(vec2 p) {
	float b=coastal_band(p);
	float near_ledge=min(abs(mod(b-4.0+4.5,9.0)-4.5),abs(mod(b-6.0+4.5,9.0)-4.5));
	return 1.0-smoothstep(.31,.69,near_ledge);
}

// Each swatch has a 256px core and a wrapped 16px apron on all sides.
// Limit the filter footprint to the apron; distant views fade to the swatch mean.
vec4 coast_swatch(int kind, vec2 uv, vec2 dx, vec2 dy) {
	vec2 tile = vec2(float(kind % 3), float(kind / 3));
	const float span = 256.0 / 864.0;
	vec2 start = tile / 3.0 + vec2(16.0 / 864.0);
	float footprint = max(length(dx), length(dy)) * 256.0;
	// Implicit anisotropic sampling of fract(uv) can follow the wrap to a
	// different habitat in the same atlas. Even an explicit textureGrad on
	// such a sampler produced long dashed lines at a grazing camera angle.
	// Use a bounded two-tap footprint and wrap each tap *inside* this swatch.
	vec2 major=dot(dx,dx)>dot(dy,dy)?dx:dy;
	float minor=min(length(dx),length(dy))*256.;
	float lod=clamp(log2(max(1.,max(minor,footprint*.5))),0.,4.);
	vec4 paint;
	if(footprint>1.8 && footprint>1.65*max(1.,minor) && footprint<40.) {
		vec2 shift=major*.24;
		paint=.5*(textureLod(coastal_ground,start+fract(uv-shift)*span,lod)
		        +textureLod(coastal_ground,start+fract(uv+shift)*span,lod));
	} else {
		paint=textureLod(coastal_ground,start+fract(uv)*span,clamp(log2(max(footprint,1.)),0.,4.));
	}
	if (footprint > 8.0) {
		vec4 mean = textureLod(coastal_ground, (tile + 0.5) / 3.0, 6.0);
		paint = mix(paint, mean, smoothstep(8.0, 40.0, footprint));
	}
	return paint;
}

vec4 coastal_paint(vec2 atlas, vec2 uv, vec2 dx, vec2 dy, float tide, float mottle) {
	float band = coastal_band(atlas);
	int layer = int(mod(floor(band), 9.0));
	float join = smoothstep(.31, .69, fract(band));
	vec4 paint;
	if (join >= 1.0) {
		paint = coast_swatch((layer + 1) % 9, uv, dx, dy);
	} else {
		paint = coast_swatch(layer, uv, dx, dy);
		if (join > 0.0) paint = mix(paint, coast_swatch((layer + 1) % 9, uv, dx, dy), join);
	}
	// Wet sand, wrack and dry strands blend into the existing nine habitats.
	// Keep the lowest band irregular. An unbroken dark outline looks painted
	// on top of the map and hides the gently sloped approach to the sea.
	float wash=.50+.5*sin(dot(atlas,vec2(.056,-.092))+1.8*sin(atlas.y*.088));
	float tide_wash=clamp(tide+(wash-.5)*.13,0.,1.);
	float damp=1.-smoothstep(.07,.62,tide_wash);
	float wrack=smoothstep(.33,.80,mottle*.76+wash*.24)
	            *smoothstep(.19,.37,tide_wash)*(1.-smoothstep(.45,.64,tide_wash));
	paint.rgb *= mix(vec3(.73,.80,.81),vec3(1.07,1.04,.98),tide_wash)*(.91+.20*mottle);
	paint.rgb = mix(paint.rgb,paint.rgb*vec3(.67,.72,.69),wrack*.23);
	// Broken mid-scale wind combs restore a readable grain on sandy
	// patches without bringing back a regular grid or blanket stripes.
	int upper=(layer+1)%9;
	float lower_sand=(layer==0 || layer==5)?1.:0.;
	float upper_sand=(upper==0 || upper==5)?1.:0.;
	float sand=mix(lower_sand,upper_sand,join);
	float comb=dot(atlas,vec2(.82,1.43))+1.64*sin(dot(atlas,vec2(.27,-.18))+band)
	           +.67*sin(dot(atlas,vec2(.44,.62))-.8*band);
	float comb_aa=1.-smoothstep(.59,2.1,fwidth(comb));
	float lanes=smoothstep(.35,.76,.50+.5*sin(dot(atlas,vec2(.084,-.139))+band));
	float light_ribs=(sin(comb)*.49+sin(comb*1.72+.45*sin(atlas.y*.53))*.26)*lanes*comb_aa*sand;
	paint.rgb*=1.+light_ribs*mix(.038,.11,tide_wash);
	paint.a+=light_ribs*.061;
	paint.a = mix(paint.a,.48,damp*.34);
	return paint;
}
#endif
