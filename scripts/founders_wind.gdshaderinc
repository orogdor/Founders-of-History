global uniform vec4 founders_wind;

vec2 wind_at(vec2 position) {
	float gust = 0.72 + 0.22 * sin(dot(position, vec2(0.078, 0.105)) - founders_wind.w * 1.65);
	return founders_wind.xy * founders_wind.z * gust;
}

vec3 local_wind(mat4 model, vec2 wind) {
	vec3 direction = vec3(wind.x, 0.0, wind.y);
	return vec3(dot(normalize(model[0].xyz), direction), 0.0, dot(normalize(model[2].xyz), direction));
}
