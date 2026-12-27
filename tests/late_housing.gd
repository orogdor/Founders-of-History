extends SceneTree
## godot --headless -s tests/late_housing.gd
const Brief=preload("res://scripts/building_proportions.gd")
const Workshop=Brief.WorkshopPlans
const Edit=Workshop.Edit
const Canvas=preload("res://scripts/house_plan_canvas.gd")
const Model=preload("res://scripts/house_plan_model.gd")
const Climate=preload("res://scripts/regional_architecture.gd")
const Drives=preload("res://scripts/workshop_drives.gd")
const Nav=preload("res://scripts/local_navigation.gd")
var roads:=Nav.new(-42,-42,85,85,func(_x,_y):return true)
var bad:=0
var workshops:=0
var tested:=0
var zones:=0

func _initialize()->void:run.call_deferred()

func check(ok:bool,what:String)->void:
	if ok:return
	if bad<30:push_error(what)
	bad+=1

func sketch(plan:Dictionary,era:int)->void:
	var draw:=Canvas.new()
	draw.size=Vector2(483,366)
	draw.load_design(plan,era)
	var centre:=draw.size*.5
	var at:=draw.plan_position(centre)
	draw.zoom_at(centre,2.25)
	check(draw.plan_position(centre).distance_to(at)<.001,"Anchor shifted on zoom")
	draw.begin_pan(centre)
	draw.view_offset-=Vector2(30,40)
	draw.clamp_view()
	check((draw.plan_transform()*draw.plan_position(centre)).distance_to(centre)<.001,"Pan hit testing")
	var changed:=plan.duplicate(true)
	changed.items.pop_back()
	draw.apply_design(changed)
	draw.undo()
	check(draw.design==plan,"Undo changed old plan")
	draw.redo()
	check(draw.design==changed,"Redo changed revised plan")
	draw.load_design(JSON.parse_string(JSON.stringify(plan)),era)
	check(is_equal_approx(Brief.area(plan),Brief.area(draw.design)),"Reload changed plan scale")
	for room:Dictionary in plan.rooms:
		for point:Vector2 in Brief.Geo.room_polygon(room):
			check(draw.sheet.has_point(point),"Off canvas "+str(plan.id))
	draw.free()

func placement(kind:String,plan:Dictionary,label:String)->void:
	if plan.is_empty():
		check(false,"No plan: "+label)
		return
	var spec:String=Workshop.MACHINE[kind]
	var count:=0
	for i in plan.items.size():
		var item:Dictionary=plan.items[i]
		if item.type!=spec:continue
		count+=1
		var point:=Brief.Geo.point(item.point)
		var dims:Array=Edit.Catalog.data.itemSizes[spec]
		var size:=Vector2(dims[0],dims[1])
		check(Edit.fits_items(plan.items,spec,point,i),"Furniture overlap: "+label)
		var safety:=Rect2(point-size/2.,size).grow(.94*Brief.Geo.units_per_m(plan))
		for opening:Dictionary in plan.openings:
			if opening.type=="door":check(not safety.has_point(Brief.Geo.point(opening.point)),"Door blocked: "+label)
		check(Edit.item_zone(plan,spec,point)=="house","Outside: "+label)
	check(count==1,"Expected one machine: "+label)
	var duplicate:=plan.duplicate(true)
	Workshop.fit(duplicate,kind)
	check(plan==duplicate,"Machine duplicated: "+label)
	tested+=1

func motion(kind:String,era:int)->void:
	var model:=Model.new()
	model.design_period=era
	model.texture_variant=0
	var mill:=kind in ["windmill","watermill"]
	if mill:
		var wheel:=Node3D.new()
		wheel.name="MillSails" if kind=="windmill" else "IronMillWheel"
		model.add_child(wheel)
	else:
		var tool:String=Workshop.MACHINE[kind]
		var plan:=Brief.fresh(kind,era)
		var chosen:int=plan.items.find_custom(func(item):return item.type==tool)
		check(chosen>=0,"Missing fixture "+tool)
		if chosen>=0:model.add_plan_item(plan,plan.items[chosen],[],era,3.8,false)
		check(model.find_children("*","MeshInstance3D",true,false).size()>12,"Too little geometry "+tool)
		Model.PeriodBatches.compact(model)
		workshops+=1
	var sample:Node3D=model.duplicate()
	root.add_child(sample)
	var controller:=Drives.new()
	controller.register(sample,kind,0)
	var jobs:={"job:0":{"kind":kind,"working":true}}
	var buildings:=[{"type":kind,"ready":true,"hp":100,"assigned":1,"efficiency":1.}]
	check(controller.mechanisms.size()==1,"No machinery "+kind)
	if not controller.mechanisms.is_empty():
		var part:Node3D=controller.mechanisms[0].parts[0]
		var start:=part.transform
		controller.advance(jobs,buildings,14.,null)
		controller.advance(jobs,buildings,14.1,null)
		var moved:=part.transform
		check(not moved.is_equal_approx(start),"Frozen "+kind)
		buildings[0].disabled=true
		controller.advance(jobs,buildings,16.,null)
		buildings[0].disabled=false
		jobs["job:0"].offDuty=true
		controller.advance(jobs,buildings,16.1,null)
		check(part.transform.is_equal_approx(moved),"Off-shift movement "+kind)
		jobs["job:0"].offDuty=false
		var camera:=Camera3D.new();root.add_child(camera)
		camera.position=Vector3.RIGHT*250.
		controller.advance(jobs,buildings,16.2,camera)
		check(part.transform.is_equal_approx(moved)!=mill,"Incorrect far update "+kind)
		camera.position=Vector3.ZERO
		controller.advance(jobs,buildings,16.3,camera)
		check(not part.transform.is_equal_approx(moved),"Failed to resume "+kind)
		camera.free()
	sample.free();model.free()

func access(kind:String,plan:Dictionary,era:int)->void:
	var label:=kind+"@"+str(era)
	var site:={"type":kind,"id":1,"x":0.,"z":0.,"ready":true,"hp":100.,"team":0,"houseDesignV354":plan}
	for yaw:float in [0.,PI*.68]:
		site.buildingRotationV228=yaw
		roads.rebuild([site],[])
		var gate:=Nav.door(site)
		check(roads.is_open(gate.x,gate.z) and roads.reachable({"x":-39.,"z":-39.},gate),"Unreachable entrance "+label)
	var doors:=0
	var radius:=Brief.Geo.units_per_m(plan)*.33
	for door:Dictionary in plan.openings:
		if door.type!="door":continue
		doors+=1
		var point:=Brief.Geo.point(door.point)
		for fixture:Dictionary in plan.items:
			if fixture.type not in ["bed","bench","table","chest","norseHearth","hearthStove","norseSleepingBench","shelf","desk"] and fixture.type not in Edit.Catalog.data.machineItems:continue
			var dims:Array=Edit.Catalog.data.itemSizes.get(fixture.type,[20,20])
			var centre:=Brief.Geo.point(fixture.point)
			var size:=Vector2(dims[0],dims[1])
			check(not Rect2(centre-size*.5,size).grow(radius).has_point(point),"%s blocks doorway %s"%[fixture.type,label])
	check(doors>0,"No door "+label)

func climate(kind:String,plan:Dictionary,era:int)->void:
	var before:=plan.duplicate(true)
	for zone:String in ["cold","dry","temperate","wet","monsoon"]:
		for material:String in ["wood","plank","clay","stone"]:
			var skin:=Climate.adapt(kind,era,plan,zone,material)
			check(skin.rooms==plan.rooms and skin.openings==plan.openings and skin.items==plan.items,"Altered plan "+plan.id)
			check(not Climate.Homes.needs_pitch(skin,era,zone),"Unsafe roof "+str([plan.id,zone,material]))
			zones+=1
	check(before==plan,"Regional cover mutated source")

func gated_entry()->void:
	var plan:=Brief.Period.get_plan("house@4").duplicate(true)
	var yard:=[Vector2(70,-130),Vector2(890,-130),Vector2(890,748),Vector2(704,748),Vector2(470,748),Vector2(70,748)]
	for i in yard.size():
		plan.fences.append({"kind":"gateLine" if i==3 else "stoneLine","open":false,"domesticWall":true,
			"a":Brief.Geo.dict_point(yard[i]),"b":Brief.Geo.dict_point(yard[(i+1)%yard.size()])})
	var site:={"type":"house","x":0.,"z":0.,"ready":true,"hp":100.,"team":0,"houseDesignV354":plan,"buildingRotationV228":.28,"shellScale":[1.25,1.3,1.15]}
	var saved:=site.duplicate(true)
	var door:=Nav.door(site)
	var point:=Vector2(door.x,door.z)
	var origin:=Nav.FenceCollision.origin(plan)
	var local:=Brief.local_point(plan.merged({"modelOrigin":Brief.Geo.dict_point(origin)},true),Brief.Geo.point(plan.openings[0].point))
	check(point.distance_to((local*Vector2(1.25,1.15)+Vector2.DOWN*1.35).rotated(-.28))<.01,"Wrong rotation or scale on the step")
	check(saved==site,"Computing a step altered the plan")
	roads.rebuild([site],[])
	var outside:={"x":0.,"z":30.}
	check(not roads.reachable(outside,door),"Closed private yard was bypassed")
	plan.fences[3].open=true
	roads.rebuild([site],[])
	check(roads.reachable(outside,door),"Open private gate blocked")
	site.accessEntry={"x":3.,"z":16.}
	check(Nav.door(site)==site.accessEntry,"Assigned entrance lost priority")
	site.landEntry={"x":1.,"z":12.}
	check(Nav.door(site)==site.landEntry,"Shoreline access lost priority")
	for special:String in ["watchtower","stonetower","gatehouse","woodgate","dock","harbor","field","bridge","theater"]:
		check(not Nav.drawn_rooms({"type":special},plan),"Overrode "+special)
	const Housing=preload("res://scripts/housing_rules.gd")
	var owner:={"team":0,"residentialGrowth":true}
	var lot:={"type":"house","plannedByCity":true}
	check(not Housing.may_settle_offer(owner,lot),"Loaded auto-plot granted a permit")
	lot.plannedByCity=false
	check(Housing.may_settle_offer(owner,lot),"Player-granted plot blocked")
	owner.privateHomeConstruction=false
	check(not Housing.may_settle_offer(owner,lot),"Construction ban ignored")

func run()->void:
	gated_entry()
	for era in range(3,7):
		access("house",Brief.Period.get_plan("house@"+str(era)),era)
		for variant in range(-2,3):
			var plan:=Brief.fresh("house",era,variant)
			sketch(plan,era)
			climate("house",plan,era)
			access("house",plan,era)
		for kind:String in Workshop.MACHINE:
			if int(Brief.Rules.data.age.get(kind,0))>era:continue
			var id:=Brief.Period.designer_id(kind,era)
			placement(kind,Brief.Period.get_plan(id),kind+" "+id+" default")
			access(kind,Brief.Period.get_plan(id),era)
			for variant in 3:
				var plan:=Brief.fresh(kind,era,variant)
				placement(kind,plan,kind+" "+str(era)+" #"+str(variant))
				if not plan.is_empty():access(kind,plan,era)
				if variant==0 and not plan.is_empty():
					sketch(plan,era)
					climate(kind,plan,era)
			motion(kind,era)
	for kind:String in ["watermill","windmill"]:motion(kind,3)
	print("LATE_HOUSING %d fitted plans · %d animated machines · %d seasonal envelopes · %d errors"%[tested,workshops,zones,bad])
	quit(0 if bad==0 else 1)
