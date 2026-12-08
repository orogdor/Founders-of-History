extends SceneTree
# Street houses that share a party wall, upper storeys without the ground
# floor's yard walls, and the rule that a heavier storey never stands on a
# lighter ground floor.
const Sites=preload("res://scripts/house_site_plans.gd")
const Streets=preload("res://scripts/historical_streets.gd")
const Market=preload("res://scripts/land_market.gd")
const Parcels=preload("res://scripts/urban_building_parcels.gd")
const Storey=preload("res://scripts/storey_materials.gd")
const Courtyards=preload("res://scripts/household_courtyards.gd")
const Model=preload("res://scripts/house_plan_model.gd")
var failures:=0
var checks:=0

func check(ok:bool,label:String)->void:
	checks+=1
	if not ok:failures+=1;push_error(label)

func _initialize()->void:run.call_deferred()

func lot(x:float,width:float)->Dictionary:
	return {"type":"house","x":x,"z":0.,"angle":0.,"width":width,"depth":10.3,"streetHome":true,"plannedByCity":true,"interest":0.,"clipped":false,"yardDepth":1.8}

func house_at(fit:Dictionary)->Dictionary:
	return {"type":"house","x":fit.point.x,"z":fit.point.y,"hp":120.,"ready":true,"buildingRotationV228":0.,"houseDesignV354":fit.design}

func rooms_span(home:Dictionary)->Vector2:
	var low:=INF;var high:=-INF
	for poly:PackedVector2Array in Parcels.rooms_outline(home):
		for p in poly:low=minf(low,p.x);high=maxf(high,p.x)
	return Vector2(low,high)

func run()->void:
	var stock:={"wood":200,"stone":200,"clay":200,"plank":200,"cutstone":40}
	# A party-wall house stands against one side of its plot.
	var width:=7.2
	for hand in [-1.,1.]:
		var parcel:=Market.polygon(lot(0.,width))
		var fit:=Sites.fit_automatic("house@1",Vector2.ZERO,[0.],null,[],[],stock,[0],PackedVector4Array(),1.8,false,Callable(),Callable(),parcel,false,true,true,hand)
		check(not fit.has("error"),"A party-wall house fits a %.1f m plot (side %d)" % [width,hand])
		if fit.has("error"):continue
		check(float(fit.design.get("partyWallSide",0.))==hand,"The house records its party-wall side")
		var span:=rooms_span(house_at(fit))
		var edge:=span.y if hand>0. else span.x
		check(absf(absf(edge)-width*.5)<.32,"The party wall stands on the plot boundary (%.2f m from it)" % absf(absf(edge)-width*.5))
	# Two neighbours: one against its right boundary, the next against its left.
	var left_parcel:=Market.polygon(lot(0.,width))
	var right_parcel:=Market.polygon(lot(width+.01,width))
	var first:=Sites.fit_automatic("house@1",Vector2.ZERO,[0.],null,[],[],stock,[0],PackedVector4Array(),1.8,false,Callable(),Callable(),left_parcel,false,true,true,1.)
	var second:=Sites.fit_automatic("house@1",Vector2(width+.01,0),[0.],null,[],[],stock,[0],PackedVector4Array(),1.8,false,Callable(),Callable(),right_parcel,false,true,true,-1.)
	if not first.has("error") and not second.has("error"):
		var a:=house_at(first);var b:=house_at(second)
		var gap:=rooms_span(b).x-rooms_span(a).y
		check(gap>-.05 and gap<.6,"Neighbouring street houses stand wall to wall (gap %.2f m)" % gap)
		check(not Parcels.rooms_overlap(a,b),"Party-wall neighbours do not share floor space")
		var sites:Array[Dictionary]=Parcels.index([a],2)
		check(Parcels.available(b,2,sites),"A party-wall neighbour is not blocked by the eave clearance")
		var crossing:=b.duplicate(true);crossing.x=a.x+1.
		check(not Parcels.available(crossing,2,sites),"A house whose rooms cross its neighbour's is still refused")
	else:
		check(false,"Both party-wall neighbours fit")
	# A new house joins a neighbour whose wall stands on the shared boundary,
	# and turns its own wall away from a neighbour's side passage.
	if not first.has("error"):
		var Growth:=preload("res://scripts/residential_growth.gd")
		var built:=house_at(first)
		built.streetHome=true
		built.retainedLot=[]
		for v:Vector2 in left_parcel:built.retainedLot.append({"x":v.x-built.x,"y":v.y-built.z})
		var next_lot:=lot(width+.01,width)
		check(Growth.lean_side(next_lot,[built],1.)==-1.,"A new house joins the neighbour standing on the shared boundary")
		var apart:=built.duplicate(true);apart.houseDesignV354.partyWallSide=-1.
		check(Growth.lean_side(next_lot,[apart],-1.)==1.,"A new house turns its party wall away from a neighbour's side passage")
		check(Growth.lean_side(lot(40.,width),[built],-1.)==-1.,"Without neighbours the surveyed side is kept")
	# The neighbour's blocked navigation cells reach over the shared line on
	# the one-metre grid; they must not stop the second house of a pair.
	var refused:=0
	for k in 8:
		var w:=6.2+float(k%4)*.9
		var x0:=float(k)*.13
		var a_fit:=Sites.fit_automatic("house@2",Vector2(x0,0),[0.],null,[],[],stock,[0,1],PackedVector4Array(),1.8,false,Callable(),Callable(),Market.polygon(lot(x0,w)),false,true,true,1.)
		if a_fit.has("error"):refused+=1;continue
		var a_home:=house_at(a_fit);a_home.streetHome=true;a_home.retainedLot=[]
		for v:Vector2 in Market.polygon(lot(x0,w)):a_home.retainedLot.append({"x":v.x-a_home.x,"y":v.y-a_home.z})
		var grid:=preload("res://scripts/local_navigation.gd").new(-30,-30,61,61,func(_x,_z):return true);grid.bind_world({})
		grid.rebuild([a_home],[])
		var b_fit:=Sites.fit_automatic("house@2",Vector2(x0+w+.01,0),[0.],grid,[a_home],[],stock,[0,1],PackedVector4Array(),1.8,false,Callable(),Callable(),Market.polygon(lot(x0+w+.01,w)),false,true,true,-1.)
		if b_fit.has("error"):refused+=1
	check(refused==0,"The second house of a pair fits against a built neighbour (%d of 8 refused)" % refused)
	# A surveyed dense row retains the period plan while connecting both
	# sides, so a third dwelling joins the same frontage.
	for age in [1,2,3]:
		var homes:Array=[]
		var nav:=preload("res://scripts/local_navigation.gd").new(-25,-25,80,60,func(_x,_z):return true)
		nav.bind_world({})
		var last_span:=Vector2.ZERO
		for i in 3:
			var title:=lot(i*7.2,7.2)
			title.depth=11.
			var polygon:=Market.polygon(title)
			var row_fit:=Sites.fit_automatic("house@%d"%age,Vector2(title.x,title.z),[0.],nav,homes,[],stock,[0],PackedVector4Array(),1.8,false,Callable(),Callable(),polygon,true,false,true,0.,"centre",true)
			check(not row_fit.has("error"),"A historic house fits the dense row at age %d position %d" % [age,i])
			if row_fit.has("error"):break
			check(row_fit.design.get("denseRow",false) and not row_fit.design.get("plotRoof",false),"The row keeps its existing period house plan")
			var home:=house_at(row_fit)
			var restored:Dictionary=Sites.base_for_house(home,age,stock)
			check(restored.get("denseRow",false) and restored.rooms==row_fit.design.rooms and restored.get("coveredPassage",[])==row_fit.design.get("coveredPassage",[]),"A restored row house retains its frontage, room geometry and access")
			home.streetHome=true
			home.retainedLot=[]
			for vertex:Vector2 in polygon:home.retainedLot.append({"x":vertex.x-home.x,"y":vertex.y-home.z})
			var span:=rooms_span(home)
			if i>0:
				var gap:=span.x-last_span.y
				check(gap>=0. and gap<.5,"Consecutive row houses stand together (gap %.2f m)" % gap)
				check(not Parcels.rooms_overlap(home,homes.back()),"The adjacent houses keep separate rooms")
			homes.append(home);last_span=span
			nav.rebuild(homes,[])
			var route:Array=row_fit.design.get("coveredPassage",[])
			check(route.size()>=2,"The house has a route to its rear yard")
			if route.size()>=2:
				var model:Dictionary=Sites.Fits.data[row_fit.design.id]
				var factor:=Vector2(model.scale[0],model.scale[2])/Sites.Geometry.PX_PER_M
				var origin:=Sites.Geometry.point(row_fit.design.modelOrigin)
				var door_points:=[]
				for point:Dictionary in [route.front(),route.back()]:
					var door:Vector2=row_fit.point+(Sites.Geometry.point(point)-origin)*factor+Vector2(model.offset[0],model.offset[2])
					door_points.append(nav.nearest({"x":door.x,"z":door.y},2))
				check(not door_points.has(null) and nav.reachable(door_points[0],door_points[1]),"The street door and rear door remain connected")
		check(nav.is_open(0,8) and nav.is_open(14,8) and nav.reachable({"x":0,"z":8},{"x":14,"z":8}),"The street stays connected in front of the row")
	# The street survey pairs neighbours: every other pair shares a wall.
	var layout:={"age":2,"center":Vector2.ZERO,"gates":[],"inner":PackedVector2Array(),"packedOutlines":[],"market":null,"slots":[],"streetBearing":0.,"streetSeed":11,"streetEra":2}
	var border:=PackedVector2Array([Vector2(-60,-50),Vector2(60,-50),Vector2(60,50),Vector2(-60,50)])
	var lots:Array=Streets.frontages(layout,null,border,Vector2.ZERO)
	var party_lots:=lots.filter(func(l):return float(l.get("partyHand",0.))!=0.)
	check(party_lots.size()>=lots.size()*.8,"Surveyed street plots carry a party-wall side")
	var touching:=0
	var touching_lots:={}
	for i in lots.size():
		for j in range(i+1,lots.size()):
			var p:Dictionary=lots[i];var q:Dictionary=lots[j]
			if absf(float(p.angle)-float(q.angle))>.01:continue
			var axis:=Vector2.RIGHT.rotated(-float(p.angle))
			var between:=Vector2(q.x,q.z)-Vector2(p.x,p.z)
			if absf(between.dot(axis.orthogonal()))>3.:continue
			var gap:=absf(between.dot(axis))-(float(p.width)+float(q.width))*.5
			if absf(gap)<.03:
				touching+=1
				touching_lots[i]=true;touching_lots[j]=true
	# The survey also offers shifted alternates for infill, so not every
	# candidate has a neighbour in the same run.
	check(touching_lots.size()>=lots.size()*.3,"Neighbouring plots touch with no gap (%d of %d plots, %d pairs)" % [touching_lots.size(),lots.size(),touching])
	# Upper storeys do not repeat the ground floor's yard walls.
	var walled:=Sites.fit_automatic("house@1",Vector2(40,0),[0.],null,[],[],stock,[0],PackedVector4Array(),1.8,false,Callable(),Callable(),Market.polygon(lot(40.,12.6)),false,true,true)
	if not walled.has("error"):
		var plan:Dictionary=walled.design
		Courtyards.enclose(plan)
		plan.upper={"rooms":plan.rooms.duplicate(true),"openings":[],"wallStyle":plan.get("wallStyle","clay")}
		var Fence:=preload("res://scripts/house_fence.gd")
		check(not Fence.layout(plan).is_empty(),"The ground floor keeps its yard walls")
		var above:=Model.upper_plan(plan)
		check(not above.is_empty() and above.get("upperLevel",false),"The upper storey has its own plan")
		check(Fence.layout(above).is_empty(),"The upper storey draws no yard walls or gates (%d found)" % Fence.layout(above).size())
		check(above.items.is_empty(),"Yard objects stay on the ground")
	# Material order of storeys.
	check(Storey.allowed("stone","wood"),"Timber may stand on masonry")
	check(Storey.allowed("mudbrick","mudbrick"),"Like on like is allowed")
	check(not Storey.allowed("wood","stone"),"Masonry may not stand on timber")
	check(not Storey.allowed("plank","brick"),"Brick may not stand on boards")
	check(not Storey.allowed("mudbrick","cutstone"),"Cut stone may not stand on mud brick")
	var price:=func(cost:Dictionary)->float:
		var total:=0.
		for good:String in cost:total+=float(cost[good])
		return total
	var afford:=func(have:Dictionary,cost:Dictionary)->bool:
		for good:String in cost:
			if float(have.get(good,0))<float(cost[good]):return false
		return true
	var wanted:={"wallStyle":"plank","rooms":[],"upper":{"rooms":[],"wallStyle":"cutstone"}}
	var quote:={"cost":{"wood":20,"plank":10},"fee":30.,"label":"House"}
	check(Storey.settle(wanted,quote,{"wood":40,"plank":40,"stone":40},500.,price,afford)=="rebuilt","A household that can pay rebuilds the ground floor in masonry")
	check(wanted.wallStyle=="cutstone" and wanted.upper.wallStyle=="cutstone","The ground floor takes the upper floor's masonry")
	check(float(quote.cost.get("stone",0))>=6.,"Rebuilding the ground floor costs stone")
	var poor:={"wallStyle":"plank","rooms":[],"upper":{"rooms":[],"wallStyle":"cutstone"}}
	var poor_quote:={"cost":{"wood":20,"plank":10},"fee":30.,"label":"House"}
	check(Storey.settle(poor,poor_quote,{"wood":40,"plank":40},500.,price,afford)=="matched","Without stone the upper floor is built of timber")
	check(poor.wallStyle=="plank" and poor.upper.wallStyle=="plank","The upper floor matches the timber ground floor")
	check(Storey.settle({"wallStyle":"stone","upper":{"wallStyle":"plank"}},{"cost":{},"fee":0.},{},0.,price,afford)=="","A valid house is left alone")
	var old_auto:={"type":"house","houseDesignV354":{"wallStyle":"wood","upper":{"wallStyle":"stone","rooms":[]}}}
	check(Storey.repair_existing(old_auto) and old_auto.houseDesignV354.wallStyle=="stone","An old automatic house gets the masonry ground floor its upper storey needs")
	var player:={"type":"house","ownerAuto":false,"houseDesignV354":{"wallStyle":"wood","upper":{"wallStyle":"stone","rooms":[]}}}
	check(not Storey.repair_existing(player) and player.houseDesignV354.wallStyle=="wood","A player's own design is not changed silently")
	check(not Storey.editor_error({"wallStyle":"wood","upper":{"wallStyle":"stone"}}).is_empty(),"The house editor refuses masonry over timber")
	check(Storey.editor_error({"wallStyle":"stone","upper":{"wallStyle":"wood"}}).is_empty(),"The house editor allows timber over masonry")
	# Measuring house outlines caches generated models; release them before exit.
	for key in Model.model_cache:Model.model_cache[key].free()
	Model.model_cache.clear();Model.cache_order.clear()
	Parcels.model_bounds.clear()
	print("PARTY_WALLS_AND_STOREYS checks=",checks," failures=",failures)
	quit(1 if failures>0 else 0)
