extends SceneTree
## godot --headless -s res://tests/historical_building_plans.gd
const Navigation=preload("res://scripts/local_navigation.gd")
const Yard=preload("res://scripts/house_domestic_yard.gd")
const Brief=preload("res://scripts/building_proportions.gd")
const History=preload("res://scripts/historical_building_plans.gd")
const Geo=preload("res://scripts/house_plan_geometry.gd")
const Beams=preload("res://scripts/structural_bays.gd")
const Upper=preload("res://scripts/house_plan_model.gd")
var failures:=0
var checks:=0
var seen:Dictionary={}

func check(test:bool,what:String)->void:
	checks+=1
	if not test:
		failures+=1
		if failures<=40:push_error(what)

func contained(p:Dictionary,point:Vector2,outline:PackedVector2Array)->bool:
	return Geo.inside(point,outline) or not Geo.nearest_wall(point,Geo.edges(outline),.01*Geo.units_per_m(p)).is_empty()

func verify_plan(age:int,kind:String,variant:int,s:Dictionary)->void:
	var title:="%d/%s/%d "%[age,kind,variant]
	var p:=Brief.fresh(kind,age,variant)
	if age==0 and kind=="house":
		check(p.is_empty(),"Stone Age house should keep the original kit")
		p=Brief.Period.get_plan("house")
		check(p.rooms[0].type=="round","Original village changed")
		check(absf(Brief.area(p)-History.floors(s))<.02,"Stone house diameter")
		if variant==0:
			var roads:=Navigation.new(-16,-16,33,33,func(_x,_y):return true)
			for i in 12:
				var site:={"id":1,"type":"house","team":0,"hp":100.,"x":0.,"z":0.,"ready":true,
					"buildingRotationV228":TAU*float(i)/12.,"houseDesignV354":p}
				roads.rebuild([site],[])
				var door:=Navigation.door(site)
				check(roads.is_open(door.x,door.z) and roads.reachable({"x":-12.,"z":-12.},door),"Rotated stone entrance "+str(i))
		return
	check(p.get("historicalPlanV1","")==s.ref,title+"source lost")
	var factor:float=Brief.HOMES[variant+2] if kind=="house" else 1.
	check(absf(Brief.area(p)-History.floors(s)*factor)<.025,title+"unintended footprint change")
	var yard:=PackedVector2Array()
	for q:Dictionary in p.yard:yard.append(Geo.point(q))
	check(yard.size()>=4 and not Geometry2D.triangulate_polygon(yard).is_empty(),title+"invalid title")
	var shape:=Geo.plan_geometry(p)
	for room in shape.floors:
		for v in room:check(contained(p,v,yard),title+"floor outside land")
	var paths:=Yard.paths(p)
	check(not paths.is_empty(),title+"no path to street")
	var exterior:=0
	var internal:=0
	for edge in shape.walls:
		for run in Geo.split_wall(edge,p):
			if run.get("opening",{}).get("type")!="door":continue
			if edge.group=="outer":exterior+=1
			else:internal+=1
	check(exterior>0,title+"missing street entrance")
	var yard_objects:=0
	for item in p.items:
		var at:=Geo.point(item.point)
		check(contained(p,at,yard),title+"outside courtyard: "+item.type)
		if not shape.floors.any(func(f):return Geo.inside(at,f)):
			yard_objects+=1
			for path in paths:
				check(Geo.closest(at,path.start,path.end).distance_to(at)>.75*Geo.units_per_m(p),title+"blocked path by "+item.type)
		check(preload("res://data/house_editor_catalog.json").data.items.has(item.type),title+"unknown item: "+item.type)
	if variant==0:
		check(yard_objects>0,title+"empty working yard")
		if s.get("sideEntry",false):
			check(internal==1 and p.openings[0].point.x<p.rooms[0].a.x,title+"no lateral porch")
			check(absf(p.openings[1].spanPx/Geo.units_per_m(p)-1.0668)<.001,title+"chancel arch width")
		if s.has("partition") or s.has("roomsAcross"):check(internal>0,title+"blocked partition")
		if s.get("peristyle",false):
			check(exterior==22 and paths.size()==1,title+"gallery openings or gate")
			var wings:=History.ranges(s)
			check(is_equal_approx(wings[1].size.y,24.75) and is_equal_approx(wings[2].position.x-wings[1].end.x,9.9),title+"court axes")
		if s.has("cells"):check(internal==int(s.cells)*2,title+"dormitory doors")
		if s.has("loft"):
			var upstairs:=Upper.upper_plan(p)
			check(upstairs.get("upperLevel",false),title+"missing floor")
			check(absf(Brief.area(upstairs)-Brief.area(p))<.025,title+"unsupported upper room")
			var start:=Geo.point(p.upper.stairs.start)
			var stop:=Geo.point(p.upper.stairs.end)
			check(contained(p,start,yard) and contained(p,stop,yard),title+"stairs off parcel")
			for fence in p.fences:
				var at:=Geo.closest(start,Geo.point(fence.a),Geo.point(fence.b))
				check(start.distance_to(at)>=1.25*Geo.units_per_m(p),title+"no landing by fence")
			check(not shape.floors.any(func(f):return Geo.inside(start,f)),title+"stairs inside wall")
			var entrance:Dictionary=p.openings.filter(func(o):return o.group=="outer" and o.type=="door").front()
			check(Geo.point(entrance.point).distance_to(Geo.closest(Geo.point(entrance.point),start,stop))>1.3*Geo.units_per_m(p),title+"blocked entrance")
		if s.has("beds"):check(p.items.filter(func(i):return i.type=="bed").size()==s.beds,title+"sick beds")
		if s.has("vats"):check(p.items.filter(func(i):return i.type=="tanningVat").size()==12,title+"vat count")
		if kind in ["coal","nitrate"]:
			check(not p.items.any(func(i):return i.type in ["shaft","ore"]),title+"incorrect mine fixtures")
		if kind=="pasture":check(p.fences.size()>=5,title+"no paddock")
	var copy:Dictionary=JSON.parse_string(JSON.stringify(p))
	check(absf(Brief.area(copy)-Brief.area(p))<.001,title+"area changed on save")
	check(copy.get("historicalPlanV1","")==s.ref,title+"source changed on save")

func _initialize()->void:
	var total:=0
	for age in 4:
		var count:=0
		for kind:String in Brief.Table.data.types:
			var s:=History.survey_for(kind,age)
			if Brief.Rules.data.age[kind]>age or not Brief.Table.data.types[kind].has("percent"):
				check(s.is_empty(),"Override before unlock or dynamic geometry "+kind)
				continue
			count+=1
			check(not s.is_empty(),"Missing "+kind+" at "+str(age))
			if s.is_empty():continue
			var source:Dictionary=History.Catalog.data.sources.get(s.ref,{})
			seen[s.ref]=true
			check(not str(source.get("work","")).is_empty() and source.get("location","").length()>20,"Incomplete citation "+s.ref)
			check(source.get("basis","") in ["dimension","axis","area","ratio","scale","type"],"Unknown basis "+s.ref)
			for analogy:String in s.get("secondary",[]):
				check(History.Catalog.data.sources.has(analogy),"Missing secondary source "+analogy)
			for m:Array in s.get("measures",[]):
				var span:float=s.bays[int(m[1])][{"diameter":0,"w":2,"d":3}[m[2]]]
				check(History.Catalog.data.sources.has(m[0]),"Missing module reference "+m[0])
				check(absf(span-m[3]*m[4])<.001,"Wrong reference dimension for "+kind+" "+m[0])
			for variant in (range(-2,3) if kind=="house" else [0,1,2]):
				verify_plan(age,kind,variant,s)
		check(count==[13,31,43,60][age],"Unexpected era coverage "+str(age))
		total+=count
	for age in range(4,7):
		for kind:String in Brief.Table.data.types:check(History.survey_for(kind,age).is_empty(),"Unexpected change to later age "+kind)
	# In a U-shaped roof two disjoint trusses share an axis. The intervening
	# court must remain free of beams even when the plan comes from the editor.
	var u:=PackedVector2Array([Vector2(0,0),Vector2(8,0),Vector2(8,12),Vector2(6,12),Vector2(6,3),Vector2(2,3),Vector2(2,12),Vector2(0,12)])
	var ties:=Beams.clipped_beams(u,1)
	check(ties.size()==2,"Beam spans open courtyard")
	for ends in ties:check(is_equal_approx(ends[0].distance_to(ends[1]),2.),"Clipped beam length")
	print("HISTORICAL_PLANS ",total," ground plans, ",seen.size()," references, ",checks," checks, ",failures," failures")
	quit(1 if failures>0 else 0)
