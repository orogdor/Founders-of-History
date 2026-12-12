extends SceneTree
## Exercise the same plan renderer as the editor and detail map. No
## graphics device needed. See docs/house-envelopes.md for visual checks.
const Model=preload("res://scripts/house_plan_model.gd")
const Sections=preload("res://scripts/envelope_profiles.gd")
const Cards=preload("res://scripts/envelope_cards.gd")
const Kit=preload("res://scripts/envelope_kit.gd")
const Roofs=preload("res://scripts/envelope_roofs.gd")
const Regional=preload("res://scripts/regional_architecture.gd")
const Lights=preload("res://scripts/detail_lights.gd")
const Sites=preload("res://scripts/house_site_plans.gd")
const Period=preload("res://scripts/house_period_styles.gd")
const Samples=preload("res://tools/envelope/render_cards.gd")
const Plan=preload("res://scripts/house_plan_geometry.gd")
const Collision=preload("res://scripts/house_plan_collision.gd")
const Finish=Sections.Finishes
const ZONES:=["cold","dry","wet","monsoon","temperate"]
var model:=Model.new()
var checks:=0
var issues:=0

func check(ok:bool,reason:String) -> void:
	checks+=1
	if not ok:
		issues+=1
		if issues<=30:push_error(reason)

func files() -> void:
	Kit.load_parts()
	check(Kit.sources.size()>=66,"Blender library is incomplete")
	for label:String in Kit.sources:
		var mesh:Mesh=Kit.sources[label]
		var bounds:=mesh.get_aabb()
		var arr:=mesh.surface_get_arrays(0)
		check(bounds.size.is_equal_approx(Vector3.ONE) and bounds.get_center().is_zero_approx(),label+" must fit its socket")
		check(arr[Mesh.ARRAY_INDEX]!=null and arr[Mesh.ARRAY_TEX_UV]!=null,label+" must be indexed and unwrapped")
	for key:String in Finish.DEPTH:
		var m:=Finish.pigment(key,0)
		check(m.albedo_texture.get_size()==m.heightmap_texture.get_size() and m.heightmap_enabled,key+" lacks matching depth")
		check(Finish.pigment(key,8)==m,"Unbounded material variation "+key)
		var depth:=m.heightmap_texture.get_image()
		if depth.is_compressed():depth.decompress()
		var lo:=1.
		var hi:=0.
		for i in 50:
			var r:=depth.get_pixel((i*37)%depth.get_width(),(i*53)%depth.get_height()).r
			lo=minf(lo,r)
			hi=maxf(hi,r)
		check(hi-lo>.035,"Height map is flat on "+key)
	var count:=0
	for key:String in Cards.keys():
		var pair:=key.split("-")
		var pic:=Cards.picture(pair[0],pair[1]) as AtlasTexture
		check(pic!=null and pic.atlas!=null and pic.region.end.x<=pic.atlas.get_width() and pic.region.end.y<=pic.atlas.get_height(),key+" is missing a menu tile")
		count+=1
	check(count==83,"Regenerate the menu sheet and confirm its coverage")

func wall_types() -> void:
	var shapes:={}
	var returns:={}
	var catalogue:={}
	for age in 7:
		for style:String in Period.wall_choices(age):catalogue[style]=true
	check(catalogue.size()==Sections.sections.size(),"Wall list differs from section catalogue")
	for style:String in catalogue:
		check(Sections.sections.has(style),"No section "+style)
		var plan:=Samples.sample("wallStyle",style)
		var original:=JSON.stringify(plan)
		# Equal centre lines and height, so variation cannot come from an
		# arbitrarily larger example house or from the picture on its face.
		plan.wallScale=140.
		model.rebuild(plan,0)
		var wall:=model.get_node_or_null("HouseWall") as MeshInstance3D
		check(wall!=null,style+" wall absent")
		if not wall:continue
		var art:=wall.get_active_material(0) as BaseMaterial3D
		check(art!=null and art.albedo_texture!=null and art.heightmap_texture!=null and art.has_meta("painted_depth"),style+" missing colour or height")
		var front:=model.get_node_or_null("DomesticFront_Joinery") as MeshInstance3D
		check(front!=null and front.mesh.get_surface_count()==1,style+" has no batched joinery")
		if not front:continue
		var key:=hash([wall.mesh.surface_get_arrays(0)[0],front.mesh.surface_get_arrays(0)[0]])
		check(not shapes.has(key),style+" duplicates geometry of "+str(shapes.get(key,"")))
		shapes[key]=style
		var wing:=Sections.get_section(style).wing()
		check(not returns.has(wing),style+" has the same bearing dimensions as "+str(returns.get(wing,"")))
		returns[wing]=style
		var fresh:=Samples.sample("wallStyle",style)
		var before:=Collision.walls(fresh)
		model.rebuild(fresh,2)
		check(original==JSON.stringify(fresh) and before==Collision.walls(fresh),style+" changed a drawing or its route")
		Model.PaintedMaterials.apply_relief(model)
		var active:=model.get_node("HouseWall").get_active_material(0) as ShaderMaterial
		check(active!=null and active.shader==Model.PaintedMaterials.RELIEF_SHADER,style+" relief is being overridden")
	print("SECTIONS ",shapes.size()," distinct mesh signatures and ",returns.size()," rear-wing profiles")

func apertures() -> void:
	var hut:=Sites.design("house",0,0)
	hut.wallStyle="bamboo"
	model.rebuild(hut,0)
	var stave:=model.get_node_or_null("HouseWallStave") as MeshInstance3D
	check(stave!=null and stave.mesh.top_radius>Sections.get_section("bamboo").foot*.5,"Bamboo rods hidden by core")
	var band:=Model.window_band(0,"hole",.86,true)
	check(.86-band.x>=.31 and band.y==Plan.window_span(0,"hole").y,"Reed skirt lost its clear opening")

	for key:String in Cards.keys():
		var pair:=key.split("-")
		if pair[0] not in ["window","door"]:continue
		var plan:=Samples.sample(pair[0],pair[1])
		var before:=JSON.stringify(plan)
		model.rebuild(plan,1)
		check(before==JSON.stringify(plan),key+" modified its span")
		var front:=model.get_node_or_null("DomesticFront_Joinery") as MeshInstance3D
		check(front!=null,key+" missing its trim")
		if pair[0]=="door" and front:
			var center:=model.local(Plan.point(plan.openings[0].point))
			var hit:=false
			var triangles:=front.mesh.get_faces()
			for i in range(0,triangles.size(),3):
				var eye:=center+Vector3.UP*1.07
				if Geometry3D.segment_intersects_triangle(eye+Vector3.FORWARD*.37,eye+Vector3.BACK*.9,triangles[i],triangles[i+1],triangles[i+2])!=null:
					hit=true
					break
			check(not hit,key+" blocks its doorway")
		if pair[1] in Model.Openings.GLASS:
			var pane:=model.get_node_or_null("Glazing") as MeshInstance3D
			check(pane!=null and pane.get_active_material(0).get_shader_parameter("pane")!=null,key+" lost its glass")
	var home:=Samples.sample("door","plank")
	home.openings.append({"group":"outer","type":"window","point":{"x":411,"y":400},"style":"shutter"})
	var entry:=Lights.period_entry({"type":"house","houseDesignV354":home},1)
	check(entry.has("lamp") and entry.lamp<0,"Lamp must switch sides when a shutter blocks the preferred pier")

func roofs() -> void:
	for cover:String in Cards.ROOFS:
		var plan:=Samples.sample("roofMat",cover)
		model.rebuild(plan,2)
		var deck:=model.get_node_or_null("RoofDeck") as MeshInstance3D
		check(deck!=null and deck.has_meta("house_roof"),cover+" lacks a hideable roof")
		if deck==null:continue
		Model.PaintedMaterials.apply_relief(model)
		var art:=deck.get_active_material(0) as ShaderMaterial
		if cover=="reed":
			check(art!=null and art.shader==Model.ReedShader and art.get_shader_parameter("painted_reed")==Model.PaintedMaterials.texture("reed",2),"Reed relief is missing")
		else:
			check(art!=null and art.shader==Model.PaintedMaterials.RELIEF_SHADER and art.get_shader_parameter("height_map")!=null,cover+" has no relief in the game")
	var plan:=Samples.sample("wallStyle","medievalLime")
	plan.denseRow=true
	plan.roofForm="gable"
	plan.roofMat="shingle"
	var points:=[Vector2(280,160),Vector2(639,160),Vector2(677,348),Vector2(515,348),Vector2(515,267),Vector2(280,267)]
	plan.rooms=[{"type":"free","points":points.map(Plan.dict_point)}]
	plan.plotRoof=true
	var open_space:=model_origin(plan,Vector2(416,309))
	for form:String in ["gable","hip"]:
		plan.roofForm=form
		model.rebuild(plan,2)
		var deck:=model.get_node_or_null("PlotRoof") as MeshInstance3D
		check(deck!=null and deck.has_meta("house_roof"),"No polygon roof "+form)
		if deck==null:continue
		var faces:=deck.mesh.get_faces()
		var total:=0.
		for i in range(0,faces.size(),3):
			var a:=faces[i]
			var b:=faces[i+1]
			var c:=faces[i+2]
			total+=absf((b-a).cross(c-a).y)*.5
			check(Geometry3D.segment_intersects_triangle(open_space,open_space+Vector3.UP*12.,a,b,c)==null,form+" spans an open court")
		check(absf(total-Sites.area(points)/pow(Plan.PX_PER_M,2))<.003,form+" missing or overlapping facets")
	plan.roofForm="none"
	model.rebuild(plan,0)
	check(not model.get_children().any(func(n):return n.has_meta("house_roof")),"Removed roof still visible")
	plan.erase("plotRoof")
	plan.rooms=[{"type":"rect","a":{"x":280,"y":160},"b":{"x":663,"y":415}}]
	var lo:=model_origin(plan,Vector2(280,160)).x
	var hi:=model_origin(plan,Vector2(663,415)).x
	for form:String in ["gable","hip","roofTerrace","earthenShed","norse"]:
		plan.roofForm=form
		model.rebuild(plan,0)
		var deck:=model.get_node_or_null("RoofDeck") as MeshInstance3D
		check(deck!=null,form+" missing in attached house")
		if deck:
			var box:=deck.transform*deck.mesh.get_aabb()
			check(box.position.x>lo-.039 and box.end.x<hi+.039,form+" extends past party wall")

static func model_origin(plan:Dictionary,point:Vector2) -> Vector3:
	var d:=(point-Collision.origin(plan))/Plan.PX_PER_M
	return Vector3(d.x,0,d.y)

func regions() -> void:
	var covers:=[[],["roofplank","earth","reed"],["roofplank","romanTile","earth"],["norseShingle","slate","tile","earth"],["shingle","tile","slate"],["corrugation","slate","tile"],["metalTrim","membrane"]]
	for age in 7:
		var plan:=Sites.design("house" if age==0 else "house@"+str(age),0,0)
		var initial:=JSON.stringify(plan)
		for zone:String in ZONES:
			for good:String in Regional.GOODS:
				var chosen:=Regional.adapt("house",age,plan,zone,good)
				var label:=str(age)+" "+zone+" "+good
				check(initial==JSON.stringify(plan),label+" mutated the source plan")
				check(chosen.rooms==plan.rooms and chosen.openings==plan.openings,label+" changed the foundation or door")
				if age==0:
					check(JSON.stringify(chosen)==initial,"Stone Age changed")
					continue
				check(chosen.roofMat in covers[age],label+" unexpected cover "+str(chosen.roofMat))
				if zone=="monsoon":check(chosen.roofForm=="hip",label+" missing hip")
				if zone=="cold":check(chosen.roofHeight>100,label+" lacks drainage pitch")
				if zone=="dry" and age<=3 and good=="clay":check(chosen.roofMat=="earth",label+" lost its earthen deck")

func plan_area(plan:Dictionary) -> float:
	var area:=0.
	for room:Dictionary in plan.rooms:area+=Sites.area(Array(Plan.room_polygon(room)))
	return area/pow(Plan.PX_PER_M,2)

func frontages() -> void:
	var position:=Vector2(3,4)
	while posmod(hash(Vector2i(position)),5)==0:position.x+=1.
	var starter:=Sites.design("house@1",0,0)
	var area:=plan_area(starter)
	var footprint:={}
	for finish:String in Sections.sections:
		# Use identical rooms, a single street address and the same floor
		# area. A paid wall estimate is allowed to change proportions only.
		var wing:=Sites.street_house(starter.duplicate(true),position,finish)
		var rear:=Plan.room_polygon(wing.rooms[1])
		check(not footprint.has(hash(rear)),finish+" repeats a fitted rear wing")
		footprint[hash(rear)]=true
		check(wing.openings[0]==starter.openings[0],finish+" shifted the street door")
		check(absf(plan_area(wing)-area)<.001,finish+" changed the wing's floor area")
		for house:Dictionary in Sites.street_variants(starter,position,7.,1,finish):
			check(absf(plan_area(house)-area)<.001,finish+" changed the ground floor area")
			check(Sites.rooms_box(house).size.x<Sites.rooms_box(starter).size.x,finish+" wide option on narrow lot")
	var timber:=Sites.street_variants(starter,position,7.,1,"norseTimber")[0]
	var stone:=Sites.street_variants(starter,position,7.,1,"medievalMasonry")[0]
	check(Sites.rooms_box(stone).size.x>Sites.rooms_box(timber).size.x,"Timber and masonry have the same frontage")
	check(starter==Sites.design("house@1",0,0),"Fitting changed the stock plan")
	# A return wall facing its own court may keep its opening. Only
	# windows on the blocked boundary move. The street door stays put.
	for a in range(1,7):
		var base:=Sites.design("house@"+str(a),1,0)
		var home:=base.duplicate(true)
		home.denseRow=true
		var box:=Sites.rooms_box(home)
		var before:Array=home.openings.filter(func(o):return o.type=="door")
		Sites.face_openings(home,home)
		var after:Array=home.openings.filter(func(o):return o.type=="door")
		check(before.size()==after.size() and after[0]==before[0],"Main door moved in age "+str(a))
		if a==3:check(is_equal_approx(Plan.point(after[1].point).y,box.position.y),"Longhouse side exit must lead into the yard")
		var lit:=false
		for aperture:Dictionary in home.openings:
			if aperture.type!="window":continue
			var x:=Plan.point(aperture.point).x
			check(absf(x-box.position.x)>.1 and absf(x-box.end.x)>.1,"Window opens into shared wall "+str(a))
			lit=true
		if base.openings.any(func(o):return o.type=="window"):
			check(lit,"Street house lost all its windows "+str(a))
		if a in [1,2]:check(home.openings.size()==base.openings.size(),"Court has space for the displaced window")
		var result:=home.duplicate(true)
		Sites.face_openings(home,home)
		check(home==result,"Repeated application moved a bay")
	print("FITTED ",footprint.size()," different footprints at equal area")

# JSON represents all numbers as floats on read. Compare the geometry,
# not the spelling of a number in the save file (140 and 140.0).
func geometry_of(plan:Dictionary) -> Array:
	model.rebuild(plan,1)
	var faces:=[]
	for node:MeshInstance3D in model.find_children("*","MeshInstance3D",true,false):
		if not node.mesh:continue
		faces.append([node.transform,hash(node.mesh.get_faces())])
	return faces

func round_trips() -> void:
	for key:String in Cards.keys():
		var pair:=key.split("-")
		var plan:=Samples.sample(pair[0],pair[1])
		var before:=geometry_of(plan)
		var loaded:Dictionary=JSON.parse_string(JSON.stringify(plan))
		check(not before.is_empty() and before==geometry_of(loaded),key+" changed geometry after a save round trip")

func _initialize() -> void:
	files()
	wall_types()
	frontages()
	apertures()
	roofs()
	regions()
	round_trips()
	model.free()
	Model.clear_cache()
	print("HOUSE_ENVELOPES checks=",checks," issues=",issues)
	quit(1 if issues else 0)
