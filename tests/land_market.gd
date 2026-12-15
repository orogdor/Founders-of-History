extends SceneTree
const Market=preload("res://scripts/land_market.gd")
var failures:=0
func check(ok:bool,message:String)->void:
	if not ok:
		failures+=1
		push_error(message)
var sliced:bool="sliced" in OS.get_cmdline_user_args()
var slices_observed:=0
func run_review(scene:Node,city:Dictionary)->void:
	if not sliced:
		scene.review_land_offers(city)
		return
	var runtime:Dictionary=scene.ensure_city_runtime(city)
	var before:Array=city.economy.buildings.duplicate()
	scene.slice_live_planning=true
	scene.review_land_offers(city)
	if runtime.has("pendingLandReview"):
		slices_observed+=1
		check(city.economy.buildings==before,"Queuing a land review must not settle or charge it")
	for _step in 30:
		if not runtime.has("pendingLandReview"):break
		scene.review_land_offers(city)
	check(not runtime.has("pendingLandReview"),"Live land review should finish without resetting the normal timer")
	scene.slice_live_planning=false

func _initialize()->void:run.call_deferred()
func run()->void:
	# Godot headless defaults to a 64 by 64 window. Use a gameplay viewport for layout checks.
	root.size=Vector2i(1320,780)
	var scene=load("res://main.tscn").instantiate()
	root.add_child(scene)
	await process_frame
	var menu=scene.game_hud.game_menu
	menu.open_menu()
	menu.seed.text="4242"
	menu.start_new()
	while scene.generation_thread!=null or not scene.pending_load.is_empty():await process_frame
	menu.close_menu()
	scene.set_process(false)
	scene.paused=false
	for i in 1200:
		if scene.game.time>=121. and not scene.city_created:scene.found_suggested_migration_city()
		if scene.city_created and scene.game.cities[scene.active_city_index].has("residentLife"):break
		scene._process(.25)
		if i%40==0:await process_frame
	if not scene.city_created:
		push_error("No town founded")
		quit(1)
		return
	var city:Dictionary=scene.game.cities[scene.active_city_index]
	var stock:Dictionary=city.economy.realms[city.team].resources
	stock.wood=120.
	stock.stone=60.
	var family:=str(int(city.residentLife.people[0].get("familyId",city.residentLife.people[0].id)))
	city.familyAccounts={family:{"gold":80.}}
	# A prosperous player town used to create its own title on review.
	# An old unclaimed listing must never become a paid construction site.
	var legacy:={"type":"house","plannedByCity":true,"streetHome":true,"interest":2.,"x":20.,"z":20.,"angle":0.,"width":20.,"depth":20.}
	var existing:int=city.economy.buildings.size()
	city.residentialGrowth=true
	city.landOffers=[legacy]
	city.nextLandReview=0.
	var before_review:=stock.duplicate()
	run_review(scene,city)
	check(city.landOffers.is_empty() and city.economy.buildings.size()==existing and stock==before_review,"Ignore unclaimed municipal titles in old player saves")
	var count:int=city.economy.buildings.size()
	var initial:=stock.duplicate()
	var context:Dictionary={}
	for x in range(-48,49,12):
		for z in range(-48,49,12):
			scene.offer_draft={"type":"house","width":28.,"depth":24.,"clipped":true}
			scene.build_position=Vector2(x,z)
			scene.publish_offer(city)
			if not city.get("landOffers",[]).is_empty():
				context=city.landOffers[0]
				break
		if not context.is_empty():break
	check(not context.is_empty(),"An empty parcel can be listed")
	check(stock==initial and city.economy.buildings.size()==count,"Listing never pays for a building")
	if not context.is_empty():
		check(Market.intersects_offers(city,Market.polygon(context)),"Listing reserves its land")
		var info=scene.game_hud.city_overview
		info.open_screen()
		info.offers.select(0)
		info.withdraw.pressed.emit()
		info.hide()
		check(city.landOffers.is_empty(),"A player can withdraw an offered home site")
		check(not scene.settle_offer(city,city,context,family,{}).is_empty() and stock==initial,"A withdrawn lot cannot be settled by a stale request")
		if sliced:
			# A withdrawn offer might have been queued on the previous frame.
			# The held dictionary is not authorization after removal.
			var batch:Dictionary={"offers":[{"city":city,"lot":context}],"next":0}
			var stale_before:=stock.duplicate()
			check(scene.review_land_candidates(city,batch,true),"Stale deferred offer is discarded")
			check(city.landOffers.is_empty() and stock==stale_before and city.economy.buildings.size()==count,"Deferred review cannot buy a withdrawn title")
		# Retry other valid sites if the first legally designated lot has no street access.
		for x in range(-48,49,8):
			for z in range(-48,49,8):
				city.landOffers=[]
				scene.offer_draft={"type":"house","width":28.,"depth":24.,"clipped":true}
				scene.build_position=Vector2(x,z)
				scene.publish_offer(city)
				if city.landOffers.is_empty():continue
				context=city.landOffers[0]
				context.interest=1.
				city.nextLandReview=0.
				run_review(scene,city)
				if city.economy.buildings.size()>count:break
			if city.economy.buildings.size()>count:break
		check(city.economy.buildings.size()==count+1,"Family accepts a buildable parcel")
		if city.economy.buildings.size()>count:
			var b:Dictionary=city.economy.buildings.back()
			check(city.landOffers.is_empty() and not b.ready and b.tenure=="private" and b.retainedLot.size()==Market.polygon(context).size(),"Accepted lot enters the ordinary construction queue")
			var title:=Market.Sites.saved_parcel(b)
			check(absf(Market.Sites.FreeLot.area(title)-Market.Sites.FreeLot.area(Market.polygon(context)))<.01,"Construction retains the actual surveyed plot")
			var paid:=stock.duplicate()
			for review in 5:
				city.nextLandReview=0.
				run_review(scene,city)
			check(stock==paid and city.landOffers.is_empty() and city.economy.buildings.size()==count+1,"One grant allows one construction charge and no further homes")
			check(city.familyAccounts[family].gold<80. and stock.wood<initial.wood,"Family pays for real construction materials")
	var book:Dictionary={}
	var wallet:={"gold":5.}
	var treasury:={"gold":0.}
	var property=preload("res://scripts/city_properties.gd")
	property.collect_dues(book,{"tenure":"private"},wallet,treasury)
	check(book.propertyRent==0 and is_equal_approx(treasury.gold,.08),"Owner owes tax only")
	property.collect_dues(book,{"tenure":"rented"},wallet,treasury)
	check(is_equal_approx(book.propertyRent,.32) and is_equal_approx(book.propertyTax,.16) and is_equal_approx(treasury.gold+wallet.gold,5.),"Tenant pays rent and tax once")
	var home:Dictionary=city.economy.buildings.back().duplicate()
	home.ready=true
	var refit:=preload("res://scripts/building_refit.gd").quote(home,"warehouse",0,stock)
	check(refit.has("site") and refit.site.get("tenure","")=="private" and refit.site.get("ownerFamily","")==family,"A refit preserves title")
	var before:=float(stock.gold)
	var cash:=float(city.familyAccounts[family].gold)
	city.goodsTax={"wood":.2}
	check(is_equal_approx(Market.deliver(city,family,"wood",10.),2.),"Timber tax is paid in kind")
	check(Market.buy(city,"wood",5.)==5. and Market.available(city,"wood")==3.,"Purchase moves the exact quantity")
	check(is_equal_approx(stock.gold+city.familyAccounts[family].gold,before+cash),"Purchase conserves gold")
	var operator := {"tenure":"private","ownerFamily":family}
	var stock_before:=float(stock.wood)
	var savings_before:=float(city.familyAccounts[family].gold)
	check(Market.supply(city,operator,{"wood":4.},true),"A workshop can combine its timber with bought timber")
	check(Market.available(city,"wood")==0. and is_equal_approx(stock_before-stock.wood,1.) and is_equal_approx(savings_before-city.familyAccounts[family].gold,1.),"Only the missing unit is charged")
	var no_funds:=city.duplicate(true)
	no_funds.familyAccounts[family].gold=0.
	check(not Market.supply(no_funds,operator,{"wood":4},true) and no_funds.economy.realms[0].resources==stock,"A failed purchase leaves stock untouched")
	var dock=scene.game_hud.dock_menu
	var idx:=0
	while scene.build_select.get_item_metadata(idx)!="house":idx+=1
	var strip=scene.game_hud.construction
	var previous_requests: Dictionary=city.get("importRequests",{}).duplicate(true)
	var old_stock:=stock.duplicate()
	for key in stock:stock[key]=0.
	dock.open_menu("city")
	await process_frame
	await process_frame
	dock.open_menu("build")
	await process_frame
	await process_frame
	check(dock.scroller.size.y>100 and dock.scroller.get_rect().end.y<=dock.size.y+1,"Long town report does not push the building carousel outside its frame")
	root.size=Vector2i(412,820)
	await process_frame
	await process_frame
	check(dock.scroller.size.x>300 and dock.scroller.get_rect().end.y<=dock.size.y+1,"Catalogue fits a portrait phone")
	root.size=Vector2i(1320,780)
	await process_frame
	await process_frame
	dock.select_build_category("housing")
	var chosen:=false
	for entry in dock.build_card_entries:
		if entry.type=="house":
			entry.card.pressed.emit()
			chosen=true
			break
	check(chosen and scene.build_placement_mode and not dock.visible and scene.can_build_on_detail(),"A single house card press enters site placement")
	for child in scene.get_children():
		if child is ConfirmationDialog:check(not child.visible,"No funding modal over the map")
	scene.game_hud.opening_guide._process(.1)
	check(strip.visible and strip.order.visible and city.get("importRequests",{})==previous_requests,"Missing materials show an explicit order action without placing an order")
	strip.actions.get_node("parcel").pressed.emit()
	scene.game_hud.opening_guide._process(.1)
	check(scene.offer_draft.type=="house" and not strip.order.visible and strip.costs.get_child_count()==0,"Family construction does not display a ruler cost")
	strip.options.get_child(0).get_child(2).pressed.emit()
	strip.options.get_child(1).get_child(0).pressed.emit()
	strip.plot_shape(true,false)
	strip.actions.get_node("rotate").pressed.emit()
	check(is_equal_approx(scene.build_angle,deg_to_rad(30.0)),"Rotate a plot without a wheel")
	check(scene.offer_draft.clipped and scene.offer_draft.width==30 and scene.offer_draft.depth==26,"Plot shape keeps dimensions")
	strip.plot_shape(false,true)
	scene.add_custom_plot_corner(Vector2(0,0))
	check(scene.drawing_custom_plot() and scene.custom_plot_vertices.size()==1,"House outline stays editable")
	strip.plot_shape(false,true)
	check(scene.custom_plot_vertices.size()==1,"Re-selecting Draw keeps the draft intact")
	strip.undo_corner()
	check(scene.custom_plot_vertices.is_empty(),"Touch undo removes a corner")
	scene.add_custom_plot_corner(Vector2(1,1))
	strip.choose_mode(false)
	check(scene.offer_draft.is_empty() and scene.custom_plot_vertices.is_empty() and not is_instance_valid(scene.custom_plot_line),"Switching to self-build clears plot geometry")
	scene.game_hud.opening_guide._process(.1)
	strip.order.pressed.emit()
	check(city.get("importRequests",{})!=previous_requests,"Explicit order requests missing goods")
	city.importRequests=previous_requests
	stock.merge(old_stock,true)
	scene.game_hud.opening_guide._process(.1)
	check(not strip.order.visible,"Available materials hide the order action")
	strip.choose_plan(0)
	check(scene.house_mode==0 and scene.build_placement_mode,"Automatic plan is available without the editor")
	scene.preview_site_cache={"check":{"house":{"shape":0,"quote":{"cost":{"wood":37.}}}}}
	scene.game_hud.opening_guide._process(.1)
	check(strip.price_key[0]=={"wood":37.},"A quoted street-house price overrides the catalogue estimate")
	strip.choose_plan(2)
	check(scene.house_mode==2 and scene.build_placement_mode,"Choose a different plan in place")
	strip.actions.get_node("return").pressed.emit()
	check(dock.visible and dock.build_category=="housing" and not scene.build_placement_mode,"Return to the same catalogue")
	dock.choose_building(idx)
	scene.game_hud.opening_guide._process(.1)
	strip.actions.get_node("close").pressed.emit()
	scene.game_hud.opening_guide._process(.1)
	check(not scene.build_placement_mode and not strip.visible and scene.game_hud.elements.card_build.visible and stock==old_stock,"Cancel restores the HUD and leaves materials untouched")
	var overview=scene.game_hud.city_overview
	overview.open_screen()
	check(overview.land_note.text.contains("perede laos") and overview.rate_choice.item_count>1,"Town menu displays inventories and tax controls")
	overview.hide()
	scene.build_select.select(idx)
	scene.offer_draft={}
	scene.house_mode=1
	var before_public:=float(city.familyAccounts[family].gold)
	var materials_before:=float(stock.wood)+float(stock.stone)+float(stock.plank)+float(stock.clay)
	for x in range(-48,49,12):
		for z in range(-48,49,12):
			scene.build_position=Vector2(x,z)
			if not scene.building_site_check(city,"house",scene.build_position).has("error"):
				# The placement entry point needs an active detail view.
				if not scene.detail_mode:scene.toggle_detail()
				scene.place_city_building()
				break
		if city.economy.buildings.back().get("tenure","")=="rented":break
	check(city.economy.buildings.back().get("tenure","")=="rented" and is_equal_approx(city.familyAccounts[family].gold,before_public),"Self-built home belongs to the ruler and costs no family gold")
	check(materials_before>float(stock.wood)+float(stock.stone)+float(stock.plank)+float(stock.clay),"Self-build reserves public materials")
	scene.game.ages[city.team]=2
	scene.game.research[city.team].known.append_array(["agriculture","commerce"])
	for key in ["gold","wood","plank","clay","stone"]:stock[key]=250.
	city.familyAccounts[family].gold=500.
	for b:Dictionary in city.economy.buildings:b.ready=true
	var public_count:int=city.economy.buildings.size()
	var family_gold:float=city.familyAccounts[family].gold
	scene.house_mode=0
	for x in range(-60,61,12):
		for z in range(-48,49,12):
			scene.build_position=Vector2(x,z)
			var survey:Dictionary=scene.building_site_check(city,"house",scene.build_position)
			if survey.has("error") or not survey.house.has("quote"):continue
			scene.place_city_building()
			if city.economy.buildings.size()>public_count:break
		if city.economy.buildings.size()>public_count:break
	check(city.economy.buildings.size()>public_count,"The city can commission an automatically fitted Iron Age rental")
	if city.economy.buildings.size()>public_count:
		var commissioned:Dictionary=city.economy.buildings.back()
		check(commissioned.tenure=="rented" and not commissioned.has("unclaimedHousingCost") and not commissioned.has("housingPurchase") and is_equal_approx(city.familyAccounts[family].gold,family_gold),
			"A player-funded automatic home never bills a future tenant for construction")
		commissioned.ready=true
	for kind in ["trading_post","tannery","farm","field","market","taberna"]:
		var settled:=false
		var reason:=str(scene.city_build_error(city,kind))
		for x in range(-72,73,12):
			for z in range(-60,61,12):
				scene.build_position=Vector2(x,z)
				scene.offer_draft={"type":kind,"width":26.,"depth":24.,"clipped":true}
				scene.publish_offer(city)
				if city.get("landOffers",[]).is_empty():continue
				city.landOffers[0].interest=1.
				city.nextLandReview=0.
				run_review(scene,city)
				if city.landOffers.is_empty():
					var built:Dictionary=city.economy.buildings.back()
					settled=(built.type==kind and built.tenure=="private" and built.ownerFamily==family)
					var work_fixture:=str({"trading_post":"storagePithos","taberna":"romanTaberna","tannery":"tanningVat"}.get(kind,""))
					if not work_fixture.is_empty():
						var design:Dictionary=built.get("houseDesignV354",{})
						check(design.get("id","")==kind+"@2" and design.get("items",[]).any(func(item):return item.type==work_fixture),
							"Accepted "+kind+" gets its own fitted historical plan")
						check(not built.ready and built.get("materialsRemaining",0.)>0. and built.get("retainedLot",[]).size()==5,
							"Accepted "+kind+" reserves real materials on its irregular plot")
					built.ready=true
					break
				reason=str(city.landOffers[0].get("status","No applicant"))
				city.landOffers.clear()
			if settled:break
		check(settled,"Family finances and places "+kind+" ("+reason+")")
	var age_rules:Dictionary=preload("res://data/build_rules.json").data.age
	check(age_rules.trading_post==1 and age_rules.taberna==2 and age_rules.inn==3,"Exchange and hospitality sites unlock in period order")
	var Styles:=preload("res://scripts/house_period_styles.gd")
	var source:=Styles.get_plan(Styles.designer_id("saw",1))
	var pristine:=source.duplicate(true)
	var trade_parcel:={"x":12.,"z":20.,"width":22.,"depth":19.}
	var workshop_cost:={"wood":20.,"stone":12.}
	var rich_family:={"gold":150.}
	var quoted:=Market.historical_business(source,"saw",1,workshop_cost,{"wood":50.,"stone":50.},rich_family,trade_parcel)
	check(quoted.scale==[1.,1.,1.] and quoted.design.wallStyle=="aegeanStone" and quoted.design.items==source.items,
		"A funded family keeps the plan and chooses masonry")
	var shortage:=Market.historical_business(source,"saw",1,workshop_cost,{"wood":17.,"stone":11.},rich_family,trade_parcel)
	check(shortage.scale==[.85,.85,.85] and shortage.cost=={"wood":17,"stone":11} and shortage.design==source,
		"When stock runs short, the family can fund the smaller historical plan")
	check(source==pristine,"One household's choice never changes the town's stock plan")
	var old_look:={"wood":17.,"stone":11.}
	check(Market.historical_business(Styles.get_plan("saw"),"saw",0,workshop_cost,old_look,rich_family,trade_parcel)==
		Market.business_plan(workshop_cost,old_look,rich_family,trade_parcel),"Stone Age workshop quotes retain their previous rules")
	print("LAND_MARKET_FAILURES=",failures)
	if sliced:check(slices_observed>0,"Test must exercise the live staged review")
	quit(1 if failures else 0)
