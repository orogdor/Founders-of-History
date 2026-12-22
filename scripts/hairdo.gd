extends RefCounted
## Hair and beards of the first four ages, grown lock by lock (tools/heritage/attire/hair.py).
const Attire=preload("res://scripts/attire.gd")
const NAMES:={"cropped":"Cropped","rough":"Rough cut","loose":"Loose","shoulder":"Combed back to the shoulders","swept":"Limed and swept back","matted":"Matted locks","bowl":"Bowl cut","page":"Page cut","tonsure":"Tonsure","wavy":"Wavy","tail":"Tied back","suebian":"Side knot","plaits":"Two plaits","halfplaits":"Loose with side plaits","crownbraid":"Braided crown","longbraid":"Long braid","bun":"Pinned knot","earcoils":"Coiled braids"}
const BEARDS:={"none":"Clean-shaven","short":"Short beard","full":"Full beard","long":"Long beard","plait":"Plaited beard","moustache":"Drooping moustache","chin":"Chin beard"}
const BY_ERA:={
	"male":[["loose","matted","rough","tail","halfplaits"],["shoulder","bowl","cropped","tail","wavy"],["suebian","swept","plaits","cropped","wavy","halfplaits"],["page","bowl","cropped","wavy","tonsure"]],
	"female":[["loose","matted","plaits","halfplaits","tail"],["halfplaits","longbraid","bun","crownbraid","loose"],["plaits","longbraid","crownbraid","bun","wavy"],["earcoils","crownbraid","longbraid","wavy","bun"]]}
const BEARDS_BY_ERA:=[["full","long","full","short"],["short","full","moustache","chin"],["moustache","full","plait","long"],["short","chin","full","moustache"]]
static var materials: Dictionary={}

static func styles(sex: String,era: int) -> Array:return BY_ERA[sex][era] if era>=0 and era<=3 else []
static func beards(era: int) -> Array:return ["none"]+unique(BEARDS_BY_ERA[era]) if era>=0 and era<=3 else []
static func unique(list: Array) -> Array:
	var out: Array=[]
	for v in list:
		if v not in out:out.append(v)
	return out

## What this person wears: the choice in a unit's design, otherwise one of the era's customs.
static func pick(app: Dictionary,era: int,design: Dictionary={}) -> Array:
	var sex:=str(app.sex);var list:=styles(sex,era);var n:=posmod(hash([int(app.pick),"cut"]),97)
	var hair: String=str(list[n%list.size()])
	# A shaved crown belongs to very few.
	if hair=="tonsure" and n%4!=0:hair="cropped"
	if bool(app.get("child",false)):hair=["rough","bowl","cropped","bowl"][era] if sex=="male" else ["loose","plaits","plaits","longbraid"][era]
	if str(design.get("hair","")) in list:hair=str(design.hair)
	var beard:=""
	if sex=="male" and not bool(app.get("child",false)):
		if posmod(hash([int(app.pick),"whiskers"]),100)<[82,58,74,46][era]:beard=str(BEARDS_BY_ERA[era][posmod(hash([int(app.pick),"beard"]),4)])
		if str(design.get("beard","")) in beards(era):beard=str(design.beard) if design.beard!="none" else ""
	return [hair,beard]

static func material(hair: String,rim:=9.) -> ShaderMaterial:
	var key:="%s:%.3f"%[hair,rim]
	if not materials.has(key):
		var m:=ShaderMaterial.new();m.shader=Attire.SHADER;Attire.maps(m);var c:=Color(hair)
		m.set_shader_parameter("uC1",Vector3(c.r,c.g,c.b));m.set_shader_parameter("uLayer",14);m.set_shader_parameter("uWear",0.);m.set_shader_parameter("uMud",0.);m.set_shader_parameter("uStrap",Vector3(.25,.14,.08))
		if rim<9.:m.set_shader_parameter("uHide",Vector4(rim,9.,0.,0.))
		materials[key]=m
	return materials[key]
