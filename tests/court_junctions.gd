extends SceneTree
# Regression checks for surveyed houses, gates, galleries and range roofs.
const Brief=preload("res://scripts/building_proportions.gd")
const Fence=preload("res://scripts/house_fence.gd")
const Geo=preload("res://scripts/house_plan_geometry.gd")
const Ranges=preload("res://scripts/medieval_ranges.gd")
const Roof=preload("res://scripts/historical_roof_mesh.gd")
const Profiles=preload("res://scripts/envelope_profiles.gd")
const Model=preload("res://scripts/house_plan_model.gd")
var failures:=0
var checks:=0

func check(ok:bool,label:String)->void:
	checks+=1
	if not ok:
		failures+=1
		push_error(label)

func yard()->void:
	var u:=Geo.PX_PER_M
	var a:=Geo.dict_point(Vector2(-1.3,.5)*u)
	var b:=Geo.dict_point(Vector2(5.3,.5)*u)
	var c:=Geo.dict_point(Vector2(5.7,.5)*u)
	var d:=Geo.dict_point(Vector2(7.7,.5)*u)
	var p:={"streetLineV1":true,"rooms":[{"type":"rect","a":{"x":0.,"y":-300.},"b":{"x":4.*u,"y":0.}}],
		"openings":[{"type":"door","group":"outer","point":{"x":2.*u,"y":0.}}],
		"fences":[{"domesticWall":true,"kind":"stoneLine","a":{"x":-280.,"y":.5*u},"b":a},
		{"domesticWall":true,"kind":"stoneLine","a":b,"b":c},{"kind":"gateLine","a":c,"b":d,"open":true}]}
	var connected:=Fence.front_returns(p)
	check(connected.size()==5 and p.fences.size()==3,"return both free ends without mutating save")
	var outline:=Geo.edges(Geo.room_polygon(p.rooms[0]))
	for end in connected.slice(3):
		check(not Geo.nearest_wall(Geo.point(end.b),outline,.01).is_empty(),"ends against wall")
	p.fences=connected
	check(Fence.front_returns(p)==connected,"returns must not regrow")
	check(Fence.layout(p).any(func(f):return f.kind=="gateLine" and f.a==c and f.b==d),"gate is unchanged")
	p.fences=connected.slice(0,2)
	check(Fence.front_returns(p).size()==2,"preserve the only side passage")
	p.fences=connected.slice(0,3)
	p.streetLineV1=false
	check(Fence.front_returns(p).size()==3,"manual plot")

func flights()->void:
	for kind in ["guildhall","keep","house","merchant_house","hall","weaver"]:
		for variant in ([0] if kind=="house" else [0,1,2]):
			var p:=Brief.fresh(kind,3,variant)
			var steps:Dictionary=p.upper.stairs
			var route:=Geo.stair_segments(steps)
			check(route.size()==2,kind+" has a landing")
			if route.size()!=2:continue
			var run:Vector2=route[0][1]-route[0][0]
			var turn:Vector2=route[1][1]-route[1][0]
			check(absf(run.dot(turn))<.001 and turn.length()<=Geo.units_per_m(p),kind+" turns to wall")
			check(run.length()>3.*Geo.units_per_m(p),kind+" usable flight")
			for door in p.openings:
				if door.type!="door" or door.group!="outer":continue
				var at:=Geo.point(door.point)
				check(at.distance_to(Geo.closest(at,route[0][0],route[0][1]))>1.3*Geo.units_per_m(p),kind+" clear entry")
	var guild:=Brief.fresh("guildhall",3)
	var before:=guild.duplicate(true)
	var r:=Geo.room_polygon(before.rooms[0])
	var top:=r[3].lerp(r[2],.19)
	before.upper.stairs={"end":Geo.dict_point(top),"start":Geo.dict_point(top+Vector2.DOWN*250.)}
	for cut in before.upper.openings:
		if cut.type=="door":cut.point=before.upper.stairs.end
	var repaired:=Ranges.fitted_stairs(before)
	check(repaired.upper.stairs==guild.upper.stairs and not before.upper.stairs.has("alongWall"),"old surveyed stairs")
	before.upper.stairs.start.x+=24.
	check(Ranges.fitted_stairs(before)==before,"custom stair preserved")

func roofs()->void:
	for kind in ["university","monastery"]:
		var p:=Brief.fresh(kind,3)
		var model:=Model.new()
		model.rebuild(p)
		var peaks:={}
		var surfaces:=0
		for child in model.get_children():
			if not child.name.begins_with("RoofDeck"):continue
			var pts:PackedVector3Array=child.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
			var high:float=child.mesh.get_aabb().end.y
			var seen:={}
			for pt in pts:
				if absf(pt.y-high)<.002:seen[Vector3i((pt*100.).round())]=true
			for key in seen:peaks[key]=int(peaks.get(key,0))+1
			surfaces+=1
		check(surfaces==8 and peaks.size()==4,kind+" complete ring")
		for count in peaks.values():check(count==4,kind+" hip and valley meet")
		model.free()
		p.rooms[1].a.y+=30.
		check(Roof.court_rects(p).is_empty(),kind+" no false roof across a gap")

func _initialize()->void:
	yard()
	flights()
	roofs()
	var house:={"id":"house@3","roofClimate":"monsoon"}
	check(Profiles.facade(house,3,"norseTimber")=="medievalLime","framed infill")
	house.roofClimate="cold"
	check(Profiles.facade(house,3,"plank")=="wood","cold weather logs")
	check(Profiles.facade({"id":"lumber@3","proportionsV1":{"form":"shed","area":25.}},3,"plank")=="plank","service shed")
	print("COURT_JUNCTIONS ",checks," checks, ",failures," failures")
	quit(int(failures>0))
