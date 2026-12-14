extends SceneTree
## Default plans, editor choices, older saves and walking apertures must agree.
const Period=preload("res://scripts/house_period_styles.gd")
const Plan=preload("res://scripts/house_plan_geometry.gd")
const Walls=preload("res://scripts/house_plan_collision.gd")
const Collision=preload("res://scripts/house_collision.gd")
const Edit=preload("res://scripts/house_plan_edit.gd")
const Survey=preload("res://scripts/house_plan_survey.gd")
const Model=preload("res://scripts/house_plan_model.gd")
const View=preload("res://scripts/detail_view.gd")
const Properties=preload("res://scripts/city_properties.gd")
const Fittings=preload("res://scripts/property_fittings.gd")

const OPEN:=["cartwright","mason","pottery_kiln","tannery","weaver"]
const CLOSED:=["tailor","jeweler","silk_weaver","bakery","lumber"]
var checks:=0
var failures:=0

func check(ok:bool,what:String)->void:
	checks+=1
	if not ok:
		failures+=1
		push_error(what)

func clear_front(plan:Dictionary,cut:Dictionary)->void:
	var center:=Plan.point(cut.point)
	var edge:Dictionary=Plan.opening_hit(plan,center,"door").edge
	var axis:Vector2=edge.a.direction_to(edge.b)
	var width:=Plan.opening_width(cut,edge)
	check(width>3.*Plan.PX_PER_M,plan.id+" missing wide front")
	for ratio:float in [-.35,0.,.35]:
		var p:=(center+axis*width*ratio-Walls.origin(plan))/Plan.PX_PER_M
		var offset:=axis.orthogonal()*.5
		var clear:=true
		for line in Collision.resolved_walls(plan.id,{}):
			if Geometry2D.segment_intersects_segment(p-offset,p+offset,Vector2(line[0],line[1]),Vector2(line[2],line[3]))!=null:
				clear=false
		check(clear,plan.id+" work entrance is blocked")

func check_plan(kind:String,age:int)->void:
	var id:=View.designer_id(kind,age)
	check(id=="%s@%d"%[kind,age],"Wrong workshop "+id)
	var plan:=Period.get_plan(id)
	check(not plan.is_empty() and Collision.FITS.data.has(id),"Missing plan or scale "+id)
	if plan.is_empty():return
	var loaded:Dictionary=JSON.parse_string(JSON.stringify(plan))
	check(Collision.resolved_walls(id,{})==Walls.walls(loaded),"Changed barriers after reload "+id)
	var bill:=Survey.estimate(plan)
	check(not bill.is_empty() and bill==Survey.estimate(loaded),"Changed estimate after reload "+id)
	var business:={"type":kind}
	Properties.refresh_fittings(business,age)
	check(business.designQuality>=8 and Fittings.clear_entry(plan),"Incomplete workshop "+id+" "+str(business.designPoints))
	var geometry:=Plan.plan_geometry(plan)
	for i in plan.items.size():
		var fixture:Dictionary=plan.items[i]
		var at:=Plan.point(fixture.point)
		check(fixture.type in Edit.item_options(plan),id+" missing tool "+fixture.type)
		check(Edit.item_zone(plan,fixture.type,at,geometry)!="" and Edit.fits_items(plan.items,fixture.type,at,i),id+" misplaced "+fixture.type)
	var open:Array=plan.openings.filter(func(c):return c.style=="openWorkshop")
	check(open.size()==(1 if (age==3 and kind in OPEN) or (kind=="tannery" and age==4) else 0),id+" wrong front")
	for cut in open:clear_front(plan,cut)
	var model:=Model.new()
	model.rebuild(loaded,0)
	check(model.has_node("WorkshopFront")==(not open.is_empty()),id+" frame disagrees with plan")
	model.free()
	var inv:=Fittings.inventory(loaded)
	match kind:
		"tannery":
			check(inv.get("tanningVat",0)>=4 and inv.has("rack") and not inv.has("loom"),id+" missing leather trade")
		"weaver","silk_weaver":
			check(inv.has("loom") and inv.get("norseLoom",0)==1,id+" duplicated or missing loom")
		"pottery_kiln":
			check(plan.rooms[0].type=="round" and plan.rooms[1].type=="rect" and inv.has("kiln"),"Potter lost store or kiln")
		"bakery","jeweler":
			check(plan.openings.any(func(c):return c.style=="shopHatch"),id+" missing counter")
		"lumber":
			check(inv.has("workbench") and inv.has("longShelter"),"Missing timber shed")
		"tailor":
			check(inv.has("trestleTable") and not inv.has("loom"),"Missing cutting room")

func _initialize()->void:
	for kind:String in OPEN+CLOSED:check_plan(kind,3)
	for age in range(4,7):check_plan("tannery",age)
	var old:=Period.get_plan("tailor@3").duplicate(true)
	old.items.append({"type":"loom","point":{"x":710,"y":495}})
	var legacy:={"type":"tannery","houseDesignV354":old}
	check(View.building_design_id("tannery",3,old)=="tailor@3","Saved tailor shell discarded")
	check(Properties.actual_plan(legacy,3)==old,"Existing custom contents overwritten")
	var plain:=Period.get_plan("jeweler@3")
	var hatch:Dictionary=plain.openings.filter(func(c):return c.style=="shopHatch")[0]
	var point:=Plan.point(hatch.point)
	check(Plan.apply_opening(plain,point+Vector2(45,0),"door","plank").is_empty(),"Door overlaps counter")
	check(not Plan.apply_opening(plain,point,"window","shopHatch").is_empty(),"Counter cannot be removed")
	Model.clear_cache()
	print("WORKSHOP_PLANS ",checks," checks, ",failures," failures")
	quit(1 if failures else 0)
