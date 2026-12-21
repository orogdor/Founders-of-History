extends SceneTree
const YardSkin=preload("res://scripts/yard_surface.gd")
const Work=preload("res://scripts/yard_work.gd")
const Yard=preload("res://scripts/house_domestic_yard.gd")
const Exterior=preload("res://scripts/household_exterior.gd")
const Brief=preload("res://scripts/building_proportions.gd")
const Model=preload("res://scripts/house_plan_model.gd")
const Plan=preload("res://scripts/house_plan_geometry.gd")
const Kit=preload("res://scripts/envelope_kit.gd")

var checks:=0
var failures:=0
var equipped:=0

func check(ok:bool,what:String)->void:
	checks+=1
	if not ok:
		failures+=1
		if failures<=15:push_error(what)

func skin_check(outline:PackedVector2Array,paved:bool)->void:
	var mesh:=YardSkin.surface(outline,paved)
	check(mesh!=null,"Missing yard")
	if not mesh:return
	var arrays:=mesh.surface_get_arrays(0)
	var pts:PackedVector3Array=arrays[Mesh.ARRAY_VERTEX]
	var colors:PackedColorArray=arrays[Mesh.ARRAY_COLOR]
	var ids:PackedInt32Array=arrays[Mesh.ARRAY_INDEX]
	check(pts.size()<1600,"Unbounded subdivision")
	var fading:=0
	var edges:=0
	var covered:=0.
	for i in pts.size():
		var p:=Vector2(pts[i].x,pts[i].z)
		var dist:=INF
		for j in outline.size():
			dist=minf(dist,p.distance_to(Geometry2D.get_closest_point_to_segment(p,outline[j-1],outline[j])))
		if dist<.0005:
			edges+=1
			check(colors[i].a<.01,"Opaque edge")
		elif dist>1.3:check(colors[i].a>.6,"Transparent seam inside the plot")
		elif colors[i].a>.02 and colors[i].a<.65:fading+=1
	check(fading>0 and edges>outline.size(),"No gradual shoulder")
	for k in range(0,ids.size(),3):
		var a:=pts[ids[k]]
		var b:=pts[ids[k+1]]
		var c:=pts[ids[k+2]]
		covered+=(b-a).cross(c-a).length()*.5
		var m:=(a+b+c)/3.
		check(Geometry2D.is_point_in_polygon(Vector2(m.x,m.z),outline),"Triangle in the recess")
		check(maxf(a.distance_to(b),maxf(b.distance_to(c),c.distance_to(a)))<=.912,"Terrain undersampled")
	check(absf(covered-54.)<.003,"Wrong plot area")

func verify_group(kind:String,age:int)->void:
	var plan:=Brief.fresh(kind,age)
	if plan.is_empty():plan=Brief.Period.get_plan(Brief.Period.designer_id(kind,age))
	if plan.is_empty():return
	var id:="%s/%d "%[kind,age]
	for variant in 4:
		var item:=Work.group(kind,age,plan,variant)
		if Work.choice(kind,age,variant)=="":
			check(item==null,id+"unexpected group")
			continue
		check(item!=null and item.mesh!=null,id+"missing Blender group")
		if item==null:continue
		check(item.mesh.get_surface_count()==1,id+"work group should be batched")
		var fit:=item.transform*item.mesh.get_aabb()
		check(absf(fit.position.y)<.003 and fit.size.is_finite(),id+"floating prop")
		item.free()
	if Exterior.work_boundary(plan).is_empty() or Work.choice(kind,age,0)=="":return
	var model:=Model.new()
	model.origin=preload("res://scripts/house_plan_collision.gd").origin(plan)
	var geometry:=Plan.plan_geometry(plan)
	Exterior.build(model,plan,geometry,age)
	var tool:=model.find_child("YardWork_*",true,false) as MeshInstance3D
	if tool:
		equipped+=1
		var plot:=PackedVector2Array()
		for q in Exterior.work_boundary(plan):plot.append(Plan.point(q))
		var rect:=Exterior.furniture_bounds(tool,Transform3D.IDENTITY)
		rect=Rect2(rect.position*Plan.PX_PER_M+model.origin,rect.size*Plan.PX_PER_M)
		var items:Array[Vector3]=[]
		if not plan.get("yard") is Array:
			var mid:=Brief.CENTRE.x
			var radius:=Plan.units_per_m(plan)*.54
			check(rect.end.x<=mid-radius or rect.position.x>=mid+radius,id+"working aisle obstructed")
		check(tool.has_meta("yard_anchor"),id+"does not follow the terrain")
		check(Exterior.free_site(rect,plot,geometry.floors,Yard.paths(plan),items),id+"blocked entrance, floor or property line")
	model.free()

func verge_check(outline:PackedVector2Array)->void:
	var route:={"start":Vector2(1.5,1.5)*Plan.PX_PER_M,"end":Vector2(1.5,8.)*Plan.PX_PER_M}
	var room:=PackedVector2Array([Vector2(0,0),Vector2(2,0),Vector2(2,2),Vector2(0,2)])
	for k in room.size():room[k]*=Plan.PX_PER_M
	for zone in ["temperate","monsoon","wet","cold","dry"]:
		var p:={"id":"house","regionalArchitectureV1":{"climate":zone}}
		for seed_index in 4:
			var node:=YardSkin.verge(outline,p,[room],Vector2.ZERO,seed_index,[route])
			check(node!=null,"Missing low growth")
			if not node:continue
			check(node.mesh.get_surface_count()==1 and node.mesh.get_faces().size()<=12*27*3,"Verge detail budget")
			var copy:=YardSkin.verge(outline,p,[room],Vector2.ZERO,seed_index,[route])
			check(copy.mesh.get_faces()==node.mesh.get_faces(),"Verge changed on reload")
			for v in node.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
				var pos:=Vector2(v.x,v.z)
				check(Geometry2D.is_point_in_polygon(pos,outline),"Sprig outside parcel")
				pos*=Plan.PX_PER_M
				check(not Geometry2D.is_point_in_polygon(pos,room),"Plant inside house")
				check(pos.distance_to(Geometry2D.get_closest_point_to_segment(pos,route.start,route.end))>.62*Plan.PX_PER_M,"Blocked gate")
			node.free()
			copy.free()

func window_and_door_check()->void:
	const Openings=preload("res://scripts/envelope_openings.gd")
	for age in range(1,4):
		var finishes:={}
		for variant in 8:
			for formal in [false,true]:
				var id:=Openings.panel_for(age,"plank",variant,formal)
				check(Kit.sources.has(id),"Missing door "+id)
				if not Kit.sources.has(id):continue
				finishes[id]=true
				var bounds:AABB=Kit.sources[id].get_aabb()
				check(bounds.size.distance_to(Vector3.ONE)<.003 and bounds.get_center().length()<.003,"Door socket off centre "+id)
				check(Openings.panel_for(age,"wattle",variant,formal)=="PlaitedDoor","Wattle replaced")
			for kind in ["house","chapel","smith","keep","study","saw","merchant_house","jeweler"]:
				for joint in ["ashlar","timber"]:
					var frame:=Openings.lattice_for(kind,joint,variant)
					check(Kit.sources.has(frame),"Missing casement "+frame)
		check(finishes.size()>=2,"Identical entrances across a whole period")
	check(Openings.lattice_for("smith","ashlar",1)!=Openings.lattice_for("chapel","ashlar",1),"Workshop and chapel openings look alike")
	for age in [0,4,5,6]:
		check(Openings.panel_for(age,"plank",1,false)==["PlankDoor","","","","FramedDoor","PanelDoor","VerdigrisPaint"][age],"Unexpected replacement outside the affected ages")

func _initialize()->void:
	var survey:=preload("res://scripts/town_site.gd").new()
	survey.reserved.append(Rect2(10,30,90,64))
	survey.walks=[{"start":Vector2(200,40),"end":Vector2(800,40)}]
	check(survey.crosses_work_area(Vector2(90,60),.1),"Parcel stake in a reserved work station")
	check(survey.crosses_work_area(Vector2(340,70),.15),"Distance from the entrance walk was ignored")
	check(not survey.crosses_work_area(Vector2(300,280),.1),"Unoccupied corner treated as blocked")
	check(Work.fitting("basket","market",2,0)==null and Work.fitting("rack","smith",3,0)==null,"Trade-specific replacements escaped into another building")
	var outline:=PackedVector2Array([Vector2.ZERO,Vector2(9,0),Vector2(9,8),Vector2(6,8),Vector2(6,2),Vector2(3,2),Vector2(3,8),Vector2(0,8)])
	for flip in 2:
		for paved in [false,true]:skin_check(outline,paved)
		verge_check(outline)
		outline.reverse()
	check(YardSkin.surface(PackedVector2Array(),false)==null,"Empty plot must have no mesh")
	var bare:={"yard":null,"extentX":3.,"extentZ":2.}
	check(Brief.yard_bounds(bare)==Rect2(-3,-2,6,4),"An explicit null yard still has building bounds")
	check(preload("res://scripts/plot_house.gd").upper_floor(bare).is_empty(),"No courtyard for outside stairs")
	Kit.load_parts()
	window_and_door_check()
	var ores:={}
	for kind in Work.MINERALS:
		var tray:=Work.fitting("ore",kind,3,2)
		ores[tray.mesh]=true
		tray.free()
	check(ores.size()==Work.MINERALS.size(),"Distinctive minerals must not all look alike")
	for type in Work.PIT_PARTS:
		for age in [0,1,2,4]:
			check(Work.fitting(type,"mine",age,1)==null,"Medieval pit part outside its age")
		var pit:=Work.fitting(type,"mine",3,1)
		var space:Array=Work.Catalogue.data.itemSizes[type]
		var bounds:=pit.transform*pit.mesh.get_aabb()
		check(absf(bounds.position.y)<.001 and absf(bounds.size.x*Plan.PX_PER_M-space[0])<.01 and absf(bounds.size.z*Plan.PX_PER_M-space[1])<.01,"Pit equipment exceeds the work area")
		pit.free()
	for part in ["PivotBand","BossPlate","ScrollHinge","Transenna","BoundGrille","HatchCounter","LinenLashing","CedarBolt","ForgedBolt","LilyHinge","SunDisk","CarvedRose","BronzePin","IronPin","OchreLeaf","PompeiiLeaf","ChestnutLeaf","WoadLeaf","RushBlind","MadderBlind"]:
		check(Kit.sources.has(part),"Missing socket "+part)
	for age in 4:
		for example in [["rack","fisher"],["basket","vegetable_garden"],["tools","study"],["tools","quarry"],["tools","orchard"],["spears","hunter"],["scrolls","library"],["target","archery"]]:
			var item:=Work.fitting(example[0],example[1],age,2)
			if (example[0]=="target" and age in [1,2]) or (example[0]=="scrolls" and age==0):
				check(item==null,"Special treatment retained")
				continue
			var seat:Array=Work.Catalogue.data.itemSizes[example[0]]
			var box:=item.transform*item.mesh.get_aabb()
			check(absf(box.position.y)<.001 and absf(box.size.x*Plan.PX_PER_M-seat[0])<.01 and absf(box.size.z*Plan.PX_PER_M-seat[1])<.01,"Oversize fitting")
			item.free()
		for kind in Brief.Table.data.types:
			if int(Brief.Rules.data.age.get(kind,0))<=age and Work.choice(kind,age,0)!="":
				verify_group(kind,age)
	check(equipped>=12,"Work groups missing from ordinary plots")
	check(Work.choice("house",4,1)=="","Unexpected late-era override")
	Model.clear_cache()
	print("YARD_SURFACES checks=",checks," equipped=",equipped," failures=",failures)
	quit(1 if failures>0 else 0)
