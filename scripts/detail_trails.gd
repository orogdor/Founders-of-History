extends Node3D

const PeriodPath=preload("res://scripts/detail_period_path_materials.gd")
const HALF_WIDTHS := [0.0, 0.60, 0.70, 0.81, 1.22]
const DIRECTIONS:=[Vector2i(1,0),Vector2i(0,1),Vector2i(1,1),Vector2i(-1,1)]
var host: Node
var center:=Vector2i.ZERO
var clock:=0.0
var last_change: float=-1
var last_full:=0.0
var last_age:=-1

func find_nav() -> Variant:
	if host.detail_root==null:return null
	if not host.detail_inspection and center==host.player:
		if host.city_created and not host.settler_mode:return host.city_nav
		return host.local_nav
	for city in host.game.get("cities",[]):
		if int(city.c)==center.x and int(city.r)==center.y:
			var runtime: Dictionary=host.city_runtimes.get(str(int(city.id)),{})
			return runtime.get("nav")
	return null

func _process(delta: float) -> void:
	clock+=delta;last_full+=delta
	if clock<2.0:return
	clock=0
	var nav: Variant=find_nav()
	if nav==null:return
	var changed:=float(nav.trail_world.get("trailChanges",0))
	var age:=local_age()
	if changed==last_change and age==last_age and last_full<10:return
	last_change=changed;last_full=0;last_age=age;rebuild(nav,age)

static func level(value: float) -> int:
	return 4 if value>=64 else 3 if value>=30 else 2 if value>=13 else 1 if value>=4 else 0

func local_age() -> int:
	for city in host.game.get("cities",[]):
		if int(city.c)==center.x and int(city.r)==center.y:
			return clampi(int(host.game.ages[int(city.team)]),0,6)
	return 0

func rebuild(nav: RefCounted,age:=0) -> void:
	for child in get_children():child.queue_free()
	var world_offset := Vector2(center) * Vector2(225, 195)
	var height_at: Callable = host.detail_root.display_height
	var variant := PeriodPath.variant_at(center)
	var spots: Array=[]
	for key in nav.heat:
		var index:=int(key)
		if index<0 or index>=nav.mask.size():continue
		var strength: float=nav.road_strength(index);var rank:=level(strength)
		if rank==0 or nav.mask[index]==0:continue
		spots.append({"index":index,"strength":strength,"level":rank})
	spots.sort_custom(func(a,b):return float(a.strength)>float(b.strength))
	if spots.size()>4096:spots.resize(4096)
	var ranks: Dictionary={};var surfaces: Dictionary={};var counts: Dictionary={}
	for spot in spots:ranks[int(spot.index)]=int(spot.level)
	for spot in spots:
		var index:=int(spot.index);var rank:=int(spot.level);var pos: Dictionary=nav.point(index)
		if not surfaces.has(rank):
			var surface:=SurfaceTool.new();surface.begin(Mesh.PRIMITIVE_TRIANGLES);surfaces[rank]=surface
		var surface: SurfaceTool=surfaces[rank]
		var center_point := Vector2(float(pos.x), float(pos.z))
		var radius: float = HALF_WIDTHS[rank] * 0.84
		var y: float=height_at.call(center_point.x,center_point.y);var flat:=true
		for d in [Vector2(radius,0),Vector2(-radius,0),Vector2(0,radius),Vector2(0,-radius)]:
			if absf(height_at.call(center_point.x+d.x,center_point.y+d.y)-y)>0.045:flat=false;break
		if flat:
			counts[rank]=int(counts.get(rank,0))+30
			for i in 10:
				var a:=TAU*i/10.0;var b:=TAU*(i+1)/10.0
				PeriodPath.vertex(surface, center_point, y + 0.018, world_offset, 0.0, 0.0)
				PeriodPath.vertex(surface, center_point + Vector2(cos(a), sin(a)) * radius, y + 0.018, world_offset, 1.0, 0.0)
				PeriodPath.vertex(surface, center_point + Vector2(cos(b), sin(b)) * radius, y + 0.018, world_offset, 1.0, 0.0)
		for direction in DIRECTIONS:
			var other: int=nav.index(pos.x+direction.x,pos.z+direction.y)
			if not ranks.has(other):continue
			var end: Dictionary=nav.point(other)
			if not nav.clear_line(pos,end):continue
			var use_level:=mini(rank,int(ranks[other]));var target: SurfaceTool=surfaces.get(use_level)
			if target==null:
				target=SurfaceTool.new();target.begin(Mesh.PRIMITIVE_TRIANGLES);surfaces[use_level]=target
			var end_point:=Vector2(float(end.x),float(end.z));var line:=end_point-center_point
			var normal := Vector2(-line.y, line.x).normalized() * float(HALF_WIDTHS[use_level])
			counts[use_level]=int(counts.get(use_level,0))+6
			PeriodPath.ribbon(target, center_point, end_point, normal, height_at, world_offset, 0.02, 0.45 if use_level == 1 else 1.0)
	for rank in surfaces:
		if int(counts.get(rank,0))==0:continue
		var node:=MeshInstance3D.new();node.mesh=surfaces[rank].commit()
		node.material_override = PeriodPath.finish(age, int(rank), variant)
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(node)
