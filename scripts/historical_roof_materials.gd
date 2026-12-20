extends RefCounted
## Matched pigment and linear height pairs. The shared painted surface shader
## derives the relief in view space and handles wetness, snow and distance fade.
const Paint = preload("res://scripts/painted_building_materials.gd")
const Finishes = preload("res://scripts/envelope_finishes.gd")
const CERAMIC := {
	"romanTile":[preload("res://assets/domestic/roofs/tegula.png"),preload("res://assets/domestic/roofs/tegula_height.png"),.076],
	"tile":[preload("res://assets/domestic/roofs/plain_tile.png"),preload("res://assets/domestic/roofs/plain_tile_height.png"),.024],
}
# Width along the eave and distance UP the slope in fitted metres per repeat.
const SIZE := {
	"earth":Vector2(2.4,2.4),"reed":Vector2(1.86,1.76),"thatch":Vector2(1.86,1.76),
	"roofplank":Vector2(2.13,3.8),"plank":Vector2(2.13,3.8),"romanTile":Vector2(2.88,3.06),
	"tile":Vector2(1.95,1.8),"shingle":Vector2(1.58,1.64),"norseShingle":Vector2(1.69,1.68),
	"slate":Vector2(1.72,1.68)
}
const OXIDES := ["fffaf0","eed2ba","ffdcb7","fde4d5","eddfcd","fff0e4","f6cfb2","ffd4c0"]
static var cache := {}

static func surface(cover:String,variant:int) -> ShaderMaterial:
	var i:=posmod(variant,Paint.VARIANTS)
	var key:=cover+str(i)
	if cache.has(key):return cache[key]
	var source:=StandardMaterial3D.new()
	source.albedo_color=Color(Finishes.HUES[i])
	source.roughness=.91
	if cover in CERAMIC:
		source.albedo_texture=CERAMIC[cover][0]
		source.heightmap_texture=CERAMIC[cover][1]
		source.set_meta("painted_depth",CERAMIC[cover][2])
		source.albedo_color=Color(OXIDES[i])*Color("bfcedc")
		source.roughness=.79
	elif cover in ["reed","thatch"]:
		source.albedo_texture=preload("res://assets/domestic/roofs/combed_reed.png")
		source.heightmap_texture=preload("res://assets/domestic/roofs/combed_reed_height.png")
		source.albedo_color=Color(Finishes.HUES[i])*Color("bdcde1")
		source.set_meta("painted_depth",.031)
	else:
		source=Finishes.pigment(Finishes.COVERS[cover],i)
		if cover=="earth":
			source=source.duplicate()
			source.albedo_color=Color("c4d6eb")*Color(Finishes.HUES[i])
	source.set_meta("painted_roof",true)
	var relief:=Paint.relief_material(source)
	cache[key]=relief
	return relief

static func density(p:Dictionary) -> Vector2:
	var scale:=preload("res://scripts/historical_roof_profiles.gd").scale_of(p)
	return Vector2.ONE*scale/SIZE[p.roofMat]

static func screen(variant:int) -> ShaderMaterial:
	var i:=posmod(variant,Paint.VARIANTS)
	var key:="screen"+str(i)
	if cache.has(key):return cache[key]
	var source:=StandardMaterial3D.new()
	source.albedo_texture=preload("res://assets/domestic/roofs/palm_mat.png")
	source.heightmap_texture=preload("res://assets/domestic/roofs/palm_mat_height.png")
	source.set_meta("painted_depth",.012)
	source.set_meta("painted_roof",true)
	source.roughness=.92
	source.albedo_color=Color("dfd9cf")*Color(Finishes.HUES[i])
	cache[key]=Paint.relief_material(source)
	return cache[key]
