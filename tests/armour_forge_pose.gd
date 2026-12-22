extends SceneTree
## Exercise the same dressed scene used by the battle presentation, as
## well as the static fitting-room prop. With a display, -- <dir> outputs
## real unit poses for checking sleeve, waist and hem clearance.
const Forge=preload("res://scripts/armour_forge.gd")
const Preview=preload("res://scripts/wardrobe_preview.gd")
const Profiles=preload("res://scripts/forge_profiles.gd")
const Tailor=preload("res://scripts/tailor_outfits.gd")
const Factory=preload("res://scripts/battle_view.gd")
const Humans=preload("res://scripts/human_factory.gd")
const Fitting=preload("res://scripts/equipment_fitting.gd")
const Rules=preload("res://scripts/wardrobe_issue.gd")
const BODY:="mil_plate_cuirass"
const KIND:="man_at_arms"
var stage:=Preview.new()
var checks:=0
var failures:=0
var out:=""

func _initialize() -> void:
	# This checks the workshop and cuts of the later ages; the new ones are in heritage_attire.gd.
	load("res://scripts/attire.gd").enabled=false
	run.call_deferred()

func check(ok: bool,reason: String) -> void:
	checks+=1
	if not ok:
		failures+=1
		printerr("FAIL: ",reason)

func capture(name: String,angle: float=.21) -> void:
	if out.is_empty():return
	stage.pivot.rotation.y=angle
	stage.frame()
	for i: int in 3:await process_frame
	await RenderingServer.frame_post_draw
	var picture: Image=stage.get_child(0).get_texture().get_image()
	check(picture.get_pixel(4,4).v>.035,"ready viewport "+name)
	check(picture.save_png(out.path_join(name+".png"))==OK,"saved "+name)
	print("Armour pose: ",name)

# Check the actual transformed panel vertices against the front of the
# transformed hem, not just undeformed bounds or artist-set metadata.
func drape_check(data: Array,posed: PackedVector3Array,label: String) -> void:
	var vertices: PackedVector3Array=data[Mesh.ARRAY_VERTEX]
	var zones: PackedColorArray=data[Mesh.ARRAY_COLOR]
	var ix: PackedInt32Array=data[Mesh.ARRAY_INDEX]
	var cloth:=PackedVector3Array()
	var hits:=0
	var min_gap:=INF
	for i: int in vertices.size():
		if roundi(zones[i].r*16)==Forge.Form.SASH and vertices[i].y<1.005:
			cloth.append(posed[i])
	for j: int in range(0,ix.size(),3):
		var zone:=roundi(zones[ix[j]].r*16)
		if zone not in [Forge.Form.HEM,Forge.Form.RIM,Forge.Form.SHADE]:continue
		if vertices[ix[j]].y>=1.047 or vertices[ix[j]].z<.065:continue
		var a:=posed[ix[j]]
		var b:=posed[ix[j+1]]
		var c:=posed[ix[j+2]]
		for q: Vector3 in cloth:
			if q.x<minf(a.x,minf(b.x,c.x)) or q.x>maxf(a.x,maxf(b.x,c.x)):continue
			if q.y<minf(a.y,minf(b.y,c.y)) or q.y>maxf(a.y,maxf(b.y,c.y)):continue
			var h: Variant=Geometry3D.ray_intersects_triangle(q+Vector3.BACK,Vector3.FORWARD,a,b,c)
			if h is Vector3:
				hits+=1
				min_gap=minf(min_gap,q.z-h.z)
	check(not cloth.is_empty(),label+" visible front-panel rows")
	check(hits>0 and min_gap>.0002,label+" front panel remains over hem, samples="+str(hits)+" clearance="+str(min_gap))

func skin_check(scene: Node3D,shell: MeshInstance3D,detail: Dictionary,label: String) -> void:
	var skin: Skin=shell.skin
	var skeleton:=shell.get_node(shell.skeleton) as Skeleton3D
	skeleton.force_update_all_bone_transforms()
	var binds: Array[Transform3D]=[]
	for i: int in skin.get_bind_count():
		var id:=skeleton.find_bone(skin.get_bind_name(i))
		binds.append(skeleton.get_bone_global_pose(id)*skin.get_bind_pose(i) if id>=0 else Transform3D.IDENTITY)
	var data:=shell.mesh.surface_get_arrays(0)
	var pos: PackedVector3Array=data[Mesh.ARRAY_VERTEX]
	var bones: PackedInt32Array=data[Mesh.ARRAY_BONES]
	var weights: PackedFloat32Array=data[Mesh.ARRAY_WEIGHTS]
	var zone: PackedColorArray=data[Mesh.ARRAY_COLOR]
	var points:=Forge.handles(BODY,detail,scene.get_meta("soldier_human"))
	var closest: Dictionary={}
	for key: String in points:closest[key]=INF
	var good:=true
	var sample:=PackedVector3Array()
	var posed:=PackedVector3Array()
	for i: int in pos.size():
		var point:=Vector3.ZERO
		for j: int in 4:
			var k:=i*4+j
			point+=weights[k]*(binds[bones[k]]*pos[i])
		posed.append(point)
		if not point.is_finite() or point.length()>2.4:good=false
		for key: String in points:closest[key]=minf(closest[key],point.distance_to(points[key]))
		if roundi(zone[i].r*16)==0 and absf(pos[i].x)<.0001 and pos[i].z>0.:sample.append(point)
	if detail.drape_style!="none" and detail.hem_count>0:drape_check(data,posed,label)
	check(good,label+" all posed vertices remain finite and within character bounds")
	for key: String in closest:
		check(closest[key]<.002,label+" handle on deformed surface "+key+" gap="+str(closest[key]))
	if OS.get_cmdline_user_args().has("diagnostic"):
		print(label," front seam ",sample," distances ",closest)

func sample_soldier(factory: Factory,style: String,measure: int) -> void:
	var design:=Profiles.armour({"head":"mil_great_helm"},BODY,style if style in Profiles.ARMOURS else "wide")
	var detail: Dictionary=design.armour_forge
	detail.cloth_tint="forest"
	detail.mythic=style=="wide"
	if style=="asym":
		detail.left_shape="square";detail.right_shape="leaf";detail.hem_shape="tabs"
	if style=="wrap":
		detail.merge({"chest_style":"crosswrap","left_shape":"mantle","collar_style":"shawl","buckle_style":"lozenge",
			"border_style":"braid","left_count":1,"drape_style":"banner","drape_length":100,"hem_shape":"rider"},true)
	if style=="chevron":
		detail.merge({"chest_style":"chevron","left_shape":"crested","collar_style":"gorget","buckle_style":"round",
			"border_style":"frets","left_count":3,"drape_style":"kite","drape_length":35,"hem_shape":"pennon"},true)
	if style=="regalia":
		detail.merge({"chest_style":"ribbed","left_shape":"gryphon","collar_style":"fan","buckle_style":"rose",
			"border_style":"runes","mythic":true,"left_count":2,"drape_style":"twin","drape_length":48,"hem_shape":"pointed"},true)
	if style=="jack":
		detail.merge({"chest_style":"brigandine","left_shape":"square","collar_style":"rolled","buckle_style":"lozenge",
			"border_style":"vine","left_count":2,"drape_style":"fork","drape_length":65,"hem_shape":"rider"},true)
	if measure>=0:
		var ranges:=Forge.ranges(BODY)
		for key: String in ranges:detail[key]=ranges[key][measure]
		detail.chest_style="lamellar" if measure>0 else "smooth"
		detail.mythic=false
		detail.left_shape="wing";detail.hem_shape="pointed"
		if measure==1:
			detail.left_shape="gryphon"
			detail.collar_style="fan"
			detail.buckle_style="rose"
			detail.drape_style="twin"
			detail.mythic=true
	var kit:=Rules.clean(KIND,design)
	var info:=factory.soldier_scene(KIND,0)
	var unit: Node3D=info.scene.instantiate()
	unit.scale=Vector3.ONE*info.scale
	stage.pivot.add_child(unit)
	var player:=unit.find_child("AnimationPlayer",true,false) as AnimationPlayer
	var built:=Humans.dress_soldier(unit,KIND,0,71,info.scale,"standard","standard",kit)
	check(built,"real dressed soldier")
	var shell:=unit.find_child("ArmourForge",true,false) as MeshInstance3D
	check(shell!=null and shell.skin!=null,"battle skinned precision shell")
	if shell==null or not built:
		unit.free()
		return
	var cached:=shell.mesh
	var tag:=style if measure<0 else "limits"+str(measure)
	for action: String in ["idle","walk"]:
		unit.set_meta("soldier_anim",action)
		if player!=null and player.has_animation(action):
			player.callback_mode_process=AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
			player.play(action)
			player.seek(.31,true)
			var original: Skeleton3D=unit.get_meta("soldier_source")
			original.force_update_all_bone_transforms()
		Humans.follow_soldier(unit,.23,.17)
		skin_check(unit,shell,kit.armour_forge,tag+action)
		check(shell.mesh==cached,"animation reuses cached mesh")
		await capture(tag+action)
		if action=="walk" and style=="wide" and measure<0:await capture("wide_back",2.69)
	# Start each clip deterministically. Exercise the real follow path with
	# five distinct stride phases, including both feet forward and midstep.
	if kit.armour_forge.drape_style!="none":
		for action: String in ["walk","march","run"]:
			unit.set_meta("soldier_anim",action)
			var clip:=Humans.soldier_clip(KIND,action,0)
			var motion: AnimationPlayer=unit.get_meta("soldier_player",null)
			if motion!=null and motion.has_animation(clip):
				motion.play(clip,0.)
				motion.seek(0.,true)
			var source_player: bool=player!=null and player.has_animation(action)
			if source_player:player.play(action,0.)
			for step: int in 5:
				if source_player:
					player.seek((step+.5)*.2*player.current_animation_length,true)
					var source: Skeleton3D=unit.get_meta("soldier_source")
					source.force_update_all_bone_transforms()
				Humans.follow_soldier(unit,.19,.28)
				skin_check(unit,shell,kit.armour_forge,tag+action+str(step))
	unit.free()

func sample_stand() -> void:
	var stand:=Node3D.new()
	stage.pivot.add_child(stand)
	var wooden:=MeshInstance3D.new()
	wooden.mesh=Fitting.wooden_form()
	stand.add_child(wooden)
	var kit:=Profiles.armour({},BODY,"wide")
	kit.armour_forge.mythic=true
	kit.armour_forge.cloth_tint="forest"
	var pieces: Dictionary=Tailor.Wardrobe.military(KIND,3,Color.DIM_GRAY,"standard","standard",kit).pieces
	Fitting.add_piece(stand,pieces[BODY],3)
	var shell:=stand.find_child("ArmourForge",true,false) as MeshInstance3D
	check(shell!=null and shell.skin==null,"fitting-stand static mesh")
	await capture("stand",-.32)
	stand.free()

func run() -> void:
	Tailor.data()
	var args:=OS.get_cmdline_user_args()
	if not args.is_empty() and DisplayServer.get_name()!="headless":
		out=args[0]
		DirAccess.make_dir_recursive_absolute(out)
	root.size=Vector2i(1050,960)
	root.add_child(stage)
	stage.size=Vector2(760,848)
	stage.set_equipment_stage()
	stage.distance=2.64
	stage.forge_height=1.16
	var factory:=Factory.new()
	await sample_soldier(factory,"wide",-1)
	await sample_soldier(factory,"asym",-1)
	await sample_soldier(factory,"light",0)
	await sample_soldier(factory,"wide",1)
	for style: String in ["wrap","chevron","regalia","jack"]:await sample_soldier(factory,style,-1)
	await sample_stand()
	factory.free()
	stage.free()
	print("ARMOUR_POSE checks=",checks," failures=",failures)
	quit(1 if failures>0 else 0)
