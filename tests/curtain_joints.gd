extends SceneTree
const Models=preload("res://scripts/fortification_models.gd")
const Walks=preload("res://scripts/tower_walkways.gd")
const Patrol=preload("res://scripts/civic_patrol.gd")
const Profile=Models.Profile
const Joints=Walks.Joints
var checks:=0
var failures:=0

func check(ok:bool,msg:String)->void:
	checks+=1
	if not ok:
		push_error(msg)
		failures+=1

func wall(a:Vector2,b:Vector2,kind:String,era:int,dy:float)->Dictionary:
	var c:=(a+b)*.5
	return {"type":kind,"x":c.x,"z":c.y,"team":0,"hp":100,"ready":true,"baseY":dy,
		"palisadeSpanV167":a.distance_to(b)+.52,"wallAngleV175":-(b-a).angle(),"fortificationEra":era}

func render_nodes(bs:Array)->Dictionary:
	var models:={}
	for j in bs.size():
		var b:Dictionary=bs[j]
		var node:=Models.create(b,b.fortificationEra,bs)
		node.position=Vector3(b.x,b.baseY,b.z)
		node.rotation.y=Profile.angle(b)
		models[j]=node
	return models

# Evaluate the actual material parameters, including module scaling.
func rim(node:MeshInstance3D,tip:bool,z:float,y:float)->Vector3:
	var d:Vector3=node.get_active_material(0).get_shader_parameter("end_joint" if tip else "start_joint")
	var transform:Transform3D=node.get_parent().transform*node.transform
	if node.name=="TownOverview":transform=node.get_parent().get_parent().transform*transform
	return transform*Vector3((3.5 if tip else -3.5)+d.x+z*d.y,y+d.z,z)

func bend(era:int,kind:String,angle:float,reversed:bool)->void:
	var axis:=Vector2.RIGHT.rotated(.23)
	var corner:=Vector2(12.,-8.)
	var end:=corner+axis.rotated(angle)*7.
	var bs:=[wall(corner-axis*14.,corner,kind,era,.21),wall(end if reversed else corner,corner if reversed else end,kind,era,.49)]
	var models:=render_nodes(bs)
	var walk:=Walks.new()
	walk.rebuild(bs,models,era)
	var h:=Profile.floor_height(bs[0])
	var title:="%d %s %f "%[era,kind,angle]
	var a:MeshInstance3D=models[0].get_child(1)
	var b:MeshInstance3D=models[1].get_child(0)
	for z:float in [-.73,0.,.66]:
		var first:=rim(a,true,z,h)
		var second:=rim(b,reversed,-z if reversed else z,h)
		check(first.distance_to(second)<.0001,title+"coincident mitres across full deck")
		check(absf(first.y-h-.35)<.0001,title+"common elevation")
		var floor_y:Variant=walk.support(Vector2(first.x,first.z),first.y)
		check(floor_y!=null and absf(floor_y-first.y)<.0001,title+"FPV follows deck")
		check(rim(models[0].get_child(0),true,z,h).distance_to(rim(a,false,z,h))<.0001,title+"internal modules meet")
	check(a.get_active_material(0).get_shader_parameter("end_joint")==a.get_node("TownOverview").get_active_material(0).get_shader_parameter("end_joint"),title+"same far cut")
	var patrol:=Patrol.new()
	patrol.plan({"economy":{"buildings":bs}},walk.patrol_spans)
	for deck:Dictionary in patrol.decks:
		for t:float in [0.,1.4,7.]:
			var p:Vector3=Patrol.wall_step(deck,t).position
			var y:Variant=walk.support(Vector2(p.x,p.z),p.y)
			check(y!=null and absf(y-p.y)<.001,title+"patrol height")
	bs[1].team=1
	walk.rebuild(bs,models,era)
	check(a.get_active_material(0)==models[0].get_child(0).get_active_material(0) and not a.get_active_material(0).has_meta("joint_source"),title+"opposing or removed span leaves no stale slope")
	for obj in models.values():obj.free()

func joint_tower(era:int,timber:bool)->void:
	var tower:={"type":"watchtower" if timber else "stonetower","x":0.,"z":0.,"baseY":0.,"team":0,"hp":100,"ready":true,"fortificationEra":era}
	var curtain:=wall(Vector2.ZERO,Vector2(10.,0),"palisade" if timber else "stonewall",era,0.)
	curtain.fortificationFinish=1
	var bs:=[tower,curtain]
	var models:=render_nodes(bs)
	var walks:=Walks.new()
	walks.rebuild(bs,models,era)
	var shell:Mesh=models[0].get_node("TowerStoreys/TowerShell").mesh
	var distant:Mesh=models[0].get_node("TowerStoreys/TowerOverview").mesh
	var piece:MeshInstance3D=models[1].get_child(0)
	check(shell.surface_get_material(0)==piece.material_override,"Matching wall material on tower %d"%era)
	check(distant.surface_get_material(0)==piece.get_node("TownOverview").mesh.surface_get_material(0),"Matching colour at a distance")
	check(shell.get_surface_count()==1,"Shell batched into one draw")
	var standalone:Mesh=models[0].get_child(0).mesh
	check(standalone.surface_get_material(0).shader==Models.PeriodWalls.SURFACE,"Free standing towers share the wall finish shader")
	tower.fortificationFinish=2
	walks.rebuild(bs,models,era)
	var custom:Mesh=models[0].get_node("TowerStoreys/TowerShell").mesh
	check(custom.surface_get_material(0)==Models.Finish.material(era,timber,2,true),"Explicit tower colour is retained")
	for obj in models.values():obj.free()

func preview()->void:
	var bs:=[wall(Vector2.ZERO,Vector2(7,0),"stonewall",2,.2),
		wall(Vector2(7,0),Vector2(7,7),"stonewall",2,.4),
		wall(Vector2(7,17),Vector2(7,24),"stonewall",2,.4)]
	var models:=render_nodes(bs)
	Joints.solve(bs,models,2)
	var a:MeshInstance3D=models[0].get_child(0)
	var other:MeshInstance3D=models[2].get_child(0)
	var original:=a.material_override
	var edge:=rim(a,true,.72,3.8)
	check(original!=other.material_override,"A bend never mutates a straight wall's material")
	Joints.solve(bs,models,2)
	check(a.material_override==original,"A rebuild reuses the fitted material")
	var ghost:=ShaderMaterial.new()
	ghost.shader=preload("res://scripts/curtain_preview.gdshader")
	var tint:=Color(.45,.83,.5,.5)
	ghost.set_shader_parameter("tint",tint)
	for root_node:Node3D in models.values():
		for mesh:MeshInstance3D in root_node.find_children("*","MeshInstance3D",true,false):
			mesh.material_override=ghost
	Joints.solve(bs,models,2)
	check(other.material_override==ghost,"An unconnected preview keeps the shared material")
	check(a.material_override.get_shader_parameter("tint")==tint,"Preview tint preserved")
	check(rim(a,true,.72,3.8).is_equal_approx(edge),"Preview matches finished corner")
	check(rim(a.get_node("TownOverview"),true,.72,3.8).is_equal_approx(edge),"Distant preview matches finished corner")
	bs[1].team=1
	Joints.solve(bs,models,2)
	check(a.material_override==ghost,"Removing a bend restores the shared preview")
	for obj in models.values():obj.free()

func _initialize()->void:
	preview()
	for age in 7:
		bend(age,"palisade" if age==0 else "stonewall",.39,false)
		bend(age,"reinforced_wall" if age>0 else "palisade",-PI*.5,true)
		joint_tower(age,true)
		if age>0:joint_tower(age,false)
	bend(2,"stonewall",0.,false)
	print("CURTAIN JOINTS ",checks," checks, ",failures," failures")
	quit(1 if failures else 0)
