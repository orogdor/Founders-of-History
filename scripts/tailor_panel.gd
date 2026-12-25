extends Control
## Rätsepa maja: linlaste riiete kujundamine (rõivadisaineri mänguversioon).
## Iga pesa (särk, kuub, püksid, ...) jaoks valitakse rõivas ajastu kataloogist ning muudetakse kangast:
## materjal, värvid, muster, äärepael, pisted ja niit, kudumisviis ning kulumine.
## open_tailor(city_age, saved) -> salvestamisel signaal accepted({"<ajastu>_male": kujundus, "<ajastu>_female": kujundus}).

signal accepted(designs: Dictionary)
signal cancelled

const Ui=preload("res://scripts/ui_theme.gd")
const Clothing=preload("res://scripts/clothing_economy.gd")
const Tailor=preload("res://scripts/tailor_outfits.gd")
const Humans=preload("res://scripts/human_factory.gd")
const Motion=preload("res://scripts/human_motion.gd")
const ERA_NAMES:=["Stone Age","Bronze Age","Iron Age","Middle Ages","Renaissance","Industrial Age","Modern Age"]
const METALS:=[["bronze","Bronze","#b9853f",[1,2]],["iron","Iron","#8d9196",[2]],["silver","Silver","#c9ccd0",[2]]]

var era:=0
var quality:=0
var order_summary: Label
var sex:="male"
var designs: Dictionary={}
var slot:=""
var person: Node3D
var motion:=Motion.new()
var clock:=0.0
var pivot: Node3D
var slot_list: VBoxContainer
var fabric_box: VBoxContainer
var title: Label

func label_for(source: String) -> String:
	return preload("res://scripts/wardrobe_text.gd").label(source)

func open_tailor(city_age: int,saved: Dictionary,tier:=0) -> bool:
	era=clampi(city_age,0,6)
	quality=clampi(tier,0,Clothing.quality_cap(era))
	for s in ["male","female"]:
		var k:=Tailor.key_of(era,s)
		designs[s]=saved[k].duplicate(true) if saved.has(k) else Tailor.standard(era,s)
	if not Tailor.has_era(era,"male"):return false
	build_ui();show_person();rebuild_side()
	return true

func build_ui() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT);mouse_filter=Control.MOUSE_FILTER_STOP
	theme=Ui.shared()
	# One great window that fills the screen, like the technology tree.
	var bg:=Panel.new();var frame:=Ui.window_box(0);frame.out=0.0;frame.ground_in=6.0;frame.shade=0.0
	bg.add_theme_stylebox_override("panel",frame);bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT);add_child(bg)
	var root:=VBoxContainer.new();root.add_theme_constant_override("separation",12);root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT);root.offset_left=44;root.offset_right=-44;root.offset_top=32;root.offset_bottom=-36;add_child(root)
	var head:=HFlowContainer.new();head.add_theme_constant_override("h_separation",8);root.add_child(head)
	title=Ui.heading("",25);title.size_flags_horizontal=Control.SIZE_EXPAND_FILL;head.add_child(title)
	for pair in [["male","Man"],["female","Woman"]]:
		var b:=Button.new();b.text=label_for(pair[1]);b.toggle_mode=true;b.name="sex_"+pair[0];b.pressed.connect(func():sex=pair[0];show_person();rebuild_side());head.add_child(b)
	var std:=Button.new();std.text="Standard";std.tooltip_text=label_for("Everyday clothing of this period");std.pressed.connect(func():designs[sex]=Tailor.standard(era,sex);refresh_person();rebuild_side());head.add_child(std)
	var rnd:=Button.new();rnd.text=label_for("Randomise colours");rnd.pressed.connect(func():designs[sex]=Tailor.varied(designs[sex],randi());refresh_person();rebuild_side());head.add_child(rnd)
	var cancel:=Button.new();cancel.text=label_for("Cancel");cancel.pressed.connect(func():cancelled.emit();queue_free());head.add_child(cancel)
	var save:=Button.new();save.text=label_for("Order outfits");save.pressed.connect(accept);Ui.make_primary(save);head.add_child(save)
	var body:=BoxContainer.new();body.size_flags_vertical=Control.SIZE_EXPAND_FILL;body.add_theme_constant_override("separation",12);root.add_child(body)
	var view:=preload("res://scripts/wardrobe_preview.gd").new()
	view.size_flags_stretch_ratio=1.1
	body.add_child(view)
	pivot=view.pivot
	var side:=ScrollContainer.new();side.size_flags_horizontal=Control.SIZE_EXPAND_FILL;side.size_flags_vertical=Control.SIZE_EXPAND_FILL;side.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED;body.add_child(side)
	var reflow:=func():
		body.vertical=size.x<700. and size.y>size.x*.82
		view.size_flags_stretch_ratio=.78 if body.vertical else 1.1
	resized.connect(reflow)
	reflow.call()
	var col:=VBoxContainer.new();col.size_flags_horizontal=Control.SIZE_EXPAND_FILL;col.add_theme_constant_override("separation",6);side.add_child(col)
	var presets:=HBoxContainer.new()
	col.add_child(presets)
	var outfits:=MenuButton.new()
	outfits.name="Ensembles"
	outfits.text=tr("Try an outfit")+"  ▾"
	outfits.tooltip_text=tr("Replace the preview for the selected model")
	for style in ["Everyday clothes","Market day","Travel clothes"]:
		outfits.get_popup().add_item(tr(style))
	outfits.get_popup().index_pressed.connect(func(i):
		designs[sex]=Tailor.ensemble(era,sex,i)
		slot="kuub" if designs[sex].pieces.has("kuub") else "alus"
		refresh_person()
		rebuild_side())
	outfits.flat=false
	presets.add_child(outfits)
	var quality_picker:=OptionButton.new()
	quality_picker.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	quality_picker.fit_to_longest_item=false
	quality_picker.clip_text=true
	for i in range(Clothing.quality_cap(era)+1):quality_picker.add_item(label_for(Clothing.LEVELS[i]))
	quality_picker.select(quality)
	quality_picker.item_selected.connect(func(i):quality=i;refresh_order_summary())
	presets.add_child(quality_picker)
	order_summary=Label.new();order_summary.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART;col.add_child(order_summary)
	slot_list=VBoxContainer.new();col.add_child(slot_list)
	col.add_child(HSeparator.new())
	fabric_box=VBoxContainer.new();fabric_box.add_theme_constant_override("separation",4);col.add_child(fabric_box)

func _process(delta: float) -> void:
	if pivot==null:return
	clock+=delta
	if is_instance_valid(person):motion.apply(person,clock,false,"")

func show_person() -> void:
	if is_instance_valid(person):person.queue_free()
	# Each body has a different animation player. Reusing the last clip
	# name would leave a newly instantiated body in its bind pose.
	motion=Motion.new()
	motion.base_idle="idle"
	person=Humans.create("man" if sex=="male" else "woman",era,"",5 if sex=="male" else 8)
	person.scale=Vector3.ONE*1.66;pivot.add_child(person)
	var model: Node3D=person.get_node("Body")
	Tailor.apply(model,designs[sex])
	motion.apply(person,clock,false,"")
	for b in ["male","female"]:
		var btn: Button=find_child("sex_"+b,true,false)
		if btn!=null:btn.button_pressed=b==sex
	title.text=label_for("Tailor’s workshop · %s")%label_for(ERA_NAMES[era])

func refresh_person() -> void:
	if is_instance_valid(person):Tailor.apply(person.get_node("Body"),designs[sex])

func design() -> Dictionary:
	return designs[sex]

func rebuild_side() -> void:
	for c in slot_list.get_children():c.queue_free()
	var slots:=Tailor.slots_for(era,sex)
	if slot=="" or not slots.any(func(s):return s[0]==slot):slot=str(slots[0][0]) if not slots.is_empty() else ""
	for s in slots:
		var row:=HBoxContainer.new();slot_list.add_child(row)
		var pick:=Button.new();pick.text=label_for(s[1]);pick.toggle_mode=true;pick.button_pressed=s[0]==slot;pick.custom_minimum_size.x=150
		pick.pressed.connect(func():slot=s[0];rebuild_side());row.add_child(pick)
		var opt:=OptionButton.new();opt.fit_to_longest_item=false;opt.clip_text=true;opt.size_flags_horizontal=Control.SIZE_EXPAND_FILL;row.add_child(opt)
		var list:=Tailor.variants(era,sex,s[0]);var cur:=str(design().pieces.get(s[0],{}).get("id",""))
		var have_none:=false
		for v in list:
			opt.add_item(label_for(str(v.get("name",""))));opt.set_item_metadata(opt.item_count-1,str(v.get("id","")))
			if str(v.get("id",""))=="":have_none=true
			if str(v.get("id",""))==cur:opt.select(opt.item_count-1)
		if not have_none:
			opt.add_item(label_for("None"));opt.set_item_metadata(opt.item_count-1,"")
			if cur=="":opt.select(opt.item_count-1)
		opt.item_selected.connect(func(i):
			var id:=str(opt.get_item_metadata(i))
			if id=="":design().pieces.erase(s[0])
			else:design().pieces[s[0]]={"id":id,"f":Tailor.variant(era,sex,id).get("f",{}).duplicate(true)}
			design().custom=true;slot=s[0];refresh_person();rebuild_side())
	rebuild_fabric()

func rebuild_fabric() -> void:
	refresh_order_summary()
	for c in fabric_box.get_children():c.queue_free()
	var piece: Dictionary=design().pieces.get(slot,{})
	if str(piece.get("id","")).is_empty():
		add_label("Choose a garment from the list.");return
	var v:=Tailor.variant(era,sex,str(piece.id));var f: Dictionary=piece.f
	if v.has("cuts"):
		add_choice(tr("Pattern cut"),[["",tr("Original cut")],["short",tr("Raised hem")],["full",tr("Fuller hem")]],str(f.get("cut","")),func(k):
			if k=="":f.erase("cut")
			else:f.cut=k
			changed(false))
	var t:=Tailor.tables();var mats: Dictionary=t.get("materials",{})
	add_heading(label_for("Fabric for %s") % label_for(str(v.get("name",""))))
	var cur_mat: Dictionary=mats.get(str(f.get("mat","wool")),{})
	var hard:=int(cur_mat.get("code",0)) in [6,7,8,17]
	var mat_opts: Array=[]
	for k in mats:
		var m: Dictionary=mats[k]
		if not Tailor.era_ok(m.get("eras",[]),era):continue
		if (int(m.code) in [6,7,8,17])!=hard:continue
		mat_opts.append([k,str(m.name)])
	add_choice("Material",mat_opts,str(f.get("mat","")),func(k):f.mat=k;changed(true))
	var dyes: Array=[]
	if hard and cur_mat.has("metal"):dyes=[["#b9853f","Bronze"],["#8d9196","Iron"],["#c9ccd0","Silver"]]
	else:
		for d in t.get("dyes",[]):
			if Tailor.era_ok(d[2],era):dyes.append([d[0],d[1]])
	add_swatches("Main colour",dyes,f,"c1")
	var pats: Array=[]
	for p in t.get("patterns",[]):
		if Tailor.era_ok(p[3],era) and (p.size()<5 or str(p[4])!="armor") and str(p[0])!="alt":pats.append([p[0],p[1]])
	if not hard:
		add_choice("Pattern",pats,str(f.get("pat","plain")),func(k):f.pat=k;changed(true))
		if str(f.get("pat","plain"))!="plain":
			add_swatches("Secondary colour",dyes,f,"c2")
			add_slider("Pattern scale",f,"scale",0.02,0.2)
		if slot in ["kuub","alus"]:
			var fronts: Array=[["0","Plain front"]]
			for i in 3:fronts.append([str(1+era*3+i),Tailor.Town.FRONTS[era][i]])
			add_choice("Front detail",fronts,str(absi(int(f.get("embroidery",0)))),func(k):
				if k=="0":f.erase("embroidery")
				else:f.embroidery=int(k)*(-1 if sex=="female" else 1)
				changed(true))
		var trims: Array=[]
		for p in t.get("trims",[]):
			if Tailor.era_ok(p[3],era):trims.append([p[0],p[1]])
		add_choice("Edging",trims,str(f.get("trim","none")),func(k):f.trim=k;changed(true))
		if str(f.get("trim","none"))!="none" or f.has("embroidery") or f.has("panel"):
			add_swatches("Edging colour",dyes,f,"t1")
			add_swatches("Secondary edging colour",dyes,f,"t2")
		if str(f.get("trim","none"))!="none":
			add_slider("Edging width",f,"trimW",0.008,0.07)
		var sts: Array=[]
		for p in t.get("stitches",[]):
			if Tailor.era_ok(p[3],era):sts.append([p[0],p[1]])
		add_choice("Seams",sts,str(f.get("stitch","none")),func(k):f.stitch=k;changed(true))
		if str(f.get("stitch","none"))!="none":
			var th: Array=[]
			for p in t.get("threads",[]):
				if Tailor.era_ok(p[2],era):th.append([p[0],p[1]])
			add_swatches("Thread",th,f,"st")
		if str(f.get("mat",""))in ["wool","linen","cotton","twill","denim"]:
			var wv: Array=[]
			for p in t.get("weaves",[]):
				if Tailor.era_ok(p[3],era):wv.append([p[0],p[1]])
			add_choice("Weave",wv,str(f.get("weave","plain")),func(k):f.weave=k;changed(true))
	if slot in ["alus","kuub","ule","pell"] and not hard:
		add_choice(tr("Fastening"),Clothing.Construction.choices("closure",era),str(f.get("closure","none")),func(k):f.closure=k;changed(false))
		add_choice(tr("Lining"),Clothing.Construction.choices("lining",era),str(f.get("lining","none")),func(k):f.lining=k;changed(false))
	var has_metal:=false
	for m in v.get("meshes",[]):
		if str(m.role)=="metal":has_metal=true
	if has_metal:
		var ms: Array=[]
		for m in METALS:
			if Tailor.era_ok(m[3],era):ms.append([m[0],m[1]])
		if era==0:ms=[["bone","Bone"]]
		add_choice("Buckle and fittings",ms,str(f.get("metal","bronze")),func(k):f.metal=k;changed(true))
	add_slider("Wear",f,"wear",0.0,1.0)
	var all:=Button.new();all.text=label_for("Apply wear to the whole outfit");fabric_box.add_child(all)
	all.pressed.connect(func():
		for s in design().pieces:design().pieces[s].f.wear=float(f.get("wear",0.0))
		changed(false))

func changed(rebuild: bool) -> void:
	design().custom=true;refresh_person();refresh_order_summary()
	if rebuild:rebuild_fabric()

func add_heading(text: String) -> void:
	fabric_box.add_child(Ui.heading(label_for(text),18))

func add_label(text: String) -> void:
	var l:=Label.new();l.text=label_for(text);l.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART;fabric_box.add_child(l)

func add_choice(label: String,options: Array,current: String,on_pick: Callable) -> void:
	var row:=HBoxContainer.new();fabric_box.add_child(row)
	var l:=Label.new();l.text=label_for(label);l.custom_minimum_size.x=150;row.add_child(l)
	var opt:=OptionButton.new();opt.fit_to_longest_item=false;opt.clip_text=true;opt.size_flags_horizontal=Control.SIZE_EXPAND_FILL;row.add_child(opt)
	for o in options:
		opt.add_item(label_for(str(o[1])));opt.set_item_metadata(opt.item_count-1,str(o[0]))
		if str(o[0])==current:opt.select(opt.item_count-1)
	opt.item_selected.connect(func(i):on_pick.call(str(opt.get_item_metadata(i))))

func add_swatches(label: String,colors: Array,f: Dictionary,key: String) -> void:
	var l:=Label.new();l.text=label_for(label);fabric_box.add_child(l)
	var flow:=HFlowContainer.new();flow.add_theme_constant_override("h_separation",4);flow.add_theme_constant_override("v_separation",4);fabric_box.add_child(flow)
	for c in colors:
		var b:=Button.new();b.custom_minimum_size=Vector2(30,30);b.tooltip_text=label_for(str(c[1]))
		var sb:=StyleBoxFlat.new();sb.bg_color=Color(str(c[0]));sb.set_corner_radius_all(15)
		var on:=str(f.get(key,"")).to_lower()==str(c[0]).to_lower()
		sb.border_color=Color(1,0.7,0.25) if on else Color(0,0,0,0.5);sb.set_border_width_all(3 if on else 1)
		for st in ["normal","hover","pressed","focus"]:b.add_theme_stylebox_override(st,sb)
		b.pressed.connect(func():f[key]=str(c[0]);changed(true))
		flow.add_child(b)

func add_slider(label: String,f: Dictionary,key: String,lo: float,hi: float) -> void:
	var row:=HBoxContainer.new();fabric_box.add_child(row)
	var l:=Label.new();l.text=label_for(label);l.custom_minimum_size.x=150;row.add_child(l)
	var s:=HSlider.new();s.min_value=lo;s.max_value=hi;s.step=(hi-lo)/100.0;s.value=float(f.get(key,lo));s.size_flags_horizontal=Control.SIZE_EXPAND_FILL;row.add_child(s)
	s.value_changed.connect(func(x):f[key]=x;changed(false))

func refresh_order_summary() -> void:
	if not is_instance_valid(order_summary):return
	var order: Dictionary={}
	for k in designs:order[Tailor.key_of(era,k)]=designs[k]
	var quote:=Clothing.recipe(era,quality,order,Clothing.BATCH)
	order_summary.text=label_for("5 outfits · quality %.0f/100\n%s\nIf a dye is unavailable, the tailor uses the natural colour.") % [float(quote.quality),Clothing.cost_text(quote.cost)]
	order_summary.text+="\n"+tr("Workshop time at full staffing: %.0f s")%float(quote.work)

func accept() -> void:
	var out: Dictionary={}
	for s in ["male","female"]:
		var d: Dictionary=designs[s].duplicate(true);d.custom=true;d.era=era;d.sex=s
		out[Tailor.key_of(era,s)]=d
	accepted.emit(out);queue_free()
