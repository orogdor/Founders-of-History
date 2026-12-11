shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_disabled;
#include "res://scripts/groom_pigment.gdshaderinc"

uniform float cut_alpha=.38;

void fragment() {
	vec4 paint=texture(locks,brow?UV2:UV);
	ALBEDO=lock_colour(paint.rgb);
	ROUGHNESS=.88;
	ALPHA=paint.a;
	ALPHA_SCISSOR_THRESHOLD=cut_alpha;
	if(!FRONT_FACING) NORMAL=-NORMAL;
}
