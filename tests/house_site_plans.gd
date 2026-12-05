extends SceneTree
const Sites = preload("res://scripts/house_site_plans.gd")
const Detail = preload("res://scripts/detail_view.gd")
const Plan = preload("res://scripts/house_plan_geometry.gd")

func _initialize() -> void:
	var nav := LocalNavigation.new(-8,-8,17,17,func(x,_z):return absi(x)<=2)
	var solution := Sites.choose("house",1,Vector2.ZERO,null,7,nav,[],[])
	assert(not solution.has("error") and is_equal_approx(solution.yaw,PI/2))
	assert(Sites.choose("house",1,Vector2.ZERO,0.0,7,nav,[],[]).has("error"))
	var open := LocalNavigation.new(-8,-8,17,17,func(_x,_z):return true)
	var existing := {"type":"house","x":0,"z":0,"hp":100,"houseDesignV354":Sites.design("house",0,0)}
	assert(Sites.choose("house",0,Vector2.ZERO,null,9,open,[existing],[]).has("error"))
	assert(Sites.recipe({"wood":12})==0)
	assert(Sites.recipe({"wood":4,"stone":8})==1)
	assert(Sites.recipe({"wood":4,"clay":12})==2)
	assert(Sites.recipe({"plank":16})==3)
	var rich:={"wood":80,"stone":80,"clay":80,"cutstone":20}
	var poor:={"wood":2,"plank":5,"clay":5}
	assert(Sites.roman_cost(0,poor)=={"wood":2,"plank":5,"clay":5})
	var meadow:=LocalNavigation.new(-20,-20,41,41,func(_x,_z):return true)
	assert(Sites.choose("house@2",0,Vector2.ZERO,0,9,meadow,[],[],rich).shape==1)
	assert(Sites.choose("house@2",0,Vector2.ZERO,0,9,meadow,[],[],poor).shape==0)
	assert(Sites.choose("house@2",3,Vector2.ZERO,0,9,meadow,[],[],rich).shape==2)
	var narrow:=LocalNavigation.new(-20,-20,41,41,func(x,_z):return abs(x)<=4)
	var fallback:=Sites.choose("house@2",0,Vector2.ZERO,0,9,narrow,[],[],rich)
	assert(not fallback.has("error") and fallback.shape==0)
	var previous: Dictionary=JSON.parse_string(JSON.stringify(Sites.roman_layout(1,true).plan))
	var custom:=previous.duplicate(true)
	custom.items.append({"type":"bench","point":{"x":710,"y":510}})
	var old_houses:=[{"type":"house","houseDesignV354":previous},{"type":"house","houseDesignV354":custom}]
	Sites.update_stock_houses({"economy":{"buildings":old_houses}})
	assert(old_houses[0].houseDesignV354.streetHouse and old_houses[0].houseDesignV354.yard==previous.yard)
	assert(old_houses[1].houseDesignV354==custom)
	var factory := Detail.new()
	for age in 7:
		var primary_furnishings := 0
		var id := Detail.designer_id("house",age)
		var fit := float(Detail.MODEL_FITS.data[id].scale[0])/Plan.PX_PER_M
		for shape in 3:
			var design := Sites.design(id,shape,age%4)
			if age==2:
				assert(design.ironFamily=="house" and design.roofMat=="romanTile")
				assert(design.has("upper")== (shape==2))
				assert(design.streetHouse)
				assert(design.rooms.any(func(room):return room.has("shedHigh"))==(shape==1))
				assert(Sites.area(Array(Sites.boundary(shape,id)))>Sites.area(Array(Sites.roman_layout(shape,true).yard)))
				var bound:=Sites.boundary(shape,id).duplicate()
				var placed:=Sites.parcel(id,shape,Vector2(9,8),PI/2)
				assert(bound==Sites.boundary(shape,id) and bound!=placed)
				var origin:=Detail.HousePlanModel.PlanCollision.origin(design)
				for i in bound.size():
					assert(bound[i].distance_to((Plan.point(design.yard[i])-origin)*fit)<0.001)
				assert(Sites.parcel(id,shape,Vector2.ZERO,0,true)!=Sites.parcel(id,shape,Vector2.ZERO,0))
			var floor_area := 0.0
			for room in design.rooms:
				floor_area += Sites.area(Array(Plan.room_polygon(room)))*fit*fit
			var yard := []
			for p in design.yard:yard.append((Plan.point(p)-Vector2(480,312))*fit)
			if age==2:
				var covered:=floor_area
				if design.has("courtRoof"):
					var ring: Array=design.courtRoof
					covered+=((ring[2]-ring[0])*(ring[3]-ring[1])-(ring[6]-ring[4])*(ring[7]-ring[5]))*fit*fit
				var outdoor:=Sites.area(yard)-covered
				assert(outdoor>Sites.YARD_AREA and outdoor>covered)
				print("ROMAN_AREA ",shape," covered=",covered," open=",outdoor)
			elif age==0:assert(absf(Sites.area(yard)-floor_area-Sites.YARD_AREA)<0.001)
			else:assert(Sites.area(yard)-floor_area>Sites.YARD_AREA+6.0)
			var site:={"type":"house","houseDesignV354":design,"x":8.0,"z":12.0,"buildingRotationV228":0.41}
			var drawn:=Sites.saved_parcel(site)
			var reserved:=Sites.parcel(id,shape,Vector2(8,12),0.41)
			if age>0:
				assert(drawn.size()==reserved.size())
				for edge in drawn.size():assert(drawn[edge].distance_to(reserved[edge])<0.01)
			var model := factory.create_designed_building("house",age,design)
			assert(model!=null and model.find_children("*","MeshInstance3D",true,false).any(func(node):return node.has_meta("house_roof") or str(node.name).begins_with("RoofDeck")),"Missing roof for "+id+" shape "+str(shape))
			assert((model.find_child("DomesticFront_*",true,false)!=null)==(age>0))
			if age>0:
				var groups:=model.find_children("HouseholdYard_*","Node3D",true,false)
				assert(not groups.is_empty(),"Expected domestic yard furnishings for "+id+" shape "+str(shape))
				if model.find_child("HouseholdYard_0",true,false)!=null:primary_furnishings+=1
			if age==0 and shape==1:assert(design.rooms[0].type=="round")
			if age==2:
				assert((model.find_child("SecondStorey",true,false)!=null)==(shape==2))
			model.free()
		if age>0:assert(primary_furnishings>0,"Full household work area must fit at least one standard lot in "+id)
	factory.free()
	Detail.HousePlanModel.clear_cache()
	print("HOUSE_PLANS_OK 21 era and shape combinations; stock, area, rotation and occupied lot")
	quit()
