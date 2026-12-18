extends RefCounted

const SIZES := [Vector2i(132,99), Vector2i(176,132), Vector2i(220,165)]
const PALETTE := ["65baad","db715c","a68adb","e6be55","679de0","99c767","e588b4","e0ddd2"]
const NATIONS := ["Estonia","Finland","Sweden","Norway","Denmark","Latvia"]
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

static func polar_water(color: Color, row: int, rows: int) -> Color:
	var latitude := absf(2.*(row+.5)/rows-1.)
	return color.lerp(Color("c3e3ec"),smoothstep(.80,.97,latitude))

static func map_preview(data: Dictionary,size: Vector2i) -> Image:
	var image:=Image.create(size.x,size.y,false,Image.FORMAT_RGB8)
	var heights: PackedFloat32Array=data.heights
	var moisture: PackedFloat32Array=data.moisture
	var heat: PackedFloat32Array=data.heat
	var deep:=Color("17354a")
	var shallow:=Color("53a5a3")
	var beach:=Color("ddc48b")
	var plain:=Color("a7a96d")
	var forest:=Color("42684b")
	var rock:=Color("827b70")
	var snow:=Color("eae8df")
	for y in size.y:
		for x in size.x:
			var index:=y*size.x+x
			var h:=heights[index]
			var color: Color
			if h<1.0:
				color=deep.lerp(shallow,smoothstep(-13.0,1.0,h))
			elif h<2.1:
				color=beach
			else:
				color=plain.lerp(forest,smoothstep(0.35,0.82,moisture[index]))
				color=color.lerp(rock,smoothstep(15.0,31.0,h))
				color=color.lerp(snow,smoothstep(33.0+heat[index]*12.0,46.0+heat[index]*12.0,h))
				var west:=heights[index-1] if x>0 else h
				var north:=heights[index-size.x] if y>0 else h
				var shade:=clampf((h-(west+north)*0.5)*0.022,-0.23,0.20)
				color=color.darkened(-shade) if shade<0 else color.lightened(shade)
			if data.has("landscapeVersion"):
				if h<1.0: color=polar_water(color,y,size.y)
				elif h<=30. and data.lat[index]>.86: color=snow
				elif h<=30. and heat[index]>.72 and 1.08-moisture[index]*.92>.70: color=color.lerp(Color("dbb773"),.85)
			image.set_pixel(x,y,color)
	return image
