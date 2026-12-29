extends "res://scripts/player_book_surface.gd"
## Every operation goes through PlayerSession.command. This book retains a
## selected UID, never an item reference or a stale snapshot of the purse.
const Discoveries=preload("res://scripts/world_discoveries.gd")
const Travel=preload("res://scripts/player_travel.gd")
const Merchants=preload("res://scripts/hero_outfitters.gd")
const Feedback=preload("res://scripts/build_feedback.gd")
const TABS:={"pack":"Pack","character":"Skills","craft":"Craft","journal":"Journal","town":"Town","shop":"Trade","travel":"Travel","help":"Controls"}
const KEYS:={"pack":"I","character":"C","craft":"K","journal":"J","town":"E","travel":"T","help":"F1"}
const FILTERS:=["All","Gear","Supplies","Materials"]
const COLUMNS:=6
const PER_PAGE:=24
var page:=""
var selected_uid:=0
var choice:=""
var filter:=0
var offset:=0
var removing:=false
var sell_mode:=false
var calling:="warden"
var name_entry:LineEdit
var desired_name:=""
var scroll_log:=0
var has_next:=false
var stops:Array=[]
var journeys:Array=[]
var route_index:=0
var stop_index:=0

func open(which:String)->void:
	var fresh:=not visible
	show()
	if fresh:
		selected_uid=0
		desired_name=s.p.name
		calling="warden"
		filter=0
		scroll_log=0
	navigate(which)

func dismiss()->void:
	hide()
	page=""
	stops=[]
	journeys=[]
	if is_instance_valid(canvas):
		base.remove_child(canvas)
		canvas.queue_free()
		canvas=null
	if is_instance_valid(actor):
		actor.queue_free()
		actor=null
	signature=""
	p={}
	a={}

func navigate(which:String)->void:
	if which in ["shop","town"] and s.service.is_empty():return
	if which=="chest" and not s.can_store():return
	if which=="shop" and not s.service.get("shop",false):return
	page=which
	choice=""
	filter=0
	offset=0
	removing=false
	sell_mode=false
	if page=="travel":
		stops=Travel.destinations(s.host.game,s.p)
		select_stop(0)
		return
	rebuild()

func key(code:Key)->void:
	if page=="create":
		if code in [KEY_LEFT,KEY_RIGHT]:
			var step:=1 if code==KEY_RIGHT else -1
			choose_calling(Journey.CALLINGS[posmod(Journey.CALLINGS.find(calling)+step,Journey.CALLINGS.size())])
		elif code==KEY_TAB:name_entry.grab_focus()
		elif code in [KEY_ENTER,KEY_KP_ENTER]:start()
		return
	if page=="defeat":
		if code in [KEY_ENTER,KEY_KP_ENTER]:apply("revive")
		return
	var to:String={KEY_I:"pack",KEY_J:"journal",KEY_K:"craft",KEY_E:"town",KEY_T:"travel",KEY_C:"character",KEY_F1:"help"}.get(code,"")
	if to!="":
		if to==page:s.dismiss_book()
		else:navigate(to)
	elif code==KEY_TAB:s.dismiss_book()
	elif page=="pack" and selected_uid>0:
		if code in [KEY_1,KEY_2,KEY_3,KEY_4]:apply("bind",[selected_uid,code-KEY_1+1])
		elif code in [KEY_ENTER,KEY_KP_ENTER]:apply("use",selected_uid)

func apply(action:String,arg:Variant=null)->void:
	removing=false
	var result:String=s.command(action,arg)
	if not visible:return
	rebuild()
	message(result)

func rebuild()->void:
	clear_page()
	if page=="create":
		create_page()
		return
	if page=="defeat":
		defeat_page()
		return
	var menu:=Ui.banner(str(p.name)+"   ·   "+tr("Level %d","player_hero")%int(p.level),21)
	menu.position=Vector2(268.,-31.)
	menu.size=Vector2(552.,58.)
	canvas.add_child(menu)
	var x:=31.
	for key_:String in TABS:
		if key_=="shop" and not s.service.get("shop",false):continue
		if key_=="town" and s.service.is_empty():continue
		var text_:String=tr("Ruins","player_hero") if key_=="town" and s.service.get("site","")=="ruins" else tr(TABS[key_],"player_hero")
		if KEYS.has(key_):text_=str(KEYS[key_])+"   "+text_
		var w_:=118. if key_ in ["character","journal","help"] else 93. if key_=="shop" else 96.
		btn(text_,x,43.,w_,40.,navigate.bind(key_),key_==page,"",15).name="Tab_"+key_
		x+=w_+5.
	image(Kit.icon("gold"),901.,42.,36.,36.)
	label(str(int(p.gold)),939.,43.,73.,38.,18,GOLD)
	btn("×",1014.,40.,43.,42.,s.dismiss_book,false,tr("Back to the field (Esc)","player_hero"),23)
	divider(29.,88.,1030.)
	match page:
		"pack","shop","craft","chest":pack_page()
		"character":skills_page()
		"town":town_page()
		"journal":journal_page()
		"travel":travel_page()
		"help":help_page()
	message(tr("Game paused   ·   Esc to resume","player_hero"))

func choose_calling(id:String)->void:
	desired_name=name_entry.text
	calling=id
	rebuild()

func start()->void:
	if not is_instance_valid(name_entry):return
	s.command("create",{"title":name_entry.text,"calling":calling})

func create_page()->void:
	heading(tr("A hero at the gates","player_hero"),0.,31.,1088.,31)
	label(tr("Choose your first two talents. You can learn any of the others as you travel.","player_hero"),102.,80.,884.,30.,18,FAINT,true)
	var art_keys:=["spearman","scout","settler"]
	var city:Dictionary=Journey.capital(s.host.game)
	for i in 3:
		var id:String=Journey.CALLINGS[i]
		var x:=53.+i*330.
		var selected:=id==calling
		var b:=btn("",x,127.,320.,302.,choose_calling.bind(id),selected)
		b.name="Calling_"+id
		Ui.card_button(b,selected)
		var portrait:=Ui.portrait(art("ui-art-v263_unit_"+art_keys[i]),150.,selected)
		portrait.position=Vector2(x+85.,139.)
		canvas.add_child(portrait)
		heading(Journey.calling_name(id),x+10.,290.,300.,22)
		label(Journey.calling_description(id),x+17.,323.,286.,74.,16,PAPER,true,true)
		if selected:
			divider(x+66.,397.,188.)
			image(Art.kit("stud"),x+148.,391.,24.,24.)
	label(tr("Hero name","player_hero"),57.,454.,170.,40.,19,GOLD)
	name_entry=LineEdit.new()
	name_entry.name="HeroName"
	name_entry.placeholder_text=Journey.calling_name(calling)
	name_entry.max_length=20
	name_entry.text=desired_name
	name_entry.position=Vector2(197.,450.)
	name_entry.size=Vector2(351.,45.)
	name_entry.text_submitted.connect(func(_value:String):start())
	canvas.add_child(name_entry)
	primary(tr("Set out from %s","player_hero")%city.get("name",""),582.,450.,445.,48.,start)
	label(tr("← / →   Choose calling     ·     Tab   Name     ·     Enter   Set out     ·     F1   Controls in the field","player_hero"),55.,512.,978.,36.,17,FAINT,true)
	btn(tr("Back to strategy","player_hero"),407.,556.,274.,36.,s.dismiss_book,false,"",16)

func defeat_page()->void:
	heading(tr("Carried from the field","player_hero"),20.,83.,1048.,29)
	image(Kit.icon("bandage"),471.,148.,146.,146.)
	label(tr("Recover at the capital with 60% health. You keep all equipment and experience.","player_hero"),123.,294.,842.,73.,20,PAPER,true,true)
	label(tr("Recovery costs %d of your %d gold.","player_hero")%[ceili(p.gold*.10),int(p.gold)],179.,369.,730.,35.,19,GOLD,true)
	primary(tr("Return to the capital","player_hero"),299.,448.,246.,48.,apply.bind("revive"))
	btn(tr("Back to strategy","player_hero"),558.,448.,224.,48.,s.dismiss_book)

	label(tr("Enter   Return to the capital     ·     Esc   Back to strategy","player_hero"),94.,519.,900.,31.,17,FAINT,true)

func select_stack(uid:int)->void:
	selected_uid=uid
	removing=false
	rebuild()

func select_item(id:String)->void:
	choice=id
	rebuild()

func filter_to(group:int)->void:
	filter=group
	offset=0
	selected_uid=0
	choice=""
	removing=false
	rebuild()

func next_page(delta:int)->void:
	offset=maxi(0,offset+delta)
	selected_uid=0
	choice=""
	removing=false
	rebuild()

func switch_stock(sell:bool)->void:
	sell_mode=sell
	filter_to(0)

func discard()->void:
	if removing:apply("drop",selected_uid)
	else:
		removing=true
		rebuild()
		message(tr("Leave this item here? It will stay for 15 minutes.","player_hero"))

func choose_list()->Array:
	var list:Array=[]
	var bag:bool=page in ["pack","chest"] or sell_mode
	var source:Array=p.bag if bag else Merchants.stock(s.host.game,s.town,p,s.service.site) if page=="shop" else Kit.recipes(int(p.age))
	if page=="chest" and not sell_mode:source=Kit.chest(p)
	for value in source:
		var id:String=value.id if bag else str(value)
		var def:=Kit.item(id)
		if filter==1 and def.kind not in ["weapon","armor","charm"]:continue
		if filter==2 and def.kind not in ["supply","ammo"]:continue
		if filter==3 and def.kind!="material":continue
		list.append(value)
	if offset>=list.size():offset=maxi(0,offset-PER_PAGE)
	has_next=offset+PER_PAGE<list.size()
	return list.slice(offset,offset+PER_PAGE)

func draw_slot(st:Dictionary,x:float,y:float,extent:float,from_bag:bool,caption:="")->void:
	var def:=Kit.item(st.id)
	var gear:bool=from_bag and Kit.is_equipped(p,st.uid)
	var selected:bool=selected_uid==int(st.uid) if from_bag else choice==st.id
	var call:=select_stack.bind(int(st.uid)) if from_bag else select_item.bind(st.id)
	var b:=btn("",x,y,extent,extent,call,selected,Kit.title(st.id)+"\n"+tr(str(def.desc),"player_hero"))
	b.name="Slot_"+str(int(st.uid)) if from_bag and caption=="" else "Item_"+str(st.id)
	Ui.card_button(b,selected)
	if from_bag:
		b.set_drag_forwarding(start_drag.bind(st.uid),can_drop.bind(st.uid),drop_onto.bind(st.uid))
		b.gui_input.connect(secondary_action.bind(int(st.uid)))
	image(Kit.icon(st.id),x+4.,y+4.,extent-8.,extent-8.)
	if gear or selected:
		var glow:=image(Art.kit("pick_ring"),x-1.,y-1.,extent+2.,extent+2.)
		glow.modulate=GOLD if selected else Color(.6,.9,.95,.6)
	if from_bag and int(st.count)>1:
		var count:=label("×"+str(int(st.count)),x+2.,y+extent-23.,extent-7.,22.,15,Color.WHITE)
		count.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
		count.add_theme_constant_override("outline_size",4)
		count.add_theme_color_override("font_outline_color",DARK)
	if from_bag and int(st.wear)<100 and not str(def.slot).is_empty():
		var track:=ColorRect.new()
		track.color=OK if int(st.wear)>30 else BAD
		track.mouse_filter=Control.MOUSE_FILTER_IGNORE
		track.position=Vector2(x+6.,y+extent-8.)
		track.size=Vector2(maxf(3.,(extent-12.)*st.wear/100.),3.)
		canvas.add_child(track)

func character_column()->void:
	panel(Rect2(30.,108.,273.,454.),Ui.card())
	heading(Journey.calling_name(p.calling),39.,115.,255.,20)
	mirror(38.,154.,256.,298.)
	gauge(tr("Health   %d / %d","player_hero")%[ceili(p.hp),int(a.hp)],"red",p.hp/float(a.hp),53.,464.,226.)
	gauge(tr("Stamina   %d / %d","player_hero")%[ceili(p.stamina),int(a.stamina)],"green",p.stamina/float(a.stamina),53.,492.,226.)
	var initial:=Kit.xp_for_level(p.level)
	var progress:=1. if p.level>=Kit.MAX_LEVEL else float(p.xp-initial)/maxi(1,Kit.next_xp(p)-initial)
	gauge(tr("XP   %d / %d","player_hero")%[int(p.xp),Kit.next_xp(p)],"gold",progress,53.,520.,226.)

func pack_page()->void:
	character_column()
	if page=="pack":dress_slots()
	var inventory:=page in ["pack","chest"] or sell_mode
	var visible_items:=choose_list()
	var selected:Dictionary={}
	if inventory:
		for item in visible_items:
			if item.uid==selected_uid:selected=item
		if selected.is_empty() and not visible_items.is_empty():
			selected=visible_items[0]
			selected_uid=int(selected.uid)
	else:
		if not choice in visible_items:choice=visible_items[0] if not visible_items.is_empty() else ""
		if not choice.is_empty():selected={"id":choice}
	var x:=324.
	if page=="chest":
		btn(tr("Withdraw","player_hero"),x,111.,104.,36.,switch_stock.bind(false),not sell_mode)
		btn(tr("Deposit","player_hero"),x+108.,111.,104.,36.,switch_stock.bind(true),sell_mode)
		label(tr("Stored  %d / %d","player_hero")%[Kit.chest(p).size(),Kit.MAX_CHEST],x+214.,111.,183.,36.,16,GOLD,true)
	elif page=="shop":
		btn(tr("Buy","player_hero"),x,111.,104.,36.,switch_stock.bind(false),not sell_mode)
		btn(tr("Sell","player_hero"),x+108.,111.,104.,36.,switch_stock.bind(true),sell_mode)
		label(str(s.service.get("name","")),x+224.,111.,178.,36.,17,GOLD,true)
	else:
		heading(tr("Crafting","player_hero") if page=="craft" else tr("Inventory","player_hero"),x,108.,229.,21)
		if page=="pack":btn(tr("Sort","player_hero"),x+311.,109.,93.,35.,apply.bind("sort"))
	for i in FILTERS.size():
		btn(tr(FILTERS[i],"player_hero"),x+102.*i,156.,99.,32.,filter_to.bind(i),filter==i,"",15)
	for i in PER_PAGE:
		var col:=i%COLUMNS
		var row:=i/COLUMNS
		var pos:=Vector2(x+68.*col,200.+row*68.)
		if i>=visible_items.size():
			panel(Rect2(pos,Vector2.ONE*62.),Ui.box(Color("081525aa"),Color("665532"),1,4,0.,0.))
			continue
		var st:Dictionary=visible_items[i] if inventory else {"id":visible_items[i]}
		draw_slot(st,pos.x,pos.y,62.,inventory)
	if visible_items.is_empty():label(tr("Nothing in this category","player_hero"),x,276.,397.,54.,19,FAINT,true)
	if offset>0:btn("‹",x,474.,38.,32.,next_page.bind(-PER_PAGE),false,tr("Previous page","player_hero"),24)
	if has_next:btn("›",x+366.,474.,38.,32.,next_page.bind(PER_PAGE),false,tr("Next page","player_hero"),24)
	label(tr("Load   %.1f / %.1f kg","player_hero")%[a.weight,a.capacity],x+46.,474.,308.,33.,18,BAD if a.weight>.9*a.capacity else PAPER,true)
	comparison(selected)
	panel(Rect2(745.,108.,313.,454.),Ui.card())
	if page=="chest":
		chest_detail(selected)
		return
	if selected.is_empty():return
	var id:String=selected.id
	var d:=Kit.item(id)
	image(Kit.icon(id),847.,115.,108.,106.)
	heading(Kit.title(id),751.,220.,301.,18)
	divider(764.,257.,274.)
	if inventory:
		bag_detail(d,selected)
	else:
		supply_detail(d,id)

func bag_detail(d:Dictionary,st:Dictionary)->void:
	var uid:=int(st.uid)
	var info:=Kit.describe(p,uid)
	var worn:=Kit.is_equipped(p,uid)
	if worn:info=tr("Equipped","player_hero")+"   ·   "+info
	label(info,767.,270.,269.,102.,16,PAPER,true,true)
	if sell_mode:
		var price:=Merchants.sell_price(s.host.game,s.town,p,s.service.site,uid)
		if price>0:primary(tr("Sell one   ·   %d gold","player_hero")%price,768.,404.,266.,43.,apply.bind("sell",uid))
		else:label(tr("Unequip this item first.","player_hero") if worn else tr("No suitable buyer or funds here.","player_hero"),768.,404.,266.,43.,17,FAINT,true)
		return
	var fee:=Merchants.repair_price(s.host.game,s.town,p,s.service.site,uid) if s.service.get("forge",false) else 0
	var usable:bool=d.kind in ["armor","weapon","charm","supply"]
	if usable:
		primary(Kit.action(p,uid),766.,379.,269.,40.,apply.bind("use",uid))
	if fee>0:
		btn(tr("Repair   ·   %d gold","player_hero")%fee,766.,428.,163.,36.,apply.bind("repair",uid) if int(p.gold)>=fee else Callable(),false,tr("Visit the hall or a workshop.","player_hero"),15)
	elif int(st.wear)<100 and Kit.repair_price(p,uid)>0:
		btn(tr("Repair unavailable","player_hero"),766.,428.,163.,36.,Callable(),false,tr("Restock or find a suitable craftsman.","player_hero"),14)
	elif int(st.count)>1 and not d.get("keepsake",false):
		btn(tr("Split stack","player_hero"),766.,428.,163.,36.,apply.bind("split",uid))
	if not worn and not d.get("keepsake",false):
		var b:=btn(tr("Confirm","player_hero") if removing else tr("Drop","player_hero"),937.,428.,98.,36.,discard,false,tr("Leave one item on the ground.","player_hero"),15)
		if removing:Ui.make_danger(b)
	if usable:
		label(tr("Assign to belt","player_hero"),765.,474.,268.,24.,16,FAINT,true)
		for n in range(1,5):
			var active:bool=int(Journey.shortcut(p,n).get("uid",-1))==uid
			btn(str(n),786.+(n-1)*59.,504.,54.,36.,apply.bind("bind",[uid,n]),active)
	elif d.kind=="material":btn(tr("View recipes","player_hero"),766.,493.,268.,39.,navigate.bind("craft"))

func supply_detail(d:Dictionary,id:String)->void:
	var details:=tr(d.desc,"player_hero")
	if d.kind=="weapon":details+="\n"+tr("%d damage  ·  %.1f m  ·  %.2f s","player_hero")%[d.damage,d.range,d.delay]
	if d.kind=="supply" and d.energy>0:
		details+="\n"+tr("Health +%d  ·  Stamina +%d","player_hero")%[Kit._recovery(p,d.healing),Kit._recovery(p,d.energy)]
	if d.kind=="armor":details+="\n"+tr("+%d armour","player_hero")%int(d.armor)
	label(details,764.,274.,275.,85.,16,PAPER,true,true)
	if page=="craft":
		var available:bool=s.can_forge(id)
		var enough:=Kit.can_craft(p,id,p.age)
		label(Kit.recipe_text(p,id),767.,355.,269.,73.,16,OK if available and enough else GOLD,true,true)
		if available:
			var b:=primary(tr("Craft","player_hero"),768.,461.,267.,43.,apply.bind("craft",id))
			b.disabled=not enough
		else:label(tr("Requires a suitable workshop.","player_hero"),768.,443.,267.,68.,17,FAINT,true,true)
	else:
		var offer:=Merchants.quote(s.host.game,s.town,p,s.service.site,id)
		label(tr("Carrying %d","player_hero")%Kit.count(p,id)+"   ·   "+tr("In stock %d","player_hero")%offer.available,768.,375.,267.,37.,17,FAINT,true)
		var reason:=""
		if offer.available<=0:reason=tr("Sold out in this town.","player_hero")
		elif int(p.gold)<int(offer.price):reason=tr("Not enough gold.","player_hero")
		elif not Kit.can_add(p,id):reason=tr("Not enough pack space.","player_hero")
		var b:=primary(tr("Buy   ·   %d gold","player_hero")%offer.price,768.,441.,267.,43.,apply.bind("buy",id))
		b.name="Buy"
		b.disabled=not reason.is_empty()
		label(reason,757.,487.,288.,52.,16,BAD,true,true)

func skills_page()->void:
	character_column()
	heading(tr("Talents   ·   %d points","player_hero")%int(p.points),319.,108.,449.,22)
	for i in Kit.SKILLS.size():
		var id:String=Kit.SKILLS[i]
		var y:=154.+67.*i
		image(Kit.icon(id),321.,y,58.,58.)
		label(Kit.skill_title(id),387.,y+1.,218.,26.,18,GOLD)
		label(Kit.skill_desc(id),387.,y+25.,291.,36.,15,FAINT,false,true)
		var rank:=int(p.skills[id])
		label("%d / %d"%[rank,Kit.MAX_SKILL],614.,y,72.,27.,17,PAPER,true)
		btn("+",695.,y+7.,51.,43.,apply.bind("spend",id) if rank<Kit.MAX_SKILL and p.points>0 else Callable(),false,Kit.skill_desc(id),22)
	panel(Rect2(762.,109.,295.,452.),Ui.card())
	heading(tr("Combat","player_hero"),775.,119.,266.)
	var rows:=[[tr("Damage","player_hero"),str(int(a.damage))],[tr("Reach","player_hero"),"%.1f m"%a.range],[tr("Strike cost","player_hero"),str(a.cost)],[tr("Recovery","player_hero"),"%.2f s"%a.delay],[tr("Armour","player_hero"),str(a.armor)],[tr("Absorption","player_hero"),"%d%%"%roundi(a.block*100.)],[tr("Movement","player_hero"),"%d%%"%roundi(a.speed*100.)]]
	for i in rows.size():metric(rows[i][0],rows[i][1],789.,162.+28.*i,241.)
	divider(782.,363.,252.)
	heading("R   ·   "+Journey.technique(p),775.,382.,266.,19)
	label(Journey.technique_text(p),782.,415.,256.,84.,17,PAPER,true,true)
	label(tr("55 s recharge","player_hero"),793.,503.,235.,31.,16,FAINT,true)

func town_page()->void:
	var site:String=s.service.get("site","")
	if site=="ruins":
		ruins_page(s.service.landmark)
		return
	var here:Dictionary=s.town
	if here.is_empty() or site.is_empty():
		label(tr("Stand near a public entrance.","player_hero"),43.,165.,1002.,80.,18,GOLD,true)
		return
	var hall:=site=="hall"
	panel(Rect2(31.,109.,309.,450.),Ui.card())
	heading(here.get("name",tr("District","player_hero")),43.,120.,285.,23)
	var pic:="ui-art-v263_bld_hall" if hall else "ui-art-v306_card_trade"
	var portrait:=Ui.portrait(art(pic),146.,true)
	portrait.position=Vector2(112.,160.)
	canvas.add_child(portrait)
	label(str(s.service.name),54.,310.,263.,29.,19,GOLD,true)
	label(tr("Local standing   %d / 100","player_hero")%Journey.standing(p,here),54.,335.,263.,28.,17,FAINT,true)
	var line:=381.
	if s.can_store():
		btn(tr("Personal chest","player_hero"),61.,365.,250.,38.,navigate.bind("chest"))
		line=408.
	if s.service.shop:
		btn(tr("Buy and sell","player_hero"),61.,line,250.,40.,navigate.bind("shop"))
		line+=49.
	if s.service.forge:
		btn(tr("Craft","player_hero"),61.,line,122.,40.,navigate.bind("craft"))
		btn(tr("Repair","player_hero"),189.,line,122.,40.,navigate.bind("pack"),false,tr("Repair damaged items in the pack.","player_hero"))
		line+=49.
	if s.service.beds:
		var fee:=Journey.rest_price(p,here)
		btn(tr("Rest   ·   %d gold","player_hero")%fee if fee>0 else tr("Free lodging","player_hero"),61.,line,250.,40.,apply.bind("rest"))
	heading(tr("Quartermaster","player_hero") if hall else tr("Local news","player_hero"),355.,114.,690.,22)
	label(Journey.dialogue(p,here) if hall else local_news(site),385.,161.,640.,66.,19,PAPER,true,true)
	var choices:=Journey.responses(p) if hall else {}
	var x:=380. if choices.size()>1 else 547.
	for id:String in choices:
		primary(choices[id],x,238.,316.,44.,apply.bind("reply",id))
		x+=329.
	if choices.is_empty():
		label(Journey.story_goal(p),379.,227.,644.,62.,17,FAINT,true,true)
	divider(374.,294.,662.)
	if not hall:
		label(tr("The quartermaster works at the town hall.","player_hero"),388.,326.,620.,65.,19,PAPER,true,true)
		btn(tr("Mark the capital","player_hero"),555.,437.,292.,40.,apply.bind("track","home"))
		return
	heading(tr("Local contracts","player_hero"),370.,312.,666.,18)
	if p.delivery.is_empty():
		if float(p.get("nextOrder",0))>float(s.game_time):
			label(tr("More work in %d s.","player_hero")%ceili(p.nextOrder-s.game_time),388.,376.,624.,50.,19,FAINT,true)
			return
		var i:=0
		for id:String in Journey.ORDERS:
			var start_x:=374.+(i%2)*332.
			var y:=353.+(i/2)*101.
			var card:=btn("",start_x,y,320.,93.,apply.bind("contract",id),false,tr("Accept this contract","player_hero"))
			Ui.card_button(card)
			card.name="Contract_"+id
			var asset:String=Journey.ORDERS[id][1]
			image(Kit.icon(asset if asset!="" else "guard"),start_x+10.,y+17.,58.,58.)
			label(Journey.order_name(id),start_x+76.,y+8.,235.,25.,17,GOLD)
			label(Journey.order_text(p,id),start_x+76.,y+30.,231.,54.,15,PAPER,false,true)
			i+=1
	else:
		var key_:String=p.delivery.order
		label(Journey.order_name(key_)+"   ·   "+p.delivery.name,390.,351.,621.,42.,20,GOLD,true)
		label(Journey.order_text(p,key_),395.,398.,603.,50.,18,PAPER,true,true)
		var b:=primary(tr("Deliver","player_hero"),423.,472.,273.,42.,apply.bind("contract","turn_in"))
		b.disabled=not Journey.delivery_ready(p) or int(p.delivery.town)!=int(here.id)
		btn(tr("Abandon","player_hero"),706.,472.,273.,42.,apply.bind("abandon"))

func local_news(site:String)->String:
	match site:
		"hunter","lumber","farm","fisher":return tr("Look for game beyond the last houses. Mark wild game on your compass with Tab.","player_hero")
		"market","trading_post","merchant_house","dock":return tr("Local outfitters carry gear from the current age. Old weapons can still be repaired.","player_hero")
		"barracks","smith","workshop","guildhall":return tr("Raise your guard just before a blow to parry. Repair worn equipment in your pack here.","player_hero")
		"inn","tavern","temple":return tr("We keep a bed for the wounded. Those who have earned twelve standing stay at no charge.","player_hero")
	return tr("Pick up fallen wood, herbs and flint with F. Open the craft page to see what you can make.","player_hero")

func move_log(direction:int)->void:
	scroll_log=clampi(scroll_log+direction,0,maxi(0,p.log.size()-1))
	rebuild()

func journal_page()->void:
	panel(Rect2(30.,108.,499.,452.),Ui.card())
	heading(Journey.story_name(p),48.,121.,462.,22)
	label(Journey.story_goal(p),67.,161.,423.,75.,18,PAPER,true,true)
	btn(tr("Track story","player_hero"),166.,242.,226.,37.,apply.bind("track","story"),p.tracking=="story")
	divider(65.,294.,430.)
	if p.delivery.is_empty():
		heading(tr("Local contracts","player_hero"),45.,314.,467.,19)
		label(tr("Ask the quartermaster for work at a town hall. Complete a contract to earn gold, experience and local standing.","player_hero"),65.,356.,425.,104.,18,PAPER,true,true)
		btn(tr("Track capital","player_hero"),167.,480.,226.,38.,apply.bind("track","home"),p.tracking=="home")
	else:
		heading(Journey.order_name(p.delivery.order),45.,316.,467.,19)
		label(str(p.delivery.name),71.,359.,420.,29.,18,GOLD,true)
		var open:=not Journey.issuer(s.host.game,p).is_empty()
		var objective:=Journey.order_text(p,p.delivery.order) if open else tr("This town is no longer yours. Recapture it to deliver the order or abandon the contract.","player_hero")
		label(objective,66.,389.,425.,71.,18,PAPER if open else BAD,true,true)
		btn(tr("Track order","player_hero"),74.,480.,194.,38.,apply.bind("track","work") if open else Callable(),open and p.tracking=="work")
		btn(tr("Abandon","player_hero"),280.,480.,202.,38.,apply.bind("abandon"))
	heading(tr("Field notes","player_hero"),554.,111.,495.,20)
	var count:int=p.log.size() if p.log is Array else 0
	for i in 4:
		if i+scroll_log>=count:break
		var row:Dictionary=p.log[scroll_log+i]
		var y:=166.+i*68.
		label("%d min"%floori(float(row.get("when",0.))/60.),559.,y+2.,86.,32.,15,GOLD)
		var line:=label(str(row.text),639.,y,410.,61.,16,PAPER,false,true)
		line.max_lines_visible=3
	if scroll_log>0:btn("‹",672.,439.,55.,34.,move_log.bind(-4),false,tr("Newer entries","player_hero"),24)
	if count>4:label("%d / %d"%[scroll_log+1,count],737.,439.,105.,34.,16,GOLD,true)
	if count>scroll_log+4:btn("›",849.,439.,55.,34.,move_log.bind(4),false,tr("Older entries","player_hero"),24)
	divider(564.,478.,472.)
	label(tr("Hunts  %d    ·    Foes  %d    ·    Contracts  %d","player_hero")%[p.hunts,p.raids,p.assists],558.,502.,489.,32.,17,GOLD,true)

func help_page()->void:
	var rows:=[
		["W A S D",tr("Move","player_hero")],["Shift",tr("Sprint","player_hero")],["Space",tr("Jump","player_hero")],[tr("Left mouse","player_hero"),tr("Strike or fire","player_hero")],
		[tr("Right mouse","player_hero"),tr("Guard, parry or aim","player_hero")],["Q",tr("Dodge in your movement direction","player_hero")],["R",Journey.technique(p)],["1 – 4",tr("Use belt slots","player_hero")],
		["E",tr("Talk, trade, climb, survey or gather","player_hero")],["F",tr("Gather or recover dropped gear","player_hero")],
		["Tab",tr("Cycle compass destinations","player_hero")],["I",tr("Pack, equipment and repairs","player_hero")],["C",tr("Spend skill points","player_hero")],
		["K",tr("Craft items","player_hero")],["J  /  T",tr("Read journal / plan a journey","player_hero")],["P",tr("Pause or resume the game","player_hero")]]
	for i in rows.size():
		var x:=54.+(i/8)*504.
		var y:=111.+(i%8)*45.
		panel(Rect2(x,y,130.,37.),Ui.card())
		label(rows[i][0],x+4.,y,122.,37.,16,GOLD,true)
		label(rows[i][1],x+144.,y,340.,37.,17,PAPER)
	divider(72.,484.,939.)
	label(tr("Pack   ·   Drag to equip or merge. Enter or right-click to use. Press 1–4 to assign to the belt.","player_hero"),42.,490.,1004.,33.,17,PAPER,true)
	label(tr("Tab or Esc closes the book. Esc returns to strategy. H resumes your journey.","player_hero"),42.,526.,1004.,33.,18,GOLD,true)

func chest_detail(selected:Dictionary)->void:
	heading(tr("Personal chest","player_hero"),755.,118.,292.,20)
	if not selected.is_empty():
		var id:String=selected.id
		image(Kit.icon(id),865.,158.,75.,75.)
		heading(Kit.title(id),757.,228.,290.,17)
		label(Kit.describe(p,selected.uid),768.,264.,265.,89.,15,PAPER,true,true)
		var action:="store" if sell_mode else "withdraw"
		var caption:=tr("Store stack","player_hero") if sell_mode else tr("Take stack","player_hero")
		if not sell_mode and int(selected.count)>1:
			var n:=Kit.load_size(p,int(selected.uid))
			if n>0 and n<int(selected.count):caption=tr("Take %d of %d","player_hero")%[n,int(selected.count)]
		primary(caption,768.,362.,268.,38.,apply.bind(action,int(selected.uid)))
	else:
		image(Kit.icon("gold"),864.,175.,72.,72.)
		label(tr("Your capital keeps equipment and gold safe, even after a defeat.","player_hero"),775.,266.,250.,104.,18,PAPER,true,true)
	divider(771.,412.,261.)
	label(tr("Stored gold   %d","player_hero")%Kit.chest_gold(p),770.,427.,260.,30.,18,GOLD,true)
	var maximum:=int(p.gold) if sell_mode else Kit.chest_gold(p)
	label(tr("Deposit gold","player_hero") if sell_mode else tr("Take gold","player_hero"),770.,457.,259.,28.,16,FAINT,true)
	for i in 3:
		var amount:int=[1,10,maximum][i]
		btn(tr("All","player_hero") if i==2 else str(amount),775.+i*86.,492.,80.,36.,apply.bind("deposit" if sell_mode else "take_gold",amount) if amount>0 and amount<=maximum else Callable())

func secondary_action(event:InputEvent,uid:int)->void:
	if not event is InputEventMouseButton or not event.pressed:return
	if event.button_index!=MOUSE_BUTTON_RIGHT and not (event.button_index==MOUSE_BUTTON_LEFT and event.double_click):return
	if page=="pack":apply("use",uid)

func start_drag(_at:Vector2,uid:int)->Variant:
	var source:=Kit.stack(p,uid)
	if source.is_empty() and page=="chest":source=Kit.chest_stack(p,uid)
	if source.is_empty():return null
	var ghost:=TextureRect.new()
	ghost.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	ghost.size=Vector2.ONE*56.
	ghost.texture=Kit.icon(source.id)
	ghost.modulate=Color(1,1,1,.75)
	set_drag_preview(ghost)
	return {"item":uid,"page":page,"source":canvas.get_instance_id()}

func can_drop(_at:Vector2,data:Variant,uid:int)->bool:
	return data is Dictionary and data.get("page") == page and data.get("source")==canvas.get_instance_id() and data.get("item")!=uid

func drop_onto(at:Vector2,data:Variant,uid:int)->void:
	if can_drop(at,data,uid):apply.call_deferred("merge",[int(data.item),uid])

func dress_slots()->void:
	var slots:=["head","body","feet","weapon","shield","charm"]
	for n in slots.size():
		var slot:String=slots[n]
		var worn:=Kit.stack(p,int(p.gear[slot]))
		var x:=44. if n<3 else 242.
		var y:=166.+(n%3)*73.
		var tag:=Kit.slot_title(slot)
		var title:=tr("Empty","player_hero") if worn.is_empty() else Kit.title(worn.id)
		var b:=btn("",x,y,46.,46.,inspect_slot.bind(slot),false,tag+"  ·  "+title)
		b.name="Worn_"+slot
		Ui.card_button(b,not worn.is_empty())
		b.set_drag_forwarding(Callable(),can_equip_here.bind(slot),equip_here.bind(slot))
		if worn.is_empty():
			label("–",x,y,46.,46.,17,FAINT,true)
		else:
			var thumb:=image(Kit.icon(worn.id),x+3.,y+3.,40.,40.)
			if slot=="shield" and a.ranged:thumb.modulate=Color(.74,.74,.74,.71)
		label(tag,x-7.,y+46.,60.,20.,13,FAINT,true)

func inspect_slot(slot:String)->void:
	var uid:=int(p.gear[slot])
	filter=1
	offset=0
	selected_uid=uid
	removing=false
	if uid>0:
		var n:=0
		for st:Dictionary in p.bag:
			if int(st.uid)==uid:
				offset=(n/PER_PAGE)*PER_PAGE
				break
			if Kit.item(st.id).kind in ["weapon","armor","charm"]:n+=1
	rebuild()

func can_equip_here(at:Vector2,data:Variant,slot:String)->bool:
	if not can_drop(at,data,int(p.gear[slot])):return false
	var item:=Kit.stack(p,int(data.item))
	return not item.is_empty() and Kit.item(item.id).slot==slot

func equip_here(at:Vector2,data:Variant,slot:String)->void:
	if can_equip_here(at,data,slot):apply.call_deferred("use",int(data.item))

func ruin_reward(reward:Dictionary)->String:
	var lines:=PackedStringArray()
	var stock:Dictionary=Feedback.Economy.DATA.data.resource_names
	for key in reward:
		var name:=str(stock.get(key,key))
		if key=="science":name="Research"
		elif key=="bread":name="Food"
		lines.append("%s %d"%[tr(name,"player_hero"),int(reward[key])])
	return ", ".join(lines)

func ruins_page(site:Dictionary)->void:
	var stage:=int(site.get("surveyStage",0))
	var claimed:bool=site.get("claimedBy")!=null
	panel(Rect2(31.,109.,309.,450.),Ui.card())
	heading(tr("Field expedition","player_hero"),43.,120.,285.,21)
	var portrait:=Ui.portrait(art("ui-art-v263_cmd_explore"),174.,true)
	portrait.position=Vector2(98.,168.)
	canvas.add_child(portrait)
	label(tr("Map square  %d, %d","player_hero")%[int(site.c)+1,int(site.r)+1],51.,357.,267.,33.,18,GOLD,true)
	label(tr("Resolve this site for 35 XP. Research and recovered goods go to your realm.","player_hero"),61.,397.,249.,113.,17,FAINT,true,true)
	heading(str(site.get("title",tr("Ruins","player_hero"))),360.,121.,687.,23)
	var clue:Dictionary=site.get("surveyClue",{})
	var story:=Discoveries.clue_text(clue)
	if not claimed and stage<2:
		story=tr("An old passage leads below the fallen stones. Survey the entrance to see what the builders left behind.","player_hero")
		if stage==1:story=tr("The entrance is open. Leave the book to let time pass, then return to examine the markings.","player_hero")
	label(story,379.,184.,650.,80.,20,PAPER,true,true)
	divider(380.,274.,650.)
	if claimed:
		var record:=tr("You left the site intact.","player_hero") if site.get("ruinResolution")=="preserved" else tr("The find has been sent to the settlement.","player_hero")
		label(record,373.,303.,657.,64.,19,GOLD,true,true)
		btn(tr("Track known ruins","player_hero"),562.,419.,292.,46.,apply.bind("track","ruins"))
	elif stage<2:
		var left:=ceili(float(site.get("surveyReadyAt",0.))-float(s.game_time))
		if left>0:
			label(tr("Securing the passage   ·   %d s","player_hero")%left,393.,319.,616.,51.,20,GOLD,true)
			primary(tr("Back to the field","player_hero"),531.,409.,340.,48.,s.dismiss_book)
		else:
			primary(tr("Open the entrance","player_hero") if stage==0 else tr("Read the inscription","player_hero"),510.,358.,380.,51.,apply.bind("survey","survey"))
	else:
		var extra:=tr("This decision is permanent.","player_hero")
		if not Discoveries.linked_site(s.host.game,site).is_empty():
			extra=tr("Preserving the site lets you confirm its record at the next location for 12 more research points.","player_hero")
		label(extra,378.,293.,648.,85.,17,FAINT,true,true)
		btn(tr("Send to the settlement","player_hero"),370.,399.,324.,52.,apply.bind("survey","recover"))
		btn(tr("Preserve intact","player_hero"),712.,399.,324.,52.,apply.bind("survey","preserve"))
		label(ruin_reward(site.get("reward",{})),377.,462.,310.,74.,17,OK,true,true)
		label(tr("+20 research","player_hero"),719.,462.,310.,74.,17,OK,true,true)

func comparison(selected:Dictionary)->void:
	var next:=Journey.compare(p,selected,s.game_time)
	var ids:=["damage","armor","block"]
	var slot:=str(Kit.item(str(selected.get("id",""))).get("slot",""))
	if slot=="charm":ids=["damage","hp","stamina"]
	elif slot in ["feet","body"]:ids=["armor","speed","block"]
	elif slot=="weapon" and not next.is_empty() and a.ranged==next.ranged:
		ids=["damage","range","delay"]
	var names:={"damage":tr("Damage","player_hero"),"armor":tr("Armour","player_hero"),"block":tr("Block","player_hero"),
		"range":tr("Reach","player_hero"),"delay":tr("Recovery","player_hero"),"speed":tr("Movement","player_hero"),
		"hp":tr("Health","player_hero"),"stamina":tr("Stamina","player_hero")}
	for i in ids.size():
		var id:String=ids[i]
		var x:=324.+i*135.
		var old:=float(a[id])
		var value:=float(next.get(id,old))
		var change:=value-old
		var text:=amount(id,old)
		var tint:=PAPER
		if not is_zero_approx(change):
			text+=" → "+amount(id,value)
			tint=OK if (change<0.)==(id=="delay") else BAD
		label(names[id],x,507.,131.,21.,14,FAINT,true)
		label(text,x,529.,131.,28.,16,tint,true)

func amount(id:String,value:float)->String:
	match id:
		"speed","block":return "%d%%"%roundi(value*100.)
		"range":return "%.1f m"%value
		"delay":return "%.2f s"%value
	return str(roundi(value))

# Only the selected destination requests a route. Pagination and switching
# between vessels reuse quotes while the simulation is paused.
func select_stop(index:int)->void:
	stop_index=index
	route_index=0
	journeys=[] if stops.is_empty() else Travel.routes(s.host,s.p,stops[index])
	rebuild()

func cycle_route(direction:int)->void:
	route_index=posmod(route_index+direction,journeys.size())
	rebuild()

func travel_page()->void:
	panel(Rect2(31.,108.,372.,453.),Ui.card())
	heading(tr("Known destinations","player_hero"),43.,118.,348.,22)
	panel(Rect2(417.,108.,641.,453.),Ui.card())
	if stops.is_empty():
		image(art("ui-art-v263_cmd_map"),125.,218.,184.,184.)
		heading(tr("Beyond the gates","player_hero"),435.,213.,601.,24)
		label(tr("Explore another friendly town or discover ruins to plan a journey. You can also walk across a tile border.","player_hero"),476.,269.,522.,172.,20,PAPER,true,true)
		return
	var first:=stop_index-stop_index%6
	for i in range(first,mini(first+6,stops.size())):
		var dest:Dictionary=stops[i]
		var y:=164.+(i-first)*55.
		var b:=btn("",45.,y,343.,49.,select_stop.bind(i),i==stop_index)
		b.name="Stop_"+str(i)
		Ui.card_button(b,i==stop_index)
		image(art("ui-art-v263_cmd_map" if dest.ruins else "ui-art-v263_bld_hall"),52.,y+4.,41.,41.)
		label(dest.title,104.,y,182.,48.,18,GOLD if i==stop_index else PAPER)
		label("%d, %d"%[dest.c,dest.r],288.,y,96.,48.,16,FAINT,true)
	if first>0:btn("‹",48.,503.,43.,38.,select_stop.bind(first-6))
	if first+6<stops.size():btn("›",345.,503.,43.,38.,select_stop.bind(first+6))
	label("%d  /  %d"%[stop_index+1,stops.size()],109.,503.,219.,38.,18,FAINT,true)
	heading(stops[stop_index].title,448.,122.,577.,24)
	divider(457.,162.,561.)
	if journeys.is_empty():
		image(art("fleet/quay"),662.,194.,145.,145.)
		label(tr("No route. Check access by land, shipbuilding, the depth of both ports and the sailing range of your fleet.","player_hero"),475.,349.,525.,147.,19,PAPER,true,true)
		return
	var q:Dictionary=journeys[route_index]
	var sea:bool=q.kind=="transport"
	var waiting:bool=sea and int(q.ship)<0
	var art_key:="fleet/transport" if sea else "ui-art-v263_cmd_map"
	var token:=Ui.portrait(art(art_key),140.,true)
	token.position=Vector2(470.,187.)
	canvas.add_child(token)
	var vessel:=tr("On foot","player_hero")
	if sea:
		vessel=tr("Waiting list","player_hero") if waiting else "%s  ·  #%d"%[Travel.Passage.Naval.vessel_title(q.kind,Travel.Passage.Naval.fleet_era(s.host.game,0)),q.ship]
	heading(vessel,620.,193.,393.,20)
	var itinerary:=tr("Walk %d tiles","player_hero")%q.walk.size()
	if sea:itinerary="%s   →   %s"%[q.fromName,q.toName]
	label(itinerary,624.,230.,385.,64.,19,PAPER,true,true)
	var seconds:=ceili(q.eta)
	var eta:=tr("About %d min %02d s","player_hero")%[floori(seconds/60.),seconds%60]
	if waiting:eta=tr("Departure time unknown","player_hero")
	label(eta,623.,295.,386.,36.,17,FAINT,true)
	if journeys.size()>1:
		btn("‹",520.,344.,45.,37.,cycle_route.bind(-1)).name="PreviousRoute"
		label(tr("Route %d of %d","player_hero")%[route_index+1,journeys.size()],574.,344.,323.,37.,17,GOLD,true)
		btn("›",903.,344.,45.,37.,cycle_route.bind(1)).name="NextRoute"
	var note:=tr("Keep the strategy clock running. Press H for progress or to cancel before boarding.","player_hero")
	if not sea:note=tr("Walk on the world map. Press H to check progress or stop on the way.","player_hero")
	if waiting:note=tr("No free transport. Wait at the port for up to three minutes. The fare is refunded if no vessel arrives.","player_hero")
	if p.gold<q.fare:note=tr("Not enough gold.","player_hero")
	if sea and not waiting and p.gold>=q.fare:
		var legs:=[tr("Walk to port","player_hero"),tr("Sea crossing","player_hero"),tr("After landing","player_hero")]
		var lengths:=[q.walk.size(),maxi(1,q.sea.size()),q.land.size()]
		for i in 3:
			var x:=449.+i*194.
			panel(Rect2(x,400.,187.,59.),Ui.card())
			label(legs[i],x+4.,402.,179.,25.,16,FAINT,true)
			label(tr("%d tiles","player_hero")%lengths[i],x+4.,426.,179.,27.,17,GOLD,true)
	else:label(note,454.,390.,568.,73.,17,BAD if p.gold<q.fare else PAPER,true,true)
	var caption:=tr("Set out on foot","player_hero")
	if sea:caption=tr("Wait for a ship  ·  %d gold","player_hero")%q.fare if waiting else tr("Book passage  ·  %d gold","player_hero")%q.fare
	var depart:=primary(caption,507.,480.,461.,51.,apply.bind("travel",q))
	depart.name="Depart"
	depart.tooltip_text=note
	depart.disabled=p.gold<q.fare
