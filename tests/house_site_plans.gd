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
	var factory := Detail.new()
	for age in 7:
		var id := Detail.designer_id("house",age)
		var fit := float(Detail.MODEL_FITS.data[id].scale[0])/Plan.PX_PER_M
		for shape in 3:
			var design := Sites.design(id,shape,age%4)
			if age==2:
				assert(design.ironFamily=="house" and design.rooms.size()==3 and design.roofMat=="romanTile")
				var wing_difference:=float(design.rooms[1].b.y)-float(design.rooms[2].b.y)
				assert(signf(wing_difference)==[0,1,-1][shape])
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
			assert(absf(Sites.area(yard)-floor_area-Sites.YARD_AREA)<0.001)
			var model := factory.create_designed_building("house",age,design)
			assert(model!=null and model.find_child("RoofDeck*",true,false)!=null)
			model.free()
	factory.free()
	Detail.HousePlanModel.clear_cache()
	print("HOUSE_PLANS_OK 21 era and shape combinations; stock, area, rotation and occupied lot")
	quit()
