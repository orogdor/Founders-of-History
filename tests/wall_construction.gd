extends SceneTree
const Walls=preload("res://scripts/wall_draw.gd")
const Profile=preload("res://scripts/fortification_profile.gd")
const Models=preload("res://scripts/fortification_models.gd")
const Nav=preload("res://scripts/local_navigation.gd")
const Walk=preload("res://scripts/wall_walk.gd")
const Siege=preload("res://scripts/battle_siege_rules.gd")
var failures:=0
var checks:=0
func check(ok:bool,message:String) -> void:
	checks+=1
	if not ok:failures+=1;push_error(message)
func _initialize() -> void:run.call_deferred()
func mesh_clear(mesh:Mesh,start:Vector3,end:Vector3) -> bool:
	for surface in mesh.get_surface_count():
		var arrays:=mesh.surface_get_arrays(surface);var vertices:PackedVector3Array=arrays[Mesh.ARRAY_VERTEX];var indices:PackedInt32Array=arrays[Mesh.ARRAY_INDEX]
		for i in range(0,indices.size(),3):
			if Geometry3D.segment_intersects_triangle(start,end,vertices[indices[i]],vertices[indices[i+1]],vertices[indices[i+2]])!=null:return false
	return true
func run() -> void:
	check(load("res://scripts/main.gd").can_instantiate(),"Main script compiles")
	var diagonal:Dictionary={"type":"stonewall","team":0,"x":0,"z":0,"hp":900,"ready":true,"wallAngleV175":-.73,"palisadeSpanV167":7.52,"drawnWallV175":true}
	var cover_wall:=diagonal.duplicate()
	cover_wall.palisadeSpanV167=16.
	var a_shot:=Profile.world_point(Vector2(6.,-5.),cover_wall)
	var b_shot:=Profile.world_point(Vector2(6.,5.),cover_wall)
	var shield:={"siegeSections":[cover_wall]}
	check(Siege.wall_blocks_shot(shield,{"x":a_shot.x,"z":a_shot.y},{"x":b_shot.x,"z":b_shot.y}),"The end of a rotated long curtain blocks a ground shot")
	check(not Siege.wall_blocks_shot(shield,{"x":a_shot.x,"z":a_shot.y},{"x":b_shot.x,"z":b_shot.y},5.,5.),"An elevated shot clears the curtain")
	cover_wall.breached=true
	check(not Siege.wall_blocks_shot(shield,{"x":a_shot.x,"z":a_shot.y},{"x":b_shot.x,"z":b_shot.y}),"A breached section no longer blocks shots")
	var plan:=Walls.plan([{"x":-10,"z":-10},{"x":12,"z":14}],"straight")
	check(not plan.has("error") and plan.segments.size()==5,"Diagonal drag creates five pieces")
	var hall_at:=Vector2(0,14)
	var horizontal:=Walls.plan([{"x":10,"z":0},{"x":-10,"z":0}],"straight")
	for wall: Dictionary in horizontal.segments:
		Walls.face_interior(wall,hall_at,false)
		check(Profile.local_point(hall_at,wall).y>0,"A reversed drag still puts the inner wall face toward the hall")
		var before:=Walls.end_points(wall)
		Walls.face_interior(wall,hall_at,true)
		check(Profile.local_point(hall_at,wall).y<0 and Walls.end_points(wall)[0].is_equal_approx(before[1]),
			"Manual reversal changes the inside without moving the segment")
	for i in range(1,plan.segments.size()):
		var a:Dictionary=plan.segments[i-1].duplicate();a.type="stonewall"
		var b:Dictionary=plan.segments[i].duplicate();b.type="stonewall"
		check(Walls.end_join(a,b),"Consecutive diagonal pieces join")
	var end:Vector2=Walls.end_points(diagonal)[1]
	var snapped:=Walls.snap_ends([Walls.as_point(end+Vector2(.6,.5)),{"x":20,"z":20}],[diagonal])
	check(Walls.point(snapped[0]).is_equal_approx(end),"New drag snaps to existing wall end")
	check(not Walls.end_join(diagonal,diagonal),"Duplicate wall cannot be built for an end join")
	var aligned:Dictionary={"type":"stonetower","x":0.,"z":0.,"team":0,"wallAxis":0}
	var hall_side:Dictionary={"type":"hall","x":12.,"z":-10.,"team":0}
	Walls.align_planned_structure(aligned,[diagonal,hall_side])
	var yaw:=Profile.angle(aligned)
	check(absf(sin(yaw-Profile.angle(diagonal)))<.001,"Saved AI tower inherits the attached curtain tangent")
	check(Vector2(sin(yaw),cos(yaw)).dot(Walls.point(hall_side))>0.,"The tower door faces the settlement")
	var corner:Dictionary={"type":"stonetower","x":0.,"z":0.,"team":0}
	Walls.align_planned_structure(corner,[{"type":"stonewall","team":0,"x":3.5,"z":0.},{"type":"stonewall","team":0,"x":0.,"z":3.5,"wallAxis":1},{"type":"hall","x":9.,"z":9.}])
	check(is_equal_approx(Profile.angle(corner),PI*.25),"At a right-angle junction the entrance bisects the two inner wall faces")
	var manual:=aligned.duplicate();manual.buildingRotationV228=.37
	Walls.align_planned_structure(manual,[diagonal,hall_side])
	check(Profile.angle(manual)==.37,"Explicit tower orientation survives migration")
	var tip:Vector2=Walls.end_points(diagonal)[1]
	var along:=Vector2(cos(Profile.angle(diagonal)),-sin(Profile.angle(diagonal)))
	var join:=Walls.gate_site("gatehouse",tip+along*3.5+Vector2(.3,.2),[diagonal],0)
	var joined_gate:Dictionary={"type":"gatehouse","x":join.point.x,"z":join.point.y,"team":0,"wallAngleV175":join.angle}
	check(Walls.gate_joins_flank(joined_gate,diagonal),"Gate snaps to the end of a diagonal wall")
	var flanks:Array=[]
	for side:float in [-1.,1.]:
		var direction:=Vector2(side,.4).normalized()
		var center:=Vector2(side*3.5,0)+direction*3.5
		flanks.append({"type":"stonewall","wallAngleV175":-direction.angle(),"team":0,"hp":100,"x":center.x,"z":center.y})
	var bent:=Walls.gate_site("gatehouse",Vector2(.3,.12),flanks,0)
	check(not bent.is_empty() and bent.point.length()<.001 and absf(sin(bent.angle))<.001,"Both jambs meet a curved opening instead of following only one curtain")
	joined_gate.wallAngleV175+=PI*.5
	check(not Walls.gate_joins_flank(joined_gate,diagonal),"A wall crossing the passage cannot be a gate flank")
	var tower_site:=Walls.tower_site("stonetower",Vector2(.4,.1),[diagonal],0)
	check(not tower_site.is_empty() and absf(float(tower_site.angle)+.73)<.001,"Tower follows diagonal wall")
	check(Walls.tower_site("stonetower",Vector2.ZERO,[diagonal],1).is_empty(),"Tower cannot attach to enemy wall")
	var tower:Dictionary={"type":"stonetower","team":0,"x":0,"z":0,"hp":350,"ready":true,"buildingRotationV228":-.73}
	check(Walls.shares_wall(tower,diagonal),"Friendly tower may replace occupied wall surface")
	check(Walls.visible_spans(diagonal,[tower]).is_empty(),"Short wall hidden inside completed tower")
	var siege:Dictionary={"fortress":{"hp":1200,"maxHp":1200},"siegeSections":[]}
	preload("res://scripts/battle_siege.gd").attach_sections(siege,{"economy":{"buildings":[diagonal,tower]}})
	check(not siege.siegeSections[0].walkable,"Guards cannot enter a wall hidden inside a later tower")
	var city:Dictionary={"team":0,"c":0,"r":0,"economy":{"buildings":[diagonal,tower]}}
	var state:Dictionary={"ages":[2],"research":[{"known":["iron"]}],"units":[{"team":0,"kind":"iron_archer","hp":100,"garrison":{"c":0,"r":0,"x":0,"z":0}}]}
	siege.squads=[];siege.fortress.x=0;siege.fortress.z=20;siege.fortress.team=0
	preload("res://scripts/battle_siege.gd").fortify(siege,city,state)
	check(siege.squads[0].wallElevation==Profile.floor_height(tower,2),"Assigned wall guard stands on inserted tower roof")
	check(siege.wallStairs.is_empty(),"No stair route enters the covered wall")
	check(Walk.nodes(siege).size()==1 and Walk.nodes(siege)[0].tower,"Only tower remains a walkable node at the junction")
	tower.ready=false
	check(Walls.visible_spans(diagonal,[tower]).size()==1,"Wall stays closed during tower construction")
	tower.ready=true
	var long_wall:=diagonal.duplicate();long_wall.palisadeSpanV167=20
	var spans:=Walls.visible_spans(long_wall,[tower]);check(spans.size()==2,"Tower cuts only its footprint from long wall")
	check(absf(spans[0].y+4.35)<.01 and absf(spans[1].x-4.35)<.01,"No gap around inserted tower")
	tower.hp=0;check(Walls.visible_spans(long_wall,[tower]).size()==1,"Underlying wall returns if tower destroyed")
	var gate_approach_wall:={"type":"palisade","x":0.,"z":0.,"team":1,"palisadeSpanV167":7.}
	var jamb:={"type":"woodgate","x":7.46,"z":.10,"team":1,"hp":100,"ready":true}
	var joined:Array=Walls.visible_spans(gate_approach_wall,[jamb])
	check(joined[0].y>3.96 and joined[0].y<4.2 and joined[0].x==-3.5,"Timber curtain reaches the gatepost while leaving the passage clear")
	var gate:Dictionary={"type":"gatehouse","x":0,"z":0,"hp":350,"buildingRotationV228":.78}
	var nav:=Nav.new(-30,-30,61,61,func(_x,_z):return true)
	nav.rebuild([gate],[])
	var route:Variant=nav.route({"x":-7,"z":-7},{"x":7,"z":7})
	check(route!=null,"Rotated gate remains passable")
	check(Walls.crosses_gate(diagonal,gate),"Wall across rotated entrance rejected")
	var rotated:=diagonal.duplicate();rotated.wallAngleV175=0;rotated.buildingRotationV228=PI/2;rotated.palisadeSpanV167=14
	check(Walls.wall_point_inside(Vector2(0,5),rotated) and not Walls.wall_point_inside(Vector2(5,0),rotated),"Wall rotation honored by hit testing")
	nav.rebuild([rotated],[])
	check(not nav.is_open(0,5) and nav.is_open(5,0),"Navigation agrees with rotated long wall")
	var rank:=Walk.rank_point(diagonal,0,4);var local:=Profile.local_point(Vector2(rank.x,rank.z),diagonal)
	check(absf(local.y)<.01,"Guards stand along the drawn diagonal")
	var curved:=Walls.plan([{"x":-14,"z":0},{"x":0,"z":0},{"x":9,"z":13}],"curved")
	check(not curved.has("error") and curved.segments.size()>2,"Curved drag makes connected segments")
	for i in range(1,curved.segments.size()):
		var a:Dictionary=curved.segments[i-1].duplicate();a.type="stonewall"
		var b:Dictionary=curved.segments[i].duplicate();b.type="stonewall"
		check(Walls.end_join(a,b),"Curved segments join at bend")
	var parent:Dictionary={"id":1,"team":0,"c":0,"r":0,"economy":{"buildings":[diagonal]},"districts":{}}
	var remote:Dictionary={"c":1,"r":0,"economy":{"buildings":[{"type":"stonewall","x":-110.0,"z":0.0,"hp":350,"team":0}]}}
	parent.districts["1:0"]=remote
	var neighbors:Array=preload("res://scripts/district_context.gd").physical_buildings(parent,parent)
	check(neighbors[1].x==115.0 and remote.economy.buildings[0].x==-110.0,"District geometry translates without mutating saved positions")
	check(Profile.floor_height({"type":"stonetower","houseDesignV354":{"id":"stonetower@2"}},2)==7.55,"Retained custom model keeps its original guard height")
	check(Profile.tower_radius({"type":"stonetower","bronzeWall":true})<2.4,"Legacy compact Bronze tower fits its saved navigation footprint")
	var short_wall:=diagonal.duplicate();short_wall.palisadeSpanV167=1.0
	for slot in Walk.capacity(short_wall):
		var position:=Walk.rank_point(short_wall,slot,Walk.capacity(short_wall));var local_slot:=Profile.local_point(Vector2(position.x,position.z),short_wall)
		check(absf(local_slot.x)<.5 and absf(local_slot.y)<.65,"Guard slots fit a shortened wall walk")
	for age in 7:
		for type:String in Profile.TYPES:
			if age==0 and type in ["stonewall","reinforced_wall","stonetower","gatehouse"]:continue
			for finish in 3:
				var b:Dictionary={"type":type,"x":0,"z":0,"team":0,"fortificationFinish":finish,"palisadeSpanV167":7}
				var model:=Models.create(b,age)
				check(model.get_child_count()>0,"Era model exists: %s %d %d"%[type,age,finish])
				var mesh:Mesh=model.get_child(0).mesh
				check(mesh.get_aabb().size.y>1.5 and mesh.get_aabb().size.y<12,"Plausible height: %s %d"%[type,age])
				for surface in mesh.get_surface_count():
					var arrays:=mesh.surface_get_arrays(surface);var used:Dictionary={}
					for index in arrays[Mesh.ARRAY_INDEX]:used[index]=true
					check(used.size()==arrays[Mesh.ARRAY_VERTEX].size(),"Custom surfaces are included in mesh indices")
				model.free()
	# The gate's complete transform must match the span used by navigation.
	var view=preload("res://scripts/detail_view.gd").new()
	for type:String in Profile.GATES:
		for wide in [false,true]:
			var gate_data={"type":type,"wallAngleV175":.79,"extendedPalisadeV166":wide}
			var display:=Models.create(gate_data,2)
			view.configure_wall_transform(display,gate_data)
			var scale_x:float=display.scale.x*display.get_child(0).scale.x
			check(is_equal_approx(scale_x*7.,Profile.span(gate_data)),"Gate width is applied once in detail view")
			check(is_equal_approx(display.rotation.y,.79),"Model and crossing have the same yaw")
			gate_data.wallAngleV175=PI*.5
			var footprint:Dictionary=Nav.clearance(gate_data)
			check(is_equal_approx(footprint.rz,Profile.span(gate_data)*.5) and footprint.rx<2.6,"Gate clearance follows both jambs when turned across the grid")
			display.free()
	view.free()
	for gate_age in range(1,7):
		var stone_gate:=Models.create({"type":"gatehouse"},gate_age)
		var stone_mesh:Mesh=stone_gate.get_child(0).mesh
		for x in [-1.,0.,1.]:check(mesh_clear(stone_mesh,Vector3(x,1.75,-3.),Vector3(x,1.75,3.)),"Gate passage is open across both facades")
		stone_gate.free()
	# Extra near-camera stonework must not burden every tower on the world map.
	for age in range(1,7):
		var building:Dictionary={"type":"stonetower","team":0,"ready":true}
		var far_model:=Models.create(building,age,[],false)
		var far_mesh:Mesh=far_model.get_child(0).mesh;var triangles:=0
		for surface in far_mesh.get_surface_count():triangles+=far_mesh.surface_get_arrays(surface)[Mesh.ARRAY_INDEX].size()/3
		check(triangles<=1000,"World-map tower stays within the 1000-triangle budget")
		far_model.free()
		var near_model:=Models.create(building,age)
		var near_mesh:Mesh=near_model.get_child(0).mesh
		var floor_y:=Profile.floor_height(building,age);var clear:=true
		for point:Vector2 in [Vector2.ZERO,Vector2(-1.23,-.425),Vector2(1.23,.425)]:
			for surface in near_mesh.get_surface_count():
				var arrays:=near_mesh.surface_get_arrays(surface);var vertices:PackedVector3Array=arrays[Mesh.ARRAY_VERTEX];var indices:PackedInt32Array=arrays[Mesh.ARRAY_INDEX]
				for i in range(0,indices.size(),3):
					if Geometry3D.segment_intersects_triangle(Vector3(point.x,floor_y+.15,point.y),Vector3(point.x,floor_y+1.9,point.y),vertices[indices[i]],vertices[indices[i+1]],vertices[indices[i+2]])!=null:clear=false
		check(clear,"Tower guard standing space is clear of roof geometry")
		near_model.free()
	# Timber boarding, rails and roof must leave the playable routes clear.
	for type in ["palisade","watchtower","woodgate"]:
		for tier in [1,2]:
			var building:Dictionary={"type":type,"team":0,"ready":true,"x":0.,"z":0.,"woodFortTierV1757":tier}
			var model:=Models.create(building,0);var mesh:Mesh=model.get_child(0).mesh;var y:=Profile.floor_height(building,0)
			if type!="palisade" or tier==2:
				for slot in 8:
					var point:=Walk.rank_point(building,slot,8)
					check(mesh_clear(mesh,Vector3(point.x,y+.15,point.z),Vector3(point.x,y+1.9,point.z)),"Timber guard has headroom")
					var supported:=false
					for dz in [-.04,.04]:
						if not mesh_clear(mesh,Vector3(point.x,y+.08,point.z+dz),Vector3(point.x,y-.32,point.z+dz)):supported=true
					check(supported,"Timber guard feet have deck support across plank seams")
			if type=="watchtower":
				check(mesh_clear(mesh,Vector3(-4.6,y+1.1,0),Vector3(4.6,y+1.1,0)),"Tower side entrances are not barred by gallery beams")
				var hatch: Rect2=Profile.timber_tower_layout(false).hatch
				check(mesh_clear(mesh,Vector3(0,y-.08,hatch.get_center().y),Vector3(0,y+.34,hatch.get_center().y)),"Tower ladder emerges through a real interior hatch")
				check(not mesh_clear(mesh,Vector3(2.1,y+.46,4.0),Vector3(2.1,y+.46,2.1)),"Outer logs enclose the front of the deck")
			if type=="woodgate":
				for x in [-1.,0.,1.]:check(mesh_clear(mesh,Vector3(x,1.5,-2.0),Vector3(x,1.5,2.0)),"Timber gate leaves preserve the passage")
			model.free()
	# The compact stockade is a distinct, saved size, not a rescale of old walls.
	check(Profile.next_timber_tier(1)==2 and Profile.next_timber_tier(2)==Profile.TIMBER_SMALL and Profile.next_timber_tier(Profile.TIMBER_SMALL)==1,"All three timber sizes can be selected")
	var small:=diagonal.duplicate();small.type="palisade";small.woodFortTierV1757=Profile.TIMBER_SMALL
	check(Profile.floor_height(small)==0 and Profile.blocking_height(small)>1.5,"Small wall provides ground-level cover without floating guards")
	check(Profile.small_timber(JSON.parse_string(JSON.stringify(small))),"Small wall size survives saving")
	for detailed in [false,true]:
		for finish in 3:
			small.fortificationFinish=finish
			var model:=Models.create(small,0,[],detailed);var mesh:Mesh=model.get_child(0).mesh
			check(mesh.get_aabb().end.y>1.5 and mesh.get_aabb().end.y<1.95,"Compact wall is visibly smaller in both map views")
			check(mesh_clear(mesh,Vector3(0,.15,0),Vector3(0,1.9,0)),"Ground guard space is clear behind the small wall")
			model.free()
	var small_tower:=tower.duplicate();small_tower.type="watchtower";small_tower.hp=350
	check(not Walls.tower_site("watchtower",Vector2.ZERO,[small],0).is_empty(),"Tower may attach to compact timber wall")
	var sides:=Walls.visible_spans(small,[small_tower])
	check(sides.size()==2 and is_equal_approx(sides[0].y,-3.05) and is_equal_approx(sides[1].x,3.05),"Stockade reaches both faces of the square timber tower")
	var small_siege:Dictionary={"fortress":{"hp":1200,"maxHp":1200,"x":0,"z":20,"team":0},"siegeSections":[],"squads":[]}
	preload("res://scripts/battle_siege.gd").fortify(small_siege,{"team":0,"c":0,"r":0,"economy":{"buildings":[small]}},state)
	check(small_siege.squads[0].wallElevation==0,"Assigned small-wall guards remain on the ground")
	Walk.tick(small_siege,.1)
	check(small_siege.squads[0].guardPost and not small_siege.squads[0].wallWalk,"Small-wall guards retain their ground post during simulation")
	check(not small_siege.siegeSections[0].walkable and small_siege.wallStairs.is_empty(),"Compact stockade does not advertise an elevated wall walk")
	check(small_siege.siegeSections[0].height==Profile.blocking_height(small),"Small wall retains its physical cover height in battle")
	# The compact watchtower has its own body, floor, footprint and saved size.
	var compact:Dictionary={"type":"watchtower","x":0.,"z":0.,"team":0,"ready":true,"hp":350,"woodFortTierV1757":Profile.TIMBER_SMALL}
	check(Profile.small_tower(JSON.parse_string(JSON.stringify(compact))),"Compact tower size survives save roundtrip")
	check(not Profile.small_timber(compact) and Profile.floor_height(compact)==2.1,"Compact tower retains an elevated walk")
	var custom:=compact.duplicate();custom.houseDesignV354={"id":"watchtower@0"}
	check(not Profile.small_tower(custom) and Profile.floor_height(custom)==4.85,"Manual tower designs retain original dimensions")
	check(Nav.clearance(compact).rx<Nav.clearance(small_tower).rx and Nav.clearance(compact).rz<Nav.clearance(small_tower).rz,"Compact tower occupies less navigable land")
	var compact_rotated:=compact.duplicate();compact_rotated.buildingRotationV228=PI/2
	check(is_equal_approx(Nav.clearance(compact_rotated).rx,Nav.clearance(compact).rz),"Compact navigation footprint rotates with the stairs")
	var compact_entry:=Nav.door(compact_rotated)
	check(is_equal_approx(float(compact_entry.x),3.29) and absf(float(compact_entry.z))<.001,"Construction entrance follows rotated footprint")
	var compact_wall:=compact.duplicate();compact_wall.type="palisade";compact_wall.palisadeSpanV167=14
	var clipped:=Walls.visible_spans(compact_wall,[compact])
	check(clipped.size()==2 and is_equal_approx(clipped[0].y,-1.79) and is_equal_approx(clipped[1].x,1.79),"Only the compact tower width is cut out of its wall")
	var compact_extension:Dictionary=Walls.plan(Walls.snap_ends([{"x":2.5,"z":0.},{"x":12.,"z":0.}],[compact]),"straight").segments[0].duplicate()
	compact_extension.type="palisade";compact_extension.team=0
	check(Walls.end_join(compact_extension,compact),"Wall dragging can join an existing small tower")
	var diagonal_neighbor:Dictionary=compact_extension.duplicate();diagonal_neighbor.x=5.824;diagonal_neighbor.palisadeSpanV167=6.344
	check(not Walls.tower_intersects_wall(compact,diagonal_neighbor,Vector2(Profile.tower_radius(compact),3.55)),"Clearance does not reject the next nonintersecting wall piece")
	for detail in [false,true]:
		for finish in 3:
			compact.fortificationFinish=finish
			var model:=Models.create(compact,0,[],detail);var visual:MeshInstance3D=model.get_child(0);var mesh:Mesh=visual.mesh;var y:=Profile.floor_height(compact)
			check(visual.scale==Vector3.ONE and mesh.get_aabb().end.y<5.9 and mesh.get_aabb().size.x<4.6,"Compact tower is natively smaller in both map views")
			var triangles:=0
			for surface in mesh.get_surface_count():triangles+=mesh.surface_get_arrays(surface)[Mesh.ARRAY_INDEX].size()/3
			if not detail:check(triangles<3000,"Distant compact tower uses less than 3000 triangles")
			for slot in 8:
				var point:=Walk.rank_point(compact,slot,8)
				check(mesh_clear(mesh,Vector3(point.x,y+.12,point.z),Vector3(point.x,y+1.9,point.z)),"Compact deck gives adult guards full headroom")
				check(not mesh_clear(mesh,Vector3(point.x,y+.08,point.z+.035),Vector3(point.x,y-.32,point.z+.035)),"Compact guard feet rest on deck")
			var layout:=Profile.timber_tower_layout(true)
			var hatch: Rect2=layout.hatch
			var center:=hatch.get_center()
			check(mesh_clear(mesh,Vector3(center.x,y-.08,center.y),Vector3(center.x,y+.35,center.y)),"Compact interior ladder opens onto the gallery")
			check(not mesh_clear(mesh,Vector3(0,y-.10,float(layout.landing_z)),Vector3(0,y+.08,float(layout.landing_z))),"The hatch has a solid landing")
			var rung_height:=y/(floori(y/.29)+1.0)*3.0
			check(not mesh_clear(mesh,Vector3(0,rung_height,-.55),Vector3(0,rung_height,-1.32)),"Compact ladder has physical wooden rungs inside the shaft")
			check(not mesh_clear(mesh,Vector3(2.,.9,0),Vector3(1.2,.9,0)),"Compact tower side seals the clipped palisade")
			# An adult-width entrance stays clear at shin, chest and head height.
			for x in [-.3,0.,.3]:
				for height in [.2,.9,1.8]:
					check(mesh_clear(mesh,Vector3(x,height,4.),Vector3(x,height,1.1)),"Front door is unobstructed by stairs, posts or beams")
			# Test bodies as well as a point at the centre of each guard.
			for slot in 8:
				var position:=Walk.rank_point(compact,slot,8)
				for offset:Vector2 in [Vector2(-.3,0),Vector2(.3,0),Vector2(0,-.3),Vector2(0,.3)]:
					check(mesh_clear(mesh,Vector3(position.x+offset.x,y+.12,position.z+offset.y),Vector3(position.x+offset.x,y+1.8,position.z+offset.y)),"Compact guard body fits between gallery rails")
			for height in [.5,1.0,1.5]:
				check(mesh_clear(mesh,Vector3(1.95,height,.1),Vector3(2.5,height,.1)),"No outside stairs obstruct the compact tower footprint")
			var standard:=Models.create({"type":"watchtower"},0,[],detail)
			check(standard.get_child(0).mesh!=mesh and standard.get_child(0).mesh.get_aabb().end.y>mesh.get_aabb().end.y+2.35,"Standard and small towers keep separate cached meshes")
			standard.free();model.free()
	var compact_battle:Dictionary={"fortress":{"hp":1200,"maxHp":1200,"x":0,"z":20,"team":0},"siegeSections":[],"squads":[]}
	preload("res://scripts/battle_siege.gd").fortify(compact_battle,{"team":0,"c":0,"r":0,"economy":{"buildings":[compact_rotated]}},state)
	for guard:Dictionary in compact_battle.squads:
		if not guard.get("towerGuard",false):continue
		var compact_point:=Profile.local_point(Vector2(guard.x,guard.z),compact_rotated)
		check(is_equal_approx(float(guard.wallElevation),2.1) and absf(compact_point.x)<=.73 and absf(compact_point.y)<=.43,"New compact tower guards spawn on rotated deck")
	preload("res://scripts/tower_garrison.gd").tick(compact_battle,.2)
	for guard:Dictionary in compact_battle.squads:
		for point:Dictionary in guard.get("wallRoute",[]):
			var compact_point:=Profile.local_point(Vector2(point.x,point.z),compact_rotated)
			check(absf(compact_point.x)<=1.08 and absf(compact_point.y)<=1.08,"Compact patrol route remains inside rotated gallery")
	# Previously saved small towers move their guards onto the resized platform.
	var saved_compact:=compact_rotated.duplicate(true);saved_compact.guardOwner=0;saved_compact.towerGuards=[]
	for slot in 5:saved_compact.towerGuards.append({"slot":slot,"hp":20,"maxHp":20,"x":1.6,"z":0.,"elevation":2.55,"fortificationVisualVersion":1})
	var migrated_battle:Dictionary={"fortress":{"hp":1200,"maxHp":1200,"x":0,"z":20,"team":0},"siegeSections":[],"squads":[]}
	preload("res://scripts/battle_siege.gd").fortify(migrated_battle,{"team":0,"c":0,"r":0,"economy":{"buildings":[saved_compact]}},state)
	check(Profile.small_tower(migrated_battle.siegeSections[0]),"Battle walk keeps the saved compact size")
	for saved:Dictionary in saved_compact.towerGuards:
		var point:=Profile.local_point(Vector2(saved.x,saved.z),saved_compact)
		check(saved.fortificationVisualVersion==2 and is_equal_approx(float(saved.elevation),2.1) and absf(point.x)<.73 and absf(point.y)<.43,"Previous small-tower guards migrate to the new deck")
	var patrol_safe:=true;var patrol_moved:=false
	for step in 180:
		migrated_battle.elapsed=step*.1;preload("res://scripts/tower_garrison.gd").tick(migrated_battle,.1)
		for guard:Dictionary in migrated_battle.squads:
			if not guard.get("towerGuard",false):continue
			var point:=Profile.local_point(Vector2(guard.x,guard.z),saved_compact)
			if absf(point.x)>1.09 or absf(point.y)>1.09:patrol_safe=false
			if guard.get("moving",false):patrol_moved=true
	check(patrol_safe and patrol_moved,"Guards still patrol without leaving the smaller deck")
	# One long span meets a tower at its end, well outside center-to-center snap range.
	var frontier_tower:={"type":"stonetower","x":0.,"z":0.,"team":0,"hp":100,"ready":true,"tower":true}
	var long_curtain:={"type":"stonewall","x":9.,"z":0.,"team":0,"hp":100,"ready":true,"palisadeSpanV167":18.}
	var tower_model:=Node3D.new()
	var wall_model:=Node3D.new()
	wall_model.position.x=9.
	var walks=preload("res://scripts/tower_walkways.gd").new()
	walks.rebuild([frontier_tower,long_curtain],{0:tower_model,1:wall_model},2)
	check(Walk.joined(frontier_tower,long_curtain),"A long curtain joins the tower at the physical endpoint")
	check(not walks.blocks_ground(Vector2.ZERO) and walks.blocks_ground(Vector2(8,0)),"Clipped curtain collision leaves the inside of a tower clear")
	check(walks.support(Vector2(9,0),0.)==null and walks.support(Vector2(9,0),3.8)!=null,"The wall walk supports feet on the deck only")
	var portal:Dictionary=walks.nearby(Vector3(0,.045,4.95))
	check(portal.get("label")=="torni" and is_equal_approx(portal.end.y,3.845) and walks.nearby(portal.end).get("label")=="to the street","The street staircase stops at the wall floor")
	var crossing:Dictionary=walks.nearby(Vector3(3.50,3.845,0))
	check(crossing.get("label")=="vallile" and is_equal_approx(crossing.at.y,crossing.end.y) and walks.nearby(crossing.end).get("label")=="torni","Walk straight through the middle floor door in both directions")
	check(walks.nearby(Vector3(2.52,6.045,0)).is_empty(),"The old over-the-parapet shortcut is gone")
	var climb:Dictionary=walks.nearby(Vector3(-2.94,3.845,-2.37))
	check(climb.get("label")=="upstairs" and is_equal_approx(climb.end.y,6.045) and walks.nearby(climb.end).get("label")=="downstairs","Separate internal stairs connect the lookout")
	long_curtain.x=32.
	check(not Walk.joined(frontier_tower,long_curtain),"A gap between tower and curtain interrupts the patrol route")
	tower_model.free()
	wall_model.free()
	print("WALL_CONSTRUCTION ",checks," checks, ",failures," failures")
	quit(1 if failures else 0)
