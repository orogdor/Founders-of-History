extends SceneTree
## godot --headless --path . -s tests/armorial_art.gd
## Exercise real meshes, the fitted preview and the same near/far switch as battle.
const Arsenal=preload("res://scripts/weapon_arsenal.gd")
const Shields=preload("res://scripts/armorial_shields.gd")
const Blades=preload("res://scripts/armorial_blades.gd")
const Preview=preload("res://scripts/armorial_art.gd")
const Rules=preload("res://scripts/wardrobe_issue.gd")
const Humans=preload("res://scripts/human_factory.gd")
const Motion=preload("res://scripts/human_motion.gd")
const View=preload("res://scripts/battle_view.gd")
var bad:=0
var checks:=0

func check(ok: bool,reason: String) -> void:
	checks+=1
	if not ok:
		bad+=1
		printerr("FAIL: ",reason)

func _initialize() -> void:
	# These cuts dress the Renaissance and later, and the earlier look when the new wardrobe is switched off.
	load("res://scripts/attire.gd").enabled=false
	run.call_deferred()

func tris(mesh: Mesh) -> int:
	var n:=0
	for s in mesh.get_surface_count():
		var arrays:=mesh.surface_get_arrays(s)
		n+=arrays[Mesh.ARRAY_INDEX].size() if arrays[Mesh.ARRAY_INDEX]!=null else arrays[Mesh.ARRAY_VERTEX].size()
	return int(n/3.)

func art() -> void:
	var max_board:=0
	for shape: String in Shields.SIZE:
		var mesh:=Shields.mesh_for(shape)
		check(mesh!=null and mesh==Shields.mesh_for(shape),shape+" shared board")
		check(mesh.get_surface_count()==1 and mesh.get_aabb().has_volume(),shape+" one surface")
		max_board=maxi(max_board,tris(mesh))
		var lod:=RenderingServer.mesh_get_surface(mesh.get_rid(),0)
		if not lod.is_empty():
			check(not lod.get("lods",[]).is_empty(),shape+" distant LOD")
	check(max_board<=800,"near board budget")
	check(Shields.paint("bronze_spearman",0,{}).get_shader_parameter("wood_face"),"common wood")
	check(Shields.paint("infantry",0,{}).get_shader_parameter("mark")==0,"no implicit symbol")
	check(Shields.paint("infantry",0,{"armour_mark":"wing"}).get_shader_parameter("mark")==2,"inherits armour")
	check(Shields.paint("infantry",0,{"shield_mark":"knot","armour_mark":"wing"}).get_shader_parameter("mark")==3,"independent shield")
	check(Shields.paint("infantry",0,{"shield_mark":"sun"})!=Shields.paint("infantry",1,{"shield_mark":"sun"}),"team colour")
	check(Shields.shape_for("bronze_spearman",{"shield":"heater"})=="oval","era fallback")
	check(Shields.shape_for("archer",{"shield":"round"}).is_empty(),"no new board on archer")
	check(Arsenal.static_mesh("axe_bronze","R","knot")==Arsenal.static_mesh("axe_bronze","R"),"never restyle another family")
	var max_sword:=0
	for id: String in Blades.SILHOUETTES:
		var plain:=Arsenal.static_mesh(id,"R")
		var seen: Array=[]
		for style: String in Rules.MOTIFS:
			var blade:=Arsenal.static_mesh(id,"R",style)
			check(blade!=plain and blade not in seen and blade==Arsenal.static_mesh(id,"R",style),id+"/"+style+" mesh cache")
			check(blade.get_surface_count()<=2 and blade.get_aabb().has_volume(),id+" valid mesh")
			check(Arsenal.weapon_mesh(id,false,1.,"R",style)==Arsenal.weapon_mesh(id,false,1.),id+" shared distant mesh")
			seen.append(blade)
			max_sword=maxi(max_sword,tris(blade))
		check(Arsenal.static_mesh(id,"R","unknown")==plain,id+" unknown falls back")
	check(max_sword<1600,"near blade budget")
	print("Armorial meshes: ",Shields.SIZE.size()," boards, ",Blades.SILHOUETTES.size()*Rules.MOTIFS.size()," blade finishes, max near tris ",max_board," / ",max_sword)

func fitted_preview() -> void:
	var kit:={"shield":"heater","shield_mark":"knot","sword":"sun"}
	var actor:=Humans.create("man",3,"",380,1,"man_at_arms","standard","standard",kit)
	actor.scale=Vector3.ONE*1.66
	root.add_child(actor)
	var motion:=Motion.new()
	for i in 3:
		kit.sword=Rules.MOTIFS[i]
		Preview.preview(actor,"man_at_arms",1,kit)
		motion.apply(actor,.13+i*.070,false,"")
		Preview.pose(actor)
		await process_frame
		var boards:=actor.find_children("ArmorialShield","MeshInstance3D",true,false)
		var blades:=actor.find_children("ArmorialSword","MeshInstance3D",true,false)
		check(boards.size()==1 and boards[0].mesh==Shields.mesh_for("heater"),"only one preview board")
		check(actor.find_children("ArmorialCuff","BoneAttachment3D",true,false).size()==1,"cuff follows preview")
		check(blades.size()==1 and blades[0].mesh==Arsenal.static_mesh("arming_sword","R",kit.sword),"preview updates held mesh")
	Preview.preview(actor,"scout",1,kit)
	check(actor.find_child("ArmorialShield",true,false)==null and actor.find_child("ArmorialSword",true,false)==null,"no stale props")
	actor.free()

func battle_props() -> void:
	var view:=View.new()
	var kinds:=Rules.SWORD_UNITS.duplicate()
	for kind: String in Rules.SHIELD_UNITS:
		if kind not in kinds:kinds.append(kind)
	for kind: String in kinds:
		var info: Dictionary=view.soldier_scene(kind,1)
		var samples: int=maxi(1,Arsenal.LOADOUTS[kind].melee.size())
		for seed in range(-1,samples):
			var actor: Node3D=info.scene.instantiate()
			actor.scale=Vector3.ONE*float(info.scale)
			root.add_child(actor)
			var kit: Dictionary={} if seed<0 else {"shield":"round","shield_mark":"sun","sword":"wing"}
			var expected:=Arsenal.pick(kind,maxi(seed,0))
			var id:=str(expected.melee)
			var style:="" if seed<0 else Blades.style_for(id,"wing")
			var name:=kind+":"+str(seed)
			check(Arsenal.arm(actor,kind,maxi(seed,0),kit,1),name+" arms")
			view.correct_soldier_materials(actor,1)
			var actual: Dictionary=actor.get_meta("arsenal")
			check(expected.melee==actual.melee and expected.ranged==actual.ranged and expected.extra==actual.extra,name+" unchanged choice")
			check(actor.get_meta("arsenal_sword_style","")==style,name+" cosmetic gate")
			var boards:=actor.find_children("ArmorialShield","MeshInstance3D",true,false)
			if kind in Rules.SHIELD_UNITS:
				check(boards.size()==1 and boards[0].mesh==Shields.mesh_for(Shields.shape_for(kind,kit)),name+" board")
				check(boards.size()==1 and boards[0].material_override==Shields.paint(kind,1,kit),name+" correct paint")
				var gear:=actor.find_child("SoldierGear",true,false) as MeshInstance3D
				for s in gear.mesh.get_surface_count():
					var mat:=gear.mesh.surface_get_material(s)
					check(mat==null or mat.resource_name!="shield_face",name+" no overlapping board")
			else:check(boards.is_empty(),name+" no new shield")
			if not id.is_empty():
				var raw: Dictionary=actor.get_meta("arsenal_nodes")
				check(raw.melee[0].mesh==Arsenal.weapon_mesh(id,true,Arsenal.rig_scale(Arsenal.find_skeleton(actor)),"R",style),name+" skinned detail")
			if seed==0 or (kind=="bronze_axeman" and seed==1):
				check(Humans.dress_soldier(actor,kind,1,seed,float(info.scale),"standard","standard",kit),name+" fitted")
				Arsenal.attach_near(actor,Humans.SOLDIER_DETAIL_DISTANCE)
				var fitted: Dictionary=actor.get_meta("arsenal_nodes")
				if kind in Rules.SHIELD_UNITS:
					var gear:=actor.find_child("SoldierGear",true,false) as MeshInstance3D
					check(gear.visibility_range_begin==Humans.SOLDIER_DETAIL_DISTANCE,name+" no doubled sleeve")
				if not id.is_empty():
					var near: MeshInstance3D=fitted.melee.back()
					var far: MeshInstance3D=fitted.melee.front()
					check(near.mesh==Arsenal.static_mesh(id,"R",style),name+" fitted detail")
					check(near.visibility_range_end==Humans.SOLDIER_DETAIL_DISTANCE and far.visibility_range_begin==near.visibility_range_end,name+" LOD switch")
					if not str(actual.ranged).is_empty():
						Arsenal.show_mode(actor,"ranged")
						check(not near.visible and not far.visible and fitted.ranged.back().visible,name+" ranged still switches")
			actor.free()
	view.free()

class Effects extends Node:
	var dropped: Mesh
	var count:=0
	func drop_weapon(mesh: Mesh,_hand: Transform3D) -> void:
		dropped=mesh
		count+=1

## Direct battle entry: the kit must come from the squad, not a second
## application to its actor. Keep the fixture local, no map generation.
func squad() -> void:
	var view:=View.new()
	root.add_child(view)
	view.set_process(false)
	view.host=root
	view.animation_clock=1.
	var man:={"id":1,"hp":100,"x":1.,"z":2.}
	var key:="0:1"
	for i in range(1,17):
		man.id=i
		key="0:"+str(man.id)
		if Arsenal.pick("infantry",Humans.stable_hash(key)).melee=="gladius":break
	var kit:={"shield":"kite","shield_mark":"knot","sword":"sun"}
	var unit:={"kind":"infantry","team":0,"hp":100,"formation":"shield_wall","x":1.,"z":2.,"source":0,"men":[man],"kitPattern":kit}
	view.battle={"squads":[unit],"elapsed":0.}
	view.sync_models()
	view.sync_models()
	var model: Node3D=view.models[key]
	var board:=model.find_child("ArmorialShield",true,false) as MeshInstance3D
	check(board!=null and board.mesh==Shields.mesh_for("kite"),"squad passes shape once")
	check(board!=null and board.material_override==Shields.paint("infantry",0,kit),"squad passes tint and motif")
	check(model.get_meta("arsenal_sword_style","")=="sun","squad passes blade finish")
	var fitted:=model.find_child("FittedShield",true,false) as MeshInstance3D
	check(fitted!=null and fitted.mesh==board.mesh and fitted.material_override==board.material_override,"fitted board shares shape and paint")
	check(fitted!=null and fitted.visibility_range_end==board.visibility_range_begin and board.visibility_range_begin==Humans.SOLDIER_DETAIL_DISTANCE,"single board at either LOD")
	if fitted!=null:
		var rig: Variant=model.get_meta("soldier_rig")
		var grip: Node3D=rig.grip_frame("hand_L")
		var sk: Skeleton3D=rig.skeleton
		var animation: AnimationPlayer=model.get_meta("arsenal_player")
		for clip in ["arms/sword_hold_wall","idle","walk"]:
			animation.play(clip,0.)
			animation.pause()
			animation.seek(.36,true)
			model.set_meta("soldier_anim","combat" if clip.begins_with("arms/") else clip)
			Humans.follow_soldier(model,.016)
			await process_frame
			var hand:=sk.get_bone_global_pose(sk.find_bone(rig.bone_name("hand_L")))*grip.position
			check(hand.distance_to(fitted.transform*Vector3(.088,.025,-.121))<.001,"hand in loop: "+clip)
		grip.free()
	var effects:=Effects.new()
	Arsenal.drop(model,effects)
	Arsenal.drop(model,effects)
	check(effects.count==1 and effects.dropped==Arsenal.static_mesh("gladius","R","sun"),"same mesh drops once")
	effects.free()
	view.free()

func run() -> void:
	art()
	await fitted_preview()
	battle_props()
	await squad()
	await process_frame
	print("Armorial art: ",checks," checks, ",bad," failures")
	quit(0 if bad==0 else 1)
