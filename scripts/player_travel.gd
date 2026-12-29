extends RefCounted
## The strategy clock owns movement, including the two walking legs. The
## field camera is closed before the first tick and never advances a route.
const Passage=preload("res://scripts/hero_passage.gd")
const Journey=preload("res://scripts/player_journey.gd")

static func aboard(state:Dictionary,hero:Dictionary)->bool:
	if hero.get("passage",{}).get("phase","") in ["sail","rescue"]:return true
	if int(hero.get("party",-1))<0:return false
	for army:Dictionary in state.get("armies",[]):
		if int(army.team)==0 and int(army.id)==int(hero.party):return army.get("embarked")!=null
	return false

static func steps(hero:Dictionary)->Array:
	var t:Dictionary=hero.get("passage",{})
	if t.get("phase")=="land":return t.land
	if t.get("phase")=="walk":return t.walk
	return hero.get("path",[])

static func status(hero:Dictionary)->String:
	var t:Dictionary=hero.get("passage",{})
	var destination:String=t.get("title",t.get("toName",""))
	match t.get("phase",""):
		"walk":
			if t.get("kind")=="transport":return Journey.t("Walking to %s")%t.fromName
			return Journey.t("Walking to %s")%destination
		"wait":
			if int(t.ship)<0:return Journey.t("Waiting for a ship at %s")%t.fromName
			return Journey.t("Waiting at %s for ship #%d")%[t.fromName,t.ship]
		"sail":return Journey.t("Sailing to %s  ·  #%d")%[t.fromName if t.get("returning",false) else t.toName,t.ship]
		"land":return Journey.t("Walking to %s")%destination
		"rescue":return Journey.t("Returning to shore")
	return ""

static func destinations(state:Dictionary,p:Dictionary)->Array:
	var found:=[]
	if state.get("explored",[]).is_empty():return found
	var at:=Journey.tile_of(p.location)
	for group:String in ["cities","landmarks"]:
		for item:Dictionary in state.get(group,[]):
			var tile:=Journey.tile_of(item)
			if tile==at or not state.explored[0].has("%d:%d"%[tile.x,tile.y]):continue
			var ruins:=group=="landmarks"
			if ruins:
				if item.get("kind")!="ruins" or item.get("claimedBy")!=null:continue
			elif item.get("besieged",false) or not Journey.Diplomacy.merchant_access(state,0,item):continue
			found.append({"c":tile.x,"r":tile.y,"title":Journey.t("Ruins") if ruins else str(item.name),
				"ruins":ruins,"distance":at.distance_squared_to(tile)})
	found.sort_custom(func(a,b):return a.distance<b.distance)
	return found

static func routes(host:Node,p:Dictionary,to:Dictionary)->Array:
	var target:={"c":to.c,"r":to.r}
	var path:=Passage.overland(host.game,p,target,0,host.grid,host.merchant_land_path)
	if not path.is_empty():return [path]
	return Passage.options(host.game,p,target,0,host.grid,host.ensure_sea_distances(),host.merchant_land_path)

static func depart(session:Node,quote:Dictionary)->String:
	var host:Node=session.host
	var p:Dictionary=session.p
	var w:Node=session.w
	if w.airborne or not w.ladder_route.is_empty():return Journey.t("Stand on solid ground to travel.")
	if not is_same(host.game.get("playerHero"),p) or not session.book.visible:return ""
	session.checkpoint()
	# Only book a fresh itinerary for the same destination, ports, vessel
	# and price the player confirmed, even if an old UI callback survived.
	for dst:Dictionary in destinations(host.game,p):
		if Journey.tile_of(dst)!=Journey.tile_of(quote.get("goal",{})):continue
		for option:Dictionary in routes(host,p,dst):
			if not ["kind","ship","fromId","toId","origin","destination","fare"].all(func(k):return quote.get(k)==option.get(k)):continue
			if not Passage.book(host.game,p,option):break
			p.passage.title=dst.title
			w.exit_walking()
			if host.detail_mode:host.toggle_detail()
			var text:=status(p)
			Journey.note(p,float(host.game.time),text)
			host.update_status(text,false)
			return ""
	return Journey.t("This route is no longer available. Check the fare and ports.")

static func show_ticket(host:Node)->void:
	var p:Dictionary=host.game.playerHero
	var t:Dictionary=p.passage
	if host.game_hud.has_node("HeroJourney"):return
	var window:=ConfirmationDialog.new()
	window.name="HeroJourney"
	window.title=Journey.t("Journey")+"  ·  "+str(p.name)
	preload("res://scripts/ui_theme.gd").style_dialog(window,Journey.t("Cancel journey"))
	window.cancel_button_text=Journey.t("Close")
	window.confirmed.connect(func():
		if not is_same(host.game.get("playerHero"),p) or not is_same(p.get("passage"),t):return
		if Passage.cancel(host.game,p):
			host.update_status(Journey.note(p,float(host.game.time),Journey.t("Journey cancelled.")),false))
	window.visibility_changed.connect(func():
		if not window.visible:window.queue_free())
	host.game_hud.add_child(window)
	refresh(window,p)
	window.popup_centered(Vector2i(488,208))

static func refresh(window:ConfirmationDialog,p:Dictionary)->void:
	var t:Dictionary=p.passage
	var target:Dictionary=t.origin if t.get("returning",false) else t.goal
	var text:=status(p)+"   ·   (%d, %d)"%[target.c,target.r]
	if t.phase!="rescue" and (t.phase!="wait" or int(t.ship)>=0):
		var seconds:=ceili(float(t.get("eta",0.)))
		text+="\n"+Journey.t("About %d min %02d s")%[floori(seconds/60.),seconds%60]
	if int(t.get("fare",0))>0:text+="\n"+Journey.t("Fare  ·  %d gold")%t.fare
	if window.dialog_text!=text:window.dialog_text=text
	window.get_ok_button().disabled=t.phase not in ["walk","wait"]

static func advance(host:Node,dt:float)->void:
	var p:Dictionary=host.game.playerHero
	var t:Dictionary=p.passage
	var tile:=Journey.tile_of(p.location)
	var old:=int(host.game.get("visionRevision",0))
	var result:=Passage.tick(host.game,p,host.grid,host.ensure_sea_distances(),dt)
	if int(host.game.get("visionRevision",0))!=old:host.refresh_fog()
	var now:=float(host.game.time)
	if tile!=Journey.tile_of(p.location) and not aboard(host.game,p):Journey.observe(p,Journey.tile_of(p.location),"",now)
	var window:=host.game_hud.get_node_or_null("HeroJourney") as ConfirmationDialog
	if result in ["arrived","failed"]:
		if window!=null:window.hide()
		var line:=Journey.t("Arrived at %s. Press H to continue.")%t.get("title","") if result=="arrived" else Journey.t("Journey interrupted. Press H to resume on land.")
		host.update_status(Journey.note(p,now,line),false)
	elif window!=null:refresh(window,p)
