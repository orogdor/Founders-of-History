extends SceneTree
const Market=preload("res://scripts/land_market.gd")
const Housing=preload("res://scripts/housing_rules.gd")
const Growth=preload("res://scripts/residential_growth.gd")
const Lot=preload("res://scripts/house_free_lot.gd")
const Nav=preload("res://scripts/local_navigation.gd")
const Fort=preload("res://scripts/fortress_frontage.gd")
var failures:=0
func check(ok:bool,reason:String)->void:
	if not ok:
		push_error(reason)
		failures+=1
func _initialize():run.call_deferred()
func run()->void:
	var city:={"team":0,"residentialGrowth":true,"privateHomeConstruction":true}
	var host:=Node.new()
	Growth.offer(host,city)
	host.free()
	check(city.get("landOffers",[]).is_empty(),"No automatic surveys even when loading the old opt-in")
	var lot:={"type":"house","width":22.,"depth":22.,"angle":0.,"x":0.,"z":0.,"interest":0.}
	var old:=lot.merged({"plannedByCity":true,"streetHome":true})
	var district:={"landOffers":[old,lot,{"type":"farm"}]}
	var ai:={"team":1}
	Housing.discard_unclaimed(ai,district)
	check(district.landOffers.size()==3 and Housing.authorized(ai,old),"Rival planning remains active")
	Housing.discard_unclaimed(city,district)
	check(district.landOffers.size()==2 and is_same(district.landOffers[0],lot) and not Housing.authorized(city,old),"Only stale unclaimed auto-lots expire in player districts")
	var nav:=Nav.new(-50,-50,101,101,func(_x,_z):return true)
	var dry:=func(_x,_z):return true
	var neighbor:=lot.merged({"x":12.,"z":10.,"width":12.,"depth":12.},true)
	var open:=Market.fit_home_offer(lot,[],[],0,nav,dry)
	var trimmed:=Market.fit_home_offer(lot,[],[neighbor],0,nav,dry)
	check(not trimmed.is_empty(),"A corner cut does not discard the entire plot")
	if not trimmed.is_empty():
		var poly:=Market.polygon(trimmed)
		check(poly.size()>4 and Lot.area(poly)<Lot.area(Market.polygon(open)) and Geometry2D.intersect_polygons(poly,Market.polygon(neighbor)).is_empty(),"A concave plot follows the other title")
		check(Market.polygon(Market.fit_home_offer(lot,[],[],0,nav,dry))==Market.polygon(open),"Moving back to open ground restores the original size")
		check(Market.polygon(JSON.parse_string(JSON.stringify(trimmed)))==poly,"The offered corners survive a save round trip")
	var rotated:=lot.merged({"angle":.21,"x":-1.,"z":1.},true)
	var shaped:=Market.fit_home_offer(rotated,[],[neighbor],1,nav,dry)
	check(not shaped.is_empty(),"Rotated frontage keeps the usable portion of a lot")
	if not shaped.is_empty():
		var saved:=Market.polygon(JSON.parse_string(JSON.stringify(shaped)))
		check(Geometry2D.intersect_polygons(saved,Market.polygon(neighbor)).is_empty() and Lot.area(saved)<Lot.area(Market.polygon(rotated)),"The rotated title stays clear after save and reload")
	var wall:={"type":"palisade","x":2.,"z":8.,"ready":true,"hp":100.,"wallAngleV175":.36,"team":0}
	var tower:={"type":"watchtower","x":-9.,"z":-9.,"ready":true,"hp":100.,"team":0,"wallAngleV175":.0}
	var front:=Market.fit_home_offer(lot,[wall,tower],[],1,nav,dry)
	check(not front.is_empty(),"A viable house plot can approach the wall")
	if not front.is_empty():
		check(not Fort.blocks_passage(Market.polygon(front),[wall,tower]),"Tower passage remains public")
		check(Geometry2D.intersect_polygons(Market.polygon(front),Market.footprint(wall,1)).is_empty(),"Angled curtain trims the lot")
	for z in range(-14,14):nav.heat[str(nav.index(8,z))]=10.
	var along:=Market.fit_home_offer(lot,[],[],1,nav,func(x,_z):return x> -9.)
	check(not along.is_empty() and Lot.bounds(Market.polygon(along)).end.x<8. and Lot.bounds(Market.polygon(along)).position.x> -9.,"Roads and water trim opposite sides of a title")
	check(Market.fit_home_offer(lot,[],[lot.duplicate()],1,nav,dry).is_empty(),"No usable land means no new grant")
	var hand:=Market.drawn_home_lot(Lot.rect_points(Rect2(-8,-8,16,16)))
	check(is_same(hand,Market.fit_home_offer(hand,[],[neighbor],1,nav,dry)),"Explicitly drawn boundaries stay exact")
	print("PLAYER_HOME_PLOTS failures=",failures)
	quit(1 if failures else 0)
