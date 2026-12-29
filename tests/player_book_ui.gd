extends SceneTree
## Window-scale, real input and drag/drop regression with no pre-existing save.
const Book=preload("res://scripts/player_book.gd")
const Journey=preload("res://scripts/player_journey.gd")
const Kit=preload("res://scripts/player_kit.gd")

class Guest extends Node:
	var p:Dictionary
	var stats:Dictionary
	var service:Dictionary
	var town:Dictionary
	var game:Dictionary
	var host:Node
	var book:Control
	var game_time:=10.
	var signature:=""
	var last:=""
	var interactions:=0

	func make(age:int)->void:
		host=self
		town={"id":3,"name":"Old oak","team":0,"c":1,"r":2,"economy":{
			"buildings":[{"type":"hall","ready":true,"hp":100}],
			"realms":[{"resources":{"gold":100,"wood":10,"bread":5}}]}}
		game={"cities":[town],"ages":[age]}
		p=Journey.enter(game)
		Journey.auto_bind(p)
		stats=Kit.stats(p)
		signature=str([age,p.gear])
		service={"site":"hall","name":"Town hall","shop":true,"beds":true,"forge":true}
		book=Book.new()
		add_child(book)
		book.setup(self)
		book.open("create")
	func can_store()->bool:return true
	func can_forge(_id:String)->bool:return true
	func dismiss_book()->void:book.dismiss()
	func command(key:String,arg:Variant)->String:
		interactions+=1
		last=key
		var text:=""
		match key:
			"create":
				text=Journey.swear(p,arg.title,arg.calling,game_time)
				book.dismiss()
			"bind":text=Journey.bind(p,int(arg[0]),int(arg[1]))
			"use":text=Kit.use(p,int(arg))
			"split":text=Kit.split(p,int(arg))
			"merge":text=Kit.merge(p,int(arg[0]),int(arg[1]))
			"buy":text=Journey.Merchants.buy(game,town,p,service.site,arg)
			"withdraw":text=Kit.withdraw(p,arg)
			"store":text=Kit.store(p,arg)
			"deposit":text=Kit.deposit_gold(p,arg)
			"take_gold":text=Kit.withdraw_gold(p,arg)
		stats=Kit.stats(p)
		signature=str([p.age,p.gear])
		return text

var ok:=0
var failed:=0
var guest:Guest

func check(passed:bool,reason:String)->void:
	if passed:ok+=1
	else:
		failed+=1
		push_error(reason)

func _initialize()->void:
	run.call_deferred()

func button(id:String)->Button:
	for child:Node in guest.book.canvas.get_children():
		if child is Button and (child.name==id or child.text==id):return child
	return null

func point(id:String)->Vector2:
	var b:=button(id)
	check(b!=null,"missing "+id)
	return b.get_global_rect().get_center() if b!=null else Vector2.ZERO

func move(pt:Vector2,held:=false)->void:
	var m:=InputEventMouseMotion.new()
	m.position=pt
	m.global_position=pt
	m.relative=pt-root.get_mouse_position()
	m.button_mask=MOUSE_BUTTON_MASK_LEFT if held else 0
	root.push_input(m,true)

func mouse(at:Vector2,pressed:bool)->void:
	var e:=InputEventMouseButton.new()
	e.position=at
	e.global_position=at
	e.button_index=MOUSE_BUTTON_LEFT
	e.pressed=pressed
	e.button_mask=MOUSE_BUTTON_MASK_LEFT if pressed else 0
	root.push_input(e,true)

func click(id:String)->void:
	var pos:=point(id)
	move(pos)
	mouse(pos,true)
	mouse(pos,false)
	await process_frame

func drag(from:String,to:String)->void:
	var start:=point(from)
	var end:=point(to)
	move(start)
	mouse(start,true)
	for i in range(1,6):move(start.lerp(end,i/5.),true)
	mouse(end,false)
	await process_frame
	await process_frame

func fits(title:String)->void:
	var box:=Rect2(Vector2.ZERO,root.get_visible_rect().size).grow(1.)
	for el:Control in guest.book.canvas.get_children():
		if not el.visible:continue
		if el is Button or el is LineEdit:
			check(box.encloses(el.get_global_rect()),"off screen "+title+" "+el.name)
		if el is Label and el.autowrap_mode==TextServer.AUTOWRAP_OFF and not el.text.is_empty():
			var width:=el.get_theme_font("font").get_string_size(el.text,HORIZONTAL_ALIGNMENT_LEFT,-1,el.get_theme_font_size("font_size")).x
			if width>el.size.x+1.:print("Clipped in ",title," (",width," > ",el.size.x,") ",el.text)

func run()->void:
	root.size=Vector2i(1280,720)
	guest=Guest.new()
	root.add_child(guest)
	guest.make(1)
	await process_frame
	await process_frame
	fits("origin")
	await click("Calling_ranger")
	check(guest.book.calling=="ranger","select calling")
	guest.book.name_entry.text="Laina"
	await click("Set out from Old oak")
	check(not guest.book.visible and guest.p.name=="Laina","confirm name")
	var p:=guest.p
	guest.book.open("pack")
	await process_frame
	var pack_size:int=p.bag.size()
	var ration:=Journey.shortcut(p,4)
	var ration_slot:="Slot_"+str(int(ration.uid))
	await click(ration_slot)
	var original_button:=button("3")
	guest.book.key(KEY_3)
	check(Journey.shortcut(p,3).uid==ration.uid and original_button!=button("3"),"binding redraws belt immediately")
	check(guest.book.canvas.auto_translate_mode==Node.AUTO_TRANSLATE_MODE_DISABLED,"captions translated exactly once")
	await click("Split stack")
	check(p.bag.size()==pack_size+1,"split a stack")
	var split_slot:="Slot_"+str(int(p.bag.back().uid))
	await drag(split_slot,ration_slot)
	check(p.bag.size()==pack_size and ration.count==2,"drag to combine stacks")
	await drag("Slot_"+str(Journey.shortcut(p,2).uid),"Worn_weapon")
	check(guest.stats.ranged,"drag bow to main hand")
	var arrow_slot:="Slot_"+str(int(p.bag[5].uid))
	var old_gold:int=p.gold
	guest.book.navigate("town")
	await click("Personal chest")
	await click("Deposit")
	await click(arrow_slot)
	await click("Store stack")
	await click("10")
	check(Kit.chest(p).size()==1 and Kit.chest_gold(p)==10,"store arrows and ten coins")
	await click("Withdraw")
	await click("Take stack")
	await click("All")
	check(p.bag.size()==pack_size,"take arrows")
	# The All category and All amount have separate positions.
	var bottom:Button
	for child:Control in guest.book.canvas.get_children():
		if child is Button and child.text=="All" and child.position.y>430.:bottom=child
	if bottom:
		var location:=bottom.get_global_rect().get_center()
		mouse(location,true)
		mouse(location,false)
		await process_frame
	check(Kit.chest_gold(p)==0 and p.gold==old_gold,"withdraw purse")
	for resolution in [Vector2i(960,540),Vector2i(1280,720),Vector2i(1920,1080),Vector2i(2560,1080)]:
		root.size=resolution
		await process_frame
		for view in ["pack","character","craft","journal","town","chest","shop","travel","help","defeat"]:
			guest.book.navigate(view)
			await process_frame
			fits(view)
		var prev:=guest.service
		var site:={"kind":"ruins","title":"A fallen gate","c":4,"r":11,"reward":{"gold":28}}
		guest.service={"site":"ruins","name":"Ruins","landmark":site}
		for stage in 4:
			site.surveyStage=stage
			site.surveyReadyAt=20. if stage==1 else 0.
			if stage==3:site.claimedBy=0
			guest.book.navigate("town")
			await process_frame
			fits("ruins "+str(stage))
		guest.service=prev
	guest.book.dismiss()
	guest.queue_free()
	await process_frame
	await process_frame
	print("BOOK checks=",ok+failed," failures=",failed)
	quit(1 if failed>0 else 0)
