shader_type canvas_item;
// Kerge serva tumendus detail- ja lahinguvaates: pilk jääb pildi keskele. Ainult nurgad
// tumenevad veidi; keskel ei muutu midagi.
uniform float strength = 0.28;
void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	p.x *= 1.25;
	float d = length(p);
	float shade = smoothstep(0.75, 1.6, d) * strength;
	COLOR = vec4(0.04, 0.035, 0.03, shade);
}
