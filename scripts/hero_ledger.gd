extends AcceptDialog
## The ledger is kept out of the playfield until opened. Heroes continue
## their own errands unless invited into an army by a town they know.
const Campaign=preload("res://scripts/hero_campaign.gd")
const Wardrobe=preload("res://scripts/hero_wardrobe.gd")
const RPG=preload("res://scripts/hero_progression.gd")
const Workshop=preload("res://scripts/equipment_workshop.gd")
const Ui=preload("res://scripts/ui_theme.gd")
const HeroLife=preload("res://scripts/hero_life.gd")
const Kit=HeroLife.Pack.Kit

var host: Node
var city: Dictionary
var cards:=VBoxContainer.new()
var feedback:=Label.new()
var forge: Window

func open(controller: Node, town: Dictionary) -> void:
	host=controller
	city=town
	name="HeroLedger"
	title=tr("Heroes")
	get_ok_button().text=tr("Close")
	Ui.style_dialog(self,tr("Close"))
	confirmed.connect(queue_free)
	canceled.connect(queue_free)
	var scroller:=ScrollContainer.new()
	scroller.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	scroller.custom_minimum_size=Vector2(280,300)
	add_child(scroller)
	cards.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	cards.add_theme_constant_override("separation",10)
	scroller.add_child(cards)
	feedback.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	render()
	var area:=Vector2i(get_viewport().get_visible_rect().size)
	popup_centered(Vector2i(mini(620,area.x-18),mini(670,area.y-28)))

func label(box: VBoxContainer,text: String) -> Label:
	var item:=Label.new()
	item.text=text
	item.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	box.add_child(item)
	return item

func pack_details(box:VBoxContainer,p:Dictionary)->void:
	var worn:=PackedStringArray()
	var spare:=PackedStringArray()
	var live:=Kit.stats(p)
	for s:Dictionary in p.bag:
		var title:=Kit.label(s)
		if Kit.is_equipped(p,s.uid) and not (Kit.item(s.id).slot=="shield" and live.ranged):
			worn.append("%s %d%%"%[title,s.wear])
		else:spare.append(title)
	if not worn.is_empty():label(box,tr("Equipped · %s")%", ".join(worn))
	if not spare.is_empty():label(box,tr("Pack · %s")%", ".join(spare))
	if p.has("lastAction"):label(box,tr("Last activity · %s")%p.lastAction)

func ability(box: Container,text: String,cb: Callable,disabled:=false) -> Button:
	var b:=Button.new()
	b.text=text;b.pressed.connect(cb);b.disabled=disabled
	b.custom_minimum_size.y=Ui.TOUCH_MIN
	box.add_child(b)
	return b

func refresh_later() -> void:render.call_deferred()

func render() -> void:
	for child: Node in cards.get_children():
		cards.remove_child(child)
		if child!=feedback:child.queue_free()
	if host.has_method("open_hero_commissions"):
		ability(cards,"Hero quests",Callable(host,"open_hero_commissions").bind(int(city.id))).name="HeroCommissions"
	var shown:=0
	var selected: Variant=host.selected_army()
	for h: Dictionary in Campaign.roster(host.game):
		if not Campaign.available(host.game,h,city):continue
		shown+=1
		Campaign.ensure(host.game,h)
		var d:=RPG.stats(h)
		var box:=VBoxContainer.new()
		var card:=PanelContainer.new();card.add_theme_stylebox_override("panel",Ui.card_box())
		card.add_child(box);cards.add_child(card)
		var title_label:=label(box,"%s · %s %d" % [h.name,tr("Level"),d.level])
		title_label.add_theme_font_override("font",Ui.bold())
		if int(d.level)<int(d.cap):
			var xp:=ProgressBar.new()
			xp.max_value=maxf(1.,float(d.nextXp)-float(d.levelXp))
			xp.value=clampf(float(d.xp)-float(d.levelXp),0.,xp.max_value)
			xp.show_percentage=false
			xp.custom_minimum_size.y=12
			xp.tooltip_text="%d / %d XP" % [int(d.xp),int(d.nextXp)]
			box.add_child(xp)
		label(box,tr("Experience %d · Attack %d · Protection %d · Health %d") % [d.xp,d.attack,d.defense,d.maxHp])
		if h.has("roadScout"):label(box,tr("Companion · road scout · hears requests two tiles farther away and speeds up fieldwork"))
		if h.has("patternBlade"):label(box,tr("Reforged blade · +1 attack"))
		if h.has("guildPennants"):label(box,tr("Tournament pennants · %d")%int(h.guildPennants))
		var grades: Dictionary=d.gear
		label(box,tr("Gear grades: weapon %d, helmet %d, body %d, shield %d") % [grades.get("weapon",0),grades.get("head",0),grades.get("body",0),grades.get("shield",0)])
		if not str(d.nextUpgrade).is_empty():
			var labels: Dictionary={"weapon":"Weapon","head":"Helmet","body":"Body armour","shield":"Shield"}
			label(box,tr("Next gear improvement: %s at %d XP") % [tr(str(labels.get(d.nextUpgrade,d.nextUpgrade))),d.upgradeXp])
		var away:=int(h.c)!=int(city.c) or int(h.r)!=int(city.r)
		var status: String=tr("Out on their own")
		if h.has("passage"):
			status=tr("Travelling to %s")%str(h.passage.toName) if not str(h.passage.get("toName","")).is_empty() else tr("Out on their own")
		elif float(h.get("recoverUntil",0.))>float(host.game.time):
			status=tr("Recovering from injury")
		elif int(h.get("party",-1))>=0:
			status=tr("Accompanying army %d") % (int(h.party)+1)
		elif str(h.get("phase",""))=="commission":
			status="On a resident's errand"
		elif str(h.get("phase",""))=="recover":
			status=tr("Recovering stolen goods for a merchant or family")
		elif str(h.get("phase",""))=="frontier":
			status=tr("Helping the local watch against a creature raid")
		elif str(h.get("phase",""))=="assist":
			status=tr("Helping another hero at a goblin hideout")
		elif not away:
			status=tr("At this town")
		label(box,status)
		var tempers: Dictionary={"bold":"Bold","careful":"Careful","greedy":"Greedy","honourable":"Honourable"}
		label(box,tr("Temperament: %s · Renown %d · Wounds %d") % [tr(str(tempers.get(HeroLife.temper(h),""))),HeroLife.renown(h),int(h.get("woundsV1",0))])
		var needs: Array=[]
		if HeroLife.hungry(h):needs.append(tr("hungry"))
		if HeroLife.worn(h):needs.append(tr("gear needs mending"))
		label(box,tr("Food %.1f loaves · Purse %d gold%s") % [float(h.get("foodV1",HeroLife.START_FOOD)),int(h.get("questGold",0)),(" · "+", ".join(needs)) if not needs.is_empty() else ""])
		if h.has("mentorV1"):label(box,tr("Took up the road after %s settled down.") % str(h.mentorV1))
		var Arms:=HeroLife.Arms
		var hero_class:=Arms.class_of(h)
		var weapon:=Arms.weapon_name(hero_class,int(h.get("age",0)),Arms.tier(h,"weapon"))
		if HeroLife.Pack.initialized(h):
			var equipped:=Kit.equipped(h.rpg,"weapon")
			weapon=Kit.title(equipped.id) if not equipped.is_empty() else tr("Unarmed")
		label(box,tr("Class: %s · %s (tier %d) · %s (tier %d, %s)") % [tr(Arms.class_name_of(h)),weapon,Arms.tier(h,"weapon"),Arms.armour_name(Arms.tier(h,"armour")),Arms.tier(h,"armour"),tr(str(Arms.WEIGHT_NAMES[Arms.weight_of(h)])).to_lower()])
		if HeroLife.Pack.initialized(h):pack_details(box,h.rpg)
		if HeroLife.owns(h,"travel_cloak"):label(box,tr(str(HeroLife.Fine.NAMES.travel_cloak)))
		if h.has("carapaceArmourV1"):label(box,"Giant crayfish shell armour · +1 defence")
		var choices:=HFlowContainer.new()
		box.add_child(choices)
		if int(h.get("party",-1))>=0:
			ability(choices,tr("Release from army"),release.bind(h),Campaign.in_battle(host.game,h))
		else:
			var selected_army: Dictionary=selected if selected is Dictionary else {}
			var attach_button:=ability(choices,tr("Join selected army"),attach.bind(h,int(selected_army.get("id",-1))),not Campaign.allowed_to_attach(host.game,h,selected_army))
			attach_button.name="JoinHero_"+str(h.id)
			attach_button.tooltip_text=tr("Select an army in the same map square. The hero must know one of your towns and not be on a job.")
		ability(choices,tr("Design hero gear"),edit.bind(h),not Campaign.can_refit(host.game,h,city)).name="DesignHero_"+str(h.id)
		if h.has("carapaceArmourV1"):
			var worn:=bool(h.carapaceArmourV1.get("equipped",true))
			ability(choices,"Take off the shell armour" if worn else "Put on the shell armour",toggle_carapace.bind(h),not Campaign.can_refit(host.game,h,city))
		var styles:=OptionButton.new()
		styles.name="HeroStyle_%s" % h.id
		styles.custom_minimum_size.y=Ui.TOUCH_MIN
		styles.accessibility_name=tr("Hero style")
		var preset:=Campaign.look(host.game,h)
		for id: String in Wardrobe.options(Campaign.age_for(host.game,h)):
			styles.add_item(tr(Wardrobe.LABELS[id]))
			var index:=styles.item_count-1
			styles.set_item_metadata(index,id)
			if id==str(preset.style):styles.select(index)
		styles.disabled=not Campaign.can_refit(host.game,h,city)
		styles.tooltip_text=tr("Changing style replaces the current decoration, not the equipment grade.")
		styles.item_selected.connect(func(index: int):choose_style(h,str(styles.get_item_metadata(index))))
		choices.add_child(styles)
		var weights:=OptionButton.new()
		weights.name="HeroWeight_%s" % h.id
		weights.custom_minimum_size.y=Ui.TOUCH_MIN
		weights.accessibility_name=tr("Armour weight")
		for id: String in Campaign.Arms.WEIGHTS:
			weights.add_item(tr(str(Campaign.Arms.WEIGHT_NAMES[id])))
			weights.set_item_metadata(weights.item_count-1,id)
			if id==Campaign.Arms.weight_of(h):weights.select(weights.item_count-1)
		weights.disabled=not Campaign.can_refit(host.game,h,city)
		weights.tooltip_text=tr("Light armour: more attack and a longer road. Heavy armour: more defence, a shorter road.")
		weights.item_selected.connect(func(index: int):choose_weight(h,str(weights.get_item_metadata(index))))
		choices.add_child(weights)
		var offer:=Campaign.refit_offer(host.game,h,city)
		if not offer.is_empty():
			var refit_button:=ability(choices,tr("Refit for this age"),refit.bind(h),not offer.ready)
			refit_button.tooltip_text=tr("Needs hero level 2 and %d of %s. XP and quality are retained.") % [offer.amount,tr(str(offer.material))]
	if shown==0:label(cards,tr("No familiar heroes yet. From the Bronze Age, complete a hero's notice-board request or meet the wanderer from this town."))
	label(cards,tr("Gear quality comes from completed deeds; better weapon and armour tiers are bought in town. Light or heavy armour changes strength; patterns, colour and crests do not."))
	cards.add_child(feedback)

func attach(hero: Dictionary,id: int) -> void:
	feedback.text=tr("Hero joined the army.") if Campaign.attach(host.game,hero,id) else tr("The hero cannot join that army right now.")
	refresh_later()

func release(hero: Dictionary) -> void:
	feedback.text=tr("The hero will travel independently again.") if Campaign.release(host.game,hero) else tr("The hero cannot leave during battle.")
	refresh_later()

func refit(hero: Dictionary) -> void:
	feedback.text=tr("Refitted with this age's materials.") if Campaign.refit_for_age(host.game,hero,city) else tr("The hero cannot refit yet.")
	refresh_later()

func toggle_carapace(hero: Dictionary)->void:
	if not Campaign.can_refit(host.game,hero,city) or not hero.has("carapaceArmourV1"):return
	hero.carapaceArmourV1.equipped=not bool(hero.carapaceArmourV1.get("equipped",true))
	Campaign.ensure(host.game,hero)
	refresh_later()

func choose_style(hero: Dictionary,id: String) -> void:
	if not Campaign.can_refit(host.game,hero,city):return
	if Campaign.restyle(host.game,hero,city,id):
		feedback.text=tr("The hero's new look is ready.")
	else:
		feedback.text=tr("The town lacks the materials for the new base pieces.")
	refresh_later()

func choose_weight(hero: Dictionary,id: String) -> void:
	if not Campaign.can_refit(host.game,hero,city):return
	if Campaign.reweigh(host.game,hero,city,id):
		feedback.text=tr("The hero's new look is ready.")
	else:
		feedback.text=tr("The town lacks the materials for the new base pieces.")
	refresh_later()

func edit(hero: Dictionary) -> void:
	if is_instance_valid(forge) or not Campaign.can_refit(host.game,hero,city):return
	var dressed:=Campaign.look(host.game,hero)
	var early: bool=Workshop.Rules.Attire.on(Workshop.Rules.era_of(str(dressed.kind)))
	forge=preload("res://scripts/attire_workshop.gd").new() if early else Workshop.new()
	add_child(forge)
	forge.pattern_selected.connect(func(kit: Dictionary):
		feedback.text=tr("The hero's new look is ready.") if Campaign.fit(host.game,hero,city,kit) else tr("The town lacks the materials for the new base pieces.")
		refresh_later())
	forge.open(dressed.kind,0,"standard","standard",dressed.kit)
	if not early:forge.precision.toggle.button_pressed=true
