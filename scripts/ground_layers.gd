extends RefCounted
## Modelled ground and paving shared by the terrain, roads and yards.
## Written by tools/heritage/bake_ground.py; order as in ground_layers.gdshaderinc.
const LAYERS:=["meadow","litter","earth","gravel","basalt","setts"]
const MAPS:={
	"ground_colour":preload("res://assets/heritage/ground/ground_colour.webp"),
	"ground_shape":preload("res://assets/heritage/ground/ground_shape.webp"),
}
const CENTRES:=preload("res://assets/heritage/ground/stone_centres.png")
const Notes:=preload("res://assets/heritage/ground/ground.json")

static func bind(material:ShaderMaterial)->void:
	for key:String in MAPS:material.set_shader_parameter(key,MAPS[key])
