extends RefCounted
## Clothes, armour, hats and unit kits from the Stone Age to the Middle Ages.
##
## data/attire.json      names, slots, fabrics, unit kits, body masks (tools/heritage/attire/catalog.py)
## assets/heritage/attire  one skinned piece per cut and sex, shared 2048 px material sheet
##
## The pieces use the tailor's design format, so orders, prices and saves stay as they were:
## {"era":2,"sex":"male","pieces":{"kuub":{"id":"h_tunic_male","f":{...}}}}
## A designed unit kit is kept in the kit draft under "attire":
## {"pieces":{"torso":{"id":"tunic","c1":"#7a2f28","trim":"diamond"}},"hair":"plait","beard":"full","weapon":"spear_socket",
##  "shield":{"shape":"kite","field":"quarters","c1":"#7a2f28","c2":"#d8c39a","mark":"cross"}}
const DATA=preload("res://data/attire.json")
const DIR:="res://assets/heritage/attire/"
const SHADER=preload("res://scripts/attire.gdshader")
const LAST_ERA:=3
const LOD_BIAS:=.55
## Beyond this distance people wear light copies of the same pieces (about a tenth of the points).
const NEAR:=13.
const PREFIX:="h_"
const LAYERS:={"linen":0,"cotton":0,"wool":1,"twill":1,"felt":2,"knit":2,"velvet":2,"leather":3,"hide":4,"fur":5,"bronze":7,"iron":7,"steel":7,"silver":7,"wood":8,"bone":9,"amber":9,"silk":11,"straw":12,"bast":0}
const METAL:={"bronze":"#b3905a","iron":"#8b9095","steel":"#aab1b6","silver":"#c9ccd0"}
const TRIMS:={"none":0,"band":1,"zigzag":2,"diamond":3,"spiral":4,"fur":0,"stitch":6}
const PATTERNS:={"plain":0,"stripes":1,"vstripes":2,"plaid":3,"checks":4,"herring":5,"diamond":6,"dots":7,"spiral":8,"alt":13,"mail":14,"lamellar":0}
const STITCHES:={"none":0,"running":1,"back":2,"whip":3,"lacing":3,"decor":3,"thong":3}
const BADGES:={"none":0,"cross":1,"chevron":2,"ring":3,"bars":4,"tower":5,"star":6}
## Fields a player may set on a piece; everything else comes from the cut.
const FIELDS:=["c1","c2","c3","t1","t2","trim","pat","scale","badge","badge_c"]
## Set false to dress everybody in the earlier cuts again (docs/WARDROBE.md).
static var enabled:=true
const SHELLS:=["cuirass","lino","hidearmour","coatplates"]
static var materials: Dictionary={}
static var known: Dictionary={}

static func on(era: int) -> bool:return enabled and era<=LAST_ERA
static func is_new(id: String) -> bool:return id.begins_with(PREFIX)
static func base(id: String) -> String:return id.trim_prefix(PREFIX).trim_suffix("_female").trim_suffix("_male")
static func item(id: String) -> Dictionary:return DATA.data.items.get(base(id),{})
static func has_cut(name: String,sex: String) -> bool:return DATA.data.fit.has(name+"_"+sex)

## Adds the cuts to the tailor's catalogue and puts them on the racks of the first four ages.
static func install(catalog: Dictionary,fitted: Dictionary) -> void:
	for key: String in DATA.data.fit:
		var name:=key.trim_suffix("_female").trim_suffix("_male")
		var v: Dictionary=DATA.data.items[name].duplicate()
		v.merge(DATA.data.fit[key],true)
		v.id=PREFIX+key;v.key=name;v.file=v.file
		v.hides_hair=bool(v.get("helm",false)) or v.slot in ["head","coif"] and not v.get("open",false)
		if v.has("rim"):v.hides_hair=false
		v.f=v.f.duplicate()
		if v.has("colors"):v.colors=v.colors.duplicate()
		fitted[v.id]=v;known[v.id]=v
	catalog.tables.materials.merge({"straw":{"name":"Straw","code":5,"eras":[1,2,3]}})
	if not enabled:return
	for rack: String in DATA.data.civil:
		var sex:=rack.get_slice("_",1);var slots: Dictionary={}
		for slot: String in DATA.data.civil[rack]:
			var list: Array=[]
			for name in str(DATA.data.civil[rack][slot]).split(" "):
				if name=="-":list.append({"id":"","name":"—"})
				elif fitted.has(PREFIX+name+"_"+sex):list.append(fitted[PREFIX+name+"_"+sex])
			if not list.is_empty():slots[slot]=list
		catalog.outfits[rack]={"era":int(rack.left(1)),"sex":sex,"slots":slots}

## The successor of a cut named in an older save or an issued clothing lot.
static func successor(era: int,sex: String,id: String) -> Dictionary:
	if is_new(id):return known.get(id,{})
	var name: String=DATA.data.legacy.get(id.trim_suffix("_female").trim_suffix("_male"),"")
	if name.is_empty() and id.length()>2 and id[1]=="_":
		# <era>_<sex>_<slot>_<n>: the same place on the rack.
		var part:=id.split("_")
		var rack: Dictionary=DATA.data.civil.get("%d_%s"%[era,sex],{})
		var slot:=str(part[2]) if part.size()>2 else ""
		if rack.has(slot):
			var list: Array=Array(str(rack[slot]).split(" ")).filter(func(q):return q!="-")
			if not list.is_empty():name=list[posmod(int(part[3]) if part.size()>3 else 0,list.size())]
	if name=="" or not has_cut(name,sex):return {}
	return known.get(PREFIX+name+"_"+sex,{})

## Keep the colours of an old order when its cloth is remade in the new cut.
static func fabric(v: Dictionary,f: Dictionary,same: bool) -> Dictionary:
	var out: Dictionary=v.f.duplicate()
	if same:out.merge(f,true);return out
	if str(out.mat) in ["bronze","iron","steel"]:return out
	for k in ["c1","c2","c3","t1","t2"]:
		if f.has(k) and str(f.get("mat","")) not in ["bronze","iron","steel"]:out[k]=f[k]
	return out

static func put(design: Dictionary,name: String,extra: Dictionary={}) -> void:
	var v: Dictionary=known.get(PREFIX+name+"_"+str(design.sex),{})
	if v.is_empty():return
	var f: Dictionary=v.f.duplicate();f.merge(extra,true)
	design.pieces[str(v.slot) if v.slot!="gambeson" else "gambeson"]={"id":v.id,"f":f}

# ------------------------------------------------------------------ units
static func livery(team: Color) -> Color:
	# A plant dye in the banner's hue.
	var c:=Color.from_hsv(team.h,clampf(team.s*.82,0.,.74),clampf(team.v*.58+.03,.22,.58));return c

static func kit_of(kind: String) -> Array:
	return Array(str(DATA.data.army.get(kind,"")).split(" ",false))

static func military(kind: String,era: int,team: Color,issue: String,grade: String,draft: Dictionary) -> Dictionary:
	var design: Dictionary={"era":era,"sex":"male","pieces":{}}
	var dye:="#"+livery(team).to_html(false);var worn:=.30 if grade=="mobilized" else .06 if grade=="elite" else .16
	var starred: Dictionary={}
	for entry: String in kit_of(kind):
		var name:=entry.trim_suffix("*")
		if entry.ends_with("*"):starred[slot_of(name)]=true
		put(design,name)
	var own: Dictionary=draft.get("attire",{}).get("pieces",{})
	# Choices made in the earlier workshop.
	for field: String in ["head","body"]:
		var old: String=DATA.data.legacy.get(str(draft.get(field,"")),"")
		if old!="" and has_cut(old,"male"):
			if field=="body" and slot_of(old)=="armor":design.pieces.erase("armor")
			put(design,old)
	if issue=="field" and not own.has("head"):
		var plain: String=["hat_band","hat_felt","hat_wool","hat_kettle"][era]
		if not design.pieces.has("head"):put(design,plain)
	if draft.get("cloak",false) and not design.pieces.has("outer"):put(design,["furcape","cloak","cloak","mantle"][era])
	for slot: String in own:
		var choice: Dictionary=own[slot]
		var name:=str(choice.get("id",""))
		if name=="-":design.pieces.erase(slot);continue
		if name!="":
			design.pieces.erase(slot);put(design,name)
		if design.pieces.has(slot):
			for k: String in FIELDS:
				if choice.has(k):design.pieces[slot].f[k]=choice[k]
	# Shell armour is worn over the belt.
	if design.pieces.values().any(func(q):return base(q.id) in SHELLS):design.pieces.erase("belt")
	# One garment on the trunk below the armour.
	if era==3 and own.has("torso") and str(own.torso.get("id",""))!="gambeson" and str(own.torso.get("id",""))!="":design.pieces.erase("gambeson")
	for slot: String in design.pieces:
		var f: Dictionary=design.pieces[slot].f
		var chosen: Dictionary=own.get(slot,{})
		var metal:=str(f.mat) in METAL
		if starred.has(slot) and not chosen.has("c1") and not metal:
			f.c1=dye
			if str(f.pat)=="stripes" and not chosen.has("c2"):f.c2="#"+Color(dye).lightened(.45).to_html(false)
		f.wear=worn
		if issue=="field" and not metal:f.wear=minf(.45,worn+.14)
		if (issue=="dress" or grade=="elite") and slot in ["torso","outer","gambeson"] and not chosen.has("trim"):f.trim="diamond" if era>0 else "zigzag";f.t1="#c39a4e" if era>0 else "#d2b997";f.t2="#5a2a24"
		if metal and str(draft.get("surface",""))=="burnished":f.surface=2
		if metal and str(draft.get("surface",""))=="darkened":f.surface=3
		if era==3 and str(f.mat)=="iron" and grade=="elite":f.c1="#a9b0b6"
	design.tuft=str(draft.get("attire",{}).get("tuft","#"+Color(dye).darkened(.1).to_html(false)))
	return design

static func slot_of(name: String) -> String:
	return str(DATA.data.items.get(name,{}).get("slot",""))

## What the armoury can put in one slot of this unit's kit ("-" leaves it empty).
static func choices(era: int,slot: String) -> Array:
	var out: Array=[]
	for name in str(DATA.data.wear.get(str(era),{}).get(slot,"")).split(" ",false):
		if name=="-" or has_cut(name,"male"):out.append(name)
	return out

static func is_colour(v: Variant) -> bool:
	return v is String and v.length()==7 and v.begins_with("#") and v.substr(1).is_valid_hex_number()

## Keep only what this era's armoury can make; saves and network messages pass through here.
static func clean(era: int,spec: Variant) -> Dictionary:
	if not spec is Dictionary or era>LAST_ERA:return {}
	var out: Dictionary={}
	var pieces: Dictionary={}
	var given: Variant=spec.get("pieces",{})
	if given is Dictionary:
		for slot in DATA.data.wear[str(era)]:
			if not given.has(slot) or not given[slot] is Dictionary:continue
			var row: Dictionary={}
			var id:=str(given[slot].get("id",""))
			if id in choices(era,slot):row.id=id
			for k in ["c1","c2","c3","t1","t2","badge_c"]:
				if is_colour(given[slot].get(k)):row[k]=given[slot][k]
			if str(given[slot].get("trim","")) in TRIMS:row.trim=str(given[slot].trim)
			if str(given[slot].get("pat","")) in PATTERNS and str(given[slot].pat)!="mail":row.pat=str(given[slot].pat)
			if str(given[slot].get("badge","")) in BADGES:row.badge=str(given[slot].badge)
			if given[slot].get("scale") is float or given[slot].get("scale") is int:row.scale=clampf(float(given[slot].scale),.02,.2)
			if not row.is_empty():pieces[slot]=row
	if not pieces.is_empty():out.pieces=pieces
	if is_colour(spec.get("tuft")):out.tuft=spec.tuft
	var hair:=preload("res://scripts/hairdo.gd")
	if str(spec.get("hair","")) in hair.styles("male",era):out.hair=str(spec.hair)
	if str(spec.get("beard","")) in hair.beards(era):out.beard=str(spec.beard)
	var arms:=preload("res://scripts/heritage_arms.gd")
	if arms.offered(era,str(spec.get("weapon",""))):out.weapon=str(spec.weapon)
	var shield:=arms.clean_shield(era,spec.get("shield",{}))
	if not shield.is_empty():out.shield=shield
	return out

## Materials for pieces that differ from the ordinary issue.
static func cost(kind: String,era: int,spec: Dictionary) -> Dictionary:
	var out: Dictionary={};var usual: Dictionary={}
	for entry: String in kit_of(kind):usual[slot_of(entry.trim_suffix("*"))]=entry.trim_suffix("*")
	var rules:=preload("res://scripts/wardrobe_issue.gd")
	for slot: String in spec.get("pieces",{}):
		var row: Dictionary=spec.pieces[slot];var id:=str(row.get("id",""))
		if id!="" and id!="-" and usual.get(slot,"")!=id:
			var stock:=rules.cut_cost(str(DATA.data.items[id].f.mat),era)
			out[stock]=float(out.get(stock,0.))+(1. if slot in ["armor","torso","outer"] else .5)
		if row.has("c1") or row.has("trim"):out.cloth_pigment=float(out.get("cloth_pigment",0.))+.05
	return out

static func work(kind: String,spec: Dictionary) -> float:
	var usual: Array=kit_of(kind).map(func(q):return q.trim_suffix("*"));var t:=0.
	for slot: String in spec.get("pieces",{}):
		var id:=str(spec.pieces[slot].get("id",""))
		if id!="" and id not in usual:t+=4. if slot in ["armor","outer"] else 2.
	return t

# ------------------------------------------------------------------ dressing
## Areas of each piece that lie under the layers above it, as (hem, top, sleeve, boot) in rest-pose metres.
static func covers(pieces: Dictionary) -> Dictionary:
	var out: Dictionary={}
	for id: String in pieces:
		var o:=int(pieces[id].get("order",0));var c:=Vector4(9,0,0,0)
		for other: String in pieces:
			if int(pieces[other].get("order",0))<=o:continue
			var q: Array=pieces[other].get("cover",[9,0,0,0])
			if float(q[1])>0.:c.x=minf(c.x,q[0]);c.y=maxf(c.y,q[1])
			c.z=maxf(c.z,q[2])
			if o<3:c.w=maxf(c.w,q[3])
		out[id]=c
	return out

## Close and middle-distance meshes of one piece on this skeleton, already set to change over.
## They overlap a little: with a margin instead, a camera arriving from afar found people undressed.
static func hang(skeleton: Skeleton3D,file: String,bias: float) -> Array:
	var out: Array=[]
	for mesh: MeshInstance3D in fresh(skeleton,file):
		mesh.lod_bias=bias;mesh.visibility_range_end=NEAR;out.append(mesh)
	for mesh: MeshInstance3D in fresh(skeleton,file.trim_suffix(".glb")+"_lite.glb"):
		mesh.visibility_range_begin=NEAR-1.2;mesh.set_meta("attire_lite",true);out.append(mesh)
	return out

## New nodes on shared meshes. The scene with its own skeleton is opened only once per file.
static var templates: Dictionary={}
static func fresh(skeleton: Skeleton3D,file: String) -> Array:
	if not templates.has(file):
		var found: Array=[]
		if ResourceLoader.exists(DIR+file):
			var scene: Node=(load(DIR+file) as PackedScene).instantiate()
			for node: MeshInstance3D in scene.find_children("*","MeshInstance3D",true,false):found.append([str(node.name),node.mesh,node.skin])
			scene.free()
		else:push_warning("Attire: missing "+file)
		templates[file]=found
	var out: Array=[]
	for part: Array in templates[file]:
		var mesh:=MeshInstance3D.new();mesh.name=part[0];mesh.mesh=part[1];mesh.skin=part[2];skeleton.add_child(mesh);mesh.skeleton=NodePath("..");out.append(mesh)
	return out

static func colour(v: Variant,fallback: String) -> Vector3:
	var c:=Color(str(v)) if str(v).begins_with("#") else Color(fallback);return Vector3(c.r,c.g,c.b)

static func maps(m: ShaderMaterial) -> void:
	m.set_shader_parameter("surface_maps",load(DIR+"attire_surface.webp"))
	m.set_shader_parameter("normal_maps",load(DIR+"attire_normal.webp"))

static func material(f: Dictionary,v: Dictionary,era: int,hide:=Vector4(9,0,0,0),tuft:="#1a1410") -> ShaderMaterial:
	var mat:=str(f.get("mat","wool"))
	var u: Dictionary={
		"uLayer":int(v.get("layer",LAYERS.get(mat,1))) if mat==str(v.get("f",{}).get("mat",mat)) else int(LAYERS.get(mat,1)),
		"uC1":colour(f.get("c1"),"#8a7a62"),"uC2":colour(f.get("c2"),"#5a4632"),"uC3":colour(f.get("c3"),"#c9b48c"),
		"uPat":int(PATTERNS.get(str(f.get("pat","plain")),0)),"uScale":float(f.get("scale",.05)),
		"uTrim":int(TRIMS.get(str(f.get("trim","none")),0)),"uTrimW":clampf(float(f.get("trimW",.028)),.008,.06),
		"uT1":colour(f.get("t1"),"#7a3226"),"uT2":colour(f.get("t2"),"#d8c39a"),
		"uStitch":int(STITCHES.get(str(f.get("stitch","none")),0)),"uStC":colour(f.get("st"),"#d9c8a2"),
		"uWear":float(f.get("wear",.12)),"uFinish":int(f.get("surface",0)),"uHide":hide,"uTuft":colour(tuft if bool(v.get("helm",false)) else "#5a4430","#1a1410"),
		"uBadge":int(BADGES.get(str(f.get("badge","none")),0)),"uBadgeC":colour(f.get("badge_c"),"#d8c39a"),
		"uMetal":colour(f.get("c1") if mat in METAL else METAL["bronze" if era<=1 else "iron" if era==2 else "steel"],"#b98a4a"),
	}
	if mat in METAL and not str(f.get("c1","")).begins_with("#"):u.uC1=colour(METAL[mat],"#888888")
	u.make_read_only()
	if not materials.has(u):
		var m:=ShaderMaterial.new();m.shader=SHADER;maps(m)
		for k in u:m.set_shader_parameter(k,u[k])
		if materials.size()>600:materials.erase(materials.keys()[0])
		materials[u]=m
	return materials[u]

# ------------------------------------------------------------------ townspeople
static func wear(d: Dictionary,options: Dictionary,slot: String,names: Array,roll: int) -> void:
	var name:=str(names[posmod(roll,names.size())])
	if name=="-":d.pieces.erase(slot);return
	for v: Dictionary in options.get(slot,[]):
		if str(v.get("key",""))==name:d.pieces[slot]={"id":v.id,"f":v.f.duplicate(true)};return

## Everyday dress. The same resident keeps the same clothes; weather only adds or removes the outer layer.
static func daily(d: Dictionary,options: Dictionary,pick: int,child: bool,weather: String) -> void:
	var r:=func(what: String) -> int:return posmod(hash([pick,what]),1009)
	var man:=str(d.sex)=="male";var cold:=weather=="cold";var hot:=weather=="hot"
	for slot in ["pea","ule","pell","kael","kaed","saared","seelik","alus"]:d.pieces.erase(slot)
	match int(d.era):
		0:
			var vest: bool=man and not cold and not child and r.call("body")%3==0
			wear(d,options,"kuub",["furvest"] if vest else ["buckskin"],0)
			wear(d,options,"puksid",["loincloth"] if vest and (hot or r.call("legs")%2==0) else ["leggings"],0)
			if not man and not cold and r.call("legs")%2==0:d.pieces.erase("puksid")
			wear(d,options,"jalad",["furboots"] if cold else ["moccasin","moccasin","furboots"],r.call("feet"))
			wear(d,options,"voo",["hidebelt","hidebelt","sash"],r.call("belt"))
			wear(d,options,"kael",["beads","amber","-"],r.call("neck"))
			wear(d,options,"kaed",["-","-","bracers"],r.call("arms"))
			wear(d,options,"pea",["hat_fur"] if cold else ["-","-","-","hat_band"],r.call("head"))
			if cold:wear(d,options,"ule",["furcape"],0)
		1:
			if man:
				wear(d,options,"kuub",["tunic_short"] if cold else ["tunic_short","wrap","tunic_short"],r.call("body"))
				wear(d,options,"puksid",["-"],0)
			elif cold or child or r.call("body")%5<2:wear(d,options,"kuub",["peplos","tunic_short"],r.call("body"))
			else:
				wear(d,options,"kuub",["blouse"],0);wear(d,options,"seelik",["skirt","skirt","cordskirt"],r.call("legs"))
			wear(d,options,"voo",["belt","sash","beltknife"] if man else ["sash","belt"],r.call("belt"))
			wear(d,options,"kael",["-","-","torc","amber"],r.call("neck"));wear(d,options,"kaed",["-","-","armring"],r.call("arms"))
			wear(d,options,"pea",["-","-","hat_felt","hat_phrygian"] if man else ["-","-","hat_cloth"],r.call("head"))
			if cold or r.call("outer")%6==0 and not hot:wear(d,options,"ule",["cloak"] if man else ["shawl","cloak"],r.call("outer"))
		2:
			wear(d,options,"alus",["shirt"] if cold else ["-","shirt"],r.call("shirt"))
			wear(d,options,"kuub",["tunic"] if man else ["peplos","tunic"],r.call("body"))
			if not man and str(d.pieces.kuub.id).contains("peplos"):wear(d,options,"alus",["shirt"],0)
			if man:wear(d,options,"saared",["wraps","-"],0 if cold else r.call("wraps"))
			wear(d,options,"jalad",["shoes","shoes","boots"],r.call("feet"))
			if d.pieces.has("jalad") and str(d.pieces.jalad.id).contains("boots"):d.pieces.erase("saared")
			wear(d,options,"voo",["belt","beltknife","sash"],r.call("belt"))
			wear(d,options,"kael",["-","-","torc","amber"],r.call("neck"));wear(d,options,"kaed",["-","-","-","armring"],r.call("arms"))
			if man:wear(d,options,"pea",["hat_wool","hat_hood"] if cold else ["hat_straw","-"] if hot else ["-","-","-","hat_wool","hat_hood"],r.call("head"))
			else:wear(d,options,"pea",["hat_veil","hat_cloth"] if cold else ["-","-","hat_veil","hat_cloth"],r.call("head"))
			if cold or r.call("outer")%5==0 and not hot:wear(d,options,"ule",["cloak"] if man else ["shawl","cloak"],r.call("outer"))
		3:
			wear(d,options,"alus",["shirt"],0)
			if man:
				wear(d,options,"kuub",["tunic"] if child else ["cote","tunic","tunic","cote","robe"],r.call("body"))
				wear(d,options,"pea",["hat_hood"] if cold else ["hat_straw","hat_coif","-"] if hot else ["-","hat_coif","hat_hood","-"],r.call("head"))
			else:
				wear(d,options,"kuub",["kirtle"],0)
				wear(d,options,"pea",["-"] if child else ["hat_veil","hat_cloth","-","hat_veil","hat_hood"],r.call("head"))
				wear(d,options,"pell",["-","-","-","linenapron"],r.call("apron"))
			wear(d,options,"jalad",["boots"] if cold else ["shoes","shoes","boots"],r.call("feet"))
			wear(d,options,"voo",["belt","beltknife","sash"] if man else ["belt","sash"],r.call("belt"))
			if cold or r.call("outer")%7==0 and not hot:wear(d,options,"ule",["mantle"] if man else ["mantle","shawl"],r.call("outer"))
	if child:
		for slot in ["kael","kaed"]:d.pieces.erase(slot)

const BANDS:=[["#7a3226","#d8c39a"],["#2f4a68","#d8c39a"],["#c39a4e","#5a2a24"],["#59402c","#d0b070"],["#4c6138","#e0cda0"]]
## Dyes and undyed wools of this resident; a piece keeps the palette of its own cut.
static func dye_all(d: Dictionary,pick: int) -> void:
	for slot: String in d.pieces:
		var v:=successor(int(d.era),str(d.sex),str(d.pieces[slot].id))
		var f: Dictionary=d.pieces[slot].f
		if v.has("colors"):f.c1=v.colors[posmod(hash([pick,slot,"dye"]),v.colors.size())]
		var row: Array=BANDS[posmod(hash([pick,"band"]),BANDS.size())]
		if str(f.get("trim","none")) not in ["none","stitch"] and int(d.era)>0:f.t1=row[0];f.t2=row[1]
		if posmod(hash([pick,slot,"plain"]),5)<2 and slot in ["kuub","ule"] and int(d.era)>0:f.trim="band" if posmod(hash([pick,slot]),2)==0 else "none"
		if slot=="kuub" and int(d.era) in [1,2] and posmod(hash([pick,"weave"]),6)==0:f.pat="stripes";f.c2="#"+Color(str(f.c1)).darkened(.3).to_html(false);f.c3=f.c1;f.scale=.09
		f.wear=.08+.03*posmod(hash([pick,slot,"wear"]),9)
