extends RefCounted
## Generate once with tools/envelope/render_research.gd. Never open a
## separate 3D viewport when browsing technologies on a mobile device.
const SOURCE:=preload("res://data/economy.json")
const ATLAS:="res://assets/ui/research_buildings.png"
const SIDE:=144
const COLUMNS:=11
static var items:Array=[]
static var cache:Dictionary={}

static func keys()->Array:
	if items.is_empty():
		items=SOURCE.data.buildings.keys()
		items.sort()
	return items

static func cell(index:int)->Rect2i:
	return Rect2i(index%COLUMNS*SIDE,index/COLUMNS*SIDE,SIDE,SIDE)

static func get_image(kind:String)->AtlasTexture:
	if not cache.has(kind):
		var index:=keys().find(kind)
		if index<0 or not ResourceLoader.exists(ATLAS):return null
		var art:=AtlasTexture.new()
		art.atlas=load(ATLAS)
		art.region=cell(index)
		art.filter_clip=true
		cache[kind]=art
	return cache[kind]
