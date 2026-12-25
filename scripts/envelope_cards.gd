extends RefCounted
## Pre-rendered once in tools/envelope/render_cards.gd. Opening the planner
## never builds a whole collection of houses, even on mobile.
const Profiles = preload("res://scripts/envelope_profiles.gd")
const CATALOG = preload("res://data/house_editor_catalog.json")
const ATLAS := "res://assets/domestic/shell/cards.png"
const SIDE := 160
const COLUMNS := 8
const ROOFS := ["reed","bark","sod","plank","shingle","tile","earth","aegeanSlab",
	"romanTile","norseShingle","slate","corrugation","khakiCanvas","membrane","darkCladding","metalTrim"]
static var ids:Array = []
static var cache := {}

static func keys() -> Array:
	if ids.is_empty():
		for style in Profiles.sections:
			ids.append("wallStyle-"+style)
		for entry in CATALOG.data.DOOR_STYLES+[["workBay"],["timberLintel"]]:
			ids.append("door-"+entry[0])
		for entry in CATALOG.data.WINDOW_STYLES:
			ids.append("window-"+entry[0])
		for style in ROOFS:
			ids.append("roofMat-"+style)
		ids.sort()
	return ids

static func cell(index:int) -> Rect2i:
	@warning_ignore("integer_division")
	return Rect2i((index%COLUMNS)*SIDE,(index/COLUMNS)*SIDE,SIDE,SIDE)

static func picture(group:String,value:String) -> Texture2D:
	var id := group+"-"+value
	if not cache.has(id):
		var index := keys().find(id)
		if index<0 or not ResourceLoader.exists(ATLAS):return null
		var art := AtlasTexture.new()
		art.atlas = load(ATLAS)
		# The HD build doubles the sheet, so the cells follow its real width.
		var k:float=art.atlas.get_width()/float(COLUMNS*SIDE);var at:=cell(index)
		art.region = Rect2(Vector2(at.position)*k,Vector2(at.size)*k)
		art.filter_clip = true
		cache[id] = art
	return cache[id]
