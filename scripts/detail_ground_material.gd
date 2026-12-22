extends RefCounted

const Coast=preload("res://scripts/coastal_habitats.gd")
const Grid=preload("res://scripts/campaign_grid.gd")
const NEIGHBOURS={"ground_w":Vector2i.LEFT,"ground_e":Vector2i.RIGHT,"ground_n":Vector2i.UP,"ground_s":Vector2i.DOWN,
	"ground_nw":Vector2i(-1,-1),"ground_ne":Vector2i(1,-1),"ground_sw":Vector2i(-1,1),"ground_se":Vector2i(1,1)}
const SHADER=preload("res://scripts/ground_blend.gdshader")
const PaintedMaterials=preload("res://scripts/painted_building_materials.gd")
const FAMILIES=[PaintedMaterials.MEADOW,PaintedMaterials.FOREST,PaintedMaterials.SOIL,PaintedMaterials.SAND]
const NATURE_ART := "res://assets/painted/nature/"
const NATURE_FAMILIES := ["wild_grass", "limestone", "scree", "ground_micro_height"]
static var requested:=false
static var requests: Dictionary={}
static var textures: Dictionary={}
static var waiting: Array=[]
static var poll_frame: int=-1
static var materials: Dictionary={}

static func request_assets() -> void:
	if requested:return
	requested=true
	for family in FAMILIES:
		var path: String=PaintedMaterials.ROOT+family+"_atlas.png"
		requests[family]={"path":path,"error":ResourceLoader.load_threaded_request(path,"Texture2D",false)}
	for family: String in NATURE_FAMILIES:
		var path := NATURE_ART + family + ".png"
		requests[family]={"path":path,"error":ResourceLoader.load_threaded_request(path,"Texture2D",false)}

static func poll() -> void:
	request_assets()
	var frame:=Engine.get_process_frames()
	if poll_frame==frame:return
	poll_frame=frame
	for key in requests.keys():
		var request: Dictionary=requests[key];var path: String=request.path
		if int(request.error)!=OK:
			var fallback: Texture2D=load(path)
			if fallback!=null:textures[key]=fallback
			requests.erase(key);continue
		var status:=ResourceLoader.load_threaded_get_status(path)
		if status==ResourceLoader.THREAD_LOAD_LOADED:
			var texture: Texture2D=ResourceLoader.load_threaded_get(path)
			if texture!=null:textures[key]=texture
			requests.erase(key)
		elif status==ResourceLoader.THREAD_LOAD_FAILED or status==ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
			var fallback: Texture2D=load(path)
			if fallback!=null:textures[key]=fallback
			requests.erase(key)
	if not requests.is_empty() or not textures.has(PaintedMaterials.MEADOW):return
	var applied:=0
	while not waiting.is_empty() and applied<4:
		var entry: Dictionary=waiting.pop_front();var instance: Variant=entry.node.get_ref()
		if instance==null:continue
		instance.material_override=make_material(entry.color,float(entry.forest));applied+=1

static func make_material(color: Color,forest: float) -> ShaderMaterial:
	var key:=color.to_html()+":"+str(forest)
	if materials.has(key):return materials[key]
	var material:=ShaderMaterial.new();material.shader=SHADER
	material.set_shader_parameter("surface_fields",preload("res://assets/domestic/shell/surface_fields.png"))
	preload("res://scripts/ground_layers.gd").bind(material)
	material.set_shader_parameter("coastal_ground",Coast.GROUND_TEXTURE)
	material.set_shader_parameter("coastal_water_cells",Coast.water_cells)
	for family in FAMILIES:
		var atlas: Texture2D=textures.get(family)
		if atlas==null:atlas=PaintedMaterials.atlas(family)
		material.set_shader_parameter("painted_"+family,atlas)
	for family: String in NATURE_FAMILIES:
		var pigment: Texture2D = textures.get(family)
		if pigment == null:
			pigment = load(NATURE_ART + family + ".png")
		material.set_shader_parameter(family, pigment)
	material.set_shader_parameter("forest_factor",forest);material.set_shader_parameter("base_color",color)
	materials[key]=material;return material

static func attach(instance: MeshInstance3D,color: Color,forest: float,tile:=Vector2i.ZERO) -> void:
	request_assets()
	instance.set_instance_shader_parameter("painted_world_origin",Vector2(tile)*Vector2(225,195))
	if requests.is_empty() and textures.has(PaintedMaterials.MEADOW):
		instance.material_override=make_material(color,forest);return
	var fallback:=StandardMaterial3D.new();fallback.albedo_color=color;fallback.roughness=1.0;fallback.cull_mode=BaseMaterial3D.CULL_DISABLED
	instance.material_override=fallback
	waiting.append({"node":weakref(instance),"color":color,"forest":forest})

static func blend_neighbours(instance: MeshInstance3D,host: Node,cells: Array,tile: Vector2i,color: Color,forest: float) -> void:
	for key in NEIGHBOURS:
		var at: Vector2i=tile+NEIGHBOURS[key]
		var tint:=color
		var wooded:=forest
		if at.x>=0 and at.x<Grid.COLS and at.y>=0 and at.y<Grid.ROWS:
			var index:=at.y*Grid.COLS+at.x
			if cells[index].land:
				tint=host.terrain_color(index)
				wooded=1.0 if host.is_forest_core(index) else 0.0
		instance.set_instance_shader_parameter(key,Color(tint.r,tint.g,tint.b,wooded))
	instance.set_instance_shader_parameter("blend_neighbours",true)

static func finish_requests() -> void:
	for key in requests.keys():
		var request: Dictionary=requests[key]
		if int(request.error)==OK:
			var path: String=request.path;var status:=ResourceLoader.load_threaded_get_status(path)
			if status in [ResourceLoader.THREAD_LOAD_IN_PROGRESS,ResourceLoader.THREAD_LOAD_LOADED]:
				var texture: Texture2D=ResourceLoader.load_threaded_get(path)
				if texture!=null:textures[key]=texture
		requests.erase(key)
	waiting.clear()
