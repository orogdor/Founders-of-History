extends SceneTree
## Clothes, armour, weapons, hair and the armoury of the first four ages.
const Tailor=preload("res://scripts/tailor_outfits.gd")
const Attire=preload("res://scripts/attire.gd")
const Hair=preload("res://scripts/hairdo.gd")
const Arms=preload("res://scripts/heritage_arms.gd")
const Arsenal=preload("res://scripts/weapon_arsenal.gd")
const Rules=preload("res://scripts/wardrobe_issue.gd")
const Factory=preload("res://scripts/human_factory.gd")
const Rig=preload("res://scripts/human_rig.gd")
var checks:=0
var failures:=0
func check(ok: bool,what: String) -> void:
	checks+=1
	if not ok:failures+=1;push_error(what)

func worn(model: Node3D) -> Array:
	return model.get_node("Body").get_meta("hc_garments",[]).filter(func(m):return is_instance_valid(m) and str(m.name).begins_with("Tailor_") and not m.has_meta("attire_lite"))

func _initialize() -> void:run.call_deferred()
func run() -> void:
	Tailor.data()
	# Racks, files and masks.
	for key: String in Attire.known:
		var v: Dictionary=Attire.known[key]
		check(ResourceLoader.exists(Attire.DIR+str(v.file)) and ResourceLoader.exists(Attire.DIR+str(v.file).trim_suffix(".glb")+"_lite.glb"),"%s has a mesh and a light copy"%key)
	for era in 4:
		for sex: String in ["male","female"]:
			check(Tailor.has_era(era,sex),"Rack %d %s"%[era,sex])
			for slot in Tailor.slots_for(era,sex):
				for v: Dictionary in Tailor.variants(era,sex,slot[0]):
					check(str(v.id).is_empty() or Attire.is_new(v.id) and era in Array(v.eras).map(func(q):return int(q)),"%s belongs to era %d"%[v.id,era])
			for style in Hair.styles(sex,era):check(Hair.NAMES.has(style) and ResourceLoader.exists(Attire.DIR+"hair_%s_%s.glb"%[style,sex]),"Hair %s %s"%[style,sex])
		for beard in Hair.beards(era):check(beard=="none" or ResourceLoader.exists(Attire.DIR+"beard_%s.glb"%beard),"Beard "+beard)
	# Every resident is decently dressed in every climate.
	for era in 4:
		var looks: Dictionary={}
		for pick in 160:
			for sex: String in ["male","female"]:
				Tailor.climate=["mild","cold","hot","wet"][pick%4]
				var d:=Tailor.villager_design({"sex":sex,"pick":pick*7919,"child":pick%9==0},era,pick)
				check(d.pieces.has("kuub") and d.pieces.has("jalad"),"Trunk and feet are covered: %d %s %s"%[era,sex,str(d.pieces.keys())])
				if sex=="female":check(not str(d.pieces.kuub.id).contains("furvest"),"No bare chest under a vest")
				if Tailor.climate=="cold":check(d.pieces.has("ule"),"A wrap in the cold")
				for slot: String in d.pieces:check(not Tailor.variant(era,sex,str(d.pieces[slot].id)).is_empty(),"%s is on the rack"%d.pieces[slot].id)
				looks[JSON.stringify(d.pieces)]=true
		check(looks.size()>150,"People differ in era %d (%d)"%[era,looks.size()])
	Tailor.climate="mild"
	# Older cuts in saves find a successor.
	for old: String in Attire.DATA.data.legacy:
		var next: String=Attire.DATA.data.legacy[old]
		check(Attire.has_cut(next,"male") or Attire.has_cut(next,"female"),"%s -> %s"%[old,next])
	check(Attire.base(Tailor.variant(1,"male","1_male_kuub_0").get("id",""))=="tunic_short","An early rack number keeps its place")
	# Units: every kit dresses a figure, wears the banner and hides what lies underneath.
	for kind: String in Attire.DATA.data.army:
		var era:=Rules.era_of(kind)
		var design:=Attire.military(kind,era,Color.RED,"standard","standard",{})
		var dye:="#"+Attire.livery(Color.RED).to_html(false)
		check(design.pieces.values().any(func(p):return str(p.f.get("c1",""))==dye),"%s wears the banner colour"%kind)
		var man:=Factory.create("man",era,"",5,0,kind);root.add_child(man)
		check(worn(man).size()==design.pieces.size(),"%s puts on every piece (%d of %d)"%[kind,worn(man).size(),design.pieces.size()]);man.free()
		for id in Arsenal.LOADOUTS.get(kind,{}).get("melee",[]):check(Arms.has(id),"%s carries a new %s"%[kind,id])
	var layers:=Attire.covers({"a":Attire.known.h_shirt_male,"b":Attire.known.h_tunic_male,"c":Attire.known.h_mailshirt_male})
	check(layers.a.x<9. and layers.a.y>1.3 and layers.a.z>.5,"The shirt is hidden under the tunic")
	check(layers.c==Vector4(9,0,0,0),"The top layer is whole")
	check(not Attire.military("bronze_spearman",1,Color.RED,"standard","standard",{"attire":{"pieces":{"belt":{"id":"belt"}}}}).pieces.has("belt"),"No belt sticks through a cuirass")
	# Weapons keep their reach and the bow its string.
	for id: String in Arms.ERA:
		var box:=Arms.weapon(id,Transform3D.IDENTITY,"test").get_aabb();var old:=Arsenal.Builder.new(true);Arsenal.build(old,id);var was: AABB=old.commit(Transform3D.IDENTITY,false).get_aabb()
		check(absf(box.end.z-was.end.z)<.14 and absf(box.position.z-was.position.z)<.14,"%s keeps its length %s %s"%[id,box,was])
	check(Arsenal.static_mesh("bow_long","L").has_meta("string_tips"),"The longbow can be strung")
	# Designs: only what the armoury can make, unchanged by a second cleaning.
	var wild:={"attire":{"pieces":{"head":{"id":"hat_great","c1":"red"},"armor":{"id":"mailshirt","trim":"diamond","x":1},"torso":{"c1":"#7a2f28","pat":"plaid"},"hat":{}},"hair":"suebian","beard":"laser","weapon":"halberd","shield":{"shape":"round","field":"rays","c1":"#112233","mark":"star"},"other":2},"stats":9}
	var clean:=Rules.clean("infantry",wild)
	check(not clean.has("stats") and not clean.attire.has("other") and not clean.attire.has("beard") and not clean.attire.has("weapon"),"Unknown choices are dropped")
	check(not clean.attire.pieces.has("head") and clean.attire.pieces.armor=={"id":"mailshirt","trim":"diamond"},"A later helmet cannot be ordered early: %s"%str(clean))
	check(Rules.clean("infantry",clean)==clean,"Cleaning twice changes nothing")
	check(Rules.clean("musketeer",wild).get("attire",{}).is_empty(),"Later ages keep their own workshop")
	check(Rules.pattern_cost("infantry",{"attire":{"pieces":{"armor":{"id":"mailshirt"}}}}).is_empty(),"The ordinary cut costs nothing extra")
	check(float(Rules.pattern_cost("infantry",{"attire":{"pieces":{"armor":{"id":"cuirass"}}}}).get("bronze",0))>=1.,"Another cuirass takes bronze")
	check(Attire.military("infantry",2,Color.RED,"standard","standard",Rules.clean("infantry",{"body":"mil_mail_shirt"})).pieces.has("armor"),"A design from an older save still arms the man")
	# The armoury screen.
	var saved: Array=[]
	var shop: Window=load("res://scripts/attire_workshop.gd").new();root.add_child(shop)
	shop.pattern_selected.connect(func(s):saved.append(s))
	shop.open("man_at_arms",0,"standard","standard",{})
	for slot: String in shop.tab_buttons:shop.show_part(slot);check(shop.page.get_child_count()>0,"Page "+slot)
	shop.show_part("outer");shop.set_piece({"id":"coatplates"},true);shop.set_piece({"c1":"#2f4a68"})
	check(shop.draft.attire.pieces.outer=={"id":"coatplates","c1":"#2f4a68"},"A choice and its dye are kept")
	shop.undo_button.pressed.emit();check(not shop.draft.attire.pieces.outer.has("c1"),"Undo takes back one step")
	for i in 30:
		var kit: Dictionary=shop.generate();check(Rules.clean("man_at_arms",kit)==kit and not kit.attire.pieces.is_empty(),"A random kit can be ordered")
		shop.change(kit)
	shop.confirmed.emit();check(saved.size()==1 and saved[0]==Rules.clean("man_at_arms",shop.draft),"The chosen design reaches the city")
	print("HERITAGE_ATTIRE checks=%d failures=%d"%[checks,failures])
	quit(1 if failures else 0)
