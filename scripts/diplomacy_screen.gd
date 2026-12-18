extends AcceptDialog
var host: Node
var body: VBoxContainer
var feedback: Label
var scroll: ScrollContainer
const Art=preload("res://scripts/ui_action_art.gd")
const Rules=preload("res://scripts/diplomacy_rules.gd")
const Merchants=preload("res://scripts/world_merchants.gd")
const Policy=preload("res://scripts/city_policy.gd")
const Campaign=preload("res://scripts/campaign_state.gd")
const Economy=preload("res://scripts/economy_rules.gd")
func _ready() -> void:
 title=tr("Diplomacy");size=Vector2i(560,560);get_ok_button().text=tr("Close")
 preload("res://scripts/ui_theme.gd").style_dialog(self)
 scroll=ScrollContainer.new();add_child(scroll)
 body=VBoxContainer.new();body.size_flags_horizontal=Control.SIZE_EXPAND_FILL;body.add_theme_constant_override("separation",8);scroll.add_child(body)
var focus_team:=-1
func open_screen(team:=-1) -> void:
 focus_team=team
 scroll.scroll_vertical=0
 var viewport_size:=get_viewport().get_visible_rect().size
 scroll.custom_minimum_size=Vector2(maxf(180,minf(500,viewport_size.x-90)),maxf(150,minf(480,viewport_size.y-120)))
 rebuild();popup_centered();host.fit_game_dialog(self,Vector2i(560,560))
func rebuild(message: String="") -> void:
 for child in body.get_children():body.remove_child(child);child.queue_free()
 var header:=HBoxContainer.new()
 body.add_child(header)
 header.add_child(Art.picture("relations",Vector2(42,54)))
 feedback=Label.new()
 feedback.size_flags_horizontal=Control.SIZE_EXPAND_FILL
 feedback.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
 feedback.text=message if not message.is_empty() else tr("Friendship opens trade. Allies join defensive wars.")
 header.add_child(feedback)
 var order:=range(1,host.game.ages.size())
 if focus_team in order:
  order.erase(focus_team)
  order.push_front(focus_team)
 for team:int in order:
  var cities:=0;var population:=0
  for city in host.game.cities:
   if int(city.team)==team:cities+=1;population+=floori(float(city.economy.realms[team].pop))
  var names: Array=preload("res://scripts/match_setup.gd").NATIONS
  var name: String=names[team]
  var current:=Rules.relation(host.game,0,team)
  var terms:=Rules.terms(host.game,0,team)
  var label:=Label.new();label.text=tr("%s · %d residents · %d towns · %s") % [tr(name),population,cities,{"friendly":tr("Friendship"),"neutral":tr("Neutral"),"war":tr("War")}.get(current,current)]
  label.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
  var separator:=HSeparator.new()
  separator.modulate=Color("f7ce80")
  body.add_child(separator)
  var banner:=HBoxContainer.new()
  body.add_child(banner)
  var outlook:=Rules.outlook(host.game,team)
  var icon:=Art.picture({"Merchant":"gold","Conqueror":"army","Builder":"build","Scholar":"research","Defender":"guard"}[outlook],Vector2(42,42))
  banner.add_child(icon)
  var summary:=VBoxContainer.new()
  summary.size_flags_horizontal=Control.SIZE_EXPAND_FILL
  banner.add_child(summary)
  label.add_theme_color_override("font_color",Color("f7ce80"))
  summary.add_child(label)
  var info:=Label.new()
  info.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
  info.text=tr("%s   ·   Tension %d   ·   Trust %d")%[tr(outlook),int(terms.get("tension",0)),int(terms.get("trust",0))]
  info.tooltip_text=tr("Trust grows when goods arrive. An embargo damages trust and ends a defensive alliance.")
  if terms.get("allied",false):info.text+=" · "+tr("Defensive alliance")
  if terms.get("embargo",false):info.text+=" · "+tr("Trade embargo")
  if terms.has("objective"):info.text+=" · "+tr("War aim · %s")%tr(terms.objective)+" · "+str(terms.get("claimName",""))
  if float(terms.get("truceUntil",0))>float(host.game.time):info.text+=" · "+tr("Truce · %d min")%ceili((terms.truceUntil-host.game.time)/60.)
  summary.add_child(info)
  var proposal:=Rules.proposal(host.game,0,team)
  if not proposal.is_empty() and cities>0 and not Rules.capital(host.game,0).is_empty():
   add_proposal(team,proposal,float(terms.proposal.until))
  add_neighbor_goal(team)
  var row:=BoxContainer.new();row.vertical=get_viewport().get_visible_rect().size.x<390;row.add_theme_constant_override("separation",6);body.add_child(row)
  for entry in [["friendly","Friendship"],["neutral","Neutral"],["war","War"]]:
   if proposal=="friendly" and entry[0]=="friendly":continue
   var button:=Button.new();button.text=tr("Peace") if current=="war" and entry[0]=="neutral" else tr(entry[1]);button.size_flags_horizontal=Control.SIZE_EXPAND_FILL
   button.disabled=current==entry[0] or (current=="war" and entry[0]=="friendly") or (entry[0]=="war" and not Rules.can_declare(host.game,0,team));button.pressed.connect(change_relation.bind(team,entry[0]));row.add_child(button)
  if cities==0 or Rules.capital(host.game,0).is_empty():continue
  var actions:=BoxContainer.new()
  actions.vertical=get_viewport().get_visible_rect().size.x<490
  body.add_child(actions)
  var choices:={"tribute":tr("Pay %d gold · %d min truce")%[Rules.TRIBUTE,roundi(Rules.TRUCE/30.)]} if current=="war" else {"embargo":tr("Lift embargo") if terms.get("embargo",false) else tr("Trade embargo")}
  if current=="friendly" and proposal!="alliance" and not terms.get("allied",false) and not terms.get("embargo",false):choices.alliance=tr("Defensive alliance")
  for action:String in choices:
   var offer:=Button.new()
   offer.text=choices[action]
   if action=="tribute":
    var capital:=Rules.capital(host.game,0)
    offer.disabled=float(capital.economy.realms[0].resources.get("gold",0.))<Rules.TRIBUTE
   offer.tooltip_text={"alliance":tr("Allies defend one another when attacked."),"embargo":tr("Block bilateral trade. An embargo breaks an alliance and raises tension."),"tribute":tr("Pay from your first town to secure a longer truce.")}[action]
   Art.decorate(offer,{"alliance":"guard","embargo":"trade","tribute":"gold"}[action])
   offer.size_flags_horizontal=Control.SIZE_EXPAND_FILL
   offer.pressed.connect(treaty.bind(team,action))
   actions.add_child(offer)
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
func add_proposal(team:int,action:String,until:float)->void:
 var row:=BoxContainer.new()
 row.vertical=get_viewport().get_visible_rect().size.x<490
 row.add_theme_constant_override("separation",6)
 body.add_child(row)
 var label:=Label.new()
 label.add_theme_color_override("font_color",Color("f7ce80"))
 label.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
 label.size_flags_horizontal=Control.SIZE_EXPAND_FILL
 var minutes:=ceili((until-float(host.game.time))/60.)
 label.text=tr("Offers a defensive alliance · %d min")%minutes if action=="alliance" else tr("Offers open trade · %d min")%minutes
 row.add_child(label)
 var accept:=Button.new()
 accept.text=tr("Accept")
 accept.tooltip_text=tr("Join a defensive war if your ally is attacked.") if action=="alliance" else tr("Open trade with this realm.")
 accept.pressed.connect(treaty.bind(team,"accept"))
 row.add_child(accept)
 var decline:=Button.new()
 decline.text=tr("Decline")
 decline.pressed.connect(treaty.bind(team,"decline"))
 row.add_child(decline)

func treaty(team:int,action:String)->void:
 var error:=Rules.negotiate(host.game,0,team,action)
 rebuild(tr("Treaty updated.") if error.is_empty() else error)

func change_relation(team: int,status: String) -> void:
 var result:=Rules.change_player_relation(host.game,team,status)
 rebuild(str(result.error) if result.has("error") else tr("Relation changed"))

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
 if Rules.at_war(host.game,0,team) and not Rules.terms(host.game,0,team).has("claim") and host.game.explored[0].has("%d:%d"%[nearest.c,nearest.r]):
  var claim:=Button.new()
  claim.text=tr("Claim %s · end the war on capture")%nearest.name
  claim.pressed.connect(func():
   Rules.claim(host.game,0,nearest)
   rebuild())
  body.add_child(claim)
 if own.is_empty() or signals.offers.is_empty() or nearest.get("tradeDisabled",false):return
 if not Rules.merchant_access(host.game,0,nearest):return
 var offer: Dictionary=signals.offers[0]
 var button:=Button.new()
 button.text=tr("Order %s from %s") % [good(offer.key),nearest.name]
 button.tooltip_text=tr("Current price %.2f gold per unit. The price is fixed when the shipment is sent.") % Merchants.import_quote(host.game,own,nearest,str(offer.key))
 button.pressed.connect(order_goods.bind(own,nearest,str(offer.key)))
 body.add_child(button)

func good(key: String) -> String:
 return str(Economy.DATA.data.resource_names.get(key,key)).to_lower()

func order_goods(city: Dictionary,source: Dictionary,key: String) -> void:
 if Merchants.request_import(host.game,city,source,key):
  rebuild(tr("Order added. A merchant is looking for an open trade route."))
 else:
  rebuild(tr("The order does not fit in storage, or the goods, gold or trade permit are missing."))
