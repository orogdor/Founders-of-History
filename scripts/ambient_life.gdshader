shader_type spatial;
// Kaardi elu (scripts/ambient_life.gd): liblikad, jaaniussid ja linnuparv. Iga olend on MultiMeshi
// eksemplar; tiivalöögid ja lennurada arvutab varjutaja, protsessor seab ainult ankrud ja kella.
// kind: 0 = liblikas, 1 = jaanius (helendav täpp), 2 = lind (parves).
// INSTANCE_CUSTOM: x = faas, y = värv/suurus, z = kiirus, w = raadius (liblikal tiir, linnul koht parves).
render_mode cull_disabled, depth_draw_opaque;

uniform int kind = 0;
uniform float clock = 0.0;
uniform vec3 flock_center = vec3(0.0);   // lind: parve keskpunkt (maailmas)
uniform float flock_heading = 0.0;
uniform float flock_spread = 1.0;
uniform float glow = 1.0;                 // jaanius: öö hämarus (0..1)

varying vec4 data;
varying vec2 wing_uv;

vec3 yaw(vec3 v, float a) {
	return vec3(v.x * cos(a) + v.z * sin(a), v.y, -v.x * sin(a) + v.z * cos(a));
}

void vertex() {
	data = INSTANCE_CUSTOM;
	wing_uv = UV;
	float ph = INSTANCE_CUSTOM.x * 100.0;
	vec3 v = VERTEX;
	if (kind == 0) {
		float t = clock * (0.55 + INSTANCE_CUSTOM.z * 0.5) + ph;
		float r = INSTANCE_CUSTOM.w;
		vec3 path = vec3((sin(t * 0.71) + 0.35 * sin(t * 1.93)) * r, 0.55 + 0.35 * sin(t * 1.31) + 0.18 * sin(t * 3.7), (cos(t * 0.53) + 0.3 * sin(t * 2.21)) * r);
		vec3 d = vec3(0.71 * cos(t * 0.71) + 0.68 * cos(t * 1.93), 0.0, -0.53 * sin(t * 0.53) + 0.66 * cos(t * 2.21));
		float flap = 0.95 * sin(clock * 21.0 + ph * 3.0) + 0.35;
		v = vec3(v.x * cos(flap), abs(v.x) * sin(flap), v.z);
		// Life-size beside a walker, larger only when seen from the town view.
		vec3 centre = (MODEL_MATRIX * vec4(path, 1.0)).xyz;
		float away = distance(centre, CAMERA_POSITION_WORLD);
		VERTEX = yaw(v * mix(0.16, 1.0, smoothstep(4.0, 34.0, away)), atan(d.x, d.z)) + path;
	} else if (kind == 1) {
		float t = clock * 0.35 + ph;
		vec3 drift = vec3(sin(t * 0.9) * 1.3 + sin(t * 2.3) * 0.3, 0.6 + 0.45 * sin(t * 0.7 + 1.0), cos(t * 0.8) * 1.3 + sin(t * 1.7) * 0.3);
		// ekraani poole pööratud ruut
		vec3 cam_right = vec3(VIEW_MATRIX[0][0], VIEW_MATRIX[1][0], VIEW_MATRIX[2][0]);
		vec3 cam_up = vec3(VIEW_MATRIX[0][1], VIEW_MATRIX[1][1], VIEW_MATRIX[2][1]);
		vec3 world = (MODEL_MATRIX * vec4(drift, 1.0)).xyz + (cam_right * v.x + cam_up * v.y) * 0.16;
		VERTEX = (inverse(MODEL_MATRIX) * vec4(world, 1.0)).xyz;
	} else {
		// lind: koht parves (ankur) hingab ja keerleb, parv liigub keskpunkti järgi
		float t = clock + ph;
		vec3 slot = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
		vec3 wobble = vec3(sin(t * 0.9) * 1.6, sin(t * 1.3) * 0.9, cos(t * 0.7) * 1.6);
		vec3 place = yaw(slot * (flock_spread + 0.25 * sin(clock * 0.45 + ph)) + wobble, flock_heading);
		float beat = sin(clock * 13.0 + ph * 5.0);
		float gliding = step(0.62, fract(clock * 0.11 + INSTANCE_CUSTOM.x));
		float flap = mix(beat * 0.85, 0.12, gliding);
		v = vec3(v.x * cos(flap * abs(v.x) * 6.0), v.y + abs(v.x) * sin(flap) * 0.9, v.z);
		vec3 world = flock_center + place + yaw(v, flock_heading + 0.25 * sin(t * 0.8));
		VERTEX = (inverse(MODEL_MATRIX) * vec4(world, 1.0)).xyz;
	}
}

void fragment() {
	if (kind == 0) {
		// tiib: ümar kuju, tumedam serv ja täpp; värv eksemplari järgi
		// eestiib (suurem, ees) ja tagatiib (väiksem) annavad liblika kuju; keskel tume keha
		vec2 q = vec2(abs(wing_uv.x), wing_uv.y);
		float fore = length((q - vec2(0.52, 0.66)) * vec2(1.05, 1.75));
		float hind = length((q - vec2(0.36, 0.27)) * vec2(1.35, 1.8));
		float shape = min(fore, hind);
		if (shape > 0.46) { discard; }
		vec3 colors[5] = vec3[](vec3(0.96, 0.94, 0.86), vec3(0.98, 0.84, 0.25), vec3(0.93, 0.48, 0.14), vec3(0.42, 0.58, 0.95), vec3(0.74, 0.30, 0.24));
		vec3 base = colors[int(data.y * 4.99)];
		float edge = smoothstep(0.33, 0.45, shape);
		float spot = 1.0 - smoothstep(0.04, 0.07, length(q - vec2(0.6, 0.72)));
		float body = 1.0 - step(0.07, q.x);
		ALBEDO = mix(mix(mix(base, vec3(0.08), edge * 0.8), vec3(0.06), spot * 0.7), vec3(0.05), body);
		ROUGHNESS = 0.8;
		EMISSION = ALBEDO * 0.12;
	} else if (kind == 1) {
		float pulse = pow(max(0.0, sin(clock * (1.1 + data.z) + data.x * 40.0)), 6.0);
		float d = length(wing_uv - vec2(0.5));
		float dot_ = (1.0 - smoothstep(0.0, 0.5, d));
		if (dot_ * pulse * glow < 0.02) { discard; }
		ALBEDO = vec3(0.0);
		EMISSION = vec3(0.75, 1.0, 0.35) * dot_ * pulse * glow * 4.0;
	} else {
		ALBEDO = vec3(0.07, 0.07, 0.08);
		ROUGHNESS = 0.9;
	}
}
