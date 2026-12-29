extends RefCounted
## Orcs, goblins and trolls as people of flesh and cloth: our own bodies, clothes, hair and movements.
##
## assets/mythic/people/<kind>_body.glb   skin, teeth, eyes on the 65 joints of the game's human figure
## Made by tools/mythic_assets (bodies.py, dress.py, moves.gd). Looks only; strength, size of camps and saves stay.
const Attire=preload("res://scripts/attire.gd")
const Armoury=preload("res://scripts/heritage_arms.gd")
const DIR:="res://assets/mythic/people/"
const SKIN=preload("res://scripts/folk_skin.gdshader")
const EYE=preload("res://scripts/folk_eye.gdshader")
const RELIEF:={"FolkBody":"res://assets/people/hc/base/base_male_skin_normal.png","FolkHead":"res://assets/people/textures/skin_man_normal.png"}
const TONE:={"FolkBody":"res://assets/people/hc/base/base_male_skin_basecolor.jpg","FolkHead":"res://assets/people/textures/skin_man_albedo.png"}
## Skin: main, shade, underside, thin skin; eyes: iris.
## The women of the orcs have a body and a wardrobe of their own; the small and the great peoples share one.
const WOMEN:={"orc":["woman","elder","girl","shieldmaid","huntress","wife","seeress"]}
const RELIEF_F:={"FolkBody":"res://assets/people/hc/base/base_female_skin_normal.png","FolkHead":"res://assets/people/textures/skin_woman_normal.png"}
const TONE_F:={"FolkBody":"res://assets/people/hc/base/base_female_skin_basecolor.jpg","FolkHead":"res://assets/people/textures/skin_woman_albedo.png"}
static func is_woman(kind: String,rank: String) -> bool:return rank in WOMEN.get(kind,[]) and ResourceLoader.exists(DIR+kind+"woman_body.glb")
## Women take every part in a camp; gear and duties go by the rank, only the figure and the clothes differ.
const SISTER:={"orc":{"warrior":["shieldmaid",3],"hunter":["huntress",2],"hand":["wife",2],"shaman":["seeress",2]},"goblin":{"hand":["woman",2]}}
static func look_of(kind: String,rank: String,seed_: int) -> String:
	var row: Array=SISTER.get(kind,{}).get(rank,[]);if row.is_empty() or roll(seed_,"sister",int(row[1]))!=0:return rank
	return str(row[0]) if kind!="orc" or is_woman(kind,str(row[0])) else rank
static func figure(kind: String,rank: String) -> String:return kind+("woman" if is_woman(kind,rank) else "")
const HIDES:={
	"orc":[["#76893f","#465a26","#a9a766","#8c4634","#d98f1c"],["#84904c","#525f31","#b2ab72","#92503f","#cf6a1a"],["#5e7d4b","#365031","#8fa071","#7c4240","#e0aa24"],["#93914f","#5f5b30","#bdb27a","#9c5640","#c4481a"],["#6c7f60","#42543f","#9ba587","#7f4a46","#d8b83a"]],
	"goblin":[["#93a546","#5c6e2c","#c4c17c","#b8664a","#ecbc1e"],["#a59e4e","#6b622e","#cbc088","#bd6c4c","#e4951c"],["#74935f","#46603a","#aabb8c","#a86250","#e0da3a"],["#aab052","#6e7332","#cdca94","#c07256","#ea841a"],["#7f966e","#52664a","#b3bd9a","#ab6858","#c4de3a"]],
	"troll":[["#7d7b68","#4a493d","#a5a088","#8c6656","#c4b04a"],["#6e7666","#424838","#99a088","#83604f","#b4bc4e"],["#8c7d66","#55493a","#b2a386","#966852","#cc963a"],["#6b7176","#3f4448","#969ba0","#7d625e","#a9bcbc"],["#868266","#524f38","#aca686","#91694f","#d0c056"]],
}
static var cloths: Dictionary={}
static func has(kind: String) -> bool:return ResourceLoader.exists(DIR+kind+"_body.glb")
static func lin(hex: String) -> Vector3:
	var c:=Color(hex).srgb_to_linear();return Vector3(c.r,c.g,c.b)
static func skin(kind: String,part: String,variant: int,paint: Dictionary={},woman:=false) -> ShaderMaterial:
	var key:="%s:%s:%d:%s:%s"%[kind,part,variant,paint,woman]
	if cloths.has(key):return cloths[key]
	var tones: Array=HIDES[kind][posmod(variant,HIDES[kind].size())];var m:=ShaderMaterial.new()
	if part=="FolkEye":
		m.shader=EYE;m.set_shader_parameter("uIris",lin(tones[4])*1.25);m.set_shader_parameter("uSlit",1. if kind=="goblin" else 0.);m.set_shader_parameter("uSize",.70 if kind=="goblin" else .58)
	else:
		m.shader=SKIN;Attire.maps(m);m.set_shader_parameter("relief_map",load((RELIEF_F if woman else RELIEF)[part]));m.set_shader_parameter("tone_map",load((TONE_F if woman else TONE)[part]));m.set_shader_parameter("paint_map",load(DIR+("folk_body_paint.png" if part=="FolkBody" else "folk_head_paint.png")))
		m.set_shader_parameter("uSkin",lin(tones[0]));m.set_shader_parameter("uShade",lin(tones[1]));m.set_shader_parameter("uPale",lin(tones[2]));m.set_shader_parameter("uRed",lin(tones[3]))
		m.set_shader_parameter("uTone",1.9 if part=="FolkBody" else 1.75);m.set_shader_parameter("uGrain",{"orc":15.,"goblin":11.,"troll":20.}[kind]);m.set_shader_parameter("uLayer",{"orc":3,"goblin":3,"troll":13}[kind])
		m.set_shader_parameter("uRelief",{"orc":1.25,"goblin":1.,"troll":1.05}[kind] if part=="FolkBody" else .8);m.set_shader_parameter("uMoss",.9 if kind=="troll" else 0.);m.set_shader_parameter("uRough",1.15 if kind=="troll" else 1.)
		m.set_shader_parameter("uPaint",lin(str(paint.get("color","#7c2c20"))));var marks: Array=paint.get("marks",[0.,0.,0.,0.]);m.set_shader_parameter("uMarks",Vector4(marks[0],marks[1],marks[2],marks[3]))
	cloths[key]=m;return m
static func horn(kind: String) -> StandardMaterial3D:
	var key:="horn"+kind
	if not cloths.has(key):
		var m:=StandardMaterial3D.new();m.vertex_color_use_as_albedo=false;m.albedo_color=Color({"orc":"#cdbf94","goblin":"#b9a878","troll":"#a39468"}[kind]);m.roughness=.42;cloths[key]=m
	return cloths[key]
static func paint_body(root: Node,kind: String,variant: int,paint: Dictionary={},woman:=false) -> void:
	for mesh: MeshInstance3D in root.find_children("*","MeshInstance3D",true,false):
		for i in mesh.mesh.get_surface_count():
			var part:=str(mesh.mesh.surface_get_material(i).resource_name) if mesh.mesh.surface_get_material(i)!=null else ""
			if part in ["FolkBody","FolkHead","FolkEye"]:mesh.set_surface_override_material(i,skin(kind,part,variant,paint if not (woman and part=="FolkBody") else {},woman))
			elif part=="FolkHorn":mesh.set_surface_override_material(i,horn(kind))
# ------------------------------------------------------------------ joints
## The village scripts speak of the seventeen bones of the first models; these are the same places on the human figure.
const BONES:={"root":"pelvis","spine":"spine_01","chest":"spine_03","neck":"neck_01","head":"Head","arm_upper_L":"upperarm_l","arm_upper_R":"upperarm_r","arm_lower_L":"lowerarm_l","arm_lower_R":"lowerarm_r","hand_L":"hand_l","hand_R":"hand_r",
	"leg_upper_L":"thigh_l","leg_upper_R":"thigh_r","leg_lower_L":"calf_l","leg_lower_R":"calf_r","foot_L":"foot_l","foot_R":"foot_r"}
static func is_figure(skeleton: Skeleton3D) -> bool:return skeleton.find_bone("pelvis")>=0
static func bone(skeleton: Skeleton3D,name: String) -> int:return skeleton.find_bone(str(BONES.get(name,name)) if is_figure(skeleton) else name)
## The closed fist at rest, in the space of the skeleton: X along the fingers, Y from the little finger to the thumb.
static func grip(skeleton: Skeleton3D,s: String) -> Transform3D:
	var at:=func(name: String) -> Vector3:return skeleton.get_bone_global_rest(skeleton.find_bone(name)).origin
	var hand: Vector3=at.call("hand_"+s);var f: Vector3=at.call("middle_01_"+s)-hand;var length:=f.length();f=f.normalized()
	var a: Vector3=at.call("index_01_"+s)-at.call("pinky_01_"+s);a=(a-f*a.dot(f)).normalized();var palm: Vector3=a.cross(f) if s=="r" else f.cross(a)
	return Transform3D(Basis(f,a,f.cross(a)).orthonormalized(),hand+f*length*.85+palm*length*.32)
## Lips, from the head joint (tools/mythic_assets/parts.py measures the tusks from the same place).
static func mouth(skeleton: Skeleton3D) -> Vector3:
	var h:=skeleton.get_bone_global_rest(skeleton.find_bone("Head")).origin;var n:=skeleton.get_bone_global_rest(skeleton.find_bone("neck_01")).origin
	return Vector3(0,.012,.150)*(h.y/1.6)
# ------------------------------------------------------------------ clothes
## Our own cuts: cloth, order over the skin. The rest keep the facts of the human wardrobe (data/attire.json).
const OWN:={
	"mantle":[{"mat":"fur","c1":"#4d3c2c"},8],"pauldron":[{"mat":"leather","c1":"#4a3324"},9],"bonecage":[{"mat":"leather","c1":"#5a3f2a"},6],"warbelt":[{"mat":"hide","c1":"#6e4c33"},7],
	"horns":[{"mat":"iron"},9],"antlers":[{"mat":"fur","c1":"#5b4632"},9],"wolfhood":[{"mat":"fur","c1":"#6a6055"},9],"spikebracers":[{"mat":"leather","c1":"#4a3324"},7],"trophies":[{"mat":"leather","c1":"#5a3f2a"},8],"backbanner":[{"mat":"linen","c1":"#7c2c20","c2":"#d8c7a0"},9],
	"mohawk":[{"mat":"hair","c1":"#1c1512"},9],"topknot":[{"mat":"hair","c1":"#1c1512"},9],
	"pack":[{"mat":"linen","c1":"#8a7450","c2":"#6a4a34"},9],"bandolier":[{"mat":"leather","c1":"#5a3f2a","c2":"#6e4c33"},8],"pothelm":[{"mat":"iron"},9],"scarf":[{"mat":"twill","c1":"#6e3a28"},8],"coins":[{"mat":"leather","c1":"#5a3f2a"},8],"tatters":[{"mat":"twill","c1":"#4c4a38","c2":"#6a4a34"},8],"rags":[{"mat":"twill","c1":"#5c4c38","c2":"#7a4a2c"},2],"wisps":[{"mat":"hair","c1":"#3a332a"},9],
	"hidedress":[{"mat":"hide","c1":"#7a5a3c","c2":"#6b2f24"},4],"hidewrap":[{"mat":"hide","c1":"#6e4c33","c2":"#6b2f24"},5],"patchdress":[{"mat":"twill","c1":"#5c5a3c","c2":"#6e3a28"},4],"kerchief":[{"mat":"twill","c1":"#6e3a28","c2":"#5a2c20"},9],"stoop":[{"mat":"fur","c1":"#6a5a42"},8],
	"hidekilt":[{"mat":"hide","c1":"#6d5338","c2":"#4f3b28"},4],"mane":[{"mat":"hair","c1":"#3c3a28"},8],"logguard":[{"mat":"leather","c1":"#5a3f2a"},9],"skullbelt":[{"mat":"leather","c1":"#5a3f2a"},7],"skullrope":[{"mat":"stone","c1":"#7d7a70","c2":"#7d7a70"},8],"wrapsfur":[{"mat":"fur","c1":"#5b4a35"},5],"barrelpack":[{"mat":"leather","c1":"#5a3f2a"},9]}
const LAYER:={"hair":14,"stone":13,"twill":1,"hide":4,"painted":15}
## What each rank puts on, by age (the last row serves later ages too). "a|b|-" is a choice, "-" means nothing.
const DRESS:={
	"orc":{
		"chief":["leggings furboots warbelt bonecage mantle spikebracers trophies backbanner hair_halfplaits beard_plait","kilt furboots warbelt scale mantle pauldron spikebracers horns trophies backbanner beard_plait","trousers boots warbelt lamellar mantle pauldron spikebracers horns trophies backbanner beard_plait"],
		"shaman":["loincloth leggings furboots hidebelt antlers mantle bracers trophies beard_chin","kilt furboots warbelt antlers mantle armring trophies beard_plait"],
		"warrior":["loincloth leggings|- furboots|furboots|- warbelt|hidebelt hidearmour|bonecage|furvest|- pauldron|- spikebracers|bracers hat_band|- mohawk|topknot|hair_plaits|hair_suebian trophies|-","kilt furboots warbelt scale|hidearmour|bonecage pauldron|pauldron|- spikebracers|armring horns|-|- mohawk|topknot|hair_halfplaits beard_plait|-","trousers|kilt boots|furboots warbelt mailshirt|lamellar|scale pauldron spikebracers greaves|- horns|hat_negau|- mohawk|topknot|hair_halfplaits beard_plait|beard_chin|-"],
		"hunter":["leggings furboots hidebelt furvest|- bracers wolfhood|hat_band hair_tail|topknot","leggings furboots hidebelt furvest|hidearmour bracers wolfhood|- topknot|hair_tail","trousers furboots hidebelt hidearmour|furvest bracers wolfhood|- topknot|hair_tail"],
		"hand":["loincloth leggings|- furboots|- hidebelt|sash furvest|- bracers|- hat_band|- hair_matted|hair_suebian|topknot","kilt|leggings furboots|- sash|hidebelt furvest|- bracers|armring hat_band|- hair_tail|topknot|mohawk","trousers furboots sash|warbelt furvest|- bracers hat_band|- hair_tail|topknot|mohawk"],
		"woman":["hidedress|hidewrap+hideskirt|buckskin+hideskirt leggings|- furboots|moccasin|- hidebelt|sash bracers|- trophies|beads furcape|-|- hat_band|- hair_plaits|hair_halfplaits|hair_matted|hair_longbraid","hidedress|blouse+skirt|hidewrap+skirt furboots|moccasin sash|belt|hidebelt apron|- armring|bracers torc|trophies|beads shawl|-|- hat_band|- hair_plaits|hair_halfplaits|hair_longbraid","kirtle|hidedress|blouse+skirt boots|furboots belt|sash apron|- armring|- torc|trophies shawl|furcape|- hat_band|- hair_longbraid|hair_halfplaits|hair_plaits"],
		"shieldmaid":["hidewrap+hideskirt|hidedress leggings|- furboots warbelt|hidebelt hidearmour|- pauldron|- spikebracers|bracers hat_band|- hair_plaits|hair_halfplaits|hair_tail|hair_longbraid trophies|-","hidedress|hidewrap+hideskirt leggings|- furboots warbelt scale|hidearmour pauldron|pauldron|- spikebracers hat_band|- hair_plaits|hair_halfplaits|hair_longbraid","trousers+hideskirt|hidedress boots|furboots warbelt mailshirt|lamellar|scale pauldron|- spikebracers greaves|- hat_band|- hair_longbraid|hair_halfplaits|hair_plaits"],
		"huntress":["hidewrap+hideskirt|buckskin+hideskirt|hidedress leggings furboots|moccasin hidebelt furcape|- bracers beads|- hat_band|- hair_tail|hair_longbraid|hair_matted"],
		"wife":["hidedress|hidewrap+hideskirt|buckskin+hideskirt leggings|- furboots|moccasin hidebelt|sash bracers|- beads|- hat_band|- hair_plaits|hair_matted|hair_tail","hidedress|blouse+hideskirt furboots|moccasin sash|hidebelt apron|- bracers|armring hat_band|- hair_plaits|hair_longbraid|hair_tail","blouse+hideskirt|hidedress boots|furboots sash|belt apron|- bracers|- hat_band|- hair_plaits|hair_longbraid|hair_tail"],
		"seeress":["hidedress leggings furboots hidebelt mantle bracers trophies hair_loose|hair_matted hat_band","hidedress leggings furboots warbelt mantle armring trophies hair_loose|hair_matted hat_band"],
		"elder":["hidedress leggings furboots sash furcape trophies hair_loose|hair_matted|hair_plaits hat_band|-","hidedress|blouse+skirt furboots sash shawl|furcape trophies|beads hair_loose|hair_plaits hat_band|-","kirtle|blouse+skirt boots sash shawl|furcape beads|trophies hair_loose|hair_plaits hat_band|-"],
		"old":["loincloth leggings furboots sash mantle trophies hair_halfplaits|hair_matted beard_plait","kilt furboots sash mantle armring trophies|- hair_halfplaits beard_plait","trousers boots sash mantle trophies|- hair_halfplaits beard_plait"],
		"girl":["hidedress|hidewrap+hideskirt moccasin|- sash beads|- hair_tail|hair_plaits|hair_loose","hidedress|hidewrap+skirt moccasin|- sash beads|- hair_tail|hair_plaits|hair_longbraid"],
		"boy":["loincloth moccasin|- sash|hidebelt hat_band|- topknot|hair_suebian|hair_matted","kilt|leggings+loincloth moccasin|- sash|hidebelt furvest|- topknot|hair_suebian|mohawk"],
	},
	"goblin":{
		"chief":["rags wraps hidearmour tatters belt coins bandolier hat_felt","rags wraps mailshirt tatters belt coins bandolier hat_kettle"],
		"shaman":["rags buckskin tatters scarf bandolier wisps"],
		"warrior":["rags wraps|- hidearmour|furvest bandolier|sash pothelm|hat_felt|- wisps","rags wraps gambeson|hidearmour|mailshirt bandolier|belt pothelm|hat_kettle wisps"],
		"hunter":["rags wraps moccasin|- furvest|buckskin sash scarf hat_hood","rags wraps moccasin tunic_short belt scarf|bandolier hat_hood"],
		"hand":["rags moccasin|- furvest|- apron|sash pack|- hat_coif|- wisps coins|-","rags moccasin|wraps tunic_short|furvest apron|belt pack|scarf hat_coif|hat_felt|- wisps coins|-"],
		"woman":["patchdress moccasin|wraps|- apron|- kerchief|hat_coif|kerchief coins|scarf|-","patchdress moccasin|wraps apron|sash|- kerchief|hat_coif|hat_felt coins|scarf|-"],
		"elder":["patchdress wraps moccasin stoop kerchief|hat_hood coins|-"],
		"girl":["patchdress scarf|- kerchief|wisps|wisps coins|-"],"boy":["rags sash|bandolier|- scarf|- wisps pothelm|-|-"],
	},
	"troll":{
		"chief":["hidekilt skullbelt mane logguard skullrope wrapsfur bracers"],"shaman":["hidekilt mane skullrope wrapsfur hair_matted"],
		"warrior":["hidekilt skullbelt|- mane|furcape logguard|- skullrope|-|- wrapsfur|bracers|- hair_matted|-"],"hunter":["hidekilt mane barrelpack wrapsfur|- bracers"],"hand":["hidekilt|loincloth furcape|mane|- barrelpack|- wrapsfur|- hair_matted|- hidebelt"],
	}}
## An orc's wardrobe follows its own combat age, including the one-period lag.
## Goblin and troll saves retain the starting age forever. From the Middle Ages on,
## let their salvage and hides vary with the world without advancing any craft.
static func period(site: Dictionary,state: Dictionary) -> int:
	var age:=int(site.get("age",0))
	var ages: Array=state.get("ages",[])
	if ages.is_empty() or int(ages[0])<3:return age
	if site.get("kind","") not in ["goblin","troll"]:return age
	return clampi(maxi(age,int(ages[0])),3,6)

## The first part is the cut common to a rank. The other four parts are its medieval,
## Renaissance, industrial and modern dress. Combine the two before rolling variations
## so that ageing changes the outfit but keeps family traits, hair and preferred boots.
const LATE:={
	"orc":{
		"chief":["boots warbelt mantle pauldron spikebracers trophies backbanner beard_plait",
			"trousers mailshirt greaves horns","kilt scale armring hat_negau","trousers lamellar greaves hair_halfplaits","trousers mailshirt horns armring"],
		"shaman":["furboots warbelt antlers mantle trophies beard_plait",
			"kilt armring","trousers bracers","kilt spikebracers","trousers armring"],
		"warrior":["boots warbelt pauldron spikebracers beard_plait|beard_chin|-",
			"trousers mailshirt greaves horns|hat_negau","kilt scale greaves hair_halfplaits|mohawk","trousers lamellar hat_negau","trousers mailshirt|lamellar greaves topknot|mohawk"],
		"hunter":["trousers furboots hidebelt bracers",
			"furvest wolfhood","hidearmour hat_band hair_tail","furvest armring hair_halfplaits","hidearmour wolfhood"],
		"hand":["trousers boots bracers hair_tail|topknot",
			"sash furvest","warbelt furvest armring","hidebelt hidearmour hat_band","warbelt furvest hat_band"],
		"shieldmaid":["boots warbelt pauldron spikebracers hair_longbraid|hair_plaits",
			"trousers hideskirt mailshirt greaves","hidedress scale armring","trousers hideskirt lamellar hat_band","trousers hideskirt mailshirt greaves hat_band"],
		"huntress":["trousers boots hidebelt bracers hair_tail|hair_longbraid",
			"hidewrap furcape","blouse armring","hidearmour hat_band","blouse furcape hat_band"],
		"seeress":["furboots sash mantle trophies hair_loose|hair_matted",
			"hidedress armring","kirtle torc","blouse skirt bracers","kirtle armring hat_band"],
		"woman":["boots belt beads hair_longbraid|hair_plaits",
			"kirtle shawl","blouse skirt armring","kirtle apron","blouse skirt shawl"],
		"wife":["boots sash bracers hair_plaits|hair_tail",
			"kirtle apron","blouse skirt apron","blouse hideskirt apron hat_band","blouse skirt hat_band"],
		"elder":["boots sash beads hair_loose|hair_plaits",
			"kirtle shawl","blouse skirt furcape","kirtle furcape","blouse skirt shawl"],
		"old":["boots sash mantle hair_halfplaits beard_plait",
			"kilt armring","trousers trophies","trousers armring","trousers bracers"],
		"girl":["moccasin sash hair_plaits|hair_tail",
			"hidewrap skirt","blouse skirt beads","kirtle","blouse skirt hat_band"],
		"boy":["moccasin sash topknot|hair_suebian",
			"kilt furvest","trousers hat_band","trousers furvest","trousers furvest hat_band"],
	},
	"goblin":{
		"chief":["rags wraps belt coins bandolier",
			"gambeson tatters hat_kettle","mailshirt scarf hat_felt","mailshirt tatters pothelm","gambeson scarf hat_kettle"],
		"shaman":["rags tatters scarf bandolier",
			"buckskin wisps","tunic_short hat_hood","buckskin hat_coif","tunic_short wisps"],
		"warrior":["rags wraps bandolier",
			"mailshirt hat_kettle","gambeson scarf hat_felt","mailshirt pothelm","gambeson tatters hat_kettle"],
		"hunter":["rags wraps moccasin belt",
			"furvest hat_hood","tunic_short scarf hat_hood","buckskin bandolier hat_coif","tunic_short bandolier hat_hood"],
		"hand":["rags moccasin apron",
			"furvest hat_coif","tunic_short pack hat_felt","tunic_short bandolier hat_coif","tunic_short scarf hat_hood"],
		"woman":["patchdress moccasin apron","kerchief","hat_felt coins","hat_coif scarf","kerchief scarf"],
		"elder":["patchdress wraps stoop","kerchief","hat_hood coins","kerchief scarf","hat_coif"],
		"girl":["patchdress","kerchief","wisps scarf","hat_coif","kerchief scarf"],
		"boy":["rags","sash wisps","tunic_short hat_felt","scarf hat_coif","tunic_short sash wisps"],
	},
	"troll":{
		"chief":["hidekilt skullbelt wrapsfur",
			"mane skullrope bracers","furcape logguard hair_matted","mane barrelpack logguard","furcape skullrope hair_matted bracers"],
		"warrior":["hidekilt skullbelt bracers",
			"mane logguard","furcape skullrope","logguard wrapsfur","mane skullrope"],
		"shaman":["hidekilt skullrope hair_matted","mane","furcape","mane wrapsfur","furcape bracers"],
		"hunter":["hidekilt barrelpack","mane","hair_matted bracers","mane wrapsfur","hair_matted logguard"],
		"hand":["hidekilt hidebelt","mane","hair_matted wrapsfur","furcape","mane wrapsfur"],
	},
}
## Dyes of a clan, faded salvage and the natural shades of a troll's hides.
const LATE_DYES:={
	"orc":[["#733032","#274b57","#9d6d36"],["#51436c","#ab4935","#317165"],["#394555","#755644","#4a6047"],["#42483a","#294d59","#7f3427"]],
	"goblin":[["#85724c","#4c6360","#764c44"],["#795473","#9b6836","#39666a"],["#576078","#866c55","#656549"],["#47584d","#8c5038","#475569"]],
	"troll":[["#655245","#5b5645","#705a3a"],["#794734","#675636","#765746"],["#585654","#514639","#756047"],["#52553e","#464533","#706147"]],
}
const METAL_TINT:=["#899097","#a08868","#696e75","#556268"]
const DYES:={
	"orc":{"fur":["#4d3c2c","#64503a","#3a3230","#75603f"],"leather":["#4a3324","#5d4029","#3b2a22","#6a4a30"],"hide":["#6e4c33","#7a5a3c","#5a4634","#8a6a48"],"cloth":["#7c3a26","#8a5a30","#5a4c3c","#6b2f24"],"hair":["#1c1512","#2a1d15","#3a2a1e","#14110f","#55504a"]},
	"goblin":{"fur":["#6a5a42","#54503f","#7a6a4c"],"leather":["#5d4a30","#6a4a30","#4a3f2c"],"hide":["#7d6540","#6b5a3a","#8a7450"],"cloth":["#5c5a3c","#6e3a28","#4a5244","#7a5a2c","#5a4a58","#806a40"],"hair":["#3a332a","#5a4a38","#22201c"]},
	"troll":{"fur":["#5b4a35","#4a4436","#6a5a42"],"leather":["#4f3b28","#5d4a33"],"hide":["#6d5338","#5c4c38","#7a6244"],"cloth":["#5c5038"],"hair":["#3c3a28","#2f3222","#4a4232"]}}
static func roll(seed_: int,what: String,n: int) -> int:return posmod(hash([seed_,what]),n)
static func clothes(kind: String,age: int,rank: String,seed_: int,metalwork:=false) -> Array:
	var rows: Array=DRESS[kind].get(rank,DRESS[kind].warrior);var out: Array=[];var n:=0
	var cut:=str(rows[clampi(age,0,rows.size()-1)])
	if age>=3:
		var pieces: Array=LATE[kind].get(rank,LATE[kind].warrior)
		cut=pieces[0]+" "+pieces[clampi(age-2,1,4)]
		if kind=="goblin" and not metalwork:
			cut=cut.replace("hat_kettle","hat_felt").replace("mailshirt","hidearmour").replace("pothelm","hat_coif")
	for word: String in cut.split(" ",false):
		var list:=word.split("|");var name:=list[roll(seed_,"%s%d"%[rank,n],list.size())];n+=1
		if name!="-":out.append_array(Array(name.split("+")))
	# hair goes under a hat, not through it
	var hat:=out.any(func(q):return q in ["horns","wolfhood","antlers","hat_negau","pothelm","hat_kettle","hat_hood","hat_coif","hat_felt"])
	if hat:out=out.filter(func(q):return q not in ["mohawk","topknot","hair_tail","hair_suebian","hair_matted","wisps","hat_band"] and not (q=="hair_halfplaits" and "wolfhood" in out))
	return out
static func fabric(kind: String,name: String,seed_: int,age:=0,old:=false) -> Dictionary:
	var f: Dictionary=(OWN[name][0] if OWN.has(name) else Attire.DATA.data.items.get(name,{}).get("f",{"mat":"hair" if name.begins_with("hair_") or name.begins_with("beard_") else "leather"})).duplicate()
	var mat:=str(f.get("mat","leather"));if name.begins_with("hair_") or name.begins_with("beard_"):f.mat="hair";mat="hair"
	var family:="fur" if mat=="fur" else "hair" if mat=="hair" else "hide" if mat=="hide" else "leather" if mat=="leather" else "" if mat in Attire.METAL or mat=="stone" else "cloth"
	if family!="" and name!="backbanner":
		var row: Array=DYES[kind][family];f.c1=row[roll(seed_,"hair" if family=="hair" else name,row.size())]
		if f.has("c2") and family=="cloth":f.c2=row[roll(seed_,name+"2",row.size())]
	if old and family=="hair":f.c1=["#8c867a","#a39d90","#77726a"][roll(seed_,"grey",3)]
	if name in ["scale","greaves","armring","torc","hat_negau"] and age>=2:f.mat="iron";f.c1="#7b8086"
	if kind=="goblin" and name in ["hat_kettle","mailshirt","pothelm"]:f.c1="#6f7276"
	if kind=="orc" and age<2 and mat=="bronze":f.c1="#94713f"
	if mat in Attire.METAL and kind=="goblin":f.wear=.5
	elif kind=="goblin":f.wear=.34;f.trim="none"
	else:f.wear=.24;f.trim="none"
	if age>=3 and family!="hair":
		var era:=mini(age,6)-3
		var palette: Array=LATE_DYES[kind][era]
		if family=="cloth" or kind=="troll" and family in ["fur","hide"]:
			var shade:=roll(seed_,name,palette.size())
			f.c1=palette[shade]
			if family=="cloth":
				f.c2=palette[(shade+1)%palette.size()]
				f.trim=["band","diamond","stitch","band"][era]
				f.t1="#ae9165" if kind=="orc" else "#b1a380"
				f.stitch="running" if kind=="orc" else "whip"
				if name in ["sash","scarf","kerchief","tatters","backbanner"]:
					f.pat=["herring","diamond","stripes","checks"][era]
					f.scale=.08
			if name=="backbanner":f.c1=palette[0];f.c2="#d8c7a0"
		elif mat in Attire.METAL and kind=="orc":f.c1=METAL_TINT[era]
	return f
static func cloth(kind: String,name: String,age: int,seed_: int,hide:=Vector4(9,0,0,0),old:=false) -> ShaderMaterial:
	var f:=fabric(kind,name,seed_,age,old);var mat:=str(f.mat);var fact: Dictionary=Attire.DATA.data.items.get(name,{})
	var m:=Attire.material(f,{"f":f,"layer":LAYER.get(mat,Attire.LAYERS.get(mat,3)),"helm":fact.get("helm",false)} if LAYER.has(mat) or not fact.has("layer") else fact,clampi(age,0,3),hide,"#2a201a")
	var key:=[m,kind,clampi(age,0,6)]
	if not cloths.has(key):
		# the same surfaces, our own bone, strap and tuft colours
		var own: ShaderMaterial=m.duplicate();own.set_shader_parameter("uStrap",lin_v("#3f2a1c" if kind!="goblin" else "#4a3826"));own.set_shader_parameter("uTuft",lin_v(str(f.get("c1","#4d3c2c")) if mat=="fur" else "#4a3c2c"));own.set_shader_parameter("uCord",lin_v("#8f7a52"));own.set_shader_parameter("uWood",lin_v("#54402c"))
		if age>=3 and kind=="orc":own.set_shader_parameter("uMetal",lin_v(METAL_TINT[mini(age,6)-3]))
		elif age>=2 or kind=="goblin":own.set_shader_parameter("uMetal",lin_v("#6d7277"))
		elif kind=="orc":own.set_shader_parameter("uMetal",lin_v("#94713f"))
		if mat=="hair":own.set_shader_parameter("uMud",0.);own.set_shader_parameter("uWear",0.)
		cloths[key]=own
	return cloths[key]
static func lin_v(hex: String) -> Vector3:
	var c:=Color(hex);return Vector3(c.r,c.g,c.b)
const NEAR:={"orc":17.,"goblin":11.,"troll":28.}
static var templates: Dictionary={}
static func fresh(skeleton: Skeleton3D,file: String) -> Array:
	if not templates.has(file):
		var found: Array=[]
		if ResourceLoader.exists(DIR+file):
			var scene: Node=(load(DIR+file) as PackedScene).instantiate()
			for node: MeshInstance3D in scene.find_children("*","MeshInstance3D",true,false):found.append([str(node.name),node.mesh,node.skin])
			scene.free()
		else:push_warning("Folk: missing "+file)
		templates[file]=found
	var out: Array=[]
	for part: Array in templates[file]:
		var mesh:=MeshInstance3D.new();mesh.name=part[0];mesh.mesh=part[1];mesh.skin=part[2];skeleton.add_child(mesh);mesh.skeleton=NodePath("..");out.append(mesh)
	return out
## Dresses a body. Upper layers cut away what lies under them, as on people.
static func dress(skeleton: Skeleton3D,kind: String,age: int,rank: String,seed_: int,names: Array=[]) -> Array:
	if names.is_empty():names=clothes(kind,age,rank,seed_)
	var body:=figure(kind,rank);var cut:="_female" if body!=kind else "_male"
	var facts: Dictionary={}
	for name: String in names:
		var fit: Dictionary=Attire.DATA.data.fit.get(name+cut,{});facts[name]={"order":int(OWN[name][1]) if OWN.has(name) else int(Attire.DATA.data.items.get(name,{}).get("order",3)),"cover":fit.get("cover",[9,0,0,0]) if not OWN.has(name) else [9,0,0,0]}
	if facts.has("loincloth") and facts.has("leggings"):facts.loincloth.order=maxi(int(facts.loincloth.order),int(facts.leggings.order)+1)
	var hide:=Attire.covers(facts);var made: Array=[]
	for name: String in names:
		var m:=cloth(kind,name,age,seed_,hide[name],rank in ["elder","old"])
		for tail in ["","_lite"]:
			for mesh: MeshInstance3D in fresh(skeleton,"%s_%s%s.glb"%[body,name,tail]):
				mesh.material_override=m
				if tail=="":mesh.visibility_range_end=NEAR[kind];mesh.lod_bias=.55
				else:mesh.visibility_range_begin=NEAR[kind]-1.4;mesh.set_meta("lite",true)
				if name in WAR:mesh.set_meta("war_piece",true)
				made.append(mesh)
	return made
## Taken along only in arms.
const WAR:=["backbanner"]

# ------------------------------------------------------------------ whole figures
## Bodies, movements and the buildings of the camps are large. They are read in the background while the player is on the
## campaign map, one after another, so that opening a tile with a camp does not stop the picture. Call once a frame.
static var ahead: Array=[]
static var reading:=""
static var kept: Dictionary={}
static func read_ahead() -> void:
	if ahead.is_empty() and reading=="":
		if not kept.is_empty():return
		kept.start=true
		for kind: String in DRESS:
			for path: String in [DIR+kind+"_body.glb",DIR+"moves_%s.res"%kind,DIR+kind+"woman_body.glb"]:
				if ResourceLoader.exists(path):ahead.append(path)
		for name: String in ["orc_hall_tent","orc_tent_1","orc_tent_2","orc_tent_3","orc_hall_bronze","orc_lodge_1","orc_lodge_2","orc_lodge_3","goblin_hall_burrow","goblin_burrow_1","goblin_burrow_2","goblin_burrow_3","goblin_hall_stilt","goblin_stilt_1","goblin_stilt_2","goblin_stilt_3","troll_den_rock","troll_den_root"]:
			var path:="res://assets/mythic/village/%s.glb"%name
			if ResourceLoader.exists(path):ahead.append(path)
	if reading=="":
		reading=ahead.pop_front()
		if ResourceLoader.has_cached(reading) or ResourceLoader.load_threaded_request(reading)!=OK:reading=""
		return
	if ResourceLoader.load_threaded_get_status(reading)!=ResourceLoader.THREAD_LOAD_IN_PROGRESS:finish_requests()

## On exit there is no next frame to collect the one in-flight request.
## Do not start the remaining queue while shutting down.
static func finish_requests() -> void:
	if reading=="":return
	var path:=reading
	reading=""
	if ResourceLoader.load_threaded_get_status(path)==ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:return
	var resource:=ResourceLoader.load_threaded_get(path)
	if resource!=null:kept[path]=resource

static var libraries: Dictionary={}
static func moves(kind: String) -> AnimationLibrary:
	if not libraries.has(kind):libraries[kind]=load(DIR+"moves_%s.res"%kind) if ResourceLoader.exists(DIR+"moves_%s.res"%kind) else null
	return libraries[kind]
## War paint and tattoos: warriors and chiefs wear more of them.
static func marks(kind: String,rank: String,seed_: int) -> Dictionary:
	var colour: String=["#7c2c20","#7c2c20","#d0c4a2","#2a3038"][roll(seed_,"paint",4)] if kind=="orc" else ["#5a3a20","#c9b98c","#33402c"][roll(seed_,"paint",3)]
	var row:=[0.,0.,0.,0.];var pick:=roll(seed_,"marks",3)
	if kind=="orc":
		if rank in ["warrior","chief"] or roll(seed_,"any",3)==0:row[pick]=1.
		if rank=="shaman":row=[1.,0.,1.,1.];colour="#d0c4a2"
		if roll(seed_,"ink",2)==0 or rank=="chief":row[3]=1.
	elif kind=="goblin":
		if roll(seed_,"any",4)==0:row[2]=1.
		if rank=="shaman":row=[0.,1.,1.,0.]
	elif rank in ["chief","shaman"]:row[0 if rank=="chief" else 2]=1.
	return {"color":colour,"marks":row}
## A dressed figure with its movements. Weapons come from mythic_equipment.gd.
static func make(kind: String,rank: String,age: int,seed_: int,variant:=-1,metalwork:=false) -> Node3D:
	var look:=look_of(kind,rank,seed_);var file:=DIR+figure(kind,look)+"_body.glb"
	if not templates.has(file):templates[file]=load(file)
	var model: Node3D=(templates[file] as PackedScene).instantiate();model.name=kind.capitalize()
	paint_body(model,kind,variant if variant>=0 else roll(seed_,"hide",5),marks(kind,rank,seed_),is_woman(kind,look))
	var skeleton: Skeleton3D=model.find_children("*","Skeleton3D",true,false)[0]
	dress(skeleton,kind,age,look,seed_,clothes(kind,age,look,seed_,metalwork))
	model.set_meta("period",age);model.set_meta("metalwork",metalwork)
	# no two of a tribe are of one size
	var size:=1.+.07*(float(roll(seed_,"size",101))/100.-.5)*2.+(.05 if rank=="chief" else 0.)
	model.scale=Vector3.ONE*size;model.set_meta("figure_scale",size)
	var player:=AnimationPlayer.new();player.name="AnimationPlayer";model.add_child(player);var library:=moves(kind)
	if library!=null:player.add_animation_library("",library)
	model.set_meta("player",player);model.set_meta("clip","");model.set_meta("kind",kind);model.set_meta("figure",true);model.set_meta("rank",rank);model.set_meta("look",look);return model

## A light figure for the world map: one mesh in the colours of the full one (tools/mythic_assets/minis.gd).
static func miniature(kind: String,variant: int) -> Node3D:
	var file:=DIR+"%s_mini_%d.res"%[kind,posmod(variant,5)+1]
	if ResourceLoader.exists(file):
		if not templates.has(file):templates[file]=load(file)
		var figure:=MeshInstance3D.new();figure.mesh=templates[file];figure.set_meta("clip","idle");figure.set_meta("kind",kind);return figure
	file="res://assets/mythic/models/%s_%d_far.glb"%[kind,posmod(variant,5)+1]
	if not templates.has(file):templates[file]=load(file)
	var model: Node3D=(templates[file] as PackedScene).instantiate();model.set_meta("player",null);model.set_meta("clip","idle");model.set_meta("kind",kind);return model
