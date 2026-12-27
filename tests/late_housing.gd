extends SceneTree
## godot --headless -s tests/late_housing.gd
const Brief=preload("res://scripts/building_proportions.gd")
const Workshop=Brief.WorkshopPlans
const Edit=Workshop.Edit
const Canvas=preload("res://scripts/house_plan_canvas.gd")
const Model=preload("res://scripts/house_plan_model.gd")
const Climate=preload("res://scripts/regional_architecture.gd")
const Drives=preload("res://scripts/workshop_drives.gd")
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
		check(Model.PeriodWorkplaces.build(model,tool,Vector3.ZERO),"Missing fixture "+tool)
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

func climate(kind:String,plan:Dictionary,era:int)->void:
	var before:=plan.duplicate(true)
	for zone:String in ["cold","dry","temperate","wet","monsoon"]:
		for material:String in ["wood","plank","clay","stone"]:
			var skin:=Climate.adapt(kind,era,plan,zone,material)
			check(skin.rooms==plan.rooms and skin.openings==plan.openings and skin.items==plan.items,"Altered plan "+plan.id)
			check(not Climate.Homes.needs_pitch(skin,era,zone),"Unsafe roof "+str([plan.id,zone,material]))
			zones+=1
	check(before==plan,"Regional cover mutated source")

func run()->void:
	for era in range(3,7):
		for variant in 5:
			var plan:=Brief.fresh("house",era,variant)
			sketch(plan,era)
			climate("house",plan,era)
		for kind:String in Workshop.MACHINE:
			if int(Brief.Rules.data.age.get(kind,0))>era:continue
			var id:=Brief.Period.designer_id(kind,era)
			placement(kind,Brief.Period.get_plan(id),kind+" "+id+" default")
			for variant in 3:
				var plan:=Brief.fresh(kind,era,variant)
				placement(kind,plan,kind+" "+str(era)+" #"+str(variant))
				if variant==0 and not plan.is_empty():
					sketch(plan,era)
					climate(kind,plan,era)
			motion(kind,era)
	for kind:String in ["watermill","windmill"]:motion(kind,3)
	print("LATE_HOUSING %d fitted plans · %d animated machines · %d seasonal envelopes · %d errors"%[tested,workshops,zones,bad])
	quit(0 if bad==0 else 1)
