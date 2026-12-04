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
var host: Node
var scroll: ScrollContainer
var grid: GridContainer
var cards: Dictionary={}
var alerts: Label
var detail_toggle: Button
var resident_row: HBoxContainer
var resident_selection: SpinBox
var details: RichTextLabel
var refresh_clock:=0.0
var trade_button: Button
var merchant_buttons: Array[Button]=[]
var priority_picker: OptionButton
var role_picker: OptionButton
var shelter_button: CheckButton
var policy_note: Label

func _ready() -> void:
 title="Linna ülevaade";get_ok_button().text="Sulge"
 host.style_game_dialog(self)
 scroll=ScrollContainer.new();scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED;add_child(scroll)
 var body:=VBoxContainer.new();body.size_flags_horizontal=Control.SIZE_EXPAND_FILL;body.add_theme_constant_override("separation",10);scroll.add_child(body)
 grid=GridContainer.new();grid.columns=3;grid.add_theme_constant_override("h_separation",6);grid.add_theme_constant_override("v_separation",6);body.add_child(grid)
 for item in [["population","👥","Elanikud"],["food","🍞","Toit"],["water","💧","Vesi"],["workers","⚒","Töölised"],["productivity","☺","Õnnelikkus"],["trade","⇄","Kaubandus"]]:make_card(item[0],item[1],item[2])
 alerts=Label.new();alerts.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART;alerts.add_theme_color_override("font_color",Color("f2ca8a"));body.add_child(alerts)
 var policies:=HBoxContainer.new()
 body.add_child(policies)
 priority_picker=make_picker(policies,"Tööprioriteet",Policy.PRIORITIES)
 role_picker=make_picker(policies,"Asula roll",Policy.ROLES)
 priority_picker.item_selected.connect(set_policy.bind("laborPriority", priority_picker))
 role_picker.item_selected.connect(set_policy.bind("economicRole", role_picker))
 policy_note=Label.new()
 policy_note.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
 body.add_child(policy_note)
 shelter_button=CheckButton.new()
 shelter_button.text="Hoia kari varjus"
 shelter_button.tooltip_text="Kariloomad jäävad varju. Karjamaade toodang peatub."
 shelter_button.toggled.connect(toggle_shelter)
 body.add_child(shelter_button)
 detail_toggle=Button.new();detail_toggle.text="▸ Linna üksikasjad";detail_toggle.alignment=HORIZONTAL_ALIGNMENT_LEFT;detail_toggle.pressed.connect(toggle_details);body.add_child(detail_toggle)
 resident_row=HBoxContainer.new();resident_row.visible=false;body.add_child(resident_row)
 var resident_label:=Label.new();resident_label.text="Vaata elanikku";resident_row.add_child(resident_label)
 resident_selection=SpinBox.new();resident_selection.min_value=1;resident_selection.max_value=1;resident_selection.step=1;resident_row.add_child(resident_selection)
 resident_selection.value_changed.connect(func(_value):refresh())
 details=RichTextLabel.new();details.fit_content=true;details.visible=false;details.scroll_active=false;details.add_theme_color_override("default_color",Color("e6d4aa"));body.add_child(details)
 var row:=HBoxContainer.new();row.add_theme_constant_override("separation",6);body.add_child(row)
 for item in [["Ehita",func():hide();host.game_hud.dock_menu.open_menu("build")],["Varud",func():hide();host.show_resource_details()],["Töölised",func():hide();host.show_basic_labor()],["Värbamine",func():hide();host.show_training()]]:
  var button:=Button.new();button.text=item[0];button.size_flags_horizontal=Control.SIZE_EXPAND_FILL;button.pressed.connect(item[1]);row.add_child(button)
 var trade_row:=HBoxContainer.new();trade_row.add_theme_constant_override("separation",6);body.add_child(trade_row)
 trade_button=Button.new();trade_button.size_flags_horizontal=Control.SIZE_EXPAND_FILL;trade_button.pressed.connect(toggle_city_trade);trade_row.add_child(trade_button)
 var recruit:=Button.new();recruit.text="Värba asunik";recruit.size_flags_horizontal=Control.SIZE_EXPAND_FILL;recruit.pressed.connect(func():hide();host.recruit_new_settler());trade_row.add_child(recruit)
 var foreign:=HBoxContainer.new();foreign.add_theme_constant_override("separation",6);body.add_child(foreign)
 for team in range(1,6):
  var button:=Button.new();button.size_flags_horizontal=Control.SIZE_EXPAND_FILL;button.pressed.connect(toggle_foreign_merchant.bind(team));foreign.add_child(button);merchant_buttons.append(button)

func make_picker(parent: Control, heading: String, choices: Dictionary) -> OptionButton:
 var picker := OptionButton.new()
 picker.size_flags_horizontal=Control.SIZE_EXPAND_FILL
 picker.fit_to_longest_item=false
 picker.tooltip_text=heading
 for key in choices:
  var value: Variant=choices[key]
  picker.add_item(str(value[0]) if value is Array else str(value))
  picker.set_item_metadata(picker.item_count-1,key)
 parent.add_child(picker)
 return picker

func set_policy(index: int, field: String, picker: OptionButton) -> void:
 if not host.city_created:return
 var city: Dictionary=host.game.cities[host.active_city_index]
 if int(city.team)!=0:return
 city[field]=picker.get_item_metadata(index)
 Labor.allocate(host.game,city)
 refresh()

func toggle_shelter(enabled: bool) -> void:
 if not host.city_created:return
 var city: Dictionary=host.game.cities[host.active_city_index]
 if int(city.team)!=0:return
 city.shelterHerds=enabled
 Labor.allocate(host.game,city)
 refresh()

func select_key(picker: OptionButton, key: String) -> void:
 for index in picker.item_count:
  if picker.get_item_metadata(index)==key:
   picker.select(index)
   return

func make_card(key: String,icon: String,label: String) -> void:
 var panel:=PanelContainer.new();panel.size_flags_horizontal=Control.SIZE_EXPAND_FILL;panel.custom_minimum_size=Vector2(100,93)
 var box:=StyleBoxFlat.new();box.bg_color=Color("142b36");box.border_color=Color("594d36");box.set_border_width_all(1);box.set_corner_radius_all(8)
 box.content_margin_left=8;box.content_margin_right=8;box.content_margin_top=6;box.content_margin_bottom=6;panel.add_theme_stylebox_override("panel",box);grid.add_child(panel)
 var column:=VBoxContainer.new();column.add_theme_constant_override("separation",3);panel.add_child(column)
 var heading:=Label.new();heading.text=icon+"  "+label.to_upper();heading.add_theme_font_size_override("font_size",11);heading.add_theme_color_override("font_color",Color("c8bb9d"));heading.clip_text=true;column.add_child(heading)
 var value:=Label.new();value.add_theme_font_size_override("font_size",16);value.clip_text=true;column.add_child(value)
 var bar:=ProgressBar.new();bar.custom_minimum_size.y=4;bar.show_percentage=false;bar.min_value=0;bar.max_value=100
 var track:=StyleBoxFlat.new();track.bg_color=Color("34424a");track.set_corner_radius_all(3);bar.add_theme_stylebox_override("background",track)
 var fill:=StyleBoxFlat.new();fill.bg_color=Color("93b887");fill.set_corner_radius_all(3);bar.add_theme_stylebox_override("fill",fill);column.add_child(bar)
 var sub:=Label.new();sub.add_theme_font_size_override("font_size",10);sub.add_theme_color_override("font_color",Color("c8bb9d"));sub.clip_text=true;column.add_child(sub)
 cards[key]={"panel":panel,"box":box,"value":value,"bar":bar,"sub":sub,"fill":fill}

func set_card(key: String,value: String,sub: String,ratio: float=-1,warn:=false) -> void:
 var card: Dictionary=cards[key];card.value.text=value;card.sub.text=sub;card.bar.visible=ratio>=0
 if ratio>=0:card.bar.value=clampf(ratio*100,0,100)
 card.box.border_color=Color("b88146") if warn else Color("594d36");card.box.bg_color=Color("473329") if warn else Color("142b36")
 card.fill.bg_color=Color("dfa85f") if warn else Color("93b887")

func open_screen() -> void:
 if not host.city_created:return
 var viewport_size:=get_viewport().get_visible_rect().size
 scroll.custom_minimum_size=Vector2(maxf(200,minf(540,viewport_size.x-90)),maxf(160,minf(410,viewport_size.y-120)))
 grid.columns=2 if viewport_size.x<500 else 3
 refresh();popup_centered();host.fit_game_dialog(self,Vector2i(600,500))

func toggle_details() -> void:
 details.visible=not details.visible
 refresh()
 detail_toggle.text=("▾ " if details.visible else "▸ ")+"Linna üksikasjad"

func toggle_city_trade() -> void:
 if not host.city_created:return
 var city: Dictionary=host.game.cities[host.active_city_index]
 city.tradeDisabled=not city.get("tradeDisabled",false)
 host.update_status("Linnadevaheline kaubavedu peatatud." if city.tradeDisabled else "Linnadevaheline kaubavedu lubatud.")
 refresh()

func toggle_foreign_merchant(team: int) -> void:
 if not host.city_created:return
 var city: Dictionary=host.game.cities[host.active_city_index]
 var blocked: bool=not city.get("blockedMerchants",{}).get(str(team),false)
 Diplomacy.block_merchants(host.game,city,team,blocked)
 host.update_status("Kaupmehed tõkestatud." if blocked else "Kaupmehed lubatud.")
 refresh()

func _process(delta: float) -> void:
 if not visible:return
 refresh_clock+=delta
 if refresh_clock>=1.0:refresh_clock=0;refresh()

func refresh() -> void:
 if not host.city_created or host.active_city_index<0 or host.active_city_index>=host.game.cities.size():return
 var city: Dictionary=host.game.cities[host.active_city_index];var realm: Dictionary=city.economy.realms[city.team];var stock: Dictionary=realm.resources
 trade_button.text="Kaubavedu: "+("peatatud" if city.get("tradeDisabled",false) else "lubatud")
 for i in merchant_buttons.size():
  merchant_buttons[i].visible=i+1<host.game.ages.size()
  var team:=i+1;var blocked: bool=city.get("blockedMerchants",{}).get(str(team),false)
  merchant_buttons[i].text=preload("res://scripts/match_setup.gd").NATIONS[team]+": "+("ei" if blocked else "jah")
 var buildings: Array=District.all_buildings(city);var pop:=float(realm.pop);var capacity:=Economy.housing_capacity(buildings);var food:=Needs.food_total(stock);var water:=float(stock.get("water",0))
 var food_storage:=Economy.food_storage_total(stock)
 var food_need:=pop*0.6;var water_need:=pop*0.45;var growth:=float(realm.get("growthProgress",0))/maxf(1,float(realm.get("growthNeed",4)))
 var needs:=Needs.calculate(city,int(host.game.ages[city.team]));var employed:=float(realm.get("employed",0));var incoming:=0;var outgoing:=0
 for shipment in host.game.get("shipments",[]):
  if int(shipment.get("to",-1))==int(city.id):incoming+=1
  if int(shipment.get("from",-1))==int(city.id):outgoing+=1
 title="Linna ülevaade · "+str(city.name)
 set_card("population","%.0f / %.1f" % [pop,capacity],"Kasv %d%%" % roundi(growth*100),growth,realm.get("housingShortage",false))
 set_card("food","%.0f / %.0f" % [food_storage,Economy.storage_limit(buildings,"bread")],"%.0f einet · %.1f/min" % [food,food_need],food_storage/maxf(1,Economy.storage_limit(buildings,"bread")),float(needs.food_minutes)<2)
 var fetching: bool=city.get("waterFetchV267",false) and water<1
 var water_text: String=("Allikast" if city.get("waterFetchFarV280",false) else "Jõest") if fetching else "%.0f / %.0f" % [water,Economy.storage_limit(buildings,"water")]
 set_card("water",water_text,("Kantakse koju · " if fetching else "Kulu ")+"%.1f / min" % water_need,1.0 if fetching else water/maxf(1,Economy.storage_limit(buildings,"water")),not fetching and water<water_need*2)
 set_card("workers","%.1f / %.0f" % [employed,pop],"Vabu %.1f" % maxf(0,pop-employed),employed/maxf(1,pop))
 set_card("productivity","%d / 100" % roundi(float(needs.happiness)),"Tootlikkus %d%%" % roundi(float(needs.productivity)*100),float(needs.happiness)/100.,float(needs.happiness)<50)
 set_card("trade","Peatatud" if city.get("tradeDisabled",false) else "%d teel" % (incoming+outgoing),"Saabub %d · lahkub %d" % [incoming,outgoing])
 var warnings:=PackedStringArray();var waiting:=0
 select_key(priority_picker,Policy.priority(city))
 select_key(role_picker,Policy.role(city))
 policy_note.text=Policy.PRIORITIES[Policy.priority(city)][1]
 match Policy.priority(city):
  "building":
   policy_note.text+=" Ehitajaid %.1f / %.1f." % [float(city.get("buildersAssigned",0)),float(city.get("builderCount",1))]
  "supplies":
   policy_note.text+=" Toiduvaru %.1f min." % float(needs.food_minutes)
  "defense":
   var watch:=0.
   for b: Dictionary in buildings:
    if b.type in ["watchtower","stonetower","gatehouse","keep"] and b.get("ready",false) and float(b.get("hp",0))>0:
     watch+=float(b.get("assigned",0))
   policy_note.text+=" Valves %.1f." % watch
 shelter_button.visible=buildings.any(func(b):return b.type=="pasture" and b.get("ready",false) and float(b.get("hp",0))>0)
 shelter_button.set_pressed_no_signal(Policy.sheltering(city))
 var danger:=Mythic.incoming_warning(host.game,city)
 if not danger.is_empty():warnings.append(danger)
 var raiders:=Raids.warning(host.game,city)
 if not raiders.is_empty():warnings.append(raiders)
 if pop>capacity:warnings.append("Eluasemeid napib")
 if float(needs.food_minutes)<2:warnings.append("Toiduvaru on väike")
 if float(needs.water_minutes)<2 and not needs.waterFetch:warnings.append("Vett napib")
 if float(needs.happiness)<50:warnings.append("Elanikud on rahulolematud")
 for b in buildings:
  var status:=str(b.get("status",""))
  if status.begins_with("Ootab") or status.contains("napib") or status.contains("pole ligipääsetavat"):waiting+=1
 if waiting>0:warnings.append("%d hoonet ootab" % waiting)
 alerts.text="  ·  ".join(warnings);alerts.visible=not warnings.is_empty()
 var radius:=float(city.get("radius",Territory.population_radius(pop)));var extent:=Territory.city_extent(radius);var next=Territory.next_city_population(radius)
 var unfinished:=0
 for b in buildings:
  if not b.get("ready",false) and float(b.get("hp",0))>0:unfinished+=1
 var lines:=PackedStringArray(["Ehitusjärjekorras: %d / 12" % unfinished,"Linna ulatus: %d × %d%s" % [extent,extent," · kasv %s elaniku juures" % str(next) if next!=null else " · suurim"],"Vajadused: toitu %d / %d · luksuskaupu %d / %d" % [needs.foods.size(),int(needs.need.food),needs.luxuries.size(),int(needs.need.luxury)],"Õnnelikkus %d / 100 · elanike kasvu tegur %.2f" % [roundi(needs.happiness),needs.happiness_growth],"Toiduvaru koos kodudega %.1f min · veevaru %.1f min" % [needs.food_minutes,needs.water_minutes],"Toiduvalik %d%% · mugavused %d%% · eluasemed %d%%" % [roundi(needs.diet*100),roundi(needs.comfort*100),roundi(needs.housing*100)]])
 var clothes:Dictionary=needs.clothing
 lines.append("Rõivastega varustatud %d%% · kvaliteet %s · mõju õnnelikkusele %+.1f" % [roundi(float(clothes.coverage)*100),str(roundi(float(clothes.quality)))+"/100" if int(clothes.count)>0 else "—",float(clothes.happiness)])
 var next_need:=Needs.next_improvement(needs,int(host.game.ages[city.team]))
 if not next_need.is_empty():lines.append(next_need)
 if float(realm.get("marketFoodBonusV137",0))>0:lines.append("Turu toiduvalik: %d liiki · kasv +%d%%" % [int(realm.get("marketFoodVarietiesV137",0)),roundi(float(realm.marketFoodBonusV137)*100)])
 var life: Dictionary=city.get("residentLife",{})
 resident_row.visible=details.visible and not life.get("people",[]).is_empty()
 if not life.is_empty():
  var counts: Dictionary={}
  for person in life.people:
   var key:=str(person.activity)
   counts[key]=int(counts.get(key,0))+1
  lines.append("Elanike päevakava · tööl %d · teel %d · kodus %d · vabal ajal %d · toidu ootel %d" % [counts.get("work",0),counts.get("walk",0),int(counts.get("home",0))+int(counts.get("eat",0))+int(counts.get("sleep",0)),int(counts.get("chat",0))+int(counts.get("idle",0)),counts.get("hungry",0)])
  if resident_row.visible:
   resident_selection.max_value=life.people.size()
   var person: Dictionary=life.people[clampi(int(resident_selection.value)-1,0,life.people.size()-1)]
   var home:=Residents.home_for(person,life);var job:=Residents.job_for(person,life)
   var activities:={"home":"kodus","sleep":"magab","eat":"sööb","walk":"teel","work":"tööl","chat":"vaba aeg","panic":"otsib varju","hungry":"ootab toitu","idle":"tööta","waiting":"ootab läbipääsu"}
   var job_text:="töökoht puudub" if job.is_empty() else "töökoht (%d, %d) m" % [int(job[0]),int(job[1])]
   lines.append("Elanik %d · %s · asukoht (%d, %d) m\nKodu (%d, %d) m · %s" % [int(person.id)+1,activities.get(person.activity,person.activity),roundi(person.x),roundi(person.z),roundi(home.x),roundi(home.y),job_text])
  if life.has("lastEncounter"):
   var encounter: Dictionary=life.lastEncounter
   lines.append("Viimane teekohtumine · elanik %d · %s · (%d, %d) m" % [int(encounter.resident)+1,encounter.result,int(encounter.x),int(encounter.z)])
 details.text="\n".join(lines)
