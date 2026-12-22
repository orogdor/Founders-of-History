extends SceneTree
## Numeric/sanitization stress across eligible cuts and worst-case visuals.
## Validity, reuse and LOD are correctness checks. Report cloud timings as
## directional debugging data (not Windows or Android FPS claims).
const Rules = preload("res://scripts/wardrobe_issue.gd")
const Helm = Rules.HelmetFront
const Armor = Rules.ArmourForge
const Tailor = preload("res://scripts/tailor_outfits.gd")
const Humans = preload("res://scripts/human_factory.gd")

var checks:=0
var failures:=0
var t_near_helm:=PackedInt32Array()
var t_far_helm:=PackedInt32Array()
var t_near_body:=PackedInt32Array()
var t_far_body:=PackedInt32Array()
var perf:=PackedInt64Array()

func _initialize() -> void:
	# These cuts dress the Renaissance and later, and the earlier look when the new wardrobe is switched off.
	load("res://scripts/attire.gd").enabled=false
	run.call_deferred()
func check(ok: bool, label: String) -> void:
	checks+=1
	if not ok:
		failures+=1
		printerr("FAIL ",label)
func inspect_mesh(mesh: ArrayMesh, name: String, near_counts: PackedInt32Array, far_counts: PackedInt32Array) -> void:
	check(mesh!=null and mesh.get_surface_count()==1,name+" has a single fitted draw surface")
	if mesh==null or mesh.get_surface_count()!=1:return
	var arr:=mesh.surface_get_arrays(0)
	var points: PackedVector3Array=arr[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array=arr[Mesh.ARRAY_NORMAL]
	var indices: PackedInt32Array=arr[Mesh.ARRAY_INDEX]
	var weights: PackedFloat32Array=arr[Mesh.ARRAY_WEIGHTS]
	var bounds:=mesh.get_aabb()
	check(bounds.size.x>.01 and bounds.size.y>.01 and bounds.size.z>.01 and bounds.size.length()<3.,name+" model fits the unit scale")
	var good_points:=true
	var good_weights:=true
	var max_error:=0.
	var good_indices:=true
	for i: int in points.size():
		if not points[i].is_finite() or not normals[i].is_finite():good_points=false
		if not weights.is_empty():
			var base:=i*4
			var delta:=absf(weights[base]+weights[base+1]+weights[base+2]+weights[base+3]-1.)
			max_error=maxf(max_error,delta)
			if delta>.00012:good_weights=false
	for i: int in indices:
		if i<0 or i>=points.size():good_indices=false
	check(good_points and good_weights and good_indices,name+" vertices, skin weights and indices are finite/bounded; "+str([good_points,good_weights,good_indices,max_error]))
	near_counts.append(indices.size()/3)
	var lods: Variant=RenderingServer.mesh_get_surface(mesh.get_rid(),0).get("lods",[])
	var bytes:=PackedByteArray()
	if lods is Array and not lods.is_empty():
		for v: Variant in lods:
			if v is Dictionary and v.get("index_data") is PackedByteArray:bytes=v.index_data
			elif v is PackedByteArray:bytes=v
	var count:=bytes.size()/(2 if points.size()<=65535 else 4)/3
	if count==0:count=int(mesh.get_meta("helmet_far_faces",mesh.get_meta("forge_far_faces",0)))
	if count>0:
		far_counts.append(count)
		check(count<near_counts[-1],name+" simplified index buffer not duplicated")
	else:
		check(lods is Array and not lods.is_empty(),name+" has a hardware LOD level")

func peak(values: PackedInt32Array) -> int:
	var result:=0
	for v: int in values:result=maxi(result,v)
	return result

func run() -> void:
	Tailor.data()
	var unit:=Humans.create("man",3,"",1,0,"man_at_arms","standard","standard",{"head":"mil_great_helm","body":"mil_plate_cuirass"})
	root.add_child(unit)
	var layer:=unit.find_child("Tailor_mil_plate_cuirass",true,false) as MeshInstance3D
	check(layer!=null and layer.skin!=null,"real campaign rig available for stress")
	var rig: Skin=layer.skin if layer!=null else null
	var rng:=RandomNumberGenerator.new()
	rng.seed=40100007
	for cut: String in Helm.FORMS:
		var options:=Helm.options(cut)
		for form: String in options:
			for i in 3:
				var controls: Dictionary={
					"height":0 if i==0 else (100 if i==2 else rng.randi_range(0,100)),
					"width":100 if i!=0 else -300,
					"neck":rng.randi_range(0,100),"sweep":rng.randi_range(0,100),
					"opening":rng.randi_range(0,100),"v_opening":rng.randi_range(0,100),
					"eye_level":rng.randi_range(0,100),"tilt":rng.randi_range(0,100),"spacing":rng.randi_range(0,100),
					"rounding":rng.randi_range(0,100),"size":rng.randi_range(0,100),"angle":rng.randi_range(0,100),
					"side_layout":["left","pair","right"][i],"ornament_shift":rng.randi_range(0,100),
					"crown":Helm.crowns(cut)[i%Helm.crowns(cut).size()],"ornament":"brush","sides":Helm.MYTHIC[(i+2)%Helm.MYTHIC.size()],
					"unknown":true,
				}
				var clean:=Helm.clean(cut,form,controls)
				check(not clean.has("unknown") and int(clean.width)>=0,"helmet scrubbed values")
				var when:=Time.get_ticks_usec()
				var mesh:=Helm.build(cut,form,0,clean)
				perf.append(Time.get_ticks_usec()-when)
				inspect_mesh(mesh,cut+" "+form,t_near_helm,t_far_helm)
				var tint:=clean.duplicate(true);tint.polish=0;tint.metal_tone="warm"
				check(Helm.build(cut,form,0,tint)==mesh,"paint shares the geometry")
	for cut: String in Armor.MATERIAL:
		for i in 12:
			var controls:=Armor.defaults(cut)
			for k: String in Armor.ranges(cut):
				var r: Array=Armor.ranges(cut)[k]
				controls[k]=0 if i==0 else (r[1] if i==11 else rng.randi_range(r[0],r[1]))
			var styles:=Armor.chest_styles(cut)
			controls.chest_style=styles[i%styles.size()]
			var shoulders:=Armor.shoulder_shapes(cut)
			var hems:=Armor.hem_shapes(cut)
			controls.left_shape=shoulders[i%shoulders.size()]
			controls.right_shape=shoulders[(i+2)%shoulders.size()]
			controls.hem_shape=hems[i%hems.size()]
			controls.mirror=i%2==0
			controls.mythic=i%3==0
			var clean:=Armor.clean(cut,controls)
			check(clean.mirror==controls.mirror and (not clean.mirror or clean.left_width==clean.right_width),"mirror is real and opt-in per pose")
			var when:=Time.get_ticks_usec()
			var mesh:=Armor.build(cut,clean,rig)
			perf.append(Time.get_ticks_usec()-when)
			inspect_mesh(mesh,cut,t_near_body,t_far_body)
			var tint:=clean.duplicate(true);tint.polish=0 if clean.polish>49 else 100
			check(Armor.build(cut,tint,rig)==mesh,"body paint shares the geometry")
	check(Helm.meshes.size()<=Helm.CACHE_LIMIT and Armor.forms.size()<=Armor.FORM_LIMIT,"continuous sliders don't grow unbounded caches")
	check(not Rules.clean("bronze_axeman",{"head":"mil_iron_riveted_helm"}).has("head"),"Iron cut cannot enter Bronze Age")
	check(Rules.clean("infantry",{"head":"mil_spangenhelm"}).head=="mil_negau_bronze","older Iron Age orders remain stable")
	check(Rules.clean("infantry",{"head":"mil_iron_riveted_helm"}).head=="mil_iron_riveted_helm","Iron Age can author actual iron headwear without unlocking steel")
	perf.sort()
	if not perf.is_empty():
		print("CLOUD_DEBUG procedural mesh cold median_us=",perf[perf.size()/2]," p95_us=",perf[roundi((perf.size()-1)*.95)])
	print("PRECISION_LIMITS checks=",checks," failures=",failures," peak faces helmet=",peak(t_near_helm),"/",peak(t_far_helm)," body=",peak(t_near_body),"/",peak(t_far_body))
	unit.free()
	quit(1 if failures>0 else 0)
