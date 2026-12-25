extends VBoxContainer

const RouteCard=preload("res://scripts/trade_route_card.gd")
const Goods=preload("res://scripts/market_art.gd")
const W=preload("res://scripts/world_merchants.gd")
const Policy=preload("res://scripts/trade_policy.gd")
const Access=preload("res://scripts/market_access.gd")
const Art=preload("res://scripts/ui_action_art.gd")
const Ui=preload("res://scripts/ui_theme.gd")
const TABS:={"needs":["grain","Households"],"orders":["parcel","Supplies"],"tax":["coins","Taxes"],"routes":["map","Routes"],"lines":["tools","Processing"],"safety":["castle","Reserves"]}
const HEADINGS:={"food":"Staples","fabric":"Clothing materials","luxury":"Luxury foods"}
const NEED_STATUS:={"food":"Needs %d more staple foods for high satisfaction.","fabric":"Needs %d more clothing materials for high satisfaction.","luxury":"Needs %d more luxury foods for high satisfaction."}
const HOME_RAW:=["flax","raw_wool","raw_hide"]
const TAX_LABELS:={"independent":"Independent merchants","visitor":"Visiting merchants","resident":"Local sales","household":"Households"}

var host:Node
var city:Dictionary
var age:int
var page:="needs"
var expanded:=""
var selected:=""
var feedback:=""
var target:=12
var single_limit:=W.SINGLE_LOAD
var signature:=""
var body:VBoxContainer
var route_cards:Array[RouteCard]=[]

func refresh(game_host:Node,town:Dictionary)->void:
	host=game_host
	if city.is_empty() or city.id!=town.id:
		page="needs"
		single_limit=W.SINGLE_LOAD
		expanded=""
		selected=""
		feedback=""
		signature=""
	city=town
	age=int(host.game.ages[city.team])
	var realm:Dictionary=city.economy.realms[city.team]
	var current:=str([int(host.game.time/10.),age,realm.get("accessSeconds",{}).keys(),city.get("tradeTaxes",{}),city.get("tradeDisabled",false),
		city.get("supplyAgreements",{}),W.active_order(host.game,city),city.get("pausedLines",{})])
	if page=="routes":
		var journeys:=[]
		for cargo:Dictionary in host.game.get("shipments",[]):
			if shows_shipment(cargo):
				journeys.append([cargo.id,cargo.from,cargo.to,cargo.get("mode","road"),cargo.goods.keys(),cargo.get("leg",0),can_follow(cargo)])
		current+=str(journeys)
		if current==signature:
			for card in route_cards:card.update_state(host.game.time)
	if current!=signature:
		# Keep a live stock display without dismissing a drop-down or
		# resetting the number the player is currently editing.
		if is_instance_valid(body):
			for picker:OptionButton in body.find_children("*","OptionButton",true,false):
				if picker.get_popup().visible:return
			for amount:SpinBox in body.find_children("*","SpinBox",true,false):
				if amount.get_line_edit().has_focus():return
		signature=current
		draw_page()

func caption(key:String)->String:
	if key=="cereal":return tr("Cereals")
	return tr(str(W.Economy.DATA.data.resource_names.get(key,key.capitalize())))

func note(message:String,accent:=false)->Label:
	var label:=Label.new()
	label.text=message
	label.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	if accent:label.add_theme_color_override("font_color",Color("ffdc86"))
	body.add_child(label)
	return label

func flow()->HFlowContainer:
	var box:=HFlowContainer.new()
	box.add_theme_constant_override("h_separation",6)
	body.add_child(box)
	return box

func action(box:Container,icon:String,title:String,handler:Callable,active:=false)->Button:
	var button:=Art.medal(icon,title,handler,active,false)
	Ui.choose(button,active,11,4);button.add_theme_stylebox_override("disabled",Ui.button_plate("disabled",11,4))
	button.add_theme_font_size_override("font_size",15);button.add_theme_constant_override("h_separation",7);button.add_theme_constant_override("icon_max_width",30)
	button.custom_minimum_size=Vector2(button.get_minimum_size().x+38.,40.)
	box.add_child(button)
	return button

## One need of the families as a card: its picture, how many kinds reached them and a gauge.
func need_card(rack:Container,group:String,have:int,want:int)->void:
	var card:=Button.new();card.name="Need_"+group;Ui.card_button(card,expanded==group)
	card.custom_minimum_size=Vector2(210,92);card.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	card.accessibility_name="%s %d / %d"%[tr(HEADINGS[group]),have,want];card.tooltip_text=tr("Show what else would do")
	card.pressed.connect(expand.bind(group));rack.add_child(card)
	var line:=HBoxContainer.new();line.mouse_filter=Control.MOUSE_FILTER_IGNORE;line.add_theme_constant_override("separation",11);card.add_child(line)
	line.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT,Control.PRESET_MODE_MINSIZE,9)
	var face:=Ui.portrait(Art.texture({"food":"tech/milling","fabric":"tech/animal_husbandry","luxury":"tech/city_trade"}[group]),74,expanded==group);face.size_flags_vertical=Control.SIZE_SHRINK_CENTER;line.add_child(face)
	var words:=VBoxContainer.new();words.mouse_filter=Control.MOUSE_FILTER_IGNORE;words.size_flags_horizontal=Control.SIZE_EXPAND_FILL;words.alignment=BoxContainer.ALIGNMENT_CENTER;words.add_theme_constant_override("separation",2);line.add_child(words)
	var title:=Ui.heading(tr(HEADINGS[group]),16);title.clip_text=true;title.mouse_filter=Control.MOUSE_FILTER_IGNORE;words.add_child(title)
	var count:=Label.new();count.text="%d / %d"%[have,want];count.mouse_filter=Control.MOUSE_FILTER_IGNORE;count.add_theme_font_override("font",Ui.bold());count.add_theme_font_size_override("font_size",18);words.add_child(count)
	var bar:=ProgressBar.new();bar.max_value=want;bar.value=mini(have,want);bar.show_percentage=false;bar.custom_minimum_size.y=11;bar.mouse_filter=Control.MOUSE_FILTER_IGNORE
	bar.add_theme_stylebox_override("background",Ui.gauge());bar.add_theme_stylebox_override("fill",Ui.gauge("green" if have>=want else "gold"));words.add_child(bar)

func switch(tab:String)->void:
	page=tab
	feedback=""
	selected=""
	draw_page()

func draw_page()->void:
	route_cards.clear()
	if is_instance_valid(body):
		remove_child(body)
		body.queue_free()
	body=VBoxContainer.new()
	body.add_theme_constant_override("separation",6)
	add_child(body)
	var tabs:=flow()
	for tab:String in TABS:
		action(tabs,TABS[tab][0],tr(TABS[tab][1]),switch.bind(tab),tab==page)
	if not feedback.is_empty():note(feedback,true)
	match page:
		"needs":show_needs()
		"orders":show_orders()
		"tax":show_taxes()
		"routes":show_routes()
		"lines":show_lines()
		"safety":show_safety()

func expand(group:String)->void:
	expanded="" if expanded==group else group
	selected=""
	feedback=""
	draw_page()

func show_needs()->void:
	var realm:Dictionary=city.economy.realms[city.team]
	var need:Dictionary=Access.DATA.data.needs[clampi(age,0,Access.DATA.data.needs.size()-1)]
	note(tr("Recently supplied to families · select a card to find alternatives."))
	if not W.Needs.household_snapshot(city).market:note(tr("Staff a market to distribute more goods."),true)
	var rack:=HBoxContainer.new();rack.add_theme_constant_override("separation",10);body.add_child(rack)
	for group:String in HEADINGS:
		if int(need[group])>0:need_card(rack,group,Access.available(realm,group,age).size(),int(need[group]))
	for group:String in HEADINGS:
		if int(need[group])==0:continue
		var goods:=Access.available(realm,group,age)
		var short:=int(need[group])-goods.size()
		if short>0:
			note(tr(NEED_STATUS[group])%short,true)
			if group=="fabric" and not city.get("homeCraftOrders",false) and HOME_RAW.any(func(raw):return float(realm.resources.get(raw,0))>=4.):
				note(tr("Turn on “Commission household crafts” under Processing to turn stored flax, wool or hides into clothing materials."),true)
		if expanded!=group:continue
		if not goods.is_empty():note(tr("Delivered · %s")%", ".join(goods.map(caption)),true)
		var options:=flow()
		for key:String in Access.choices(group,age):
			if key in goods:continue
			for item:String in (["grain","bread","flour"] if key=="cereal" else [key]):
				var good:=Button.new()
				good.text=caption(item)
				Art.decorate(good,Art.good(item),28)
				good.icon=Goods.texture(item)
				good.custom_minimum_size=Vector2(good.get_minimum_size().x+32,38)
				good.pressed.connect(choose.bind(item))
				options.add_child(good)
		if not selected.is_empty():show_partners()

func choose(key:String)->void:
	selected=key
	feedback=""
	draw_page()

func partner_name(id:int)->String:
	if id<=-W.Exchange.VILLAGE_BASE:
		var tile:=-id-W.Exchange.VILLAGE_BASE
		return tr("Trading village (%d, %d)")%[tile%W.Grid.COLS,floori(float(tile)/W.Grid.COLS)]
	for other:Dictionary in host.game.cities:
		if int(other.id)!=id:continue
		var seen:Dictionary=host.game.explored[city.team] if int(city.team)<host.game.get("explored",[]).size() else {}
		if other.team!=city.team and not seen.has("%d:%d"%[other.c,other.r]):return tr("Unknown town")
		return str(other.name)
	return tr("Trading post")

func cancel(key:String)->void:
	if int(city.team)!=0:return
	if key=="":city.erase("preferredImport")
	else:city.get("supplyAgreements",{}).erase(key)
	feedback=tr("Order cancelled. Shipments already on the road will continue.")
	draw_page()

func show_orders()->void:
	var deals:Array=city.get("supplyAgreements",{}).values()
	var once:=W.active_order(host.game,city)
	if not once.is_empty():deals.push_front(once)
	for deal:Dictionary in deals:
		var row:=flow()
		var label:=Label.new()
		label.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
		label.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		label.custom_minimum_size.x=205.
		label.text="%s · %s → %s  %.0f / %.0f"%[tr("Once") if deal.has("until") else tr("Maintain"),partner_name(deal.source),caption(deal.key),W.city_stock(city).get(deal.key,0),deal.target]
		row.add_child(label)
		if int(city.team)==0:action(row,"close",tr("Cancel"),cancel.bind("" if deal.has("until") else deal.key))
	if deals.is_empty():note(tr("No active orders. Select a good to see suppliers."),true)
	var inbound:=W.incoming_goods(host.game,city)
	if not inbound.is_empty():
		var loads:=PackedStringArray()
		for key:String in inbound:
			if float(inbound[key])>.001:loads.append("%s ×%.1f"%[caption(key),inbound[key]])
		if not loads.is_empty():note(tr("On the way · %s")%", ".join(loads))
	var goods:=OptionButton.new()
	goods.fit_to_longest_item=false
	goods.custom_minimum_size.y=38
	goods.add_item(tr("Choose a good"))
	for key:String in W.Economy.DATA.data.resource_names:
		if key in ["gold","power"]:continue
		if Access.DATA.data.goods.has(key) and not Access.eligible(key,age):continue
		Art.add_choice(goods,Goods.texture(key),caption(key))
		goods.set_item_metadata(goods.item_count-1,key)
		if key==selected:goods.select(goods.item_count-1)
	goods.item_selected.connect(func(i):choose(str(goods.get_item_metadata(i)) if i else ""))
	body.add_child(goods)
	if not selected.is_empty():show_partners()
	elif int(city.team)==0:show_offers()

func show_offers()->void:
	if city.get("tradeDisabled",false):
		note(tr("Enable trade in the city overview first."))
		return
	var choices:Dictionary={}
	for partner:Dictionary in host.game.cities:
		if not Policy.connected(host.game,city,partner):continue
		var reserves:=W.demand(host.game,partner)
		for key:String in W.city_stock(partner):
			if key in ["gold","power"] or not W.Economy.DATA.data.resource_names.has(key):continue
			if Access.DATA.data.goods.has(key) and not Access.eligible(key,age):continue
			var surplus:=minf(Policy.export_limit(partner,key),float(W.city_stock(partner)[key])-float(reserves.get(key,0)))
			if surplus>=1.:choices[key]=int(choices.get(key,0))+floori(surplus)
	if choices.is_empty():
		no_supply()
		return
	note(tr("Reported surplus · select a good to check routes"),true)
	var options:=flow()
	var names:=choices.keys()
	names.sort_custom(func(a,b):return choices[a]>choices[b])
	for key:String in names.slice(0,8):
		var button:=action(options,Art.good(key),"%s ×%d"%[caption(key),choices[key]],choose.bind(key))
		button.icon=Goods.texture(key)
		button.size_flags_horizontal=Control.SIZE_SHRINK_BEGIN

func no_supply()->void:
	var known:=false
	for other:Dictionary in host.game.cities:
		if other.id==city.id:continue
		if Policy.connected(host.game,city,other):
			note(tr("No known trading partner has a surplus."))
			return
		var seen:Dictionary=host.game.explored[city.team] if int(city.team)<host.game.get("explored",[]).size() else {}
		if other.team==city.team or seen.has("%d:%d"%[other.c,other.r]):known=true
	if known:
		note(tr("No trading permission. Check relations and merchant access with known towns."))
		action(flow(),"trade",tr("Diplomacy"),host.game_hud.dock_menu.open_menu.bind("diplomacy"))
	else:
		note(tr("Send a scout to discover a town. Friendly towns can then offer goods here."))
		action(flow(),"walk",tr("Select a scout"),host.game_hud.dock_menu.open_menu.bind("armies"))

func single_quote(terms:Dictionary)->String:
	var quantity:=mini(single_limit,int(terms.quantity))
	return tr("Single delivery · %d units · about %.2f gold")%[quantity,quantity*terms.price]

func show_partners()->void:
	if int(city.team)!=0:return
	note(tr("%s · in storage %.1f")%[caption(selected),W.city_stock(city).get(selected,0)],true)
	if city.get("tradeDisabled",false):
		note(tr("Enable trade in the city overview first."))
		return
	var count:=0
	var units:SpinBox
	var blocked:PackedStringArray=[]
	var sea:=W.has_sea_activity(host.game)
	for other:Dictionary in host.game.cities:
		if not Policy.connected(host.game,city,other):continue
		var terms:=W.offer(host.game,city,other,selected)
		if terms.is_empty():continue
		var load_units:=mini(single_limit,int(terms.quantity))
		var legs:Variant=delivery_route(other,sea,load_units)
		if legs==null:
			blocked.append("%s ×%d"%[other.name,terms.available])
			continue
		if count==0:
			var setup:=flow()
			var single:=Label.new()
			single.text=tr("One order · up to")
			setup.add_child(single)
			units=SpinBox.new()
			units.name="SingleLimit"
			units.min_value=1
			units.max_value=W.SINGLE_LOAD
			units.value=single_limit
			units.value_changed.connect(func(value):single_limit=int(value))
			setup.add_child(units)
			var label:=Label.new()
			label.text=tr("Standing order · target stock")
			setup.add_child(label)
			var amount:=SpinBox.new()
			amount.min_value=1
			amount.max_value=mini(999,int(minf(999,W.Economy.storage_limit(W.buildings(city),selected))))
			amount.value=target
			target=int(amount.value)
			amount.value_changed.connect(func(value):target=int(value))
			setup.add_child(amount)
		note(tr("%s · %d available · %.2f gold each")%[other.name,terms.available,terms.price])
		var travel:=W.Exchange.trip_cost(W,host.game,city,legs)
		var per_unit:=0.
		for leg:Dictionary in legs:per_unit+=float(leg.get("secondsPerUnit",0.))
		if per_unit>0.:
			var eta:=note(tr("About %d min including the berth queue and unloading.")%ceili(travel.time/60.))
			units.value_changed.connect(func(value):
				var seconds:float=travel.time+per_unit*(mini(int(value),int(terms.quantity))-load_units)
				eta.text=tr("About %d min including the berth queue and unloading.")%ceili(seconds/60.))
		else:note(tr("Travel estimate · %d min before unloading.")%ceili(travel.time/60.))
		if terms.quantity>0:
			var quote:=note(single_quote(terms))
			units.value_changed.connect(func(_value):quote.text=single_quote(terms))
			var rate:=Policy.rate(other,"visitor")
			if rate>0.:note(tr("Entry duty at origin · %.1f%% of cargo. Further stops may charge duties.")%(100.*rate))
		else:
			note(tr("No room after incoming deliveries.") if terms.room<1 else tr("Insufficient gold above the reserve."))
		var row:=flow()
		action(row,"parcel",tr("Order once"),order.bind(other,false)).disabled=terms.quantity<=0
		action(row,"deed",tr("Maintain"),order.bind(other,true))
		count+=1
	if not blocked.is_empty():
		note(tr("No open route · %s")%", ".join(blocked),true)
		note(tr("Check road access or link the towns with docks. A road leg can span up to %d tiles between stops.")%W.ROAD_RANGE)
		action(flow(),"walk",tr("Select a scout"),host.game_hud.dock_menu.open_menu.bind("armies"))
	elif count==0:no_supply()

func delivery_route(source:Dictionary,sea:bool,load_units:=0)->Variant:
	return W.merchant_route(host.game,source,city,int(city.team),host.merchant_land_path,host.grid if sea else [],host.ensure_sea_distances() if sea else PackedInt32Array(),"visitor",float(load_units))

func order(source:Dictionary,standing:bool)->void:
	if int(city.team)!=0 or not Policy.connected(host.game,city,source):return
	# Access may have changed since the panel was drawn.
	var legs:Variant=delivery_route(source,W.has_sea_activity(host.game))
	var accepted:=false
	if legs==null:
		feedback=tr("No open route to this supplier.")
	elif standing:
		accepted=W.agree(host.game,city,source,selected,target)
		feedback=tr("Supply agreement saved.") if accepted else tr("Check storage and funds.")
	elif not W.active_order(host.game,city).is_empty():
		feedback=tr("Finish or cancel the current one-off order first.")
	else:
		accepted=W.request_import(host.game,city,source,selected,single_limit)
		feedback=tr("Ordered · %s ×%d")%[caption(selected),city.preferredImport.quantity] if accepted else tr("Check storage and funds.")
	if accepted:
		var terms:=W.Exchange.trip_cost(W,host.game,city,legs)
		feedback+=" "+tr("Travel estimate · %d min before unloading.")%ceili(terms.time/60.)
	draw_page()

func show_taxes()->void:
	note(tr("One duty per visit. Local merchants pay on local sales. Higher household taxes lower satisfaction."))
	for category:String in TAX_LABELS:
		var row:=HBoxContainer.new()
		body.add_child(row)
		var picture:=Art.picture({"visitor":"trade","resident":"city","independent":"walk","household":"house"}[category],Vector2(34,34))
		row.add_child(picture)
		var label:=Label.new()
		label.text=tr(TAX_LABELS[category])
		label.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
		label.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		row.add_child(label)
		var rate:=OptionButton.new()
		rate.custom_minimum_size=Vector2(94,38)
		var rates:=Policy.RATES.duplicate()
		var current:=Policy.rate(city,category)
		if not rates.any(func(v):return is_equal_approx(v,current)):
			rates.append(current)
			rates.sort()
		for value:float in rates:
			rate.add_item("%s%%"%str(snappedf(value*100.,.1)))
			if is_equal_approx(value,Policy.rate(city,category)):rate.select(rate.item_count-1)
		rate.disabled=int(city.team)!=0
		rate.item_selected.connect(func(i):Policy.set_rate(city,category,rates[i]))
		row.add_child(rate)
		var received:=float(city.get("tradeIncome",{}).get(category,0))
		if category=="visitor":received+=float(city.get("exchangeDuties",0.))
		var goods:Dictionary=city.get("tradeIncomeGoods",{}).get(category,{})
		if received>0. or not goods.is_empty():
			var paid:PackedStringArray=[]
			if received>0.:paid.append(tr("%.2f gold")%received)
			for key:String in goods:paid.append("%s ×%.2f"%[caption(key),goods[key]])
			note(tr("Collected · %s")%", ".join(paid),true)

func shows_shipment(cargo:Dictionary)->bool:
	if not cargo.has("goods") or not cargo.has("to") or not cargo.has("from"):return false
	if cargo.to==city.id or cargo.from==city.id or cargo.get("lastDutyCity",-1)==city.id:return true
	var leg:=int(cargo.get("leg",-1))
	return cargo.has("portStage") and leg>=0 and leg<cargo.get("legs",[]).size() and cargo.legs[leg].stop.cityId==city.id

func can_follow(cargo:Dictionary)->bool:
	return host.has_method("follow_merchant") and host.merchant_visible(cargo)

func show_routes()->void:
	note(tr("Redistribution hub") if Policy.hub(host.game,city) else tr("Regular imports and onward deliveries develop a trade hub."),true)
	if W.lodging(city):note(tr("Inn · %d min rest, saving %d min per stop.")%[W.INN_REST/60.,(W.CAMP_TIME-W.INN_REST)/60.])
	else:note(tr("Camp · %d min rest. Staff an inn to shorten the stop.")%[W.CAMP_TIME/60.])
	note(tr("Entry duty · independent %.1f%% · visiting %.1f%%")%[100.*Policy.rate(city,"independent"),100.*Policy.rate(city,"visitor")])
	for cargo:Dictionary in host.game.get("shipments",[]):
		if not shows_shipment(cargo):continue
		var transit:bool=cargo.to!=city.id and cargo.from!=city.id
		var route:=PackedStringArray([partner_name(cargo.from)])
		var previous:=int(cargo.from)
		if transit:route.append(str(city.name))
		else:
			for leg:Dictionary in cargo.get("legs",[]):
				var stop:=int(leg.stop.cityId)
				if stop!=previous and stop!=int(cargo.to):route.append(partner_name(stop))
				previous=stop
		route.append(partner_name(cargo.to))
		var direction:=tr("Transit") if transit else tr("Import") if cargo.to==city.id else tr("Export")
		var card:=RouteCard.new()
		body.add_child(card)
		card.build(host.game,cargo," → ".join(route),direction,caption)
		if can_follow(cargo):card.add_follow(host.follow_merchant.bind(cargo))
		route_cards.append(card)
	if route_cards.is_empty():note(tr("No active shipments. Open Supplies to place an order."))
	var labels:={"public":tr("Treasury"),"family":tr("Families"),"merchant":tr("Merchant house"),"independent":tr("Independent merchant")}
	if city.has("tradeTotals"):
		note(tr("Payments in gold · goods can still be in transit"))
		for account:String in city.tradeTotals:
			var totals:Dictionary=city.tradeTotals[account]
			note(tr("%s · sales %.2f · purchases %.2f · freight received %.2f / paid %.2f")%[labels[account],totals.sales,totals.purchases,totals.freightIn,totals.freightOut],true)
		var count:=0
		for row:Dictionary in city.get("tradeLedger",[]):
			if not row.has("gross"):continue
			var source:String=labels.independent if row.seller=="independent" else partner_name(row.from)
			var target:String=labels.independent if row.buyer=="independent" else partner_name(row.to)
			if row.from==row.to:
				source=labels[row.seller]
				target=labels[row.buyer]
			note(tr("%d min · %s → %s · %s ×%.2f @ %.2f = %.2f gold")%[floori(row.time/60.),source,target,caption(row.key),row.amount,row.unitPrice,row.gross],true)
			count+=1
			if count>=6:break
	note(tr("Goods dispatched and received"))
	for row:Dictionary in city.get("tradeHistory",[]).slice(0,10):
		var other:=partner_name(int(row.partner))
		note("%s → %s   ·   %s ×%.1f"%[other if row.incoming else city.name,city.name if row.incoming else other,caption(row.key),row.amount])

func show_fine_lines()->void:
	var Fine:=Access.Fine
	var products:Array=Fine.RECIPES.keys()
	products.sort()
	var shown:=false
	for product:String in products:
		var recipe:Dictionary=Fine.recipe(product,age)
		if recipe.is_empty():continue
		if not shown:
			note(tr("Master work: skilled workshops turn spare stock into fine goods. Heroes buy the gear; families buy the rest."))
			shown=true
		var row:=HBoxContainer.new()
		body.add_child(row)
		var picture:=TextureRect.new()
		picture.texture=Goods.texture(product)
		picture.custom_minimum_size=Vector2(36,36)
		picture.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
		row.add_child(picture)
		var labels:PackedStringArray=[]
		for building:String in recipe.works:
			if W.Economy.DATA.data.buildings.has(building):labels.append(tr(str(W.Economy.DATA.data.buildings[building].name)))
		var active:=W.buildings(city).any(func(b):return b.type in recipe.works and Access.open(b))
		var parts:PackedStringArray=[]
		for good:String in recipe.inputs:parts.append("%d %s"%[int(recipe.inputs[good]),caption(good)])
		var label:=Label.new()
		label.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		label.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
		label.text="%s → %s · %s"%[" + ".join(parts),caption(product)," / ".join(labels)]
		label.text+=" · "+tr("%.1f in store")%float(W.city_stock(city).get(product,0))
		if Fine.HERO_PRICE.has(product):label.text+=" · "+tr("heroes pay %d gold")%int(Fine.HERO_PRICE[product])
		elif product in Fine.HERO_GEAR:label.text+=" · "+tr("heroes trade up a tier with it")
		if not active:label.modulate=Color("aaa89e")
		row.add_child(label)
		var toggle:=CheckButton.new()
		toggle.button_pressed=not city.get("pausedLines",{}).get(product,false)
		toggle.disabled=int(city.team)!=0
		toggle.toggled.connect(func(on):
			if not city.has("pausedLines"):city.pausedLines={}
			city.pausedLines[product]=not on)
		row.add_child(toggle)

func show_lines()->void:
	note(tr("Processing spends raw stock. Leave a line off to keep its ingredients for families or trade."))
	for product:String in Access.LINES:
		if not Access.eligible(product,age):continue
		var line:Array=Access.LINES[product]
		var row:=HBoxContainer.new()
		body.add_child(row)
		var picture:=TextureRect.new()
		picture.texture=Goods.texture(product)
		picture.custom_minimum_size=Vector2(36,36)
		picture.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
		row.add_child(picture)
		var workshops:=Access.works(product)
		var labels:PackedStringArray=[]
		for building:String in workshops:labels.append(tr(str(W.Economy.DATA.data.buildings[building].name)))
		var active:=W.buildings(city).any(func(b):return b.type in workshops and Access.open(b))
		var label:=Label.new()
		label.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		label.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
		label.text="%d %s → %s · %s"%[line[2],caption(line[0]),caption(product)," / ".join(labels)]
		var held:=W.city_stock(city)
		label.text+=" · "+tr("%.1f in, %.1f out")%[held.get(line[0],0),held.get(product,0)]
		if not active:label.modulate=Color("aaa89e")
		row.add_child(label)
		var toggle:=CheckButton.new()
		toggle.button_pressed=not city.get("pausedLines",{}).get(product,false)
		toggle.disabled=int(city.team)!=0
		toggle.toggled.connect(func(on):
			if not city.has("pausedLines"):city.pausedLines={}
			city.pausedLines[product]=not on)
		row.add_child(toggle)
	show_fine_lines()

	if age>=1 and int(city.team)==0:
		var craft:=CheckButton.new()
		craft.name="HomeCraftOrders"
		craft.text=tr("Commission household crafts")
		craft.button_pressed=city.get("homeCraftOrders",false)
		craft.toggled.connect(func(on):
			city.homeCraftOrders=on
			draw_page.call_deferred())
		body.add_child(craft)
		note(tr("An occupied home and staffed market can supply one unit per minute for 1 gold. Uses 2 flax, wool or hides. Leather also uses 1 wood."))
		if craft.button_pressed:
			var product:=str(city.get("lastHomeCraft",""))
			note(tr("Last delivery · %s")%caption(product) if not product.is_empty() else tr("Waiting for surplus inputs, spending money or a household order."),true)

func show_safety()->void:
	var needs:=W.Needs.calculate(city,age)
	var realm:Dictionary=city.economy.realms[city.team]
	var sites:=W.buildings(city)
	var beds:=W.Economy.housing_capacity(sites)
	var supply:=tr("Food %.1f min · water %.1f min · housing %d / %d")%[needs.food_minutes,needs.water_minutes,realm.pop,beds]
	if needs.waterFetch:
		supply=tr("Food %.1f min · water carried home · housing %d / %d")%[needs.food_minutes,realm.pop,beds]
	note(supply,true)
	if int(city.team)!=0:return
	var emergency:=CheckButton.new()
	emergency.text=tr("Buy spare food from local families")
	emergency.button_pressed=city.get("localFoodOrders",false)
	emergency.toggled.connect(func(on):
		city.localFoodOrders=on
		draw_page.call_deferred())
	body.add_child(emergency)
	var rations:=CheckButton.new()
	rations.name="LocalArmyProvisions"
	rations.text=tr("Buy local food for troops and supply wagons")
	rations.button_pressed=city.get("armyFoodOrders",false)
	rations.toggled.connect(func(on):
		city.armyFoodOrders=on
		draw_page.call_deferred())
	body.add_child(rations)
	if rations.button_pressed:
		note(tr("Keep wages and family food reserves. Last minute · %.1f meals for %.1f gold")%[city.get("armyMealsBought",0),city.get("armyFoodSpent",0)])
	if emergency.button_pressed:
		note(tr("A staffed market buys up to the reserve, at least two minutes of meals. Last minute · %.1f meals")%city.get("localFoodBought",0))
	var quick:=flow()
	if needs.food_minutes<3.:
		action(quick,"grain",tr("Find food"),find_food)
	if needs.water_minutes<2. and not needs.waterFetch:
		action(quick,"hammer",tr("Build a well"),host.game_hud.dock_menu.choose_building_type.bind("well"))
	if beds<=realm.pop:
		action(quick,"castle",tr("Add housing"),host.game_hud.dock_menu.choose_building_type.bind("house"))
	action(quick,"tools",tr("Assign workers"),host.game_hud.dock_menu.open_menu.bind("labor"))
	note(tr("Keep food for meals and gold for construction. Limits apply to automatic trade and raw food processing."))
	for key:String in ["pantryReserve","treasuryReserve"]:
		var food:=key=="pantryReserve"
		var row:=HBoxContainer.new()
		body.add_child(row)
		var label:=Label.new()
		label.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		label.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
		label.text=tr("Food reserve in minutes") if food else tr("Gold reserve")
		row.add_child(label)
		var picker:=OptionButton.new()
		var values:=[0,2,3,4,6,10,15] if food else [0,10,25,50,100,200]
		var current:=int(city.get(key,0))
		if not values.has(current):
			values.append(current)
			values.sort()
		picker.custom_minimum_size=Vector2(100,38)
		for value:int in values:
			picker.add_item(str(value))
			if int(city.get(key,0))==value:picker.select(picker.item_count-1)
		picker.item_selected.connect(func(i):city[key]=values[i])
		row.add_child(picker)

func find_food()->void:
	var best:=""
	var meals:=0.
	for other:Dictionary in host.game.cities:
		if not Policy.connected(host.game,city,other):continue
		var stock:=W.city_stock(other)
		var need:=W.demand(host.game,other)
		for key:String in W.Economy.DATA.data.food_keys:
			if Access.DATA.data.goods.has(key) and not Access.eligible(key,age):continue
			var surplus:=minf(Policy.export_limit(other,key),float(stock.get(key,0))-float(need.get(key,0)))
			var offered:=minf(12.,floorf(surplus))*float(W.Economy.DATA.data.food_nutrition[key])
			if offered>meals:
				best=key
				meals=offered
	if best.is_empty():
		feedback=tr("No known trading partner has a surplus.")
	else:
		page="orders"
		selected=best
		feedback=""
	draw_page()
