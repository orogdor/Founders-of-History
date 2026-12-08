extends SceneTree

const Security=preload("res://scripts/wall_security.gd")
const Growth=preload("res://scripts/residential_growth.gd")
const Market=preload("res://scripts/land_market.gd")
const District=preload("res://scripts/district_context.gd")
const Needs=preload("res://scripts/city_needs.gd")
var failures:=0

func check(condition:bool,message:String)->void:
	if not condition:
		push_error(message)
		failures+=1

func panel(x:float,z:float,length:float,yaw:=0.)->Dictionary:
	return {"type":"palisade","x":x,"z":z,"palisadeSpanV167":length,"wallAngleV175":yaw,"ready":true,"hp":100.}

func _initialize()->void:
	var gate:={"type":"woodgate","x":0.,"z":-12.,"ready":false,"hp":100.}
	var panels:=[panel(0,12,24),panel(-12,0,24,PI/2),panel(12,0,24,PI/2),panel(-7.75,-12,8.5),panel(7.75,-12,8.5),gate]
	var city:={"c":0,"r":0,"economy":{"buildings":panels}}
	var cache:Dictionary={}
	check(Security.protected_zones(city,cache).is_empty(),"Unfinished gate cannot protect a manually drawn enclosure")
	gate.ready=true
	var zones:=Security.protected_zones(city,cache)
	check(Security.contains(zones,Vector2.ZERO) and not Security.contains(zones,Vector2(20,0)),"Only addresses inside the finished ring are protected")
	check(is_same(zones,Security.protected_zones(city,cache)),"An unchanged ring reuses its polygon")
	panels[0].hp=0.
	check(Security.protected_zones(city,cache).is_empty(),"Breaking the wall invalidates protection")
	panels[0].hp=100.
	check(Security.contains(Security.protected_zones(city,cache),Vector2.ZERO),"Repair restores protection")
	gate.disabled=true
	check(Security.protected_zones(city,cache).is_empty(),"An abandoned gate leaves a breach")
	gate.disabled=false
	# A seam between the gate and the north wall is narrower than one walkable
	# grid cell. Residents and defenders must agree on whether they can pass.
	var narrow:Array=panels.duplicate(true)
	narrow[4]=panel(8.32,-12.,7.36)
	narrow[5].x=.4
	var contour:=[{"x":-12,"z":-12},{"x":12,"z":-12},{"x":12,"z":12},{"x":-12,"z":12}]
	var planned:={"economy":{"buildings":narrow},"stoneDefensePlanV166":{"outlineV176":contour,"slots":narrow.duplicate(true)}}
	check(Security.contains(Security.protected_zones(planned,{}),Vector2.ZERO),"A standing surveyed ring protects homes across an impassable panel seam")
	narrow[5].ready=false
	check(Security.protected_zones(planned,{}).is_empty(),"An unfinished gate still breaks the surveyed ring")
	var shore_panels:=panels.slice(0,3)
	var shore_plan:={"outlineV176":[{"x":-12,"z":-12},{"x":12,"z":-12},{"x":12,"z":12},{"x":-12,"z":12}],"slots":shore_panels,"naturalBarriersV176":[{"kind":"river","points":[{"x":-12,"z":-12},{"x":12,"z":-12}]}]}
	var shore_city:={"economy":{"buildings":shore_panels},"stoneDefensePlanV166":shore_plan}
	var shore_cache:Dictionary={}
	var wet_zones:=Security.protected_zones(shore_city,shore_cache,func(_x,z):return "river" if z<=-12. else "land")
	check(Security.contains(wet_zones,Vector2.ZERO),"Three standing sides and a verified riverbank form an enclosure")
	check(Security.protected_zones(shore_city,shore_cache,func(_x,_z):return "land",Vector2i(1,0)).is_empty(),"A dry ford breaks the natural barrier")
	var suburb:={"c":1,"r":0,"economy":{"buildings":panels.duplicate(true)}}
	suburb.economy.buildings.append({"type":"house","x":0.,"z":2.,"accessEntry":{"x":1.,"z":5.}})
	city.districts={"1:0":suburb}
	check(Security.contains(Security.protected_zones(city,cache),Vector2(225,0)) and not Security.contains(cache.zones,Vector2(90,0)),"Independent district fort protects only that district")
	check(District.physical_buildings(city,city).back().accessEntry.x==226. and suburb.economy.buildings.back().accessEntry.x==1.,"District door uses the same town coordinates as its house")
	var accounts:={"1":{"gold":1.},"2":{"gold":.01},"3":{"gold":1.}}
	city.familyAccounts=accounts
	var people:=[{"id":1,"familyId":1,"home":[0,3]},{"id":4,"familyId":1,"home":[0,3]},{"id":2,"home":[225,5]},{"id":3,"home":[80,10]},{"id":5,"home":[0,7]}]
	var inhabited:={Vector2i(0,3):-1,Vector2i(225,5):-1}
	var stock:={"gold":5.}
	Security.assess(city,people,inhabited,accounts,stock,false)
	check(city.wallProtection.residents==3 and city.wallProtection.families==2 and is_zero_approx(city.wallProtection.totalTax),"Initial review counts real homes without taking money")
	Security.assess(city,people,inhabited,accounts,stock,true)
	check(is_zero_approx(city.wallProtection.lastTax) and is_equal_approx(stock.gold,5.) and accounts["1"].gold==1. and is_equal_approx(accounts["2"].gold,.01) and accounts["3"].gold==1.,"Security dues preserve each family's working balance")
	check(is_equal_approx(city.wallProtection.happiness,2.4),"Security affects happiness in proportion to protected residents")
	city.team=0
	city.economy.realms=[{"resources":{"water":50.,"grain":50.},"pop":5.,"employed":0}]
	city.wellbeingHouseholds={"capacity":5,"food":0.,"water":0.,"services":0}
	var secure_target:float=Needs.calculate(city,2).happiness_target
	Security.assess(city,people,{},accounts,stock,true)
	check(is_equal_approx(secure_target-Needs.calculate(city,2).happiness_target,2.4) and is_zero_approx(city.wallProtection.lastTax),"Security raises the normal happiness target and a breach ends the levy")
	var hall_people:Array=[]
	for i in 6:hall_people.append({"id":i,"home":[0,7]})
	Security.assess(city,hall_people,{Vector2i(0,7):4},accounts,stock,false)
	check(city.wallProtection.residents==4,"Only four hall beds count when the homeless camp uses the same address")
	var layout={"center":Vector2.ZERO,"slots":[],"age":2,"gates":[{"x":0.,"z":-45.}],"inner":PackedVector2Array([Vector2(-45,-45),Vector2(45,-45),Vector2(45,45),Vector2(-45,45)])}
	var parent:Dictionary={"c":0,"r":0}
	var inside_lot:Dictionary={"type":"house","x":0.,"z":0.,"plannedByCity":true}
	var outside_lot:Dictionary={"type":"house","x":60.,"z":0.,"plannedByCity":true}
	var authored:=outside_lot.duplicate();authored.plannedByCity=false
	var regions:=layout.merged({"packedOutlines":[layout.inner],"outlines":[]},true)
	check(not Growth.defer_outer_offer(inside_lot,parent,parent,regions,true),"The inner housing offer remains available")
	check(Growth.defer_outer_offer(outside_lot,parent,parent,regions,true),"An automatic outer offer waits for core infill")
	check(not Growth.defer_outer_offer(authored,parent,parent,regions,true),"The player's own land offer stays available")
	check(not Growth.defer_outer_offer(outside_lot,parent,parent,regions,false),"The automatic suburb can resume after core development")
	var lots:=Growth.inner_frontages(layout,{"x":18.,"z":0.})
	check(lots.size()>=10,"Town offers multiple compact frontages before going past the wall")
	for lot:Dictionary in lots:
		check(Security.Layout.contains_parcel(layout.inner,Market.polygon(lot)),"Every courtyard fits inside its wall")
		check(absf(lot.x-18.)>=18. or absf(lot.z)>=17.,"Market square remains available")
	var offset:=Vector2(225,0)
	var outer:=PackedVector2Array([Vector2(155,-38),Vector2(246,-38),Vector2(246,38),Vector2(155,38)])
	var borough:=Growth.inner_frontages(layout,null,outer,offset)
	check(borough.size()>=10,"An enclosed neighbouring district provides buildable addresses")
	for lot:Dictionary in borough:
		var physical:=lot.merged({"x":lot.x+offset.x,"z":lot.z+offset.y},true)
		check(Security.Layout.contains_parcel(outer,Market.polygon(physical)),"The entire local parcel lies inside the enlarged curtain")
	var suburb_lots:=Growth.gate_frontages(layout)
	check(not suburb_lots.is_empty() and suburb_lots.all(func(lot):return not Geometry2D.is_point_in_polygon(Vector2(lot.x,lot.z),layout.inner)),"Suburbs extend the gate road beyond the core")
	print("WALL_SECURITY failures=",failures)
	quit(1 if failures>0 else 0)
