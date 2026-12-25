shader_type spatial;
render_mode cull_disabled, diffuse_burley;
#include "res://scripts/scene_place.gdshaderinc"
#include "res://scripts/painted_relief.gdshaderinc"

// Eight hand-painted surfaces generated with FLUX.1 Schnell (seeds 48731 and 48732).
uniform sampler2D pigment : source_color, repeat_disable, filter_linear_mipmap;
uniform float swatch = 0.0;
uniform float frequency = 0.18;
uniform float color_mix = 0.5;
uniform float relief = 0.15;
uniform int glow_mode = 0;
varying vec3 point;
varying vec3 axis;
varying float model_scale;

void vertex() {
	point = VERTEX;
	axis = abs(NORMAL);
	model_scale = length(MODEL_MATRIX[1].xyz);
	float phase = dot(MODEL_MATRIX[3].xz + founders_origin, vec2(.41,.72));
	if (glow_mode == 2) {
		float tip = smoothstep(14.9,19.5,VERTEX.y);
		VERTEX.xz += tip*vec2(.52*sin(TIME*3.2+phase+VERTEX.y),.33*cos(TIME*4.7+VERTEX.x));
	} else if (glow_mode == 3) {
		VERTEX += vec3(.38*sin(TIME+phase),.34*cos(TIME*1.6+phase),.27*cos(TIME+phase));
	} else if (swatch == 1.0) {
		VERTEX.x += .13*sin(1.7*TIME+phase+VERTEX.z*.4)*smoothstep(4.,12.,VERTEX.y);
	}
}

void fragment() {
	vec3 weights = pow(axis,vec3(4.0));
	weights /= max(dot(weights,vec3(1.0)),.001);
	vec3 p = point*frequency;
	vec2 drift = swatch == 7.0 ? vec2(.008,-.004)*TIME : vec2(0.);
	vec3 ink = painted_atlas_sample(pigment,p.zy,swatch).rgb*weights.x
		+ painted_atlas_sample(pigment,p.xz+drift,swatch).rgb*weights.y
		+ painted_atlas_sample(pigment,p.xy,swatch).rgb*weights.z;
	float value = dot(ink,vec3(.30,.57,.13));
	vec3 neutral = ink/max(.12,value);
	vec3 dye = OUTPUT_IS_SRGB ? pow(COLOR.rgb,vec3(.78)) : COLOR.rgb;
	vec3 painted = dye * mix(vec3(1.),clamp(neutral,.48,1.8),color_mix);
	ALBEDO = painted * (.58+.85*smoothstep(.018,.62,value));
	ROUGHNESS = swatch == 7.0 ? .27 : swatch == 4.0 ? .66 : .91;
	NORMAL = painted_relief(VERTEX,NORMAL,value,relief*model_scale);
	if (swatch == 7.0) {
		float ripple = sin(point.z*2.7+TIME*1.6+.7*sin(point.x*1.1+TIME));
		ALBEDO += vec3(.025,.075,.075)*smoothstep(.77,1.,ripple)*(.4+.6*value);
	}
	if (glow_mode > 0) {
		float pulse = .9+.18*sin(TIME*2.7+point.x+point.y);
		ALBEDO = dye*.32;
		EMISSION = dye*pulse*(glow_mode == 3 ? 1.45 : .95);
		if (glow_mode == 2) {
			float height = smoothstep(15.,18.5,point.y+.26*sin(point.x*5.+TIME*2.));
			vec3 flame = mix(vec3(1.,.79,.29),vec3(.93,.22,.036),height);
			EMISSION = flame*pulse;
			ALBEDO = flame*.36;
		}
	}
}
