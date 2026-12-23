extends RefCounted
const Aside=preload("res://scripts/aside.gd")

const Economy = preload("res://scripts/economy_rules.gd")

static func cost_for(type: String) -> Dictionary:
	return Economy.DATA.data.buildings.get(type, {}).get("cost", {})

static func shortage(stock: Dictionary, cost: Dictionary) -> Dictionary:
	Aside.breathe()
	var result: Dictionary = {}
	for key in cost:
		if key == "bread":
			continue
		var missing := float(cost[key]) - float(stock.get(key, 0.0))
		if missing > 0.0:
			result[key] = missing
	if cost.has("bread"):
		var available := 0.0
		for key in Economy.DATA.data.food_nutrition:
			var consumed := float(cost.get(key, 0.0)) if key != "bread" else 0.0
			available += maxf(0.0, float(stock.get(key, 0.0)) - consumed) * float(Economy.DATA.data.food_nutrition[key])
		var missing := float(cost.bread) - available
		if missing > 0.0:
			result.bread = missing
	return result

static func format(resources: Dictionary) -> String:
	var parts := PackedStringArray()
	for key in resources:
		var value := float(resources[key])
		var display := str(roundi(value)) if is_equal_approx(value, roundf(value)) else "%.1f" % (ceilf(value * 10.0) / 10.0)
		var name := "Food" if key == "bread" else str(Economy.DATA.data.resource_names.get(key, key))
		parts.append("%s %s" % [name, display])
	return ", ".join(parts)

static func cost_line(cost: Dictionary) -> String:
	return "Free" if cost.is_empty() else format(cost)

static func entrance_marker(door:Vector2,front:Vector2,road:Vector2,height_at:Callable,parcel:=PackedVector2Array())->ArrayMesh:
	Aside.breathe()
	var surface:=SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var mat:=StandardMaterial3D.new()
	mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color=Color("ffe29b")
	mat.cull_mode=BaseMaterial3D.CULL_DISABLED
	surface.set_material(mat)
	var side:=front.orthogonal()
	var points:Array[Vector2]=[door-front*.35,door+front*1.5+side*.78,door+front*1.5-side*.78]
	var distance:=road.distance_to(door)
	var along:=door.direction_to(road)
	var across:=along.orthogonal()*.22
	for i in range(1,ceili(distance/1.35)):
		var a:=door+along*(i*1.35)
		var b:=a+along*minf(.76,distance-i*1.35)
		points.append_array([a+across,b+across,b-across,a+across,b-across,a-across])
	for i in parcel.size():
		var first:Vector2=parcel[i];var last:Vector2=parcel[(i+1)%parcel.size()]
		var half:=first.direction_to(last).orthogonal()*.075
		var segments:=maxi(1,ceili(first.distance_to(last)/1.4))
		for j in segments:
			var a:=first.lerp(last,float(j)/segments);var b:=first.lerp(last,float(j+1)/segments)
			points.append_array([a+half,b+half,b-half,a+half,b-half,a-half])
	for p:Vector2 in points:surface.add_vertex(Vector3(p.x,float(height_at.call(p.x,p.y))+.14,p.y))
	return surface.commit()
