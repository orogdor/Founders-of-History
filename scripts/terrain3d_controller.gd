extends Node3D

const Surface = preload("res://scripts/terrain_surface.gd")

var host: Node3D
var enabled := false
var worker: Thread
var focus := Node3D.new()
var pending: Dictionary = {}
var world: Dictionary = {}
var detail: Dictionary = {}
var failed_parent: Node3D

func _ready() -> void:
	add_child(focus)
	set_process(false)

func set_enabled(value: bool) -> void:
	if value == enabled:
		return
	enabled = value
	failed_parent = null
	if not enabled:
		pending.clear()
		restore(world)
		restore(detail)
		world.clear()
		detail.clear()
	set_process(enabled or worker != null)

func release_detail() -> void:
	if not pending.is_empty() and not pending.job.campaign:
		pending.clear()
	restore(detail)
	detail.clear()

func _process(_delta: float) -> void:
	if is_instance_valid(host.camera) and is_instance_valid(host.fpv_walker) and host.fpv_walker.active:
		focus.global_position = host.camera.global_position
	else:
		focus.global_position = host.camera_target
	if not world.is_empty() and not is_instance_valid(world.parent):
		world.clear()
	if not detail.is_empty() and (not is_instance_valid(detail.parent) or detail.parent != host.detail_root or not host.detail_mode):
		release_detail()
	if worker != null:
		if worker.is_alive():
			return
		var images: Dictionary = worker.wait_to_finish()
		worker = null
		if enabled and not pending.is_empty():
			finish_pending(images)
		pending.clear()
	if not enabled:
		set_process(false)
		return
	if host.battle_view != null or not is_instance_valid(host.camera):
		return
	if host.detail_mode and is_instance_valid(host.detail_root):
		if detail.is_empty() and host.detail_root != failed_parent:
			var ring := host.detail_root.get_node_or_null("NeighborTiles") as Node3D
			if ring == null or not ring.pending_ground.is_empty():
				return
			var coords: Vector2i = ring.center_tile
			start_job(host.detail_root, Surface.detail_job(host.detail_root, coords, host))
	elif world.is_empty() and Surface.ready_ground(host.terrain, true) and host.terrain != failed_parent:
		var grid_bounds := Vector2i(host.Grid.COLS, host.Grid.ROWS)
		var center := Vector2(host.Grid.WORLD_CENTER_X, host.Grid.WORLD_CENTER_Z)
		start_job(host.terrain, Surface.world_job(host.terrain.mesh, grid_bounds, center))

func start_job(parent: Node3D, job: Dictionary) -> void:
	if job.is_empty():
		return
	pending = {"parent":weakref(parent), "job":job}
	worker = Thread.new()
	if worker.start(Surface.rasterize.bind(job), Thread.PRIORITY_LOW) != OK:
		worker = null
		pending.clear()
		failed_parent = parent

func finish_pending(images: Dictionary) -> void:
	var parent := pending.parent.get_ref() as Node3D
	var job: Dictionary = pending.job
	if parent == null or parent.is_queued_for_deletion():
		return
	if host.battle_view != null or job.campaign == host.detail_mode or not is_instance_valid(host.camera):
		return
	if parent != (host.terrain if job.campaign else host.detail_root):
		return
	var original: ShaderMaterial
	if job.campaign:
		original = parent.get_surface_override_material(0) as ShaderMaterial
		if original == null:
			failed_parent = parent
			return
	var surface := Surface.display(parent, host.camera, focus, job, images)
	if surface == null:
		failed_parent = parent
		push_warning("Terrain3D unavailable, keeping the original ground.")
		return
	if job.campaign:
		preload("res://scripts/atlas_ground.gd").bind_clipmap(original,surface.material)
		world = {"parent":parent, "surface":surface, "material":original, "campaign":true}
	else:
		var grounds: Array[WeakRef] = []
		for item in job.meshes:
			var ground := item.original.get_ref() as MeshInstance3D
			if ground != null:
				ground.hide()
				grounds.append(item.original)
		detail = {"parent":parent, "surface":surface, "grounds":grounds, "campaign":false}

func restore(view: Dictionary) -> void:
	if view.is_empty():
		return
	if is_instance_valid(view.surface):
		view.surface.hide()
		view.surface.queue_free()
	if view.campaign:
		view.material.remove_meta("atlas_clipmap")
		view.material.set_shader_parameter("clipmap_active",false)
		return
	for ref: WeakRef in view.grounds:
		var ground := ref.get_ref() as MeshInstance3D
		if ground != null:
			ground.show()

func _exit_tree() -> void:
	if worker != null:
		worker.wait_to_finish()
