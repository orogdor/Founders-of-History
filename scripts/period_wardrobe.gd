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
			if not item in ["mil_great_helm","mil_bronze_helmet","mil_negau_bronze","mil_spangenhelm","mil_morion","mil_combat_helmet"]:cuts[i]=head
		if head_count==0:cuts.append(head)
	elif issue=="dress" and not cuts.has("mil_team_sash") and era<6:
		cuts.append("mil_team_sash")
	var custom:=rules.clean(kind,draft)
	cuts=rules.select_cuts(cuts,custom)
	for item: String in cuts:
		set_item(design,item,item)
		var pattern: Dictionary=BOOK.data.items[item]
		var f: Dictionary=design.pieces[item].f
		if era==0 and item=="mil_team_sash":f.mat="bast"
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
		var finish: Dictionary=rules.FINISHES.get(custom.get("surface",""),{})
		if at in rules.FINISH_SLOTS and f.mat in finish.get("materials",[]):f.surface=int(finish.code)
		if at in ["torso","outer","armor","cuirass"]:
			for field: String in ["lining","closure"]:
				if custom.has(field):f[field]=custom[field]
		if at in ["torso","outer","head","belt","armor","cuirass"] and custom.has("edging"):
			f.trim="band";f.trimW=.02;f.t1=rules.EDGE_COLOUR[custom.edging]
	preload("res://scripts/armour_relief.gd").prepare(design.pieces,BOOK.data.items,custom,era,rules.pigment(team))
	return design
