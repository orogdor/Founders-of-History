extends SceneTree
## Exercise the same drop-downs a player uses, then load the saved order.
## With a renderer, pass -- <directory> [locale] to capture both models.
const FittingPanel=preload("res://scripts/tailor_panel.gd")
const Tailor=preload("res://scripts/tailor_outfits.gd")
const Sewing=preload("res://scripts/clothing_economy.gd")
const Humans=preload("res://scripts/human_factory.gd")
var shots:=""
var failures:=0

func _initialize() -> void:
	run.call_deferred()

func verify(ok: bool, msg: String) -> void:
	if not ok:
		push_error(msg)
		failures+=1

func choose(panel: Control, slot: String, id: String) -> void:
	for row: Node in panel.slot_list.get_children():
		if row.is_queued_for_deletion():continue
		var choice: OptionButton=row.get_child(1)
		for index in choice.item_count:
			if choice.get_item_metadata(index)!=id:continue
			var label:=choice.get_item_text(index)
			verify(not label.is_empty() and not label.begins_with("town_"),"Missing garment label")
			choice.select(index)
			choice.item_selected.emit(index)
			verify(panel.design().pieces.get(slot,{}).get("id","")==id,"Drop-down and order disagree")
			return
	verify(false,"Missing fitted option "+id)

func order(age: int) -> void:
	var layer:=CanvasLayer.new()
	root.add_child(layer)
	var panel:=FittingPanel.new()
	layer.add_child(panel)
	verify(panel.open_tailor(age,{}),"Opening the fitting room")
	var selections: Array=[]
	panel.accepted.connect(func(d):selections.append(d))
	for sex in ["male","female"]:
		var button: Button=panel.find_child("sex_"+sex,true,false)
		button.pressed.emit()
		await process_frame
		var other: String="female" if sex=="male" else "male"
		var original:=hash(panel.designs[other])
		var sets: MenuButton=panel.find_child("Ensembles",true,false)
		var unique: Dictionary={}
		for style in [0,2,1]:
			sets.get_popup().index_pressed.emit(style)
			await process_frame
			var player: AnimationPlayer=panel.person.get_meta("human_player")
			verify(not player.current_animation.is_empty(),"Outfit change left model in bind pose")
			unique[hash(panel.design())]=true
			verify(hash(panel.designs[other])==original,"Preset replaced the other model")
		verify(unique.size()==3,"Missing outfit suggestion")
		var details:=false
		for row in panel.fabric_box.get_children():
			if row.is_queued_for_deletion() or not row is HBoxContainer:continue
			var opt:=row.get_child(1) as OptionButton
			if opt==null or opt.item_count!=4 or opt.get_item_text(0)!=panel.label_for("Plain front"):continue
			opt.item_selected.emit(3)
			var art: int=panel.design().pieces[panel.slot].f.embroidery
			verify(art==(3+age*3)*(-1 if sex=="female" else 1),"Wrong facing for model")
			details=true
			break
		verify(details,"No facing selector")
		await process_frame
		for slot in ["pea","ule"]:
			var garment: Dictionary=Tailor.variants(age,sex,slot).back()
			choose(panel,slot,garment.id)
			if TranslationServer.get_locale().begins_with("et"):
				verify(TranslationServer.translate(garment.name)!=garment.name,"Missing translation for "+str(garment.name))
			await process_frame
		if not shots.is_empty():
			for i in 12:await process_frame
			await RenderingServer.frame_post_draw
			var path:=shots.path_join("%d_%s.png"%[age,sex])
			verify(root.get_texture().get_image().save_png(path)==OK,"Save "+path)
	panel.accept()
	await process_frame
	verify(selections.size()==1,"Both patterns should be one order")
	var saved: Dictionary=JSON.parse_string(JSON.stringify(selections[0]))
	var shop:={"type":"tailor","ready":true,"hp":350,"assigned":1.,"tailorOrderV1":1,"tailorOutfits":saved}
	var stock: Dictionary={}
	var bill:=Sewing.recipe(age,0,saved,3)
	for key in bill.cost:stock[key]=50.
	var city:={"team":0,"economy":{"realms":[{"pop":3,"resources":stock}],"buildings":[shop]}}
	verify(Sewing.tick(city,age,bill.work,[shop]),"Order failed for %d"%age)
	for key in bill.cost:
		verify(is_equal_approx(50.-float(stock[key]),float(bill.cost[key])),"Bill does not match "+str(key))
	var loaded: Dictionary=JSON.parse_string(JSON.stringify(city))
	for body in ["man","woman"]:
		var person:=Humans.resident(body,age,"",44,loaded)
		root.add_child(person)
		var count:=0
		for m in person.get_node("Body").get_meta("hc_garments"):
			if str(m.get_meta("tailor_piece","")).begins_with("town_"):count+=1
		verify(count==2,"Saved lot was not worn")
		person.free()
	layer.free()
	await process_frame
	print("FITTED ",age," bill=",bill.cost.size())

func run() -> void:
	var args:=OS.get_cmdline_user_args()
	TranslationServer.set_locale(args[1] if args.size()>1 else "et")
	if not args.is_empty() and DisplayServer.get_name()!="headless":
		shots=args[0]
		DirAccess.make_dir_recursive_absolute(shots)
	for age in 7:await order(age)
	if failures==0:print("TOWN_FITTING_ROOM_OK")
	quit(1 if failures>0 else 0)
