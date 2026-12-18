extends RefCounted
## Movement layer for many characters: each step counts characters per crowd cell,
## walks every character along its path (slowed by crowding) and records residents
## that stand next to a monster. Integer maths only, so the Vulkan compute version
## and the processor version give the same result on every machine.
##
## Data (all PackedInt32Array, centimetres):
##   points   x, z per path point, `path_points` points per path
##   seglen   length of every path segment
##   pos      x, z per character
##   state    path, segment, distance along segment, speed * 2 + kind (0 resident, 1 monster)
## Arrivals pick the next path inside the same group of `paths_per_group` paths.
##
## Backends: "gpu" (Vulkan compute, verified against the processor at start),
## "cpu" (packed arrays on one thread). `use_gpu` picks the GPU when it exists
## and agrees with the processor; otherwise the processor runs.

const SHADER := """
#version 450
layout(local_size_x = 64) in;
layout(set = 0, binding = 0, std430) restrict buffer Pos { int pos[]; };
layout(set = 0, binding = 1, std430) restrict buffer State { int st[]; };
layout(set = 0, binding = 2, std430) restrict readonly buffer Pts { int pts[]; };
layout(set = 0, binding = 3, std430) restrict readonly buffer Len { int seglen[]; };
layout(set = 0, binding = 4, std430) restrict buffer Cnt { int cnt[]; };
layout(set = 0, binding = 5, std430) restrict buffer Mon { int mon[]; };
layout(set = 0, binding = 6, std430) restrict buffer Contacts { int contacts[]; };
layout(set = 0, binding = 7, std430) restrict buffer Events { int ev[]; };
layout(push_constant, std430) uniform Params { int phase; int n; int step; int gw; int gh; int cell; int points; int per_group; int pad0; int pad1; int pad2; int pad3; } pc;
void main() {
	int i = int(gl_GlobalInvocationID.x);
	if (pc.phase == 0) {
		if (i < pc.gw * pc.gh) { cnt[i] = 0; mon[i] = 0; }
		if (i == 0) { ev[0] = 0; }
		return;
	}
	if (i >= pc.n) return;
	int x = pos[i * 2];
	int z = pos[i * 2 + 1];
	int cx = clamp(x / pc.cell, 0, pc.gw - 1);
	int cz = clamp(z / pc.cell, 0, pc.gh - 1);
	int kind = st[i * 4 + 3] & 1;
	if (pc.phase == 1) {
		atomicAdd(cnt[cz * pc.gw + cx], 1);
		if (kind == 1) atomicAdd(mon[cz * pc.gw + cx], 1);
		return;
	}
	if (kind == 0) {
		int near = 0;
		for (int dz = -1; dz <= 1; dz++) for (int dx = -1; dx <= 1; dx++) {
			int nx = cx + dx; int nz = cz + dz;
			if (nx >= 0 && nz >= 0 && nx < pc.gw && nz < pc.gh) near += mon[nz * pc.gw + nx];
		}
		if (near > 0) { contacts[i] += 1; atomicAdd(ev[0], 1); }
	}
	int crowd = cnt[cz * pc.gw + cx];
	int left = (st[i * 4 + 3] >> 1) * 4 / (3 + crowd);
	int p = st[i * 4];
	int seg = st[i * 4 + 1];
	int along = st[i * 4 + 2];
	int segs = pc.points - 1;
	while (left > 0 && seg < segs) {
		int rem = seglen[p * segs + seg] - along;
		if (left >= rem) { left -= rem; seg += 1; along = 0; }
		else { along += left; left = 0; }
	}
	if (seg >= segs) {
		atomicAdd(ev[1], 1);
		int group = p / pc.per_group;
		p = group * pc.per_group + (((p % pc.per_group) * 31 + i + pc.step) % pc.per_group);
		seg = 0; along = 0;
	}
	int a = (p * pc.points + seg) * 2;
	int len = seglen[p * segs + seg];
	int dxp = pts[a + 2] - pts[a];
	int dzp = pts[a + 3] - pts[a + 1];
	pos[i * 2] = pts[a] + sign(dxp) * (abs(dxp) * along / len);
	pos[i * 2 + 1] = pts[a + 1] + sign(dzp) * (abs(dzp) * along / len);
	st[i * 4] = p; st[i * 4 + 1] = seg; st[i * 4 + 2] = along;
}
"""

var path_points := 32
var paths_per_group := 64
var cell_cm := 400
var gw := 1
var gh := 1
var n := 0
var step_index := 0
var backend := "cpu"
var points := PackedInt32Array()
var seglen := PackedInt32Array()
var pos := PackedInt32Array()
var state := PackedInt32Array()
var contacts := PackedInt32Array()
var arrivals := 0
var cnt := PackedInt32Array()
var mon := PackedInt32Array()

var rd: RenderingDevice
var shader: RID
var pipeline: RID
var uniform_set: RID
var buffers: Array[RID] = []
var gpu_dirty := false   # GPU holds newer positions than the arrays

func setup(p_points: PackedInt32Array, p_seglen: PackedInt32Array, p_pos: PackedInt32Array, p_state: PackedInt32Array, world_cm: Vector2i, p_path_points := 32, p_paths_per_group := 64, p_cell_cm := 400) -> void:
	points = p_points; seglen = p_seglen; pos = p_pos.duplicate(); state = p_state.duplicate()
	path_points = p_path_points; paths_per_group = p_paths_per_group; cell_cm = p_cell_cm
	n = pos.size() / 2
	gw = world_cm.x / cell_cm + 1
	gh = world_cm.y / cell_cm + 1
	contacts = PackedInt32Array(); contacts.resize(n)
	cnt = PackedInt32Array(); cnt.resize(gw * gh)
	mon = PackedInt32Array(); mon.resize(gw * gh)
	arrivals = 0; step_index = 0; backend = "cpu"

## Tries the GPU: compiles the shader, runs `check_steps` steps on both backends
## from the current state and keeps the GPU only when every value matches.
func use_gpu(check_steps := 8) -> String:
	if not gpu_start():
		return "cpu (no Vulkan compute device)"
	var saved := [pos.duplicate(), state.duplicate(), contacts.duplicate(), arrivals, step_index]
	for s in check_steps: cpu_step()
	var expect := [pos.duplicate(), state.duplicate(), contacts.duplicate(), arrivals]
	pos = saved[0]; state = saved[1]; contacts = saved[2]; arrivals = saved[3]; step_index = saved[4]
	gpu_upload()
	backend = "gpu"
	step(check_steps)
	sync_from_gpu()
	if pos == expect[0] and state == expect[1] and contacts == expect[2] and arrivals == expect[3]:
		pos = saved[0]; state = saved[1]; contacts = saved[2]; arrivals = saved[3]; step_index = saved[4]
		gpu_upload()
		return "gpu (%s, verified)" % rd.get_device_name()
	pos = saved[0]; state = saved[1]; contacts = saved[2]; arrivals = saved[3]; step_index = saved[4]
	free_gpu()
	return "cpu (GPU result differed from the processor)"

func step(count := 1) -> void:
	if backend == "gpu":
		gpu_steps(count)
	else:
		for s in count: cpu_step()

## Arrays are current after this (one GPU readback when the GPU ran).
func sync_from_gpu() -> void:
	if backend != "gpu" or not gpu_dirty: return
	pos = rd.buffer_get_data(buffers[0]).to_int32_array()
	state = rd.buffer_get_data(buffers[1]).to_int32_array()
	contacts = rd.buffer_get_data(buffers[6]).to_int32_array()
	arrivals = rd.buffer_get_data(buffers[7]).to_int32_array()[1]
	gpu_dirty = false

func free_gpu() -> void:
	backend = "cpu"
	gpu_dirty = false
	if rd == null: return
	if uniform_set.is_valid(): rd.free_rid(uniform_set)
	if pipeline.is_valid(): rd.free_rid(pipeline)
	if shader.is_valid(): rd.free_rid(shader)
	uniform_set = RID()
	pipeline = RID()
	shader = RID()
	for b in buffers: rd.free_rid(b)
	buffers.clear()
	rd.free()
	rd = null

# ---------------------------------------------------------------- processor
func cpu_step() -> void:
	cnt.fill(0)
	mon.fill(0)
	for i in n:
		var cell := clampi(pos[i * 2 + 1] / cell_cm, 0, gh - 1) * gw + clampi(pos[i * 2] / cell_cm, 0, gw - 1)
		cnt[cell] += 1
		if state[i * 4 + 3] & 1 == 1:
			mon[cell] += 1
	var segs := path_points - 1
	for i in n:
		var cx := clampi(pos[i * 2] / cell_cm, 0, gw - 1)
		var cz := clampi(pos[i * 2 + 1] / cell_cm, 0, gh - 1)
		if state[i * 4 + 3] & 1 == 0:
			var near := 0
			for dz in range(-1, 2):
				for dx in range(-1, 2):
					var nx := cx + dx
					var nz := cz + dz
					if nx >= 0 and nz >= 0 and nx < gw and nz < gh:
						near += mon[nz * gw + nx]
			if near > 0:
				contacts[i] += 1
		var left := (state[i * 4 + 3] >> 1) * 4 / (3 + cnt[cz * gw + cx])
		var p := state[i * 4]
		var seg := state[i * 4 + 1]
		var along := state[i * 4 + 2]
		while left > 0 and seg < segs:
			var rem := seglen[p * segs + seg] - along
			if left >= rem:
				left -= rem; seg += 1; along = 0
			else:
				along += left; left = 0
		if seg >= segs:
			arrivals += 1
			p = (p / paths_per_group) * paths_per_group + (((p % paths_per_group) * 31 + i + step_index) % paths_per_group)
			seg = 0; along = 0
		var a := (p * path_points + seg) * 2
		var length := seglen[p * segs + seg]
		var dxp := points[a + 2] - points[a]
		var dzp := points[a + 3] - points[a + 1]
		pos[i * 2] = points[a] + signi(dxp) * (absi(dxp) * along / length)
		pos[i * 2 + 1] = points[a + 1] + signi(dzp) * (absi(dzp) * along / length)
		state[i * 4] = p; state[i * 4 + 1] = seg; state[i * 4 + 2] = along
	step_index += 1

# ---------------------------------------------------------------- Vulkan compute
func gpu_start() -> bool:
	if rd != null: return true
	var sizes := [n * 2, n * 4, points.size(), seglen.size(), gw * gh, gw * gh, n, 4]
	if not create_compute(SHADER, sizes): return false
	rd.buffer_update(buffers[2], 0, points.size() * 4, points.to_byte_array())
	rd.buffer_update(buffers[3], 0, seglen.size() * 4, seglen.to_byte_array())
	return true

## Shared by the closed-loop stress test and finite routes in the campaign.
func create_compute(kernel: String, sizes: Array) -> bool:
	if DisplayServer.get_name() == "headless" or RenderingServer.get_current_rendering_driver_name() != "vulkan": return false
	rd = RenderingServer.create_local_rendering_device()
	if rd == null: return false
	var source := RDShaderSource.new()
	source.language = RenderingDevice.SHADER_LANGUAGE_GLSL
	source.source_compute = kernel
	var spirv := rd.shader_compile_spirv_from_source(source)
	if spirv.compile_error_compute != "":
		push_warning("Movement layer shader: " + spirv.compile_error_compute)
		rd.free(); rd = null
		return false
	shader = rd.shader_create_from_spirv(spirv)
	if not shader.is_valid():
		free_gpu()
		return false
	pipeline = rd.compute_pipeline_create(shader)
	if not pipeline.is_valid():
		free_gpu()
		return false
	var uniforms: Array[RDUniform] = []
	for b in sizes.size():
		var bytes := PackedByteArray(); bytes.resize(maxi(4, int(sizes[b]) * 4))
		var buffer := rd.storage_buffer_create(bytes.size(), bytes)
		if not buffer.is_valid():
			free_gpu()
			return false
		buffers.append(buffer)
		var u := RDUniform.new()
		u.uniform_type = RenderingDevice.UNIFORM_TYPE_STORAGE_BUFFER
		u.binding = b
		u.add_id(buffer)
		uniforms.append(u)
	uniform_set = rd.uniform_set_create(uniforms, shader, 0)
	if not uniform_set.is_valid():
		free_gpu()
		return false
	return true

func gpu_upload() -> void:
	rd.buffer_update(buffers[0], 0, pos.size() * 4, pos.to_byte_array())
	rd.buffer_update(buffers[1], 0, state.size() * 4, state.to_byte_array())
	rd.buffer_update(buffers[6], 0, contacts.size() * 4, contacts.to_byte_array())
	var ev := PackedInt32Array([0, arrivals, 0, 0])
	rd.buffer_update(buffers[7], 0, 16, ev.to_byte_array())
	gpu_dirty = false

func gpu_steps(count: int) -> void:
	var list := rd.compute_list_begin()
	rd.compute_list_bind_compute_pipeline(list, pipeline)
	rd.compute_list_bind_uniform_set(list, uniform_set, 0)
	for s in count:
		for phase in 3:
			var bytes := PackedInt32Array([phase, n, step_index, gw, gh, cell_cm, path_points, paths_per_group, 0, 0, 0, 0]).to_byte_array()
			rd.compute_list_set_push_constant(list, bytes, bytes.size())
			var items := gw * gh if phase == 0 else n
			rd.compute_list_dispatch(list, (items + 63) / 64, 1, 1)
			rd.compute_list_add_barrier(list)
		step_index += 1
	rd.compute_list_end()
	rd.submit()
	rd.sync()
	gpu_dirty = true

## Residents that met a monster during the last GPU step (no full readback).
func last_step_contacts() -> int:
	if backend == "gpu":
		return rd.buffer_get_data(buffers[7], 0, 16).to_int32_array()[0]
	return -1
