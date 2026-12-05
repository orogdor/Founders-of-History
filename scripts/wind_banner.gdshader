shader_type spatial;
render_mode cull_disabled, diffuse_burley;
#include "res://scripts/founders_wind.gdshaderinc"
uniform sampler2D linen : source_color, filter_linear_mipmap, repeat_enable;
uniform vec4 cloth_tint : source_color;
void vertex() {
	vec3 origin=MODEL_MATRIX[3].xyz;
	vec2 wind=wind_at(origin.xz);
	float free_edge=pow(clamp((2.06-VERTEX.y)/0.79,0.0,1.0),1.40);
	float near_detail=1.0-smoothstep(36.0,125.0,length((VIEW_MATRIX*vec4(origin,1.0)).xyz));
	VERTEX+=local_wind(MODEL_MATRIX,wind)*free_edge*(0.24+0.09*sin(VERTEX.x*13.0+VERTEX.y*6.0-founders_wind.w*3.1))*near_detail;
}
void fragment() {
	ALBEDO=texture(linen,UV).rgb*cloth_tint.rgb;
	NORMAL=FRONT_FACING ? NORMAL : -NORMAL;
	ROUGHNESS=0.93;
}
