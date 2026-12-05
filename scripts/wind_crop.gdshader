shader_type spatial;
render_mode cull_disabled, diffuse_burley;
#include "res://scripts/founders_wind.gdshaderinc"
uniform vec4 crop_tint : source_color;
void vertex() {
	vec3 world=(MODEL_MATRIX*vec4(VERTEX,1.0)).xyz;
	float near_detail=1.0-smoothstep(28.0,100.0,length((VIEW_MATRIX*vec4(world,1.0)).xyz));
	float tip=pow(clamp((UV.y-0.06)*1.75,0.0,1.25),1.6);
	VERTEX+=local_wind(MODEL_MATRIX,wind_at(world.xz))*tip*near_detail*0.23;
}
void fragment() {
	ALBEDO=crop_tint.rgb;
	NORMAL=FRONT_FACING ? NORMAL : -NORMAL;
	ROUGHNESS=0.93;
}
