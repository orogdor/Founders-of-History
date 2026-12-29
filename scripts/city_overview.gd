extends AcceptDialog

const Economy=preload("res://scripts/economy_rules.gd")
const Needs=preload("res://scripts/city_needs.gd")
const Territory=preload("res://scripts/city_territory.gd")
const Diplomacy=preload("res://scripts/diplomacy_rules.gd")
const District=preload("res://scripts/district_context.gd")
const Residents=preload("res://scripts/settlement_residents.gd")
const Policy=preload("res://scripts/city_policy.gd")
const Labor=preload("res://scripts/labor_allocation.gd")
const Mythic=preload("res://scripts/mythic_rules.gd")
const Raids=preload("res://scripts/world_raids.gd")
const Art=preload("res://scripts/ui_action_art.gd")
const UiTheme=preload("res://scripts/ui_theme.gd")
const Trends=preload("res://scripts/stock_trends.gd")
const Culture=preload("res://scripts/city_culture.gd")
const LandMarket=preload("res://scripts/land_market.gd")
const Health=preload("res://scripts/town_health.gd")
const Society=preload("res://scripts/town_society.gd")
const Chronicle=preload("res://scripts/campaign_supply.gd")
const PageTabs=preload("res://scripts/page_tabs.gd")
var pages:VBoxContainer
const Charter=preload("res://scripts/village_charter.gd")
var village_action:=Button.new()
var village_note:=Label.new()
var village_sites:=HBoxContainer.new()
var village_choices:Array=[]
var village_town:=-1
var village_result:=""
var health_note:=Label.new()
var clean_water:=Button.new()
var society_note:=Label.new()
var family_aid:=Button.new()
var good_choice:=OptionButton.new()
var rate_choice:=OptionButton.new()
var purchase:=Button.new()
var land_note:=Label.new()
var residential_button:=CheckBox.new()
var private_builds:=CheckBox.new()
var private_extensions:=CheckBox.new()
var offers:=OptionButton.new()
var withdraw:=Button.new()
var host: Node
var scroll: ScrollContainer
var grid: GridContainer
var cards: Dictionary={}
var town_goals:Button
var exchange_info:Label
var alerts: Label
var resident_row: HBoxContainer
var resident_selection: SpinBox
var details: RichTextLabel
var refresh_clock:=0.0
var trade_button: CheckButton
var merchant_buttons: Array[CheckButton]=[]
var merchant_section: Control
var priority_picker: OptionButton
var role_picker: OptionButton
var recruit_button:Button
var shelter_button: CheckButton
var watch_button:=Button.new()
var policy_note: Label

const CULTURE_STORIES={"founding":"Founding of the city","growth":"The first eight residents","bridge":"The river bridge","defence":"The defence of the city","first_fair":"The first market fair","first_order":"The first clothiers' order"}
const CULTURE_VENUES={"story_circle":"Story Circle","theater":"Theater","guildhall":"Guildhall","library":"Library"}
const Catalog=preload("res://scripts/research_catalog.gd")
const ORDER_REASONS={"local_first":"The tailor is clothing residents first.","market":"Waiting for market staff.","tailor":"Waiting for a tailor.","materials":"Waiting for materials.","work":"The tailor is working on the order.","route":"Waiting for the road to reopen.","buyer_gold":"Waiting for payment funds at the village."}
var culture_summary:=Label.new()
var culture_details:=Label.new()
var culture_order:=Label.new()
var culture_fair:=Button.new()
var culture_perform:=Button.new()
var culture_story:=OptionButton.new()
var culture_priority:=CheckButton.new()
var culture_tales:=Label.new()
var culture_story_stamp:=""
var culture_panel_city:=-1
var culture_result:=""

func _ready() -> void:
 title="Town overview";get_ok_button().text="Close"
 host.style_game_dialog(self)
 scroll=ScrollContainer.new();scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED;add_child(scroll)
 var body:=VBoxContainer.new();body.size_flags_horizontal=Control.SIZE_EXPAND_FILL;body.add_theme_constant_override("separation",10);scroll.add_child(body)
 grid=GridContainer.new();grid.columns=3;grid.add_theme_constant_override("h_separation",8);grid.add_theme_constant_override("v_separation",8);body.add_child(grid)
 for item in [["population","tech/village_council","Residents"],["food","buildings/farm","Food"],["water","buildings/well","Water"],["workers","tech/woodworking","Workers"],["productivity","tech/city_trade","Happiness"],["trade","tech/commerce","Trade"]]:make_card(item[0],item[1],item[2])
 pages=PageTabs.new(16);body.add_child(pages)
 body=pages.page("Town","tech/village_council")
 town_goals=Button.new()
 Art.decorate(town_goals,"medallions/map",40)
 town_goals.alignment=HORIZONTAL_ALIGNMENT_LEFT
 town_goals.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
 town_goals.pressed.connect(open_era_goal)
 body.add_child(town_goals)
 make_village_panel(body)
 alerts=Label.new();alerts.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART;alerts.add_theme_color_override("font_color",Color("f2ca8a"));body.add_child(alerts)
 var health:=HBoxContainer.new()
 health.add_theme_constant_override("separation",8)
 health_note.size_flags_horizontal=Control.SIZE_EXPAND_FILL
 health_note.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
 health.add_child(health_note)
 Art.decorate(clean_water,"buildings/well",32)
 clean_water.pressed.connect(func():
  var town:=culture_city()
  if not town.is_empty() and int(town.team)==0:Health.fund(town,host.game.time)
  refresh())
 health.add_child(clean_water)
 body.add_child(health)
 var households:=HBoxContainer.new()
 households.add_theme_constant_override("separation",8)
 society_note.size_flags_horizontal=Control.SIZE_EXPAND_FILL
 society_note.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
 households.add_child(society_note)
 Art.decorate(family_aid,"medallions/coins",32)
 family_aid.pressed.connect(grant_family_aid)
 households.add_child(family_aid)
 body.add_child(households)
 var policies:=HBoxContainer.new();policies.add_theme_constant_override("separation",10)
 body.add_child(policies)
 priority_picker=make_picker(policies,"Division of labour",Policy.PRIORITIES)
 role_picker=make_picker(policies,"Town focus",Policy.ROLES)
 priority_picker.item_selected.connect(set_policy.bind("laborPriority", priority_picker))
 role_picker.item_selected.connect(set_policy.bind("economicRole", role_picker))
 policy_note=Label.new()
 policy_note.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
 policy_note.add_theme_font_size_override("font_size",UiTheme.SMALL_FONT_SIZE);policy_note.add_theme_color_override("font_color",UiTheme.TEXT_DIM)
 body.add_child(policy_note)
 shelter_button=CheckButton.new()
 shelter_button.text="Keep the herd under cover"
 shelter_button.tooltip_text="Livestock stay under cover. Pasture output stops."
 shelter_button.toggled.connect(toggle_shelter)
 var watch_row:=HBoxContainer.new()
 body.add_child(watch_row)
 watch_row.add_child(shelter_button)
 Art.decorate(watch_button,"medallions/castle",32)
 watch_button.size_flags_horizontal=Control.SIZE_EXPAND_FILL
 watch_button.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
 watch_button.tooltip_text=tr("Protect town and village stores from goblins for 3 minutes. The watch needs 2 minutes to rest afterwards.")
 watch_button.pressed.connect(call_watch)
 watch_row.add_child(watch_button)
 var row:=HBoxContainer.new();row.add_theme_constant_override("separation",6);body.add_child(row)
 for item in [["Build","Open the build menu (B)",func():hide();host.game_hud.dock_menu.open_menu("build")],["Stocks","All town stocks and how they change",func():hide();host.show_resource_details()],["Workers","Labour allocation by building",func():hide();host.show_basic_labor()],["Recruitment","Soldier training",func():hide();host.show_training()],["Recruit a settler","Settler to found a new town",hire_settler]]:
  var button:=Button.new();button.text=tr({"Recruitment":"Train","Recruit a settler":"Settler"}.get(item[0],item[0]));button.tooltip_text=tr(item[1]);button.size_flags_horizontal=Control.SIZE_EXPAND_FILL;button.custom_minimum_size.y=UiTheme.TOUCH_MIN;button.clip_text=true;button.pressed.connect(item[2]);row.add_child(button)
  var graphic:String={"Build":"medallions/hammer","Stocks":"medallions/grain","Workers":"medallions/tools","Recruitment":"medallions/castle","Recruit a settler":"medallions/map"}[item[0]]
  Art.decorate(button,graphic,32)
  button.add_theme_font_size_override("font_size",13)
  if item[0]=="Recruit a settler":recruit_button=button
 body=pages.page("Property","tech/town_charters")
 var goods_row:=HFlowContainer.new()
 body.add_child(goods_row)
 for good:String in Economy.DATA.data.resource_names:
  if good in ["gold","power"]:continue
  Art.add_choice(good_choice,Art.texture(Art.good(good)),Catalog.good(good))
  good_choice.set_item_metadata(good_choice.item_count-1,good)
 goods_row.add_child(good_choice)
 for percent in [0,10,20,30,50]:rate_choice.add_item("Tax "+str(percent)+"%",percent)
 goods_row.add_child(rate_choice)
 Art.decorate(purchase,"medallions/coins",27)
 goods_row.add_child(purchase)
 good_choice.item_selected.connect(func(_i):refresh())
 rate_choice.item_selected.connect(func(i):
  var city:Dictionary=host.game.cities[host.active_city_index]
  if city.team!=0:return
  if not city.has("goodsTax"):city.goodsTax={}
  city.goodsTax[good_choice.get_selected_metadata()]=rate_choice.get_item_id(i)/100.
  refresh())
 purchase.pressed.connect(func():
  var city:Dictionary=host.game.cities[host.active_city_index]
  if city.team==0:LandMarket.buy(city,good_choice.get_selected_metadata(),5.)
  refresh())
 land_note.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
 body.add_child(land_note)
 residential_button.text=tr("Automatically offer home plots to families")
 residential_button.tooltip_text=tr("Let this town offer free land for families to build homes at their own expense.")
 residential_button.toggled.connect(func(enabled:bool):
  var city:Dictionary=host.game.cities[host.active_city_index]
  if int(city.team)!=0:return
  preload("res://scripts/housing_rules.gd").set_auto_plots_allowed(city,enabled)
  refresh())
 body.add_child(residential_button)
 for option in [[private_builds,"Allow families to build on offered home plots","privateHomeConstruction"],[private_extensions,"Allow private home extensions","privateHomeExtensions"]]:
  var checkbox:CheckBox=option[0]
  checkbox.text=tr(option[1]);body.add_child(checkbox)
  checkbox.toggled.connect(set_housing_permission.bind(option[2]))
 var land_row:=HBoxContainer.new()
 body.add_child(land_row)
 # A long plot description must not widen the whole dialog past the screen.
 offers.fit_to_longest_item=false
 offers.clip_text=true
 offers.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
 offers.size_flags_horizontal=Control.SIZE_EXPAND_FILL
 land_row.add_child(offers)
 withdraw.text="Withdraw the plot from offer"
 Art.decorate(withdraw,"medallions/return",25)
 land_row.add_child(withdraw)
 withdraw.pressed.connect(func():
  if offers.selected<0:return
  var selected_lot:Dictionary=offers.get_selected_metadata()
  var city:Dictionary=host.game.cities[host.active_city_index]
  if city.team==0:
   selected_lot.city.landOffers.erase(selected_lot.lot)
   selected_lot.city.landRevision=int(selected_lot.city.get("landRevision",0))+1
  refresh())
 body=pages.page("Culture","tech/philosophy")
 build_culture_panel(body)
 body=pages.page("Trade","tech/city_trade")
 trade_button=CheckButton.new();trade_button.text="Trade between towns";trade_button.tooltip_text="Carts and ships carry goods between your towns."
 trade_button.toggled.connect(func(_on):toggle_city_trade());body.add_child(trade_button)
 var trade_link:=preload("res://scripts/ui_action_art.gd").medal("coins",tr("Market, orders and taxes"),func():
  if visible:hide()
  host.game_hud.dock_menu.open_menu("market"),false,false)
 body.add_child(trade_link)
 exchange_info=Label.new();exchange_info.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART;body.add_child(exchange_info)
 var foreign_box:=VBoxContainer.new();foreign_box.add_theme_constant_override("separation",2);body.add_child(foreign_box);merchant_section=foreign_box
 var foreign_heading:=Label.new();foreign_heading.text="Foreign merchants may trade in the town:";foreign_heading.add_theme_font_size_override("font_size",UiTheme.SMALL_FONT_SIZE);foreign_heading.add_theme_color_override("font_color",UiTheme.TEXT_DIM);foreign_box.add_child(foreign_heading)
 var foreign:=HFlowContainer.new();foreign.add_theme_constant_override("h_separation",14);foreign_box.add_child(foreign)
 for team in range(1,6):
  var button:=CheckButton.new();button.toggled.connect(func(_on):toggle_foreign_merchant(team));foreign.add_child(button);merchant_buttons.append(button)
 body=pages.page("Details","tech/literacy")
 resident_row=HBoxContainer.new();resident_row.visible=false;resident_row.add_theme_constant_override("separation",10);body.add_child(resident_row)
 var resident_label:=Label.new();resident_label.text="View a resident";resident_row.add_child(resident_label)
 resident_selection=SpinBox.new();resident_selection.min_value=1;resident_selection.max_value=1;resident_selection.step=1;resident_row.add_child(resident_selection)
 resident_selection.value_changed.connect(func(_value):refresh())
 details=RichTextLabel.new();details.fit_content=true;details.scroll_active=false;details.add_theme_color_override("default_color",UiTheme.TEXT);details.add_theme_constant_override("line_separation",5);body.add_child(details)

func grant_family_aid()->void:
 var city:=culture_city()
 if city.is_empty() or int(city.team)!=0:return
 var helped:=Society.relieve(city,float(host.game.time))
 if helped>0:
  var message:=tr("The council paid relief to %d families.")%helped
  Chronicle.record(city,host.game.time,message)
  host.update_status(message)
 refresh()

func refresh_society(city:Dictionary,stock:Dictionary)->void:
 var counts:Dictionary=city.get("householdClasses",{})
 var era:=int(host.game.ages[city.team])
 var groups:=PackedStringArray()
 for rank:String in ["Poor","Modest","Prosperous","Landed elite"]:
  if int(counts.get(rank,0))>0:groups.append("%s %d"%[Society.label(rank,era),counts[rank]])
 var stage:=Society.stage(city)
 var message:=tr("Unrest %d / 100 · %s")%[roundi(float(city.get("unrest",0))),tr(Society.STAGES[stage])]
 if not groups.is_empty():message=tr("Families")+" · "+" · ".join(groups)+"\n"+message
 if city.has("occupation"):message+=" · "+tr("Local acceptance %d%%")%roundi(float(city.occupation.acceptance)*100.)
 if stage>=2:message+=" · "+tr("Household tax collected %d%%")%roundi(100.*Society.levy_share(city))
 if stage==3:message+=" · "+tr("Property taxes suspended")
 var grievances:=PackedStringArray()
 for cause:String in city.get("grievances",[]):grievances.append(tr(cause))
 if not grievances.is_empty():message+="\n"+", ".join(grievances)
 society_note.text=message
 society_note.tooltip_text=tr("Petitions begin at 30 unrest, tax strikes at 55 and revolt at 80. Resolve shortages, pay wages and lower high household taxes to restore calm.")
 var families:=Society.recipients(city).size()
 var bill:=Society.AID*families
 var remaining:=float(city.get("reliefUntil",0))-float(host.game.time)
 family_aid.visible=int(city.team)==0 and (families>0 or remaining>0.)
 family_aid.disabled=remaining>0. or families==0 or float(stock.get("gold",0))<bill
 family_aid.text=tr("Relief · %d min")%ceili(remaining/60.) if remaining>0. else tr("Help families · %d gold")%int(bill)
 family_aid.tooltip_text=tr("Transfer %d gold to each poor family. Relief eases unrest for five minutes.")%int(Society.AID)

func build_culture_panel(body:VBoxContainer)->void:
 for label:Label in [culture_summary,culture_details]:
  label.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART;body.add_child(label)
 var row:=HFlowContainer.new();body.add_child(row)
 Art.decorate(culture_fair,"buildings/market",32)
 Art.decorate(culture_perform,"medallions/book",32)
 culture_fair.text=tr("Host a fair · 2 bread");culture_fair.pressed.connect(host_culture_fair)
 culture_fair.custom_minimum_size.y=UiTheme.TOUCH_MIN;row.add_child(culture_fair)
 culture_story.custom_minimum_size.y=UiTheme.TOUCH_MIN;row.add_child(culture_story)
 culture_perform.text=tr("Stage story · 4 gold");culture_perform.pressed.connect(stage_culture_story)
 culture_perform.custom_minimum_size.y=UiTheme.TOUCH_MIN;row.add_child(culture_perform)
 culture_order.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART;body.add_child(culture_order)
 culture_priority.text=tr("Make the fair order before clothing residents")
 culture_priority.toggled.connect(func(enabled:bool):
  var city:=culture_city()
  if city.is_empty() or int(city.team)!=0:return
  var order:Dictionary=city.get("cultureV1",{}).get("order",{})
  if not order.is_empty():order.priority=enabled
  refresh())
 body.add_child(culture_priority)
 culture_tales.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART;body.add_child(culture_tales)

# One explicit approval covers only the named site. Surveying remains a
# read-only action; changing towns invalidates the displayed choices.
func make_village_panel(body:VBoxContainer)->void:
 var row:=HBoxContainer.new()
 village_note.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
 village_note.size_flags_horizontal=Control.SIZE_EXPAND_FILL
 row.add_child(village_note)
 Art.decorate(village_action,"tech/village_council",32)
 village_action.pressed.connect(survey_village)
 row.add_child(village_action)
 body.add_child(row)
 body.add_child(village_sites)
 for i in 2:
  var button:=Button.new()
  button.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
  button.alignment=HORIZONTAL_ALIGNMENT_LEFT
  button.pressed.connect(accept_village.bind(i))
  button.size_flags_horizontal=Control.SIZE_EXPAND_FILL
  village_sites.add_child(button)

func survey_village(allow_stop:=true)->void:
 var city:=culture_city()
 if city.is_empty() or int(city.team)!=0:return
 village_choices=[]
 if city.has("villageOrderV1"):
  if not allow_stop:return
  city.erase("villageOrderV1")
  village_result=tr("Plan stopped. Paid construction continues.")
 elif Charter.allowed(city):
  village_choices=Charter.proposals(host,city)
  village_result=tr("No suitable site found. Check county roads, deposits and research.") if village_choices.is_empty() else ""
  for i in village_choices.size():
   var site:Dictionary=village_choices[i]
   var button:Button=village_sites.get_child(i)
   Art.decorate(button,Art.workplace(site.type),36)
   var label:=tr("Existing %s")%Catalog.name_of(site.type) if site.existing else Catalog.name_of(site.type)
   button.text=tr("Approve · %s (%d, %d) · %d road steps\n%d new homes · Base cost %s")%[label,int(site.c)+1,int(site.r)+1,site.steps,2-int(site.homes),Charter.goods(Charter.base_cost(site))]
   if site.get("repair",false):button.text=tr("Reopen · %s (%d, %d)\nBase cost %s")%[label,int(site.c)+1,int(site.r)+1,Charter.goods(Charter.base_cost(site))]
   button.tooltip_text=tr("The town pays as each building is ordered. Actual costs depend on local materials and design. Builders check the route and place the buildings on this tile.")
 refresh()

func accept_village(i:int)->void:
 var city:=culture_city()
 if city.is_empty() or int(city.id)!=village_town or i>=village_choices.size():return
 village_result="" if Charter.approve(host,city,village_choices[i]) else tr("The site has changed. Survey again.")
 village_choices=[]
 refresh()

func refresh_village(city:Dictionary,realm:Dictionary)->void:
 if village_town!=int(city.id):
  village_choices=[]
  village_result=""
  village_town=int(city.id)
 var ours:=int(city.team)==0
 village_note.visible=ours
 village_action.visible=ours
 var order:Dictionary=city.get("villageOrderV1",{})
 village_sites.visible=ours and not village_choices.is_empty() and order.is_empty() and Charter.allowed(city)
 if not ours:return
 for i in 2:village_sites.get_child(i).visible=i<village_choices.size()
 village_action.text=tr("Village plans") if order.is_empty() else tr("Stop plan")
 village_action.disabled=order.is_empty() and not Charter.allowed(city)
 village_action.tooltip_text=tr("Survey sites for a workplace and two rental homes. Choose a site to approve construction.") if order.is_empty() else tr("Stop future orders. Already paid buildings and their deliveries stay in place.")
 var lines:=PackedStringArray()
 if float(realm.pop)+2.>=float(realm.get("housingCapacity",0)) and float(realm.pop)>=7.:
  var pending:bool=city.economy.buildings.any(func(b):return b.type=="house" and not b.get("ready",false) and b.get("hp",0)>0)
  lines.append(tr("Homes nearly full · A home is being built.") if pending else tr("Homes nearly full · Build a home or grant a residential plot."))
 for worker:Dictionary in city.get("builderAgents",[]):
  if float(worker.get("deliveryWait",0))>=12. and worker.get("status","") in ["Waiting for a way through","No road to the building site","No reachable store"]:
   lines.append(tr("Builder blocked at (%d, %d) · Check the road or crossing.")%[int(worker.c)+1,int(worker.r)+1])
   break
 var idle:=0
 for ctx:Dictionary in city.get("districts",{}).values():
  if ctx.get("village",{}).has("idleSince"):idle+=1
 if idle>0:lines.append(tr("Villages needing a working business · %d")%idle)
 if not order.is_empty():
  var status:=tr(str(order.get("status","Waiting for builders"))) if Charter.allowed(city) else tr("Plan paused · Requires 9 residents and no siege")
  var goods:=Charter.goods(order.get("missing",{}))
  if not goods.is_empty():status+=" · "+goods
  lines.append(tr("%s (%d, %d) · %s")%[Catalog.name_of(order.type),int(order.c)+1,int(order.r)+1,status])
 elif not village_result.is_empty():lines.append(village_result)
 elif village_sites.visible:
  var wood:=floori(float(realm.resources.get("wood",0)))
  var target:=Charter.wood_with_home(village_choices)
  if wood<target:lines.append(tr("Wood %d/%d · Estimated for the cheapest village plan plus one town house. You can pay in stages.")%[wood,target])
  else:lines.append(tr("Choose one rural site. The town pays for each building as work starts. Designs and costs may vary."))
 elif not Charter.allowed(city):lines.append(tr("Village plans need 9 residents and no siege."))
 else:lines.append(tr("A working rural business and two finished homes form a village."))
 village_note.text="\n".join(lines)

func culture_city()->Dictionary:
 if not host.city_created or host.active_city_index<0 or host.active_city_index>=host.game.cities.size():return {}
 return host.game.cities[host.active_city_index]

func host_culture_fair()->void:
 var city:=culture_city()
 if city.is_empty() or int(city.team)!=0:return
 var buildings:=District.all_buildings(city)
 var age:=int(host.game.ages[city.team])
 var buyer:Dictionary=host.culture_fair_buyer(city) if age>=1 and not Culture.tailor(buildings).is_empty() and not city.get("cultureV1",{}).has("order") else {}
 var result:=Culture.host_fair(city,buildings,age,float(host.game.time),buyer)
 if result.has("error"):culture_result=tr(result.error)
 elif result.get("order",false):culture_result=tr("A visiting merchant placed a wool-clothing order.")
 else:culture_result=tr("Fair opened. No new clothing order: check trade routes, village funds and tailor staff.")
 if not result.has("error"):host.update_status(culture_result)
 refresh()

func stage_culture_story()->void:
 var city:=culture_city()
 if city.is_empty() or int(city.team)!=0 or culture_story.selected<0:return
 var story:=str(culture_story.get_selected_metadata())
 var result:=Culture.perform(city,District.all_buildings(city),story)
 culture_result=tr(result) if not result.is_empty() else tr("Now playing: %s")%tr(CULTURE_STORIES.get(story,story))
 if result.is_empty():host.update_status(culture_result)
 refresh()

func refresh_culture(city:Dictionary,buildings:Array)->void:
 if int(city.id)!=culture_panel_city:
  culture_panel_city=int(city.id);culture_result=""
 var c:Dictionary=city.get("cultureV1",{})
 var realm:Dictionary=city.economy.realms[int(city.team)]
 var points:=Culture.score(city,buildings)
 var actual:=float(realm.get("cultureGrowthV1",0.))
 culture_summary.text=tr("Culture strength %d · Stories %d · Venues %d · Events %d")%[points.total,points.stories,points.venues,points.events]
 if float(points.growth)>0.:
  culture_summary.text+="\n"+tr("Growth from culture: +%d%% last cycle, up to +%d%% with food, water and homes.")%[roundi(actual*100.),roundi(float(points.growth)*100.)]
 var story_labels:=PackedStringArray()
 var keys:Array=c.get("stories",{}).keys()
 var stamp:="%s:%s"%[city.id,str(keys)]
 if stamp!=culture_story_stamp:
  culture_story_stamp=stamp;culture_story.clear()
  for key:String in keys:
   culture_story.add_item(tr(CULTURE_STORIES.get(key,key)))
   culture_story.set_item_metadata(culture_story.item_count-1,key)
 if culture_story.item_count>0 and culture_story.selected<0:culture_story.select(0)
 for key:String in keys:story_labels.append(tr(CULTURE_STORIES.get(key,key))+" +"+str(Culture.STORIES.get(key,0)))
 var venues:=PackedStringArray()
 for key:String in CULTURE_VENUES:
  if Culture.open_venue(buildings,key):venues.append(tr(CULTURE_VENUES[key])+" +"+str(Culture.VENUES[key]))
 culture_details.text=tr("Stories: %s")%(", ".join(story_labels) if not story_labels.is_empty() else tr("None yet"))
 if not venues.is_empty():culture_details.text+="\n"+tr("Staffed venues: %s")%", ".join(venues)
 if float(c.get("fairLeft",0.))>0.:culture_details.text+="\n"+tr("Market fair: %ds left.")%ceili(float(c.fairLeft))
 if float(c.get("showLeft",0.))>0.:culture_details.text+="\n"+tr("Now playing: %s · %ds left.")%[tr(CULTURE_STORIES.get(str(c.showStory),"Story")),ceili(float(c.showLeft))]
 var fair_reason:=Culture.reason_fair(city,buildings)
 var show_reason:=Culture.reason_show(city,buildings)
 culture_fair.disabled=int(city.team)!=0 or not fair_reason.is_empty()
 culture_fair.tooltip_text=tr(fair_reason) if not fair_reason.is_empty() else tr("Open the fair; a reachable trade village may place a tailor's order.")
 culture_perform.disabled=int(city.team)!=0 or not show_reason.is_empty()
 culture_perform.tooltip_text=tr(show_reason) if not show_reason.is_empty() else tr("Stage a recorded story at a staffed Story Circle or Theater for 6 extra culture strength.")
 culture_story.disabled=culture_story.item_count==0
 var order:Dictionary=c.get("order",{})
 culture_priority.visible=not order.is_empty() and int(city.team)==0
 culture_priority.set_pressed_no_signal(bool(order.get("priority",false)))
 culture_order.text=""
 if not order.is_empty():
  var buyer:Dictionary=host.culture_buyer(str(order.buyer))
  var label:=tr("Trading village (%d, %d)")%[int(buyer.c)+1,int(buyer.r)+1] if not buyer.is_empty() else tr("Trading village")
  var quote:String=Culture.Clothes.cost_text(order.cost)
  culture_order.text=tr("%s: %d outfits for %.0f gold · %d%% worked · %ds to deadline.")%[label,int(order.units),float(order.price),roundi(float(order.progress)/Culture.ORDER_WORK*100.),ceili(float(order.left))]
  culture_order.text+="\n"+tr("Materials: %s")%quote+"\n"+tr(ORDER_REASONS.get(str(order.status),""))
 elif c.has("lastTrade"):
  culture_order.text=tr("Last fair order: %d outfits, paid %.0f gold.")%[int(c.lastTrade.units),float(c.lastTrade.gold)]
 if not culture_result.is_empty():culture_order.text+=("\n" if not culture_order.text.is_empty() else "")+culture_result
 culture_order.visible=not culture_order.text.is_empty()
 # Tavern talk: deeds that really happened here or that travellers brought.
 var tales:=PackedStringArray()
 for tale:Dictionary in city.get("talesV1",[]):tales.append("• "+str(tale.get("text","")))
 culture_tales.text=(tr("Tavern tales")+"\n"+"\n".join(tales)) if not tales.is_empty() else ""
 culture_tales.visible=not tales.is_empty()

func set_housing_permission(enabled:bool,field:String)->void:
 if not host.city_created or host.active_city_index<0:return
 var city:Dictionary=host.game.cities[host.active_city_index]
 if int(city.team)==0:city[field]=enabled

func make_picker(parent: Control, heading: String, choices: Dictionary) -> OptionButton:
 var picker := OptionButton.new()
 picker.size_flags_horizontal=Control.SIZE_EXPAND_FILL
 picker.fit_to_longest_item=false
 picker.custom_minimum_size.y=UiTheme.TOUCH_MIN
 picker.tooltip_text=tr(heading)
 for key in choices:
  var value: Variant=choices[key]
  var art:String={"balanced":"medallions/deed","supplies":"medallions/grain","building":"medallions/hammer","defense":"medallions/castle","trade":"buildings/market","food":"buildings/farm","timber":"buildings/lumber","industry":"buildings/mine","craft":"buildings/smith","port":"tech/shipbuilding","energy":"tech/electricity"}.get(key,"city")
  Art.add_choice(picker,Art.texture(art),tr(str(value[0])) if value is Array else tr(str(value)))
  picker.set_item_metadata(picker.item_count-1,key)
  if value is Array and value.size()>1:picker.set_item_tooltip(picker.item_count-1,tr(str(value[1])))
 parent.add_child(UiTheme.labelled(tr(heading),picker))
 return picker

func set_policy(index: int, field: String, picker: OptionButton) -> void:
 if not host.city_created:return
 var city: Dictionary=host.game.cities[host.active_city_index]
 if int(city.team)!=0:return
 city[field]=picker.get_item_metadata(index)
 Labor.allocate(host.game,city)
 refresh()

func hire_settler()->void:
 if not host.recruit_new_settler():return
 hide()
 if host.game_hud.dock_menu.kind=="city":host.game_hud.dock_menu.close_menu()

func call_watch()->void:
 var city:=culture_city()
 if city.is_empty() or int(city.team)!=0 or host.paused or host.simulation_paused or host.menu_open:return
 if Mythic.Frontier.call_watch(city,float(host.game.time)):host.update_status(tr("The watch is guarding town and village stores."))
 refresh()

func toggle_shelter(enabled: bool) -> void:
 if not host.city_created:return
 var city: Dictionary=host.game.cities[host.active_city_index]
 if int(city.team)!=0:return
 city.shelterHerds=enabled
 Labor.allocate(host.game,city)
 refresh()

func trend_suffix(city: Dictionary, key: String) -> String:
 var rate: Variant=Trends.per_minute(int(city.id),key)
 return "" if rate==null else " · "+Trends.label(rate)

func select_key(picker: OptionButton, key: String) -> void:
 for index in picker.item_count:
  if picker.get_item_metadata(index)==key:
   picker.select(index)
   return

func make_card(key: String,icon: String,label: String) -> void:
 var panel:=PanelContainer.new();panel.size_flags_horizontal=Control.SIZE_EXPAND_FILL;panel.custom_minimum_size=Vector2(110,92)
 panel.add_theme_stylebox_override("panel",UiTheme.card("normal",8,5))
 grid.add_child(panel)
 var content:=HBoxContainer.new()
 content.add_theme_constant_override("separation",10)
 panel.add_child(content)
 var painting:=UiTheme.portrait(Art.texture(icon),80);painting.size_flags_vertical=Control.SIZE_SHRINK_CENTER
 content.add_child(painting)
 # On a narrow card the numbers and the warning bar take priority.
 panel.resized.connect(func():painting.visible=panel.size.x>=205)
 var column:=VBoxContainer.new();column.add_theme_constant_override("separation",1);column.size_flags_horizontal=Control.SIZE_EXPAND_FILL;column.alignment=BoxContainer.ALIGNMENT_CENTER;content.add_child(column)
 var heading:=UiTheme.heading(label,14);heading.clip_text=true;column.add_child(heading)
 var value:=Label.new();value.add_theme_font_size_override("font_size",20);value.add_theme_color_override("font_color",Color("fff0c8"));value.add_theme_font_override("font",UiTheme.bold());value.clip_text=true;column.add_child(value)
 var bar:=ProgressBar.new();bar.custom_minimum_size.y=10;bar.show_percentage=false;bar.min_value=0;bar.max_value=100;column.add_child(bar)
 var sub:=Label.new();sub.add_theme_font_size_override("font_size",UiTheme.SMALL_FONT_SIZE);sub.add_theme_color_override("font_color",UiTheme.TEXT_DIM);sub.clip_text=true;column.add_child(sub)
 cards[key]={"panel":panel,"value":value,"bar":bar,"sub":sub}

func set_card(key: String,value: String,sub: String,ratio: float=-1,warn:=false) -> void:
 var card: Dictionary=cards[key];card.panel.tooltip_text=value+" • "+sub;card.value.text=value;card.sub.text=sub;card.bar.visible=ratio>=0
 if ratio>=0:card.bar.value=clampf(ratio*100,0,100)
 if card.get("warn",false)!=warn:
  card.warn=warn
  card.panel.add_theme_stylebox_override("panel",UiTheme.card("warn" if warn else "normal",8,5))
  card.bar.add_theme_stylebox_override("fill",UiTheme.gauge("red" if warn else "green"))

func open_screen() -> void:
 if not host.city_created:return
 var viewport_size:Vector2=host.get_viewport().get_visible_rect().size
 scroll.custom_minimum_size=Vector2(maxf(200,minf(980,viewport_size.x-90)),maxf(160,minf(640,viewport_size.y-260)))
 grid.columns=2 if viewport_size.x<700 else 3
 refresh();popup_centered();host.fit_game_dialog(self,Vector2i(1060,790))

func open_village_plans()->void:
 var city:=culture_city()
 if city.is_empty() or int(city.team)!=0:return
 pages.turn(0)
 open_screen()
 if Charter.allowed(city) and not city.has("villageOrderV1"):survey_village(false)
 # Scroll after the choice widgets have their final wrapped heights.
 await get_tree().process_frame
 if visible:
  scroll.ensure_control_visible(village_action)
  if village_sites.visible:scroll.ensure_control_visible(village_sites)

func open_era_goal()->void:
 var age:=int(host.game.ages[0])
 hide()
 if age>=host.Research.MAX_AGE:
  host.game_hud.dock_menu.open_projects()
  return
 var target:String=host.Research.DATA.data.era_ids[age+1]
 host.game_hud.open_research()
 host.game_hud.research_screen.select_technology(target)

static func watch_staffed(buildings:Array)->bool:
 return buildings.any(func(b):return b.type in ["watchtower","stonetower","gatehouse","keep"] and b.get("ready",false) and not b.get("disabled",false) and float(b.get("hp",0))>0 and float(b.get("assigned",0))>=.75)

static func check_milestone(city:Dictionary,age:int)->String:
 var buildings:=District.all_buildings(city)
 var realm:Dictionary=city.economy.realms[city.team]
 var pop:=float(realm.pop)
 if pop<5. or Economy.housing_capacity(buildings)<pop:return ""
 var needs:=Needs.calculate(city,age)
 if float(needs.food_minutes)<3.:return ""
 var previous:=int(city.get("townMilestone",0))
 var rank:=2 if pop>=8. and watch_staffed(buildings) else 1
 if rank<=previous:return ""
 city.townMilestone=rank
 return str(city.name)+(" · guarded township. There is enough food and housing and the tower is manned." if rank==2 else " · permanent settlement. At least five residents have a home and the town has food for three minutes.")

func update_town_goals(city:Dictionary,needs:Dictionary,buildings:Array,pop:float,capacity:float)->void:
 var age:=int(host.game.ages[city.team])
 var defended:=watch_staffed(buildings)
 var labels:=PackedStringArray()
 for pair in [["Food stock",float(needs.food_minutes)>=3.],["Homes",capacity>=pop],["Guard",defended]]:
  labels.append(("✓ " if pair[1] else "○ ")+tr(str(pair[0])))
 var next:="Develop districts ›"
 var tip:="Choose the next district from the town plan."
 if age<host.Research.MAX_AGE:
  var target:String=host.Research.DATA.data.era_ids[age+1]
  var research:Dictionary=host.game.research[city.team]
  var topic:Dictionary=host.Research.DATA.data.techs[target]
  var needed:Array=topic.requires
  var alternatives:Array=topic.get("oneOf",[])
  var left:int=host.Research.missing_topics(research,target,research.known)
  var done:=needed.filter(func(id):return id in research.known).size()
  var deficit:=preload("res://scripts/era_economy.gd").age_deficit(host.game,int(city.team),target)
  var total:=needed.size()+int(not alternatives.is_empty())
  var one_ready:=alternatives.any(func(id):return id in research.known)
  done+=int(one_ready)
  next=tr("%s · requirements %d/%d · %s ›")%[tr(Catalog.AGE_NAMES[age+1]),done,total,tr("stocks ready") if deficit.is_empty() else tr("stocks missing")]
  var reasons:=PackedStringArray()
  for id:String in needed:
   if id not in research.known:reasons.append(host.Research.translated(host.Research.DATA.data.techs[id].name))
  if not alternatives.is_empty() and not one_ready:
   var names:=PackedStringArray()
   for id:String in alternatives:names.append(host.Research.translated(host.Research.DATA.data.techs[id].name))
   reasons.append(tr("Requires one of: ")+tr(" or ").join(names))
  if left>0:reasons.append(tr("More discoveries needed in the preceding age · %d")%left)
  if not deficit.is_empty():reasons.append(preload("res://scripts/build_feedback.gd").format(deficit))
  tip=tr("Open the era research.") if reasons.is_empty() else tr("Still needed · ")+", ".join(reasons)
 town_goals.text="  ".join(labels)+"\n"+next
 town_goals.tooltip_text=tip
 town_goals.accessibility_name=town_goals.text+" · "+tip

func toggle_city_trade() -> void:
 if not host.city_created:return
 var city: Dictionary=host.game.cities[host.active_city_index]
 city.tradeDisabled=not city.get("tradeDisabled",false)
 host.update_status("Trade between towns paused." if city.tradeDisabled else "Trade between towns allowed.")
 refresh()

func toggle_foreign_merchant(team: int) -> void:
 if not host.city_created:return
 var city: Dictionary=host.game.cities[host.active_city_index]
 var blocked: bool=not city.get("blockedMerchants",{}).get(str(team),false)
 Diplomacy.block_merchants(host.game,city,team,blocked)
 host.update_status("Merchants blocked." if blocked else "Merchants allowed.")
 refresh()

func _process(delta: float) -> void:
 if not visible:return
 refresh_clock+=delta
 if refresh_clock>=1.0:refresh_clock=0;refresh()

func refresh() -> void:
 if not host.city_created or host.active_city_index<0 or host.active_city_index>=host.game.cities.size():return
 var city: Dictionary=host.game.cities[host.active_city_index];var realm: Dictionary=city.economy.realms[city.team];var stock: Dictionary=realm.resources
 residential_button.set_pressed_no_signal(preload("res://scripts/housing_rules.gd").auto_plots_allowed(city))
 residential_button.disabled=int(city.team)!=0
 private_builds.set_pressed_no_signal(city.get("privateHomeConstruction",true))
 private_extensions.set_pressed_no_signal(city.get("privateHomeExtensions",true))
 private_builds.disabled=int(city.team)!=0
 private_extensions.disabled=int(city.team)!=0
 var reason:String=host.recruitment_reason()
 recruit_button.tooltip_text=(reason+" " if not reason.is_empty() else "")+host.Settlement.RECRUIT_TERMS
 refresh_society(city,stock)
 refresh_village(city,realm)
 var boiling:=Health.active(city,host.game.time)
 var bill:=Health.cost(city)
 health_note.text=tr("Health · %d sick · Fever %d / 18")%[city.get("sickWorkers",0),ceili(float(city.get("illness",0)))]
 if city.get("besieged",false):health_note.text+="\n"+tr("Under siege · %d enemy units")%city.get("siegeForces",0)
 clean_water.text=tr("Clean water · %d min")%ceili((city.cleanWaterUntil-host.game.time)/60.) if boiling else tr("Boil water · %d wood, %d water")%[bill.wood,bill.water]
 clean_water.tooltip_text=tr("For five minutes, prevent fever from arriving by caravan and help sick residents recover. Uses town supplies.")
 clean_water.disabled=boiling or int(city.team)!=0 or not Economy.can_afford(stock,bill)
 if not boiling and clean_water.disabled and int(city.team)==0:
  clean_water.tooltip_text+="\n"+tr("Missing from town stores · %d wood, %d water")%[ceili(maxf(0.,bill.wood-float(stock.get("wood",0)))),ceili(maxf(0.,bill.water-float(stock.get("water",0))))]
 if int(city.get("preventedExposures",0))>0:clean_water.tooltip_text+="\n"+tr("Caravan infections prevented · %d")%city.preventedExposures
 var selected_good:=str(good_choice.get_selected_metadata())
 var quantity:=LandMarket.available(city,selected_good)
 var unit_price:=LandMarket.unit_price(city,selected_good)
 var units:=minf(5.,minf(quantity,float(stock.get("gold",0))/unit_price))
 purchase.text=tr("Buy %.1f · %.1f gold")%[units,units*unit_price]
 var recent:=LandMarket.recent_purchases(city,selected_good)
 var price_change:=float(city.get("localQuoteChange",{}).get(selected_good,0))
 var price_note:=tr("Local price %.2f gold per unit · Change %+.2f")%[unit_price,price_change]
 purchase.tooltip_text=price_note+"\n"+tr("Bought from families over the last five market periods · %.1f units for %.2f gold")%[recent.quantity,recent.gold]
 purchase.disabled=units<=0.001 or city.team!=0
 rate_choice.disabled=city.team!=0
 rate_choice.select(rate_choice.get_item_index(roundi(100.*float(city.get("goodsTax",{}).get(selected_good,.1)))))
 var private_food:=Needs.family_meals(city)
 land_note.text="%s · ruler %.1f · families %.1f\nTotal food (meals) · ruler %.1f · in family stores %.1f\nRent collected %.1f gold · property and protection tax total %.1f gold"%[good_choice.get_item_text(good_choice.selected),stock.get(selected_good,0),quantity,Needs.food_total(stock),private_food,city.get("propertyRent",0.),city.get("propertyTax",0.)]
 land_note.text+="\n"+price_note
 var protection:Dictionary=city.get("wallProtection",{})
 land_note.text+="\n%d residents protected by the wall · sense of security +%.1f / 100\nProtection tax %.2f gold in the last tax round · total %.2f"%[protection.get("residents",0),protection.get("happiness",0.),protection.get("lastTax",0.),protection.get("totalTax",0.)]
 land_note.tooltip_text="A complete wall ring protects the families living inside it. Each family pays up to %.2f gold protection tax per game minute. The sense of security raises the town's happiness in proportion to the share of protected residents."%preload("res://scripts/wall_security.gd").FAMILY_DUE
 var previous:Variant=offers.get_selected_metadata() if offers.selected>=0 else null
 offers.clear()
 for ctx:Dictionary in District.contexts(city):
  for lot:Dictionary in ctx.get("landOffers",[]):
   offers.add_item("%s · %d × %d m (%d, %d) · %s"%[Economy.DATA.data.buildings[lot.type].name,lot.width,lot.depth,lot.x,lot.z,lot.get("status","Waiting for a buyer")])
   offers.set_item_metadata(offers.item_count-1,{"lot":lot,"city":ctx})
   if previous!=null and is_same(previous.lot,lot):offers.select(offers.item_count-1)
 offers.tooltip_text=offers.get_item_text(offers.selected) if offers.selected>=0 else ""
 offers.visible=offers.item_count>0
 withdraw.visible=offers.visible and city.team==0
 trade_button.set_pressed_no_signal(not city.get("tradeDisabled",false))

 var book:Dictionary=city.get("exchange",{});var ledger:Dictionary=book.get("ledger",{})
 var stored:=PackedStringArray()
 for key:String in book.get("stock",{}):
  if float(book.stock[key])>.01:stored.append("%s %.1f"%[Catalog.good(key),book.stock[key]])
 exchange_info.text="Goods traded %.0f"%float(city.get("barterVolume",0)) if book.is_empty() else "Merchant's store · %s\nSales %.1f · goods bought %.1f · freight %.1f · loan balance %.1f"%["empty" if stored.is_empty() else ", ".join(stored),float(ledger.get("sales",0)),float(ledger.get("purchases",0)),float(ledger.get("wages",0)),float(book.get("debt",0))]
 var county:=PackedStringArray()
 for good:String in city.get("countyResources",{}):county.append(Catalog.good(good))
 exchange_info.tooltip_text="Within the town limits · "+", ".join(county) if not county.is_empty() else ""
 if not book.is_empty():
  exchange_info.text+="\nCustoms income %.1f · margin after freight %.1f\n%s"%[float(city.get("exchangeDuties",0)),float(ledger.get("margin",0))-float(ledger.get("wages",0)),str(book.get("status",""))]
 elif city.has("foundingSurvey"):
  var goal:=str(city.foundingSurvey.purpose);exchange_info.text+=" · Founding goal: "+Catalog.good(goal)
 var nations:=0
 for i in merchant_buttons.size():
  merchant_buttons[i].visible=i+1<host.game.ages.size()
  if merchant_buttons[i].visible:nations+=1
  var team:=i+1;var blocked: bool=city.get("blockedMerchants",{}).get(str(team),false)
  merchant_buttons[i].text=preload("res://scripts/match_setup.gd").NATIONS[team]
  merchant_buttons[i].tooltip_text=("Block " if not blocked else "Allow ")+preload("res://scripts/match_setup.gd").NATIONS[team]+" merchants in this town"
  merchant_buttons[i].set_pressed_no_signal(not blocked)
 merchant_section.visible=nations>0
 var buildings: Array=District.all_buildings(city);var pop:=float(realm.pop);var capacity:=Economy.housing_capacity(buildings);var food:=Needs.food_total(stock);var water:=float(stock.get("water",0))
 refresh_culture(city,buildings)
 var food_storage:=Economy.food_storage_total(stock)
 var food_need:=pop*Economy.MEAL;var water_need:=pop*float(realm.get("waterPerPerson",.45));var growth:=float(realm.get("growthProgress",0))/maxf(1,float(realm.get("growthNeed",4)))
 var needs:=Needs.calculate(city,int(host.game.ages[city.team]));var employed:=float(realm.get("employed",0));var incoming:=0;var outgoing:=0
 for shipment in host.game.get("shipments",[]):
  if int(shipment.get("to",-1))==int(city.id):incoming+=1
  if int(shipment.get("from",-1))==int(city.id):outgoing+=1
 update_town_goals(city,needs,buildings,pop,capacity)
 title=tr("Town overview · %s")%city.name
 set_card("population","%.0f / %.1f" % [pop,capacity],tr("Growth %d%%") % roundi(growth*100),growth,realm.get("housingShortage",false))
 set_card("food","%.0f / %.0f" % [food_storage,Economy.storage_limit(buildings,"bread")],tr("Use %.1f/min%s") % [food_need,trend_suffix(city,"food")],food_storage/maxf(1,Economy.storage_limit(buildings,"bread")),float(needs.food_minutes)<2)
 var fetching: bool=city.get("waterFetchV267",false) and water<1
 var water_text: String=(tr("From the well") if city.get("waterFetchSource","")=="well" else tr("From the spring") if city.get("waterFetchFarV280",false) else tr("From the river")) if fetching else "%.0f / %.0f" % [water,Economy.storage_limit(buildings,"water")]
 set_card("water",water_text,(tr("Carried home · ") if fetching else tr("Cost "))+"%.1f/min" % water_need+("" if fetching else trend_suffix(city,"water")),1.0 if fetching else water/maxf(1,Economy.storage_limit(buildings,"water")),not fetching and water<water_need*2)
 set_card("workers","%.1f / %.0f" % [employed,pop],tr("Free %.1f") % maxf(0,pop-employed),employed/maxf(1,pop))
 set_card("productivity","%d / 100" % roundi(float(needs.happiness)),tr("Productivity %d%%") % roundi(float(needs.productivity)*100),float(needs.happiness)/100.,float(needs.happiness)<50)
 set_card("trade",tr("Paused") if city.get("tradeDisabled",false) else tr("%d on the road") % (incoming+outgoing),tr("Arriving %d · leaving %d") % [incoming,outgoing])
 var warnings:=PackedStringArray();var waiting:=0
 select_key(priority_picker,Policy.priority(city))
 select_key(role_picker,Policy.role(city))
 policy_note.text=tr(Policy.PRIORITIES[Policy.priority(city)][1])
 match Policy.priority(city):
  "building":
   policy_note.text+=tr(" Builders %.1f / %.1f.") % [float(city.get("buildersAssigned",0)),float(city.get("builderCount",1))]
  "supplies":
   policy_note.text+=tr(" Food stock %.1f min.") % float(needs.food_minutes)
  "defense":
   var watch:=0.
   for b: Dictionary in buildings:
    if b.type in ["watchtower","stonetower","gatehouse","keep"] and b.get("ready",false) and float(b.get("hp",0))>0:
     watch+=float(b.get("assigned",0))
   policy_note.text+=tr(" On guard %.1f.") % watch
 shelter_button.visible=buildings.any(func(b):return b.type=="pasture" and b.get("ready",false) and float(b.get("hp",0))>0)
 shelter_button.set_pressed_no_signal(Policy.sheltering(city))
 var now:=float(host.game.time)
 var wait:=ceili(float(city.get("villageWatchReady",0.))-now)
 watch_button.visible=int(city.team)==0 and host.game.has("mythicWorld")
 watch_button.disabled=wait>0 or host.paused or host.simulation_paused or host.menu_open or not Economy.can_afford(stock,{"bread":Mythic.Frontier.WATCH_MEALS})
 watch_button.text=tr("Call the watch · %d food")%Mythic.Frontier.WATCH_MEALS
 if Mythic.Frontier.watching(city,now):
  watch_button.text=tr("Stores guarded · %d s")%ceili(float(city.villageWatchUntil)-now)
 elif wait>0:watch_button.text=tr("Watch resting · %d s")%wait
 if Mythic.Frontier.disrupted(city,int(city.team),now):
  var loss:Dictionary=city.creatureLoss
  warnings.append(tr("%s at %d, %d · shortages may cost more for %d s")%[tr(Mythic.Catalog.entry(loss.kind).name),int(loss.c)+1,int(loss.r)+1,ceili(float(loss.until)-now)])
 var danger:=Mythic.incoming_warning(host.game,city)
 if not danger.is_empty():warnings.append(danger)
 var raiders:=Raids.warning(host.game,city)
 if not raiders.is_empty():warnings.append(raiders)
 if pop>capacity:warnings.append("Housing is short")
 if float(needs.food_minutes)<2:warnings.append("Food stock is low")
 if float(needs.water_minutes)<2 and not needs.waterFetch:warnings.append("Water is short")
 var dry:=preload("res://scripts/water_supply.gd").message(city)
 if not dry.is_empty():warnings.append(dry)
 if Society.stage(city)>=2:warnings.append(tr("Families are refusing taxes"))
 elif float(needs.happiness)<50:warnings.append("Residents are dissatisfied")
 for b in buildings:
  var status:=str(b.get("status",""))
  if status.begins_with("Waiting") or status.contains(" short") or status.contains("accessible raw materials"):waiting+=1
 if waiting>0:warnings.append("%d buildings waiting" % waiting)
 alerts.text="  ·  ".join(warnings);alerts.visible=not warnings.is_empty()
 var radius:=float(city.get("radius",Territory.population_radius(pop)));var extent:=Territory.city_extent(radius);var next=Territory.next_city_population(radius)
 var unfinished:=0
 for b in buildings:
  if not b.get("ready",false) and float(b.get("hp",0))>0:unfinished+=1
 var lines:=PackedStringArray(["In build queue: %d / 12" % unfinished,"Town extent: %d × %d%s" % [extent,extent," · growth at %s residents" % str(next) if next!=null else " · largest"],"Needs: food %d / %d · luxuries %d / %d" % [needs.foods.size(),int(needs.need.food),needs.luxuries.size(),int(needs.need.luxury)],"Happiness %d / 100 · population growth factor %.2f" % [roundi(needs.happiness),needs.happiness_growth],tr("First food shortage in %.1f min at current stocks · water stock %.1f min") % [needs.food_minutes,needs.water_minutes],"Food variety %d%% · comforts %d%% · housing %d%%" % [roundi(needs.diet*100),roundi(needs.comfort*100),roundi(needs.housing*100)]])
 lines.append(tr("Town life · happiness bonus %+.1f / 6 before limits") % float(needs.town_life))
 var pulse:Dictionary=city.get("townDays",{})
 if not pulse.is_empty():
  var days=preload("res://scripts/town_days.gd")
  lines.insert(0,tr("%s · %s · public trust %d/4")%[tr(days.TITLES[pulse.kind]),tr(days.ERA[int(pulse.age)][0]),int(city.get("councilTrust",0))])
  if city.has("councilWork"):
   var option:Array=days.CHOICES[city.councilWork.action]
   lines.insert(1,tr("%s · %d s left")%[tr(option[0]),maxi(0,ceili(float(city.councilWork.until)-host.game.time))]+" · "+tr(option[3]))
  for note:Dictionary in city.get("councilPast",[]).slice(0,2):
   lines.append(tr(days.CHOICES[note.action][0])+" · "+(tr("Goal reached") if note.success else tr("Goal missed")))
 var clothes:Dictionary=needs.clothing
 lines.append(tr("Supplied with clothing %d%% · quality %s · effect on happiness %+.1f") % [roundi(float(clothes.coverage)*100),str(roundi(float(clothes.quality)))+"/100" if int(clothes.count)>0 else "—",0. if absf(float(clothes.happiness))<.05 else float(clothes.happiness)])
 var income: Dictionary=city.get("caravanIncome",{})
 if not income.is_empty():
  var goods:=PackedStringArray()
  for key in income.goods:
   goods.append("%s %.1f"%[Catalog.good(key),float(income.goods[key])])
  lines.append("Merchants' rest stops %d · gold received %.1f%s"%[int(income.stops),float(income.gold)," · "+", ".join(goods) if not goods.is_empty() else ""])
 var next_need:=Needs.next_improvement(needs,int(host.game.ages[city.team]),host.game.research[city.team].known)
 if not next_need.is_empty():lines.append(next_need)
 if float(realm.get("marketFoodBonusV137",0))>0:lines.append("Market food variety: %d kinds · growth +%d%%" % [int(realm.get("marketFoodVarietiesV137",0)),roundi(float(realm.marketFoodBonusV137)*100)])
 lines.append(tr("Open jobs %.1f · Sick %d · Workshops on hold %d")%[city.get("vacancies",0.),city.get("sickWorkers",0),city.get("pausedShops",0)])
 if city.get("besieged",false):lines.append(tr("Under siege · protect wells and food stores"))
 if city.get("guardedCarts",0)>0:lines.append(tr("Caravans protected by heroes · %d")%city.guardedCarts)
 if city.get("preventedExposures",0)>0:lines.append(tr("Fever exposures prevented · %d")%city.preventedExposures)
 if city.has("lastAmbush"):
  var ambush:Dictionary=city.lastAmbush
  lines.append(tr("Last ambush at (%d, %d) · lost %.1f %s")%[ambush.c,ambush.r,ambush.amount,Catalog.good(ambush.good)])
 lines.append(tr("Wages paid %.2f · Unfunded %.2f")%[city.get("wagesPaid",0.),city.get("unfundedWages",0.)])
 if city.has("payReliability"):lines.append(tr("Recent wage coverage · %d%%")%roundi(float(city.payReliability)*100.))
 if city.get("migrantArrivals",0)>0 or city.get("workDepartures",0)>0:lines.append(tr("Resident arrivals %d · Left for work %d")%[city.get("migrantArrivals",0),city.get("workDepartures",0)])
 if city.get("inheritances",0)>0:lines.append(tr("Estates inherited · %d")%city.inheritances)
 if city.get("revoltCount",0)>0:lines.append(tr("Revolts · %d")%city.revoltCount)
 if city.get("familyAid",0)>0:lines.append(tr("Household relief · %.1f gold")%city.familyAid)
 if city.get("lessonsGiven",0)>0:lines.append(tr("Workshop lessons · %d · Apprentices trained · %d")%[city.lessonsGiven,city.get("trainedArtisans",0)])
 if city.get("armyMealsBought",0)>0:lines.append(tr("Army orders · %.1f meals for %.1f gold")%[city.armyMealsBought,city.armyFoodSpent])
 if city.get("roadRepairs",0)>0:lines.append(tr("Road repairs completed · %d")%city.roadRepairs)
 if city.get("reliefMeals",0)>0:lines.append(tr("Relief food delivered · %.1f meals")%city.reliefMeals)
 for event in city.get("chronicle",[]).slice(0,5):lines.append(tr("%d min · %s")%[event.minute,event.text])
 var life: Dictionary=city.get("residentLife",{})
 resident_row.visible=not life.get("people",[]).is_empty()
 if not life.is_empty():
  var counts: Dictionary={}
  for person in life.people:
   var key:=str(person.activity)
   counts[key]=int(counts.get(key,0))+1
  lines.append("Residents' day · at work %d · travelling %d · at home %d · free time %d · waiting for food %d" % [counts.get("work",0),counts.get("walk",0),int(counts.get("home",0))+int(counts.get("eat",0))+int(counts.get("sleep",0))+int(counts.get("family",0)),int(counts.get("chat",0))+int(counts.get("play",0))+int(counts.get("idle",0)),counts.get("hungry",0)])
  if resident_row.visible:
   resident_selection.max_value=life.people.size()
   var person: Dictionary=life.people[clampi(int(resident_selection.value)-1,0,life.people.size()-1)]
   var home:=Residents.home_for(person,life);var job:=Residents.job_for(person,life)
   var given_name:=Residents.Families.family_text(person,life.people,float(host.game.time)) if person.has("familyId") else "Resident %d"%(int(person.id)+1)
   var activities:={"fetch_water":"fetching water from the well","family":"at home with the family","play":"playing","learn":"learning","home":"at home","sleep":"sleeping","eat":"eating","walk":"travelling","work":"at work","chat":"free time","panic":"looking for shelter","hungry":"waiting for food","idle":"out of work","waiting":"waiting for a way through"}
   var kind:=str(person.get("jobKind",""))
   var jobs:={"builder":"Builder","gather_berries":"Berry gatherer","gather_wood":"Wood gatherer","gather_stone":"Stone gatherer","gather_clay":"Clay digger"}
   var occupation:=ResearchRules.translated(str(jobs.get(kind,Economy.DATA.data.buildings.get(kind,{}).get("name","Workplace"))))
   var job_text:="Child" if kind=="child" else "No workplace" if job.is_empty() else "%s (%d, %d) m"%[occupation,int(job[0]),int(job[1])]
   var wallet:Dictionary=city.get("familyAccounts",{}).get(str(int(person.get("familyId",person.id))),{})
   lines.insert(0,tr("%s · %s · Wage %.2f · Family gold %.1f · Debt %.1f")%[tr(person.get("profession","Resident")),Society.label(person.get("means","Household"),int(host.game.ages[city.team])),person.get("wage",0.),wallet.get("gold",0.),float(wallet.get("debt",0))+float(wallet.get("housingDebt",0))])
   if wallet.has("lastEstate"):
    var estate:Dictionary=wallet.lastEstate
    lines.insert(1,tr("Last inheritance · %.1f gold · %.1f debt · %d properties")%[estate.gold,estate.debt,estate.properties])
   if wallet.has("lastDish"):
    var dish:Dictionary=wallet.lastDish
    lines.insert(1,tr("Last market meal · %s · %.2f gold · %d min ago")%[Catalog.good(dish.food),dish.cost,maxi(0,floori((float(host.game.time)-float(dish.at))/60.))])
   if person.has("mentorName"):lines.insert(1,tr("Apprentice to %s · Practice %d / 8")%[person.mentorName,person.get("practice",{}).get(kind,0)])
   if float(person.get("wageGap",0))>.001:lines.insert(1,tr("Wage shortfall this period · %.2f")%person.wageGap)
   lines.insert(0,"Home (%d, %d) m · %s"%[roundi(home.x),roundi(home.y),job_text])
   lines.insert(0,"%s · %s (%d, %d) m"%[given_name,tr(activities.get(person.activity,person.activity)),roundi(person.x),roundi(person.z)])
  if life.has("lastEncounter"):
   var encounter: Dictionary=life.lastEncounter
   lines.append("Last encounter on the road · resident %d · %s · (%d, %d) m" % [int(encounter.resident)+1,encounter.result,int(encounter.x),int(encounter.z)])
 details.text="\n".join(lines)
