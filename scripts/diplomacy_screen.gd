extends AcceptDialog
var host: Node
var body: VBoxContainer
var feedback: Label
var scroll: ScrollContainer
const Rules=preload("res://scripts/diplomacy_rules.gd")
const Merchants=preload("res://scripts/world_merchants.gd")
const Policy=preload("res://scripts/city_policy.gd")
const Campaign=preload("res://scripts/campaign_state.gd")
const Economy=preload("res://scripts/economy_rules.gd")
func _ready() -> void:
 title="Diplomacy";size=Vector2i(560,560);get_ok_button().text="Close"
 preload("res://scripts/ui_theme.gd").style_dialog(self)
 scroll=ScrollContainer.new();add_child(scroll)
 body=VBoxContainer.new();body.size_flags_horizontal=Control.SIZE_EXPAND_FILL;body.add_theme_constant_override("separation",12);scroll.add_child(body)
func open_screen() -> void:
 var viewport_size:=get_viewport().get_visible_rect().size
 scroll.custom_minimum_size=Vector2(maxf(180,minf(500,viewport_size.x-90)),maxf(150,minf(480,viewport_size.y-120)))
 rebuild();popup_centered();host.fit_game_dialog(self,Vector2i(560,560))
func rebuild(message: String="") -> void:
 for child in body.get_children():body.remove_child(child);child.queue_free()
 var image:=TextureRect.new();image.texture=load("res://assets/ui/ui-art-v306_card_diplomacy.webp")
 image.custom_minimum_size=Vector2(0,100);image.expand_mode=TextureRect.EXPAND_IGNORE_SIZE;image.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED;body.add_child(image)
 var intro:=Label.new();intro.text="Your kingdom's relations with other peoples.";body.add_child(intro)
 for team in range(1,host.game.ages.size()):
  var cities:=0;var population:=0
  for city in host.game.cities:
   if int(city.team)==team:cities+=1;population+=floori(float(city.economy.realms[team].pop))
  var names: Array=preload("res://scripts/match_setup.gd").NATIONS
  var name: String=names[team]
  var current:=Rules.relation(host.game,0,team)
  var label:=Label.new();label.text="%s · %d residents · %d towns · %s" % [name,population,cities,{"friendly":"friendship","neutral":"neutraalne","war":"war"}.get(current,current)]
  body.add_child(label)
  add_neighbor_goal(team)
  var row:=HBoxContainer.new();row.add_theme_constant_override("separation",6);body.add_child(row)
  for entry in [["friendly","Friendship"],["neutral","Neutral"],["war","War"]]:
   var button:=Button.new();button.text=entry[1];button.size_flags_horizontal=Control.SIZE_EXPAND_FILL
   button.disabled=current==entry[0];button.pressed.connect(change_relation.bind(team,entry[0]));row.add_child(button)
 var nations:Array=preload("res://scripts/match_setup.gd").NATIONS
 var recent:=0
 for event:Dictionary in host.game.get("conflictHistory",[]):
  if 0 not in event.teams:continue
  var sides:=PackedStringArray()
  for member in event.teams:
   var faction:String=nations[int(member)]
   if event.has("losses"):faction+=tr(" (%d lost)")%int(event.losses.get(str(int(member)),0))
   sides.append(faction)
  var action:String={"war":tr("War declared"),"peace":tr("War ended"),"battle":tr("Battle"),"siege":tr("Siege")}[event.kind]
  var line:=Label.new()
  line.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
  line.text=tr("%d min · %s · %s")%[floori(event.time/60.),action," / ".join(sides)]
  if event.has("winner"):
   var outcome:=tr("No winner") if event.winner==null else tr("Winner · %s")%nations[int(event.winner)]
   line.text+=" · (%d, %d) · %s"%[event.c,event.r,outcome]
  body.add_child(line)
  recent+=1
  if recent>=8:break
 feedback=Label.new();feedback.text=message if not message.is_empty() else "Choose a relation with another realm."
 feedback.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART;body.add_child(feedback)
func change_relation(team: int,status: String) -> void:
 var result:=Rules.change_player_relation(host.game,team,status)
 rebuild(str(result.error) if result.has("error") else "Relation changed")

func player_city() -> Dictionary:
 if host.city_created and host.active_city_index>=0 and host.active_city_index<host.game.cities.size():
  var city: Dictionary=host.game.cities[host.active_city_index]
  if int(city.team)==0:return city
 return {}

func add_neighbor_goal(team: int) -> void:
 var own:=player_city()
 var nearest: Dictionary={}
 var distance:=INF
 for city: Dictionary in host.game.cities:
  if int(city.team)!=team:continue
  var tile:="%d:%d" % [int(city.c),int(city.r)]
  if not host.game.explored[0].has(tile) and not Campaign.visible_now(host.game,0,city):continue
  var span:=float(Merchants.distance(own,city)) if not own.is_empty() else 0.
  if span<distance:nearest=city;distance=span
 if nearest.is_empty():return
 var goal := PackedStringArray([str(nearest.name)+" · "+str(Policy.ROLES[Policy.role(nearest)])])
 var signals := Merchants.trade_signals(host.game,nearest)
 if not signals.requests.is_empty():
  var wanted: Dictionary=signals.requests[0]
  goal.append("Needs %s (%d)" % [good(wanted.key),wanted.amount])
 if not signals.offers.is_empty():
  var offer: Dictionary=signals.offers[0]
  goal.append("Offers %s (%d)" % [good(offer.key),offer.amount])
 for army: Dictionary in host.game.get("armies",[]):
  if int(army.team)!=team or not Campaign.visible_now(host.game,0,army):continue
  if not own.is_empty() and Merchants.distance(army,own)<=4 and Rules.at_war(host.game,0,team):
   goal.append("An enemy army is near your town")
   break
 for settler: Dictionary in host.game.get("settlers",[]):
  if int(settler.team)==team and Campaign.visible_now(host.game,0,settler):
   goal.append("Settlers are looking for a new town site")
   break
 # Scouts can report visible construction in a town they currently see.
 if Campaign.visible_now(host.game,0,nearest):
  for site:Dictionary in Merchants.buildings(nearest):
   if site.get("virtual",false) or site.get("ready",false) or float(site.get("hp",0))<=0:continue
   goal.append("Under construction · "+str(Economy.DATA.data.buildings.get(site.type,{}).get("name",site.type)))
   break
 var notice:=Label.new()
 notice.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
 notice.text=" · ".join(goal)
 body.add_child(notice)
 if own.is_empty() or signals.offers.is_empty() or nearest.get("tradeDisabled",false):return
 if not Rules.merchant_access(host.game,0,nearest):return
 var offer: Dictionary=signals.offers[0]
 var button:=Button.new()
 button.text="Order %s from %s" % [good(offer.key),own.name]
 button.tooltip_text="Current price %.2f gold per unit. The price is fixed when the shipment is sent." % Merchants.import_quote(host.game,own,nearest,str(offer.key))
 button.pressed.connect(order_goods.bind(own,nearest,str(offer.key)))
 body.add_child(button)

func good(key: String) -> String:
 return str(Economy.DATA.data.resource_names.get(key,key)).to_lower()

func order_goods(city: Dictionary,source: Dictionary,key: String) -> void:
 if Merchants.request_import(host.game,city,source,key):
  rebuild("Order added. A merchant is looking for an open trade route.")
 else:
  rebuild("The order does not fit in storage, or the goods, gold or trade permit are missing.")
