extends SceneTree
const Expansion=preload("res://scripts/urban_expansion.gd")
const Growth=preload("res://scripts/residential_growth.gd")
const Survey=preload("res://scripts/outer_ring_survey.gd")
const Urban=preload("res://scripts/historic_urban.gd")
const Streets=preload("res://scripts/town_streets.gd")
const Nav=preload("res://scripts/local_navigation.gd")
var failures:=0
func check(ok:bool,label:String)->void:
	if not ok:
		failures+=1
		push_error(label)
	else:print("PASS ",label)

func building(kind:String,x:float,z:float)->Dictionary:
	return {"type":kind,"team":1,"ready":true,"hp":100.,"x":x,"z":z}

func _initialize()->void:
	run.call_deferred()

func run()->void:
	var ring:=[{"x":-27,"z":-12},{"x":27,"z":-12},{"x":27,"z":12},{"x":-27,"z":12}]
	var rows:=[]
	var town:={"team":1,"id":2,"c":3,"r":3,"economy":{"buildings":rows,"realms":[{},{"pop":60.}]},"stoneDefensePlanV166":{"outlineV176":ring,"slots":[]}}
	for i in 9:
		var b:=building("house",-20.+(i%5)*10.,-5. if i<5 else 5.)
		b.retainedLot=[{"x":-5.,"y":-5.},{"x":5.,"y":-5.},{"x":5.,"y":5.},{"x":-5.,"y":5.}]
		rows.append(b)
	rows.back().ready=false
	check(is_equal_approx(Expansion.occupancy(town,ring),.80),"Eight of ten plots occupied, no credit for construction")
	rows.append(rows.front().duplicate(true))
	check(is_equal_approx(Expansion.occupancy(town,ring),.80),"Overlapping yards count once")
	check(Urban.growth_phase(town,2,ring)=="core","No early spill")
	rows[8].ready=true
	check(is_equal_approx(Expansion.occupancy(town,ring),.90),"Ninth completed house reaches the threshold")
	check(Urban.growth_phase(town,2,ring)=="suburb","A rectangular walled town can grow at exactly 90 percent")
	rows[8].hp=0
	check(Urban.growth_phase(town,2,ring)=="core","Rubble reopens a core plot")
	var lot:={"type":"smith","plannedByCity":true,"x":31.,"z":20.}
	var layout:=Expansion.Layout.context(town,2,true)
	check(Growth.defer_outer_offer(lot,town,town,layout,true),"Workshop listing waits for infill")
	lot.plannedByCity=false
	check(not Growth.defer_outer_offer(lot,town,town,layout,true),"Player land orders are preserved")
	var gate:=building("woodgate",0,12)
	var dock:=building("dock",24,56)
	dock.landEntry={"x":24,"z":47}
	town.stoneDefensePlanV166.slots=[building("woodgate",0,-12),gate]
	rows.append(dock)
	var axis:=Expansion.corridor(town)
	check(axis.port and axis.gate==Vector2(0,12) and axis.end==Vector2(24,47),"Choose the port gate and use the dry landing")
	check(Expansion.in_suburb(axis,Vector2(15,35)) and not Expansion.in_suburb(axis,Vector2(-20,-40)),"Gate suburb grows towards the quay")
	check(Expansion.gate_plots(axis,0)!=Expansion.gate_plots(axis,1),"Failed frontage searches reach new plots on retry")
	for i in 8:
		rows.append(building("house" if i<5 else "smith",float(i%4)*11.-14.,float(i/4)*12.+26.))
	rows.back().ready=false
	check(not Survey.suburb_demand(town).ready,"Seven completed buildings do not trigger a second wall")
	rows.back().ready=true
	check(Survey.suburb_demand(town).ready,"Eight neighbouring homes and workshops warrant a second wall")
	rows.back().z=-45.
	check(not Survey.suburb_demand(town).ready,"A scattered workshop does not count towards the gate neighbourhood")
	rows.back().z=38.
	rows.append(gate)
	for i in ring.size():
		var a:=Survey.Terrain.point(ring[i])
		var b:=Survey.Terrain.point(ring[(i+1)%ring.size()])
		var n:=ceili(a.distance_to(b)/7.)
		for j in n:
			var p:=a.lerp(b,(j+.5)/n)
			var panel:=building("palisade",p.x,p.y)
			panel.wallAngleV175=-a.direction_to(b).angle()
			panel.palisadeSpanV167=a.distance_to(b)/n
			if gate.x!=p.x or gate.z!=p.y:rows.append(panel)
	var survey:=Survey.new()
	var flat:=func(_x,_z):return true
	check(survey.begin(town,func(_x,_z):return "land",flat,func(_panel):return true,false),"Occupied gate starts a compact survey")
	var result:={}
	for i in 200:
		result=survey.advance()
		if result.done or survey.survey_phase!="gate":break
	var plan:Dictionary=result.get("plan",{})
	check(plan.get("protectedSuburbBuildingsV204",0)==8 and plan.get("sharedLength",0)>0 and plan.get("slots",[]).any(func(s):return s.type=="woodgate"),"New enclosure shields the whole cluster and reuses the gate arc")
	var course:=[{"x":-32,"z":0},{"x":-32,"z":52},{"x":32,"z":52},{"x":32,"z":0}]
	var land:=func(_x,z):return z<=40.
	var shore:=Survey.shore_cut(course,func(_x,z):return "water" if z>40. else "land",land)
	check(shore.has("skip") and shore.coast.all(func(p):return p.z>40.) and shore.points.all(func(p):return p.z<=40.),"Coastal ends stop on land and the natural barrier stays in water")
	var broken:=func(x,z):return z<=40. or absf(x)<4.
	check(Survey.shore_cut(course,func(x,z):return "land" if broken.call(x,z) else "water",broken).is_empty(),"Reject a beach with a walkable gap in the middle")
	var links:=Streets.connections([building("market",0,-15),gate,dock])
	check(links.any(func(l):return l.kind=="quay-road") and links.any(func(l):return l.kind=="market-approach"),"Both legs of the market road exist")
	var nav:=Nav.new(-50,-60,101,121,func(_x,_z):return true)
	nav.bind_world({})
	var route:Array=nav.route(dock.landEntry,gate)
	Streets.grade(nav,route,38.)
	var level:float=nav.road_strength(nav.index(24,47))
	Streets.grade(nav,route,12.)
	check(level==38. and nav.road_strength(nav.index(24,47))==level,"Grading is idempotent and preserves stronger roads")
	print("URBAN EXPANSION failures=",failures)
	quit(1 if failures else 0)
