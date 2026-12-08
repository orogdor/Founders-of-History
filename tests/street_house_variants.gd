extends SceneTree
# Street plots of unequal width, houses on the street line and narrow
# Bronze and Iron Age town houses with rooms behind and upper storeys.
const Sites=preload("res://scripts/house_site_plans.gd")
const Patterns=preload("res://scripts/historical_town_patterns.gd")
const Streets=preload("res://scripts/historical_streets.gd")
const Market=preload("res://scripts/land_market.gd")
const Geometry=preload("res://scripts/house_plan_geometry.gd")
const Nav=preload("res://scripts/local_navigation.gd")
var failures:=0
var checks:=0

func check(ok:bool,label:String)->void:
	checks+=1
	if not ok:failures+=1;push_error(label)

func _initialize()->void:run.call_deferred()

func floor_area(plan:Dictionary)->float:
	var total:=0.
	for room:Dictionary in plan.rooms:
		var a:=Geometry.point(room.a);var b:=Geometry.point(room.b)
		total+=absf((b.x-a.x)*(b.y-a.y))
	return total

func lot(width:float,depth:float)->Dictionary:
	return {"type":"house","x":0.,"z":0.,"angle":0.,"width":width,"depth":depth,"streetHome":true,"plannedByCity":true,"interest":0.,"clipped":false,"yardDepth":1.8}

func run()->void:
	# Plot widths: the Stone Age keeps one size, later towns mix widths.
	check(is_equal_approx(Patterns.frontage_width(0,["a",1],10.9),10.9),"Stone Age street plots keep the standard width")
	for age in [1,2]:
		var widths:={}
		for i in 80:widths[Patterns.frontage_width(age,["lane",1.,i,0,7],10.9)]=true
		check(widths.size()>=5,"Age %d street plots have several widths" % age)
		check(widths.keys().min()>=6. and widths.keys().max()<=Patterns.WIDE_LOT,"Age %d plot widths stay within the game range" % age)
	# Surveyed neighbours share a boundary instead of a fixed spacing.
	var layout:={"age":2,"center":Vector2.ZERO,"gates":[],"inner":PackedVector2Array(),"packedOutlines":[],"market":null,"slots":[],"streetBearing":0.,"streetSeed":11,"streetEra":2}
	var border:=PackedVector2Array([Vector2(-60,-50),Vector2(60,-50),Vector2(60,50),Vector2(-60,50)])
	var lots:Array=Streets.frontages(layout,null,border,Vector2.ZERO)
	var seen:={}
	for entry:Dictionary in lots:seen[entry.width]=true
	check(lots.size()>10 and seen.size()>=4,"An Iron Age street survey offers plots of different widths")
	# Narrow Bronze Age plot: a compact house with front and rear rooms.
	var stock:={"wood":200,"stone":200,"clay":200,"plank":200,"cutstone":40}
	var bronze:=Sites.design("house@1",0,0)
	var area:=floor_area(bronze)
	var variants:=Sites.street_variants(bronze,Vector2(3,4),7.2,1)
	check(not variants.is_empty(),"A Bronze Age street house has street variants")
	var deep:Dictionary=variants.filter(func(v):return is_equal_approx(float(v.get("streetProportion",0)),.74) and not v.has("upper"))[0]
	check(absf(floor_area(deep)-area)<area*.02,"A narrow deep house keeps the same floor area")
	check(deep.get("inner",[]).size()>=1 and deep.openings.any(func(o):return o.get("group","")=="inner"),"A narrow deep house has a front room and a room behind it")
	var box:=Sites.rooms_box(deep)
	check(box.size.y>box.size.x,"A narrow deep house is deeper than it is wide")
	check(variants.any(func(v):return v.get("upper") is Dictionary and v.upper.has("stairs")),"A narrow plot can carry an upper storey with stairs")
	check(Sites.street_variants(Sites.design("house",0,0),Vector2.ZERO,7.2,0).is_empty(),"Stone Age houses keep their plans")
	# The house stands on the street line of its plot with the yard behind.
	for case in [[7.2,1,"house@1"],[6.2,2,"house@2"],[12.8,2,"house@2"]]:
		var plot:=lot(case[0],10.3)
		var parcel:=Market.polygon(plot)
		var fit:=Sites.fit_automatic(case[2],Vector2.ZERO,[0.],null,[],[],stock,[0],PackedVector4Array(),1.8,false,Callable(),Callable(),parcel,false,true,true)
		check(not fit.has("error"),"A %.1f m wide plot holds an age %d street house" % [case[0],case[1]])
		if fit.has("error"):continue
		check(fit.design.get("streetLineV1",false),"The fitted house is marked as a street-line house")
		var front:=-INF
		var floor:=Sites.floor_box(fit.design)
		front=fit.point.y+floor.end.y
		check(front>parcel[2].y-1.6 and front<parcel[2].y,"The front wall stands near the street edge of a %.1f m plot" % case[0])
		check(fit.point.y>0.5,"The house is moved from the plot centre toward the street")
	# A courtyard wall meets the facade instead of running in front of it.
	var wide:=Market.polygon(lot(12.6,10.3))
	var walled:=Sites.fit_automatic("house@1",Vector2(40,0),[0.],null,[],[],stock,[0],PackedVector4Array(),1.8,false,Callable(),Callable(),wide,false,true,true)
	if not walled.has("error"):
		var plan:Dictionary=walled.design
		check(preload("res://scripts/household_courtyards.gd").enclose(plan),"A street house on a wide plot can have a walled yard")
		var rooms:=Sites.rooms_box(plan)
		var gates: Array=plan.get("fences",[]).filter(func(f):return f.kind=="gateLine")
		check(gates.size()==1,"The walled yard has one gate")
		var blocked:=false
		for wall:Dictionary in plan.get("fences",[]):
			if wall.kind!="stoneLine":continue
			var a:=Geometry.point(wall.a);var b:=Geometry.point(wall.b)
			var middle:=a.lerp(b,.5)
			if middle.y>rooms.end.y and middle.x>rooms.position.x+5. and middle.x<rooms.end.x-5.:blocked=true
		check(not blocked,"No yard wall runs in front of the house facade")
		if not gates.is_empty():
			var gate:Vector2=Geometry.point(gates[0].a).lerp(Geometry.point(gates[0].b),.5)
			check(gate.y>rooms.end.y-1. and (gate.x<rooms.position.x or gate.x>rooms.end.x),"The yard gate opens to the street beside the house")
	# Navigation blocks the real rooms of a street-line house, not a generic box.
	var plot:=lot(7.2,10.3)
	var parcel:=Market.polygon(plot)
	var fit:=Sites.fit_automatic("house@1",Vector2.ZERO,[0.],null,[],[],stock,[0],PackedVector4Array(),1.8,false,Callable(),Callable(),parcel,false,true,true)
	if not fit.has("error"):
		var home:={"type":"house","x":fit.point.x,"z":fit.point.y,"hp":120.,"ready":true,"buildingRotationV228":0.,"houseDesignV354":fit.design}
		var nav:=Nav.new(-20,-20,41,41,func(_x,_z):return true);nav.bind_world({})
		nav.rebuild([home],[])
		var box_size:=Sites.floor_box(fit.design)
		var side:=Vector2(fit.point.x+box_size.end.x+1.6,fit.point.y+box_size.get_center().y)
		check(nav.is_site_open(side.x,side.y),"Land beside a narrow street house stays open for its neighbour")
		check(not nav.is_site_open(fit.point.x+box_size.get_center().x,fit.point.y+box_size.get_center().y),"The house rooms themselves are blocked")
	print("STREET_HOUSE_VARIANTS checks=",checks," failures=",failures)
	quit(1 if failures>0 else 0)
