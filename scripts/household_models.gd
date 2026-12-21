extends RefCounted
## Furnish the editor preview, the cached detail view and old saves from
## the same catalogue. A colour change never duplicates a mesh.
const PAINT=preload("res://scripts/household_paint.gdshader")
const SWATCHES="res://assets/domestic/atelier/furniture.png"
const TRADE_FURNITURE=["sawBench", "bronzeToolBench", "bronzeCrucibleRack", "bronzeQuenchTrough", "manger", "trough", "periodMarket", "periodCraft", "stall", "bronzePaintedJar", "tanningVat", "aegeanAmphoraRack", "jewelBench", "labCabinet", "storagePithos"]
const YARD_FITTINGS=["well", "cart", "ladder", "millstone", "kiln", "oven", "bronzeHearth", "signpost", "post", "wheelParts", "bronzeCargo", "periodFlour", "periodFish", "periodHarvest", "periodStone", "periodTimber", "hay", "logs", "bronzeMoulds"]
const LIBRARIES={
	"yards":YARD_FITTINGS,
	"trades":TRADE_FURNITURE,
	"beds":["bed","norseSleepingBench"],
	"tables":["table","desk","trestleTable","periodMeal","periodWriting","breadBoard","workbench"],
	"seating":["bench","reedStool","periodSeat","periodYardBench","panelSettle","diningCouch","springSofa","gardenSeat"],
	"cabinets":["shelf","chest","bookshelf","paintedCoffer","linenPress","writingBureau","scrollPress"],
	"provisions":["jar","barrel","crate","periodPantry","periodWillowBasket","grain","basket","scrolls","periodWeaving","householdJar","jarCradle","periodWaterStand","periodHearthKit"],
	"hearth":["hearthStove","enamelStand","quern","saddleQuern","fire","norseHearth"],
	"fabrics":["wovenCarpet","hide","periodReedMat","loom","norseLoom","rack","periodDrying","clothRack","dryingFrame"],
	"courtyard":["herbTrough","arbor","periodGarden","periodPottery","periodCargo"],
}
const PER_ERA=["bed","hearthStove","jar","shelf","chest","bookshelf","bench","table","desk"]
static var meshes: Dictionary={}
static var finishes: Dictionary={}
static var sources: Dictionary={}

static func surface(index: int) -> ShaderMaterial:
	var palette:=posmod(index,3)
	if not finishes.has(palette):
		var mat:=ShaderMaterial.new()
		mat.shader=PAINT
		mat.set_shader_parameter("swatches",load(SWATCHES))
		mat.set_shader_parameter("surface_fields",preload("res://assets/domestic/shell/surface_fields.png"))
		mat.set_shader_parameter("palette",float(palette))
		finishes[palette]=mat
	return finishes[palette]

static func model_key(kind: String,age: int) -> String:
	if kind not in PER_ERA:
		return kind
	# The catalogue introduces the tiled stove in the Renaissance. Later
	# homes use a cast-iron body with the same outlet for the flue.
	var period:=clampi(age,4,5) if kind=="hearthStove" else clampi(age,0,6)
	return kind+"_era"+str(period)

static func card_key(kind: String,age: int) -> String:
	# Keep the original file names for the default icons and their UIDs.
	if model_key(kind,age)==model_key(kind,0):
		return kind
	return model_key(kind,age)

static func load_collection(library: String) -> void:
	var pack:=load("res://assets/domestic/atelier/%s.glb"%library) as PackedScene
	if pack==null:
		return
	var collection:=pack.instantiate()
	for part: MeshInstance3D in collection.find_children("*","MeshInstance3D",true,false):
		meshes[str(part.name)]=part.mesh
	collection.free()

static func create(kind: String,age: int,variation: int) -> MeshInstance3D:
	if sources.is_empty():
		for library: String in LIBRARIES:
			for entry: String in LIBRARIES[library]:
				sources[entry]=library
	if not sources.has(kind):
		return null
	var key:=model_key(kind,age)
	if not meshes.has(key):
		load_collection(sources[kind])
	if not meshes.has(key):
		push_error("Missing furnishing "+key)
		return null
	var item:=MeshInstance3D.new()
	item.name="Item_"+kind
	item.set_meta("blender_furniture",key)
	item.mesh=meshes[key]
	item.material_override=surface(variation)
	item.lod_bias=.59
	return item
