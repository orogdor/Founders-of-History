extends RefCounted

const SIZES := [Vector2i(132,99), Vector2i(176,132), Vector2i(220,165)]
const PALETTE := ["65baad","db715c","a68adb","e6be55","679de0","99c767","e588b4","e0ddd2"]
const NATIONS := ["Eesti","Soome","Rootsi","Norra","Taani","Läti"]
static var colors: Array = PALETTE.duplicate()

static func tint(team: int) -> Color:
	return Color(str(colors[clampi(team,0,colors.size()-1)]))

static func set_colors(selection: Array) -> void:
	colors = PALETTE.duplicate()
	for team in mini(selection.size(),6):
		if selection[team] in PALETTE:
			colors[team] = selection[team]

# Sample the same seeded world at the requested campaign resolution.
static func resize_world(data: Dictionary, size: Vector2i) -> void:
	var original: Vector2i = SIZES.back()
	if size == original:
		return
	for key in ["heights","moisture","lat","heat"]:
		var source: PackedFloat32Array = data[key]
		var result := PackedFloat32Array()
		result.resize(size.x * size.y)
		for r in size.y:
			var source_row := floori((r+0.5)*original.y/size.y)*original.x
			for c in size.x:
				result[r*size.x+c] = source[source_row+floori((c+0.5)*original.x/size.x)]
		data[key] = result
	var preferred: Array = []
	for p in data.starts:
		preferred.append({"c":floori(float(p.c)*size.x/original.x),"r":floori(float(p.r)*size.y/original.y)})
	data.starts = preferred
