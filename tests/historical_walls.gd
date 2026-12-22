extends SceneTree
## godot --headless -s res://tests/historical_walls.gd
const Brief=preload("res://scripts/building_proportions.gd")
const View=preload("res://scripts/detail_view.gd")
const Model=preload("res://scripts/house_plan_model.gd")
const Craft=preload("res://scripts/historical_walls.gd")
const Batch=Craft.Batch
const Gable=preload("res://scripts/wall_craft_gable.gd")
const Parcels=preload("res://scripts/urban_building_parcels.gd")
const Collision=preload("res://scripts/house_plan_collision.gd")
const Region=preload("res://scripts/regional_architecture.gd")
const Period=preload("res://scripts/house_period_styles.gd")
var errors:=0
var checks:=0
var view:=View.new()
var closed:=0
var open_bays:=0
var near_faces:=0
var distant_faces:=0
var gables:=0

func check(ok:bool,what:String) -> void:
	checks+=1
	if ok:return
	if errors<16:push_error(what)
	errors+=1

func relief() -> void:
	var image:=Batch.HEIGHT.get_image()
	check(image!=null,"missing wall map")
	if image==null:return
	check(image.get_size()==Vector2i(4096,4096),"expected a native 4K relief map")
	check(image.has_mipmaps(),"no minification chain")
	var lo:=Vector3.ONE
	var hi:=Vector3.ZERO
	var detail:=Vector3.ZERO
	var levels:=[{},{},{}]
	var count:=0
	for x in range(0,image.get_width()-1,17):
		for y in range(0,image.get_height()-1,17):
			var first:=image.get_pixel(x,y)
			var next:=image.get_pixel(x+1,y+1)
			for k in 3:levels[k][roundi(first[k]*255.)]=true
			var h:=Vector3(first.r,first.g,first.b)
			lo=lo.min(h)
			hi=hi.max(h)
			detail+=(h-Vector3(next.r,next.g,next.b)).abs()
			count+=1
	for k in 3:
		check(levels[k].size()>96,"coarse height quantization "+str(k))
		check(hi[k]-lo[k]>.28 and detail[k]/count>.003,"flat or upsampled height field "+str(k))
	print("WALL LEVELS ",levels[0].size()," ",levels[1].size()," ",levels[2].size())
	print("WALL DETAIL pixel change ",detail/count," range ",hi-lo)

func sample(era:int,style:String,variation:int) -> Craft:
	var build:=Craft.new({"id":"house@"+str(era)},era,variation)
	# Front face with a window from x 1 to 2, a clear work bay from 3 to
	# 4, and a door from 5 to 6. No facing may cross any of those gaps.
	for run:Vector4 in [Vector4(0,1,0,2.4),Vector4(1,2,0,.7),Vector4(1,2,1.8,2.4),Vector4(2,3,0,2.4),Vector4(4,5,0,2.4),Vector4(5,6,2.,2.4),Vector4(6,7,0,2.4)]:
		var segment:={"a":Vector2(run.x,0),"b":Vector2(run.y,0),"craft_edge":[Vector2.ZERO,Vector2(7,0)],"craft_normal":Vector3.BACK,"finish":style,"top":2.4}
		if run.x==1. or run.x==5.:segment.opening={}
		build.draw(segment,Vector3(run.x,0,0),Vector3(run.y,0,0),.19,run.z,run.w)
	return build

func finishes() -> void:
	var batch:=Batch.new()
	batch.select_finish("marble")
	var marble:=batch.dry[Batch.STONE]
	batch.select_finish("cutstone")
	var ashlar:=batch.dry[Batch.STONE]
	batch.select_finish("stone")
	check(marble<ashlar and ashlar<batch.dry[Batch.STONE],"lost dressed stone roughness")
	check(batch.dry[Batch.MORTAR]>batch.dry[Batch.STONE],"mortar is polished")
	check(batch.dry[Batch.IRON]<batch.dry[Batch.WOOD],"metal fastener is duller than wood")
	for style in ["stone","medievalLime","wood","plank","norsePaint"]:
		var panel:=sample(3,style,2).batch
		var families:={}
		var valid:=true
		for i in panel.family.size():
			var code:=roundi(panel.family[i].x)
			families[code]=true
			var kind:=code%Batch.INTERIOR
			if kind>=panel.dry.size() or not is_equal_approx(panel.pigment[i].a,panel.dry[kind]):valid=false
		check(valid,style+" invalid packed roughness")
		check(not panel.interior,style+" left wall reversed")
		var inner:=Batch.WOOD if style in Craft.Timber.BOARDS else Batch.LIME
		check(families.has(inner+Batch.INTERIOR),style+" missing dry lining")
		check(families.has(Batch.STONE if style=="stone" else inner),style+" missing exterior")
		if style=="plank":check(families.has(Batch.IRON),"plank nails lost their finish")
		if style=="stone":check(families.has(Batch.MORTAR),"stone lacks dry joint tag")

func styles() -> void:
	var finishes:={}
	for age in [1,2,3]:
		for style:String in Period.wall_choices(age):
			finishes[style]=true
			var build:=sample(age,style,1)
			var data:=build.batch
			var tag:=str(age)+" "+style
			check(data.count>0 and data.max_lift>.015,tag+" lacks physical relief")
			check(data.points.size()==data.normals.size() and data.points.size()==data.uv.size(),tag+" array lengths")
			var clear:=true
			for v in data.points:
				if not v.is_finite():clear=false
				if v.x>3.001 and v.x<3.999:clear=false
				if v.x>1.001 and v.x<1.999 and v.y>.701 and v.y<1.799:clear=false
				if v.x>5.001 and v.x<5.999 and v.y<1.999:clear=false
			check(clear,tag+" facing crosses opening")
			var hit:=false
			for indices:PackedInt32Array in data.indices:
				for i in range(0,indices.size(),3):
					var a:=data.points[indices[i]]
					var b:=data.points[indices[i+1]]
					var c:=data.points[indices[i+2]]
					if a.y>1.3 and b.y>1.3 and c.y>1.3:continue
					for mid in [1.5,3.5,5.5]:
						if maxf(a.x,maxf(b.x,c.x))<mid or minf(a.x,minf(b.x,c.x))>mid:continue
						if Geometry3D.segment_intersects_triangle(Vector3(mid,1.1,.7),Vector3(mid,1.1,-.7),a,b,c)!=null:
							hit=true
			check(not hit,tag+" cap blocks door or window")
	for style in ["medievalLime","medievalMasonry","norseTimber"]:
		var first:=sample(3,style,1)
		var repeat:=sample(3,style,1)
		var other:=sample(3,style,2)
		check(first.batch.points==repeat.batch.points and first.batch.uv==repeat.batch.uv,"unstable joint "+style)
		check(first.batch.uv!=other.batch.uv,"duplicate seed "+style)
	print("WALL STYLES ",finishes.size()," distinct")

func cut_gables() -> void:
	for style in ["reticulatum","romanBrick","norseTimber","wood","medievalMasonry","medievalLime","aegeanPlaster"]:
		var p:=Brief.fresh("house",3)
		p.wallStyle=style
		for rise in [-1.,1.]:
			var end:=Gable.new(p,0)
			end.fill(Vector2.ZERO,Vector2(3,0),Vector2.DOWN,2.,3.-rise,3.+rise,.83)
			var inside:=not end.points.is_empty()
			for i in end.points.size():
				var v:=end.points[i]
				var roof:=lerpf(3.-rise,3.+rise,v.x/3.)-.83*v.z
				if v.y>roof+.0002 or v.y<1.999 or not v.is_finite() or not end.uv[i].is_finite():inside=false
			check(inside,"end wall passes through slope "+style)
			if style in Craft.Stones.BONDS or style in Craft.Timber.BOARDS:
				check(end.max_lift>.015,"flat gable "+style)

func building(kind:String,age:int) -> void:
	var p:=Brief.fresh(kind,age)
	var before:=hash(p)
	var passages:=Collision.walls(p)
	var m:=view.create_designed_building(kind,age,p,1,1)
	var tag:=str(age)+" "+kind
	check(m!=null,tag+" missing model")
	if not m:return
	var batches:=0
	var upstairs:=0
	for part:MeshInstance3D in m.find_children("*","MeshInstance3D",true,false):
		if part.has_meta("wall_gable"):
			check(part.get_meta("house_roof",false),tag+" gable still visible with roof hidden")
			check(part.get_active_material(0)==Batch.material(),tag+" gable has old pattern")
			gables+=1
		if not part.has_meta("wall_sculpt"):continue
		batches+=1
		if part.get_parent().has_meta("house_upper"):upstairs+=1
		check(part.mesh is ArrayMesh and part.mesh.get_surface_count()==1,tag+" not batched")
		check(part.get_active_material(0)==Batch.material(),tag+" separate material")
		check(part.get_meta("wall_sculpt")>0 and part.get_meta("wall_depth")>.02,tag+" no volume")
		var n:int=part.mesh.surface_get_array_index_len(0)
		var base:=int(part.get_meta("wall_lod_faces"))
		check(base>0 and 3*base<n,tag+" missing simpler geometry")
		near_faces+=floori(n/3.)
		distant_faces+=base
		check(part.mesh.get_aabb().is_finite(),tag+" invalid bounds")
	if p.get("build","wall")=="open":
		# The medieval hall has a roofed assembly room above its open
		# ground arcade. Never close the colonnade below it.
		check(batches==upstairs,tag+" closed an arcade")
		if p.get("upper") is Dictionary:check(upstairs==1,tag+" missing upper chamber")
		open_bays+=1
	else:
		var limit:=2 if p.get("upper") is Dictionary else 1
		check(batches>=1 and batches<=limit,tag+" unexpected wall batch count")
		closed+=1
	check(before==hash(p) and passages==Collision.walls(p),tag+" changed plan or movement")
	m.free()

func boundaries() -> void:
	var m:=Model.new()
	for age in 7:
		var p:=Brief.fresh("house",age)
		m.rebuild(p,0,age in [1,2,3])
		check(m.find_children("WallCraft*","MeshInstance3D",true,false).is_empty(),"decoration in fit pass or unrelated era "+str(age))
	var row:=Brief.fresh("house",3)
	row.partyFrontage=true
	m.rebuild(row,1)
	var front:=m.get_node_or_null("WallCraft") as MeshInstance3D
	check(front!=null,"party row lost front")
	if front:
		root.add_child(m)
		var ray:=front.global_transform*front.mesh.get_aabb().get_center()+Vector3.UP*8.
		check(is_inf(view.mesh_hit_distance(front,ray,Vector3.DOWN)),"facing obscures courtyard picking")
		check(not Parcels.mesh_bounds(front).has_volume(),"finish extends the parcel")
		check(not is_inf(view.mesh_hit_distance(m,ray,Vector3.DOWN)),"unpickable building")
		var arrays:=front.mesh.surface_get_arrays(0)
		var normals:PackedVector3Array=arrays[Mesh.ARRAY_NORMAL]
		var indices:PackedInt32Array=arrays[Mesh.ARRAY_INDEX]
		var side_wall:=false
		for i in range(0,3*int(front.get_meta("wall_lod_faces")),3):
			if absf(normals[indices[i]].x)>.9:side_wall=true
		check(not side_wall,"dressed shared gable")
	m.free()

# Optional slower pass. Render the regional adaptations and editor
# overrides through the same fitted cache used on the detail map.
func variant(p:Dictionary,age:int,id:int) -> void:
	var fingerprint:=hash(p)
	var routes:=Collision.walls(p)
	var m:=view.create_designed_building("house",age,p,1,id%3)
	var key:=str([age,p.wallStyle,p.get("regionalArchitectureV1",{}),id])
	check(m!=null,key+" missing regional model")
	if not m:return
	var skins:=0
	for part:MeshInstance3D in m.find_children("*","MeshInstance3D",true,false):
		if not part.has_meta("wall_sculpt") and not part.has_meta("wall_gable"):continue
		if part.has_meta("wall_sculpt"):skins+=1
		check(part.get_active_material(0)==Batch.material(),key+" uncached material")
		check(part.mesh.get_surface_count()==1 and part.mesh.get_aabb().is_finite(),key+" malformed bounds")
		var arrays:=part.mesh.surface_get_arrays(0)
		var normals:PackedVector3Array=arrays[Mesh.ARRAY_NORMAL]
		var vertices:PackedVector3Array=arrays[Mesh.ARRAY_VERTEX]
		var uv:PackedVector2Array=arrays[Mesh.ARRAY_TEX_UV]
		var valid:=true
		for i in range(0,normals.size(),13):
			if absf(1.-normals[i].length())>.002 or not normals[i].is_finite():valid=false
			if not vertices[i].is_finite() or not uv[i].is_finite():valid=false
		check(valid,key+" invalid UVs, vertices or normals")
	check(fingerprint==hash(p) and routes==Collision.walls(p),key+" altered drawing or paths")
	check(skins==(2 if p.get("upper") is Dictionary else 1),key+" incomplete skin")
	m.free()

func variations() -> void:
	var number:=0
	for age in [1,2,3]:
		for shape in [0,-1,1]:
			var p:=Brief.fresh("house",age,shape)
			for climate in ["cold","wet","dry","temperate","monsoon"]:
				for good:String in Region.GOODS:
					var regional:=Region.adapt("house",age,p,climate,good)
					variant(regional,age,number)
					number+=1
			Model.clear_cache()
		for finish:String in Period.wall_choices(age):
			var plan:=Brief.fresh("house",age)
			plan.wallStyle=finish
			plan.wallFinishes=[]
			if plan.get("upper") is Dictionary:
				plan.upper.wallStyle=finish
				plan.upper.wallFinishes=[]
			variant(plan,age,number)
			number+=1
		Model.clear_cache()
		print("WALL VARIANTS through age ",age," ",number)
	check(number==244,"incomplete regional or editor coverage")

func _initialize() -> void:
	# The shells of the later periods and of --classic-houses; the houses up to
	# the Middle Ages have their own test, heritage_houses.gd.
	preload("res://scripts/heritage_types.gd").active=false
	run.call_deferred()

func run() -> void:
	relief()
	finishes()
	styles()
	cut_gables()
	boundaries()
	for age in [1,2,3]:
		for kind:String in Brief.Table.data.types:
			if age<int(Brief.Rules.data.age[kind]) or not Brief.Table.data.types[kind].has("percent"):continue
			building(kind,age)
		Model.clear_cache()
		print("WALL PLANS through age ",age," ",closed," walled ",open_bays," open")
	if "full" in OS.get_cmdline_user_args():variations()
	view.free()
	check(gables>0,"no end walls")
	print("WALL GABLES ",gables)
	check(closed==117 and open_bays==17,"incomplete survey")
	check(distant_faces*2<near_faces,"insufficient LOD reduction")
	print("HISTORICAL_WALLS ",checks," checks, ",errors," errors, ",near_faces," close faces, ",distant_faces," at distance")
	quit(1 if errors else 0)
