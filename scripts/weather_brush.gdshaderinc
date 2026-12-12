// Low-frequency clumps for pooled water and settled snow. Absolute positions
// keep the patches continuous across neighbouring meshes and camera moves.
float weather_hash(vec2 cell) {
	vec3 v = fract(vec3(cell.xyx) * vec3(0.1031,0.1030,0.0973));
	v += dot(v, v.yzx + 33.33);
	return fract((v.x + v.y) * v.z);
}

float weather_patch(vec2 p) {
	vec2 cell = floor(p);
	vec2 blend = fract(p);
	blend *= blend * (3.0 - 2.0 * blend);
	return mix(mix(weather_hash(cell), weather_hash(cell + vec2(1.,0.)), blend.x),
	           mix(weather_hash(cell + vec2(0.,1.)), weather_hash(cell + 1.), blend.x), blend.y);
}
