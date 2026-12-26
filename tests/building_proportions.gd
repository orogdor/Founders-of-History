extends SceneTree
## godot --headless -s res://tests/building_proportions.gd
const Brief=preload("res://scripts/building_proportions.gd")
const Detail=preload("res://scripts/detail_view.gd")
const Nav=preload("res://scripts/local_navigation.gd")
const Parcel=preload("res://scripts/urban_building_parcels.gd")
const World=preload("res://scripts/world_city_layout.gd")
const Geo=preload("res://scripts/house_plan_geometry.gd")
# Harbour works are built from their own parts (quay_works.gd), not from a plan.
const HARBOUR:=["quay","breakwater","harborcrane","lighthouse","standing_stones","great_fountain","triumphal_arch"]
const SPECIAL=["story_circle","theater","dock","bridge","field","palisade","woodgate","watchtower","stonewall","stonetower","gatehouse","reinforced_wall"]
var failures:=0
var checks:=0

func check(ok:bool,what:String)->void:
	checks+=1
	if not ok:
		failures+=1
		push_error(what)

func building(kind:String,age:int,variant:=0)->Dictionary:
	return {"type":kind,"x":0.,"z":0.,"ready":true,"hp":100.,"team":0,"houseDesignV354":Brief.fresh(kind,age,variant)}

func catalogue()->void:
	var shells:=0
	var plots:=0
	var roads:=Nav.new(-33,-33,67,67,func(_x,_z):return true)
	check(Brief.Table.data.types.size()==102,"Each catalogue entry needs a sizing policy")
	for kind:String in Brief.Rules.data.age:
		if kind in HARBOUR:continue
		check(Brief.Table.data.types.has(kind),"Missing sizing policy for "+kind)
		for age in range(int(Brief.Rules.data.age[kind]),7):
			var label:=kind+" at age "+str(age)
			var p:=Brief.fresh(kind,age)
			if kind in SPECIAL or (age==0 and kind=="house"):
				check(p.is_empty(),"Preserve the dedicated generator for "+label)
				continue
			check(not p.is_empty(),"No plan for "+label)
			if p.is_empty():continue
			check(Detail.saved_design_id(kind,p)==p.id,"Cannot reload "+label+" using "+p.id)
			# Include off-axis gardens and ranges, which have no door cut.
			var site:={"type":kind,"id":1,"x":0.,"z":0.,"ready":true,"hp":100.,"team":0,"houseDesignV354":p}
			for yaw in [0.,PI*.75]:
				site.buildingRotationV228=yaw
				roads.rebuild([site],[])
				var dest:=Nav.door(site)
				check(roads.is_open(dest.x,dest.z) and roads.reachable({"x":-30.,"z":-30.},dest),"No approach to %s at %f"%[label,yaw])
			if Brief.target(kind,age)==0:
				plots+=1
				check(Brief.land_bounds(p).has_area(),"Missing plot for "+label)
				continue
			shells+=1
			check(absf(Brief.area(p)-Brief.target(kind,age))<.015,"Ground area of "+label)
			var walls:Array=Geo.plan_geometry(p).walls
			var doors:=0
			for edge:Dictionary in walls:
				for run:Dictionary in Geo.split_wall(edge,p):
					if run.get("opening",{}).get("type","")=="door":doors+=1
			check(doors>0,"No usable exterior opening for "+label)
			var lot:=Rect2(Vector2(-p.extentX,-p.extentZ)-Vector2.ONE*.01,Vector2(p.extentX,p.extentZ)*2.+Vector2.ONE*.02)
			for point in Brief.ground_samples(p):
				check(lot.has_point(point),"Incorrect extent for "+label)
	print("Shells ",shells,", outdoor plans ",plots)

func editor_checks()->void:
	var editor:=preload("res://scripts/house_plan_panel.gd").new()
	for kind:String in Brief.Rules.data.age:
		for age in range(int(Brief.Rules.data.age[kind]),7):
			for variant in ([-2,-1,0,1,2] if kind=="house" else [0]):
				var plan:=Brief.fresh(kind,age,variant)
				if plan.is_empty():continue
				if kind=="house":
					for i in range(1,plan.rooms.size()):
						var wing:=Geo.room_polygon(plan.rooms[i])
						var furnished:=false
						for item in plan.items:
							if item.type in ["bed","norseSleepingBench"] and Geo.inside(Geo.point(item.point),wing):furnished=true
						check(furnished,"Empty bedroom in wing "+str(i))
				for row in editor.design_checklist(plan):
					check(row[1],"Editor flagged %s for %s at age %s, plan %s"%[row[0],kind,age,variant])
	editor.free()

func comparison()->void:
	var values:={"house":32.,"smith":64.,"hall":128.,"warehouse":160.}
	for k:String in values:
		for variant in ([0] if k=="house" else [0,1,2]):
			var plan:=Brief.fresh(k,2,variant)
			check(absf(Brief.area(plan)-values[k])<.01,"Iron Age "+k+" floor area")
			var copy:Dictionary=JSON.parse_string(JSON.stringify(plan))
			check(absf(Brief.area(copy)-values[k])<.01,"Saved "+k+" dimensions")
			plan.rooms.clear()
			check(not Brief.fresh(k,2,variant).rooms.is_empty(),"Edited the cached "+k)
	for i in 5:
		var plan:=Brief.fresh("house",2,i-2)
		check(absf(Brief.area(plan)-[16.,24.,32.,48.,72.][i])<.01,"House band "+str(i))
	var warehouse:=building("warehouse",2)
	warehouse.houseDesignV354.plot=null
	var navigation:=Nav.new(-24,-24,49,49,func(_x,_z):return true)
	navigation.rebuild([warehouse],[])
	var approach:=Nav.door(warehouse)
	check(navigation.is_open(approach.x,approach.z),"An editor plan can have a null plot")
	var rect:=Parcel.local_bounds(warehouse,2)
	check(rect.size.x>=warehouse.houseDesignV354.extentX*2.-.1,"Cart hall roof must cover both aisles")
	var house:=building("house",2)
	house.x=warehouse.houseDesignV354.extentX+1.
	check(not Parcel.available(house,2,Parcel.index([warehouse],2)),"Warehouse should reserve its outer bay")
	house.x+=16.
	check(Parcel.available(house,2,Parcel.index([warehouse],2)),"A free site should stay free")

func doors()->void:
	for kind in ["hall","warehouse","smith","house","inn","market"]:
		var b:=building(kind,2,2 if kind=="house" else 0)
		var first:=Nav.door(b)
		var ref:=Vector2(first.x,first.z)
		for angle in [0.,PI*.5,PI,-PI*.25]:
			b.buildingRotationV228=angle
			var entrance:=Nav.door(b)
			check(ref.rotated(-angle).distance_to(Vector2(entrance.x,entrance.z))<.01,"Rotated entrance "+kind)
			var nav:=Nav.new(-36,-36,73,73,func(_x,_z):return true)
			nav.rebuild([b],[])
			check(nav.is_open(entrance.x,entrance.z),"%s door blocked at %f"%[kind,angle])
			check(nav.reachable({"x":-28.,"z":-28.},entrance),"No path to "+kind)
		b.accessEntry={"x":17.,"z":14.}
		check(Nav.door(b)==b.accessEntry,"An explicit gate takes priority for "+kind)

func map_buildings()->void:
	for age in 7:
		var hall:=building("hall",age)
		var trees:Array=World.clearances([hall],Vector2.ZERO,age,false)
		var design:Dictionary=hall.houseDesignV354
		check(trees[0].r>=Vector2(design.extentX,design.extentZ).length()*World.layout([hall],age).scale/3.9,"Map trees intersect roof at age "+str(age))
		var root3d:=World.build([hall],Vector3.ZERO,func(_at):return 0.,Vector2i.ZERO,age)
		check(root3d.get_child_count()>0,"Missing town hall on map at age "+str(age))
		for node in root3d.get_children():
			if not node is MultiMeshInstance3D:continue
			var batch:MultiMesh=node.multimesh
			# The headless dummy renderer always returns the identity when reading an instance.
			var pose:=World.metric_pose(hall.houseDesignV354,Vector3.ZERO,0.,true,World.layout([hall],age).scale)
			if DisplayServer.get_name()!="headless":
				check(batch.get_instance_transform(0).is_equal_approx(pose),"Wrong batch transform")
			var rect:AABB=pose*batch.mesh.get_aabb()
			var expected:float=hall.houseDesignV354.extentX*2.*.04*World.layout([hall],age).scale/4.5
			check(rect.size.x>=expected*.98 and rect.size.x<=expected*1.35,"Map hall width at age %s is %s, expected %s"%[age,rect.size.x,expected])
			check(absf(rect.get_center().x)<.05,"Displaced hall on map at age "+str(age))
		root3d.free()

func slopes()->void:
	var hill:=Detail.new()
	var sites:=0
	var flights:=0
	for kind in ["hall","warehouse","house","smith"]:
		var p:=Brief.fresh(kind,2)
		var model:=hill.create_designed_building(kind,2,p)
		for index in 25:
			var steep:=index>=15
			var grade:=Vector2.from_angle(index*.83)*((.19 if steep else .036)+.013*(index%5))
			var sample:=func(x:float,z:float)->float:return 3.+Vector2(x,z).dot(grade)
			model.position=Vector3(0.,3.,0.)
			model.rotation.y=float(index%8)*PI/4.
			Detail.Foundation.fit(model,p,sample)
			var walk:Array=model.get_meta("foundation_walk",[])
			check(not walk.is_empty() and model.has_node("HouseFoundation"),"No hillside base for "+kind)
			if walk.is_empty():continue
			sites+=1
			for corner in walk.front()[0]:
				check(sample.call(corner.x,corner.y)<=model.position.y+.01,"Raised floor cuts into terrain")
			check(model.get_meta("terraced_yard",false)==steep,"Only steep sites terrace the whole yard of "+kind)
			if steep and walk.size()>1:flights+=1
			check(absf(Brief.area(p)/Brief.target(kind,2)-1.)<.01,"Slope altered floor area")
		model.free()
	hill.free()
	check(sites==100 and flights>=20,"Expected both level landings and descending flights")
	print("Foundation sites ",sites,", flights ",flights)

func house_distribution()->void:
	const Sites=preload("res://scripts/house_site_plans.gd")
	var total:=0.
	var sizes:Dictionary={}
	var stock:={"wood":150.,"stone":140.,"clay":110.,"cutstone":50.,"boards":55.}
	var nav:=Nav.new(-113,-97,226,195,func(_x,_z):return true)
	var heights:=[]
	heights.resize(81)
	heights.fill(4.)
	for i in 100:
		var point:=Vector2((i%10-5)*12.,(i/10-5)*11.)
		var choice:=Sites.fit_automatic("house@2",point,[0.],nav,[],heights,stock,[1,0])
		check(choice.has("design"),"No house on a clear plot")
		if not choice.has("design"):continue
		var m:=Brief.area(choice.design)
		total+=m
		sizes[roundi(m)]=int(sizes.get(roundi(m),0))+1
	print("100 Iron Age house plans on free sites ",sizes," mean ",total/100.)
	check(sizes.size()>=3 and absf(total/100.-32.)<=3.2,"Iron Age average in range")

func deliveries()->void:
	var depot:=building("warehouse",2)
	for angle in [0.,PI*.5,-PI*.17]:
		depot.buildingRotationV228=angle
		var roads:=Nav.new(-36,-36,73,73,func(_x,_z):return true)
		roads.rebuild([depot],[])
		var doors_at:=Brief.loading_entries(depot)
		check(roads.loading_faces(depot).size()==2,"District deliveries use both real doors")
		check(doors_at.size()==2,"Warehouse must have two loading doors")
		for pt in doors_at:
			var start:=Vector2(pt.x,pt.z)+Vector2(0.,13.).rotated(-angle)
			var bay:Variant=roads.loading_bay(depot,{"x":start.x,"z":start.y})
			check(bay!=null and Vector2(bay.x,bay.z).distance_to(Vector2(pt.x,pt.z))<.75,"Choose the nearer bay")
			var route:Variant=roads.route({"x":start.x,"z":start.y},bay)
			check(route!=null,"Missing delivery route")

func changes_of_era()->void:
	var home:=building("house",1,1)
	var plan:Dictionary=home.houseDesignV354
	var before:=Brief.area(plan)
	var entrance:=Nav.door(home)
	plan.lotOrigin=plan.modelOrigin.duplicate()
	preload("res://scripts/household_courtyards.gd").renew_shell(plan,"house@2")
	check(plan.proportionsV1.age==2,"Repaired house style")
	check(absf(Brief.area(plan)-before)<.01,"A new wall kit cannot enlarge the original house")
	var gate:=Nav.door(home)
	check(Vector2(gate.x,gate.z).distance_to(Vector2(entrance.x,entrance.z))<.01,"Door moved during renovation")
	var overlapping:=Brief.fresh("house",2)
	overlapping.rooms.append(overlapping.rooms[0].duplicate(true))
	Brief.remeasure(overlapping)
	check(absf(overlapping.proportionsV1.area-32.)<.01,"Overlapping room counted twice")

func presets()->void:
	const Sites=preload("res://scripts/house_site_plans.gd")
	var nav:=Nav.new(-35,-35,71,71,func(_x,_z):return true)
	for tier in 3:
		var result:=Sites.fit_automatic("house@2",Vector2.ZERO,[0.],nav,[],[],{},[tier],
			PackedVector4Array(),3.,false,Callable(),Callable(),PackedVector2Array(),
			true,false,false,0.,"",false,"town",{},tier*2)
		check(result.has("design") and absf(Brief.area(result.design)-[16.,32.,72.][tier])<.01,"Preset "+str(tier))

func _initialize()->void:
	catalogue()
	editor_checks()
	comparison()
	doors()
	map_buildings()
	slopes()
	house_distribution()
	deliveries()
	changes_of_era()
	presets()
	preload("res://scripts/house_plan_model.gd").clear_cache()
	print("BUILDING_PROPORTIONS ",checks," checks, ",failures," failures")
	quit(1 if failures>0 else 0)
