shader_type spatial;
render_mode cull_back;
#include "res://scripts/founders_wind.gdshaderinc"
#include "res://scripts/painted_relief.gdshaderinc"
// Mineral hills, mine works and plantations of both maps.
// UV.x is the substance: 0 rock, 1 wood, 2 leaf, 3 crystal, 4 cloth, 5 water, 6 lamp.
// UV.y is the mineral of a rock, its fraction how near the foot of the hill is, and for the others how far they give way to the wind.
uniform sampler2D grain_map : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D leaf_map : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform bool overview=false;
uniform float map_growth=1.0;
global uniform float founders_autumn;
global uniform float founders_snow;
uniform vec3 veins[7]; // stone, iron, copper, tin, gems, clay, oil
uniform float turns=0.0; // how much the leaves of this plant turn in autumn
varying vec3 place;
varying vec3 facing;
varying flat float substance;
varying flat float roll;
varying flat int mineral;
varying float turf;

void vertex() {
	substance=UV.x;
	vec3 anchor=MODEL_MATRIX[3].xyz;
	roll=fract(sin(dot(floor((anchor.xz+founders_origin)*(overview?90.:3.)),vec2(12.989,78.233)))*43758.545);
	VERTEX*=map_growth;
	mineral=substance<.5 ? clamp(int(UV.y),0,6) : 0;
	turf=substance<.5 ? fract(UV.y)*1.0526 : 0.;
	if(substance>1.5 && UV.y>0.)VERTEX+=local_wind(MODEL_MATRIX,wind_at(anchor.xz))*UV.y*(overview?.5:1.);
	vec3 pos=ground_place((MODEL_MATRIX*vec4(VERTEX,1.)).xyz);
	place=pos/(overview?vec3(.04*map_growth):vec3(4.5,3.8,3.9));
	facing=normalize(MODEL_NORMAL_MATRIX*NORMAL);
}
void fragment() {
	vec3 ink=COLOR.rgb;
	vec3 w=pow(abs(facing),vec3(3.));w/=max(.001,w.x+w.y+w.z);
	float up=clamp(facing.y,0.,1.);
	ROUGHNESS=.93;SPECULAR=.18;METALLIC=0.;
	if(substance<.5) {
		vec3 p=place*(overview?.11:.23);
		vec4 stone=texture(grain_map,p.zy*vec2(1.,-1.6))*w.x+texture(grain_map,p.xy*vec2(1.,-1.6))*w.z+texture(grain_map,p.xz)*w.y;
		float value=dot(stone.rgb,vec3(.29,.54,.17));
		// The rock of every other cliff, only tinged by what lies in it.
		vec3 cliff=mix(vec3(.215,.195,.170),vec3(.430,.395,.330),smoothstep(.05,.55,value));
		ink=mix(cliff,ink*(.55+.95*smoothstep(.02,.52,value)),.46)*mix(.86,1.08,up);
		// Seams of ore follow the bedding and break up in the grain of the stone.
		vec4 macro=texture(grain_map,place.xz*(overview?.030:.045)+vec2(.31,.73));
		float bed=sin(place.y*(mineral==5 ? 6.5 : 1.75)+macro.g*9.+place.x*.21+place.z*.13);
		float seam=smoothstep(mineral==3 ? .62 : .42,.90,bed+.55*(value-.28))*COLOR.a;
		if(mineral>0 && mineral<6)ink=mix(ink,veins[mineral]*(.45+1.3*value),seam*(.35+.45*smoothstep(.2,.5,macro.r+.5*value))*(overview ? .72 : 1.));
		// The hill has no outline: towards its foot the rock breaks up into scree and
		// the country around it shows between the last stones.
		float ragged=turf+(value-.27)*(overview ? .40 : .80)+(macro.b-.25)*(overview ? .55 : .95);
		if(ragged>.60)discard;
		ink=mix(ink,ink*vec3(.74,.78,.56),smoothstep(.22,.60,ragged)*.8);
		NORMAL=painted_relief(VERTEX,NORMAL,value+.4*stone.a,overview?.0016:.055);
		ink=mix(ink,vec3(.80,.85,.89),founders_snow*smoothstep(.45,.85,up)*.9);
		SPECULAR=.10;
	} else if(substance<1.5) {
		float grain=texture(grain_map,vec2(place.x+place.z,place.y*3.)*(overview?.12:.6)).g;
		ink*=.62+.80*grain;
		ink=mix(ink,vec3(dot(ink,vec3(.3,.6,.1))),.30);
		ROUGHNESS=.88;
	} else if(substance<2.5) {
		ink*=overview ? mix(2.6,3.5,roll) : mix(1.10,1.50,roll);
		if(!overview) {
			// Single leaves and the gaps between them.
			vec3 q=place*vec3(3.4,3.0,3.1);
			vec3 sheet=texture(leaf_map,q.zy).rgb*w.x+texture(leaf_map,q.xy).rgb*w.z+texture(leaf_map,q.xz).rgb*w.y;
			float shade=dot(sheet,vec3(.29,.54,.17));
			ink*=.34+2.1*smoothstep(.02,.42,shade);
			NORMAL=painted_relief(VERTEX,NORMAL,shade,.05);
		}
		ink=mix(ink,vec3(dot(ink,vec3(.3,.6,.1)))*vec3(1.04,1.03,.80),overview ? .14 : .26);
		float leaf=founders_autumn*turns*step(ink.r,ink.g*1.04);
		ink=mix(ink,mix(vec3(.46,.17,.035),vec3(.52,.34,.05),roll)*(.45+1.2*ink.g),leaf*.82);
		ink*=mix(.74,1.10,up);
		// Light comes through a leaf from behind.
		BACKLIGHT=ink*.35;
		ROUGHNESS=.80;
		ink=mix(ink,vec3(.80,.85,.89),founders_snow*smoothstep(.40,.80,up)*.72);
	} else if(substance<3.5) {
		float edge=pow(1.-clamp(abs(dot(NORMAL,VIEW)),0.,1.),2.);
		float spark=smoothstep(.93,1.,sin(place.x*3.1+place.z*2.3+founders_wind.w*.9+roll*6.));
		ROUGHNESS=.16;SPECULAR=.7;
		EMISSION=ink*(.20+.55*edge+.9*spark);
	} else if(substance<4.5) {
		ink*=overview ? 1.45 : 1.15;
		ROUGHNESS=.9;BACKLIGHT=ink*.25;
	} else if(substance<5.5) {
		ROUGHNESS=.12;SPECULAR=.6;
		// Wind on a small pool: crossing, wandering ripples.
		vec2 pool=place.xz*(overview?.9:2.4);float drift=founders_wind.w*.5;
		float ripple=sin(pool.x+sin(pool.y*.8+drift)*1.6)*sin(pool.y*1.2+sin(pool.x*.9-drift)*1.6);
		ink*=1.+.05*ripple;
	} else {
		EMISSION=ink*1.6;
	}
	ALBEDO=ink;
}
