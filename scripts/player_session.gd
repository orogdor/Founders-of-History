extends Node
## Owns the live hero input and view. The serializable character stays in the
## campaign when the player returns to strategy, opens a different tile or saves.
const Journey=preload("res://scripts/player_journey.gd")
const Travel=preload("res://scripts/player_travel.gd")
const Merchants=preload("res://scripts/hero_outfitters.gd")
const MapMarker=preload("res://scripts/player_map.gd")
const Discoveries=preload("res://scripts/world_discoveries.gd")
const Drops=preload("res://scripts/player_drops.gd")
const Field=preload("res://scripts/player_field.gd")
const Kit=preload("res://scripts/player_kit.gd")
const Arms=preload("res://scripts/player_arms.gd")
const Combat=preload("res://scripts/player_combat.gd")
const Hud=preload("res://scripts/player_hud.gd")
const Book=preload("res://scripts/player_book.gd")
const Sound=preload("res://scripts/player_sound.gd")
var w:Node
var host:Node
var p:Dictionary={}
var stats:Dictionary={}
var foe:Dictionary={}
var service:Dictionary={}
var supply:Dictionary={}
var loose:Dictionary={}
var sacks:=Drops.new()
var town:Dictionary={}
var goal:Dictionary={}
var fight:Dictionary={}
var arms:Node3D
var hud:Control
var book:Control
var sounds:Node
var game_time:=0.
var combat:=Combat.new()
var aiming:=false
var guard:=false
var dodge_request:=false
var dodge_vector:=Vector2.ZERO
var next_scan:=0.
var next_target:=0.
var next_step:=0.
var signature:=""
var third_signature:=""
var location_key:=0
var live:=false
var skill_active:=false

func setup(walker:Node)->void:
	w=walker
	host=w.host
	hud=Hud.new()
	w.bar.add_child(hud)
	hud.setup(self)
	book=Book.new()
	w.bar.add_child(book)
	book.setup(self)
	sounds=Sound.new()
	add_child(sounds)

func open()->void:
	if host.battle_view!=null or host.menu_open or host.generation_thread!=null or host.game.get("winner")!=null:return
	if host.game.get("playerHero",{}).has("passage"):
		Travel.show_ticket(host)
		return
	var home:=Journey.capital(host.game)
	if not host.city_created or home.is_empty():
		host.update_status(tr("Found a capital before setting out as a hero.","player_hero"),false)
		return
	if is_instance_valid(host.house_designer_layer):return
	host.aside.drain()
	host.cancel_build_placement()
	if is_instance_valid(host.town_tool):host.town_tool.cancel()
	host.game_hud.dock_menu.close_menu()
	host.dragging=false
	host.drag_button=0
	p=Journey.enter(host.game)
	# A creation preview is temporary. Cancelling it must not place a unit,
	# grant sight or lock in the age of the starting equipment.
	if p.calling.is_empty():host.game.erase("playerHero")
	Journey.auto_bind(p)
	var to:=Journey.destination(host.game,p)
	var here:Dictionary={}
	if open_tile(to):
		here=Field.spawn(w,p,Journey.hall_of(Journey.at_tile(host.game,to)))
	# A pier can disappear or the original ground can be redeveloped.
	# A last-resort return never changes the checkpoint on a failed spawn.
	var rescued:=false
	if here.is_empty() and not p.location.is_empty():
		to=Journey.tile_of(home)
		if open_tile(to):
			here=Field.spawn(w,{},Journey.hall_of(home))
			rescued=not here.is_empty()
	if here.is_empty():
		host.update_status(tr("The ground is blocked. Clear space near the town hall.","player_hero"),false)
		return
	p.erase("localWalk")
	w.tile=to
	w.pos=here.foot
	w.yaw=here.yaw
	w.pitch=here.pitch
	w.placed=true
	w.cancel_placing()
	live=true
	location_key=0
	combat.reset()
	next_step=0.
	w.enter()
	game_time=float(host.game.time)
	reset_area()
	refresh_gear()
	if is_instance_valid(w.training_dummy) and p.calling.is_empty():
		var delta:Vector3=w.training_dummy.position+Vector3.UP*1.76-w.host.camera.position
		w.yaw=atan2(-delta.x,-delta.z)
		w.pitch=atan2(delta.y,Vector2(delta.x,delta.z).length())
		w.apply_camera()
	checkpoint()
	scan()
	hud.show()
	if p.hp<=0:show_book("defeat")
	elif p.calling.is_empty():show_book("create")
	elif rescued:toast(tr("The old path is blocked. You returned to the capital.","player_hero"))
	else:toast(tr("Welcome back, %s.","player_hero")%p.name)

func open_tile(to:Vector2i)->bool:
	if host.detail_mode and w.current_tile()!=to:host.toggle_detail()
	if not host.detail_mode:
		if not p.calling.is_empty():MapMarker.reveal(host,to)
		host.selected=to
		host.open_selected_tile()
	return host.detail_mode and is_instance_valid(host.detail_root) and w.current_tile()==to

func forget()->void:
	if w.active:w.exit_walking()
	clear_dummy()
	combat.reset()
	w.placed=false
	w.model.hide()
	w.water_navigation=null
	w.water_root_id=0
	town={}
	p={}
	stats={}
	signature=""
	third_signature=""
	if is_instance_valid(arms):
		arms.queue_free()
		arms=null

func close()->void:
	if not live:return
	checkpoint()
	live=false
	combat.reset()
	book.dismiss()
	hud.hide()
	if is_instance_valid(arms):arms.hide()
	clear_dummy()
	fight={}
	foe={}
	goal={}
	service={}
	supply={}
	town={}
	reset_input()
	# Don't leave a figure standing upright at the old location after defeat.
	if p.hp<=0 or p.calling.is_empty() or p.has("passage"):w.placed=false
	else:refresh_body()

func clear_dummy()->void:
	sacks.clear()
	loose={}
	if is_instance_valid(arms):arms.clear_effects()
	if is_instance_valid(w.training_dummy):
		w.training_dummy.hide()
		w.training_dummy.queue_free()
	w.training_dummy=null

func reset_area()->void:
	location_key=host.detail_root.get_instance_id()
	clear_dummy()
	town=Journey.at_tile(host.game,w.tile)
	if not town.is_empty() and Journey.tile_of(Journey.capital(host.game))==w.tile:
		w.training_dummy=Field.make_stand(w,Journey.hall_of(town),int(p.age))
	next_scan=0.
	next_target=0.
	foe={}
	service={}
	supply={}
	goal={}

func checkpoint()->void:
	if not live or p.hp<=0 or p.calling.is_empty() or p.has("passage"):return
	var foot:Vector3=w.pos if w.ladder_route.is_empty() else w.ladder_route[0]
	Journey.save_place(p,w.tile,foot,w.yaw,w.pitch)

func refresh_gear()->void:
	stats=Journey.effective(p,game_time)
	skill_active=game_time<float(p.get("powerUntil",0.))
	var id:="%d/%s/%s/%s/%s/%s"%[int(p.age),stats.weapon,stats.shieldId,stats.head,stats.body,stats.feet]
	if not is_instance_valid(arms):
		arms=Arms.new()
		host.camera.add_child(arms)
		signature=""
	signature=id+"/"+str(int(p.gear.shield))
	arms.sync(p,stats,int(p.age))
	arms.visible=live and not book.visible
	hud.queue_redraw()

func refresh_body()->void:
	if not is_instance_valid(arms) or signature==third_signature:return
	var body:Node3D=arms.third_person(p,stats,int(p.age))
	if body==null:return
	w.model.hide()
	w.model.queue_free()
	w.model=body
	w.add_child(body)
	w.motion=preload("res://scripts/human_motion.gd").new()
	third_signature=signature

# Both mouse events can arrive before the next simulation tick. Resolve
# a released guard now so a fast parry followed by a strike still lands.
func release_guard()->void:
	aiming=false
	guard=false
	combat.held=false
	fight.erase("guarding")

func reset_input()->void:
	release_guard()
	dodge_request=false
	dodge_vector=Vector2.ZERO
	w.velocity=Vector3.ZERO
	w.moving=false

func show_book(page:String)->void:
	# A sprint can cross an entire threshold between two proximity scans.
	# Snapshot the service now, as the book pauses the simulation.
	if page not in ["create","defeat"]:
		checkpoint()
		town=Journey.at_tile(host.game,w.tile)
		service=nearby_service()
	reset_input()
	if is_instance_valid(arms):arms.hide()
	hud.hide()
	w.tower_ladder_button.hide()
	w.notice.hide()
	w.alarm.hide()
	Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
	book.open(page)

func dismiss_book()->void:
	if p.calling.is_empty() or p.hp<=0:
		w.exit_walking()
		return
	book.dismiss()
	hud.show()
	next_scan=0.
	next_target=0.
	reset_input()
	refresh_gear()
	Input.mouse_mode=Input.MOUSE_MODE_CAPTURED

func toast(line:String)->void:
	if line.is_empty():return
	if book.visible:book.message(line)
	else:hud.toast(line)

func paused()->bool:
	return host.paused or host.simulation_paused or host.menu_open or host.game.get("winner")!=null

func key(code:Key)->void:
	if book.visible:
		book.key(code)
		return
	match code:
		KEY_P:host.toggle_simulation_pause()
		KEY_I:show_book("pack")
		KEY_C:show_book("character")
		KEY_K:show_book("craft")
		KEY_J:show_book("journal")
		KEY_T:show_book("travel")
		KEY_F1:show_book("help")
		KEY_TAB:
			var marks:=["story","home","hunt","hostile","forage","ruins","off"]
			if not p.delivery.is_empty():marks.insert(1,"work")
			if not p.get("finds",[]).is_empty():marks.insert(1,"gear")
			p.tracking=marks[(marks.find(p.tracking)+1)%marks.size()]
			toast(tr("Compass","player_hero")+"   ·   "+tracking_name())
			next_scan=0.
	if paused() or book.visible or p.hp<=0 or not w.ladder_route.is_empty():return
	match code:
		KEY_E:
			if w.use_tower_ladder():return
			scan()
			if not service.is_empty():show_book("town")
			elif not loose.is_empty() or not supply.is_empty():gather()
			else:toast(tr("Approach a doorway, stair or resource.","player_hero"))
		KEY_F:gather()
		KEY_SPACE:
			if not w.airborne and p.stamina>=8:
				p.stamina-=8.
				Combat.record(p).rest=game_time+Combat.RESPITE
				w.vertical_speed=1.66*3.1
				w.airborne=true
		KEY_Q:
			if not w.airborne:dodge_request=true
		KEY_R:
			var ready:=float(p.get("powerReady",0.))<=game_time
			toast(Journey.invoke(p,game_time))
			if ready:
				sounds.play("skill")
				refresh_gear()
		KEY_1,KEY_2,KEY_3,KEY_4:
			var st:=Journey.shortcut(p,code-KEY_1+1)
			if st.is_empty():toast(tr("No item in this slot. Assign one in the pack.","player_hero"))
			elif not Kit.is_equipped(p,st.uid):toast(command("use",st.uid))

func mouse(index:MouseButton,pressed:bool)->void:
	if book.visible:return
	if pressed and Input.mouse_mode!=Input.MOUSE_MODE_CAPTURED:
		Input.mouse_mode=Input.MOUSE_MODE_CAPTURED
		return
	weapon_input(index,pressed)

func weapon_input(index:MouseButton,pressed:bool)->void:
	if book.visible:return
	if not pressed:
		if index==MOUSE_BUTTON_RIGHT:release_guard()
		return
	if paused() or p.hp<=0 or not w.ladder_route.is_empty():return
	if index==MOUSE_BUTTON_LEFT:attack()
	if index==MOUSE_BUTTON_RIGHT:
		aiming=stats.ranged
		guard=not aiming

func gather()->void:
	var pickup:=Drops.recover(p,w.tile,w.pos,game_time)
	var old_stamina:=float(p.stamina)
	var level:=int(p.level)
	var line:=pickup if pickup!="" else Journey.gather(host.game,p,w.tile,foot(),host.detail_root)
	if old_stamina!=float(p.stamina) or not pickup.is_empty():
		Combat.record(p).rest=game_time+Combat.RESPITE
		arms.use_item()
		sounds.play("gather")
	if int(p.level)>level:
		sounds.play("level")
		line+="  "+tr("Level %d! Spend a point with C.","player_hero")%p.level
	toast(line)
	refresh_gear()
	next_scan=0.

func attack()->void:
	var previous_level:=int(p.level)
	var result:Dictionary=combat.attack(w,p,stats)
	if result.get("performed",false):
		arms.strike(result)
		sounds.play(stats.style)
		hud.strike(result)
		if result.get("hit",false):
			sounds.play("impact")
			if is_instance_valid(w.training_dummy) and result.has("position"):
				var strike_pos:Vector3=result.position
				var diff:Vector3=w.training_dummy.global_position-strike_pos
				if Vector2(diff.x,diff.z).length()<1.2:
					Field.recoil(w.training_dummy,result.get("kill","")=="practice")
	var message:=str(result.get("message",""))
	var kind:=str(result.get("kill",""))
	if not kind.is_empty():
		var progress:=Journey.did_kill(p,kind,game_time)
		if not progress.is_empty():message+="  "+progress
		next_scan=0.
	if int(p.level)>previous_level:
		message+="  "+tr("Level %d! Spend a point with C.","player_hero")%p.level
		sounds.play("level")
	toast(message)
	refresh_gear()
	next_target=0.

func can_store()->bool:
	return service.get("site","")=="hall" and w.tile==Journey.tile_of(Journey.capital(host.game))

func can_forge(id:String)->bool:
	return Merchants.can_craft_at(id,service.get("site",""))

func command(action:String,arg:Variant=null)->String:
	if not live or host.game.get("winner")!=null:return ""
	var line:=""
	if action=="revive" and p.hp<=0:
		if Journey.capital(host.game).is_empty():return tr("Your realm needs a capital.","player_hero")
		# Close with zero HP, otherwise the exit checkpoint overwrites the
		# cleared home destination with the place of defeat.
		w.exit_walking()
		line=Journey.revive(p,game_time)
		open()
		toast(line)
		return ""
	if p.hp<=0:return ""
	if action=="create":
		if not p.calling.is_empty():return ""
		line=Journey.swear(p,arg.title,arg.calling,game_time)
		if p.calling.is_empty():return ""
		host.game.playerHero=p
		checkpoint()
		MapMarker.reveal(host,w.tile)
		if p.calling=="ranger":
			var bow:=Journey.shortcut(p,2)
			if not bow.is_empty() and not Kit.is_equipped(p,bow.uid):Kit.use(p,bow.uid)
		dismiss_book()
		scan()
		sounds.play("level")
		toast(line)
		return ""
	if p.calling.is_empty():return ""
	if action=="travel":return Travel.depart(self,arg)
	# Re-query permissions at point of use; opening a menu is not authorisation.
	if action in ["buy","sell","reply","contract","repair","rest","craft","survey","store","withdraw","deposit","take_gold","merge"]:
		town=Journey.at_tile(host.game,w.tile)
		service=nearby_service()
	var before_level:=int(p.level)
	match action:
		"use":
			var used_id:=str(Kit.stack(p,int(arg)).get("id",""))
			var before:=Kit.count(p,used_id)
			line=Kit.use(p,int(arg))
			if not book.visible and before>Kit.count(p,used_id):arms.use_item(used_id)
			release_guard()
		"store","withdraw","deposit","take_gold":
			if not can_store():return tr("Your chest is kept at the capital hall.","player_hero")
			match action:
				"store":line=Kit.store(p,int(arg))
				"withdraw":line=Kit.withdraw(p,int(arg),true)
				"deposit":line=Kit.deposit_gold(p,int(arg))
				"take_gold":line=Kit.withdraw_gold(p,int(arg))
		"merge":
			if not can_store() and Kit.stack(p,int(arg[0])).is_empty():return tr("Stay close to the chest.","player_hero")
			line=Kit.merge(p,int(arg[0]),int(arg[1]))
		"drop":
			if w.airborne or not w.ladder_route.is_empty():return tr("Stand on solid ground to leave an item.","player_hero")
			checkpoint()
			line=Drops.drop(p,int(arg),game_time)
		"split":line=Kit.split(p,int(arg))
		"sort":line=Kit.sort_bag(p)
		"bind":line=Journey.bind(p,int(arg[0]),int(arg[1]))
		"spend":line=Kit.spend(p,arg)
		"buy","sell":
			if not service.get("shop",false):return tr("Visit a trader or the town hall.","player_hero")
			var previous:=int(p.gold)
			line=Merchants.buy(host.game,town,p,service.site,arg) if action=="buy" else Merchants.sell(host.game,town,p,service.site,int(arg))
			if previous!=int(p.gold):p.tradeCount+=1
		"craft":
			if not can_forge(arg):return tr("Bring these materials to a suitable workshop.","player_hero")
			var n:=Kit.count(p,arg)
			line=Kit.craft(p,arg,int(p.age))
			if n<Kit.count(p,arg):p.craftCount+=1
		"repair":
			if not service.get("forge",false):return tr("Visit a smithy or the hall for repairs.","player_hero")
			line=Merchants.repair(host.game,town,p,service.site,int(arg))
		"rest":
			if not service.get("beds",false):return tr("Ask for shelter at a hall or inn.","player_hero")
			line=Journey.rest(p,town,game_time)
		"reply","contract":
			if service.get("site","")!="hall":return tr("Approach the door of a town hall.","player_hero")
			line=Journey.reply(p,town,arg,game_time) if action=="reply" else Journey.contract(p,town,arg,game_time)
		"survey":
			if service.get("site","")!="ruins":return tr("Move closer to the entrance.","player_hero")
			var target:Dictionary=service.landmark
			var result:Dictionary=host.act_on_ruins(str(target.id),arg,true)
			if result.has("error"):return tr(result.error,"player_hero")
			line=Journey.report_survey(p,target,result,game_time)
		"abandon":line=Journey.contract(p,{},"abandon",game_time)
		"track":
			p.tracking=arg
			line=tr("Compass","player_hero")+"   ·   "+tracking_name()
		_:return ""
	if int(p.level)>before_level:line+="  "+tr("Level %d! Spend a point with C.","player_hero")%p.level
	sounds.play("level" if int(p.level)>before_level else "inventory")
	refresh_gear()
	next_scan=0.
	return line

func foot()->Vector2:
	return Vector2(w.pos.x,w.pos.z)

func tracking_name()->String:
	match p.tracking:
		"work":return tr("Contract","player_hero")
		"home":return tr("Capital","player_hero")
		"hunt":return tr("Wild game","player_hero")
		"hostile":return tr("Enemy","player_hero")
		"forage":return tr("Gathering","player_hero")
		"ruins":return tr("Known ruins","player_hero")
		"gear":return tr("Dropped gear","player_hero")
		"off":return tr("Off","player_hero")
	return Journey.story_name(p)

func marker(at:Vector2,text:String)->Dictionary:
	var delta:=at-foot()
	return {"at":at,"meters":roundi(delta.length()),"title":text}

func gate_marker(there:Dictionary)->Dictionary:
	if there.is_empty():return {}
	var delta:=Journey.tile_of(there)-Vector2i(w.tile)
	var shift:=Vector2(delta)*Vector2(225.,195.)
	var door:=Journey.door(Journey.hall_of(there))
	return marker(door+shift,tr("Town hall","player_hero") if delta==Vector2i.ZERO else str(there.name))

func find_goal()->Dictionary:
	var which:String=p.tracking
	if which=="off":return {}
	if which=="work":
		var city:=Journey.issuer(host.game,p)
		if city.is_empty():return {}
		if Journey.delivery_ready(p) or p.delivery.order!="watch":return gate_marker(city)
		which="watch"
	if which=="story":
		match p.chapter:
			"oath","training":
				if is_instance_valid(w.training_dummy):
					var d:Vector3=w.training_dummy.global_position
					return marker(Vector2(d.x,d.z),tr("Practice","player_hero"))
			"expedition":which="hunt" if p.quest.get("path")=="hunt" else "forage"
			"road":
				var best:Dictionary={}
				if int(town.get("team",-1))==0:
					for b:Dictionary in town.get("economy",{}).get("buildings",[]):
						if b.type=="hall" or p.seen.has(b.type) or Journey.facility(b.type).is_empty() or not Journey.has_site(b):continue
						var next:=marker(Journey.door(b),tr(Journey.facility(b.type),"player_hero"))
						if best.is_empty() or next.meters<best.meters:best=next
				if not best.is_empty():return best
			"watch":return {}
	if which=="gear":
		var nearest:=Drops.closest(p,w.tile,w.pos,game_time,false)
		if not nearest.is_empty():
			var offset:=Vector2(Journey.tile_of(nearest)-Vector2i(w.tile))*Vector2(225.,195.)
			return marker(Journey.foot_of(nearest)+offset,Kit.title(nearest.id))
		p.tracking="story"
		which="story"
	if which=="ruins":
		var site:=Journey.nearest_ruins(host.game,w.tile)
		if site.is_empty():return {}
		var delta:=Journey.tile_of(site)-Vector2i(w.tile)
		var center:Vector2=host.detail_root.get_meta("relic_center",Vector2.ZERO) if delta==Vector2i.ZERO else Vector2(delta)*Vector2(225.,195.)
		return marker(center,tr("Ruins","player_hero"))
	if which=="forage":
		var proposal:=Journey.find_source(host.game,p,w.tile,foot(),95.,"",p.tracking=="story",host.detail_root)
		if not proposal.is_empty():return marker(proposal.at,Kit.title(proposal.id))
		return {}
	if which in ["hunt","hostile","watch"]:
		var to:Variant=combat.track(w,p,which)
		if to is Vector3:return marker(Vector2(to.x,to.z),tr("Wild game","player_hero") if which=="hunt" else tr("Danger","player_hero"))
		return {}
	var capital:=Journey.capital(host.game)
	if which!="home" and not Journey.hall_of(town).is_empty() and int(town.get("team",-1))==0:return gate_marker(town)
	return gate_marker(capital)

func nearby_service()->Dictionary:
	var root:Node=host.detail_root
	var id:=str(root.get_meta("ruin_id",""))
	if id!="":
		var site:=Discoveries.find_site(host.game,id)
		if Discoveries.adventurer_at(host.game,site,root.get_meta("relic_center",Vector2.ZERO)):
			return {"site":"ruins","name":tr("Ruins","player_hero"),"landmark":site,"forge":false,"shop":false,"beds":false}
	return Journey.counter(town,foot(),can_reach_door,host.game)

func can_reach_door(point:Vector2)->bool:
	# A counter within the interaction circle may be behind a building
	# or below a rampart. Test the approach, not the centre of its lot.
	var y:=float(host.detail_rendered_height(point.x,point.y))
	var deck:Variant=w.pier_height(point.x,point.y)
	if deck!=null:y=maxf(y,float(deck))
	if absf(y-w.pos.y)>3.4:return false
	if point.distance_squared_to(foot())<1.:return true
	return combat.sight.reaches(w.pos+Vector3.UP*1.35,Vector3(point.x,y+1.35,point.y),w)

func scan()->void:
	town=Journey.at_tile(host.game,w.tile)
	service=nearby_service()
	loose=Drops.closest(p,w.tile,w.pos,game_time,true)
	sacks.sync(host.detail_root,p,w.tile)
	supply=Journey.find_source(host.game,p,w.tile,foot(),3.8,"",false,host.detail_root) if loose.is_empty() else {}
	if not p.calling.is_empty() and not paused() and p.hp>0:
		toast(Journey.observe(p,w.tile,service.get("site",""),game_time))
	goal=find_goal()
	next_scan=.24

func update(dt:float,input:Vector2,running:bool)->void:
	if not live:return
	if host.battle_view!=null or host.game.get("winner")!=null or not host.detail_mode or not is_instance_valid(host.detail_root):
		w.exit_walking()
		return
	if location_key!=host.detail_root.get_instance_id():
		combat.reset()
		reset_area()
	if book.visible:return
	if paused():
		hud.queue_redraw()
		return
	game_time=float(host.game.time)
	var current_age:=Journey.Period.campaign_age(host.game,0)
	if skill_active!=(game_time<float(p.get("powerUntil",0.))) or current_age!=int(p.age):
		p.age=current_age
		refresh_gear()
	if not w.ladder_route.is_empty():release_guard()
	next_scan-=dt
	next_target-=dt
	running=running and input.length_squared()>.01 and p.stamina>2. and not (guard or aiming or w.airborne)
	fight=combat.update(w,p,stats,dt,guard,dodge_request,running)
	running=bool(fight.get("sprinting",running))
	dodge_request=false
	var dodging:bool=fight.get("dodging",false)
	if fight.get("rolled",false):
		if stats.feet!="" and int(p.gear.feet)==0:refresh_gear()
		dodge_vector=input.normalized() if not input.is_zero_approx() else Vector2.DOWN
		sounds.play("dodge")
	if fight.get("hurt",0)>0 or fight.get("blocked",false):
		hud.hurt(fight)
		arms.hurt(fight.get("blocked",false) or fight.get("parried",false))
		sounds.play("parry" if fight.get("blocked",false) else "hurt")
		refresh_gear()
	if not str(fight.get("message","")).is_empty():toast(fight.message)
	if p.hp<=0:
		p.hp=0.
		show_book("defeat")
		return
	# Movement is swept in short chunks so a slower render frame cannot turn
	# a forward roll into a pass through a door, wall or tree.
	var speed:=float(stats.speed)
	if dodging:
		input=dodge_vector
		running=true
		speed=1.28
	elif fight.get("guarding",false) or aiming:speed*=.52
	var step_left:=minf(dt,.20)
	while step_left>.00001:
		var step_time:=minf(step_left,.026)
		w.step(step_time,input,running,speed)
		step_left-=step_time
		if not w.active:return
		if location_key!=host.detail_root.get_instance_id():
			combat.reset()
			reset_area()
			break
	checkpoint()
	var stride:=clampf(w.velocity.length()/4.,0.,1.5) if not w.airborne else 0.
	if stride>.35:
		next_step-=dt
		if next_step<=0.:
			sounds.play("step")
			next_step=.29 if running else .47
	host.camera.fov=lerpf(host.camera.fov,52. if aiming else 68.,1.-exp(-dt*12.))
	arms.visible=w.ladder_route.is_empty()
	arms.movement_pose(dt,input,w.yaw,w.airborne,w.vertical_speed,fight.get("rolled",false),combat.DODGE_TIME)
	arms.animate(dt,stride,fight.get("guarding",false),aiming)
	if next_scan<=0.:scan()
	if next_target<=0.:
		foe=combat.target(w,p,stats)
		next_target=.075
	hud.advance(dt)
