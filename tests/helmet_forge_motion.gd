extends SceneTree
## Exercise the same issued kit and procedural motion path as the wardrobe.
## The sampled clearance is a regression guard, not a physics intersection test.
const Humans=preload("res://scripts/human_factory.gd")
const Motion=preload("res://scripts/human_motion.gd")
const Kit=preload("res://scripts/wardrobe_issue.gd")
const Front=preload("res://scripts/helmet_front.gd")
var checks:=0
var failures:=0
var poses:=0

func check(ok:bool,what:String)->void:
	checks+=1
	if not ok:
		failures+=1
		printerr("FAIL: ",what)

func pose_point(layer:MeshInstance3D,rig:Skeleton3D,p:int)->Transform3D:
	var i:=rig.find_bone(layer.skin.get_bind_name(p))
	if i<0:i=layer.skin.get_bind_bone(p)
	return rig.get_bone_global_pose(i)*layer.skin.get_bind_pose(p)

func shoulder_height(layer:MeshInstance3D,rig:Skeleton3D,data:Array)->float:
	var poses_by_bind:Dictionary={}
	var verts:PackedVector3Array=data[Mesh.ARRAY_VERTEX]
	var links:PackedInt32Array=data[Mesh.ARRAY_BONES]
	var weights:PackedFloat32Array=data[Mesh.ARRAY_WEIGHTS]
	var top:=0.
	for i in range(0,verts.size(),5):
		if absf(verts[i].x)<.118 or verts[i].y<1.38:continue
		var point:=Vector3.ZERO
		for j in 4:
			var k:=4*i+j
			if weights[k]<=0.:continue
			var bind:=links[k]
			if not poses_by_bind.has(bind):poses_by_bind[bind]=pose_point(layer,rig,bind)
			var pose:Transform3D=poses_by_bind[bind]
			point+=(pose*verts[i])*weights[k]
		top=maxf(top,point.y)
	return top

func _initialize()->void:
	# This checks the workshop and cuts of the later ages; the new ones are in heritage_attire.gd.
	load("res://scripts/attire.gd").enabled=false
	run.call_deferred()

func run()->void:
	for side:String in Front.MYTHIC:
		for angle:int in [0,100]:
			var tag:=side+" "+str(angle)
			var kit:=Kit.clean("man_at_arms",{
				"head":"mil_great_helm","body":"mil_plate_cuirass","helmet_front":"beak",
				"forge_helmet":{"crown":"sallet","width":0,"height":0,"sides":side,"ornament":"plume","size":100,"angle":angle,"ornament_shift":angle},
				"armour_forge":{"left_width":100,"left_height":100,"left_count":5,"left_curve":100,"left_angle":0,"mirror":true},
			})
			var actor:=Humans.create("man",Kit.era_of("man_at_arms"),"",380,0,"man_at_arms","standard","standard",kit)
			root.add_child(actor)
			var rig:=Motion.find_skeleton(actor)
			var head:=actor.find_child("HelmetFront",true,false) as MeshInstance3D
			var suit:=actor.find_child("ArmourForge",true,false) as MeshInstance3D
			var bound:=rig!=null and head!=null and suit!=null and head.skin!=null and suit.skin!=null
			check(bound,tag+" hero has both fitted surfaces")
			if not bound:
				actor.free()
				continue
			var mesh:=head.mesh
			var data:=mesh.surface_get_arrays(0)
			var vertices:PackedVector3Array=data[Mesh.ARRAY_VERTEX]
			var bind:int=data[Mesh.ARRAY_BONES][0]
			var outer:=PackedVector3Array()
			for p in vertices:
				if absf(p.x)>.153:outer.append(p)
			check(not outer.is_empty() and head.skin.get_bind_name(bind)=="Head",tag+" wide ornament on head bone")
			var chest:=suit.mesh.surface_get_arrays(0)
			var clearance:=INF
			var first:=Transform3D.IDENTITY
			var moved:=false
			var animation:=Motion.new()
			for tick in 9:
				animation.apply(actor,float(tick)*.154,tick>0)
				rig.force_update_all_bone_transforms()
				var pose:=pose_point(head,rig,bind)
				if tick==0:first=pose
				elif not pose.is_equal_approx(first):moved=true
				var low:=INF
				for p in outer:low=minf(low,(pose*p).y)
				var high:=shoulder_height(suit,rig,chest)
				clearance=minf(clearance,low-high)
				check(high>1.3 and low<2.1 and pose.is_finite() and head.mesh==mesh,tag+" uses animated head without remeshing")
				poses+=1
			check(moved,tag+" walking changes head pose")
			check(clearance>.004,tag+" high shoulder clearance "+str(clearance))
			print("HELMET MOTION ",tag," min_gap=",snappedf(clearance,.0001))
			actor.free()
	print("HELMET_MOTION checks=",checks," poses=",poses," failures=",failures)
	quit(0 if failures==0 else 1)
