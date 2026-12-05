shader_type spatial;
render_mode cull_disabled, diffuse_burley;
#include "res://scripts/founders_wind.gdshaderinc"
uniform vec4 tint : source_color = vec4(1.0);
uniform float sway=0.13;
uniform sampler2D pigment : source_color, hint_default_white,filter_linear_mipmap;
void vertex(){
	float tip=clamp(VERTEX.y,0.0,1.7);
	vec2 p=MODEL_MATRIX[3].xz;
	VERTEX+=local_wind(MODEL_MATRIX,wind_at(p))*sway*tip*tip;
}
void fragment(){
	vec4 paint=texture(pigment,UV)*tint*COLOR;
	if(paint.a<0.40){discard;}
	ALBEDO=paint.rgb;
	ROUGHNESS=0.93;
	SPECULAR=0.16;
}
