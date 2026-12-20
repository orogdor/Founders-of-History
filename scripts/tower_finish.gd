extends RefCounted
## Byte colours and material channels from tools/build_period_walls.py.
## A tower shares the curtain shader, including rain, snow, relief and washes.
const Curtains=preload("res://scripts/period_walls.gd")
const ROCK=0
const BEAM=1
const POST=2
const BOARD=3
const CLAY=4
const SOIL=5
const LIME=6
const METAL=7
const CORD=8
const STONE=["b3a389","b3a389","c6ba9e","a49987","c6ba9e","99583f","ada99c"]
const SIZES=[Vector2(1.34,.83),Vector2(1.34,.83),Vector2(.48,.24),Vector2(.74,.35),Vector2(.62,.32),Vector2(.29,.14),Vector2(1.46,.82)]
static var colours:Dictionary={}

static func pigment(hex:String,channel:int)->Color:
	var c:=Color(hex)
	c.a=channel/255.
	return c

static func paint(era:int,strong:=false)->Dictionary:
	var key:=Vector2i(era,int(strong))
	if colours.has(key):return colours[key]
	var brick:=era==5 or (era==4 and strong)
	var field:=pigment("99583f" if brick else STONE[era],CLAY if brick else LIME if era==6 else ROCK)
	# Indices follow the existing fortification MeshBuilder material slots.
	var result:={
		0:field,1:pigment("965c37",POST),2:pigment("816343",SOIL),
		3:pigment("d8c8a9" if era<5 else "ada99c",LIME if era>=5 else ROCK),
		4:pigment("464344",METAL),5:pigment("573721",BEAM),
		6:pigment("c6ba9e" if era<5 else "ada99c",ROCK if era<5 else LIME),
		7:pigment("716455" if era<5 else "554e43",ROCK),9:pigment("c49b62",CORD),
		11:pigment("875338",POST),16:pigment("b55535",CLAY),17:pigment("a49987",ROCK),
		18:pigment("72432a",BEAM),19:pigment("aa7849",BOARD),20:pigment("777168",ROCK),
		21:pigment("737c7c",METAL),22:pigment("99583f",CLAY)
	}
	colours[key]=result
	return result

static func material(era:int,wood:bool,finish:int,detail:bool)->ShaderMaterial:
	var id:=Curtains.design("palisade" if wood else "stonewall",era,1)
	return Curtains.material(id,finish,not detail)

# The two staged Blender towers still use their original, separately
# modelled foundations, ladder, bindings and canopy. Translate their atlas
# cells once per mesh instead of recolouring every instance of the tower.
static func early_mesh(arrays:Array,wood:bool)->void:
	var cells:=[pigment("965c37",POST),pigment("aa7849",BOARD),pigment("72432a",BEAM),
		pigment("c49b62",CORD),pigment("b3a389",ROCK),pigment("a49987",ROCK),
		pigment("d8c8a9",ROCK),pigment("ab9073",ROCK),pigment("204561",BOARD),
		pigment("b55535",CLAY),pigment("347068",BOARD),pigment("e1c98a",CORD),
		pigment("c38b52",CORD),pigment("737343",SOIL),pigment("464344",METAL),pigment("ffc456",CLAY)]
	var uv:PackedVector2Array=arrays[Mesh.ARRAY_TEX_UV]
	var vertices:PackedVector3Array=arrays[Mesh.ARRAY_VERTEX]
	var colors:=PackedColorArray()
	colors.resize(vertices.size())
	for i in vertices.size():
		var tile:=(3-clampi(floori(uv[i].y*4.),0,3))*4+clampi(floori(uv[i].x*4.),0,3)
		var c:Color=cells[tile]
		var point:=vertices[i]
		var gain:=.91+.14*fposmod(sin(floorf(point.y*(3. if wood else 1.24))+floorf(point.x+point.z)*17.3)*432.4,1.)
		colors[i]=Color(c.r*gain,c.g*gain,c.b*gain,c.a)
	arrays[Mesh.ARRAY_COLOR]=colors
