shader_type spatial;
render_mode unshaded;
#include "res://scripts/curtain_cut.gdshaderinc"
uniform vec4 tint : source_color;
void vertex() {
	fit_curtain(VERTEX, NORMAL);
}
void fragment() {
	ALBEDO = tint.rgb;
	ALPHA = tint.a;
}
