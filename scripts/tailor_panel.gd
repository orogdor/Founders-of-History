extends Control
## Rätsepa maja: linlaste riiete kujundamine (rõivadisaineri mänguversioon).
## Iga pesa (särk, kuub, püksid, ...) jaoks valitakse rõivas ajastu kataloogist ning muudetakse kangast:
## materjal, värvid, muster, äärepael, pisted ja niit, kudumisviis ning kulumine.
## open_tailor(city_age, saved) -> salvestamisel signaal accepted({"<ajastu>_male": kujundus, "<ajastu>_female": kujundus}).

signal accepted(designs: Dictionary)
signal cancelled

const Clothing=preload("res://scripts/clothing_economy.gd")
const Tailor=preload("res://scripts/tailor_outfits.gd")
const Humans=preload("res://scripts/human_factory.gd")
const Motion=preload("res://scripts/human_motion.gd")
const ERA_NAMES:=["Kiviaeg","Pronksiaeg","Rauaaeg"]
const METALS:=[["bronze","Pronks","#b9853f",[1,2]],["iron","Raud","#8d9196",[2]],["silver","Hõbe","#c9ccd0",[2]]]

var era:=0
var quality:=0
var order_summary: Label
var sex:="male"
var designs: Dictionary={}
var slot:=""
var note:=""
var person: Node3D
var motion:=Motion.new()
var clock:=0.0
var yaw:=0.35
var dragging:=false
var viewport: SubViewport
var camera: Camera3D
var pivot: Node3D
var slot_list: VBoxContainer
var fabric_box: VBoxContainer
var title: Label

func open_tailor(city_age: int,saved: Dictionary,tier:=0) -> bool:
	era=clampi(city_age,0,2)
	quality=clampi(tier,0,Clothing.quality_cap(era))
	if city_age>2:note="Hilisemate ajastute rõivad tulevad hiljem; praegu kujundad rauaaja riideid."
	for s in ["male","female"]:
		var k:=Tailor.key_of(era,s)
		designs[s]=saved[k].duplicate(true) if saved.has(k) else Tailor.standard(era,s)
	if not Tailor.has_era(era,"male"):return false
	build_ui();show_person();rebuild_side()
	return true

func build_ui() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT);mouse_filter=Control.MOUSE_FILTER_STOP
	var bg:=ColorRect.new();bg.color=Color(0.07,0.075,0.085,0.97);bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT);add_child(bg)
	var root:=VBoxContainer.new();root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT);root.offset_left=14;root.offset_right=-14;root.offset_top=10;root.offset_bottom=-10;add_child(root)
	var head:=HBoxContainer.new();root.add_child(head)
	title=Label.new();title.add_theme_font_size_override("font_size",22);title.size_flags_horizontal=Control.SIZE_EXPAND_FILL;head.add_child(title)
	for pair in [["male","Mees"],["female","Naine"]]:
		var b:=Button.new();b.text=pair[1];b.toggle_mode=true;b.name="sex_"+pair[0];b.pressed.connect(func():sex=pair[0];show_person();rebuild_side());head.add_child(b)
	var std:=Button.new();std.text="Standard";std.tooltip_text="Ajastu tavapärane riietus";std.pressed.connect(func():designs[sex]=Tailor.standard(era,sex);show_person();rebuild_side());head.add_child(std)
	var rnd:=Button.new();rnd.text="Juhuslikud värvid";rnd.pressed.connect(func():designs[sex]=Tailor.varied(designs[sex],randi());show_person();rebuild_side());head.add_child(rnd)
	var cancel:=Button.new();cancel.text="Loobu";cancel.pressed.connect(func():cancelled.emit();queue_free());head.add_child(cancel)
	var save:=Button.new();save.text="Telli rõivad";save.pressed.connect(accept);head.add_child(save)
	var body:=HBoxContainer.new();body.size_flags_vertical=Control.SIZE_EXPAND_FILL;body.add_theme_constant_override("separation",12);root.add_child(body)
	var view:=SubViewportContainer.new();view.stretch=true;view.size_flags_horizontal=Control.SIZE_EXPAND_FILL;view.size_flags_stretch_ratio=1.1;body.add_child(view)
	view.gui_input.connect(view_input)
	viewport=SubViewport.new();viewport.own_world_3d=true;viewport.msaa_3d=Viewport.MSAA_4X;view.add_child(viewport)
	var world:=Node3D.new();viewport.add_child(world)
	var env:=WorldEnvironment.new();var e:=Environment.new();e.background_mode=Environment.BG_COLOR;e.background_color=Color(0.16,0.17,0.19)
	e.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR;e.ambient_light_color=Color("b8c2cc");e.ambient_light_energy=0.7;e.tonemap_mode=Environment.TONE_MAPPER_ACES;e.tonemap_exposure=0.85;env.environment=e;world.add_child(env)
	var sun:=DirectionalLight3D.new();sun.rotation_degrees=Vector3(-38,30,0);sun.light_color=Color("fff1dc");sun.shadow_enabled=true;world.add_child(sun)
	var fill:=DirectionalLight3D.new();fill.rotation_degrees=Vector3(-15,200,0);fill.light_energy=0.35;fill.light_color=Color("c8d6ff");world.add_child(fill)
	var ground:=MeshInstance3D.new();var disc:=CylinderMesh.new();disc.top_radius=1.4;disc.bottom_radius=1.4;disc.height=0.02;ground.mesh=disc;ground.position.y=-0.01
	var gm:=StandardMaterial3D.new();gm.albedo_color=Color(0.3,0.28,0.25);ground.material_override=gm;world.add_child(ground)
	pivot=Node3D.new();world.add_child(pivot)
	camera=Camera3D.new();camera.fov=30;world.add_child(camera);camera.position=Vector3(0,1.5,4.6);camera.look_at(Vector3(0,1.38,0))
	var side:=ScrollContainer.new();side.size_flags_horizontal=Control.SIZE_EXPAND_FILL;side.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED;body.add_child(side)
	var col:=VBoxContainer.new();col.size_flags_horizontal=Control.SIZE_EXPAND_FILL;col.add_theme_constant_override("separation",6);side.add_child(col)
	if note!="":
		var n:=Label.new();n.text=note;n.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART;n.modulate=Color(1,0.85,0.6);col.add_child(n)
	var quality_picker:=OptionButton.new()
	for i in range(Clothing.quality_cap(era)+1):quality_picker.add_item(Clothing.LEVELS[i])
	quality_picker.select(quality)
	quality_picker.item_selected.connect(func(i):quality=i;refresh_order_summary())
	col.add_child(quality_picker)
	order_summary=Label.new();order_summary.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART;col.add_child(order_summary)
	slot_list=VBoxContainer.new();col.add_child(slot_list)
	col.add_child(HSeparator.new())
	fabric_box=VBoxContainer.new();fabric_box.add_theme_constant_override("separation",4);col.add_child(fabric_box)

func view_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT:dragging=event.pressed
	elif event is InputEventScreenTouch:dragging=event.pressed
	elif (event is InputEventMouseMotion and dragging) or event is InputEventScreenDrag:yaw+=event.relative.x*0.01
	if event is InputEventMouseButton and event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
		var d:=clampf(camera.position.z+(-0.4 if event.button_index==MOUSE_BUTTON_WHEEL_UP else 0.4),1.6,6.0)
		var t:=inverse_lerp(1.6,6.0,d)
		camera.position=Vector3(0,lerpf(2.55,1.5,t),d);camera.look_at(Vector3(0,lerpf(2.45,1.3,t),0))

func _process(delta: float) -> void:
	if pivot==null:return
	clock+=delta;pivot.rotation.y=yaw
	if is_instance_valid(person):motion.apply(person,clock,false,"")

func show_person() -> void:
	if is_instance_valid(person):person.queue_free()
	person=Humans.create("man" if sex=="male" else "woman",era,"",5 if sex=="male" else 8)
	person.scale=Vector3.ONE*1.66;pivot.add_child(person)
	var model: Node3D=person.get_node("Body")
	Tailor.apply(model,designs[sex])
	for b in ["male","female"]:
		var btn: Button=find_child("sex_"+b,true,false)
		if btn!=null:btn.button_pressed=b==sex
	title.text="Rätsepa maja · %s · %s" % [ERA_NAMES[era],"mehed" if sex=="male" else "naised"]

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
		var pick:=Button.new();pick.text=str(s[1]);pick.toggle_mode=true;pick.button_pressed=s[0]==slot;pick.custom_minimum_size.x=150
		pick.pressed.connect(func():slot=s[0];rebuild_side());row.add_child(pick)
		var opt:=OptionButton.new();opt.size_flags_horizontal=Control.SIZE_EXPAND_FILL;row.add_child(opt)
		var list:=Tailor.variants(era,sex,s[0]);var cur:=str(design().pieces.get(s[0],{}).get("id",""))
		var have_none:=false
		for v in list:
			opt.add_item(str(v.get("name","")));opt.set_item_metadata(opt.item_count-1,str(v.get("id","")))
			if str(v.get("id",""))=="":have_none=true
			if str(v.get("id",""))==cur:opt.select(opt.item_count-1)
		if not have_none:
			opt.add_item("Puudub");opt.set_item_metadata(opt.item_count-1,"")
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
	if piece.is_empty():
		add_label("Selles pesas pole rõivast. Vali loendist rõivas.");return
	var v:=Tailor.variant(era,sex,str(piece.id));var f: Dictionary=piece.f
	var t:=Tailor.tables();var mats: Dictionary=t.get("materials",{})
	add_heading("%s – kangas" % str(v.get("name","")))
	var cur_mat: Dictionary=mats.get(str(f.get("mat","wool")),{})
	var hard:=int(cur_mat.get("code",0)) in [6,7,8]
	var mat_opts: Array=[]
	for k in mats:
		var m: Dictionary=mats[k]
		if not Tailor.era_ok(m.get("eras",[]),era):continue
		if (int(m.code) in [6,7,8])!=hard:continue
		mat_opts.append([k,str(m.name)])
	add_choice("Materjal",mat_opts,str(f.get("mat","")),func(k):f.mat=k;changed(true))
	var dyes: Array=[]
	if hard and cur_mat.has("metal"):dyes=[["#b9853f","Pronks"],["#8d9196","Raud"],["#c9ccd0","Hõbe"]]
	else:
		for d in t.get("dyes",[]):
			if Tailor.era_ok(d[2],era):dyes.append([d[0],d[1]])
	add_swatches("Põhivärv",dyes,f,"c1")
	var pats: Array=[]
	for p in t.get("patterns",[]):
		if Tailor.era_ok(p[3],era) and (p.size()<5 or str(p[4])!="armor") and str(p[0])!="alt":pats.append([p[0],p[1]])
	if not hard:
		add_choice("Muster",pats,str(f.get("pat","plain")),func(k):f.pat=k;changed(true))
		if str(f.get("pat","plain"))!="plain":
			add_swatches("Teine värv",dyes,f,"c2")
			add_slider("Mustri suurus",f,"scale",0.02,0.2)
		var trims: Array=[]
		for p in t.get("trims",[]):
			if Tailor.era_ok(p[3],era):trims.append([p[0],p[1]])
		add_choice("Äärepael",trims,str(f.get("trim","none")),func(k):f.trim=k;changed(true))
		if str(f.get("trim","none"))!="none":
			add_swatches("Paela värv",dyes,f,"t1")
			add_swatches("Paela teine värv",dyes,f,"t2")
			add_slider("Paela laius",f,"trimW",0.008,0.07)
		var sts: Array=[]
		for p in t.get("stitches",[]):
			if Tailor.era_ok(p[3],era):sts.append([p[0],p[1]])
		add_choice("Õmblused",sts,str(f.get("stitch","none")),func(k):f.stitch=k;changed(true))
		if str(f.get("stitch","none"))!="none":
			var th: Array=[]
			for p in t.get("threads",[]):
				if Tailor.era_ok(p[2],era):th.append([p[0],p[1]])
			add_swatches("Niit",th,f,"st")
		if str(f.get("mat",""))in ["wool","linen"]:
			var wv: Array=[]
			for p in t.get("weaves",[]):
				if Tailor.era_ok(p[3],era):wv.append([p[0],p[1]])
			add_choice("Kudumisviis",wv,str(f.get("weave","plain")),func(k):f.weave=k;changed(true))
	var has_metal:=false
	for m in v.get("meshes",[]):
		if str(m.role)=="metal":has_metal=true
	if has_metal:
		var ms: Array=[]
		for m in METALS:
			if era in m[3]:ms.append([m[0],m[1]])
		if era==0:ms=[["bone","Luu"]]
		add_choice("Pannal / metallosad",ms,str(f.get("metal","bronze")),func(k):f.metal=k;changed(true))
	add_slider("Kulumine",f,"wear",0.0,1.0)
	var all:=Button.new();all.text="Sama kulumine kõigile rõivastele";fabric_box.add_child(all)
	all.pressed.connect(func():
		for s in design().pieces:design().pieces[s].f.wear=float(f.get("wear",0.0))
		changed(false))

func changed(rebuild: bool) -> void:
	design().custom=true;refresh_person();refresh_order_summary()
	if rebuild:rebuild_fabric()

func add_heading(text: String) -> void:
	var l:=Label.new();l.text=text;l.add_theme_font_size_override("font_size",18);fabric_box.add_child(l)

func add_label(text: String) -> void:
	var l:=Label.new();l.text=text;l.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART;fabric_box.add_child(l)

func add_choice(label: String,options: Array,current: String,on_pick: Callable) -> void:
	var row:=HBoxContainer.new();fabric_box.add_child(row)
	var l:=Label.new();l.text=label;l.custom_minimum_size.x=150;row.add_child(l)
	var opt:=OptionButton.new();opt.size_flags_horizontal=Control.SIZE_EXPAND_FILL;row.add_child(opt)
	for o in options:
		opt.add_item(str(o[1]));opt.set_item_metadata(opt.item_count-1,str(o[0]))
		if str(o[0])==current:opt.select(opt.item_count-1)
	opt.item_selected.connect(func(i):on_pick.call(str(opt.get_item_metadata(i))))

func add_swatches(label: String,colors: Array,f: Dictionary,key: String) -> void:
	var l:=Label.new();l.text=label;fabric_box.add_child(l)
	var flow:=HFlowContainer.new();flow.add_theme_constant_override("h_separation",4);flow.add_theme_constant_override("v_separation",4);fabric_box.add_child(flow)
	for c in colors:
		var b:=Button.new();b.custom_minimum_size=Vector2(30,30);b.tooltip_text=str(c[1])
		var sb:=StyleBoxFlat.new();sb.bg_color=Color(str(c[0]));sb.set_corner_radius_all(15)
		var on:=str(f.get(key,"")).to_lower()==str(c[0]).to_lower()
		sb.border_color=Color(1,0.7,0.25) if on else Color(0,0,0,0.5);sb.set_border_width_all(3 if on else 1)
		for st in ["normal","hover","pressed","focus"]:b.add_theme_stylebox_override(st,sb)
		b.pressed.connect(func():f[key]=str(c[0]);changed(true))
		flow.add_child(b)

func add_slider(label: String,f: Dictionary,key: String,lo: float,hi: float) -> void:
	var row:=HBoxContainer.new();fabric_box.add_child(row)
	var l:=Label.new();l.text=label;l.custom_minimum_size.x=150;row.add_child(l)
	var s:=HSlider.new();s.min_value=lo;s.max_value=hi;s.step=(hi-lo)/100.0;s.value=float(f.get(key,lo));s.size_flags_horizontal=Control.SIZE_EXPAND_FILL;row.add_child(s)
	s.value_changed.connect(func(x):f[key]=x;changed(false))

func refresh_order_summary() -> void:
	if not is_instance_valid(order_summary):return
	var order: Dictionary={}
	for k in designs:order[Tailor.key_of(era,k)]=designs[k]
	var quote:=Clothing.recipe(era,quality,order,Clothing.BATCH)
	order_summary.text="5 komplekti · kvaliteet %.0f/100\n%s\nPuuduva värvi korral kasutab rätsep looduslikku tooni." % [float(quote.quality),Clothing.cost_text(quote.cost)]

func accept() -> void:
	var out: Dictionary={}
	for s in ["male","female"]:
		var d: Dictionary=designs[s].duplicate(true);d.custom=true;d.era=era;d.sex=s
		out[Tailor.key_of(era,s)]=d
	accepted.emit(out);queue_free()
