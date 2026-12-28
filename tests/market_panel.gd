extends SceneTree

const Market=preload("res://scripts/trade_panel.gd")
const W=preload("res://scripts/world_merchants.gd")
const Art=preload("res://scripts/market_art.gd")

class Harness extends Node:
	var game:Dictionary
	var grid:=[]
	var game_hud:Dictionary
	func merchant_land_path(_a,b,_team):return [{"c":b.c,"r":b.r}]
	func choose_building_type(_kind):pass
	func open_menu(_kind):pass
	func ensure_sea_distances():return PackedInt32Array()

var failures:=0
var checks:=0

func check(ok:bool,message:String)->void:
	checks+=1
	if not ok:
		failures+=1
		push_error(message)

func _initialize()->void:
	run.call_deferred()

func run()->void:
	var host:=Harness.new()
	root.add_child(host)
	host.game_hud={"dock_menu":host}
	var state:={"cities":[],"time":15.,"ages":[2],"research":[{"known":[]}],"shipments":[]}
	host.game=state
	for i in 2:
		var economy:=W.Economy.initial_state(i+1,"inland",1)
		economy.buildings=[{"type":"market","hp":100.,"ready":true,"assigned":1.}]
		economy.realms[0].resources={"wood":160. if i else 0.,"grapes":40. if i else 0.,"gold":80.}
		state.cities.append({"id":i+1,"team":0,"name":"Town %d"%i,"c":1+i,"r":1,"economy":economy})
	var city:Dictionary=state.cities[0]
	var panel:=Market.new()
	root.add_child(panel)
	panel.size.x=420
	panel.refresh(host,city)
	panel.expand("food")
	panel.choose("grapes")
	var amount:SpinBox=panel.find_child("SingleLimit",true,false)
	amount.value=3
	var text:=panel.single_quote({"quantity":8,"price":0.})
	check(panel.find_children("*","Label",true,false).any(func(row):return row.text==text),"Quote updates immediately when the order is reduced")
	var buttons:=panel.find_children("*","Button",true,false)
	var ordered:=false
	for b:Button in buttons:
		if b.text==panel.tr("Order once"):
			b.pressed.emit()
			ordered=true
			break
	check(ordered and city.has("preferredImport") and city.preferredImport.key=="grapes","Order directly from a needs row")
	check(city.get("preferredImport",{}).get("quantity",0)==3 and panel.target==12,"Single-order quantity and standing stock are independent")
	panel.switch("orders")
	var quick:=false
	for b:Button in panel.find_children("*","Button",true,false):
		if b.text.begins_with(panel.caption("wood")+" ×"):
			b.pressed.emit()
			quick=true
			break
	check(quick and panel.selected=="wood","Surplus stock opens an order quote")
	panel.order(state.cities[1],true)
	check(city.supplyAgreements.wood.target==12,"Standing agreement follows the target picker")
	check(panel.feedback.contains(panel.tr("Travel estimate · %d min before unloading.")%2),"Order confirmation includes world travel time")
	W.Taxes.sale(state,5,state.cities[1],city,"wood",4.,1.5)
	panel.switch("routes")
	var entries:=panel.find_children("*","Label",true,false)
	check(entries.any(func(l):return l.text.contains("Town 1 → Town 0") and l.text.contains("6.00")),"Routes show priced sales before unloading")
	city.tradeIncome={"independent":4.}
	city.tradeIncomeGoods={"visitor":{"wood":1.5}}
	city.exchangeDuties=3.
	panel.switch("tax")
	var notes:=panel.find_children("*","Label",true,false)
	check(notes.any(func(l):return l.text.contains("4.00")) and notes.any(func(l):return l.text.contains("3.00") and l.text.contains("1.50")),"Receipts include gold and real goods")
	var selectors:=panel.find_children("*","OptionButton",true,false)
	for i in selectors.size():selectors[i].item_selected.emit(i)
	check(selectors.size()==4 and city.tradeTaxes.size()==4,"Four independent tax controls")
	check(city.tradeTaxes.independent==0. and city.tradeTaxes.household==.05,"Callbacks bind the displayed category")
	panel.switch("lines")
	var toggle:CheckButton=panel.find_children("*","CheckButton",true,false)[0]
	toggle.button_pressed=false
	check(city.pausedLines.wine,"Winemaking can be turned off")
	city.pantryReserve=3
	var craft:CheckButton=panel.find_child("HomeCraftOrders",true,false)
	check(craft!=null and not craft.button_pressed,"New player craft orders start off")
	craft.button_pressed=true
	check(city.homeCraftOrders,"Home craft order control is bound to the selected city")
	await process_frame
	panel.switch("safety")
	var network:CheckButton=panel.find_child("DomesticOrders",true,false)
	check(network!=null and not network.button_pressed,"New priority transfers need the player's order")
	if network!=null:
		network.button_pressed=true
		await process_frame
		check(city.domesticOrders and not state.cities[1].get("domesticOrders",false),"Only request supplies for the selected town")
		check(panel.find_child("DomesticOrders",true,false).button_pressed,"Refresh restores supply orders")
	var provisions:CheckButton=panel.find_child("LocalArmyProvisions",true,false)
	check(provisions!=null and not provisions.button_pressed,"The player opts in to local army purchases")
	if provisions!=null:
		provisions.button_pressed=true
		check(city.get("armyFoodOrders",false) and not city.get("localFoodOrders",false),"Military contracts are independent of civilian food orders")
		await process_frame
		provisions=panel.find_child("LocalArmyProvisions",true,false)
		check(provisions.button_pressed,"Refresh restores the order for the selected city")
	selectors=panel.find_children("*","OptionButton",true,false)
	check(selectors[0].get_item_text(selectors[0].selected)=="3","Restored reserve shown in the menu")
	selectors[0].item_selected.emit(3)
	selectors[1].item_selected.emit(3)
	check(city.pantryReserve==4 and city.treasuryReserve==50,"Reserve controls bind separate floors")
	panel.find_food()
	check(panel.page=="orders" and panel.selected=="grapes","Find food takes a shortage to an actual offer")
	panel.cancel("")
	panel.cancel("wood")
	check(city.supplyAgreements.is_empty() and not city.has("preferredImport"),"Cancel each order independently")
	state.cities[1].c=W.ROAD_RANGE+10
	panel.choose("grapes")
	check(not panel.body.find_children("*","Button",true,false).any(func(b):return b.text==panel.tr("Order once")),"A reported surplus without an open route is not offered for sale")
	check(panel.body.find_children("*","Label",true,false).any(func(l):return l.text.contains("Town 1") or l.text.contains("Town 2")),"The inaccessible supplier is identified")
	panel.order(state.cities[1],false)
	check(not city.has("preferredImport") and panel.feedback==panel.tr("No open route to this supplier."),"A closed route cannot be ordered from stale controls")
	panel.refresh(host,state.cities[1])
	check(panel.page=="needs" and panel.selected.is_empty(),"No stale order when changing towns")
	for key:String in W.Needs.DATA.data.goods:
		var token:=Art.texture(key)
		check(token!=null and token.get_width()>0,"Missing token for "+key)
	await process_frame
	panel.free()
	host.free()
	print("MARKET_PANEL checks=%d failures=%d"%[checks,failures])
	quit(1 if failures else 0)
