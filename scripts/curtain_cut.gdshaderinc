// Shared seven-metre Blender mesh. Both levels of detail receive
// the same end cuts (longitudinal correction, mitre, vertical lift).
uniform vec3 start_joint = vec3(0.);
uniform vec3 end_joint = vec3(0.);

void fit_curtain(inout vec3 point, inout vec3 normal) {
	vec3 cut = mix(start_joint, end_joint, point.x / 7. + .5);
	vec3 grad = (end_joint - start_joint) / 7.;
	point.x += cut.x + cut.y * point.z;
	point.y += cut.z;
	float nx = (normal.x - normal.y * grad.z) / max(.025, 1. + grad.x + grad.y * point.z);
	normal = normalize(vec3(nx, normal.y, normal.z - cut.y * nx));
}
