#ifndef SCENE_PLACE
#define SCENE_PLACE
// The detail map keeps the open tile in the middle of the scene. When the camera crosses a
// border, every tile moves by 225 x 195 m in one frame. Patterns of stone, plaster, bark and
// wind belong to the ground and must not move with the scene.
global uniform vec2 founders_origin;

vec3 ground_place(vec3 scene) {
	return scene + vec3(founders_origin.x, 0.0, founders_origin.y);
}

// A random number that stays with a plant wherever its tile lies in the scene.
float plant_roll(vec2 scene) {
	const vec2 tile = vec2(225.0, 195.0);
	vec2 key = floor((scene - tile * floor(scene / tile + 0.5)) * 16.0 + 0.5);
	return fract(sin(dot(key, vec2(12.9898, 78.233))) * 43758.5453);
}
#endif
