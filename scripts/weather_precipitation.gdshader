shader_type spatial;
// Vihmajooned ja lumehelbed kaamera ümber. Piisad on maailma küljes (kaamerat liigutades ei
// liigu vihm kaasa), kast ainult kordab neid. Tugevus `amount` jätab osa piisku joonistamata.
render_mode world_vertex_coords, unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

uniform vec3 box = vec3(64.0, 34.0, 64.0);
uniform vec3 origin = vec3(0.0);
uniform float amount = 0.0;
uniform float snow = 0.0;
uniform float clock = 0.0;

varying float keep;
varying vec2 corner;

void vertex() {
	vec3 spot = COLOR.xyz;
	float r = COLOR.a;
	keep = step(r, amount);
	float speed = mix(14.0 + 5.0 * r, 1.6 + 0.6 * r, snow);
	vec3 p;
	p.x = origin.x + mod(spot.x * box.x - origin.x + sin(clock * 0.9 + r * 31.0) * snow * 1.2, box.x);
	p.z = origin.z + mod(spot.z * box.z - origin.z + cos(clock * 0.7 + r * 17.0) * snow * 1.2, box.z);
	p.y = origin.y + fract(spot.y - clock * speed / box.y) * box.y;
	// tuul kallutab vihma veidi
	vec3 fall = normalize(vec3(0.12, -1.0, 0.05) * (1.0 - snow) + vec3(0.0, -1.0, 0.0) * snow);
	vec3 eye = INV_VIEW_MATRIX[3].xyz;
	vec3 side = normalize(cross(fall, p - eye));
	// Kaugemal laiem joon, et piisk jääks ekraanil umbes sama paksuks (strateegiavaates ollakse
	// maapinnast 30–60 m kaugusel); päris kaamera ees ei joonistata (ei teki suuri triipe).
	float d = distance(p, eye);
	float width = mix(0.022, 0.055, snow) * max(1.0, d / 16.0);
	float len = mix(0.95, 0.11, snow) * mix(1.0, 1.7, smoothstep(12.0, 50.0, d));
	corner = UV;
	// kasti servas tuhmuvad (kasti piiri ei paista), kaamera vahetus läheduses samuti
	vec2 centre = origin.xz + box.xz * 0.5;
	keep *= (1.0 - smoothstep(box.x * 0.30, box.x * 0.48, distance(p.xz, centre))) * smoothstep(3.0, 8.0, d);
	VERTEX = p + side * UV.x * width * step(0.001, keep) - fall * UV.y * len * step(0.001, keep);
}

void fragment() {
	if (keep < 0.01) { discard; }
	float edge = 1.0 - abs(corner.x);
	float tail = mix(smoothstep(0.0, 0.6, corner.y), 1.0 - length(vec2(corner.x, corner.y * 2.0 - 1.0)), snow);
	ALBEDO = mix(vec3(0.72, 0.78, 0.84), vec3(0.97, 0.98, 1.0), snow);
	ALPHA = clamp(edge * tail * keep, 0.0, 1.0) * mix(0.42, 0.9, snow);
}
