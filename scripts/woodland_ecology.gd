extends RefCounted
## Decorative ecology only. These marks must never create harvestable resources or
## alter the navigation grid; stored tree identities survive a visual update.
const Terrain = preload("res://scripts/detail_terrain.gd")
const Flora = preload("res://scripts/coastal_flora.gd")
const Scatter = preload("res://scripts/forest_scatter.gd")
const TILE_SIZE := Vector2(225.0,195.0)
const SECTOR_SIZE := Vector2(75.0,65.0)
const TREE_BIN := 12.0
var trees: Dictionary = {}
var bank_sites: Array[Vector2] = []
var scree_sites: Array[Vector2] = []
var wood_sites: Array[Vector2] = []
var stone_bins: Dictionary = {}
var ford_lanes: Array[Vector4] = []
var ford_lengths := PackedFloat32Array()
static var meshes: Dictionary = {}

func grow(heights: Array, visual: PackedVector4Array, rivers: Array, standing: Array[Vector2], seed: int) -> void:
	for tree in standing:
		var key := Vector2i((tree / TREE_BIN).floor())
		if not trees.has(key): trees[key] = []
		trees[key].append(tree)
	# Keep a handful of old-wood nuclei, not one random log in every meadow.
	# Use a spatially separated, repeatable subset of real resource trees.
	for i in standing.size():
		var tree := standing[i]
		if Scatter.random_value(tree.x,tree.y,seed,844) > .27: continue
		if separated(wood_sites,tree,15.0): wood_sites.append(tree)
	# Break the shoreline into distinct beds. Seed and position, not array
	# order, choose the wet bank. Avoid the open approach on both sides of a ford.
	for segment: Array in rivers:
		var a:Vector2 = segment[0]; var b:Vector2 = segment[1]
		if segment.size()>4 and segment[4] is Dictionary and not segment[4].is_empty():
			var ford:Dictionary = segment[4]
			var lane:=Vector4(ford.center.x,ford.center.y,ford.tangent.x,ford.tangent.y)
			var lane_index:=ford_lanes.find(lane)
			var reach:=maxf(float(segment[2]),float(segment[3]))*1.6/3.9+3.0
			if lane_index<0:ford_lanes.append(lane);ford_lengths.append(reach)
			else:ford_lengths[lane_index]=maxf(ford_lengths[lane_index],reach)
		var delta := b-a; var length := delta.length()
		if length < .1: continue
		var normal := (delta / length).orthogonal()
		var sample_count := maxi(1,ceili(length/8.0))
		for k in sample_count:
			var t := (k+.5)/sample_count; var line := a.lerp(b,t)
			var width := lerpf(float(segment[2]),float(segment[3]),t)
			if segment.size()>6 and lerpf(float(segment[5]),float(segment[6]),t)<.66: continue
			for side: int in [-1,1]:
				var p := line + normal*side*(1.4*width+2.6)
				if not Terrain.contains_local(p): continue
				if segment.size()>4 and segment[4] is Dictionary and not segment[4].is_empty():
					var ford:Dictionary = segment[4]
					if absf((p/Vector2(4.5,3.9)-Vector2(ford.center)).dot(Vector2(ford.tangent)))<2.8: continue
				var up := p + normal*side*5.0
				var bank_height := Terrain.visual_rendered_height(heights,visual,p.x,p.y)
				if bank_height < .20 or absf(Terrain.visual_rendered_height(heights,visual,up.x,up.y)-bank_height)>1.65: continue
				var field := Scatter.value((p.x+seed%233)/24.0+side*2.7,(p.y-seed%167)/24.0)
				if field>.43 and separated(bank_sites,p,4.0): bank_sites.append(p)
	# Look for a face with flatter ground just below it. Reuse a sampled height
	# lattice: do not trace cliffs or allocate procedural meshes per pebble.
	var candidates:Array = []
	for z in range(-84,85,14):
		for x in range(-98,99,14):
			var p := Vector2(x,z)
			var h := sample(heights,visual,p)
			if h<.40: continue
			var gradient := Vector2(sample(heights,visual,p+Vector2(7,0))-sample(heights,visual,p-Vector2(7,0)),sample(heights,visual,p+Vector2(0,7))-sample(heights,visual,p-Vector2(0,7))) / 14.0
			var slope := gradient.length()
			if slope<.24: continue
			var foot := p-gradient/slope*10.0
			if not Terrain.contains_local(foot) or sample(heights,visual,foot)<.36: continue
			var foot_drop := (sample(heights,visual,foot)-sample(heights,visual,foot-gradient/slope*6.0))/6.0
			if foot_drop>.62: continue
			candidates.append([slope-maxf(0.,foot_drop)*.35,foot])
	candidates.sort_custom(func(a:Array,b:Array)->bool: return a[0]>b[0])
	for entry:Array in candidates:
		if separated(scree_sites,entry[1],22.): scree_sites.append(entry[1])
		if scree_sites.size()>=7: break

func ford_approach(p:Vector2,padding:=0.)->bool:
	var atlas:=p/Vector2(4.5,3.9)
	for i in ford_lanes.size():
		var lane:=ford_lanes[i]; var offset:=atlas-Vector2(lane.x,lane.y);var tangent:=Vector2(lane.z,lane.w)
		if absf(offset.dot(tangent))<1.6+padding/3.9 and absf(offset.dot(tangent.orthogonal()))<ford_lengths[i]+padding/3.9:return true
	return false

func add_pool_banks(pools:Array,world_seed:int)->void:
	# Pool meshes follow irregular ellipses; keep a broken fringe just outside
	# the bank envelope and never populate their open centre.
	for pond:Dictionary in pools:
		var radius:Vector2=pond.size
		for k in 18:
			var angle:=k*TAU/18.
			if Scatter.value(cos(angle)*1.3+world_seed%73,sin(angle)*1.3+37.5)<.44:continue
			var local:Vector2=(Vector2.from_angle(angle)*radius*1.07).rotated(-float(pond.yaw))*Vector2(4.5,3.9)
			var p:Vector2=Vector2(pond.position)+local
			if Terrain.contains_local(p) and separated(bank_sites,p,4.):bank_sites.append(p)

static func near_pool(p:Vector2,pools:Array,margin:float)->bool:
	for pond:Dictionary in pools:
		var local:Vector2=((p-Vector2(pond.position))/Vector2(4.5,3.9)).rotated(float(pond.yaw))
		if (local/(Vector2(pond.size)+Vector2.ONE*margin/4.2)).length_squared()<=1.2:return true
	return false

static func sample(heights:Array,visual:PackedVector4Array,p:Vector2)->float:
	return Terrain.visual_sample(visual,p.x,p.y).z if visual.size()==289 else Terrain.detail_height(heights,p.x,p.y)

static func separated(anchors:Array[Vector2],p:Vector2,minimum:float)->bool:
	for other in anchors:
		if p.distance_squared_to(other)<minimum*minimum: return false
	return true

func near_tree(p:Vector2,radius:float)->bool:
	var low := Vector2i(((p-Vector2.ONE*radius)/TREE_BIN).floor()); var high := Vector2i(((p+Vector2.ONE*radius)/TREE_BIN).floor())
	for z in range(low.y,high.y+1):
		for x in range(low.x,high.x+1):
			for tree:Vector2 in trees.get(Vector2i(x,z),[]):
				if p.distance_squared_to(tree)<radius*radius: return true
	return false

# A pile is visually associated, but separate boulders should not be intersecting copies.
func stone_fits(p:Vector2,radius:float,insert:=false)->bool:
	const BIN := 12.0
	var key := Vector2i((p/BIN).floor())
	for z in range(key.y-1,key.y+2):
		for x in range(key.x-1,key.x+2):
			for rock:Vector3 in stone_bins.get(Vector2i(x,z),[]):
				if p.distance_squared_to(Vector2(rock.x,rock.z))<pow(radius+rock.y,2): return false
	if insert:
		if not stone_bins.has(key): stone_bins[key]=[]
		stone_bins[key].append(Vector3(p.x,radius,p.y))
	return true

static func close_range(kind:String)->float:
	if kind in ["grass","mushroom","leaf_litter"] or kind.begins_with("flower_"): return 62.0
	if kind in ["dry_tuft","tall","fern","marram","sea_thrift","alpine_bloom"]: return 86.0
	if kind in ["rush","bank_reed","shingle","stone","stump","log","bank_gravel","driftwood"]: return 120.0
	return 0.0 # Big rocks, canopy and larger shrubs retain the distant silhouette.

static func sector(p:Vector2)->Vector2i:
	return Vector2i(((p+TILE_SIZE*.5)/SECTOR_SIZE).floor()).clamp(Vector2i.ZERO,Vector2i(2,2))

static func meadow_mesh(kind:String)->Mesh:
	if meshes.has(kind): return meshes[kind]
	var reed := kind=="bank_reed"
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var material := ShaderMaterial.new(); material.shader=Flora.PAINT
	material.set_shader_parameter("sway",.14 if reed else .035 if kind=="fern" else 0. if kind=="leaf_litter" else .09)
	st.set_material(material)
	var rng := RandomNumberGenerator.new(); rng.seed=6731 if reed else 9221
	if kind=="fern":
		# Curved fronds visibly spring from one crown. The taper is strongest
		# at the tip, with alternate pairs of leaflets instead of one flat fan.
		for f in 7:
			var ray:=Vector3(cos(f*2.39996),0,sin(f*2.39996));var side:=ray.cross(Vector3.UP)
			var length:=rng.randf_range(.43,.88);var peak:=rng.randf_range(.40,.66)
			var stem:=Color("718342");var previous:=Vector3(0,.035,0)
			var tint:=Color("516538").lerp(Color("91a453"),rng.randf())
			for j in range(1,7):
				var t:=float(j)/6.;var at:=ray*length*pow(t,1.30)+Vector3.UP*(.035+peak*sin(t*2.25))
				Flora.triangle(st,previous-side*.011,at,previous+side*.011,stem)
				var span:=.23*length*(1.-t*.66)*sin(.40+t*2.52)
				for sign_:int in [-1,1]:
					var base:=previous.lerp(at,.25 if sign_<0 else .60)
					var edge:=base+side*span*sign_+ray*.055+Vector3.UP*.034
					var ridge:=base.lerp(edge,.43)+Vector3.UP*.018
					Flora.triangle(st,base-ray*.022,ridge,edge,tint.lightened(.055*t))
					Flora.triangle(st,base+ray*.030,edge,ridge,tint.darkened(.075))
				previous=at
		var fern:=st.commit();meshes[kind]=fern;return fern
	if kind=="leaf_litter":
		# Small nonuniform islands on the floor, not another tiled ground sheet.
		var colors:=[Color("8c724d"),Color("a28e5a"),Color("6c6045"),Color("786c44")]
		for i in 32:
			var d:=Vector3(cos(i*2.4),0,sin(i*2.4));var side:=d.cross(Vector3.UP)
			var at:=d*sqrt(rng.randf())*1.1+Vector3.UP*.035
			var l:=rng.randf_range(.07,.18);var width:=l*rng.randf_range(.18,.37)
			var color:Color=colors[i%4]
			Flora.triangle(st,at-d*l,at+side*width+Vector3.UP*.036,at+d*l,color)
			Flora.triangle(st,at-d*l,at+d*l,at-side*width+Vector3.UP*.016,color.darkened(.11))
		var litter:=st.commit();meshes[kind]=litter;return litter
	for i in (15 if reed else 20):
		var d := Vector3(cos(i*2.4),0,sin(i*2.4)); var side:=d.rotated(Vector3.UP,1.5708)
		var base := d*(sqrt(rng.randf())*(.63 if reed else .41))
		var color := Color("446b3e").lerp(Color("8b9954"),rng.randf()) if reed else Color("7e7544").lerp(Color("c4b878"),rng.randf())
		var top := base+Vector3.UP*rng.randf_range(.85,1.76)+d*.17 if reed else base+Vector3.UP*rng.randf_range(.18,.48)+d*rng.randf_range(.12,.38)
		if reed:Flora.ribbon(st,base,top,.0085,color,0.0,2,false)
		else:Flora.ribbon(st,base,top,.012,color,.04,3)
		if reed:
			for j in 3:
				var from:=base.lerp(top,.28+j*.20)
				var away:=d.rotated(Vector3.UP,j*2.4)
				Flora.ribbon(st,from,from+away*(.40-j*.06)+Vector3.UP*.24,.015,color.lightened(.10),.06)
			if i%3==0: Flora.reed_plume(st,top,d,Color("9b825b"))
	var mesh:=st.commit(); meshes[kind]=mesh
	return mesh
