extends Node3D

const Terrain=preload("res://scripts/detail_terrain.gd")
const Aside=preload("res://scripts/aside.gd")
const Landscape=preload("res://scripts/detail_landscape.gd")
const PaintedTrees=preload("res://scripts/painted_tree_models.gd")
const Islands=preload("res://scripts/meadow_islands.gd")
const Scenic=preload("res://scripts/weathered_scenery.gd")
const Nature=preload("res://scripts/detail_nature_models.gd")
const Estuary=preload("res://scripts/natural_estuary.gd")
const Coast=preload("res://scripts/coastal_habitats.gd")
const Flora=preload("res://scripts/coastal_flora.gd")
const Wild=preload("res://scripts/wild_flora.gd")
const Fallen=preload("res://scripts/fallen_wood.gd")
## The bushes of each landscape: plant, form and number on a tile. All natural size.
const SHRUBS := {
	"forest":[["hazel",0,24],["hazel",1,17],["hawthorn",0,14],["rose",0,17],["juniper",0,9]],
	"warm_forest":[["broom",0,20],["oleander",0,16],["hawthorn",1,14],["juniper",1,16],["rose",2,12]],
	"taiga":[["juniper",0,22],["juniper",1,17],["hazel",2,9],["rose",1,10]],
	"jungle":[["broadleaf",0,38],["broadleaf",1,32],["palmetto",0,30],["palmetto",2,22]],
	"grassland":[["hawthorn",0,16],["hawthorn",2,12],["rose",1,20],["hazel",2,14],["broom",1,12]],
	"warm_grassland":[["broom",0,20],["broom",2,14],["oleander",1,12],["sage",0,24],["rose",1,10]],
	"lush_river":[["hazel",0,20],["hazel",2,16],["rose",0,18],["hawthorn",1,14]],
	"steppe":[["sage",0,26],["sage",1,18],["broom",1,10],["saltbush",0,12]],
	"tundra":[["juniper",2,14],["sage",2,10]],
	"mountain":[["juniper",0,19],["juniper",1,14],["rose",2,9]],
	"snow_mountain":[["juniper",1,9]],"snow":[["juniper",2,6]],
	"desert":[["saltbush",0,30],["saltbush",1,24],["sage",2,20]],
	"mesa":[["sage",0,28],["saltbush",2,24],["juniper",1,9]],
}
## Low plants that cover the ground in patches: plant and number on a tile.
const CARPETS := {
	"forest":[["bilberry",0,70],["nettle",0,34]],"taiga":[["bilberry",0,190],["bilberry",1,120],["heather",0,60]],
	"grassland":[["nettle",1,22],["flower_parsley",0,26]],"lush_river":[["nettle",0,42],["nettle",1,30],["flower_parsley",0,40]],
	"tundra":[["heather",0,170],["bilberry",2,110]],"mountain":[["heather",0,120],["bilberry",0,60]],"hills":[["heather",0,90],["bilberry",0,50]],
	"snow_mountain":[["heather",0,30]],
}
const PLANTS := ["hazel","hawthorn","rose","bilberry","juniper","broom","oleander","sage","saltbush","broadleaf","fern","palmetto","nettle"]
const SPREADS := {"hazel":1.25,"hawthorn":1.1,"rose":1.1,"juniper":.62,"broom":.9,"oleander":1.05,"sage":.6,"saltbush":.8,"broadleaf":.95,"palmetto":1.2}
var warm:=false
var habitat_anchors:Dictionary={}
var coast_tile:=Vector2i.ZERO
var meadow_sites:Array[Vector2]=[]
const Ecology = preload("res://scripts/woodland_ecology.gd")
const Batches = preload("res://scripts/detail_cover_batches.gd")
## The places that changed, as rectangles on the tile.
signal clearance_changed(where: Array)
var land = Ecology.new()
var glades: Array = []
var trail_layout_stamp := -1
const ROCKS := ["stone", "boulder", "ledge"]
const SHORE_STONES := {"shingle": "stone", "shore_boulder": "boulder", "shore_shelf": "ledge"}
const SHORE_TIMBER_HABITATS := [0, 1, 2, 5, 6, 7, 8]
const STONE_HABITATS := {"shingle":[1,6,8], "shore_boulder":[8], "shore_shelf":[4,6]}
const FOOTPRINTS := {"rush":1.45, "shingle":0.48, "shore_boulder":1.7, "shore_shelf":4.42, "stone": 0.42, "boulder": 1.7, "ledge": 4.42, "log": 1.82, "stump":.82, "bank_reed":.9, "fern":.48, "dry_tuft":.42,"bank_gravel":1.55,"driftwood":2.65,"meadow_bloom":1.58,"meadow_gold":1.58,"meadow_scrub":1.58,"meadow_rock":4.05}
static var meshes: Dictionary={}
var heights: Array=[]
var visual_heights:=PackedVector4Array()
var river_segments: Array=[]
var wetland_footprints:Array=[]
var public_paths:Array=[]
var public_index:Dictionary={}
var road_segments: Array=[]
var road_index:Dictionary={}
var local_trail_index: Dictionary={}
const TRAIL_BUCKET:=8.0
var biome: String="grassland"
var seed_value:=0
var fraction:=1.0
var jobs: Array=[]
var current:=0
var blockers: Array=[]
var deposits: Array[Vector2]=[]
var standing_trees: Array[Vector2]=[]
const NO_SITES:Array[Vector2]=[]
const Scatter=preload("res://scripts/forest_scatter.gd")
var tile_origin:=Vector2.ZERO
var forest_seed:=0
var woods:=false
var arid:=false
var cold:=false
var dry:=false
var by_sea:=false
var sea_cells:=PackedFloat32Array()

## How much open sea lies around a point: the filtered shore mask of the land shader.
func sea_share(world:Vector2)->float:
	if sea_cells.is_empty():return 0.
	var at:=world/Vector2(225.,195.)
	var cell:=Vector2i(at.floor())-coast_tile+Vector2i.ONE*2
	var f:=at-at.floor()
	# Tile centres carry the mask, and world points count from the centre of a tile.
	if cell.x<0 or cell.y<0 or cell.x>3 or cell.y>3:return 0.
	var k:=cell.y*5+cell.x
	return lerpf(lerpf(sea_cells[k],sea_cells[k+1],f.x),lerpf(sea_cells[k+5],sea_cells[k+6],f.x),f.y)

static func hash_value(a: float,b: float,c: float) -> float:
	var value:=sin(a*127.1+b*311.7+c*74.7)*43758.5453
	return value-floorf(value)

static func noise(x: float,z: float,seed: float) -> float:
	var ix:=floorf(x);var iz:=floorf(z);var fx:=x-ix;var fz:=z-iz
	var u:=fx*fx*(3-2*fx);var v:=fz*fz*(3-2*fz)
	return lerpf(lerpf(hash_value(ix,iz,seed),hash_value(ix+1,iz,seed),u),lerpf(hash_value(ix,iz+1,seed),hash_value(ix+1,iz+1,seed),u),v)

static func fbm(x: float,z: float,seed: float) -> float:
	return noise(x,z,seed)*0.6+noise(x*2.1,z*2.1,seed+7)*0.3+noise(x*4.3,z*4.3,seed+13)*0.1

static func mesh_for(name: String, variant := 0) -> Mesh:
	if name in Islands.NAMES:return Islands.mesh_for(name)
	if name=="meadow_rock":return Scenic.mesh_for("ledge",variant)
	if name in ["bank_reed","dry_tuft"]:return Ecology.meadow_mesh(name)
	if name in Flora.TYPES:return Flora.mesh_for(name)
	if Wild.has(name):return Wild.mesh_for(name,true)
	if name in PLANTS:return PaintedTrees.plant_mesh(name,variant)
	if name in ["stump","log"]:return Fallen.mesh_for(name,variant)
	if name in ["grass","tall"]:return PaintedTrees.grass_mesh(name=="tall")
	if name in Scenic.TYPES or (name=="ledge" and variant<2):return Scenic.mesh_for(name,variant)
	if name in ROCKS:return Nature.rock_mesh(name, variant)
	if meshes.has(name):return meshes[name]
	var path: String="res://assets/world/ground_cover/"+name+".glb"
	if not ResourceLoader.exists(path):return null
	var scene: Node=load(path).instantiate();var instance:=first_mesh(scene)
	if instance==null:scene.free();return null
	var mesh: Mesh=instance.mesh.duplicate()
	if name in BRIGHTEN and mesh is ArrayMesh:mesh=brightened(mesh,float(BRIGHTEN[name]))
	for index in mesh.get_surface_count():
		var source: Material=mesh.surface_get_material(index)
		if source is BaseMaterial3D:
			var material: BaseMaterial3D=source.duplicate();material.vertex_color_use_as_albedo=true;material.cull_mode=BaseMaterial3D.CULL_DISABLED;mesh.surface_set_material(index,material)
	meshes[name]=mesh;scene.free();return mesh

## Mudelid, mille tipuvärv on liiga tume (kaktus paistis õhtuvalguses musta postina).
const BRIGHTEN:={"cactus":2.6}
static func brightened(source: ArrayMesh,factor: float) -> ArrayMesh:
	var result:=ArrayMesh.new()
	for index in source.get_surface_count():
		var arrays: Array=source.surface_get_arrays(index)
		var colors: Variant=arrays[Mesh.ARRAY_COLOR]
		if colors is PackedColorArray:
			var lighter:=PackedColorArray()
			for color: Color in colors:lighter.append(Color(minf(1,color.r*factor),minf(1,color.g*factor),minf(1,color.b*factor*.9),color.a))
			arrays[Mesh.ARRAY_COLOR]=lighter
		result.add_surface_from_arrays(source.surface_get_primitive_type(index),arrays)
		result.surface_set_material(index,source.surface_get_material(index))
	return result

static func first_mesh(node: Node) -> MeshInstance3D:
	if node is MeshInstance3D:return node
	for child in node.get_children():
		var found:=first_mesh(child)
		if found!=null:return found
	return null

func setup(c: int,r: int,visual_biome: String,tile_heights: Array,water: Array,share:=1.0,visual:=PackedVector4Array(),resources: Array=[],world_seed:=0,near_sea:=false,outlets:Array=[]) -> void:
	tile_origin=Vector2(c*225,r*195);forest_seed=world_seed
	seed_value=posmod(c*193+r*337+world_seed,20000);biome=visual_biome.trim_prefix("coastal_")
	heights=tile_heights;visual_heights=visual;river_segments=water;fraction=share
	for resource: Dictionary in resources:
		if resource.get("depositSite",false):deposits.append(Vector2(float(resource.x),float(resource.z)))
		if resource.kind=="tree" and not resource.get("removed",false) and float(resource.get("amount",0))>0:
			standing_trees.append(Vector2(float(resource.x),float(resource.z)))
	woods=biome in ["forest","taiga","jungle"];arid=biome in ["desert","mesa"];cold=biome in ["tundra","snow","snow_mountain"];dry=arid or cold or biome=="steppe"
	coast_tile=Vector2i(c,r);by_sea=near_sea or not outlets.is_empty()
	if by_sea and Coast.water_cells!=null:
		var shore:Image=Coast.water_cells.get_image()
		for z in range(r-2,r+3):
			for x in range(c-2,c+3):
				sea_cells.append(shore.get_pixel(clampi(x,0,shore.get_width()-1),clampi(z,0,shore.get_height()-1)).r)
	if near_sea or not outlets.is_empty():
		var reedbed_cells:=0
		var mudflat_cells:=0
		for row in 13:
			for col in 15:
				var p:=Vector2((col-7)*15.0,(row-6)*15.0)
				var h:=Terrain.visual_rendered_height(heights,visual_heights,p.x,p.y)
				if h<-.45 or h>2.8:continue
				var position:=Coast.local_at(coast_tile,p)
				var profile:=Coast.kind(position,forest_seed)
				var mouth_plant:=""
				for outlet:Dictionary in outlets:
					mouth_plant=Estuary.bank_habitat(outlet,position,h)
					if not mouth_plant.is_empty():break
				if profile==3 or mouth_plant=="rush":reedbed_cells+=1
				elif profile==2:mudflat_cells+=1
				for species:String in ["rush","marram","sea_thrift","juniper","shingle","shore_boulder","shore_shelf","driftwood"]:
					var suitable:bool=species==mouth_plant or (profile in STONE_HABITATS[species] if species in SHORE_STONES else (profile in SHORE_TIMBER_HABITATS if species=="driftwood" else Flora.matches(species,profile)))
					if not suitable:continue
					if not habitat_anchors.has(species):habitat_anchors[species]=[]
					habitat_anchors[species].append(p)
		# A reed bed or shingle bank fills connected patches of suitable shore.
		var density:={"marram":5.0,"sea_thrift":4.0,"juniper":1.3,"shingle":11.0,"shore_boulder":2.1,"shore_shelf":.49,"driftwood":.82}
		for species:String in habitat_anchors:
			var variants:=2 if species in SHORE_STONES or species=="driftwood" else 1
			var amount:float
			if species=="rush":
				amount=minf(1800.0,reedbed_cells*38.0+minf(520.0,mudflat_cells*9.0))
			else:
				amount=minf(480.0,habitat_anchors[species].size()*float(density[species]))
			if species=="driftwood":
				amount=minf(12.,amount)
				# Don't add close-up timber batches to outer streamed rings.
				if fraction<.34:continue
			for variant in variants:add_job(species,amount/variants,variant,species in ["shore_shelf","shore_boulder"])
		# The landward edge may cross a tile whose centre is at sea.
		if biome=="sea":return
	land.grow(heights,visual_heights,river_segments,standing_trees,forest_seed)
	land.add_pool_banks(wetland_footprints,forest_seed)
	if not land.bank_sites.is_empty() and not cold:
		add_job("bank_reed",minf(150.0,land.bank_sites.size()*3.5))
		if fraction>=.34 and not river_segments.is_empty():
			add_job("bank_gravel",minf(35.0,land.bank_sites.size()*2.2))
	if not cold and not woods:add_job("dry_tuft",200 if dry else 100)
	if biome in ["hills","mountain","snow_mountain"]:add_job("alpine_bloom",65)
	var grass:=0.12 if arid else 0.55 if cold else 0.7 if biome=="jungle" else 1.0
	var tall:=0.05 if arid else 1.5 if biome=="steppe" else 0.2 if cold else 1.0
	var flower:=0.0 if arid else 0.2 if cold else 0.45 if biome=="steppe" else 1.25 if biome=="grassland" else 1.0
	var rugged := 1.65 if biome in ["mountain", "snow_mountain", "hills", "mesa"] else 1.0
	for variant in 3:
		add_job("ledge",(3.0 if land.scree_sites.is_empty() else 5.0)*rugged,variant,true)
		add_job("boulder",(7.0 if land.scree_sites.is_empty() else 15.0)*rugged,variant,true)
		add_job("stone",(26.0 if land.scree_sites.is_empty() else 42.0)*(1.48 if arid or cold else rugged),variant,true)
	var climate:="mountain" if biome=="hills" else "warm_"+biome if warm and SHRUBS.has("warm_"+biome) else biome
	var thick:=2.0 if biome=="jungle" else 1.6 if woods else 1.0
	for bush:Array in SHRUBS.get(climate,[]):add_job("shrub",float(bush[2])*thick,int(bush[1]),true,str(bush[0]))
	if fraction>=.34:
		for low:Array in CARPETS.get(climate,[]):add_job(str(low[0]),float(low[2])*(1.7 if woods else 1.2),int(low[1]))
	if not dry and not land.wood_sites.is_empty():
		for variant in 2:add_job("fern",115*(2.5 if woods else .43)*(1.4 if biome=="jungle" else 1.0),variant)
		add_job("leaf_litter",420 if woods else 70)
	# Larger islands first, so cover streaming reaches visible landmarks
	# before the thousands of foreground grass blades.
	if biome in ["grassland","steppe","lush_river","hills"] and fraction>=.12:
		for j in 4:
			for i in 5:
				var slot:=j*5+i
				if hash_value(slot,seed_value,77)<.14:continue
				var p:=Vector2(-88.+i*44.,-70.+j*46.5)
				p+=Vector2(hash_value(slot,seed_value,78)-.5,hash_value(slot,seed_value,79)-.5)*29.
				var at:=tile_origin+p
				if Scatter.canopy(at.x,at.y,forest_seed)>.69:continue
				var h:=Terrain.visual_rendered_height(heights,visual_heights,p.x,p.y)
				if h<2.8 or Landscape.near_water(p,river_segments,1.4,8.):continue
				meadow_sites.append(p)
		if not meadow_sites.is_empty():
			if fraction>=.34:
				if biome!="steppe":add_job("meadow_bloom",meadow_sites.size()*3.2)
				add_job("meadow_gold",meadow_sites.size()*3.0)
				add_job("meadow_scrub",meadow_sites.size()*3.2)
			else:
				# Streamed neighbors retain the most visible silhouettes,
				# with no more than two added draw batches in total.
				add_job("meadow_gold",meadow_sites.size()*6.3)
			add_job("meadow_rock",meadow_sites.size()*.52,0,true)
	add_job("tall",(520. if meadow_sites.is_empty() else 420.)*tall)
	add_job("grass",(1900. if meadow_sites.is_empty() else 1680.)*grass)
	var flowers:Array=Wild.WOODLAND if woods else Wild.MEADOW
	for k in flowers.size():add_job("flower_"+str(flowers[k]),215*flower/6.0*(1.6 if k<2 else 0.8),k)
	if not land.wood_sites.is_empty() and (woods or biome in ["grassland","lush_river"]):
		var share_wood:=1.0 if woods else 0.35
		# Oak and birch lie in the lowland woods, pine in the north and on the warm slopes.
		var timber:Array=[1,2] if biome=="taiga" else [0,1] if warm else [0,2]
		for kind:int in timber:
			add_job("stump",8*share_wood,kind);add_job("log",6*share_wood,kind)
		if woods and biome!="jungle":
			for mushroom:String in Wild.FUNGI:add_job(mushroom,26)
	if arid:add_job("cactus",36*(1.2 if biome=="mesa" else 2.2))

## look: the plant that stands for a rule, so that every bush keeps the rules of a shrub.
func add_job(name: String,amount: float,variant: int=0,landmark:=false,look:="") -> void:
	var share:=maxf(fraction,0.45) if landmark else fraction
	if name=="rush" and fraction>0.0:share=maxf(fraction,.30)
	var target:=roundi(amount*share)
	if target<=0:return
	var mesh:=mesh_for(look if not look.is_empty() else name,variant)
	if mesh==null:return
	var label:="Cover_%s_%d" % [name if look.is_empty() else look,variant]
	var batches:Variant=null;var multi:MultiMesh
	if Batches.wants(name,target):
		batches=Batches.new(self,name,mesh,target,label)
	else:
		multi=MultiMesh.new();multi.transform_format=MultiMesh.TRANSFORM_3D;multi.use_colors=true;multi.mesh=mesh;multi.instance_count=target;multi.visible_instance_count=0
		var node:=MultiMeshInstance3D.new();node.multimesh=multi;node.name=label
		if not landmark and not (fraction>=.50 and name in ["driftwood","log"]):node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		Batches.ranges(node,name,Ecology.TILE_SIZE.length()*.5)
		add_child(node)
	jobs.append({"name":name,"look":look,"target":target,"count":0,"tries":0,"variant":variant,"salt":posmod(hash(label),65521),"multi":multi,"batches":batches,"points":[],"transforms":[],"radii":[],"hidden":PackedByteArray()})


func _notification(what: int) -> void:
	if what==NOTIFICATION_PREDELETE:Aside.going(self)

func _process(_delta: float) -> void:
	if current>=jobs.size():set_process(false);return
	var remaining:=134 if fraction>=0.90 else 42
	while remaining>0 and current<jobs.size():
		var job: Dictionary=jobs[current]
		if int(job.count)>=int(job.target) or int(job.tries)>=int(job.target)*8:
			current+=1;continue
		job.tries+=1;remaining-=1
		var name: String=job.name
		var i: int=int(job.tries)+int(job.salt)
		var x: float=(hash_value(i,seed_value,1)-0.5)*221;var z: float=(hash_value(i,seed_value,2)-0.5)*191
		var littoral:bool=name in SHORE_STONES or name in ["rush","marram","sea_thrift","juniper","driftwood"]
		if littoral:
			var available:Array=habitat_anchors[name]
			var anchor:Vector2=available[posmod(i,available.size())]
			x=anchor.x+x*.10;z=anchor.y+z*.11
			var habitat:=Coast.kind(Coast.local_at(coast_tile,Vector2(x,z)),forest_seed)
			if name in SHORE_STONES:
				if habitat not in STONE_HABITATS[name]:continue
			elif name=="driftwood":
				if habitat not in SHORE_TIMBER_HABITATS:continue
			elif not Flora.matches(name,habitat):continue
			if name=="rush":
				var reed_patch:=noise((tile_origin.x+x)/24.,(tile_origin.y+z)/21.,forest_seed%199+16)
				var acceptance:=lerpf(.20,1.0,smoothstep(.21,.64,reed_patch))
				if habitat==2:acceptance*=.25
				if hash_value(i,seed_value,16)>acceptance:continue
		# Put related marks together. Individual chips below a face echo their
		# larger boulders; logs and fungi follow an actual stand, not an imaginary one.
		var sites:Array[Vector2]=NO_SITES;var spread:=0.0
		var island:=name in Islands.NAMES or name=="meadow_rock"
		if island:
			sites=meadow_sites
			spread=7.6 if name=="meadow_rock" else 6.7
		elif name in ["bank_reed","bank_gravel"]: sites=land.bank_sites;spread=4.8 if name=="bank_gravel" else 2.8
		elif name in ["log","stump","fern","leaf_litter"] or name in Wild.FUNGI:
			sites=land.wood_sites;spread=6.9 if name in ["fern","leaf_litter"] or name in Wild.FUNGI else 8.5
		elif name in ROCKS and not land.scree_sites.is_empty() and hash_value(i,seed_value,68)<(.91 if name=="stone" else .78):
			sites=land.scree_sites;spread=10.0 if name=="stone" else 8.0
		if not sites.is_empty():
			var center:Vector2=sites[posmod(i,sites.size())]
			var offset:=Vector2.from_angle(hash_value(i,seed_value,69)*TAU)*sqrt(hash_value(i,seed_value,70))*spread
			if island:
				# Multiple objects share an asymmetric crescent, with clear ground
				# between crescents; the whole tile never becomes even scatter.
				var heading:=hash_value(posmod(i,sites.size()),seed_value,83)*TAU
				offset=(offset*Vector2(1.44,.68)+Vector2(0.,2.3*sin(offset.x*.3))).rotated(heading)
			x=center.x+offset.x;z=center.y+offset.y
		# Most props do not use meadow or geology noise. Keep fern, reed, and
		# leaf-litter attempts out of those expensive independent noise passes.
		var meadow:=fbm((tile_origin.x+x)/38.,(tile_origin.y+z)/38.,forest_seed%199+11) if name in ["grass","tall","dry_tuft"] or (name=="fern" and not woods) else 0.0
		if not arid and name in ["grass","tall"] and Landscape.near_water(Vector2(x,z),river_segments,1.4,7.0):
			meadow=maxf(meadow,.76)
		var field:=chance(name,x,z,meadow,int(job.variant))
		if name in ["fern","leaf_litter"] and not land.near_tree(Vector2(x,z),12.0):continue
		if name=="dry_tuft":
			if Landscape.near_water(Vector2(x,z),river_segments,1.4,9.) or Ecology.near_pool(Vector2(x,z),wetland_footprints,9.):continue
			field=(.28+.72*(1.0-meadow)) if dry else smoothstep(.49,.78,meadow)*.75
		if name in ROCKS and not sites.is_empty():field=maxf(field,.77)
		if name=="bank_gravel" and not Landscape.near_water(Vector2(x,z),river_segments,1.4,10.):continue
		if name=="bank_reed" and not Landscape.near_water(Vector2(x,z),river_segments,1.4,6.6) and not Ecology.near_pool(Vector2(x,z),wetland_footprints,6.6):continue
		if hash_value(i,seed_value,3)>field:continue
		var size:=scale_for(name,i)
		var radius:=size*(float(SPREADS.get(job.look,.97)) if name=="shrub" else float(FOOTPRINTS.get(name,0.0)))
		var point:=Vector2(x,z)
		if blocked(point,radius):continue
		if name in ["boulder","ledge","shore_shelf","shore_boulder","driftwood"] and near_deposit(point,radius):continue
		if name=="ledge" and not woods and near_tree(point,radius+3.3):continue
		if island and (near_tree(point,radius+2.55) or near_deposit(point,radius)):continue
		if island and name!="meadow_rock" and job.points.any(func(other):return point.distance_squared_to(other)<2.72):continue
		if name in ["log","stump"] and (near_tree(point,1.35) or not near_tree(point,12.)):continue
		if name in ["ledge","boulder","shrub","log","stump"] and in_glade(point):continue
		var y:=Terrain.visual_rendered_height(heights,visual_heights,x,z)
		if littoral:
			var minimum:=-.65 if name in SHORE_STONES else -.50 if name=="rush" else .13
			var maximum:=4.1 if name=="juniper" else 1.75 if name=="rush" else 2.2
			if name=="driftwood":minimum=.16;maximum=2.8
			if y<minimum or y>maximum:continue
			# Reeds stand in light at the waterline, not up among the trees.
			if name=="rush" and y>.95 and near_tree(point,3.4):continue
		elif y<0.25:continue
		var yaw:=hash_value(i,seed_value,4)*TAU
		var basis:=Basis(Vector3.UP,yaw)
		var sink:=0.0
		if name in ROCKS or name in SHORE_STONES or name in ["driftwood","bank_gravel","log","meadow_rock"] or island:
			var gx:=Terrain.visual_rendered_height(heights,visual_heights,x+2,z)-y
			var gz:=Terrain.visual_rendered_height(heights,visual_heights,x,z+2)-y
			if name in ["shore_shelf","driftwood"] and Vector2(gx,gz).length_squared()>.012:
				basis=Basis(Vector3.UP,atan2(gx,gz)+(hash_value(i,seed_value,6)-.5)*(.46 if name=="driftwood" else .28))
			if name in ["driftwood","log"] and absf(gx)+absf(gz)>1.18:continue
			if island and absf(gx)+absf(gz)>1.27:continue
			if name=="bank_gravel" and absf(gx)+absf(gz)>1.85:continue
			basis=Basis(Vector3(1,gx*0.45,0),Vector3(-gx*0.45,1,-gz*0.45),Vector3(0,gz*0.45,1)).orthonormalized()*basis
			sink=size*(0.26 if name in ["ledge","shore_shelf","meadow_rock"] else 0.04)
		if name in ROCKS or name in SHORE_STONES or name in ["bank_gravel","driftwood","log","meadow_rock"]:
			var spread_radius:=radius*(.86 if name in ["bank_gravel","driftwood"] else .68)
			if not land.stone_fits(point,spread_radius,true):continue
		var transform:=Transform3D(basis.scaled(Vector3.ONE*size),Vector3(x,y-sink,z))
		var n:=int(job.count)
		var tint:=0.85+hash_value(i,seed_value,12)*0.3
		if name in ["grass","tall"]:tint=0.82+meadow*0.32
		var color:=Color(tint,tint,tint,1.)
		if job.batches!=null:job.batches.append(transform,color)
		else:
			var multi:MultiMesh=job.multi;multi.set_instance_transform(n,transform);multi.set_instance_color(n,color);multi.visible_instance_count=n+1
		job.points.append(point);job.transforms.append(transform);job.radii.append(radius);job.hidden.append(0);job.count=n+1

func chance(name: String,x: float,z: float,meadow: float,variant: int) -> float:
	if woods and name in ["shrub","fern","tall"]:
		var canopy:=Scatter.canopy(tile_origin.x+x,tile_origin.y+z,forest_seed)
		if name=="shrub":return 0.12+0.85*(1.0-smoothstep(0.02,0.20,absf(canopy-0.42)))
		if name=="fern":return 0.15+0.82*smoothstep(0.39,0.67,canopy)
		return 0.08+0.9*(1.0-smoothstep(0.27,0.55,canopy))
	if name in ["stump","log","bank_reed","leaf_litter","bank_gravel","driftwood"] or name in Wild.FUNGI:return .88
	if name in ["bilberry","heather","nettle","flower_parsley"]:
		# Each carpet holds its own ground and leaves the next one free.
		var shift:=float(["bilberry","heather","nettle","flower_parsley"].find(name))*43.7
		var bed:=smoothstep(.50,.64,fbm((tile_origin.x+x)/17.+shift,(tile_origin.y+z)/17.-shift,forest_seed%199+23))
		return bed*(1.0 if name in ["bilberry","heather"] else .75)
	var stony:=fbm((tile_origin.x+x)/30.,(tile_origin.y+z)/30.,forest_seed%199+47) if name in ROCKS or name=="cactus" else 0.0
	match name:
		"grass":return 0.28+meadow*0.90
		"tall":return maxf(0.025,meadow-0.33)*2.65
		"stone":return 0.12+smoothstep(0.36,0.70,stony)*0.84
		"boulder":
			var edge:=Scatter.canopy(tile_origin.x+x,tile_origin.y+z,forest_seed)
			return .04+.82*(1.-smoothstep(.035,.18,absf(edge-.44)))*smoothstep(.33,.66,stony)
		"ledge":
			var rise:=absf(Terrain.visual_rendered_height(heights,visual_heights,x-5,z)-Terrain.visual_rendered_height(heights,visual_heights,x+5,z))
			rise=maxf(rise,absf(Terrain.visual_rendered_height(heights,visual_heights,x,z-5)-Terrain.visual_rendered_height(heights,visual_heights,x,z+5)))
			return 0.025+smoothstep(0.26,1.70,rise)*smoothstep(0.22,0.64,stony)*0.90+smoothstep(0.53,0.78,stony)*0.21
		"shrub":return 0.10+smoothstep(0.31,0.72,fbm(x/19,z/21,seed_value+81))*0.85
		"fern":return 0.8 if woods else maxf(0,0.5-meadow)
		"cactus":return 0.3+maxf(0,stony-0.35)
	if name.begins_with("flower_"):
		var drift:=fbm(x/22,z/22,seed_value+29)
		# One noise field chooses the dominant colour of a whole meadow patch.
		var palette:=clampi(floori((fbm((tile_origin.x+x)/32,(tile_origin.y+z)/32,forest_seed%20000+61)-.20)*10.),0,5)
		return smoothstep(.38,.67,drift)*(.94 if variant==palette else .32 if variant==(palette+1)%6 else .038)
	return 0.7

func scale_for(name: String,i: int) -> float:
	if name in Islands.NAMES:return .91+hash_value(i,seed_value,84)*.54
	if name=="meadow_rock":return .83+hash_value(i,seed_value,86)*.51
	if name in ["bank_reed","dry_tuft"]:return .73+hash_value(i,seed_value,72)*.66
	if name in Flora.TYPES:return (.86 if name=="rush" else 1.0)*(.88+hash_value(i,seed_value,23)*.62)
	if name in ["grass","tall"]:return 0.92+hash_value(i,seed_value,7 if name=="grass" else 8)*(1.55 if name=="tall" else 0.92)
	if name.begins_with("flower_"):return 0.76+hash_value(i,seed_value,9)*0.62
	match name:
		"shingle":return .24+pow(hash_value(i,seed_value,7),1.38)*.84
		"driftwood":return .60+hash_value(i,seed_value,18)*.58
		"bank_gravel":return .53+hash_value(i,seed_value,22)*.69
		"shore_boulder":return .85+pow(hash_value(i,seed_value,9),1.4)*1.28
		"shore_shelf":return .72+hash_value(i,seed_value,11)*.60
		"stone":return 0.35+pow(hash_value(i,seed_value,11),2)*(1.22 if biome in ["mountain","snow_mountain","hills"] else 0.76)
		"boulder":return 0.57+pow(hash_value(i,seed_value,11),1.6)*0.69
		"ledge":return 0.86+hash_value(i,seed_value,11)*0.63
		"shrub":return .70+hash_value(i,seed_value,13)*.55
		"fern":return .62+hash_value(i,seed_value,15)*.62
		"bilberry","heather","nettle":return .72+hash_value(i,seed_value,14)*.50
		"leaf_litter":return .72+hash_value(i,seed_value,75)*.83
		"stump":return .78+hash_value(i,seed_value,17)*.42
		"log":return .74+hash_value(i,seed_value,18)*.52
		"cactus":return 2.2+hash_value(i,seed_value,21)*2.2
	return 1.0

func near_deposit(point: Vector2, radius: float) -> bool:
	var clearance:=pow(radius+3.1,2)
	for deposit: Vector2 in deposits:
		if point.distance_squared_to(deposit)<clearance:return true
	return false

func near_tree(point: Vector2, radius: float) -> bool:
	return land.near_tree(point,radius)

func in_glade(point:Vector2)->bool:
	if glades.is_empty():return false
	var atlas:=Terrain.Grid.center(coast_tile.x,coast_tile.y)+point/Vector2(4.5,3.9)
	return preload("res://scripts/landform_layout.gd").in_glade(atlas,glades)

func blocked(point: Vector2,padding:=0.0,trails:=true) -> bool:
	if absf(point.x)+padding>112.5 or absf(point.y)+padding>97.5:return true
	if Landscape.near_water(point,river_segments,1.35,padding) or land.ford_approach(point,padding):return true
	for pond:Dictionary in wetland_footprints:
		var relative:Vector2=((point-pond.position)/Vector2(4.5,3.9)).rotated(float(pond.yaw))
		if (relative/(pond.size+Vector2.ONE*padding/4.2)).length_squared()<0.8:return true
	if on_road(point,padding):return true
	if trails and on_local_trail(point,padding):return true
	if trodden(point)>.42:return true
	return on_plot(point,padding)

## Camps of orcs, goblins and trolls: fields of worn ground (folk_ground.gd).
var camps:=[]
func set_camps(list:Array)->void:
	var where:=[]
	for camp in camps+list:where.append(camp.box)
	camps=list.duplicate()
	refresh_near(where);clearance_changed.emit(where)
func trodden(point:Vector2)->float:
	var most:=0.
	for camp in camps:
		if camp.box.has_point(point):most=maxf(most,camp.at(point))
	return most

## Share of grass that feet leave at a point: 0 on built, wet and paved
## ground, a little on the worn footways, 1 in the open.
func grass_left(point:Vector2)->float:
	var padding:=.10
	if absf(point.x)>112.4 or absf(point.y)>97.4:return 0.
	if Landscape.near_water(point,river_segments,1.35,padding) or land.ford_approach(point,padding):return 0.
	for pond:Dictionary in wetland_footprints:
		var relative:Vector2=((point-pond.position)/Vector2(4.5,3.9)).rotated(float(pond.yaw))
		if (relative/(pond.size+Vector2.ONE*padding/4.2)).length_squared()<0.8:return 0.
	if on_road(point,padding):return 0.
	var left:=grass_on_plot(point,padding)
	if not camps.is_empty():left*=1.-smoothstep(.12,.62,trodden(point))
	if left<=0.:return 0.
	for segment:Array in local_trail_index.get(Vector2i((point/TRAIL_BUCKET).floor()),[]):
		var line:Vector2=segment[1]-segment[0]
		var t:=clampf((point-segment[0]).dot(line)/maxf(.0001,line.length_squared()),0.,1.)
		var near:=point.distance_to(segment[0]+line*t)/(float(segment[2])+padding)
		if near>=1.:continue
		var rank:=int(segment[3]) if segment.size()>3 else 4
		if rank>=3:return 0.
		left=minf(left,lerpf(.26 if rank==2 else .55,1.,smoothstep(.30,.95,near)))
	return left

## Ground that is really built on or trodden, for the grass alone. Plots reserve far more
## room than a house covers; the rest of a plot is lawn like the land around it.
## Each entry: {"box":Rect2,"shape":PackedVector2Array,"left":share of grass}.
var worn_shapes:Array=[]
var known_plots:Dictionary={}
func set_worn_shapes(shapes:Array,plots:Dictionary)->void:
	worn_shapes=shapes;known_plots=plots

func grass_on_plot(point:Vector2,padding:float)->float:
	var left:=1.
	for rect in blockers:
		if known_plots.has(Vector2(rect.x,rect.z)):continue
		var relative:=point-Vector2(rect.x,rect.z)
		if rect.has("yaw"):relative=relative.rotated(float(rect.yaw))
		if absf(relative.x)<float(rect.rx)+padding and absf(relative.y)<float(rect.rz)+padding:return 0.
	for worn:Dictionary in worn_shapes:
		if worn.left<left and worn.box.has_point(point) and Geometry2D.is_point_in_polygon(point,worn.shape):
			left=worn.left
			if left<=0.:return 0.
	return left

func on_plot(point:Vector2,padding:float)->bool:
	for rect in blockers:
		var relative:=point-Vector2(rect.x,rect.z)
		if rect.has("yaw"):relative=relative.rotated(float(rect.yaw))
		if absf(relative.x)<float(rect.rx)+padding and absf(relative.y)<float(rect.rz)+padding:return true
	return false

# This test is also used for the crown width of decorative trees. The
# plot/water blockers have their own narrower foliage tolerances.
func on_road(point:Vector2,padding:=0.)->bool:
	# A broad crown can intersect several buckets; the exact radius and
	# segment-distance predicate remain the authority for clearance.
	for z in range(floori((point.y-padding)/TRAIL_BUCKET),floori((point.y+padding)/TRAIL_BUCKET)+1):
		for x in range(floori((point.x-padding)/TRAIL_BUCKET),floori((point.x+padding)/TRAIL_BUCKET)+1):
			for segment:Array in road_index.get(Vector2i(x,z),[]):
				var a:Vector2=segment[0];var end:Vector2=segment[1];var radius:=float(segment[2])+padding
				if point.x<minf(a.x,end.x)-radius or point.x>maxf(a.x,end.x)+radius or point.y<minf(a.y,end.y)-radius or point.y>maxf(a.y,end.y)+radius:continue
				var line:=end-a
				var t:=clampf((point-a).dot(line)/maxf(0.0001,line.length_squared()),0.,1.)
				if point.distance_squared_to(a+line*t)<radius*radius:return true
	return false

func canopy_width(point:Vector2,crown:float)->float:
	if public_index.is_empty() or crown<=.1:return 1.
	var width:=crown
	for z in range(floori((point.y-crown)/TRAIL_BUCKET),floori((point.y+crown)/TRAIL_BUCKET)+1):
		for x in range(floori((point.x-crown)/TRAIL_BUCKET),floori((point.x+crown)/TRAIL_BUCKET)+1):
			for segment:Array in public_index.get(Vector2i(x,z),[]):
				var a:Vector2=segment[0]
				var line:Vector2=segment[1]-a
				var t:=clampf((point-a).dot(line)/maxf(.0001,line.length_squared()),0.,1.)
				width=minf(width,point.distance_to(a+line*t)-float(segment[2]))
	return clampf(width/crown,.47,1.)

func set_public_paths(segments:Array)->void:
	if public_paths==segments:return
	var where:=changed_segments(public_paths,segments)
	public_paths=segments
	public_index=index_segments(segments)
	road_index=index_segments(road_segments+public_paths)
	refresh_near(where)
	clearance_changed.emit(where)

func set_roads(segments: Array) -> void:
	if road_segments==segments:return
	var where:=changed_segments(road_segments,segments)
	road_segments=segments
	road_index=index_segments(segments+public_paths)
	refresh_near(where)
	clearance_changed.emit(where)

static func changed_segments(old: Array,new: Array) -> Array:
	var where:=[];var before:={};var after:={}
	for segment:Array in old:before[hash(segment)]=segment
	for segment:Array in new:after[hash(segment)]=segment
	for pair:Array in [[before,after],[after,before]]:
		for key:int in pair[0]:
			if pair[1].has(key):continue
			var segment:Array=pair[0][key]
			where.append(Rect2(segment[0],Vector2.ZERO).expand(segment[1]).grow(float(segment[2])))
	return where

func set_local_trails(segments:Array)->void:
	lay_trails(plan_trails(segments))

## Which plants give way to a new layout of footways, worked out before it is laid.
func plan_trails(segments:Array)->Dictionary:
	var stamp:=hash(segments)
	if trail_layout_stamp==stamp:return {"stamp":stamp}
	var next_index:=index_segments(segments)
	var dirty:Dictionary={}
	for key:Vector2i in local_trail_index:
		if local_trail_index[key]!=next_index.get(key,[]):dirty[key]=true
	for key:Vector2i in next_index:
		if not local_trail_index.has(key):dirty[key]=true
	var looks:=[]
	if not dirty.is_empty():
		for job:Dictionary in jobs:
			var changes:=PackedInt32Array();var count:int=job.points.size()
			for i in count:
				if i%64==0:Aside.breathe()
				var point:Vector2=job.points[i]
				var padding:float=job.radii[i]
				if not touches_trail_buckets(point,padding,dirty):continue
				var hidden:=on_local_trail(point,padding,next_index) or blocked(point,padding,false)
				if int(job.hidden[i])!=int(hidden):changes.append(i*2+int(hidden))
			looks.append([job,count,changes])
	return {"stamp":stamp,"index":next_index,"dirty":dirty,"looks":looks}

func lay_trails(plan:Dictionary)->void:
	if trail_layout_stamp==int(plan.stamp) or not plan.has("index"):return
	trail_layout_stamp=plan.stamp
	local_trail_index=plan.index
	var dirty:Dictionary=plan.dirty
	if dirty.is_empty():return
	for look:Array in plan.looks:
		var job:Dictionary=look[0]
		for change:int in look[2]:show_instance(job,change>>1,change&1==1)
		# Plants that came up since then.
		for i in range(int(look[1]),job.points.size()):
			var point:Vector2=job.points[i];var padding:float=job.radii[i]
			if touches_trail_buckets(point,padding,dirty):show_instance(job,i,blocked(point,padding))
	clearance_changed.emit(dirty.keys().map(func(key:Vector2i)->Rect2:return Rect2(Vector2(key)*TRAIL_BUCKET,Vector2.ONE*TRAIL_BUCKET)))

static func index_segments(segments:Array)->Dictionary:
	var index:Dictionary={}
	for segment:Array in segments:
		var a:Vector2=segment[0];var b:Vector2=segment[1];var radius:=float(segment[2])
		for z in range(floori((minf(a.y,b.y)-radius)/TRAIL_BUCKET),floori((maxf(a.y,b.y)+radius)/TRAIL_BUCKET)+1):
			for x in range(floori((minf(a.x,b.x)-radius)/TRAIL_BUCKET),floori((maxf(a.x,b.x)+radius)/TRAIL_BUCKET)+1):
				var key:=Vector2i(x,z)
				if not index.has(key):index[key]=[]
				index[key].append(segment)
	return index

static func touches_trail_buckets(point:Vector2,padding:float,buckets:Dictionary)->bool:
	for z in range(floori((point.y-padding)/TRAIL_BUCKET),floori((point.y+padding)/TRAIL_BUCKET)+1):
		for x in range(floori((point.x-padding)/TRAIL_BUCKET),floori((point.x+padding)/TRAIL_BUCKET)+1):
			if buckets.has(Vector2i(x,z)):return true
	return false


func on_local_trail(point:Vector2,padding:=0.,index:=local_trail_index)->bool:
	# A town may have thousands of one-metre trail segments. Query nearby
	# buckets instead of rescanning every segment for every grass instance.
	for z in range(floori((point.y-padding)/TRAIL_BUCKET),floori((point.y+padding)/TRAIL_BUCKET)+1):
		for x in range(floori((point.x-padding)/TRAIL_BUCKET),floori((point.x+padding)/TRAIL_BUCKET)+1):
			for segment:Array in index.get(Vector2i(x,z),[]):
				var a:Vector2=segment[0];var line:Vector2=segment[1]-a
				var t:=clampf((point-a).dot(line)/maxf(.0001,line.length_squared()),0.,1.)
				if point.distance_to(a+line*t)<float(segment[2])+padding:return true
	return false

## What was cleared at the last look. Only plants beside a difference are looked at again:
## one new hut must not make the grass of the whole tile grow anew.
var cleared_places:Dictionary={}

static func place_of(area: Dictionary) -> Rect2:
	var reach:=Vector2(area.rx,area.rz).length() if area.has("yaw") else 0.
	var half:=Vector2.ONE*reach if reach>0. else Vector2(area.rx,area.rz)
	return Rect2(Vector2(area.x,area.z)-half,half*2.)

func set_areas(areas: Array) -> void:
	blockers=areas
	var now:Dictionary={};var where:=[]
	for area:Dictionary in areas:now[hash([area,known_plots.has(Vector2(area.x,area.z))])]=place_of(area)
	for worn:Dictionary in worn_shapes:now[hash([worn.shape,worn.left])]=worn.box
	for key:int in now:
		if not cleared_places.has(key):where.append(now[key])
	for key:int in cleared_places:
		if not now.has(key):where.append(cleared_places[key])
	cleared_places=now
	if where.is_empty():return
	refresh_near(where)
	clearance_changed.emit(where)

func show_instance(job:Dictionary,i:int,hidden:bool)->void:
	var hidden_value:=int(hidden)
	if int(job.hidden[i])==hidden_value:return
	job.hidden[i]=hidden_value
	var transform:Transform3D=job.transforms[i]
	if job.batches!=null:job.batches.set_instance(i,transform,hidden)
	else:
		if hidden:transform.basis=Basis().scaled(Vector3.ZERO)
		var multi:MultiMesh=job.multi;multi.set_instance_transform(i,transform)

func refresh_near(where: Array) -> void:
	if where.is_empty():return
	for job:Dictionary in jobs:
		for i in job.points.size():
			var p:Vector2=job.points[i];var padding:float=job.radii[i]
			for place:Rect2 in where:
				if p.x<place.position.x-padding or p.x>place.end.x+padding or p.y<place.position.y-padding or p.y>place.end.y+padding:continue
				show_instance(job,i,blocked(p,padding));break

func clear_area(x: float,z: float,rx: float,rz: float) -> void:
	var area:={"x":x,"z":z,"rx":rx,"rz":rz}
	if area in blockers:return
	blockers.append(area)
	for job:Dictionary in jobs:
		for i in job.points.size():
			var p: Vector2=job.points[i]
			var radius: float=job.radii[i]
			if absf(p.x-x)<rx+radius and absf(p.y-z)<rz+radius:show_instance(job,i,true)
	cleared_places[hash([area,known_plots.has(Vector2(x,z))])]=place_of(area)
	clearance_changed.emit([place_of(area)])
