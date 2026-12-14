extends SceneTree

const Properties=preload("res://scripts/city_properties.gd")
const Fittings=preload("res://scripts/property_fittings.gd")
const Edit=preload("res://scripts/house_plan_edit.gd")
const Geometry=preload("res://scripts/house_plan_geometry.gd")
const Period=preload("res://scripts/house_period_styles.gd")
const Rules=preload("res://data/build_rules.json")
const Economy=preload("res://data/economy.json")
var failures:Array[String]=[]

func check(condition:bool,message:String)->void:
	if not condition:
		failures.append(message)
		push_error(message)

func can_place(plan:Dictionary,option:String,geometry:Dictionary)->bool:
	for item:Dictionary in plan.items:
		if item.type==option and not Edit.item_zone(plan,option,Geometry.point(item.point),geometry).is_empty():return true
	for x in range(120,841,32):
		for y in range(80,561,32):
			if not Edit.item_zone(plan,option,Vector2(x,y),geometry).is_empty():return true
	return false

func check_default_fittings(id:String,plan:Dictionary,palette:Array)->void:
	var floors:Array[Dictionary]=[plan]
	if plan.get("upper") is Dictionary:
		var upstairs:=plan.merged(plan.upper,true)
		upstairs.merge({"plot":null,"yard":null,"pier":null,"openSite":false},true)
		floors.append(upstairs)
	for floor_plan in floors:
		var geometry:=Geometry.plan_geometry(floor_plan)
		for item:Dictionary in floor_plan.get("items",[]):
			check(item.type in palette,"%s lacks its default %s in the editor"%[id,item.type])
			var zone:=Edit.item_zone(floor_plan,item.type,Geometry.point(item.point),geometry)
			check(not zone.is_empty(),"%s cannot restore its default %s at %s"%[id,item.type,item.point])

func _initialize()->void:
	var inspected:Dictionary={}
	for id:String in Edit.Catalog.data.choices:
		var plan:=Period.get_plan(id)
		var geometry:=Geometry.plan_geometry(plan)
		check_default_fittings(id,plan,Edit.Catalog.data.choices[id])
		var usable:Dictionary={}
		for option:String in Edit.Catalog.data.choices[id]:
			if can_place(plan,option,geometry):usable[option]=true
			else:check(false,"%s has no placement for %s"%[id,option])
		check(usable.size()>=10,"%s has only %d distinct placeable fittings"%[id,usable.size()])
		inspected[id]=usable
	for age in 7:
		for kind:String in Economy.data.buildings:
			if int(Rules.data.age.get(kind,0))>age:continue
			# DetailView builds the civic post from the barracks plan.
			var shell:="barracks" if kind=="civic_watch_house" else kind
			var id:=Period.designer_id(shell,age)
			check(inspected.has(id) and Period.age_of(id)==age,"%s lacks an age-%d palette"%[kind,age])
			var available:Dictionary=inspected.get(id,{})
			for role:Array in Fittings.functions_for(shell,age):
				check(Fittings.has_any(available,role),"%s lacks a functional fitting at age %d"%[kind,age])
	var home:Dictionary={"type":"house","houseDesignV354":{"id":"house","items":[]}}
	Properties.refresh_fittings(home,0)
	check(home.designQuality==1,"An empty plan starts at one")
	var equipped:=Period.get_plan("house").duplicate(true)
	equipped.items=[{"type":"bed","point":{"x":400,"y":240}},{"type":"table","point":{"x":495,"y":270}},{"type":"shelf","point":{"x":550,"y":240}},{"type":"basket","point":{"x":480,"y":220}},{"type":"bench","point":{"x":538,"y":526}},{"type":"periodGarden","point":{"x":345,"y":515}}]
	home.houseDesignV354=equipped
	Properties.refresh_fittings(home,0)
	check(home.designQuality==10 and is_equal_approx(home.fixtureOutput,1.2),"Complete house earns ten")
	equipped.items.append(equipped.items[0].duplicate(true))
	Properties.refresh_fittings(home,0)
	check(home.designQuality==10,"Copies of a fixture do not add points")
	var door:Dictionary=equipped.openings.filter(func(entry):return entry.type=="door")[0]
	equipped.items.append({"type":"crate","point":door.point})
	Properties.refresh_fittings(home,0)
	check(home.designQuality==9,"Blocking the entrance costs a point")
	print("PROPERTY_DESIGN_QUALITY ",inspected.size()," palettes, ",failures.size()," failures")
	quit(1 if not failures.is_empty() else 0)
