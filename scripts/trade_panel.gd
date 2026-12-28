extends VBoxContainer

const RouteCard=preload("res://scripts/trade_route_card.gd")
const Goods=preload("res://scripts/market_art.gd")
const W=preload("res://scripts/world_merchants.gd")
const Market=preload("res://scripts/land_market.gd")
const Policy=preload("res://scripts/trade_policy.gd")
const Access=preload("res://scripts/market_access.gd")
const Art=preload("res://scripts/ui_action_art.gd")
const Ui=preload("res://scripts/ui_theme.gd")
const ChoiceRow=preload("res://scripts/choice_row.gd")
const Shield=preload("res://scripts/realm_shield.gd")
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
				journeys.append([cargo.id,cargo.from,cargo.to,cargo.get("mode","road"),cargo.goods.keys(),cargo.get("leg",0),RouteCard.interchanges(cargo),can_follow(cargo)])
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

## A line of small print on a card.
func line(box:Container,message:String,letters:=14)->Label:
	var label:=Label.new();label.text=message;label.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_size_override("font_size",letters)
	if letters<16:label.add_theme_color_override("font_color",Ui.TEXT_DIM)
	box.add_child(label)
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
	button.icon=Art.coin(button.icon)
	box.add_child(button)
	return button

## A command on a line of its own is as wide as its words.
func command(icon:String,title:String,handler:Callable)->Button:
	var button:=action(flow(),icon,title,handler);button.size_flags_horizontal=Control.SIZE_SHRINK_BEGIN
	button.custom_minimum_size.x+=26.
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
		if not Access.cargo_allowed(key,age):continue
		Art.add_choice(goods,Goods.texture(key),caption(key))
		goods.set_item_metadata(goods.item_count-1,key)
		if key==selected:goods.select(goods.item_count-1)
	goods.item_selected.connect(func(i):choose(str(goods.get_item_metadata(i)) if i else ""))
	goods.hide();body.add_child(goods)
	show_shelf(goods)
	if not selected.is_empty():show_partners()
	elif int(city.team)==0:show_offers()

## Every good that can be ordered lies on the shelf; the list behind it keeps the choice.
func show_shelf(goods:OptionButton)->void:
	var shelf:=HFlowContainer.new();shelf.name="Shelf";body.add_child(shelf)
	shelf.add_theme_constant_override("h_separation",5);shelf.add_theme_constant_override("v_separation",5)
	var stock:Dictionary=W.city_stock(city)
	for i in range(1,goods.item_count):
		var key:=str(goods.get_item_metadata(i));var seat:=Button.new();seat.name="Good_"+key
		# Square paintings become coins, whose own ring covers that of the seat.
		var picture:=Goods.texture(key);seat.icon=Art.coin(picture)
		Ui.seat(seat,46.,key==selected,.19 if seat.icon==picture else .02)
		seat.tooltip_text=tr("%s · in storage %.1f")%[caption(key),float(stock.get(key,0))];seat.accessibility_name=caption(key)
		if city.get("localQuotes",{}).has(key):
			seat.tooltip_text+="\n"+local_price_note(key)
		seat.pressed.connect(func():choose("" if key==selected else key))
		if float(stock.get(key,0))<.5 and key!=selected:seat.modulate=Color(.72,.76,.82)
		shelf.add_child(seat)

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
			if not Access.cargo_allowed(key,age):continue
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
		command("trade",tr("Diplomacy"),host.game_hud.dock_menu.open_menu.bind("diplomacy"))
	else:
		note(tr("Send a scout to discover a town. Friendly towns can then offer goods here."))
		command("walk",tr("Select a scout"),host.game_hud.dock_menu.open_menu.bind("armies"))

func single_quote(terms:Dictionary)->String:
	var quantity:=mini(single_limit,int(terms.quantity))
	return tr("Single delivery · %d units · about %.2f gold")%[quantity,quantity*terms.price]

func local_price_note(key:String)->String:
	var price:=Market.unit_price(city,key)
	var change:=float(city.get("localQuoteChange",{}).get(key,0.))
	var summary:=tr("Family market · %.2f gold each · change %+.2f")%[price,change]
	var trend:=W.Prices.trend(city,key)
	if trend>0.:summary+=" · "+tr("Persistent shortage")
	elif trend<0.:summary+=" · "+tr("Persistent surplus")
	if city.get("marketSpecialties",{}).has(key):summary+=" · "+tr("Local speciality")
	if city.get("marketInputs",{}).has(key):summary+=" · "+tr("Workshop demand")
	return summary

func risk_note(risk:float)->String:
	if risk>=.12:return tr("High risk · fighting or recent raids")
	if risk>0.:return tr("Caution · raiders or nearby conflict")
	return ""

func show_partners()->void:
	if int(city.team)!=0:return
	var stock:=float(W.city_stock(city).get(selected,0))
	var target_stock:=float(W.demand(host.game,city).get(selected,0))
	var arriving:=float(W.incoming_goods(host.game,city).get(selected,0))
	var difference:=stock+arriving-target_stock
	note(tr("%s · in storage %.1f")%[caption(selected),stock],true)
	if city.get("localQuotes",{}).has(selected):note(local_price_note(selected))
	if difference<0.:
		note(tr("Town stores need %.1f more after incoming deliveries.")%-difference)
		if W.Prices.premium(city,selected)>0.:note(tr("Conflict is raising the price of scarce supplies."))
	elif difference>0.:note(tr("Surplus above the town reserve · %.1f")%difference)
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
		# Every supplier is a card: whose town, what it asks, how long it takes and the two orders.
		var card:=PanelContainer.new();card.add_theme_stylebox_override("panel",Ui.card("normal",14,10));body.add_child(card)
		var row:=HBoxContainer.new();row.add_theme_constant_override("separation",14);card.add_child(row)
		var shield:=Shield.of(int(other.team));shield.size_flags_vertical=Control.SIZE_SHRINK_CENTER;row.add_child(shield)
		var words:=VBoxContainer.new();words.size_flags_horizontal=Control.SIZE_EXPAND_FILL;words.alignment=BoxContainer.ALIGNMENT_CENTER;words.add_theme_constant_override("separation",0);row.add_child(words)
		var name_:=line(words,tr("%s · %d available · %.2f gold each")%[other.name,terms.available,terms.price],16);name_.add_theme_font_override("font",Ui.bold())
		var travel:=W.Exchange.trip_cost(W,host.game,city,legs)
		if travel.risk>0.:line(words,risk_note(travel.risk))
		var per_unit:=0.
		for leg:Dictionary in legs:per_unit+=float(leg.get("secondsPerUnit",0.))
		if per_unit>0.:
			var eta:=line(words,tr("About %d min including the berth queue and unloading.")%ceili(travel.time/60.))
			units.value_changed.connect(func(value):
				var seconds:float=travel.time+per_unit*(mini(int(value),int(terms.quantity))-load_units)
				eta.text=tr("About %d min including the berth queue and unloading.")%ceili(seconds/60.))
		else:line(words,tr("Travel estimate · %d min before unloading.")%ceili(travel.time/60.))
		if terms.quantity>0:
			var quote:=line(words,single_quote(terms))
			units.value_changed.connect(func(_value):quote.text=single_quote(terms))
			var rate:=Policy.rate(other,"visitor")
			if rate>0.:line(words,tr("Entry duty at origin · %.1f%% of cargo. Further stops may charge duties.")%(100.*rate))
		else:
			line(words,tr("No room after incoming deliveries.") if terms.room<1 else tr("Insufficient gold above the reserve."))
		var orders:=VBoxContainer.new();orders.alignment=BoxContainer.ALIGNMENT_CENTER;orders.add_theme_constant_override("separation",6);orders.custom_minimum_size.x=190.;row.add_child(orders)
		var once:=action(orders,"parcel",tr("Order once"),order.bind(other,false));once.disabled=terms.quantity<=0;once.size_flags_vertical=Control.SIZE_FILL
		action(orders,"deed",tr("Maintain"),order.bind(other,true)).size_flags_vertical=Control.SIZE_FILL
		count+=1
	if not blocked.is_empty():
		note(tr("No open route · %s")%", ".join(blocked),true)
		note(tr("Check road access or link the towns with docks. A road leg can span up to %d tiles between stops.")%W.ROAD_RANGE)
		command("walk",tr("Select a scout"),host.game_hud.dock_menu.open_menu.bind("armies"))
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
	var narrow:=size.x<820.
	for category:String in TAX_LABELS:
		var row:=HBoxContainer.new();row.add_theme_constant_override("separation",12);body.add_child(row)
		row.add_child(Ui.portrait(Art.texture({"visitor":"tech/trade_roads","resident":"tech/city_trade","independent":"tech/commerce","household":"tech/settlement"}[category]),50))
		var words:=VBoxContainer.new();words.custom_minimum_size.x=150. if narrow else 250.;words.alignment=BoxContainer.ALIGNMENT_CENTER;words.add_theme_constant_override("separation",0);row.add_child(words)
		var label:=Label.new();label.text=tr(TAX_LABELS[category]);label.add_theme_font_override("font",Ui.bold());label.add_theme_font_size_override("font_size",16)
		label.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART;words.add_child(label)
		var rate:=OptionButton.new()
		var rates:=Policy.RATES.duplicate()
		var current:=Policy.rate(city,category)
		if not rates.any(func(v):return is_equal_approx(v,current)):
			rates.append(current)
			rates.sort()
		for value:float in rates:
			rate.add_item("%s%%"%str(snappedf(value*100.,.1)).trim_suffix(".0"))
			if is_equal_approx(value,Policy.rate(city,category)):rate.select(rate.item_count-1)
		rate.disabled=int(city.team)!=0
		rate.item_selected.connect(func(i):Policy.set_rate(city,category,rates[i]))
		var plates:=ChoiceRow.of(rate,38.,13 if narrow else 15);plates.size_flags_vertical=Control.SIZE_SHRINK_CENTER;row.add_child(plates)
		var received:=float(city.get("tradeIncome",{}).get(category,0))
		if category=="visitor":received+=float(city.get("exchangeDuties",0.))
		var goods:Dictionary=city.get("tradeIncomeGoods",{}).get(category,{})
		if received>0. or not goods.is_empty():
			var paid:PackedStringArray=[]
			if received>0.:paid.append(tr("%.2f gold")%received)
			for key:String in goods:paid.append("%s ×%.2f"%[caption(key),goods[key]])
			var sum:=Label.new();sum.text=tr("Collected · %s")%", ".join(paid);sum.add_theme_color_override("font_color",Color("ffdc86"));sum.add_theme_font_size_override("font_size",14)
			sum.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART;words.add_child(sum)

func shows_shipment(cargo:Dictionary)->bool:
	if not cargo.has("goods") or not cargo.has("to") or not cargo.has("from"):return false
	if cargo.to==city.id or cargo.from==city.id or cargo.get("lastDutyCity",-1)==city.id:return true
	if int(city.id) in RouteCard.interchanges(cargo):return true
	var leg:=int(cargo.get("leg",-1))
	return cargo.has("portStage") and leg>=0 and leg<cargo.get("legs",[]).size() and cargo.legs[leg].stop.cityId==city.id

func can_follow(cargo:Dictionary)->bool:
	return host.has_method("follow_merchant") and host.merchant_visible(cargo)

func show_routes()->void:
	note(tr("Redistribution hub") if Policy.hub(host.game,city) else tr("Regular imports and onward deliveries develop a trade hub."),true)
	if W.lodging(city):note(tr("Inn · %d min rest, saving %d min per stop.")%[W.INN_REST/60.,(W.CAMP_TIME-W.INN_REST)/60.])
	else:note(tr("Camp · %d min rest. Staff an inn to shorten the stop.")%[W.CAMP_TIME/60.])
	note(tr("Entry duty · independent %.1f%% · visiting %.1f%%")%[100.*Policy.rate(city,"independent"),100.*Policy.rate(city,"visitor")])
	if age>=3:
		var depots:=[tr("Village cart"),tr("Carters' inn"),tr("Trade yard"),tr("Station depot"),tr("Freight depot")]
		for key:String in city.get("districts",{}):
			var ctx:Dictionary=city.districts[key]
			if not ctx.has("village"):continue
			var village:Dictionary=ctx.village
			var stage:=clampi(int(village.get("stage",0)),0,depots.size()-1)
			var waiting:=0.
			for quantity in ctx.get("villageStore",{}).values():waiting+=float(quantity)
			note(tr("%s · %s · %.1f in store · %.0f per cart · %d deliveries")%[key,depots[stage],waiting,village.get("payload",8.),ctx.get("completedCollections",0)])
	if city.has("exchange"):
		var ledger:Dictionary=city.exchange.get("ledger",{})
		var capital:=Market.investment_funds(city)
		if capital>0. or ledger.has("businesses"):
			note(tr("Merchant family · %.2f gold available for investment")%capital,true)
			if ledger.has("businesses"):
				note(tr("Funded %d businesses for %.2f gold")%[ledger.businesses,ledger.invested])
			if capital>0.:note(tr("Offer a business plot to attract investment in a shop or workshop."))
	for cargo:Dictionary in host.game.get("shipments",[]):
		if not shows_shipment(cargo):continue
		var transit:bool=cargo.to!=city.id and cargo.from!=city.id
		var route:=PackedStringArray([partner_name(cargo.from)])
		var previous:=int(cargo.from)
		if cargo.get("mode")=="rail":
			for stop:int in RouteCard.interchanges(cargo):route.append(partner_name(stop))
		elif transit:route.append(str(city.name))
		else:
			for leg:Dictionary in cargo.get("legs",[]):
				var stop:=int(leg.stop.cityId)
				if stop!=previous and stop!=int(cargo.to):route.append(partner_name(stop))
				previous=stop
		route.append(partner_name(cargo.to))
		var direction:=tr("Transit") if transit else tr("Import") if cargo.to==city.id else tr("Export")
		var exposure:=0.
		for leg:Dictionary in cargo.get("legs",[]).slice(int(cargo.get("leg",0))):exposure+=float(leg.get("risk",0.))
		if exposure>0.:direction+=" · "+risk_note(exposure)
		var card:=RouteCard.new()
		body.add_child(card)
		card.build(host.game,cargo," → ".join(route),direction,caption)
		if can_follow(cargo):card.add_follow(host.follow_merchant.bind(cargo))
		route_cards.append(card)
	if route_cards.is_empty():note(tr("No active shipments. Open Supplies to place an order."))
	var labels:={"public":tr("Treasury"),"family":tr("Families"),"merchant":tr("Merchant house"),"independent":tr("Independent merchant")}
	for trader:Dictionary in host.game.get("freeTraders",[]):
		if trader.get("at")==city.id and trader.has("netCash") and not host.game.get("shipments",[]).any(func(s):return s.get("traderId",-1)==trader.id):
			note(tr("Visiting merchant %d · profit %.2f gold · net cash flow %.2f")%[int(trader.id)+1,trader.get("profit",trader.netCash),trader.netCash],true)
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

## A recipe as a card: what goes in, what comes out, where it is made and the switch of the line.
func recipe_card(rack:Container,inputs:Array,product:String,places:String,stock:String,active:bool)->void:
	var card:=PanelContainer.new();card.name="Recipe_"+product;card.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	card.add_theme_stylebox_override("panel",Ui.card("normal",14,8));rack.add_child(card)
	var parts:PackedStringArray=[]
	for entry:Array in inputs:parts.append("%d %s"%[entry[1],caption(entry[0])])
	card.tooltip_text="%s → %s · %s · %s"%[" + ".join(parts),caption(product),places,stock]
	var row:=HBoxContainer.new();row.add_theme_constant_override("separation",7);card.add_child(row)
	for entry:Array in inputs:row.add_child(token(entry[0],42.,int(entry[1]),active))
	var arrow:=Label.new();arrow.text="→";arrow.add_theme_font_size_override("font_size",20);arrow.add_theme_color_override("font_color",Color("d9a95c"));arrow.mouse_filter=Control.MOUSE_FILTER_IGNORE;row.add_child(arrow)
	row.add_child(token(product,52.,0,active))
	var words:=VBoxContainer.new();words.size_flags_horizontal=Control.SIZE_EXPAND_FILL;words.alignment=BoxContainer.ALIGNMENT_CENTER;words.mouse_filter=Control.MOUSE_FILTER_IGNORE
	words.add_theme_constant_override("separation",-1);row.add_child(words)
	for line:Array in [[caption(product),16,Color.WHITE],[places,13,Ui.TEXT_DIM],[stock,13,Ui.TEXT_DIM]]:
		var label:=Label.new();label.text=line[0];label.mouse_filter=Control.MOUSE_FILTER_IGNORE;label.clip_text=true;label.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
		label.add_theme_font_size_override("font_size",line[1])
		if line[1]==16:label.add_theme_font_override("font",Ui.bold())
		else:label.add_theme_color_override("font_color",line[2])
		if not active:label.modulate=Color(.74,.76,.78)
		words.add_child(label)
	var toggle:=CheckButton.new();toggle.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	toggle.accessibility_name=caption(product);toggle.tooltip_text=caption(product)
	toggle.button_pressed=not city.get("pausedLines",{}).get(product,false)
	toggle.disabled=int(city.team)!=0
	toggle.toggled.connect(func(on):
		if not city.has("pausedLines"):city.pausedLines={}
		city.pausedLines[product]=not on)
	row.add_child(toggle)

## The picture of a good with the number that a batch takes.
func token(key:String,side:float,count:int,lit:bool)->Control:
	var face:=TextureRect.new();face.texture=Art.coin(Goods.texture(key));face.custom_minimum_size=Vector2(side,side)
	face.expand_mode=TextureRect.EXPAND_IGNORE_SIZE;face.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED;face.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	face.mouse_filter=Control.MOUSE_FILTER_IGNORE;face.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	if not lit:face.modulate=Color(.66,.69,.74)
	if count>0:
		var number:=Label.new();number.text="×%d"%count;number.mouse_filter=Control.MOUSE_FILTER_IGNORE;number.add_theme_font_override("font",Ui.bold());number.add_theme_font_size_override("font_size",15)
		number.add_theme_color_override("font_color",Color("ffe9b8"));number.add_theme_color_override("font_outline_color",Color("0b1420"));number.add_theme_constant_override("outline_size",6)
		face.add_child(number);number.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT,Control.PRESET_MODE_MINSIZE);number.offset_left+=5;number.offset_right+=5;number.offset_top+=5;number.offset_bottom+=5
	return face

func recipe_rack()->GridContainer:
	var rack:=GridContainer.new();rack.columns=2 if size.x>=760. else 1
	rack.add_theme_constant_override("h_separation",10);rack.add_theme_constant_override("v_separation",8);body.add_child(rack)
	return rack

func show_fine_lines()->void:
	var Fine:=Access.Fine
	var products:Array=Fine.RECIPES.keys()
	products.sort()
	var rack:GridContainer
	for product:String in products:
		var recipe:Dictionary=Fine.recipe(product,age)
		if recipe.is_empty():continue
		if rack==null:
			note(tr("Master work: skilled workshops turn spare stock into fine goods. Heroes buy the gear; families buy the rest."))
			rack=recipe_rack()
		var labels:PackedStringArray=[]
		for building:String in recipe.works:
			if W.Economy.DATA.data.buildings.has(building):labels.append(tr(str(W.Economy.DATA.data.buildings[building].name)))
		var stock:=tr("%.1f in store")%float(W.city_stock(city).get(product,0))
		if Fine.HERO_PRICE.has(product):stock+=" · "+tr("heroes pay %d gold")%int(Fine.HERO_PRICE[product])
		elif product in Fine.HERO_GEAR:stock+=" · "+tr("heroes trade up a tier with it")
		recipe_card(rack,recipe.inputs.keys().map(func(good):return [good,int(recipe.inputs[good])]),product," / ".join(labels),stock,
			W.buildings(city).any(func(b):return b.type in recipe.works and Access.open(b)))

func show_lines()->void:
	note(tr("Processing spends raw stock. Leave a line off to keep its ingredients for families or trade."))
	var rack:=recipe_rack();var held:=W.city_stock(city)
	for product:String in Access.LINES:
		if not Access.eligible(product,age):continue
		var line:Array=Access.LINES[product];var workshops:=Access.works(product)
		var labels:PackedStringArray=[]
		for building:String in workshops:labels.append(tr(str(W.Economy.DATA.data.buildings[building].name)))
		recipe_card(rack,[[line[0],int(line[2])]],product," / ".join(labels),tr("%.1f in, %.1f out")%[held.get(line[0],0),held.get(product,0)],
			W.buildings(city).any(func(b):return b.type in workshops and Access.open(b)))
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
	var network:=order_switch("DomesticOrders","grain_storage",tr("Request priority supplies from our other towns"),W.domestic_orders(city))
	network.toggled.connect(func(on):
		city.domesticOrders=on
		draw_page.call_deferred())
	if network.button_pressed:
		note(tr("Request food, water, building materials and garrison provisions from surplus stores. Existing orders and reserves take priority."))
		var pending:=0
		for cargo in host.game.get("shipments",[]):
			if cargo.to==city.id and cargo.has("domesticSupply"):pending+=1
		note(tr("Priority shipments · %d on the way · %d received")%[pending,city.get("domesticArrivals",0)])
	var emergency:=order_switch("","fire_use",tr("Buy spare food from local families"),city.get("localFoodOrders",false))
	emergency.toggled.connect(func(on):
		city.localFoodOrders=on
		draw_page.call_deferred())
	var rations:=order_switch("LocalArmyProvisions","military_supply",tr("Buy local food for troops and supply wagons"),city.get("armyFoodOrders",false))
	rations.toggled.connect(func(on):
		city.armyFoodOrders=on
		draw_page.call_deferred())
	if rations.button_pressed:
		note(tr("Keep wages and family food reserves. Last minute · %.1f meals for %.1f gold")%[city.get("armyMealsBought",0),city.get("armyFoodSpent",0)])
	if emergency.button_pressed:
		note(tr("A staffed market buys up to the reserve, at least two minutes of meals. Last minute · %.1f meals")%city.get("localFoodBought",0))
	var quick:=flow()
	if needs.food_minutes<3.:
		action(quick,"grain",tr("Find food"),find_food).size_flags_horizontal=Control.SIZE_SHRINK_BEGIN
	if needs.water_minutes<2. and not needs.waterFetch:
		action(quick,"hammer",tr("Build a well"),host.game_hud.dock_menu.choose_building_type.bind("well")).size_flags_horizontal=Control.SIZE_SHRINK_BEGIN
	if beds<=realm.pop:
		action(quick,"castle",tr("Add housing"),host.game_hud.dock_menu.choose_building_type.bind("house")).size_flags_horizontal=Control.SIZE_SHRINK_BEGIN
	action(quick,"tools",tr("Assign workers"),host.game_hud.dock_menu.open_menu.bind("labor")).size_flags_horizontal=Control.SIZE_SHRINK_BEGIN
	note(tr("Keep food for meals and gold for construction. Limits apply to automatic trade and raw food processing."))
	for key:String in ["pantryReserve","treasuryReserve"]:
		var food:=key=="pantryReserve"
		var row:=HBoxContainer.new();row.add_theme_constant_override("separation",12)
		body.add_child(row)
		row.add_child(Ui.portrait(Art.texture("tech/grain_storage" if food else "tech/merchant_banking"),50))
		var label:=Label.new()
		label.custom_minimum_size.x=150. if size.x<820. else 250.
		label.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART;label.size_flags_vertical=Control.SIZE_SHRINK_CENTER
		label.add_theme_font_override("font",Ui.bold());label.add_theme_font_size_override("font_size",16)
		label.text=tr("Food reserve in minutes") if food else tr("Gold reserve")
		row.add_child(label)
		var picker:=OptionButton.new()
		var values:=[0,2,3,4,6,10,15] if food else [0,10,25,50,100,200]
		var current:=int(city.get(key,0))
		if not values.has(current):
			values.append(current)
			values.sort()
		for value:int in values:
			picker.add_item(str(value))
			if int(city.get(key,0))==value:picker.select(picker.item_count-1)
		picker.item_selected.connect(func(i):city[key]=values[i])
		var plates:=ChoiceRow.of(picker,38.,15);plates.size_flags_vertical=Control.SIZE_SHRINK_CENTER;row.add_child(plates)

## A standing order that is either on or off: its picture, the words and the switch beside them.
func order_switch(name_:String,picture:String,words:String,on:bool)->CheckButton:
	var row:=HBoxContainer.new();row.add_theme_constant_override("separation",12);body.add_child(row)
	row.add_child(Ui.portrait(Art.texture("tech/"+picture),50))
	var toggle:=CheckButton.new()
	if not name_.is_empty():toggle.name=name_
	toggle.text=words;toggle.button_pressed=on;toggle.size_flags_horizontal=Control.SIZE_SHRINK_BEGIN
	toggle.add_theme_font_override("font",Ui.bold());toggle.add_theme_font_size_override("font_size",16);toggle.add_theme_constant_override("h_separation",16)
	row.add_child(toggle)
	return toggle

func find_food()->void:
	var best:=""
	var meals:=0.
	for other:Dictionary in host.game.cities:
		if not Policy.connected(host.game,city,other):continue
		var stock:=W.city_stock(other)
		var need:=W.demand(host.game,other)
		for key:String in W.Economy.DATA.data.food_keys:
			if not Access.cargo_allowed(key,age):continue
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
