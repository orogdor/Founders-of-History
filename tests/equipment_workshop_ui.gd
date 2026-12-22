extends SceneTree
## Exercise the same popup, signals and preview props used by the training UI.
## Requires the regular project imports; also runs with Godot --headless.
const Workshop=preload("res://scripts/equipment_workshop.gd")
const Rules=preload("res://scripts/wardrobe_issue.gd")
var failures:=0
var count:=0
var accepted: Array[Dictionary]=[]

func check(ok: bool,caption: String) -> void:
	count+=1
	if not ok:
		failures+=1
		printerr("FAIL: ",caption)

func _initialize() -> void:
	# This checks the workshop and cuts of the later ages; the new ones are in heritage_attire.gd.
	load("res://scripts/attire.gd").enabled=false
	run.call_deferred()

func open(kind: String,saved: Dictionary={}) -> Workshop:
	var dialog:=Workshop.new()
	root.add_child(dialog)
	dialog.pattern_selected.connect(func(pattern: Dictionary):accepted.append(pattern))
	dialog.open(kind,0,"standard","standard",saved)
	return dialog

func press(dialog: Workshop,button_name: String) -> void:
	var button:=dialog.find_child(button_name,true,false) as Button
	check(button!=null and button.is_visible_in_tree() and not button.disabled,"Active button: "+button_name)
	if button!=null:button.pressed.emit()

func choose(dialog: Workshop,field: String,id: String) -> void:
	var picker: OptionButton=dialog.pickers[field]
	for index in picker.item_count:
		if picker.get_item_metadata(index)==id:
			picker.select(index)
			picker.item_selected.emit(index)
			return
	check(false,"Missing option: "+field+"="+id)

func shield_paint(dialog: Workshop) -> int:
	var shield:=dialog.actor.find_child("ArmorialShield",true,false) as MeshInstance3D
	return shield.material_override.get_shader_parameter("mark")

func run() -> void:
	TranslationServer.set_locale("et")
	var saved:={"head":"mil_negau_bronze","body":"mil_mail_shirt","shield":"oval","crest":"wing","surface":"darkened"}
	var original:=saved.duplicate()
	var dialog:=open("infantry",saved)
	await process_frame
	check(dialog.draft==original and dialog.undo_button.disabled,"Original design selected without edits")
	check(dialog.actor.find_child("ArmorialShield",true,false)!=null,"Live campaign shield")
	check(dialog.actor.find_child("ArmorialSword",true,false)!=null,"Live campaign sword")
	check(dialog.find_child("Generate",true,false).text=="Loo komplekt","Estonian generator")
	var home_distance:=dialog.preview.distance
	var home_turn:=dialog.preview.pivot.rotation.y
	press(dialog,"Inspect")
	check(dialog.preview.distance<home_distance,"Inspect zooms in")
	dialog.preview.pivot.rotation.y+=.8
	var angle:=dialog.preview.pivot.rotation.y
	var high:=dialog.preview.camera.position.y
	press(dialog,"InspectLegs")
	check(dialog.preview.equipment_legs and dialog.preview.camera.position.y<high and is_equal_approx(dialog.preview.pivot.rotation.y,angle),"Inspect legs moves down without turning the figure")
	press(dialog,"Inspect")
	check(not dialog.preview.equipment_legs and is_equal_approx(dialog.preview.camera.position.y,high),"Inspect returns to upper body")
	press(dialog,"InspectLegs")
	press(dialog,"FitFigure")
	check(not dialog.preview.equipment_legs and is_equal_approx(dialog.preview.distance,home_distance) and is_equal_approx(dialog.preview.pivot.rotation.y,home_turn),"Fit restores view")
	var base_quote:=dialog.quote.text
	dialog.keep_cuts.button_pressed=true
	press(dialog,"armour_mark_sun")
	check(shield_paint(dialog)==0 and dialog.draft.shield_mark=="plain","Manual armour change keeps the unpainted shield")
	press(dialog,"Undo")
	press(dialog,"Generate")
	var decorated:=dialog.draft.duplicate()
	check(decorated.has("armour_mark") and decorated.sword==decorated.armour_mark,"Generate creates a matching set")
	check(dialog.quote.text==base_quote and decorated.body==original.body and decorated.head==original.head,"Ornament-only roll preserves cuts and price")
	for piece in ["legs","head","body","shield","sword"]:
		var before:=shield_paint(dialog)
		press(dialog,"Generate_"+piece)
		check(dialog.draft!=decorated and dialog.draft==dialog.actor.get_meta("human_kit") and dialog.quote.text==base_quote,"Cosmetic preview and quote: "+piece)
		check((shield_paint(dialog)!=before)==(piece=="shield"),"Only shield roll changes shield paint: "+piece)
		if piece=="legs":check(dialog.actor.find_child("LegGuards",true,false)!=null,"Live leg guards")
		press(dialog,"Undo")
		check(dialog.draft==decorated,"Undo a single roll: "+piece)
	var old_mark:=shield_paint(dialog)
	press(dialog,"armour_mark_"+("sun" if decorated.armour_mark!="sun" else "wing"))
	check(dialog.draft.shield_mark==decorated.armour_mark and shield_paint(dialog)==old_mark,"Manual chest edit keeps the old visible shield artwork")
	press(dialog,"legs_hide")
	check(dialog.draft.legs=="hide" and dialog.find_child("legs_hide",true,false).button_pressed,"Pick leather guards by hand")
	press(dialog,"legs_default")
	check(not dialog.draft.has("legs") and dialog.actor.find_child("LegGuards",true,false)==null,"Clear guards without leaving an old mesh")
	press(dialog,"shield_round")
	press(dialog,"shield_mark_knot")
	press(dialog,"armour_mark_wing")
	press(dialog,"sword_sun")
	check(dialog.draft.shield=="round" and dialog.draft.shield_mark=="knot" and dialog.draft.armour_mark=="wing" and dialog.draft.sword=="sun","Hand-edited motifs are independent")
	check(dialog.find_child("sword_sun",true,false).button_pressed and not dialog.find_child("sword_wing",true,false).button_pressed,"Exactly the chosen sword ornament is pressed")
	press(dialog,"shield_mark_default")
	check(dialog.draft.get("shield_link",false) and not dialog.draft.has("shield_mark") and dialog.find_child("shield_mark_default",true,false).button_pressed,"Shield can follow armour again")
	press(dialog,"armour_mark_sun")
	check(shield_paint(dialog)==Rules.MOTIFS.find("sun")+1 and not dialog.draft.has("shield_mark"),"An explicitly linked shield follows manual changes")
	press(dialog,"Undo")
	press(dialog,"Undo")
	check(dialog.draft.shield_mark=="knot","Undo restores override")
	var current:=dialog.draft.duplicate()
	press(dialog,"Reset")
	check(dialog.draft.is_empty() and dialog.reset_button.disabled,"Restore standard design")
	press(dialog,"Undo")
	check(dialog.draft==current and dialog.quote.text==base_quote,"Reset can itself be undone")
	choose(dialog,"body","mil_leather_cuirass")
	choose(dialog,"surface","smoked")
	choose(dialog,"body","mil_mail_shirt")
	check(not dialog.draft.has("surface") and dialog.pickers.surface.get_selected_metadata()=="","Changing cuts drops incompatible surface and updates its picker")
	dialog.keep_cuts.button_pressed=false
	press(dialog,"Generate")
	check(dialog.draft==Rules.clean("infantry",dialog.draft) and dialog.actor.get_meta("human_kit")==dialog.draft,"Actor and full reroll agree")
	check(dialog.actor.find_children("ArmorialSword","",true,false).size()==1 and dialog.actor.find_children("ArmorialShield","",true,false).size()==1,"Repeated changes do not layer copies of props")
	check(accepted.is_empty() and saved==original,"A preview never rewrites the source")
	dialog.canceled.emit()
	await process_frame
	check(accepted.is_empty() and saved==original,"Cancel has no side effects")
	var second:=open("javelinman")
	check(not second.style_rows.crest.get_parent().visible,"Bare head hides crest")
	check(not second.style_rows.has("sword") and second.style_rows.has("shield"),"No unrelated hand-gear controls")
	second.keep_cuts.button_pressed=true
	check(second.piece_buttons.head.disabled,"A free roll cannot buy headwear")
	choose(second,"head","mil_negau_bronze")
	check(not second.piece_buttons.head.disabled,"Selecting headwear enables the ornament roll")
	press(second,"crest_ridge")
	check(second.draft.crest=="ridge","Selecting headwear enables the crest")
	choose(second,"head","")
	check(not second.draft.has("crest") and not second.style_rows.crest.get_parent().visible,"Removing headwear clears the crest")
	press(second,"armour_mark_wing")
	second.confirmed.emit()
	await process_frame
	check(accepted==[{"armour_mark":"wing","shield_mark":"plain"}],"Exactly one sanitized pattern is emitted")
	root.size=Vector2i(1280,720)
	var portrait:=open("man_at_arms",Rules.generate("man_at_arms",124))
	for frame in 6:await process_frame
	check(portrait.grids[0].columns==2,"Desktop uses two columns")
	root.size=Vector2i(320,568)
	for frame in 6:await process_frame
	var scroll:=portrait.controls.get_parent() as ScrollContainer
	check(portrait.position.x+portrait.size.x<=320 and portrait.position.y+portrait.size.y<=568,"Window and title fit after portrait rotation")
	check(portrait.grids[0].columns==1 and scroll.get_global_rect().end.x<=portrait.size.x and portrait.controls.size.x<=scroll.size.x,"Portrait controls fit without horizontal scrolling")
	check(portrait.preview.size.y>0. and portrait.preview.get_global_rect().end.y<=scroll.global_position.y,"Portrait preview above editing panel")
	check(portrait.find_child("Reset",true,false).get_global_rect().end.x<=scroll.get_global_rect().end.x,"Portrait actions remain reachable")
	check(portrait.find_child("shield_heater",true,false).get_global_rect().end.x<=scroll.get_global_rect().end.x,"Default and all four shield shapes fit")
	for button: Button in portrait.piece_buttons.values():
		check(button.get_global_rect().end.x<=scroll.get_global_rect().end.x,"Portrait roll button fits: "+button.name)
	scroll.ensure_control_visible(portrait.quote)
	await process_frame
	check(scroll.get_global_rect().encloses(portrait.quote.get_global_rect()),"Portrait quote reachable via vertical scroll")
	check(portrait.get_ok_button().get_global_rect().end.x<=portrait.size.x,"Accept button fits")
	root.size=Vector2i(568,320)
	for frame in 6:await process_frame
	check(portrait.preview.get_global_rect().end.x<=scroll.global_position.x and portrait.position.y+portrait.size.y<=320,"Compact landscape keeps preview beside controls")
	portrait.canceled.emit()
	await process_frame
	print("EQUIPMENT_WORKSHOP_UI checks=",count," failures=",failures)
	quit(0 if failures==0 else 1)
