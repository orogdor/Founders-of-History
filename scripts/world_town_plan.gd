extends RefCounted
## Paints the ground of one town (streets, yards, fields, squares) from the same
## saved plan as the detail map. `describe` reads the game on the main thread;
## `paint` only touches its own image and can run on a worker.

const SIZE:=512
const SPAN:=256.0 # metres across the picture
const PX:=SIZE/SPAN
const Layout=preload("res://scripts/world_city_layout.gd")
const Origin=preload("res://scripts/house_plan_collision.gd")
const Geometry=preload("res://scripts/house_plan_geometry.gd")
const Navigation=preload("res://scripts/local_navigation.gd")

const EARTH:=Color("8f7350")
const TRODDEN:=Color("93875a")
const STREET:=Color("b79a6c")
const COBBLE:=Color("a39a88")
const FURROWS:=[[Color("8a6a3c"),Color("6f5230")],[Color("a8a04a"),Color("83873c")],[Color("c4a850"),Color("a58a3d")],[Color("7d8f43"),Color("5f7536")]]

static func blank() -> Image:
	var image:=Image.create(SIZE,SIZE,false,Image.FORMAT_RGBA8)
	image.fill(Color(EARTH,0.0));image.generate_mipmaps()
	return image

static func at(x: float,z: float) -> Vector2:
	return Vector2(x,z)*PX+Vector2.ONE*SIZE*.5

static func describe(buildings: Array,world: Dictionary,bounds: Rect2i,age: int,kind: String,now: float) -> Dictionary:
	var out:={"age":age,"discs":[],"areas":[],"lanes":[],"squares":[]}
	var curtain:=PackedVector2Array()
	for b:Dictionary in buildings:
		if b.get("virtual",false) or float(b.get("hp",0))<=0:continue
		var type:=str(b.type)
		if type in ["road","bridge"]:continue
		var p:=Vector2(b.x,b.z);var angle:=float(b.get("buildingRotationV228",0.0))
		if type=="field":
			var half:=Vector2(float(b.get("width",16)),float(b.get("depth",16)))*.5
			var ring:=PackedVector2Array()
			for corner in [Vector2(-1,-1),Vector2(1,-1),Vector2(1,1),Vector2(-1,1)]:ring.append(at_turned(p,corner*half,angle))
			out.areas.append({"ring":ring,"kind":"field","tone":posmod(hash([roundi(p.x),roundi(p.y)]),FURROWS.size()),"angle":-angle,"ready":b.get("ready",false)})
			continue
		if type in Layout.FortProfile.WALLS:
			curtain.append(at(p.x,p.y))
			out.discs.append([at(p.x,p.y),4.6,TRODDEN,.34]);continue
		var size:=Layout.map_size(type,age)
		out.discs.append([at(p.x,p.y),size*1.55+3.0,TRODDEN,.50])
		out.discs.append([at(p.x,p.y),size*.86+1.2,EARTH,.62])
		if type in ["hall","market","townhall","forum"]:out.squares.append([at(p.x,p.y),9.0 if age<2 else 11.5])
		elif type in ["quarry","claypit","coppermine","tinmine","ironmine","lumber"]:out.discs.append([at(p.x,p.y),size*1.1,Color("84766a") if type!="lumber" else Color("a08a5c"),.7])
		var design:Dictionary=b.get("houseDesignV354",{})
		if type=="house" and design.get("yard",[]).size()>=3:
			var ring:=PackedVector2Array();var pivot:=Origin.origin(design);var scale:=Geometry.PX_PER_M
			var center:=Vector2.ZERO
			for corner in design.yard:
				var local:=(Vector2(corner.x,corner.y)-pivot)/scale
				center+=local
				ring.append(at_turned(p,local,angle))
			out.areas.append({"ring":ring,"kind":"yard","tone":posmod(hash([roundi(p.x),roundi(p.y),7]),3),"angle":-angle,"ready":b.get("ready",false)})
	if curtain.size()>=8:out.court=Geometry2D.convex_hull(curtain)
	if bounds.size.x>0:
		for key in world.get("heat",{}):
			var id:=int(float(key));var strength:=float(world.heat[key])
			var worn:=Navigation.decay_road_strength(strength,maxf(0.0,now-float(world.get("heatLast",{}).get(key,now))))
			if worn<6.0:continue
			var x:=id%bounds.size.x+bounds.position.x;var z:=floori(float(id)/bounds.size.x)+bounds.position.y
			out.lanes.append([at(x,z),1.0 if worn<30.0 else 1.55 if worn<64.0 else 2.1])
	elif kind=="village":
		# Discovered villages have no saved footfall: every door leads to the green.
		for b:Dictionary in buildings:
			if b.type in Layout.FortProfile.WALLS:continue
			var from:=Vector2(b.x,b.z);var steps:=maxi(1,ceili(from.length()/1.2))
			for i in steps+1:
				var t:=float(i)/steps
				var bend:=from.orthogonal().normalized()*sin(t*PI)*from.length()*.09
				out.lanes.append([at((from*t+bend).x,(from*t+bend).y),1.7])
	return out

static func at_turned(p: Vector2,local: Vector2,angle: float) -> Vector2:
	# Godot turns a building counterclockwise seen from above (x right, z down).
	var turned:=local.rotated(-angle)
	return at(p.x+turned.x,p.y+turned.y)

static func brush(cache: Dictionary,radius: float,color: Color,strength: float,soft: float) -> Image:
	var key:=[roundi(radius*2.0),color,strength,soft]
	if cache.has(key):return cache[key]
	var half:=ceili(radius)+1;var image:=Image.create(half*2+1,half*2+1,false,Image.FORMAT_RGBA8)
	for y in half*2+1:
		for x in half*2+1:
			var d:=Vector2(x-half,y-half).length()
			image.set_pixel(x,y,Color(color,strength*(1.0-smoothstep(radius*(1.0-soft),radius,d))))
	cache[key]=image;return image

static func stamp(image: Image,mark: Image,p: Vector2) -> void:
	image.blend_rect(mark,Rect2i(Vector2i.ZERO,mark.get_size()),Vector2i(p.round())-mark.get_size()/2)

static func paint(plan: Dictionary) -> Image:
	var image:=Image.create(SIZE,SIZE,false,Image.FORMAT_RGBA8);image.fill(Color(EARTH,0.0))
	var cache:Dictionary={}
	if plan.has("court"):fill_court(image,plan.court)
	for disc in plan.discs:stamp(image,brush(cache,disc[1]*PX,disc[2],disc[3],.78),disc[0])
	for area:Dictionary in plan.areas:fill_area(image,area)
	var street:=STREET if int(plan.age)<2 else STREET.lerp(COBBLE,.55) if int(plan.age)==2 else COBBLE
	for lane in plan.lanes:stamp(image,brush(cache,(lane[1]+1.1)*PX,EARTH.darkened(.12),.20,.7),lane[0])
	for square in plan.squares:
		stamp(image,brush(cache,square[1]*PX,street,.92,.32),square[0])
	for lane in plan.lanes:stamp(image,brush(cache,lane[1]*PX,street,.62,.55),lane[0])
	image.generate_mipmaps()
	return image

## Ground inside a curtain wall is trodden and built up, not open meadow.
static func fill_court(image: Image,ring: PackedVector2Array) -> void:
	var low:=ring[0];var high:=ring[0]
	for p in ring:low=low.min(p);high=high.max(p)
	for y in range(maxi(0,int(low.y)),mini(SIZE,int(high.y)+1)):
		var left:=INF;var right:=-INF
		for i in ring.size():
			var a:=ring[i];var b:=ring[(i+1)%ring.size()]
			if (a.y<=y+.5)!=(b.y<=y+.5):
				var x:=a.x+(y+.5-a.y)*(b.x-a.x)/(b.y-a.y);left=minf(left,x);right=maxf(right,x)
		if left<right:image.fill_rect(Rect2i(roundi(left),y,maxi(1,roundi(right-left)),1),Color(TRODDEN.lerp(EARTH,.28),.58))

## Coverage above .86 marks streets and squares: there the lamps burn at night.
static func fill_area(image: Image,area: Dictionary) -> void:
	var ring:PackedVector2Array=area.ring
	var low:=ring[0];var high:=ring[0]
	for p in ring:low=low.min(p);high=high.max(p)
	low=low.floor().max(Vector2.ZERO);high=high.ceil().min(Vector2.ONE*(SIZE-1))
	var field:bool=area.kind=="field";var tones:Array=FURROWS[int(area.tone)%FURROWS.size()]
	var axis:=Vector2.from_angle(float(area.angle));var width:=float(high.x-low.x)
	if width<=0:return
	for y in range(int(low.y),int(high.y)+1):
		# Scanline crossings keep this linear in the outline, not in the pixels.
		var cuts:=PackedFloat32Array();var line:=y+.5
		for i in ring.size():
			var a:=ring[i];var b:=ring[(i+1)%ring.size()]
			if (a.y<=line)!=(b.y<=line):cuts.append(a.x+(line-a.y)*(b.x-a.x)/(b.y-a.y))
		cuts.sort()
		for pair in range(0,cuts.size()-1,2):
			var first:=maxi(0,ceili(cuts[pair]));var last:=mini(SIZE-1,floori(cuts[pair+1]))
			for x in range(first,last+1):
				var under:=image.get_pixel(x,y);var color:Color;var cover:=.80
				if field:
					var row:=axis.dot(Vector2(x,y))*.5
					color=tones[0].lerp(tones[1],.5+.5*sin(row*PI))
					if not area.ready:color=EARTH
					if x-first<2 or last-x<2:color=color.darkened(.25)
				else:
					var row:=axis.dot(Vector2(x,y))*.62
					if int(area.tone)==0:color=Color("7d8a4a").lerp(Color("6b5a38"),.5+.5*sin(row*PI))
					elif int(area.tone)==1:color=Color("a08a5e")
					else:color=Color("87904f")
					if x-first<1 or last-x<1:color=color.darkened(.38)
					cover=.84
				image.set_pixel(x,y,Color(under.lerp(color,cover),maxf(under.a,cover)))
