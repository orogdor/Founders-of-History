shader_type spatial;
render_mode cull_disabled, diffuse_burley;
#include "res://scripts/scene_place.gdshaderinc"
#include "res://scripts/weather_brush.gdshaderinc"
global uniform float founders_rain;
global uniform float founders_snow;

void fragment() {
	vec3 paint = COLOR.rgb;
	if (!OUTPUT_IS_SRGB) {
		paint = mix(paint / 12.92, pow((paint + 0.055) / 1.055,vec3(2.4)), step(vec3(0.04045),paint));
	}
	float up = (INV_VIEW_MATRIX * vec4(NORMAL,0.)).y;
	float facing = smoothstep(0.02,0.8,up);
	vec3 pos = ground_place((INV_VIEW_MATRIX * vec4(VERTEX,1.)).xyz);
	// Dapple the leaves while keeping the painted colours of bark and
	// vessels. Fade the flecks before they become subpixel.
	if (COLOR.g > max(COLOR.r,COLOR.b)) {
		float light = weather_patch(pos.xz * 7.3 + pos.y * vec2(3.1,-5.7));
		paint *= 1.0 + (light - .5) * .46 * (1.0 - smoothstep(9.,34.,length(VERTEX)));
	}
	ALBEDO = paint * (1. - founders_rain * (0.09 + 0.18 * facing));
	ROUGHNESS = 0.91 - 0.39 * founders_rain * facing;
	if (founders_snow > 0.001) {
		float grain = weather_patch(pos.xz * 4.1 + pos.y * 0.33);
		float depth = founders_snow + (grain - 0.5) * 0.4;
		float powder = smoothstep(0.06,0.71,depth) * smoothstep(0.,0.24,founders_snow);
		// Lower leaves and fruits remain in the shade of their own canopy.
		float shade = dot(paint,vec3(0.27,0.56,0.17));
		ALBEDO = mix(ALBEDO,vec3(.75,.86,.98) * (0.86 + 0.2 * grain),powder * facing);
		ALBEDO = mix(ALBEDO,vec3(.73,.85,.96) * shade,(1.-facing) * founders_snow * .77);
	}
}
