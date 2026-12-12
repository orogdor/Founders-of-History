shader_type spatial;
render_mode cull_disabled, depth_draw_never;

uniform sampler2D earth : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform vec4 soil : source_color;
uniform bool painted_yard = false;
uniform vec2 tile_offset = vec2(0.0);
global uniform float founders_rain;
global uniform float founders_snow;

void fragment() {
	float grain;
	if (painted_yard) {
		vec4 pigment = texture(earth, UV * 0.456 + tile_offset);
		ALBEDO = soil.rgb * pigment.rgb;
		ALPHA = soil.a * pigment.a;
		grain = pigment.r;
	} else {
		float coarse = texture(earth, UV * 0.8).r;
		float grit = texture(earth, UV * 2.7).r;
		float shading = 0.80 + 0.59 * coarse + 0.27 * grit;
		ALBEDO = soil.rgb * shading * mix(0.91, 1.10, COLOR.r);
		ALPHA = COLOR.a;
		grain = coarse;
	}
	ALBEDO *= 1.0 - 0.28 * founders_rain;
	ROUGHNESS = 1.0 - 0.39 * founders_rain;
	SPECULAR = 0.14 + 0.16 * founders_rain;
	// Let the terrain below show through in winter. Retain patches of
	// trampled earth without drawing another surface over the plot.
	ALPHA *= 1.0 - smoothstep(0.0, 0.92, founders_snow) * (0.72 + 0.26 * grain);
}
