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
	press(dialog,"FitFigure")
	check(is_equal_approx(dialog.preview.distance,home_distance) and is_equal_approx(dialog.preview.pivot.rotation.y,home_turn),"Fit restores view")
	var base_quote:=dialog.quote.text
	dialog.keep_cuts.button_pressed=true
	press(dialog,"Generate")
	var decorated:=dialog.draft.duplicate()
	check(decorated.has("armour_mark") and decorated.sword==decorated.armour_mark,"Generate creates a matching set")
	check(dialog.quote.text==base_quote and decorated.body==original.body and decorated.head==original.head,"Ornament-only roll preserves cuts and price")
	press(dialog,"shield_round")
	press(dialog,"shield_mark_knot")
	press(dialog,"armour_mark_wing")
	press(dialog,"sword_sun")
	check(dialog.draft.shield=="round" and dialog.draft.shield_mark=="knot" and dialog.draft.armour_mark=="wing" and dialog.draft.sword=="sun","Hand-edited motifs are independent")
	check(dialog.find_child("sword_sun",true,false).button_pressed and not dialog.find_child("sword_wing",true,false).button_pressed,"Exactly the chosen sword ornament is pressed")
	press(dialog,"shield_mark_default")
	check(not dialog.draft.has("shield_mark") and dialog.find_child("shield_mark_default",true,false).button_pressed,"Shield can follow armour again")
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
	choose(second,"head","mil_negau_bronze")
	press(second,"crest_ridge")
	check(second.draft.crest=="ridge","Selecting headwear enables the crest")
	choose(second,"head","")
	check(not second.draft.has("crest") and not second.style_rows.crest.get_parent().visible,"Removing headwear clears the crest")
	press(second,"armour_mark_wing")
	second.confirmed.emit()
	await process_frame
	check(accepted==[{"armour_mark":"wing"}],"Exactly one sanitized pattern is emitted")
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
