extends RefCounted
const Aside=preload("res://scripts/aside.gd")

const View=preload("res://scripts/detail_view.gd")
const Nav=preload("res://scripts/local_navigation.gd")
const Profile=preload("res://scripts/fortification_profile.gd")
const STOCK=preload("res://data/stock_parcel_bounds.json")
const ATLAS=preload("res://data/procedural_parcel_bounds.json")
const ATLAS_VERSION:=1
const CLEARANCE:=0.55
static var model_bounds:Dictionary={}

# Use the same fitted meshes as detail view. Yards and dirt decals don't
# count as solid walls. Roofs, sheds, eaves and upstairs rooms do.
static func mesh_bounds(node:Node3D,pose:=Transform3D.IDENTITY)->AABB:
	Aside.breathe()
	# Joint depth, nails and paint are not changes to the parcel.
	if node.has_meta("wall_sculpt") or str(node.name).begins_with("YardWork_"):return AABB()
	var box:=AABB()
	if node is MeshInstance3D and node.mesh!=null and node.name not in ["WeatheredYard","CourtyardPaving","WornEntrancePath","YardVerge"]:
		var shape:AABB=pose*node.mesh.get_aabb()
		if shape.end.y>=.65:box=shape
	for child in node.get_children():
		if not child is Node3D or str(child.name).begins_with("HouseholdYard_"):continue
		var shape:=mesh_bounds(child,pose*child.transform)
		if shape.has_volume():box=box.merge(shape) if box.has_volume() else shape
	return box

# Both the atlas and saved measurements are keyed by the complete design,
# build tier, fitted design ID, age and shoreline mode. Never use a similar
# blueprint for an edited or otherwise unrecognised shape.
static func geometry_signature(type:String,age:int,id:String,inland:bool,design:Dictionary)->String:
	var encoded:=JSON.stringify([type,age,id,inland,design])
	return JSON.stringify(JSON.parse_string(encoded)).sha256_text()

# The test and bake tool call the original precise model measurement. This
# also remains the safe fallback for custom or uncatalogued designs.
static func measure_design(type:String,age:int,design:Dictionary,inland:bool,for_footprint:=false)->Rect2:
	Aside.breathe()
	var view:=View.new()
	var model:=view.create_designed_building(type,age,design,1,0,inland,for_footprint)
	var rect:=Rect2()
	if model!=null:
		var box:=mesh_bounds(model)
		rect=Rect2(Vector2(box.position.x,box.position.z),Vector2(box.size.x,box.size.z))
		model.free()
	view.free()
	return rect

# A standard enclosed Stone Age dwelling with a fixed origin has no
# rendered yard structures: its yard polygon and gate only move the
# ignored ground decal and path. Do not extend this rule to workshops,
# fenced yards, changing anchors, porch/inlay geometry, or later eras.
const SIMPLE_STONE_FIELDS:=[
	"build","fences","id","inner","items","lotArea","lotGate","lotOrigin","modelOrigin","openings","periodStyle",
	"roofForm","roofHeight","roofMat","rooms","siteMaterial","siteShape","wallFinishes","wallRuns","wallScale",
	"wallStyle","yard","yardSetting","familyFinish","partyWallSide","streetLineV1"
]
const SIMPLE_STONE_ITEMS:=["bed","basket","table","shelf","bench","jar","periodYardBench"]

static func plain_yard_signature(type:String,age:int,id:String,inland:bool,design:Dictionary)->String:
	Aside.breathe()
	if type!="house" or age!=0 or id!="house" or inland or design.get("id")!="house":return ""
	if design.get("build","wall")!="wall" or int(design.get("periodStyle",0))!=0 or not design.get("lotOrigin") is Dictionary:return ""
	if design.get("rooms",[]).is_empty() or not design.get("fences",[]).is_empty():return ""
	if not design.get("yard") is Array or design.yard.size()<3:return ""
	for field in design:
		if field not in SIMPLE_STONE_FIELDS:return ""
	for item in design.get("items",[]):
		if not item is Dictionary or item.get("type","") not in SIMPLE_STONE_ITEMS:return ""
	var geometry:=design.duplicate()
	for field in ["yard","lotGate","lotArea","yardSetting"]:geometry.erase(field)
	return geometry_signature(type,age,"stone_house_fixed_origin_yard_v1",false,geometry)

static func atlas_rectangle(signature:String,plain_yard:="")->Array:
	if int(ATLAS.data.get("version",0))!=ATLAS_VERSION or OS.get_cmdline_user_args().has("--classic-homes"):return []
	var baked:Variant=ATLAS.data.get("bounds",{}).get(signature)
	if baked==null and not plain_yard.is_empty():baked=ATLAS.data.get("plainStoneYards",{}).get(plain_yard)
	return baked if baked is Array and baked.size()==4 else []

static func local_bounds(building:Dictionary,age:int)->Rect2:
	Aside.breathe()
	var type:String=building.get("shellType",building.type)
	var design:Dictionary=building.get("houseDesignV354",{})
	# The title already protects the courtyard. Measure house eaves
	# separately so the shared boundary does not require a second setback.
	if type=="house" and design.has("lotOrigin") and design.get("fences",[]).any(func(f):return f.get("domesticWall",false)):
		design=design.duplicate()
		design.fences=design.fences.filter(func(f):return not f.get("domesticWall",false) and f.get("kind")!="gateLine")
	var id:=View.building_design_id(type,age,design)
	var stock:Array=STOCK.data.get(id,[]) if design.is_empty() and not building.get("inlandCoast",false) else []
	var rect:=Rect2()
	if stock.size()==4:
		rect=Rect2(stock[0],stock[1],stock[2],stock[3])
	else:
		var inland:bool=building.get("inlandCoast",false)
		var key:Array=[type,age,hash(design),inland]
		if model_bounds.has(key):
			rect=model_bounds[key].rect
			building.parcelMeasurement=model_bounds[key].measurement
		else:
			# A finished custom building carries its exact footprint across game sessions.
			# Canonical JSON also matches integer coordinates reloaded as floats.
			var signature:=geometry_signature(type,age,id,inland,design)
			var saved:Dictionary=building.get("parcelMeasurement",{})
			var measured:Array=saved.get("bounds",[])
			if saved.get("version")==1 and saved.get("signature")==signature and measured.size()==4:
				rect=Rect2(measured[0],measured[1],measured[2],measured[3])
			else:
				var baked:=atlas_rectangle(signature)
				if baked.is_empty():
					baked=atlas_rectangle(signature,plain_yard_signature(type,age,id,inland,design))
				rect=Rect2(baked[0],baked[1],baked[2],baked[3]) if not baked.is_empty() else measure_design(type,age,design,inland,true)
				building.parcelMeasurement={"version":1,"signature":signature,"bounds":[rect.position.x,rect.position.y,rect.size.x,rect.size.y]}
			if model_bounds.size()>=512:model_bounds.erase(model_bounds.keys()[0])
			model_bounds[key]={"rect":rect,"measurement":building.parcelMeasurement}
	if design.has("proportionsV1") and design.get("plot") is Array:
		var land:=preload("res://scripts/building_proportions.gd").land_bounds(design)
		if land.has_area():rect=rect.merge(land) if rect.has_area() else land
	if not rect.has_area():
		var extent:Array=Nav.FOOTPRINTS.get(type,[5.,5.])
		var half:=Vector2(extent[0],extent[1])
		rect=Rect2(-half,half*2.)
	var scale:=Vector2.ONE
	var shell:Variant=building.get("shellScale")
	if shell is Array and shell.size()==3:scale=Vector2(shell[0],shell[2])
	elif type=="house" and not design.has("lotOrigin") and int(building.get("houseUpgradeLevelV218",0))>0:scale=Vector2(1.12,1.10)
	return Rect2(rect.position*scale,rect.size*scale)

static func outline(building:Dictionary,age:int,margin:=0.)->PackedVector2Array:
	Aside.breathe()
	if building.type in Profile.TOWERS and Profile.uses_model(building):
		var r:=Profile.tower_radius(building)+margin
		return preload("res://scripts/fortress_frontage.gd").rectangle(building,r,-r,r)
	if building.get("houseDesignV354",{}).get("plotRoof",false):
		var rooms:=rooms_outline(building)
		if rooms.size()==1:
			if margin==0.:return rooms[0]
			var buffered:=Geometry2D.offset_polygon(rooms[0],margin,Geometry2D.JOIN_MITER)
			if buffered.size()==1:return buffered[0]
	var rect:=local_bounds(building,age).grow(margin)
	var at:=Vector2(building.x,building.z)
	var yaw:=-float(building.get("buildingRotationV228",building.get("shoreAngle",0.)))
	if building.has("shoreAngle") and building.type in ["fisher","harbor"]:
		var plan:Dictionary=building.get("houseDesignV354",{})
		if plan.is_empty():plan=View.Period.get_plan(View.designer_id(building.type,age))
		yaw-=View.Period.coast_yaw(plan)
	return PackedVector2Array([at+rect.position.rotated(yaw),at+Vector2(rect.end.x,rect.position.y).rotated(yaw),at+rect.end.rotated(yaw),at+Vector2(rect.position.x,rect.end.y).rotated(yaw)])

static func box_of(poly:PackedVector2Array)->Rect2:
	var box:=Rect2(poly[0],Vector2.ZERO)
	for point in poly:box=box.expand(point)
	return box

static func solid(building:Dictionary)->bool:
	return float(building.get("hp",0))>0 and not building.get("virtual",false) and building.type not in Profile.TYPES and building.type not in ["field","bridge","dock","road","quay","breakwater","harborcrane","lighthouse","standing_stones","great_fountain","triumphal_arch"] and (building.type!="pasture" or building.get("houseDesignV354",{}).has("proportionsV1"))

static func record(building:Dictionary,age:int,margin:=0.)->Dictionary:
	var poly:=outline(building,age,margin)
	return {"site":building,"poly":poly,"box":box_of(poly)}

static func overlap(a:Dictionary,b:Dictionary)->bool:
	return a.box.intersects(b.box) and not Geometry2D.intersect_polygons(a.poly,b.poly).is_empty()

static func index(buildings:Array,age:int)->Array[Dictionary]:
	var result:Array[Dictionary]=[]
	for b:Dictionary in buildings:
		if solid(b):result.append(record(b,age,CLEARANCE*.5))
	return result

# 5 by 4 zones per detail tile. District geometry is translated into a
# common coordinate system, so negative and outlying zones work the same.
const ZONE_SIZE:=Vector2(225.0/5.0,195.0/4.0)
const ZONE_ORIGIN:=Vector2(-112.5,-97.5)
const MAX_ZONE_SPAN:=64

static func zone_range(box:Rect2)->Rect2i:
	if not box.position.is_finite() or not box.end.is_finite():return Rect2i()
	var first:=Vector2i(((box.position-ZONE_ORIGIN)/ZONE_SIZE).floor())
	var last:=Vector2i(((box.end-ZONE_ORIGIN)/ZONE_SIZE).floor())
	return Rect2i(first,last-first+Vector2i.ONE)

static func spatial_index(buildings:Array,age:int,sources:Variant=null)->Dictionary:
	Aside.breathe()
	var sites:=index(buildings,age)
	if sources is Array and sources.size()==buildings.size():
		# Measurements contain no world position. Preserve them on the
		# authoritative structures, not only on translated district copies.
		for i in buildings.size():
			var target:Dictionary=sources[i]
			var probe:Dictionary=buildings[i]
			if not is_same(target,probe) and solid(probe) and probe.get("parcelMeasurement") is Dictionary:
				target.parcelMeasurement=probe.parcelMeasurement
	if sites.is_empty():return {}
	var zones:Dictionary={}
	var wide:Array[int]=[]
	for i in sites.size():
		var coverage:=zone_range(sites[i].box)
		if not coverage.has_area() or coverage.size.x>MAX_ZONE_SPAN or coverage.size.y>MAX_ZONE_SPAN or coverage.get_area()>MAX_ZONE_SPAN:
			wide.append(i)
			continue
		for z in range(coverage.position.y,coverage.end.y):
			for x in range(coverage.position.x,coverage.end.x):
				var tile:=Vector2i(x,z)
				if not zones.has(tile):zones[tile]=[]
				zones[tile].append(i)
	return {"sites":sites,"zones":zones,"wide":wide}

static func candidate_overlaps(proposed:Dictionary,site:Dictionary,party:bool)->bool:
	if not overlap(proposed,site):return false
	# Street-row houses may share a party wall. The eaves meet, but the
	# rooms and exterior walls still must not cross.
	return not (party and party_house(site.site) and not rooms_overlap(proposed.site,site.site))

static func available(candidate:Dictionary,age:int,sites:Array[Dictionary])->bool:
	var proposed:=record(candidate,age,CLEARANCE*.5)
	var party:=party_house(candidate)
	for site in sites:
		if candidate_overlaps(proposed,site,party):return false
	return true

static func available_in_zones(candidate:Dictionary,age:int,survey:Dictionary)->bool:
	Aside.breathe()
	if survey.is_empty():return true
	var proposed:=record(candidate,age,CLEARANCE*.5)
	var party:=party_house(candidate)
	var coverage:=zone_range(proposed.box)
	var sites:Array[Dictionary]=survey.sites
	if not coverage.has_area() or coverage.size.x>MAX_ZONE_SPAN or coverage.size.y>MAX_ZONE_SPAN or coverage.get_area()>MAX_ZONE_SPAN:
		for site in sites:
			if candidate_overlaps(proposed,site,party):return false
		return true
	for i:int in survey.wide:
		if candidate_overlaps(proposed,sites[i],party):return false
	var seen:Dictionary={}
	for z in range(coverage.position.y,coverage.end.y):
		for x in range(coverage.position.x,coverage.end.x):
			for i:int in survey.zones.get(Vector2i(x,z),[]):
				if seen.has(i):continue
				seen[i]=true
				if candidate_overlaps(proposed,sites[i],party):return false
	return true

static func party_house(building:Dictionary)->bool:
	return building.get("type","")=="house" and building.get("houseDesignV354",{}).get("streetLineV1",false)

# Ground-floor rooms in world metres.
static func rooms_outline(building:Dictionary)->Array:
	Aside.breathe()
	var plan:Dictionary=building.houseDesignV354
	var fit:Dictionary=preload("res://data/building_fits.json").data.get(str(plan.get("id","")),{})
	if fit.is_empty():return []
	var scale:=Vector2(fit.scale[0],fit.scale[2])/preload("res://scripts/house_plan_geometry.gd").PX_PER_M
	var offset:=Vector2(fit.offset[0],fit.offset[2])
	var origin:=preload("res://scripts/house_plan_collision.gd").origin(plan)
	var at:=Vector2(building.x,building.z)
	var yaw:=-float(building.get("buildingRotationV228",0.))
	var result:=[]
	for room:Dictionary in plan.get("rooms",[]):
		var polygon:=preload("res://scripts/house_plan_geometry.gd").room_polygon(room)
		for i in polygon.size():polygon[i]=at+((polygon[i]-origin)*scale+offset).rotated(yaw)
		if polygon.size()>=3:result.append(polygon)
	return result

static func rooms_overlap(a:Dictionary,b:Dictionary)->bool:
	for first:PackedVector2Array in rooms_outline(a):
		for second:PackedVector2Array in rooms_outline(b):
			for piece:PackedVector2Array in Geometry2D.intersect_polygons(first,second):
				var twice:=0.
				for i in piece.size():twice+=piece[i].cross(piece[(i+1)%piece.size()])
				if absf(twice)*.5>.02:return true
	return false

static func overlap_area(a:Dictionary,b:Dictionary)->float:
	if not a.box.intersects(b.box):return 0.
	var total:=0.
	for poly:PackedVector2Array in Geometry2D.intersect_polygons(a.poly,b.poly):
		var twice:=0.
		for i in poly.size():twice+=poly[i].cross(poly[(i+1)%poly.size()])
		total+=absf(twice)*.5
	return total

static func change_clear(before:Dictionary,after:Dictionary,buildings:Array,age:int)->bool:
	var proposed:=record(after,age,CLEARANCE*.5)
	var original:=record(before,age,CLEARANCE*.5)
	for b:Dictionary in buildings:
		if is_same(b,before) or not solid(b):continue
		var other:=record(b,age,CLEARANCE*.5)
		if overlap_area(proposed,other)>overlap_area(original,other)+.02:return false
	return true

static func obstructed_house(buildings:Array,age:int)->Dictionary:
	Aside.breathe()
	# Keep earlier homes and functions that need a particular site. Report
	# an exact solid overlap, never a shared path, hedge, or yard boundary.
	var sites:=index(buildings,age)
	for i in range(sites.size()-1,-1,-1):
		var home:Dictionary=sites[i].site
		if home.type!="house" or not home.get("ready",false) or home.get("disabled",false):continue
		var body:=record(home,age)
		for j in sites.size():
			if i==j:continue
			var other:Dictionary=sites[j].site
			if other.type=="house" and j>i and other.get("ready",false):continue
			if not body.box.intersects(sites[j].box):continue
			if overlap(body,record(other,age)):return home
	return {}
