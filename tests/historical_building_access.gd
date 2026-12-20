extends SceneTree
## Run independently of the shorter shape tests. Use the same walls as the
## walk-around view and the same routing grid as the city workforce.
const Brief=preload("res://scripts/building_proportions.gd")
const Market=preload("res://scripts/land_market.gd")
const Nav=preload("res://scripts/local_navigation.gd")
const History=preload("res://scripts/historical_building_plans.gd")
const Geo=preload("res://scripts/house_plan_geometry.gd")
const Yard=preload("res://scripts/house_domestic_yard.gd")
const Collision=preload("res://scripts/house_plan_collision.gd")

func path_clear(plan:Dictionary)->bool:
	var lines:=Collision.walls(plan)
	var origin:=Collision.origin(plan)
	for path:Dictionary in Yard.paths(plan):
		if not path.reaches_edge:continue
		var door:Vector2=(path.start-origin)/Geo.PX_PER_M
		var edge:Vector2=(path.end-origin)/Geo.PX_PER_M
		var usable:=true
		for line in lines:
			var segment:=Geometry2D.get_closest_points_between_segments(door,edge,Vector2(line[0],line[1]),Vector2(line[2],line[3]))
			if segment[0].distance_to(segment[1])<=.18+.5*float(line[4]):
				usable=false
				break
		if usable:return true
	return false

# The entrance apron can be deeper than the back margin. Keep the
# concession exactly where it was drawn and move the whole workyard.
func check_offers(blocked:Array)->void:
	var at:=Vector2(-72.,-36.)
	for kind in ["trading_post","tannery","farm","market","taberna"]:
		for i in 12:
			var angle:=TAU*float(i)/12.
			var lot:={"x":at.x,"z":at.y,"width":26.,"depth":24.,"clipped":true,"type":kind,"angle":angle}
			var title:=Market.polygon(lot)
			var p:=Brief.for_title(kind,2,lot)
			var original:=p.duplicate(true)
			var anchor:=Market.workyard_origin(lot,p,at)
			var building:={"x":anchor.x,"z":anchor.y,"type":kind,"houseDesignV354":p,"buildingRotationV228":angle}
			var footprint:=Market.footprint(building,2)
			if footprint.size()<3 or not Geometry2D.clip_polygons(footprint,title).is_empty():
				blocked.append("%s clipped at %d degrees"%[kind,i*30])
			if p!=original or title!=Market.polygon(lot):blocked.append(kind+" mutated plan or title")
			if kind=="tannery" and anchor!=at:blocked.append("moved an already fitting tannery")
			lot.width=3.
			lot.depth=3.
			if Market.workyard_origin(lot,p,at)!=at:blocked.append("moved outside an undersized title")

func _initialize()->void:
	var nav:=Nav.new(-33,-33,67,67,func(_x,_y):return true)
	var plans:=0
	var routes:=0
	var blocked:=[]
	check_offers(blocked)
	for age in 4:
		for kind:String in Brief.Table.data.types:
			var s:=History.survey_for(kind,age)
			if s.is_empty():continue
			var variants:Array=[0] if s.has("stock") else [-2,-1,0,1,2] if kind=="house" else [0,1,2]
			for variant in variants:
				var p:=Brief.fresh(kind,age,variant)
				if s.has("stock"):p=Brief.Period.get_plan("house")
				var label:="%s/%s/%s"%[age,kind,variant]
				plans+=1
				if p.is_empty() or not path_clear(p):blocked.append(label+" threshold")
				if p.is_empty():continue
				var site:={"type":kind,"id":1,"x":0.,"z":0.,"ready":true,"hp":100.,"team":0,"houseDesignV354":p}
				for i in 12:
					site.buildingRotationV228=TAU*float(i)/12.
					nav.rebuild([site],[])
					var to:=Nav.door(site)
					routes+=1
					if not nav.is_open(to.x,to.z) or not nav.reachable({"x":-30.,"z":-30.},to) or not nav.reachable(to,{"x":30.,"z":30.}):
						blocked.append(label+" rotated "+str(i*30))
	if plans!=445 or routes!=plans*12:blocked.append("Incomplete sample")
	print("HISTORICAL_ACCESS ",plans," plans, ",routes," routes, 60 clipped commercial sites, ",blocked.size()," failed")
	if not blocked.is_empty():push_error(str(blocked))
	quit(0 if blocked.is_empty() else 1)
