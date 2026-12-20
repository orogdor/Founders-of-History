extends SceneTree

const Walks=preload("res://scripts/tower_walkways.gd")
const Front=Walks.Fort
const Profile=Front.Profile
const Storeys=Walks.Storeys
var failures:=0
var checks:=0

func check(ok:bool,reason:String)->void:
	checks+=1
	if not ok:
		failures+=1
		push_error(reason)

func clear(mesh:Mesh,start:Vector3,end:Vector3)->bool:
	var vertices:=mesh.get_faces()
	for i in range(0,vertices.size(),3):
		if Geometry3D.segment_intersects_triangle(start,end,vertices[i],vertices[i+1],vertices[i+2])!=null:return false
	return true

func variant_test(age:int,timber:bool,tier:int,reinforced:bool)->void:
	var angle:=.38
	var tower:={"type":"watchtower" if timber else "stonetower","x":20.,"z":-11.,"team":0,"hp":100,"ready":true,"tower":true,
		"fortificationEra":age,"woodFortTierV1757":tier,"wallAngleV175":angle}
	var curtain:={"type":"palisade" if timber else "stonewall","team":0,"hp":100,"ready":true,"fortificationEra":age,
		"palisadeSpanV167":18.,"wallAngleV175":angle,"woodFortTierV1757":2 if tier==2 else 1}
	var buildings:=[tower]
	for side:float in [-1.,1.]:
		var point:=Profile.world_point(Vector2(side*9.,0),tower)
		var wall:=curtain.duplicate()
		wall.x=point.x;wall.z=point.y
		if reinforced and side>0.:wall.type="reinforced_wall"
		buildings.append(wall)
	var models:={}
	for j in buildings.size():
		var model:=Node3D.new()
		model.position=Vector3(buildings[j].x,.7,buildings[j].z)
		model.rotation.y=angle
		models[j]=model
	var original:=MeshInstance3D.new()
	models[0].add_child(original)
	var walks:=Walks.new()
	walks.rebuild(buildings,models,age)
	var root:Node3D=models[0].get_node_or_null("TowerStoreys")
	var tag:="%d %s %d "%[age,tower.type,tier]
	check(root!=null and not original.visible,tag+"hollow replacement")
	if root!=null:
		var r:=Profile.tower_radius(tower)
		var plan:Dictionary=walks.tower_decks[walks.bucket(Vector2(tower.x,tower.z))][0].room
		var shell:Mesh=root.get_node("TowerShell").mesh
		check(not clear(shell,Vector3(.1,.06,.12),Vector3(.1,.01,.12)),tag+"floor sits above the pier cap")
		var distant:MeshInstance3D=root.get_node("TowerOverview")
		var detailed:=0
		for part:MeshInstance3D in root.get_children():
			if part==distant or part.name=="Thresholds":continue
			detailed+=part.mesh.get_faces().size()
			check(part.custom_aabb==distant.custom_aabb and part.visibility_range_end==distant.visibility_range_begin and part.visibility_range_end>0.,tag+"same LOD boundary for both storeys")
		check(distant.mesh.get_faces().size()<detailed/2,tag+"cheaper distant tower")
		check(plan.doors.size()==2,tag+"two matching doors")
		check(is_equal_approx(plan.top,Walks.Layout.for_battle(tower,buildings,age).top),tag+"lookout fits guard height")
		check(is_equal_approx(plan.mid,Profile.floor_height(curtain,age)),tag+"middle floor follows curtain")
		check(clear(shell,Vector3(0,1.3,r+.7),Vector3(0,1.3,r-.7)),tag+"public doorway is open")
		var entry:=walks.nearby(models[0].transform*Vector3(0,.045,r+.60))
		check(entry.get("label")=="torni" and is_equal_approx(entry.end.y,plan.mid+.745),tag+"street to middle")
		for side:float in [-1.,1.]:
			var h:=Profile.floor_height(buildings[1 if side<0. else 2],age)
			var a:=Vector3(side*(r+.6),h+1.50,0)
			var b:=Vector3(side*(r-.7),h+1.50,0)
			check(clear(shell,a,b) and not clear(shell,a+Vector3.BACK,b+Vector3.BACK),tag+"only the doorway is open")
			check(clear(distant.mesh,a,b),tag+"door stays open at overview distance")
			var sill:=Profile.world_point(Vector2(side*r,0),tower)
			var height:Variant=walks.support(sill,h+.745)
			check(height!=null and is_equal_approx(height,h+.7) and not walks.blocks_tower(sill,h+.745),tag+"walk through at wall level")
			var transfer:=walks.nearby(models[0].transform*Vector3(side*(r+1.15),h+.045,0))
			check(transfer.get("label")=="torni" and is_equal_approx(transfer.end.y,plan.mid+.745),tag+"both walls lead into tower")
			if not transfer.is_empty():
				var reverse:=walks.nearby(transfer.end)
				check(reverse.get("label")=="vallile" and reverse.end.distance_to(transfer.at)<.01,tag+"bidirectional crossing")
				for step:Vector3 in transfer.route:check(step.y<=h+.746,tag+"no detour onto roof")
		for level:float in [plan.mid,plan.top]:
			var floor_mesh:Mesh=root.get_node("WallFloor" if level==plan.mid else "WatchFloor").mesh
			var hatch:=Vector3(.1,level,plan.rear)
			check(clear(floor_mesh,hatch+Vector3.UP*.3,hatch-Vector3.UP*.3),tag+"stair opening")
			check(not clear(floor_mesh,Vector3(.1,level+.3,0),Vector3(.1,level-.3,0)),tag+"solid floor outside opening")
			var key:=Profile.world_point(Vector2(.1,plan.rear),tower)
			check(walks.blocks_tower(key,level+.745) and walks.support(key,level+.745)==null,tag+"no walking on empty space")
		var foot:Vector3=models[0].transform*Vector3(-plan.half-.39,.045,plan.rear)
		check(walks.nearby(foot).get("label")=="torni",tag+"indoor stair foot")
		var climb:=walks.nearby(foot+Vector3.UP*plan.mid)
		check(climb.get("label")=="upstairs" and is_equal_approx(climb.end.y,plan.top+.745) and walks.nearby(climb.end).get("label")=="downstairs",tag+"upper stair")
		walks.rebuild(buildings,models,age)
		check(models[0].get_child_count()==2 and models[0].get_node("TowerStoreys/TowerShell").mesh==shell,tag+"resync reuses mesh once")
		buildings[1].team=1;buildings[2].team=1
		walks.rebuild(buildings,models,age)
		check(original.visible and models[0].get_child_count()==1 and not models[0].has_meta("tower_storeys"),tag+"disconnection restores tower")
	for model:Node3D in models.values():model.free()

func guard_test()->void:
	const Siege=preload("res://scripts/battle_siege.gd")
	const Garrison=preload("res://scripts/tower_garrison.gd")
	var tower:={"type":"watchtower","x":0.,"z":0.,"team":0,"hp":100,"ready":true,"tower":true}
	var bs:=[tower]
	for side:float in [-1.,1.]:
		bs.append({"type":"palisade","x":7.*side,"z":0.,"team":0,"hp":100,"ready":true,"woodFortTierV1757":2})
	var battle:={"fortress":{"hp":1200,"maxHp":1200,"x":0,"z":20,"team":0},"siegeSections":[],"squads":[]}
	Siege.fortify(battle,{"team":0,"c":0,"r":0,"economy":{"buildings":bs}},{"ages":[0],"research":[],"units":[]})
	var home:Dictionary=battle.siegeSections.back()
	var right:Dictionary=battle.siegeSections[1]
	var left:Dictionary=battle.siegeSections[0]
	check(home.has("towerPaths") and is_equal_approx(home.height,6.48),"High stockade allows upright passage under guard platform")
	var man:Dictionary=battle.squads[2]
	battle.squads=[man]
	man.wallManual=true
	for target:Dictionary in [right,left,home]:
		var steps:=Garrison.guard_route(battle,man,target)
		var below:=false
		var reached_threshold:=false
		for point:Dictionary in steps:
			if is_equal_approx(absf(point.x),3.05) and is_equal_approx(point.height,4.3):reached_threshold=true
			if point.height<home.height:below=true
			if target==left:check(is_equal_approx(point.height,4.3),"Crossing guard does not climb onto the roof")
		check(reached_threshold and below,"Guard goes through tower at wall height")
		man.wallRoute=steps
		for j in 290:
			if man.wallRoute.is_empty():break
			Garrison.tick(battle,.05)
		check(man.wallRoute.is_empty() and Garrison.distance(man,target)<.13 and absf(man.wallElevation-target.height)<.13,"Guard reaches post via stairs and door")
	# Saves predating per-wall eras must use the same fallback on both ends.
	var stone:={"type":"stonewall","team":0,"x":7.,"z":0.,"ready":true,"hp":100}
	var fort:={"type":"stonetower","team":0,"x":0.,"z":0.,"ready":true,"hp":100}
	var legacy:={"fortress":{"hp":1200,"maxHp":1200,"x":0,"z":20,"team":0},"siegeSections":[],"squads":[]}
	Siege.fortify(legacy,{"team":0,"c":0,"r":0,"economy":{"buildings":[stone,fort]}},{"ages":[3],"research":[],"units":[]})
	var sill:Dictionary=legacy.siegeSections[1].towerPaths.doors["0"].back()
	check(is_equal_approx(legacy.siegeSections[0].height,4.6) and is_equal_approx(sill.height,4.6),"Saved wall and tower door agree on medieval walk height")
	var back:={"contact":Vector2(0,-3.05),"target":Vector2(0,-4.2),"y":2.4}
	var corner:=Walks.Layout.plan(tower,[back],0)
	check(not is_zero_approx(corner.rotation),"Rear doorway displaces staircase to free flank")
	var where:=Walks.Layout.stair_point(corner,tower,0.,corner.rear)
	check(Storeys.in_hatch(corner,where) and not Storeys.in_hatch(corner,corner.doors[0].inside),"Rotated hatch leaves rear passage open")
	var root:=Node3D.new()
	Storeys.build(root,corner)
	var mesh:Mesh=root.get_node("TowerStoreys/WallFloor").mesh
	var hatch:=Vector3(where.x,corner.mid,where.y)
	check(clear(mesh,hatch+Vector3.UP*.3,hatch-Vector3.UP*.3),"Visual opening follows relocated stairs")
	root.free()

func _initialize()->void:
	guard_test()
	for age in 7:variant_test(age,false,1,false)
	for tier in [1,2,3]:variant_test(0,true,tier,false)
	variant_test(3,false,1,true)
	print("TOWER_STOREYS ",checks," checks, ",failures," failures")
	quit(1 if failures else 0)
