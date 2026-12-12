extends RefCounted

const Garden=preload("res://scripts/domestic_garden.gd")
const Plan = preload("res://scripts/house_plan_geometry.gd")
const Facade = preload("res://scripts/house_facade_details.gd")
const Yard = preload("res://scripts/house_domestic_yard.gd")
const Catalog = preload("res://data/house_editor_catalog.json")
const Models = preload("res://scripts/household_models.gd")
const Frames := ["", "wood", "romanTravertine", "norseTimber", "lappedPine", "millBrick", "modernCedar"]
const Accents := ["", "aegeanRed", "romanRed", "norsePaint", "maritimePaint", "castIron", "metalTrim"]
const TRADE_PROPS:={"lumber":"logs","gather_wood":"logs","saw":"logs","mason":"workbench","smith":"workbench","weaver":"periodWeaving","tailor":"periodWeaving","farm":"basket","fisher":"periodWillowBasket","market":"crate","merchant_house":"crate","warehouse":"crate","builder":"workbench","pottery_kiln":"periodPottery"}
const Secondary := [[], ["periodWillowBasket", "bronzePaintedJar"], ["periodPottery", "periodGarden"],
	["periodWeaving", "periodWillowBasket"], ["barrel", "periodYardBench"],
	["coalPile", "barrel"], ["periodYardBench", "periodGarden"]]

# One surface per finish, including the small fittings around multiple openings.
class Joinery:
	var surfaces := {}
	func member(a: Vector3, b: Vector3, height: float, depth: float, finish: String) -> void:
		var delta := b-a
		if delta.length_squared()<0.00001:return
		var x := delta.normalized()
		var z := x.cross(Vector3.UP if absf(x.y)<0.99 else Vector3.BACK).normalized()
		var pose := Basis(delta,z.cross(x)*height,z*depth)
		if not surfaces.has(finish):
			var surface:=SurfaceTool.new()
			surface.begin(Mesh.PRIMITIVE_TRIANGLES)
			surfaces[finish]=surface
		surfaces[finish].append_from(Facade.unit_box,0,Transform3D(pose,(a+b)*0.5))

	func install(parent: Node3D, model: Node3D, label: String) -> void:
		for finish: String in surfaces:
			var surface: SurfaceTool=surfaces[finish]
			surface.set_material(model.material_for(finish))
			var node:=MeshInstance3D.new()
			node.name=label+"_"+finish
			node.mesh=surface.commit()
			parent.add_child(node)

static func build(model: Node3D, design: Dictionary, geometry: Dictionary, age: int, height: float) -> void:
	if geometry.floors.is_empty() or design.get("build","wall")=="open":return
	var joinery:=Joinery.new()
	for edge: Dictionary in geometry.walls:
		if edge.group!="outer" or edge.get("curved",false):continue
		var n:=Facade.exterior(edge,geometry.floors)
		var out:=Vector3(n.x,0,n.y)
		for span: Dictionary in Plan.split_wall(edge,design):
			if not span.has("opening"):continue
			var a: Vector3=model.local(span.a)
			var b: Vector3=model.local(span.b)
			if a.distance_to(b)<0.2:continue
			if span.type=="window":
				window(joinery,a,b,out,age,str(span.opening.get("style","hole")),height)
			elif span.type=="door":
				door(joinery,a,b,out,age,height,design.get("upperLevel",false))
	joinery.install(model,model,"DomesticFront")
	if not design.get("upperLevel",false) and design.get("yard") is Array:
		dress_yard(model,design,geometry,age)

static func window(kit: Joinery,a: Vector3,b: Vector3,out: Vector3,age: int,style: String,height: float) -> void:
	var axis:=a.direction_to(b)
	var y:=Plan.window_span(age,style)
	var sill:=y.x
	var head:=minf(y.y,height-0.12)
	if head<sill+0.14:return
	var frame: String=Frames[age]
	var paint: String=Accents[age]
	var face:=out*0.15
	var middle:=(a+b)*0.5
	kit.member(a-axis*0.07+face+Vector3.UP*(sill-0.04),b+axis*0.07+face+Vector3.UP*(sill-0.04),0.09,0.23,frame)
	match age:
		1,2,3,4:
			# The leaves are folded against the outside wall. A light gap
			# between battens keeps the shutter legible at town scale.
			var width:=clampf(a.distance_to(b)*0.44,0.13,0.34)
			for sign_: float in [-1.0,1.0]:
				var jamb:=(a if sign_<0 else b)+face+axis*sign_*0.055
				var tip:=jamb+axis*sign_*width
				var leaf: String=paint if age in [2,4] else frame
				for i in 3:
					var at:=jamb.lerp(tip,(i+0.5)/3.0)+Vector3.UP*(sill+head)*0.5
					kit.member(at-axis*width*0.15,at+axis*width*0.15,head-sill,0.05,leaf)
				for y_band: float in [sill+0.06,head-0.06]:
					kit.member(jamb+out*0.04+Vector3.UP*y_band,tip+out*0.04+Vector3.UP*y_band,0.055,0.052,frame)
				if age==3:kit.member(jamb+out*0.04+Vector3.UP*(sill+0.09),tip+out*0.04+Vector3.UP*(head-0.09),0.045,0.05,frame)
		5:
			# A shallow segmental brick arch with individual radial joints.
			var half:=a.distance_to(b)*0.52+0.05
			for i in 7:
				var u:=-1.0+(i+0.08)*2.0/7.0
				var v:=-1.0+(i+0.92)*2.0/7.0
				kit.member(middle+axis*half*u+face+Vector3.UP*(head+0.08+0.11*(1-u*u)),
					middle+axis*half*v+face+Vector3.UP*(head+0.08+0.11*(1-v*v)),0.14,0.16,frame)
		6:
			for reach: float in [0.19,0.32,0.45]:
				kit.member(a-axis*0.075+out*reach+Vector3.UP*(head+0.095),b+axis*0.075+out*reach+Vector3.UP*(head+0.095),0.065,0.085,frame)
			for end: Vector3 in [a,b]:
				kit.member(end+out*0.10+Vector3.UP*(head-0.10),end+out*0.44+Vector3.UP*(head+0.055),0.04,0.04,paint)

static func door(kit: Joinery,a: Vector3,b: Vector3,out: Vector3,age: int,height: float,upper: bool) -> void:
	var axis:=a.direction_to(b)
	var width:=a.distance_to(b)
	var frame: String=Frames[age]
	var accent: String=Accents[age]
	var lintel:=minf(height-0.045,1.82 if age==1 else 1.78)
	var face:=out*0.16
	for at: Vector3 in [a-axis*0.065,b+axis*0.065]:
		# A projecting foot and a shaped capital catch light around the recess.
		for band in [[0.16,0.24,0.18],[lintel-0.07,0.14,0.085]]:
			var p:=at+face+Vector3.UP*float(band[0])
			kit.member(p-axis*float(band[1])*0.5,p+axis*float(band[1])*0.5,float(band[2]),0.19,frame)
	if not upper:
		var sill:=face+out*0.13+Vector3.UP*0.035
		kit.member(a-axis*0.08+sill,b+axis*0.08+sill,0.07,0.39,"wood" if age==3 else "cutstone")
	if age in [1,3,4,6]:
		kit.member(a-axis*0.15+face+Vector3.UP*lintel,b+axis*0.15+face+Vector3.UP*lintel,0.095,0.18,accent)
	elif age==2:
		for i in 5:
			var angle:=PI*(i+0.5)/5
			var stone:=(a+b)*0.5+axis*(cos(angle)*width*0.56)+face+Vector3.UP*(lintel+sin(angle)*0.17)
			kit.member(stone-axis*0.055,stone+axis*0.055,0.14,0.17,frame)
	else:
		var crown:=face+Vector3.UP*lintel
		kit.member(a-axis*0.12+crown,b+axis*0.12+crown,0.13,0.21,frame)

# Test a segment against both axes of the proposed furnishing rectangle.
static func crosses_rect(rect: Rect2, a: Vector2, b: Vector2) -> bool:
	var delta:=b-a
	var enter:=0.0
	var leave:=1.0
	for axis in 2:
		if absf(delta[axis])<0.001:
			if a[axis]<rect.position[axis] or a[axis]>rect.end[axis]:return false
		else:
			var start:float=(rect.position[axis]-a[axis])/delta[axis]
			var end:float=(rect.end[axis]-a[axis])/delta[axis]
			enter=maxf(enter,minf(start,end))
			leave=minf(leave,maxf(start,end))
			if enter>leave:return false
	return true

static func crosses_boundary(plot: Rect2, polygon: PackedVector2Array) -> bool:
	for i in polygon.size():
		if crosses_rect(plot,polygon[i],polygon[(i+1)%polygon.size()]):return true
	return false

static func free_site(plot: Rect2, yard: PackedVector2Array, floors: Array, routes: Array, items: Array[Vector3]) -> bool:
	var center:=plot.get_center()
	if not Geometry2D.is_point_in_polygon(center,yard) or crosses_boundary(plot,yard):return false
	for floor_poly: PackedVector2Array in floors:
		if Geometry2D.is_point_in_polygon(center,floor_poly) or crosses_boundary(plot,floor_poly):return false
	for route: Dictionary in routes:
		if crosses_rect(plot.grow(float(route.get("margin",28.0))),route.start,route.end):return false
	for item in items:
		var at:=Vector2(item.x,item.y)
		if at.distance_squared_to(at.clamp(plot.position,plot.end))<item.z*item.z:return false
	return true

static func furniture_bounds(node: Node3D, parent: Transform3D) -> Rect2:
	var pose:=parent*node.transform
	var rect:=Rect2()
	if node is MeshInstance3D and node.mesh!=null:
		var box: AABB=pose*node.mesh.get_aabb()
		rect=Rect2(Vector2(box.position.x,box.position.z),Vector2(box.size.x,box.size.z))
	for child in node.get_children():
		if not child is Node3D:continue
		var child_rect:=furniture_bounds(child,pose)
		if child_rect.has_area():rect=rect.merge(child_rect) if rect.has_area() else child_rect
	return rect

static func choose_place(prop: Node3D, seed_value: int, bounds: Rect2, yard: PackedVector2Array,
		floors: Array, routes: Array, items: Array[Vector3], placed:Array[Rect2], edge_first:=false) -> Dictionary:
	var footprints:Array[Rect2]=[]
	for turn in 4:
		var pose:=Transform3D(Basis(Vector3.UP,turn*PI/2),Vector3.ZERO)
		var furniture:=furniture_bounds(prop,pose)
		footprints.append(Rect2(furniture.position*Plan.PX_PER_M,furniture.size*Plan.PX_PER_M).grow(6.0))
	# Visit each centre once. A quarter turn can fit a long object along the wall.
	var tries:=0
	var fallback:={}
	var best:=-INF
	for sample in 168:
		var index:=posmod(seed_value+43*sample,168)
		var uv:=Vector2((index%14+0.5)/14.0,(floorf(index/14.0)+0.5)/12.0)
		var at:=bounds.position+bounds.size*uv
		for alternate in 4:
			var turn:=posmod(seed_value+alternate,4)
			var plot:=footprints[turn]
			plot.position+=at
			var overlaps:=false
			for earlier:Rect2 in placed:
				if earlier.intersects(plot,true):
					overlaps=true
					break
			if overlaps or not free_site(plot,yard,floors,routes,items):continue
			var result:={"at":at,"yaw":turn*PI/2,"plot":plot}
			if not edge_first:return result
			# Prefer a long edge of the bed against a boundary to avoid
			# scattering plants in the working space in the middle.
			var dx:=minf(plot.position.x-bounds.position.x,bounds.end.x-plot.end.x)
			var dy:=minf(plot.position.y-bounds.position.y,bounds.end.y-plot.end.y)
			var score:=-minf(dx,dy)
			if (dx<dy)==(plot.size.x<plot.size.y):score+=40.
			if score>best:
				best=score
				fallback=result
			tries+=1
			if tries>=9:return fallback
			break
	return fallback

static func dress_yard(model: Node3D, design: Dictionary, geometry: Dictionary, age: int) -> void:
	var yard:=PackedVector2Array()
	for point in design.yard:yard.append(Plan.point(point))
	if yard.size()<3:return
	var bounds:=Rect2(yard[0],Vector2.ZERO)
	for p in yard:bounds=bounds.expand(p)
	var routes:=Yard.paths(design)
	var passage:Array=design.get("coveredPassage",[])
	for i in range(1,passage.size()):
		routes.append({"start":Plan.point(passage[i-1]),"end":Plan.point(passage[i]),"margin":45.})
	var stairs:Variant=design.get("stairs")
	if stairs==null and design.get("upper") is Dictionary:stairs=design.upper.get("stairs")
	if stairs is Dictionary and stairs.has("start") and stairs.has("end"):
		routes.append({"start":Plan.point(stairs.start),"end":Plan.point(stairs.end),"margin":44.})
	var occupied:Array[Vector3]=[]
	for item: Dictionary in design.get("items",[]):
		var p:=Plan.point(item.point)
		var size: Array=Catalog.data.itemSizes.get(item.type,[56,56])
		occupied.append(Vector3(p.x,p.y,0.5*Vector2(size[0],size[1]).length()))
	for fence: Dictionary in design.get("fences",[]):
		routes.append({"start":Plan.point(fence.a),"end":Plan.point(fence.b)})
	var veranda: bool = design.get("periodOrnament","")=="veranda" and design.get("roofForm","")!="pediment"
	for opening: Dictionary in design.get("openings",[]):
		if opening.type=="door":
			var p:=Plan.point(opening.point)
			occupied.append(Vector3(p.x,p.y,75.0))
			if veranda and opening.get("group","")=="outer":
				var hit := Plan.nearest_wall(p,geometry.walls,2.0)
				if not hit.is_empty() and hit.edge.group=="outer":
					var offset := Facade.exterior(hit.edge,geometry.floors)*Plan.PX_PER_M*0.64
					routes.append({"start":hit.edge.a+offset,"end":hit.edge.b+offset,"margin":48.0})
				veranda=false
	var variant:int=model.texture_variant
	var placed:Array[Rect2]=[]
	for slot in 2:
		var prop:=Node3D.new()
		prop.name="HouseholdYard_"+str(slot)
		if slot==0:
			yard_group(model,prop,age,variant)
		else:
			var choices: Array=Secondary[age]
			if not str(design.get("yardTrade","")).is_empty():
				add_prop(prop,str(design.yardTrade),Vector3.ZERO,0.78,variant)
			elif design.get("yardProsperous",false):
				add_prop(prop,"periodGarden",Vector3.ZERO,0.85,variant)
			elif not placed.is_empty():
				add_prop(prop,choices[posmod(variant+int(design.get("siteShape",0)),choices.size())],Vector3.ZERO,1.0,variant)
			else:
				# A single vessel or basket fits even when the full work area cannot.
				var small_kind: String=["","bronzePaintedJar","periodPottery","periodWillowBasket","barrel","periodWillowBasket","periodGarden"][age]
				add_prop(prop,small_kind,Vector3.ZERO,0.62,variant)
		var place:=choose_place(prop,variant*13+age*7+slot*17,bounds,yard,geometry.floors,routes,occupied,placed)
		if place.is_empty():
			prop.free()
			continue
		prop.position=model.local(place.at)
		prop.rotation.y=place.yaw
		model.add_child(prop)
		placed.append(place.plot)
	var setting:=str(design.get("yardSetting",""))
	var size:=float(design.get("lotArea",bounds.get_area()/(Plan.PX_PER_M*Plan.PX_PER_M)))
	var local_seed:=hash([design.get("lotOrigin",{}),age,variant,design.get("siteShape",0)])
	var climate:=str(design.get("regionalArchitectureV1",{}).get("climate","temperate"))
	var rich:=bool(design.get("yardProsperous",false) or design.get("yardEnclosureV1")=="walled")
	var rural:bool=setting=="village" or (setting.is_empty() and size>120. and not design.get("streetLineV1",false))
	var fruit:="olive" if climate=="dry" else "plum" if climate=="monsoon" or local_seed%3==0 else "apple"
	var choices:=[]
	if rural:
		choices=[fruit,"kitchen" if age<3 or local_seed%2==0 else "beans","border","linen" if local_seed%3 else "jars"]
		if rich and climate!="cold":choices[2]="vine"
	elif setting=="first" or size<48.:
		choices=["urn" if local_seed%2 else "border"]
	else:
		choices=["vine" if rich and climate!="cold" and local_seed%2 else fruit,"border" if local_seed%3 else "jars"]
		if size>82.:choices.append("kitchen" if not rich else "urn")
	for i in choices.size():
		var kind:String=choices[i]
		var piece:=Garden.mesh_for(kind)
		var place:=choose_place(piece,local_seed+i*53,bounds,yard,geometry.floors,routes,occupied,placed,true)
		if place.is_empty():
			piece.free()
			if i>0 or placed.size()>=2:continue
			piece=Garden.mesh_for("urn")
			place=choose_place(piece,local_seed,bounds,yard,geometry.floors,routes,occupied,placed)
			if place.is_empty():
				piece.free()
				continue
		piece.name="HouseholdYard_Plant"+str(i)
		piece.position=model.local(place.at)
		piece.rotation.y=place.yaw
		model.add_child(piece)
		placed.append(place.plot)

static func add_prop(parent: Node3D, kind: String, at: Vector3, scale_factor:=1.0, variant:=0) -> void:
	var item:Node3D=Models.create(kind,0,variant)
	if not item:
		var scene: PackedScene=load("res://assets/house_items/"+kind+".glb")
		item=scene.instantiate() as Node3D
	item.position=at
	item.scale*=scale_factor
	parent.add_child(item)

static func yard_group(model: Node3D,parent: Node3D,age: int,variant: int) -> void:
	var kit:=Joinery.new()
	match age:
		1:
			add_prop(parent,"saddleQuern",Vector3(-0.29,0,0.15),1.0,variant)
			add_prop(parent,"householdJar",Vector3(0.37,0,-0.09),1.0,variant)
		2:
			# Vine stakes, crosspieces and a terracotta vessel in the court.
			for x: float in [-0.57,0.57]:
				kit.member(Vector3(x,0,-0.15),Vector3(x,1.38,-0.15),0.065,0.065,"wood")
			for y: float in [0.39,0.78,1.17,1.32]:
				kit.member(Vector3(-0.65,y,-0.15),Vector3(0.65,y,-0.15),0.047,0.046,"wood")
			for i in 3:
				var x:=-0.46+i*0.32
				kit.member(Vector3(x,0,-0.12),Vector3(x+0.24,1.21,-0.12),0.041,0.04,"wood")
				for j in 4:
					var leaf:=Vector3(x+j*0.065,0.34+j*0.23,-0.10)
					var sign_:=-1.0 if j%2==0 else 1.0
					kit.member(leaf,leaf+Vector3(sign_*0.16,0.085,0.05),0.11,0.065,"planterLeaf")
			add_prop(parent,"householdJar",Vector3(0.30,0,0.36),1.0,variant)
		3:
			add_prop(parent,"logs",Vector3.ZERO,0.8,variant)
			for x: float in [-0.65,0.65]:
				kit.member(Vector3(x,0,0.10),Vector3(x,0.91,0.10),0.09,0.10,"norseTimber")
			kit.member(Vector3(-0.75,0.99,0.10),Vector3(0.75,0.99,0.10),0.11,0.74,"norseShingle")
		4,5:
			for x: float in [-0.74,0.74]:
				kit.member(Vector3(x,0,-0.04),Vector3(x,1.28,-0.04),0.065,0.065,"wood")
				kit.member(Vector3(x,1.24,-0.04),Vector3(0,1.15,0),0.022,0.022,"rope")
			for i in 3:
				var x:=-0.5+0.43*i
				var hem:=0.48+0.11*posmod(variant+i,3)
				for j in 4:
					var p:=Vector3(x+j*0.073,0.0,0.018*cos(j*1.8))
					kit.member(p+Vector3.UP*hem,p+Vector3.UP*(1.16+0.055*absf(x)),0.023,0.082,
						"khakiCanvas" if i!=1 else "maritimePaint")
			add_prop(parent,"barrel" if age==4 else "periodWillowBasket",Vector3(0.42,0,0.39),0.63,variant)
		6:
			for z: float in [-0.24,0.24]:
				kit.member(Vector3(-0.68,0.23,z),Vector3(0.68,0.23,z),0.40,0.06,"modernCedar")
			for x: float in [-0.66,0.66]:
				kit.member(Vector3(x,0.23,-0.24),Vector3(x,0.23,0.24),0.40,0.06,"modernCedar")
			kit.member(Vector3(-0.62,0.38,0),Vector3(0.62,0.38,0),0.04,0.44,"landDirt")
			for i in 7:
				var p:=Vector3(-0.51+0.17*i,0.40,0.075*cos(i*1.9))
				for j in 4:
					var dir:=Vector3(cos(j*1.57+i),1.4,sin(j*1.57+i))
					kit.member(p,p+dir*(0.11+0.025*posmod(i+j,3)),0.07,0.08,"planterLeaf")
	kit.install(parent,model,"HouseholdFurniture")
