extends RefCounted
## Generate once with tools/envelope/render_research.gd. Never open a
## separate 3D viewport when browsing technologies on a mobile device.
## The sheet keeps the order of the buildings it was drawn with (SHEET), so a building
## added later has no picture yet, but never takes the picture of another one.
const SOURCE:=preload("res://data/economy.json")
const SHEET:=preload("res://data/research_building_sheet.json")
const ATLAS:="res://assets/ui/research_buildings.webp"
const SIDE:=192
const COLUMNS:=11
static var items:Array=[]
static var cache:Dictionary={}

## Every building of the game, in the order in which the next sheet will be drawn.
static func keys()->Array:
	if items.is_empty():
		items=SOURCE.data.buildings.keys()
		items.sort()
	return items

static func cell(index:int)->Rect2i:
	return Rect2i(index%COLUMNS*SIDE,index/COLUMNS*SIDE,SIDE,SIDE)

static func get_image(kind:String)->AtlasTexture:
	if not cache.has(kind):
		var index:int=SHEET.data.find(kind)
		if index<0 or not ResourceLoader.exists(ATLAS):return null
		var art:=AtlasTexture.new()
		art.atlas=load(ATLAS)
		var k:float=art.atlas.get_width()/float(COLUMNS*SIDE);var at:=cell(index)
		art.region=Rect2(Vector2(at.position)*k,Vector2(at.size)*k)
		art.filter_clip=true
		cache[kind]=art
	return cache[kind]
