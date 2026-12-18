extends "res://scripts/movement_layer.gd"

## Campaign routes are finite and can cross district origins (negative coordinates).
## A resident must stop at their own door. Never cycle to another person's path.
## The city owns the routes. Only a short prefix is copied into reusable buffers.
const DEFAULT_PREFERENCE := "vulkan"
const CAPACITY := 128
const LEGS := 8
const STRIDE := 4 + 2 * LEGS
const SCALE := 256
const MIN_BATCH := 8
const LIVE_SHADER := """
#version 450
layout(local_size_x = 64) in;
layout(set=0, binding=0, std430) readonly buffer InputRoutes { int path[]; };
layout(set=0, binding=1, std430) writeonly buffer Results { ivec4 result[]; };
layout(push_constant, std430) uniform Params { int count; int stride; int pad0; int pad1; } pc;
void main() {
	int i = int(gl_GlobalInvocationID.x);
	if (i >= pc.count) return;
	int a = i * pc.stride;
	ivec2 p = ivec2(path[a], path[a+1]);
	int left = path[a+2], count = path[a+3], reached = 0;
	for (; reached < count && left > 0; ++reached) {
		int j = a + 4 + reached * 2;
		ivec2 q = ivec2(path[j], path[j+1]);
		ivec2 d = q - p;
		// Long edges use the original walker. Keep products within int32.
		if (any(greaterThan(abs(d), ivec2(32767)))) { reached = -1; break; }
		int square = d.x*d.x + d.y*d.y;
		int len = int(sqrt(float(square)));
		// Correct float rounding at an integer boundary on different drivers.
		if (len > 46340 || len*len > square) --len;
		if (len < 46340 && (len+1)*(len+1) <= square) ++len;
		if (left < len) {
			p += sign(d) * (abs(d) * left / len);
			left = 0;
			break;
		}
		p = q;
		left -= len;
	}
	result[i] = ivec4(p, reached, left);
}
"""

var requests := PackedInt32Array()
var walkers: Array[Dictionary] = []
var activities: Array[String] = []
var preference := DEFAULT_PREFERENCE
var checked := false
# Measure full round trips (including readback) by group size. The measured
# choice only affects hardware selection, never the number of people simulated.
var samples := [0, 0, 0, 0]
var wins := [0, 0, 0, 0]
var gpu_walks := 0
var cpu_walks := 0

func _init() -> void:
	requests.resize(STRIDE * CAPACITY)

func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		super.free_gpu()

func enqueue(person: Dictionary, activity: String, distance: float) -> void:
	var a := walkers.size() * STRIDE
	var route: Array = person.route
	requests[a] = roundi(person.x * SCALE)
	requests[a+1] = roundi(person.z * SCALE)
	requests[a+2] = roundi(distance * SCALE)
	requests[a+3] = mini(LEGS, route.size())
	for leg in requests[a+3]:
		var waypoint: Array = route[leg]
		requests[a+4+2*leg] = roundi(waypoint[0] * SCALE)
		requests[a+5+2*leg] = roundi(waypoint[1] * SCALE)
	walkers.append(person)
	activities.append(activity)

func cpu_routes(count: int) -> PackedInt32Array:
	var result := PackedInt32Array()
	result.resize(4 * count)
	for i in count:
		var a := i * STRIDE
		var x := requests[a]
		var z := requests[a+1]
		var left := requests[a+2]
		var reached := 0
		while reached < requests[a+3] and left > 0:
			var j := a + 4 + reached * 2
			var dx := requests[j] - x
			var dz := requests[j+1] - z
			if maxi(absi(dx), absi(dz)) > 32767:
				reached = -1
				break
			var length := floori(sqrt(dx*dx + dz*dz))
			if left < length:
				x += signi(dx) * (absi(dx) * left / length)
				z += signi(dz) * (absi(dz) * left / length)
				left = 0
				break
			x += dx
			z += dz
			left -= length
			reached += 1
		result[i*4] = x
		result[i*4+1] = z
		result[i*4+2] = reached
		result[i*4+3] = left
	return result

func gpu_routes(count: int) -> PackedInt32Array:
	var data := requests.slice(0, count * STRIDE).to_byte_array()
	if rd.buffer_update(buffers[0], 0, data.size(), data) != OK:
		return PackedInt32Array()
	var list := rd.compute_list_begin()
	rd.compute_list_bind_compute_pipeline(list, pipeline)
	rd.compute_list_bind_uniform_set(list, uniform_set, 0)
	var parameters := PackedInt32Array([count, STRIDE, 0, 0]).to_byte_array()
	rd.compute_list_set_push_constant(list, parameters, parameters.size())
	rd.compute_list_dispatch(list, (count + 63) / 64, 1, 1)
	rd.compute_list_end()
	rd.submit()
	rd.sync()
	return rd.buffer_get_data(buffers[1], 0, count * 16).to_int32_array()

func solve(count: int) -> PackedInt32Array:
	var bucket := 0 if count < 16 else 1 if count < 32 else 2 if count < 64 else 3
	var compare: bool = preference == "auto" and samples[bucket] < 5
	var try_gpu: bool = preference == "vulkan" or (preference == "auto" and count >= MIN_BATCH and (compare or wins[bucket] >= 3))
	if not try_gpu or (checked and backend != "gpu"):
		cpu_walks += count
		return cpu_routes(count)
	var verify := not checked
	if verify:
		checked = true
		if not create_compute(LIVE_SHADER, [STRIDE * CAPACITY, 4 * CAPACITY]):
			cpu_walks += count
			return cpu_routes(count)
		backend = "gpu"
	var started := Time.get_ticks_usec()
	var result := gpu_routes(count)
	var elapsed := Time.get_ticks_usec() - started
	# Compare the first real batch and all calibration samples before committing.
	if verify or compare or result.size() != count * 4:
		started = Time.get_ticks_usec()
		var reference := cpu_routes(count)
		var cpu_time := Time.get_ticks_usec() - started
		if result != reference:
			push_warning("Resident movement verification or readback failed. Using CPU.")
			free_gpu()
			cpu_walks += count
			return reference
		if compare and not verify:
			samples[bucket] += 1
			if elapsed < cpu_time: wins[bucket] += 1
	gpu_walks += count
	return result
