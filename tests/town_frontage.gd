extends SceneTree
const Housing=preload("res://scripts/ai_housing.gd")
const Streets=preload("res://scripts/town_streets.gd")
const Discoveries=preload("res://scripts/world_discoveries.gd")
const Nav=preload("res://scripts/local_navigation.gd")
const Builder=preload("res://scripts/builder_sim.gd")
const Sites=preload("res://scripts/house_site_plans.gd")
const Ground=preload("res://scripts/settlement_ground.gd")
var checks:=0
var failures:=0
func check(value:bool,message:String)->void:
	checks+=1
	if not value:failures+=1;push_error(message)
func _initialize()->void:
	var civic:Array=[{"type":"hall","x":0.,"z":0.,"hp":350.}]
	var yaw:float=Housing.frontage_yaws(Vector2(24,0),civic,{})[0]
	check(Vector2(sin(yaw),cos(yaw)).dot(Vector2.LEFT)>.99,"A village house entrance faces its shared center")
	var road:Dictionary={Vector2i(2,1):[Vector2(24,18)]}
	yaw=Housing.frontage_yaws(Vector2(24,0),civic,road)[0]
	check(Vector2(sin(yaw),cos(yaw)).dot(Vector2.DOWN)>.99,"An established nearby road takes precedence over the distant center")
	check(Streets.traffic_budget(120)>Streets.traffic_budget(12),"Growing streets retain regular usage instead of disappearing in a long queue")
	check(Streets.traffic_budget(2000)<=8 and Streets.traffic_budget(1)==1,"Street updates remain bounded and do not duplicate a sole link")
	check(Streets.traffic_weight(32,10)>4.,"Normal village traffic survives the decay interval between sampled links")
	check(Streets.traffic_weight(10000,100)<=19.2,"Aggregate traffic remains bounded for huge road networks")
	var house:Dictionary={"type":"house","x":0.,"z":0.,"aiAutoHouse":true,"houseDesignV354":Sites.design("house@2",1,0)}
	var yard:=Sites.parcel("house@2",1,Vector2.ZERO,0.);var outer:=yard[0].lerp(yard[1],.5)*.8
	var world:Dictionary={"resources":[{"kind":"tree","x":outer.x,"z":outer.y,"amount":10.},{"kind":"tree","x":60.,"z":60.,"amount":10.},{"kind":"ore","x":0.,"z":0.,"amount":100.}]}
	Builder.clear_footprint(world,house)
	check(world.resources[0].get("removed",false),"Automatic Roman courtyard clears intruding wild vegetation")
	check(not world.resources[1].get("removed",false) and not world.resources[2].get("removed",false),"Courtyard clearance preserves distant forest and mineral deposits")
	var farmland:Dictionary={"resources":[{"kind":"tree","x":20.,"z":12.,"amount":10.},{"kind":"tree","x":30.,"z":12.,"amount":10.}]}
	Builder.clear_footprint(farmland,{"type":"field","x":0.,"z":0.,"width":48.,"depth":32.})
	check(farmland.resources[0].get("removed",false) and not farmland.resources[1].get("removed",false),"Fields clear the full cultivated footprint and preserve surrounding forest")
	for i in 12:
		var village:Dictionary={"id":"village-"+str(i),"kind":"village","villageType":"peaceful"}
		if Discoveries.village_type(village)=="raiders":continue
		var buildings:=Discoveries.village_layout(village)
		check(buildings==Discoveries.village_layout(village),"Village layout is stable across save and view reloads")
		check(buildings.filter(func(b):return b.type=="field").size()==2,"Peaceful village has agricultural plots outside its inhabited core")
		for a in buildings.size():
			for b in range(a+1,buildings.size()):
				var first:Dictionary=buildings[a];var second:Dictionary=buildings[b]
				var sa:Variant=Nav.clearance(first);var sb:Variant=Nav.clearance(second)
				if sa==null or sb==null:continue
				check(absf(first.x-second.x)>=float(sa.rx)+float(sb.rx) or absf(first.z-second.z)>=float(sa.rz)+float(sb.rz),"Village buildings do not intersect")
	var gates_and_market:Array=[
		{"type":"market","x":0.0,"z":0.0,"hp":100,"ready":true},
		{"type":"gatehouse","x":-25.0,"z":0.0,"hp":100,"ready":true},
		{"type":"house","x":25.0,"z":0.0,"hp":100,"ready":true}]
	check(Streets.connections(gates_and_market).any(func(link):return link.kind=="market-approach"),"Gates build up the market approach")
	var open:=Nav.new(-20,-20,41,41,func(_x,_z):return true)
	var path_cells:Dictionary={open.index(8,0):true}
	check(Ground.connection(open,Vector2.ZERO,path_cells,[])==Vector2(8,0),"Doorway meets the existing street")
	var field:Dictionary={"x":4.0,"z":0.0,"width":3.0,"depth":8.0,"buildingRotationV228":PI/3,"freeRotationV243":true}
	check(Ground.connection(open,Vector2.ZERO,path_cells,[field])==Vector2.ZERO,"No path through a rotated field")
	open.paint(4,0,1.0,4.0,false)
	check(Ground.connection(open,Vector2.ZERO,path_cells,[])==Vector2.ZERO,"No path through the wall")
	var survey=preload("res://scripts/historical_streets.gd")
	var edge_lot:Dictionary=survey.street_plot(Vector2.ZERO,Vector2.DOWN)
	var edge_boundary:=PackedVector2Array([Vector2(-20,-20),Vector2(3,-20),Vector2(5,20),Vector2(-20,20)])
	check(survey.clip_frontage(edge_lot,edge_boundary) and edge_lot.has("outline"),"A frontage is clipped to an irregular town boundary")
	var clipped_title:PackedVector2Array=preload("res://scripts/land_market.gd").polygon(edge_lot)
	check(Geometry2D.clip_polygons(clipped_title,edge_boundary).is_empty(),"The clipped title stays inside the town boundary")
	var crossing_lot:Dictionary=survey.street_plot(Vector2.ZERO,Vector2.DOWN)
	var own_lane:Dictionary={"points":PackedVector2Array([Vector2(-20,8),Vector2(20,8)])}
	var crossing_lane:Dictionary={"points":PackedVector2Array([Vector2(4,-20),Vector2(4,20)])}
	check(survey.clip_crossing_lanes(crossing_lot,Vector2(0,8),own_lane,[own_lane,crossing_lane]) and crossing_lot.has("outline"),"A crossing lane cuts the title into an accessible frontage")
	var crossing_title:PackedVector2Array=preload("res://scripts/land_market.gd").polygon(crossing_lot)
	check(Geometry2D.intersect_polygons(crossing_title,PackedVector2Array([Vector2(2,-20),Vector2(6,-20),Vector2(6,20),Vector2(2,20)])).is_empty(),"The crossing street remains unobstructed")
	var blocked_lot:Dictionary=survey.street_plot(Vector2.ZERO,Vector2.DOWN)
	var blocked_lane:Dictionary={"points":PackedVector2Array([Vector2(0,-20),Vector2(0,20)])}
	check(not survey.clip_crossing_lanes(blocked_lot,Vector2(0,8),own_lane,[own_lane,blocked_lane]),"A street through the proposed house rejects the frontage")
	var outline:=PackedVector2Array([Vector2(-78,-67),Vector2(69,-65),Vector2(82,51),Vector2(7,70),Vector2(-74,54)])
	var layout:={"center":Vector2.ZERO,"slots":[],"gates":[{"x":64.,"z":-48.}],"age":2,"streetEra":1,"streetBearing":-.48}
	var ground=func(p:Vector2):return {"height":0.,"passable":p.y<=-3.}
	var graded:Vector2=survey.follow_ground(Vector2(-12,-5),Vector2.ZERO,Vector2(12,-5),ground)
	check(graded.y<=-3. and graded.length()<=8.,"A bend uses nearby walkable ground without moving the street endpoints")
	var ridge:Array=survey.frontages(layout,null,outline,Vector2.ZERO)
	check(ridge.size()>35 and ridge==survey.frontages(layout,null,outline,Vector2.ZERO),"The same gates and hill-town plan reproduce the same viable frontages")
	var depths:Dictionary={}
	for lot:Dictionary in ridge:depths[float(lot.depth)]=true
	check(depths.size()>=4 and depths.has(12.8),"Iron Age street frontages include compact lots and occasional deeper ones")
	check(ridge.any(func(lot):return lot.width>survey.LOT.x) and ridge.any(func(lot):return is_equal_approx(lot.width,survey.LOT.x)),"A minority of later town plots can accommodate wider homes")
	var stone_layout:=layout.duplicate(true)
	stone_layout.age=0
	check(survey.frontages(stone_layout,null,outline,Vector2.ZERO).all(func(lot):return is_equal_approx(lot.depth,survey.LOT.y)),"Stone Age frontage retains its existing dimensions")
	var new_layout:=stone_layout.merged({"compactStreets":true},true)
	var new_plots:Array=survey.frontages(new_layout,null,outline,Vector2.ZERO)
	check(new_plots.any(func(lot):return lot.depth<survey.LOT.y),"New settlements still offer short starter courts")
	check(new_plots.any(func(lot):return lot.depth>survey.LOT.y),"A new outlying home may still have a village garden")
	check(new_plots.all(func(lot):
		var far:=Vector2(lot.streetAddress.x,lot.streetAddress.z).distance_to(new_layout.center)>54.
		return (lot.depth>survey.LOT.y)==far
	),"Compact starter courts and rural gardens use the actual street address")
	var axes:Dictionary={}
	var entrances:=true
	for lot:Dictionary in ridge:
		var facing:=Vector2(sin(lot.angle),cos(lot.angle))
		var to_street:=Vector2(lot.streetAddress.x-lot.x,lot.streetAddress.z-lot.z)
		entrances=entrances and facing.dot(to_street.normalized())>.99
		axes[posmod(roundi(rad_to_deg(lot.angle)/10.),18)]=true
	check(entrances and axes.size()>=5,"Entrances face their own lane through bends and branching neighbourhoods")
	layout.packedOutlines=[outline]
	var infill:Array=survey.frontages(layout,null,outline,Vector2.ZERO)
	check(infill.size()>ridge.size() and infill.any(func(lot):return str(lot.streetAddress.lane).begins_with("curtain")),"Walled neighbourhoods retain room for later homes behind the curtain")
	check(infill.slice(0,8)==ridge.slice(0,8),"The wall-side reserve leaves the first streets in place")
	var worn:Dictionary={Vector2i.ZERO:[]}
	for step in range(-7,8):worn[Vector2i.ZERO].append(Vector2(step,step*.6))
	var direction:Vector2=survey.worn_direction(Vector2.ZERO,Vector2i.ZERO,worn)
	check(direction.dot(Vector2(1.,.6).normalized())>.99,"New infill runs parallel to a well-worn oblique street")
	for step in range(-7,8):worn[Vector2i.ZERO].append(Vector2(step*.6,-step))
	check(survey.worn_direction(Vector2.ZERO,Vector2i.ZERO,worn)==Vector2.ZERO,"A busy intersection stays open rather than defining a new frontage")
	layout.streetEra=2
	var blocks:Array=survey.frontages(layout,null,outline,Vector2.ZERO)
	check(blocks.size()>35 and blocks!=ridge,"The Pompeian block pattern has distinct streets and room for urban housing")
	var neighbours:=[{"type":"house","ready":true,"hp":100,"x":-6.,"z":6.,"streetAddress":{"lane":"r","station":0.,"x":-6.,"z":1.}},{"type":"house","ready":true,"hp":100,"x":6.,"z":6.,"streetAddress":{"lane":"r","station":12.,"x":6.,"z":1.}}]
	var linked:Array=Streets.connections(neighbours)
	var street_nav:=Nav.new(-20,-20,41,41,func(_x,_z):return true)
	check(linked.size()==1 and linked[0].kind=="frontage" and Streets.traveled(street_nav,linked[0],3.)>0,"Neighbours travel via their shared street")
	check(linked[0].route.any(func(p):return absf(p.z-1.)<1.) and not Streets.same_frontage(neighbours[0],civic[0]),"A worn route uses the street entrance and supports older unaddressed buildings")
	var growth=preload("res://scripts/residential_growth.gd")
	var surveyed:={"frontages":[1,2],"frontageCursor":2,"frontagePropertyRevision":7,"nextFrontageSurvey":190.}
	check(not growth.revisit_core(surveyed,7,100.) and growth.revisit_core(surveyed,8,100.) and growth.revisit_core(surveyed,7,190.),"A protected core is resurveyed promptly when properties change or its short retry expires")
	surveyed.frontageCursor=1
	check(not growth.revisit_core(surveyed,8,200.),"A changed property does not interrupt an unfinished bounded street survey")
	var existing:={"type":"house","x":0.,"z":0.,"streetHome":true,"ready":true,"hp":100,"buildingRotationV228":0.,"streetAddress":{"lane":"r","station":0.,"x":0.,"z":7.6}}
	var continued:Array=[]
	for i in range(-1,2):
		var lot:Dictionary=survey.street_plot(Vector2(i*11.7,.3),Vector2.DOWN)
		lot.streetAddress={"lane":"r","station":i*11.7,"x":i*11.7,"z":7.9}
		continued.append(lot)
	var ends:Array=growth.row_ends([existing],growth.row_index(continued,Vector2i.ZERO),false)
	# Plots in a row share their boundary (0.01 m apart).
	check(ends.size()==2 and absf(absf(ends[0].x)-10.91)<.01 and ends[0].z==0.,"An older occupied plot extends both ways on its building line")
	continued[0].streetAddress.lane="crossroad"
	check(growth.row_ends([existing],growth.row_index(continued,Vector2i.ZERO),false).size()==1,"A row stops at a different surveyed lane")
	var row_sites:Array=[existing]
	for i in range(1,4):
		var next:=existing.duplicate(true)
		next.x=i*10.96;next.streetAddress.x=next.x;next.streetAddress.station=next.x
		row_sites.append(next)
	var row_links:Array=Streets.connections(row_sites)
	check(row_links.size()==3 and row_links.all(func(link):return link.kind=="frontage"),"Four successive doors generate three contiguous street sections")
	check(load("res://scripts/main.gd").can_instantiate(),"Game integration compiles")
	print("TOWN_FRONTAGE ",checks," checks, ",failures," failures");quit(1 if failures else 0)
