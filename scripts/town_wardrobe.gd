extends RefCounted

## Each entry is appended to the period's existing list, so old save IDs,
## the tailor's first choice and the ordering of the original cuts stay valid.
const HATS := [
	["hide_roll","Rolled fur cap","fur","#815434","#543326","#d7bf92"],
	["woven_dome","Banded felt cap","felt","#975035","#384b57","#c79244"],
	["turned_cap","Bent wool cap","wool","#436162","#803e31","#cea562"],
	["bycocket","Turned brim hat","felt","#335754","#894337","#cf9b52"],
	["slashed_bonnet","Gathered bonnet","velvet","#693447","#3e2a36","#e9ce93"],
	["boater","Ribbon boater","bast","#cfaa72","#323c52","#9b4e39"],
	["watch_cap","Ribbed knit cap","knit","#405e71","#2f3b4a","#959ea1"],
]

const WRAPS := [
	["pelt_collar","Fur shoulder wrap","fur","#84644b","#553827","#debd87"],
	["woven_shawl","Folded shawl","wool","#85422f","#594136","#e3b863"],
	["pin_mantle","Pinned mantle","wool","#3e5b6d","#752c23","#dca856"],
	["dagged_cape","Scalloped cape","wool","#33645e","#602834","#deaa53"],
	["ruff","Pleated ruff","linen","#d1c5af","#a8977f","#e2cb94"],
	["kerchief","Tied neckerchief","cotton","#844134","#323c52","#ddb572"],
	["knit_scarf","Striped knit scarf","knit","#694338","#27374a","#c29757"],
]

static func install(catalog: Dictionary) -> void:
	for age in HATS.size():
		if preload("res://scripts/attire.gd").on(age):continue
		for sex in ["male","female"]:
			var options: Dictionary = catalog.outfits["%d_%s"%[age,sex]].slots
			for slot in ["pea","ule"]:
				var hat: bool = slot=="pea"
				var entry: Array = HATS[age] if hat else WRAPS[age]
				var id := "town_%s_%s" % [entry[0],sex]
				var fabric := {"mat":entry[2],"c1":entry[3],"c2":entry[4],"c3":entry[5],
					"t1":entry[4],"t2":entry[5],"trim":"band","trimW":.009,"stitch":"none",
					"pat":"plain","scale":.055,"wear":.06,"panel":age+(1 if hat else 8)}
				options[slot].append({"id":id,"name":entry[1],"slot":"head" if hat else "outer",
					"file":"town/"+id+".glb","hides_hair":hat,"light_wrap":not hat,"f":fabric})

## Each row describes a dye bath, its facing, a highlight thread and the
## undyed underlayer. The earliest combinations use hides and natural wool.
const PALETTES := [
	["8c5635 50382b d4ba8a b5946f", "a48159 594232 dfca99 b7a68c",
	 "6b5544 9a492c d7b889 b2936c", "ac7743 603b2a e1c190 b6a685",
	 "78503c b88e5d e9d1a3 c29c72", "a04729 50392d d1ac78 b19a73"],
	["97442e 504137 d7ae65 c7af85", "b58d40 773a28 e0cda0 c5b294",
	 "67503e a04b2b d3b077 cdb990", "8a7863 6b3128 e6cc96 c9b58e",
	 "ab885c 503932 e0c167 d5c09a", "503c34 ac753b e0bc88 b6a28d"],
	["365675 793a2d dbb364 ccb991", "84372b 324854 d3ad56 b7a587",
	 "636c3d 58352a c9984e c8b68c", "ae7937 404838 e6be7c c3ab8b",
	 "643634 987039 e0bf7a c6ac88", "3d5d58 873f2e d6b978 d7c5a5"],
	["23575e 79302a e4b56d c5af8a", "8c3433 3e3a56 d8ac5a d6bea1",
	 "ad7732 314554 e3ca87 d6c1a0", "385384 563738 d7ae66 c1b59c",
	 "68445d 2b4543 d7a95e c5b692", "536940 682b30 e5c580 ccc2a0"],
	["722b43 394051 deb266 d5bf98", "3f6161 603337 e2b869 d8c59d",
	 "414575 6f3244 d8a554 c9bb9a", "9c6033 533241 e7b665 cbc1a3",
	 "883532 3e4343 e2bb76 d7c49d", "49405a 91542e e2c683 c6b697"],
	["41546b 723433 b98d59 c5bdab", "704044 383848 c5a56e beab94",
	 "5e6450 3c4855 d6b06b b8b7a3", "755337 413c42 ca9a64 b6ab96",
	 "364657 836448 a9b0a7 98a9af", "455e59 633d39 bf8c4f c2af98"],
	["365572 813932 edb754 bfbba9", "8f4535 344854 d8b265 b5b7a5",
	 "356762 2e424e ebb04e b1b7ab", "b68739 37485d e4cfa1 b0aea0",
	 "68495c 34435a e59065 bcb2a2", "536076 753e47 c4bb92 bdb4a0"],
]
# Flax-oil canvas, dark tarred cotton and later dyed rainwear.
const RAIN := [
	["#95753c","#796d4b","#594339","#444245","#535b47","#403b36"],
	["#955039","#35586b","#51705c","#a98239","#4d4a5b","#435761"],
]
const LEATHER := ["#6e422b","#56392b","#825634","#49352e"]
const FUR := ["#a28767","#705746","#8b7258","#584939"]
const DARK := ["#433330","#443a32","#5e382a","#473331"]

static func put(d: Dictionary, options: Dictionary, slot: String, n: int) -> void:
	var list: Array = options.get(slot,[])
	if list.is_empty():return
	var v: Dictionary = list[posmod(n,list.size())]
	if n<0 or str(v.id).is_empty():
		d.pieces.erase(slot)
	else:
		d.pieces[slot] = {"id":v.id,"f":v.f.duplicate(true)}

## Work items are added later by the trade rules. Keep a bounded set of body
## cuts, independent of hair, dyes and accessories. The same resident keeps
## their underlying clothes when the weather changes.
static func daily(d: Dictionary, options: Dictionary, pick: int, child: bool, weather: String) -> void:
	var age := int(d.era)
	if preload("res://scripts/attire.gd").on(age):
		preload("res://scripts/attire.gd").daily(d,options,pick,child,weather);return
	var man: bool = d.sex=="male"
	var cold := weather=="cold"
	var hot := weather=="hot"
	var cut := posmod(hash([pick,age,"tailoring"]),24)
	var detail := posmod(hash([pick,"trimmings"]),128)
	var head := posmod(hash([pick,"headwear"]),12)
	var original_hat := -1
	var outer := -1
	put(d,options,"jalad",1 if cold else cut/3)
	match age:
		0:
			put(d,options,"kuub",cut)
			if not man:put(d,options,"puksid",1 if cold or cut%3==1 else 0)
			put(d,options,"kaed",detail%2)
			if detail%4==0:d.pieces.erase("kael")
			if cut%3==0:outer=1 if man else 0
			if cut%5==1:outer=2 if man else 1
			original_hat=0 if man else 2
		1:
			if man:
				# A linen underlayer goes under a shoulder wrap.
				put(d,options,"kuub",cut%4)
				put(d,options,"alus",1 if cold or child or cut%4==2 or cut/4%2==1 else 0)
				put(d,options,"puksid",1 if cold or child or cut%3==0 else 0)
			else:
				put(d,options,"alus",1 if cold else cut/2)
				put(d,options,"kuub",cut/4)
				put(d,options,"seelik",1 if child or cold else cut%2)
			put(d,options,"voo",cut/3)
			put(d,options,"kael",detail/2)
			put(d,options,"kaed",detail)
			if cut%3==0:outer=1+cut/3%2
			original_hat=0 if man else 1
		2:
			put(d,options,"kuub",cut)
			put(d,options,"voo",detail/4)
			put(d,options,"saared",0 if cold else cut/3)
			put(d,options,"kaed",detail/2)
			put(d,options,"solg",detail)
			if man:
				put(d,options,"puksid",cut/4)
				if cut%3==1 and cut%4!=2:outer=1+cut/3%2
			else:
				put(d,options,"alus",0 if cold else cut/3)
				put(d,options,"kael",detail/3)
				if cut%3==1:d.pieces.erase("seelik") # Full dress.
				else:put(d,options,"seelik",cut/6)
				if cut%3==0 and cut%2==1:put(d,options,"pell",1)
				if cut%3!=2 and cut%4<2:outer=cut%2
			original_hat=(1 if man else 0) if not cold and head%2==0 else (2 if man else 1)
		3:
			put(d,options,"kuub",cut)
			if not man and cut%3==0:put(d,options,"pell",1)
			if cut%4==1:outer=1
			if cut%4==2:outer=2
			original_hat=1 if man or cold or head%2==0 else 0
		4:
			put(d,options,"kuub",cut)
			put(d,options,"puksid" if man else "seelik",cut/2)
			if not man and cut%3==0:put(d,options,"pell",1)
			if cut%3!=0:outer=cut%3
			original_hat=0 if man else head%2
		5:
			if man:put(d,options,"kuub",cut)
			else:
				put(d,options,"seelik",cut)
				if cut/3%2==1:put(d,options,"pell",1)
			if cut%4<2:outer=cut%4+(1 if man else 0)
			original_hat=head%2
		6:
			put(d,options,"alus",cut)
			put(d,options,"puksid",cut/2)
			put(d,options,"kuub",1 if cold or (not hot and cut/4%3==1) else 0)
			if cut/4%3==2:outer=1+cut/4%2
			original_hat=1
	# A second independently skinned apron can pull through a child's
	# long skirt in the running pose. Keep their everyday skirt free.
	if child:d.pieces.erase("pell")
	if cut in [2,7,9,15,20]:outer=options.ule.size()-1
	if weather!="mild":outer=-1 # let the weather layer take precedence
	put(d,options,"ule",outer)
	var cap: int=options.pea.size()-1
	# Save the straw boater for warm days and the knitted cap for cooler ones.
	if hot and age in [0,6]:cap=-1 if age==0 else original_hat
	if weather in ["cold","wet"] and age==5:cap=0
	var bare:=6 if hot else (0 if cold else 4)
	put(d,options,"pea",-1 if head<bare else (cap if head>=8 else original_hat))

static func colour(d: Dictionary, pick: int, fitted: Dictionary, job: String="") -> void:
	var age := int(d.era)
	if preload("res://scripts/attire.gd").on(age):
		preload("res://scripts/attire.gd").dye_all(d,pick);return
	var mix_id := posmod(hash([pick,"dye"]),PALETTES[age].size())
	var tones: PackedStringArray = PALETTES[age][mix_id].split(" ")
	var cloth := "#"+tones[0]
	var facing := "#"+tones[1]
	var thread := "#"+tones[2]
	var linen := "#"+tones[3]
	var finish := posmod(hash([pick,"finish"]),4)
	var length := posmod(hash([pick,"length"]),4)
	var trim := posmod(hash([pick,"needle"]),3)
	for slot: String in d.pieces:
		var piece: Dictionary = d.pieces[slot]
		var f: Dictionary = piece.f
		var cuts: Dictionary = fitted.get(piece.id,{}).get("cuts",{})
		if length<2 and not cuts.is_empty():
			var hem := "short" if length==0 else "full"
			if cuts.has(hem):f.cut=hem
		var mat := str(f.get("mat",""))
		if int(f.get("panel",0))==12:continue # Unbleached linen ruff.
		if mat in ["leather","fur"]:
			f.c1 = FUR[finish] if mat=="fur" else LEATHER[finish]
			if slot in ["jalad","voo","kaed"]:f.c1=DARK[finish]
			if slot=="kuub" and age==0:f.c1=cloth
			if mat=="leather" and f.get("pat")=="vstripes":
				f.pat="plain"
		elif mat in ["wool","silk","linen","cotton","felt","velvet","knit","twill"]:
			f.c1 = cloth
			if slot in ["puksid","ule","saared","voo"]:f.c1=facing
			if slot=="pea" and finish%2==1:f.c1=facing
			if slot=="seelik" and d.pieces.has("kuub"):f.c1=facing
			if slot=="pell" or (slot=="alus" and age!=6):f.c1=linen
			if mat=="linen" and slot=="pea":f.c1=linen
		elif mat=="oilcloth" and age>=5:
			if job in ["fisher","harbor","dock"]:continue
			f.c1=RAIN[age-5][mix_id]
			f.trim="band" if finish%2==1 else "stitch"
			f.trimW=.012
		elif mat=="denim":
			f.c1=["#354c65","#43627e","#455360","#2d4356"][finish]
		elif mat!="bast" or not f.has("panel"):
			# Preserve beads, metal, safety colours and working oilskins.
			continue
		f.c2=facing if f.c1!=facing else cloth
		f.c3=thread
		f.t1=f.c2
		f.t2=thread
		f.st=linen
		if f.get("pat","plain") in ["stripes","vstripes","herring"]:
			# Narrow yarn stripes are quieter than the border braid.
			f.c2="#"+Color(f.c1).lerp(Color(f.c2),.62).to_html(false)
			f.c3="#"+Color(f.c1).lerp(Color(thread),.4).to_html(false)
		if slot in ["kuub","ule","seelik","alus"]:
			if slot=="kuub" or (slot=="alus" and not d.pieces.has("kuub")):
				f.embroidery=(1+age*3+trim)*(-1 if d.sex=="female" else 1)
			if age in [1,2,3] and mat=="wool":
				f.weave=["tabby","twill","herring"][trim]
			if slot in ["kuub","seelik"] and age in [1,2] and mat=="wool":
				f.trim=["band","zigzag","diamond"][trim]
				f.trimW=.022
			if slot=="ule" and age==2 and mat=="wool" and trim==1:
				f.pat="plaid"
				f.scale=.15

const FRONTS := [
	["Hide overlap","Notched yoke","Thong lacing"],
	["Chevron braid","Woven V bands","Paired disks"],
	["Lozenge placket","Braided neck","Brooch and bands"],
	["Scalloped collar","Crossed lacing","Row of buttons"],
	["Lined slashes","Braided fastenings","Silk sprig"],
	["Checked yoke","Watch chain","Pin tucks"],
	["Contrast shoulders","Chest pocket","Chest stripes"],
]

## Paid patterns use the swatches exposed in the tailor, including the
## existing pigment costs and automatic undyed substitute for a shortage.
static func match_dyes(d: Dictionary, swatches: Array) -> void:
	if swatches.is_empty():return
	for piece: Dictionary in d.pieces.values():
		var f: Dictionary=piece.f
		if f.get("mat","") in ["bone","amber","wood","bronze","iron","steel","silver"]:continue
		for field in ["c1","c2","c3","t1","t2","st"]:
			if not f.has(field):continue
			var sample:=Color(str(f[field]))
			var best:=INF
			for c: Color in swatches:
				var delta:=Vector3(sample.r-c.r,sample.g-c.g,sample.b-c.b).length_squared()
				if delta<best:
					f[field]="#"+c.to_html(false)
					best=delta
