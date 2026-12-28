extends AcceptDialog
var host: Node
var body: VBoxContainer
var feedback: Label
var scroll: ScrollContainer
const Art=preload("res://scripts/ui_action_art.gd")
const Ui=preload("res://scripts/ui_theme.gd")
const Shield=preload("res://scripts/realm_shield.gd")
## Everything about one realm lies on its own card.
var target: VBoxContainer
const Rules=preload("res://scripts/diplomacy_rules.gd")
const Merchants=preload("res://scripts/world_merchants.gd")
const Policy=preload("res://scripts/city_policy.gd")
const Campaign=preload("res://scripts/campaign_state.gd")
const Economy=preload("res://scripts/economy_rules.gd")
func _ready() -> void:
 title=tr("Diplomacy");size=Vector2i(780,760);get_ok_button().text=tr("Close")
 preload("res://scripts/ui_theme.gd").style_dialog(self)
 scroll=ScrollContainer.new();add_child(scroll)
 body=VBoxContainer.new();body.size_flags_horizontal=Control.SIZE_EXPAND_FILL;body.add_theme_constant_override("separation",12);scroll.add_child(body)
var focus_team:=-1
func open_screen(team:=-1) -> void:
 focus_team=team
 scroll.scroll_vertical=0
 var viewport_size:Vector2=host.get_viewport().get_visible_rect().size
 scroll.custom_minimum_size=Vector2(maxf(180,minf(700,viewport_size.x-90)),maxf(150,minf(620,viewport_size.y-240)))
 rebuild();popup_centered();host.fit_game_dialog(self,Vector2i(780,780))
func rebuild(message: String="") -> void:
 for child in body.get_children():body.remove_child(child);child.queue_free()
 var header:=HBoxContainer.new()
 body.add_child(header)
 header.add_theme_constant_override("separation",12)
 header.add_child(Ui.portrait(Art.texture("tech/civics"),76))
 feedback=Label.new()
 feedback.size_flags_horizontal=Control.SIZE_EXPAND_FILL
 feedback.vertical_alignment=VERTICAL_ALIGNMENT_CENTER;feedback.size_flags_vertical=Control.SIZE_FILL
 feedback.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
 feedback.text=message if not message.is_empty() else tr("Friends can trade. Call allies into an existing defensive war here. You choose whether to defend them.")
 header.add_child(feedback)
 var history:=Button.new()
 history.text=tr("World history")
 history.pressed.connect(func():
  for item in body.get_children():
   if item!=header:item.queue_free()
  history.hide()
  var back:=Button.new()
  back.text=tr("Diplomacy")
  back.pressed.connect(func():rebuild())
  header.add_child(back)
  feedback.text=tr("Surveyed territory by era · trade revenue · dynasties")
  preload("res://scripts/world_annals.gd").show_in(body,host.game)
  scroll.scroll_vertical=0)
 header.add_child(history)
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
  var card:=PanelContainer.new();card.add_theme_stylebox_override("panel",Ui.card("lit" if team==focus_team else "warn" if current=="war" else "normal",18,14));body.add_child(card)
  target=VBoxContainer.new();target.add_theme_constant_override("separation",10);card.add_child(target)
  var banner:=HBoxContainer.new();banner.add_theme_constant_override("separation",16)
  target.add_child(banner)
  var outlook:=Rules.outlook(host.game,team)
  var arms:=Shield.of(team,Vector2(66,78));arms.size_flags_vertical=Control.SIZE_SHRINK_CENTER;banner.add_child(arms)
  var summary:=VBoxContainer.new();summary.add_theme_constant_override("separation",3)
  summary.size_flags_horizontal=Control.SIZE_EXPAND_FILL
  banner.add_child(summary)
  var title_row:=HBoxContainer.new();title_row.add_theme_constant_override("separation",12);summary.add_child(title_row)
  title_row.add_child(Ui.heading(tr(name),22))
  var state:=Label.new();state.text={"friendly":tr("Friendship"),"neutral":tr("Neutral"),"war":tr("War")}.get(current,current)
  state.add_theme_font_override("font",Ui.bold());state.add_theme_color_override("font_color",{"friendly":Ui.GOOD,"war":Ui.BAD}.get(current,Ui.TEXT_DIM));state.size_flags_vertical=Control.SIZE_SHRINK_CENTER
  title_row.add_child(state)
  var label:=Label.new();label.text=(tr("%d residents · 1 town")%population if cities==1 else tr("%d residents · %d towns")%[population,cities])+" · "+tr(outlook)
  label.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART;summary.add_child(label)
  var notes:=PackedStringArray()
  var strategy:=preload("res://scripts/realm_strategy.gd").focus(host.game,team)
  if not strategy.is_empty():notes.append(tr("National focus · %s")%tr(preload("res://scripts/realm_strategy.gd").NAMES[strategy]))
  if terms.get("allied",false):notes.append(tr("Defensive alliance"))
  if terms.get("embargo",false):notes.append(tr("Trade embargo"))
  if terms.has("objective"):notes.append(tr("War aim · %s")%tr(terms.objective)+" · "+str(terms.get("claimName","")))
  if float(terms.get("truceUntil",0))>float(host.game.time):notes.append(tr("Truce · %d min")%ceili((terms.truceUntil-host.game.time)/60.))
  if not notes.is_empty():
   var info:=Label.new();info.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART;info.text=" · ".join(notes);info.add_theme_color_override("font_color",Ui.GOLD_BRIGHT);summary.add_child(info)
  var scales:=VBoxContainer.new();scales.custom_minimum_size.x=190;scales.add_theme_constant_override("separation",4);scales.alignment=BoxContainer.ALIGNMENT_CENTER;banner.add_child(scales)
  for part:Array in [["Trust",int(terms.get("trust",0)),"green"],["Tension",int(terms.get("tension",0)),"red"]]:
   var line:=HBoxContainer.new();scales.add_child(line)
   var word:=Label.new();word.text=part[0];word.size_flags_horizontal=Control.SIZE_EXPAND_FILL;word.add_theme_font_size_override("font_size",14);word.add_theme_color_override("font_color",Ui.TEXT_DIM);line.add_child(word)
   var number:=Label.new();number.text=str(part[1]);number.add_theme_font_size_override("font_size",15);number.add_theme_font_override("font",Ui.bold());line.add_child(number)
   var bar:=ProgressBar.new();bar.max_value=100;bar.value=clampf(part[1],0,100);bar.show_percentage=false;bar.custom_minimum_size.y=11;bar.add_theme_stylebox_override("fill",Ui.gauge(part[2]));scales.add_child(bar)
   bar.tooltip_text=tr("Trust grows when goods arrive. An embargo damages trust and ends a defensive alliance.")
  var proposal:=Rules.proposal(host.game,0,team)
  if not proposal.is_empty() and cities>0 and not Rules.capital(host.game,0).is_empty():
   add_proposal(team,proposal,float(terms.proposal.until))
  if terms.get("allied",false):add_defensive_calls(team)
  add_neighbor_goal(team)
  var row:=BoxContainer.new();row.vertical=get_viewport().get_visible_rect().size.x<390;row.add_theme_constant_override("separation",8);target.add_child(row)
  for entry in [["friendly","Friendship"],["neutral","Neutral"],["war","War"]]:
   if proposal=="friendly" and entry[0]=="friendly":continue
   var button:=Button.new();button.text=tr("Peace") if current=="war" and entry[0]=="neutral" else tr(entry[1]);button.size_flags_horizontal=Control.SIZE_EXPAND_FILL
   button.disabled=current==entry[0] or (current=="war" and entry[0]=="friendly") or (entry[0]=="war" and not Rules.can_declare(host.game,0,team));button.pressed.connect(change_relation.bind(team,entry[0]))
   if current==entry[0]:
    # Where things stand now is gilt, not merely switched off.
    button.add_theme_stylebox_override("disabled",Ui.button_plate("pressed"));button.add_theme_color_override("font_disabled_color",Color("2a1805"))
   row.add_child(button)
  if cities==0 or Rules.capital(host.game,0).is_empty():continue
  var actions:=BoxContainer.new()
  actions.vertical=get_viewport().get_visible_rect().size.x<490
  actions.add_theme_constant_override("separation",8)
  target.add_child(actions)
  var choices:={"tribute":tr("Pay %d gold · %d min truce")%[Rules.TRIBUTE,roundi(Rules.TRUCE/30.)]} if current=="war" else {"embargo":tr("Lift embargo") if terms.get("embargo",false) else tr("Trade embargo")}
  if current=="friendly" and proposal!="alliance" and not terms.get("allied",false) and not terms.get("embargo",false):choices.alliance=tr("Defensive alliance")
  for action:String in choices:
   var offer:=Button.new()
   offer.text=choices[action]
   if action=="tribute":
    var capital:=Rules.capital(host.game,0)
    offer.disabled=float(capital.economy.realms[0].resources.get("gold",0.))<Rules.TRIBUTE
   offer.tooltip_text={"alliance":tr("Partners respond to future attacks. Request help separately for current wars."),"embargo":tr("Block bilateral trade. An embargo breaks an alliance and raises tension."),"tribute":tr("Pay from your first town to secure a longer truce.")}[action]
   Art.decorate(offer,{"alliance":"guard","embargo":"trade","tribute":"gold"}[action])
   offer.size_flags_horizontal=Control.SIZE_EXPAND_FILL
   offer.pressed.connect(treaty.bind(team,action))
   actions.add_child(offer)
 var nations:Array=preload("res://scripts/match_setup.gd").NATIONS
 var recent:=0
 target=VBoxContainer.new();target.add_theme_constant_override("separation",5)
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
  target.add_child(line)
  recent+=1
  if recent>=8:break
 if recent>0:
  body.add_child(Ui.divider(12));body.add_child(Ui.heading(tr("Recent wars and battles"),18));body.add_child(target)
 else:target.free()
func add_defensive_calls(ally:int)->void:
 var game:Dictionary=host.game
 for enemy in range(1,game.ages.size()):
  if enemy==ally:continue
  var defending:=Rules.defending(game,0,enemy)
  if not defending and not Rules.defending(game,ally,enemy):continue
  var defender:=0 if defending else ally
  var helper:=ally if defending else 0
  var enemy_name:=Rules.realm_name(enemy)
  var info:=Label.new()
  info.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
  target.add_child(info)
  if Rules.at_war(game,helper,enemy):
   info.text=tr("Fighting together against %s")%enemy_name
   info.add_theme_color_override("font_color",Ui.GOOD)
   var status:Dictionary=Rules.terms(game,helper,enemy)
   if helper!=0 and status.get("supportFor")==0:
    info.text+=" · "+tr(str(status.get("reliefStatus","Reinforcements are gathering")))
    for army:Dictionary in game.get("armies",[]):
     if army.team!=helper or army.get("reliefEnemy")!=enemy:continue
     info.text=tr("Defence against %s · %s · %d steps remaining")%[enemy_name,army.get("reliefName",""),army.path.size()]
     break
   continue
  var block:=Rules.defence_block(game,defender,helper,enemy)
  if not block.is_empty():
   info.text=enemy_name+" · "+block
   continue
  info.text=tr("Your ally enters this war and stops trading with %s. Troops need a safe route and supplies.")%enemy_name if defending else tr("You enter the war and lose trade with %s. Your armies remain under your command.")%enemy_name
  var call_button:=Button.new()
  call_button.text=tr("Call %s against %s")%[Rules.realm_name(ally),enemy_name] if defending else tr("Join the war against %s")%enemy_name
  Art.decorate(call_button,"guard",27)
  call_button.pressed.connect(answer_call.bind(defender,helper,enemy))
  target.add_child(call_button)

func answer_call(defender:int,helper:int,enemy:int)->void:
 var problem:=Rules.call_defence(host.game,defender,helper,enemy)
 rebuild(problem if not problem.is_empty() else tr("%s joined the defence against %s.")%[Rules.realm_name(helper),Rules.realm_name(enemy)])

func add_proposal(team:int,action:String,until:float)->void:
 var row:=BoxContainer.new()
 row.vertical=get_viewport().get_visible_rect().size.x<490
 row.add_theme_constant_override("separation",8)
 target.add_child(row)
 var label:=Label.new()
 label.add_theme_color_override("font_color",Ui.GOLD_BRIGHT)
 label.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
 label.size_flags_horizontal=Control.SIZE_EXPAND_FILL
 var minutes:=ceili((until-float(host.game.time))/60.)
 label.text=tr("Offers a defensive alliance · %d min")%minutes if action=="alliance" else tr("Offers open trade · %d min")%minutes
 row.add_child(label)
 var accept:=Button.new()
 accept.text=tr("Accept");Ui.make_primary(accept)
 accept.tooltip_text=tr("Agree to mutual defence. Request help separately in current wars. You decide whether to enter a war.") if action=="alliance" else tr("Open trade with this realm.")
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
 var goal := PackedStringArray([str(nearest.name)+" · "+tr(str(Policy.ROLES[Policy.role(nearest)]))])
 var signals := Merchants.trade_signals(host.game,nearest)
 if not signals.requests.is_empty():
  var wanted: Dictionary=signals.requests[0]
  goal.append(tr("Needs %s (%d)") % [good(wanted.key),wanted.amount])
 if not signals.offers.is_empty():
  var offer: Dictionary=signals.offers[0]
  goal.append(tr("Offers %s (%d)") % [good(offer.key),offer.amount])
 for army: Dictionary in host.game.get("armies",[]):
  if int(army.team)!=team or not Campaign.visible_now(host.game,0,army):continue
  if not own.is_empty() and Merchants.distance(army,own)<=4 and Rules.at_war(host.game,0,team):
   goal.append(tr("An enemy army is near your town"))
   break
 for settler: Dictionary in host.game.get("settlers",[]):
  if int(settler.team)==team and Campaign.visible_now(host.game,0,settler):
   goal.append(tr("Settlers are looking for a new town site"))
   break
 # Scouts can report visible construction in a town they currently see.
 if Campaign.visible_now(host.game,0,nearest):
  for site:Dictionary in Merchants.buildings(nearest):
   if site.get("virtual",false) or site.get("ready",false) or float(site.get("hp",0))<=0:continue
   goal.append(tr("Under construction · %s")%tr(str(Economy.DATA.data.buildings.get(site.type,{}).get("name",site.type))))
   break
 var notice:=Label.new()
 notice.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
 notice.text=" · ".join(goal)
 notice.add_theme_color_override("font_color",Ui.TEXT_DIM)
 target.add_child(notice)
 if Rules.at_war(host.game,0,team) and not Rules.terms(host.game,0,team).has("claim") and host.game.explored[0].has("%d:%d"%[nearest.c,nearest.r]):
  var claim:=Button.new()
  claim.text=tr("Claim %s · end the war on capture")%nearest.name
  claim.pressed.connect(func():
   Rules.claim(host.game,0,nearest)
   rebuild())
  target.add_child(claim)
 if own.is_empty() or signals.offers.is_empty() or nearest.get("tradeDisabled",false):return
 if not Rules.merchant_access(host.game,0,nearest):return
 var offer: Dictionary=signals.offers[0]
 var button:=Button.new()
 button.text=tr("Order %s from %s") % [good(offer.key),nearest.name]
 button.tooltip_text=tr("Current price %.2f gold per unit. The price is fixed when the shipment is sent.") % Merchants.import_quote(host.game,own,nearest,str(offer.key))
 button.pressed.connect(order_goods.bind(own,nearest,str(offer.key)))
 Art.decorate(button,"trade",27)
 target.add_child(button)

func good(key: String) -> String:
 return preload("res://scripts/research_catalog.gd").good(key).to_lower()

func order_goods(city: Dictionary,source: Dictionary,key: String) -> void:
 if Merchants.request_import(host.game,city,source,key):
  rebuild(tr("Order added. A merchant is looking for an open trade route."))
 else:
  rebuild(tr("The order does not fit in storage, or the goods, gold or trade permit are missing."))
