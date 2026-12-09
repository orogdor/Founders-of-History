extends SceneTree

const Blocks=preload("res://scripts/urban_blocks.gd")
const Land=preload("res://scripts/house_free_lot.gd")
const Market=preload("res://scripts/land_market.gd")
const Sites=preload("res://scripts/house_site_plans.gd")
var failures:=0
var checks:=0

func expect(ok:bool,label:String)->void:
	checks+=1
	if not ok:
		failures+=1
		print("FAIL ",label)

static func point(p:Vector2)->Dictionary:
	return {"x":p.x,"z":p.y}

func traverses_house(fit:Dictionary,yaw:float)->bool:
	var house:Dictionary=fit.design
	var at:Vector2=fit.point
	var build:={"type":"house","x":at.x,"z":at.y,"ready":true,"hp":100,"buildingRotationV228":yaw,"houseDesignV354":house}
	var nav:=LocalNavigation.new(-10,-20,60,55,func(_x,_z):return true)
	var lanes:Dictionary={}
	nav.paint_courtyard_rooms(build,lanes)
	nav.rebuild([build],[])
	var model:Dictionary=Sites.Fits.data[house.id]
	var scale:=Vector2(model.scale[0],model.scale[2])/Sites.Geometry.PX_PER_M
	var offset:=Vector2(model.offset[0],model.offset[2])
	var origin:=Sites.Collision.origin(house)
	var gates:=PackedVector2Array()
	for p:Dictionary in [house.coveredPassage.front(),house.coveredPassage.back()]:
		gates.append(((Sites.Geometry.point(p)-origin)*scale+offset).rotated(-yaw)+at)
	var direct:=gates[0].direction_to(gates[1])
	var path:Variant=nav.walk_route(point(gates[0]-direct),point(gates[1]+direct))
	if path==null:return false
	var inside:=0
	for p:Dictionary in path:
		if lanes.has(nav.index(p.x,p.z)):inside+=1
	return inside>=2

func public_routes_clear(titles:Array)->bool:
	var nav:=LocalNavigation.new(-31,-22,63,45,func(x,z):return (absf(z)<=1. and absf(x)<30.) or (absf(x)<=1. and z>=0. and z<=18.))
	var free:=nav.mask.duplicate()
	for title:Dictionary in titles:
		var poly:=Market.polygon(title)
		var bounds:=Land.bounds(poly)
		for y in range(floori(bounds.position.y),ceili(bounds.end.y)+1):
			for x in range(floori(bounds.position.x),ceili(bounds.end.x)+1):
				var i:=nav.index(x,y)
				if i>=0 and Geometry2D.is_point_in_polygon(Vector2(x,y),poly):free[i]=0
	var public_nav:=LocalNavigation.from_base_mask(nav.min_x,nav.min_z,nav.width,nav.height,free)
	var route:Variant=public_nav.walk_route(point(Vector2(-28.,0.)),point(Vector2(28.,0.)))
	var market:Variant=public_nav.walk_route(point(Vector2(-28.,0.)),point(Vector2(0.,13.)))
	return route!=null and route.size()>=57 and market!=null

func planned_market_approach()->void:
	var Streets:=preload("res://scripts/historical_streets.gd")
	var region:=Land.rect_points(Rect2(-65,-50,130,100))
	var lane:={"key":"street","priority":0.,"points":PackedVector2Array([Vector2(-55,0),Vector2(55,0)]),"distances":[0.,110.]}
	var reserve:={"x":0.,"z":21.}
	var layout:={"market":null,"age":1}
	var before:Array=[lane]
	Streets.link_market(before,layout,region,reserve)
	expect(before.size()>1,"plans a public market approach before the market exists")
	var after:Array=[lane]
	Streets.link_market(after,layout.merged({"market":Vector2(0,21)},true),region)
	expect(before==after,"building the market preserves its reserved street geometry")
	var control:Array=[lane]
	Streets.link_market(control,layout,region)
	expect(control.size()==1,"no new public land taken when there is no market or reserve")

func angled_row()->void:
	var Growth:=preload("res://scripts/residential_growth.gd")
	var yaw:=.47
	var axis:=Vector2.RIGHT.rotated(-yaw)
	var front:=Vector2.DOWN.rotated(-yaw)
	var curb:=func(left:float,right:float,lane:="real"):
		var a:=axis*left+front*6.
		var b:=axis*right+front*6.
		var m:=(a+b)*.5
		return {"lane":lane,"station":(left+right)*.5,"from":point(a),"to":point(b),"x":m.x,"z":m.y,"width":4.}
	var occupied:={"type":"house","x":0.,"z":0.,"streetHome":true,"ready":true,"hp":100,"buildingRotationV228":yaw,"streetAddress":curb.call(-8.,0.),"houseDesignV354":{"streetLineV1":true,"denseRow":true}}
	var at:=axis*3.1
	var real:={"x":at.x,"z":at.y,"angle":yaw,"width":18.,"urbanZone":"centre","streetAddress":curb.call(0.,6.2)}
	var false_at:=axis*10.
	var false_title:={"x":false_at.x,"z":false_at.y,"angle":yaw,"width":10.,"urbanZone":"centre","streetAddress":curb.call(7.,13.)}
	var results:=Growth.row_ends([occupied],Growth.row_index([real,false_title],Vector2i.ZERO),false)
	expect(results.size()==1 and absf(float(results[0].streetAddress.station)-3.1)<.01,"a mixed-width angled row grows at the touching curb, not toward a wide yard")
	expect(Growth.lean_side(real,[occupied],1.)==-1.,"a house joins the true curb neighbor on the correct side")
	expect(Growth.lean_side(false_title,[occupied],1.)==1.,"a nonadjacent frontage cannot steer a party wall")

func _initialize()->void:
	planned_market_approach()
	angled_row()
	var region:=Land.rect_points(Rect2(-30,-20,60,40))
	var plaza:=Rect2(-6,9,12,8)
	var pieces:=Blocks.subtract_reserve(region,Land.rect_points(plaza))
	var area:=0.
	for piece:PackedVector2Array in pieces:
		area+=Land.area(piece)
		expect(not Blocks.overlaps_reserve(piece,plaza),"no title covers the central plaza")
	expect(absf(area-2304.)<.02,"enclosed plaza leaves the rest of the block usable")
	var notched:=PackedVector2Array([Vector2(0,0),Vector2(18,0),Vector2(18,8),Vector2(8,8),Vector2(8,18),Vector2(0,18)])
	expect(not Blocks.overlaps_reserve(notched,Rect2(8,8,7,7)),"bounding box overlaps, plot does not")
	expect(Blocks.overlaps_reserve(notched,Rect2(7.5,8,5,5)),"small real intrusion rejected")
	expect(not Blocks.overlaps_reserve(notched,Rect2(233,203,7,7),Vector2(225,195)),"adjacent district uses correct tile offset")
	var lane:={"key":"street","priority":0.,"points":PackedVector2Array([Vector2(-40,0),Vector2(40,0)]),"distances":[0.,80.]}
	var access:={"key":"market","priority":5.,"points":PackedVector2Array([Vector2(0,0),Vector2(0,17)]),"distances":[0.,17.]}
	var lots:=Blocks.survey(region,[lane,access],Vector2.ZERO,Vector2.ZERO,true,plaza)
	for y:float in [8.,9.,10.,11.]:
		var varied:=Blocks.survey(region,[lane,access],Vector2.ZERO,Vector2.ZERO,true,Rect2(-6,y,12,8))
		expect(varied.size()>=15,"sliver at reserving a plaza does not erase the whole city block")
	var near:=0
	for i in lots.size():
		var poly:=Market.polygon(lots[i])
		expect(not Blocks.overlaps_reserve(poly,plaza),"surveyed title does not cover plaza")
		if Land.bounds(poly).grow(.05).intersects(plaza):near+=1
		for j in range(i+1,lots.size()):
			for overlap:PackedVector2Array in Geometry2D.intersect_polygons(poly,Market.polygon(lots[j])):
				expect(Land.area(overlap)<.02,"no double sale")
	expect(near>0,"retains frontages around market notch")
	var successful:=0
	var passages:=0
	var dense:=0
	expect(public_routes_clear(lots),"actual public hall-to-tower and market walks avoid all private titles")
	for yaw:float in [0.,.37,-.59]:
		var at:=Vector2(15.,10.)
		var shape:=PackedVector2Array([Vector2(-7,-12),Vector2(6,-12),Vector2(3.6,4),Vector2(-3.6,4)])
		for i in shape.size():shape[i]=at+shape[i].rotated(-yaw)
		var a:=at+Vector2(-3.6,6).rotated(-yaw)
		var b:=at+Vector2(3.6,6).rotated(-yaw)
		var address:={"width":4.,"from":{"x":a.x,"z":a.y},"to":{"x":b.x,"z":b.y}}
		var old:=Sites.plot_frame(shape,at,yaw)
		var new:=Sites.plot_frame(shape,at,yaw,address)
		expect(absf(float(old.width)-13.)<.01 and absf(float(new.width)-7.2)<.01,"sizes come from actual address, not rear yard")
		for age in [1,2,3]:
			var fit:=Sites.fit_automatic("house@%d"%age,at,[yaw],null,[],[],{"wood":500,"stone":500,"clay":500},[0],PackedVector4Array(),4.,false,Callable(),Callable(),shape,true,false,true,0.,"centre",true,address)
			if not fit.has("error"):
				successful+=1
				if fit.design.get("denseRow",false):
					dense+=1
					if traverses_house(fit,yaw):passages+=1
	expect(dense>0 and passages==dense,"walk between two doors actually traverses the covered passage")
	print("PASSAGES dense=",dense," traversed=",passages)
	expect(successful>=6,"buildable house plans at three street angles")
	print("URBAN_RESERVES lots=",lots.size()," near_square=",near," fitted=",successful," checks=",checks," failures=",failures)
	quit(1 if failures>0 else 0)
