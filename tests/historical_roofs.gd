extends SceneTree
## godot --headless -s res://tests/historical_roofs.gd
const Brief=preload("res://scripts/building_proportions.gd")
const View=preload("res://scripts/detail_view.gd")
const Model=preload("res://scripts/house_plan_model.gd")
const Roof=preload("res://scripts/historical_roof_mesh.gd")
const Geo=preload("res://scripts/house_plan_geometry.gd")
const Region=preload("res://scripts/regional_architecture.gd")
const Map=preload("res://scripts/house_period_city_lod.gd")
const Paint=preload("res://scripts/painted_building_materials.gd")
const Climate=preload("res://scripts/envelope_profiles.gd")
var checks:=0
var failed:=0
var shapes:=0
var models:=0
var surfaces:=0
var verified:={}
var view:=View.new()

func check(ok:bool,what:String) -> void:
	checks+=1
	if ok:return
	failed+=1
	if failed<30:push_error(what)

func heights(mat:Material,label:String) -> void:
	check(mat is ShaderMaterial and mat.shader==Paint.RELIEF_SHADER,label+" missing relief shader")
	if not mat is ShaderMaterial:return
	check(mat.get_shader_parameter("roof_pigment")==true,label+" lacks seasonal roof flag")
	check(float(mat.get_shader_parameter("depth_m"))>.001,label+" lacks physical relief depth")
	var texture:Texture2D=mat.get_shader_parameter("albedo_map")
	var height:Texture2D=mat.get_shader_parameter("height_map")
	check(texture!=null and height!=null,label+" missing texture pair")
	if texture==null or height==null:return
	check(texture.resource_path.get_basename()+"_height.png"==height.resource_path,label+" maps out of register")
	check(texture.get_size()==height.get_size(),label+" unequal map dimensions")
	if verified.has(height.resource_path):return
	var img:=height.get_image()
	check(img!=null and not img.is_empty(),label+" missing imported height data")
	if img==null:return
	if img.is_compressed():img.decompress()
	check(img.has_mipmaps(),label+" height mipmaps missing")
	var lo:=1.
	var hi:=0.
	for x in range(0,img.get_width(),13):
		for y in range(0,img.get_height(),17):
			var val:=img.get_pixel(x,y).r
			lo=minf(lo,val)
			hi=maxf(hi,val)
	check(hi-lo>.055,label+" flat height channel")
	verified[height.resource_path]=true

func check_frame(p:Dictionary,room:Dictionary,label:String) -> void:
	shapes+=1
	var f:=Roof.shape(p,room,Geo.point(p.modelOrigin),3.)
	check(f.eave.size()>2 and f.wall.size()>2,label+" missing bearing")
	if f.ring:return
	check(not f.planes.is_empty(),label+" missing roof planes")
	var ground:=Geo.room_polygon(room)
	for v in ground:
		var q:Vector2=(v-Geo.point(p.modelOrigin))/Geo.PX_PER_M
		var distance:=INF
		for e in Geo.edges(f.eave):
			distance=minf(distance,q.distance_to(Geometry2D.get_closest_point_to_segment(q,e.a,e.b)))
		check(distance<.002 or Geometry2D.is_point_in_polygon(q,f.eave),label+" uncovered corner "+str(q))
		var h:=Roof.Roofs.level(f.planes,q)
		check(is_finite(h) and h>=2.999,label+" slope below bearing")
	for plane in f.planes:
		var gradient:=Vector2(plane.x,plane.y).length()
		check(absf(rad_to_deg(atan(gradient))-Roof.Schedule.angle(p))<.01,label+" pitch mismatch")
	if p.roofMat=="earth":
		check(p.wallStyle in Roof.Schedule.EARTH,label+" mud terrace on timber or rubble")
		for c in f.cuts:check(f.fall.dot(Vector2(c.x,c.y))<.01,label+" outlet faces adjacent wall")

func examine(p:Dictionary,k:String,age:int,label:String) -> void:
	var fingerprint:=hash(p)
	var m:=view.create_designed_building(k,age,p,1,1)
	check(m!=null,label+" no in-game model")
	if not m:return
	models+=1
	var decks:=0
	if k=="hall" and age in [1,2]:
		var porticos:=m.find_children("PorticoRoof*","MeshInstance3D",true,false)
		check(porticos.size()==1,label+" expected one full portico roof")
		if porticos.size()==1:
			var size:Vector3=porticos[0].mesh.get_aabb().size*Roof.Schedule.scale_of(p)
			check(size.x>5. and size.z>2. and size.y>.025,label+" roof does not cover the colonnade")
	for part:MeshInstance3D in m.find_children("*","MeshInstance3D",true,false):
		if not str(part.name).begins_with("RoofDeck") and str(part.name) not in ["DormerCovers","PorticoRoof","TerraceShade","OverlappingReedCourses"]:continue
		check(part.get_meta("house_roof",false),label+" roof cannot be hidden")
		var mesh:=part.mesh
		check(mesh!=null and mesh.get_surface_count()>0,label+" empty deck")
		for i in mesh.get_surface_count():
			surfaces+=1
			heights(part.get_active_material(i),label+" "+str(part.name))
			var arrays:=mesh.surface_get_arrays(i)
			var uv:PackedVector2Array=arrays[Mesh.ARRAY_TEX_UV]
			var points:PackedVector3Array=arrays[Mesh.ARRAY_VERTEX]
			check(uv.size()==points.size() and uv.size()>=3,label+" invalid deck UVs")
			if str(part.name).begins_with("RoofDeck"):
				decks+=1
				for v in uv:check(v.is_finite(),label+" invalid UV")
			for v in points:check(v.is_finite(),label+" invalid vertex")
	check(decks>=p.rooms.size(),label+" missing roof range "+str(decks))
	check(hash(p)==fingerprint,label+" model changed saved plan")
	m.free()
	var mesh:=Map.site_mesh(p,k,age)
	check(mesh!=null and mesh.get_aabb().size.y>1.5,label+" campaign mesh")

func survey(p:Dictionary,k:String,age:int,label:String) -> void:
	check(Roof.Schedule.enabled(p),label+" not using roof schedule")
	for room in p.rooms:check_frame(p,room,label)
	var before:=hash(p)
	for zone:String in ["cold","wet","monsoon","temperate","dry"]:
		var copy:=p.duplicate(true)
		Climate.fit_cover(copy,age,zone)
		check(not Climate.needs_pitch(copy,age,zone),label+" recurring climate repair")
		check(copy.rooms==p.rooms and copy.openings==p.openings,label+" changed walls")
		if copy.get("upper") is Dictionary:
			check(copy.upper.roofMat==copy.roofMat and copy.upper.roofForm==copy.roofForm,label+" stale upper cover")
		for room in copy.rooms:check_frame(copy,room,label+" "+zone)
		if zone in ["cold","wet","monsoon"]:check(copy.roofForm!="earthenShed",label+" inappropriate rain profile")
		if p.get("build")=="open":
			var offer:=Region.quote(k,age,p,{"wood":1},{"wood":10},zone)
			check(offer.design.roofMat==copy.roofMat and offer.cost=={"wood":1},label+" open site climate or bill")
	check(hash(p)==before,label+" regional quote modified original")

func _initialize() -> void:
	# The shells of the later periods and of --classic-houses; the houses up to
	# the Middle Ages have their own test, heritage_houses.gd.
	preload("res://scripts/heritage_types.gd").active=false
	run.call_deferred()

func run() -> void:
	for cover in Roof.Schedule.COVERINGS:
		heights(Roof.Covers.surface(cover,1),cover)
	for age in 7:
		var count:=0
		for k:String in Brief.Table.data.types:
			if age<int(Brief.Rules.data.age[k]) or not Brief.Table.data.types[k].has("percent"):continue
			var p:=Brief.fresh(k,age)
			if not age in [1,2,3]:
				var before:=hash(p)
				check(not Roof.Schedule.enabled(p) and not Roof.Schedule.choose(p,"wet") and hash(p)==before,k+" unrelated era")
				continue
			var label:=str(age)+" "+k
			survey(p,k,age,label)
			examine(p,k,age,label)
			count+=1
		if age in [1,2,3]:
			check(count==[0,31,43,60][age],"incomplete schedule "+str(age))
			for variant in [-2,-1,1,2]:
				var house:=Brief.fresh("house",age,variant)
				survey(house,"house",age,"home "+str([age,variant]))
			for good:String in ["wood","stone","plank","clay"]:
				var p:=Region.adapt("house",age,Brief.fresh("house",age),"dry",good)
				if good!="clay":check(p.roofForm!="earthenShed",good+" cannot support this roof")
				p.partyFrontage=true
				Climate.fit_cover(p,age,"monsoon")
				check(p.roofForm=="gable","party wall needs gable")
				for room in p.rooms:
					var f:=Roof.shape(p,room,Geo.point(p.modelOrigin),3.)
					for plane in f.planes:check(is_zero_approx(plane.x),"water directed into party wall")
			Model.clear_cache()
			print("HISTORICAL_ROOFS age=",age," models=",count," failures=",failed)
	var manual:=Brief.fresh("house",2)
	manual.roofHeight=120.
	manual.roofForm="hip"
	var before:=hash(manual)
	examine(manual,"house",2,"editor")
	check(hash(manual)==before and Roof.Schedule.angle(manual)>23.,"lost manual slope")
	check(verified.size()>=9,"missing roof or shade material family")
	print("HISTORICAL_ROOFS ",checks," checks, ",models," models, ",shapes," ranges, ",surfaces," surfaces, ",verified.size()," maps, ",failed," failures")
	Model.clear_cache()
	view.free()
	quit(1 if failed>0 else 0)
