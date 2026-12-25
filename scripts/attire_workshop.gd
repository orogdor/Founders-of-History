extends ConfirmationDialog
## The armoury of the first four ages: choose every piece of a unit's kit from its picture, dye it,
## band it, paint the shield, pick the weapon, the hair and the beard, and see the soldier at once.
## Looks only; prices come from wardrobe_issue.gd and fighting values never change.
signal pattern_selected(spec: Dictionary)
signal design_book_selected(spec: Array[Dictionary])
const Rules=preload("res://scripts/wardrobe_issue.gd")
const Attire=preload("res://scripts/attire.gd")
const Hair=preload("res://scripts/hairdo.gd")
const Arms=preload("res://scripts/heritage_arms.gd")
const Arsenal=preload("res://scripts/weapon_arsenal.gd")
const Humans=preload("res://scripts/human_factory.gd")
const Clothes=preload("res://scripts/clothing_economy.gd")
const Preview=preload("res://scripts/wardrobe_preview.gd")
const DesignBook=preload("res://scripts/equipment_design_book.gd")
const Motion=preload("res://scripts/human_motion.gd")
const Rig=preload("res://scripts/human_rig.gd")
const Curl=preload("res://scripts/armorial_art.gd")
const Thumbs=preload("res://scripts/attire_thumbs.gd")
const Ui=preload("res://scripts/ui_theme.gd")
const Text=preload("res://scripts/wardrobe_text.gd")
const AGES:=["Stone Age","Bronze Age","Iron Age","Middle Ages"]
const PARTS:=[["head","Headgear"],["coif","Mail coif"],["hair","Hair and beard"],["neck","Neck"],["torso","Tunic"],["armor","Armour"],["armarm","Shoulders"],["arms","Arms"],["outer","Over the armour"],["belt","Belt"],["legs","Legs"],["socks","Leg guards"],["feet","Footwear"],["weapon","Weapon"],["shield","Shield"]]
const PART_NAMES:={"torso":"Tunic","outer":"Cloak or surcoat"}
const VIEW:={"head":[1.68,1.55],"coif":[1.60,1.6],"hair":[1.68,1.45],"neck":[1.45,1.6],"torso":[1.10,2.8],"armor":[1.18,2.5],"armarm":[1.36,1.9],"arms":[1.12,2.4],"outer":[1.0,3.6],"belt":[1.02,1.9],"legs":[.62,2.6],"socks":[.45,2.2],"feet":[.18,1.6],"weapon":[1.05,4.0],"shield":[1.05,3.2]}
const TRIM_NAMES:={"none":"No band","band":"Plain band","zigzag":"Zigzag band","diamond":"Diamond band","spiral":"Spiral band","stitch":"Stitched line"}
const PATTERN_NAMES:={"plain":"One colour","stripes":"Cross stripes","vstripes":"Long stripes","plaid":"Plaid","checks":"Checks","herring":"Herringbone","diamond":"Diamonds","dots":"Dots"}
const BADGE_NAMES:={"none":"No emblem","cross":"Cross","chevron":"Chevron","ring":"Ring","bars":"Bars","tower":"Tower","star":"Star"}
## Natural hides and wools first, then what madder, woad, weld, walnut and lichen can give.
const DYES:=[
	["#a87d50","#8d6540","#7a5637","#5b4532","#b48a5c","#d2b997","#7a3226","#8a6a2c","#3d352c","#6c6a58"],
	["#d9ceb4","#8d7a5f","#6e5a47","#4a3f36","#7c4a34","#7a3226","#8a6a3c","#b08a3c","#5c6a44","#4a5f73","#3f4a55","#59402c"],
	["#d9ceb4","#8d7a5f","#59504a","#3a322c","#7a2f28","#94602f","#b08a3c","#5c6a44","#3e5238","#4a5f73","#2f4a68","#6a4058"],
	["#e2dac6","#8d7a5f","#4a3f3a","#2a2622","#7a2f28","#9a3a2a","#c39a4e","#8a6426","#4c6138","#2e4a3a","#2f4a68","#3a3f52","#5a3a52","#8d4a24"]]
var kind: String;var issue: String;var grade: String;var team: int;var era: int;var tempo:=1.
var draft: Dictionary
var undo: Array[Dictionary]=[]
var rng:=RandomNumberGenerator.new()
var preview:=Preview.new()
var thumbs:=Thumbs.new()
var designs:=DesignBook.new()
var actor: Node3D
var motion:=Motion.new()
var clock:=0.
var part:=""
var tabs:=HFlowContainer.new()
var page:=VBoxContainer.new()
var quote:=Label.new()
var undo_button:=Button.new()
var tab_buttons: Dictionary={}
var weapon_node:=MeshInstance3D.new()
var shield_node: MeshInstance3D
var held:=""

func open(unit_kind: String,unit_team: int,issue_name: String,quality: String,saved: Dictionary,game_tempo:=1.,saved_designs: Array=[]) -> void:
	kind=unit_kind;team=unit_team;issue=issue_name;grade=quality;tempo=game_tempo;era=Rules.era_of(kind);draft=Rules.clean(kind,saved);rng.randomize()
	title=tr("Equipment workshop")
	Ui.style_dialog(self,tr("Use this design"));get_cancel_button().text=tr("Cancel")
	transient=true;exclusive=true;wrap_controls=false
	var columns:=HBoxContainer.new();columns.add_theme_constant_override("separation",16);add_child(columns)
	columns.add_child(make_stage())
	var side:=VBoxContainer.new();side.size_flags_horizontal=Control.SIZE_EXPAND_FILL;side.size_flags_stretch_ratio=1.15;side.add_theme_constant_override("separation",8);columns.add_child(side)
	var name_line:=Label.new();name_line.text=Text.label(Clothes.DATA.data.troops.get(kind,{}).get("name",kind))+"  ·  "+Text.label(AGES[era])
	name_line.add_theme_font_override("font",Ui.title_font());name_line.add_theme_font_size_override("font_size",21);name_line.add_theme_color_override("font_color",Ui.TEXT_TITLE);side.add_child(name_line)
	tabs.add_theme_constant_override("h_separation",4);tabs.add_theme_constant_override("v_separation",4);side.add_child(tabs)
	var group:=ButtonGroup.new()
	for row in PARTS:
		if not has_part(row[0]):continue
		var b:=Button.new();b.text=tr(row[1]);b.toggle_mode=true;b.button_group=group;b.name="Part_"+row[0];b.pressed.connect(show_part.bind(row[0]));tabs.add_child(b);tab_buttons[row[0]]=b
	var scroll:=ScrollContainer.new();scroll.size_flags_vertical=Control.SIZE_EXPAND_FILL;scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED;side.add_child(scroll)
	page.size_flags_horizontal=Control.SIZE_EXPAND_FILL;page.add_theme_constant_override("separation",8);scroll.add_child(page)
	designs.build(kind,saved_designs);designs.apply_design.connect(func(value: Dictionary,_piece: String):change(value));side.add_child(designs)
	var bill:=PanelContainer.new();bill.add_theme_stylebox_override("panel",Ui.card_box());side.add_child(bill)
	quote.name="Quote";quote.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART;bill.add_child(quote)
	add_child(thumbs)
	actor=Humans.create("man",era,"",380,team,kind,issue,grade,draft);actor.name="WorkshopFigure";actor.scale=Vector3.ONE*1.66
	preview.pivot.add_child(actor);preview.pivot.add_child(weapon_node)
	draw()
	show_part("armor" if has_part("armor") else "torso")
	confirmed.connect(func():
		pattern_selected.emit(Rules.clean(kind,draft));design_book_selected.emit(DesignBook.scrub(designs.saved));queue_free())
	canceled.connect(queue_free)
	popup();fit_screen();get_tree().root.size_changed.connect(fit_screen)

func fit_screen() -> void:
	var room:=get_tree().root.get_visible_rect().size
	size=Vector2i(minf(room.x-40.,1500.),minf(room.y-60.,900.));position=Vector2i((room-Vector2(size))/2.)

func make_stage() -> Control:
	var box:=VBoxContainer.new();box.size_flags_horizontal=Control.SIZE_EXPAND_FILL;box.size_flags_vertical=Control.SIZE_EXPAND_FILL
	preview.set_equipment_stage();preview.custom_minimum_size=Vector2(320,360);box.add_child(preview)
	var row:=HFlowContainer.new();row.add_theme_constant_override("h_separation",6);box.add_child(row)
	for view in [["Whole figure",.94,4.3],["Head",1.66,1.5],["Body",1.18,2.6],["Legs",.45,2.3]]:
		var b:=Button.new();b.text=tr(view[0]);b.pressed.connect(func():look(view[1],view[2]));row.add_child(b)
	var turn:=Button.new();turn.text=tr("Turn round");turn.pressed.connect(func():create_tween().tween_property(preview.pivot,"rotation:y",preview.pivot.rotation.y+PI,.45));row.add_child(turn)
	var second:=HFlowContainer.new();second.add_theme_constant_override("h_separation",6);box.add_child(second)
	var roll:=Button.new();roll.name="Random";roll.text=tr("Random kit");roll.pressed.connect(func():change(generate()));second.add_child(roll)
	undo_button.text=tr("Undo");undo_button.disabled=true;undo_button.pressed.connect(func():
		if undo.is_empty():return
		draft=undo.pop_back();undo_button.disabled=undo.is_empty();refresh());second.add_child(undo_button)
	var plain:=Button.new();plain.name="Reset";plain.text=tr("Ordinary issue");plain.pressed.connect(func():change({}));second.add_child(plain)
	return box

func look(height: float,far: float) -> void:
	preview.forge_height=height;preview.distance=far;preview.frame()

func has_part(id: String) -> bool:
	match id:
		"hair":return true
		"weapon":return Arms.options(kind,era).size()>1
		"shield":return kind in Rules.SHIELD_UNITS and era>0
	return Attire.choices(era,id).filter(func(q):return q!="-").size()>0

# ------------------------------------------------------------------ pages
func worn() -> Dictionary:return Attire.military(kind,era,Humans.team_color(maxi(0,team)),issue,grade,Rules.clean(kind,draft))
func piece_of(design: Dictionary,slot: String) -> Dictionary:
	if slot=="torso" and design.pieces.has("gambeson") and not design.pieces.has("torso"):return design.pieces.gambeson
	return design.pieces.get(slot,{})

func show_part(id: String) -> void:
	part=id
	if tab_buttons.has(id):tab_buttons[id].button_pressed=true
	look(VIEW[id][0],VIEW[id][1]);draw();fill()

func fill() -> void:
	for child in page.get_children():page.remove_child(child);child.queue_free()
	match part:
		"hair":
			var own: Dictionary=draft.get("attire",{})
			heading(tr("Hair"));cards("hair",[""]+Hair.styles("male",era),str(own.get("hair","")),func(id):set_field("hair",id),Hair.NAMES,tr("Each his own"))
			heading(tr("Beard"));cards("beard",[""]+Hair.beards(era),str(own.get("beard","")),func(id):set_field("beard",id),Hair.BEARDS,tr("Each his own"))
		"weapon":
			var own:=str(draft.get("attire",{}).get("weapon",""))
			heading(tr("Weapon")+"  ·  "+tr("appearance only"))
			var names: Dictionary={}
			for id in Arms.options(kind,era):names[id]=Arsenal.WEAPONS[id].name
			cards("weapon",[""]+Arms.options(kind,era),own,func(id):set_field("weapon",id),names,tr("Mixed squad"))
		"shield":fill_shield()
		_:fill_piece()

func fill_piece() -> void:
	var design:=worn();var now:=piece_of(design,part);var id:=Attire.base(str(now.get("id","")))
	var names: Dictionary={"-":tr("None")}
	for choice in Attire.choices(era,part):
		if choice!="-":names[choice]=Attire.DATA.data.items[choice].name
	cards(part,Attire.choices(era,part),id if id!="" else "-",func(pick):set_piece({"id":pick},pick!=id),names)
	if now.is_empty():return
	var f: Dictionary=now.f;var metal:=str(f.mat) in Attire.METAL
	var info: Dictionary=Attire.DATA.data.items.get(id,{})
	if metal:
		if bool(info.get("helm",false)) and id in ["hat_corinthian","hat_negau","hat_montefortino"]:
			heading(tr("Crest colour"));swatches(str(draft.get("attire",{}).get("tuft","")),func(c):set_field("tuft",c))
		return
	heading(tr("Colour"));swatches(str(f.get("c1","")),func(c):set_piece({"c1":c}))
	if str(f.mat) in ["wool","linen","felt","silk"] and part not in ["feet"]:
		heading(tr("Weave"));choices(PATTERN_NAMES,str(f.get("pat","plain")),func(v):set_piece({"pat":v}))
		if str(f.get("pat","plain"))!="plain":
			heading(tr("Second colour"));swatches(str(f.get("c2","")),func(c):set_piece({"c2":c}))
	if part in ["torso","outer","belt","armor","coif","head"] and str(f.mat)!="fur":
		heading(tr("Band along the edges"));choices(TRIM_NAMES,str(f.get("trim","none")),func(v):set_piece({"trim":v}))
		if str(f.get("trim","none"))!="none":
			swatches(str(f.get("t1","")),func(c):set_piece({"t1":c}));swatches(str(f.get("t2","")),func(c):set_piece({"t2":c}))
	if part in ["torso","outer","armor"] and str(f.mat)!="fur":
		heading(tr("Emblem on the chest"));choices(BADGE_NAMES,str(f.get("badge","none")),func(v):set_piece({"badge":v}))
		if str(f.get("badge","none"))!="none":swatches(str(f.get("badge_c","#d8c39a")),func(c):set_piece({"badge_c":c}))

func fill_shield() -> void:
	var s: Dictionary=draft.get("attire",{}).get("shield",{});var shape:=str(s.get("shape",Arms.ISSUE.get(kind,Arms.SHIELDS[era][0])))
	cards("shield",Arms.SHIELDS[era],shape,func(id):set_shield({"shape":id}),Arms.SHIELD_NAMES)
	if shape!="bronze":
		heading(tr("Painted field"));choices(Arms.FIELD_NAMES,str(s.get("field","")),func(v):set_shield({"field":v}))
		heading(tr("Colours"));swatches(str(s.get("c1","")),func(c):set_shield({"c1":c}));swatches(str(s.get("c2","")),func(c):set_shield({"c2":c}))
		heading(tr("Emblem"));choices(BADGE_NAMES,str(s.get("mark","none")),func(v):set_shield({"mark":v}));swatches(str(s.get("c3","")),func(c):set_shield({"c3":c}))

func heading(text: String) -> void:
	var l:=Label.new();l.text=text;l.add_theme_font_override("font",Ui.title_font());l.add_theme_color_override("font_color",Ui.TEXT_TITLE);page.add_child(l)

func cards(slot: String,ids: Array,current: String,act: Callable,names: Dictionary,none:="") -> void:
	var flow:=HFlowContainer.new();flow.add_theme_constant_override("h_separation",8);flow.add_theme_constant_override("v_separation",8);page.add_child(flow)
	for id: String in ids:
		var b:=Button.new();b.toggle_mode=true;b.button_pressed=id==current;b.name="Pick_"+(id if id not in ["","-"] else "none");b.custom_minimum_size=Vector2(136,164);b.clip_contents=true
		Ui.card_button(b)
		b.add_theme_stylebox_override("hover_pressed",Ui.card("lit",0,0))
		var box:=VBoxContainer.new();box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT,Control.PRESET_MODE_MINSIZE,9);box.mouse_filter=Control.MOUSE_FILTER_IGNORE;b.add_child(box)
		var pic:=TextureRect.new();pic.expand_mode=TextureRect.EXPAND_IGNORE_SIZE;pic.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED;pic.size_flags_vertical=Control.SIZE_EXPAND_FILL;pic.mouse_filter=Control.MOUSE_FILTER_IGNORE;box.add_child(pic)
		var l:=Label.new();l.text=none if id=="" else tr(str(names.get(id,id)));l.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER;l.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART;l.vertical_alignment=VERTICAL_ALIGNMENT_CENTER;l.custom_minimum_size.y=34;l.add_theme_font_size_override("font_size",Ui.SMALL_FONT_SIZE);l.add_theme_constant_override("line_spacing",-3);l.mouse_filter=Control.MOUSE_FILTER_IGNORE;box.add_child(l)
		b.tooltip_text=l.text
		if id not in ["","-","none"]:thumbs.request(slot,id,era,pic)
		b.pressed.connect(func():act.call(id));flow.add_child(b)

func choices(names: Dictionary,current: String,act: Callable) -> void:
	var flow:=HFlowContainer.new();flow.add_theme_constant_override("h_separation",5);flow.add_theme_constant_override("v_separation",5);page.add_child(flow)
	for id: String in names:
		var b:=Button.new();b.toggle_mode=true;b.button_pressed=id==current;b.text=tr(names[id]);b.name="Set_"+id;b.pressed.connect(func():act.call(id));flow.add_child(b)

func swatches(current: String,act: Callable) -> void:
	var flow:=HFlowContainer.new();flow.add_theme_constant_override("h_separation",5);flow.add_theme_constant_override("v_separation",5);page.add_child(flow)
	var banner:="#"+Attire.livery(Humans.team_color(maxi(0,team))).to_html(false)
	for c: String in [banner]+DYES[era]:
		var b:=Button.new();b.custom_minimum_size=Vector2(34,34);b.tooltip_text=tr("Banner colour") if c==banner else c
		for state in ["normal","hover","pressed","focus"]:
			var s:=StyleBoxFlat.new();s.bg_color=Color(c);s.set_corner_radius_all(5);s.set_border_width_all(3 if c==current else 1);s.border_color=Color("f2d9a0") if c==current or state=="hover" else Color("20140c");b.add_theme_stylebox_override(state,s)
		b.pressed.connect(func():act.call(c));flow.add_child(b)

# ------------------------------------------------------------------ changes
func set_field(key: String,value: String) -> void:
	var next:=draft.duplicate(true);var a: Dictionary=next.get("attire",{});next.attire=a
	if value.is_empty():a.erase(key)
	else:a[key]=value
	change(next)

func set_shield(values: Dictionary) -> void:
	var next:=draft.duplicate(true);var a: Dictionary=next.get("attire",{});next.attire=a;var s: Dictionary=a.get("shield",{});s.merge(values,true);a.shield=s;change(next)

func set_piece(values: Dictionary,fresh:=false) -> void:
	var next:=draft.duplicate(true);var a: Dictionary=next.get("attire",{});next.attire=a;var p: Dictionary=a.get("pieces",{});a.pieces=p
	# A new cut starts in its own cloth; dyes chosen for the old one do not follow it.
	var row: Dictionary={} if fresh else p.get(part,{});row.merge(values,true);p[part]=row;change(next)

func change(next: Dictionary) -> void:
	undo.append(draft.duplicate(true));undo_button.disabled=false
	if undo.size()>60:undo.pop_front()
	draft=Rules.clean(kind,next);refresh()

func refresh() -> void:
	draw();fill()

## A whole matching kit: two dyes, one kind of band and one emblem through every piece.
func generate() -> Dictionary:
	var dye: Array=DYES[era];var main:=str(dye[rng.randi()%dye.size()]);var second:=str(dye[rng.randi()%dye.size()]);var trims: Array=["band","zigzag","diamond","spiral"];var trim:=str(trims[rng.randi()%4]);var marks: Array=Attire.BADGES.keys();var mark:=str(marks[rng.randi()%marks.size()])
	var pieces: Dictionary={}
	for slot: String in Attire.DATA.data.wear[str(era)]:
		var list:=Attire.choices(era,slot)
		if slot in ["armor","head"]:list=list.filter(func(q):return q!="-")
		if list.is_empty():continue
		var id:=str(list[rng.randi()%list.size()]);var row: Dictionary={"id":id};pieces[slot]=row
		if id=="-":continue
		var mat:=str(Attire.DATA.data.items[id].f.mat)
		if mat in Attire.METAL or slot in ["feet","arms","neck"] or mat=="fur":continue
		row.c1=main if slot in ["torso","outer"] else second if slot=="legs" else main
		if slot in ["torso","outer"]:
			row.trim=trim;row.t1=second
			if slot=="outer":row.badge=mark
	if str(pieces.get("head",{}).get("id","")) in ["hat_great","hat_spangen","hat_nasal","hat_bascinet"]:pieces.erase("coif")
	var out: Dictionary={"pieces":pieces,"tuft":main,"shield":{"shape":Arms.SHIELDS[era][rng.randi()%Arms.SHIELDS[era].size()] if era>0 else "","field":Arms.FIELDS[rng.randi()%Arms.FIELDS.size()],"c1":main,"c2":second if second!=main else "#d8c39a","mark":mark}}
	return Rules.clean(kind,{"attire":out})

func draw() -> void:
	designs.current=draft
	var shown:=draft
	if part=="hair":
		# Take the helmet off while the hair is being chosen.
		shown=draft.duplicate(true);var own: Dictionary=shown.get("attire",{});shown.attire=own;var pieces: Dictionary=own.get("pieces",{});own.pieces=pieces
		for slot in ["head","coif"]:
			if "-" in Attire.choices(era,slot):pieces[slot]={"id":"-"}
	actor.set_meta("human_kit",shown);Humans.dress(actor,era)
	show_arms()
	var cost:=Rules.pattern_cost(kind,draft);var extra:=Rules.surcharge(era,issue)
	for key: String in extra:cost[key]=float(cost.get(key,0))+float(extra[key])
	quote.text=tr("Additional workshop materials: %s")%Clothes.cost_text(cost) if not cost.is_empty() else tr("Included in the unit price")
	var seconds:=Rules.fitting_time(kind,issue,draft)*tempo
	if seconds>0:quote.text+="\n"+tr("Workshop time at full staffing: %.0f s")%seconds

## Weapon and shield in the hands of the standing figure.
func show_arms() -> void:
	var loadout: Dictionary=Arsenal.LOADOUTS.get(kind,{});var melee: Array=loadout.get("melee",[])
	held=str(draft.get("attire",{}).get("weapon",""))
	if held.is_empty():held=str(loadout.get("ranged","")) if melee.is_empty() or Arsenal.family(str(loadout.get("ranged","")))=="bow" else str(melee[0])
	if part=="weapon" and draft.get("attire",{}).get("weapon","")=="" and not melee.is_empty():held=str(melee[0])
	weapon_node.visible=Arms.has(held)
	if weapon_node.visible:
		var up:=Transform3D(Basis(Vector3(1,0,0),Vector3(0,0,-1),Vector3(0,1,0)),Vector3.ZERO)
		weapon_node.mesh=Arms.weapon(held,up,"stand")
	if shield_node!=null:shield_node.free();shield_node=null
	if kind in Rules.SHIELD_UNITS and era>0:
		shield_node=Arms.shield(kind,era,team,draft);preview.pivot.add_child(shield_node)
	var skeleton:=Rig.find_skeleton(actor)
	if skeleton!=null:
		if weapon_node.visible:Curl.curl(skeleton,"l" if Arsenal.family(held)=="bow" else "r")
		if shield_node!=null:Curl.curl(skeleton,"l")
	place_arms()

func place_arms() -> void:
	var skeleton:=Rig.find_skeleton(actor)
	if skeleton==null:return
	var family:=Arsenal.family(held);var local:=preview.pivot.global_transform.affine_inverse()
	var palm:=func(side: String) -> Vector3:
		var b:=skeleton.find_bone("middle_01_"+side)
		if b<0:b=skeleton.find_bone("hand_"+side)
		return local*(skeleton.global_transform*skeleton.get_bone_global_pose(b).origin)
	if weapon_node.visible:
		var at: Vector3=palm.call("l" if family=="bow" else "r")
		match family:
			"spear","polearm","lance","javelin","pike":weapon_node.transform=Transform3D(Basis(Vector3.RIGHT,.02),at+Vector3(0,maxf(0.,1.02-at.y) if family!="javelin" else 0.,.02))
			"bow":weapon_node.transform=Transform3D(Basis(Vector3.RIGHT,PI/2)*Basis.IDENTITY,at)
			_:weapon_node.transform=Transform3D(Basis(Vector3.BACK,.12)*Basis(Vector3.RIGHT,PI*.80),at)
	if shield_node!=null:
		var at: Vector3=palm.call("l");shield_node.transform=Transform3D(Basis(Vector3.UP,.42)*Basis(Vector3.RIGHT,-.05),at+Vector3(.03,.10,.075))

func _process(delta: float) -> void:
	if not is_instance_valid(actor) or not visible:return
	clock+=delta;motion.apply(actor,clock,false,"");place_arms()
