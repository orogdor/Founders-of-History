extends RefCounted
## Fitted patterns use the same persistent piece/fabric format as the early
## tailor. Baked masks are sex-specific and shared by every wearer of a cut.
const BOOK=preload("res://data/wardrobe_patterns.json")
const FIT={
	"male":preload("res://assets/people/hc/tailor/fitted/male.json"),
	"female":preload("res://assets/people/hc/tailor/fitted/female.json"),
}
static var fitted: Dictionary={}

static func install(catalog: Dictionary) -> void:
	for sex: String in FIT:
		for item: String in FIT[sex].data:
			var v: Dictionary=BOOK.data.items[item].duplicate()
			v.merge(FIT[sex].data[item])
			v.id=item+"_"+sex
			fitted[v.id]=v
	# The Iron Age riveted cap reuses the fitted metal carrier, not the
	# medieval tech. Its actual profile, face and paints are forged at runtime.
	var early_iron: Dictionary=BOOK.data.items.mil_iron_riveted_helm.duplicate(true)
	early_iron.merge(FIT.male.data.mil_spangenhelm)
	early_iron.id="mil_iron_riveted_helm_male"
	fitted[early_iron.id]=early_iron
	for age: String in BOOK.data.outfits:
		for sex: String in BOOK.data.outfits[age]:
			var slots: Dictionary={}
			for slot: String in BOOK.data.outfits[age][sex]:
				var options: Array=[]
				for item in str(BOOK.data.outfits[age][sex][slot]).split(" "):
					options.append({"id":"","name":"—"} if item=="-" else fitted[item+"_"+sex])
				slots[slot]=options
			catalog.outfits[age+"_"+sex]={"slots":slots}
	catalog.tables.materials.merge(BOOK.data.finishes,true)
	catalog.tables.pat_code.camouflage=24
	catalog.tables.patterns.append(["camouflage","Camouflage",24,[6]])

static func set_item(design: Dictionary,slot: String,item: String) -> void:
	var v: Dictionary=fitted.get(item+"_"+str(design.sex),{})
	if not v.is_empty():design.pieces[slot]={"id":v.id,"f":v.f.duplicate(true)}

static func military(kind: String,era: int,team: Color,issue: String="standard",grade: String="standard",draft: Dictionary={}) -> Dictionary:
	var design: Dictionary={"era":era,"sex":"male","pieces":{}}
	var cuts: Array=BOOK.data.army.get(kind,[]).duplicate()
	var rules:=preload("res://scripts/wardrobe_issue.gd")
	if issue=="field":
		var head: String=rules.FIELD_HEAD[clampi(era,0,6)]
		# Bowmen and work crews wear open headgear. Keep a heavy unit's
		# protective helmet through each change of livery.
		var head_count:=0
		for i in cuts.size():
			var item: String=cuts[i]
			if BOOK.data.items[item].get("slot","")!="head":continue
			head_count+=1
			if not item in ["mil_great_helm","mil_bronze_helmet","mil_negau_bronze","mil_iron_riveted_helm","mil_spangenhelm","mil_morion","mil_combat_helmet"]:cuts[i]=head
		if head_count==0:cuts.append(head)
	elif issue=="dress" and not cuts.has("mil_team_sash") and era<6:
		cuts.append("mil_team_sash")
	# Automatically issued uniforms use the stock cut, team colours and
	# existing skin. A paid dress uniform or ANY designed kit is left alone.
	var rank_and_file:=draft.is_empty() and issue in ["standard","field"]
	var custom:=rules.clean(kind,draft)
	cuts=rules.select_cuts(cuts,custom)
	var cloak:=""
	if custom.get("cloak",false):
		# A cloak goes over cloth only: over mail, plate or a forged cuirass
		# its edges would cut through the armour (the same rule as cavalry).
		var armoured:=custom.has("armour_forge")
		for item: String in cuts:
			if str(BOOK.data.items[item].get("slot","")) in ["armor","cuirass"]:armoured=true
		if not armoured:
			cloak=str(rules.CLOAKS[clampi(era,0,rules.CLOAKS.size()-1)])
			# One outer garment only: two coats in the same place flicker.
			for item: String in cuts.duplicate():
				if str(BOOK.data.items[item].get("slot",""))=="outer":cuts.erase(item)
			# The waist sash would show through a long coat's front.
			if cloak=="ind_greatcoat":cuts.erase("mil_team_sash")
			cuts.append(cloak)
	for item: String in cuts:
		set_item(design,item,item)
		var pattern: Dictionary=BOOK.data.items[item]
		var f: Dictionary=design.pieces[item].f
		if era==0 and item=="mil_team_sash":f.mat="bast"
		if item==cloak:f.c1="#3f6b4a" if era<5 else "#2f4a37"
		# A stride can push a knee through a long coat; dark trousers hide it.
		elif cloak=="ind_greatcoat" and str(BOOK.data.items[item].get("slot",""))=="legs":f.c1="#2b3a31"
		var dyed:=rules.pigment(team)
		if bool(pattern.get("team",false)):f.c1="#"+dyed.to_html(false)
		f.wear=.26 if grade=="mobilized" else .05 if grade=="elite" else .13
		if issue=="field" and f.mat not in ["iron","steel","bronze","composite"]:
			f.wear=minf(.40,float(f.wear)+.09)
			if not bool(pattern.get("team",false)) and pattern.get("slot","") in ["outer","torso","head","legs"]:
				f.c1="#"+Color(str(f.c1)).lerp(Color("757253"),.38).to_html(false)
		if issue=="dress" or grade=="elite":
			f.wear=.025
			if pattern.get("slot","") in ["torso","outer","head","armor"]:
				f.trim="band";f.trimW=.022;f.t1="#aa8150" if era>0 else "#d2b997"
				f.stitch="back"
		var at:=str(pattern.get("slot",""))
		if rank_and_file and at in rules.FINISH_SLOTS:
			f.rank_and_file=true
			if grade=="elite" and f.get("trim")=="band":
				f.trimW=.012
				f.t1="#827765" if era>0 else "#93816a"
			if f.mat in ["bronze","iron","steel"]:
				f.c1="#"+Color(str(f.c1)).darkened(.10).to_html(false)
		var finish: Dictionary=rules.FINISHES.get(custom.get("surface",""),{})
		if at in rules.FINISH_SLOTS and f.mat in finish.get("materials",[]):f.surface=int(finish.code)
		if at in ["torso","outer","armor","cuirass"]:
			for field: String in ["lining","closure"]:
				if custom.has(field):f[field]=custom[field]
		if at in ["torso","outer","head","belt","armor","cuirass"] and custom.has("edging"):
			f.trim="band";f.trimW=.02;f.t1=rules.EDGE_COLOUR[custom.edging]
	preload("res://scripts/armour_relief.gd").prepare(design.pieces,BOOK.data.items,custom,era,rules.pigment(team))
	if rank_and_file and kind=="axeman" and era==0:
		camp_hides(design.pieces)
	return design

## Stock only. Cut the same hide into a short-sleeved, thigh-length
## jerkin. Borrow the existing tunic shape and its matching masks, never
## its wool, dye, price, or saved design. No second coat or extra draw.
static func camp_hides(pieces: Dictionary) -> void:
	var coat: Dictionary=pieces.mil_hide_armor
	coat.id="mil_team_tunic_male"
	coat.f.cutDetail=2
	coat.f.armour_site=13
	coat.f.c1="#77432d"
	coat.f.armour_fit=11.
	coat.f.lining="fur"
	pieces.stone_hide_leggings.f.armour_fit=12.
	pieces.stone_hide_leggings.f.c1="#393437"
	pieces.stone_hide_loincloth.f.c1="#443530"
	var boots: Dictionary=pieces.stone_fur_boots.f
	boots.c1="#523729"
	boots.trim="band"
	boots.trimW=.034
	boots.t1="#aa8351"
	var sash: Dictionary=pieces.mil_team_sash.f
	sash.armour_fit=13.
	sash.rank_and_file=true
	sash.armour_site=14
	sash.armour_age=0
	sash.armour_dye=sash.c1
