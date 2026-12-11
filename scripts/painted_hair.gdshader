shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_disabled;
#include "res://scripts/groom_pigment.gdshaderinc"

void fragment() {
	ALBEDO=lock_colour(texture(locks,UV2).rgb);
	ROUGHNESS=.88;
	if(!FRONT_FACING) NORMAL=-NORMAL;
}
