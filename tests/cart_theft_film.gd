extends SceneTree
## Films the goblin cart theft and a hero's recovery on the world map of a saved game.
## The ambush is started by hand (in play it happens at night), the rest runs on
## its own. Saves numbered frames and stills at each change of the theft.
##   xvfb-run godot --path . --rendering-driver opengl3 --resolution 1280x720 \
##     -s tests/cart_theft_film.gd -- <save.json> <output folder>
const Thefts=preload("res://scripts/cart_thefts.gd")
const Mythic=preload("res://scripts/mythic_rules.gd")

var scene
var out:=""
var frame_no:=0
var caption:Label

func _initialize() -> void:call_deferred("run")

func cell(c: int,r: int) -> Dictionary:
	var cols:int=int(scene.Grid.COLS);var rows:int=int(scene.Grid.ROWS)
	var i:int=r*cols+c
	if c<0 or r<0 or c>=cols or r>=rows or i>=scene.grid.size():return {}
	return scene.grid[i]

func walkable(c: int,r: int) -> bool:
	var tile:=cell(c,r)
	return not tile.is_empty() and Mythic.Geo.traversable(tile)

func land_path(a: Dictionary,b: Dictionary) -> Array:
	var path: Variant=scene.merchant_land_path(a,b,0)
	return path if path is Array else []

## A goblin village with a road tile 2–3 steps away, a start tile two steps
## before it, a player town the cart can reach and a place for the hero.
func pick_setting() -> Dictionary:
	var towns: Array=scene.game.cities.filter(func(t):return int(t.team)==0 and t.get("districtOf")==null)
	for site: Dictionary in scene.game.mythicWorld.sites:
		if site.kind!="goblin" or not Mythic.alive(site):continue
		for town: Dictionary in towns:
			for radius in [2,3]:
				for dz in range(-radius,radius+1):
					for dx in range(-radius,radius+1):
						if maxi(absi(dx),absi(dz))!=radius:continue
						var spot:={"c":int(site.c)+dx,"r":int(site.r)+dz}
						if not walkable(spot.c,spot.r):continue
						var goblin_walk:=Mythic.route(scene.grid,site,spot)
						if goblin_walk.is_empty() or goblin_walk.size()>3:continue
						var onward:=land_path(spot,town)
						if onward.is_empty() or onward.size()>30:continue
						# Start two steps back, away from the town.
						var start:={"c":spot.c-signi(onward[0].c-spot.c)*2,"r":spot.r-signi(onward[0].r-spot.r)*2}
						if not walkable(start.c,start.r):continue
						var lead:=land_path(start,spot)
						if lead.size()!=2:continue
						for hdz in range(-5,6):
							for hdx in range(-5,6):
								var hero_at:={"c":int(site.c)+hdx,"r":int(site.r)+hdz}
								if Vector2(hdx,hdz).length()<3.5 or Vector2(hdx,hdz).length()>5.0:continue
								if Thefts.steps(hero_at,spot)>5 or not walkable(hero_at.c,hero_at.r):continue
								var to_lair:=land_path(hero_at,site)
								if to_lair.is_empty() or to_lair.size()>6:continue
								return {"site":site,"spot":spot,"start":start,"town":town,"path":lead+onward,"hero":hero_at}
	return {}

func shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s.png" % [out,name])
	print("STILL ",name)

func film_frame() -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_jpg("%s/frames/f%05d.jpg" % [out,frame_no],.9)
	frame_no+=1

func status_text(item: Dictionary,hero: Dictionary,raid: Dictionary) -> String:
	var clock:=fposmod(8.0+float(scene.game.time)/60.0,24.0)
	var time:="%02d:%02d" % [floori(clock),floori(fposmod(clock*60.0,60.0))]
	if item.is_empty():
		if raid.is_empty():return "%s · Goblin läheb varitsema" % time
		return "%s · Goblin ootab kaubateel vankrit" % time
	var goods:=""
	for key in item.goods:goods+="%s %d " % [key,int(item.goods[key])]
	match str(item.status):
		"fleeing":return "%s · Goblin varastas vankrist: %s· põgeneb peidikusse" % [time,goods]
		"hidden":
			if int(item.hero)>=0:return "%s · %s läheb peidikusse / ootab, kuni goblinid magavad" % [time,str(hero.name)]
			return "%s · Saak on peidikus · kaupmees otsib kangelast" % time
		"carried":return "%s · %s tõi kauba välja ja viib vankrile tagasi" % [time,str(hero.name)]
		"returned":return "%s · Kaup tagastati omanikule (%s)" % [time,str(item.get("by",""))]
		"lost":return "%s · Kaup jäi kaotsi" % time
	return time

func run() -> void:
	var args:=OS.get_cmdline_user_args()
	out=args[1]
	DirAccess.make_dir_recursive_absolute(out+"/frames")
	scene=load("res://main.tscn").instantiate();root.add_child(scene);current_scene=scene
	await process_frame
	scene.load_partial(args[0])
	while scene.generation_thread!=null or not scene.pending_load.is_empty():await process_frame
	for f in 20:await process_frame
	scene.game_hud.game_menu.close_menu()
	scene.set_process(false);scene.paused=false
	scene.reveal_all=true
	var setting:=pick_setting()
	if setting.is_empty():print("PROBLEEM sobivat kohta ei leitud");quit(1);return
	var site: Dictionary=setting.site;var town: Dictionary=setting.town
	print("SETTING goblin ",site.id," at ",site.c,",",site.r," spot ",setting.spot," town ",town.name," hero at ",setting.hero)
	var game: Dictionary=scene.game
	for raid: Dictionary in game.mythicWorld.raids.duplicate():
		if int(raid.site)==int(site.id):game.mythicWorld.raids.erase(raid)
	site.phase="idle"
	# A merchant cart with wine for the player's town.
	var path: Array=setting.path
	var id:=int(game.get("nextShipment",1))+9000
	var stop:={"id":"city:"+str(int(town.id)),"cityId":town.id,"team":town.team,"c":town.c,"r":town.r,"port":false,"restSeconds":0.0,"tariff":0.0}
	var cart:={"id":id,"merchantV87":true,"homeCity":town.id,"team":0,"from":town.id,"to":town.id,"c":setting.start.c,"r":setting.start.r,
		"goods":{"wine":12.0},"unitPrices":{"wine":3.5},"purchaseGold":0.0,"legs":[{"mode":"road","path":path.duplicate(true),"stop":stop}],"leg":0,
		"path":path.duplicate(true),"mode":"road","rangeLeft":99,"startedAt":game.time,"travelClock":0.0,"fees":[],"status":"On the way","shiftSteps":0,"visitPaid":true}
	game.shipments.append(cart)
	# One free hero nearby; the other stays at home.
	var heroes: Array=game.get("roamingHeroesV1",{}).get("heroes",[])
	if heroes.is_empty():print("PROBLEEM kangelast pole");quit(1);return
	var hero: Dictionary=heroes[0]
	for key in ["questId","raid","recoverId","party","city","onward"]:hero.erase(key)
	hero.phase="roam";hero.path=[];hero.progress=0.0;hero.ready=float(game.time);hero.c=setting.hero.c;hero.r=setting.hero.r
	for other: Dictionary in heroes.slice(1):other.ready=float(game.time)+99999.0
	# The ambush itself, from a state that holds only this cart.
	var plan:=Thefts.plan_ambush({"shipments":[cart],"mythicWorld":game.mythicWorld},site,float(game.time),14.0,func(a,b):return Mythic.route(scene.grid,a,b))
	if plan.is_empty():print("PROBLEEM goblin ei leia varitsuskohta");quit(1);return
	var raid:={"id":"%s-%d"%[site.id,int(game.time)],"site":site.id,"kind":"goblin","c":site.c,"r":site.r,"fromC":site.c,"fromR":site.r,"path":[],"travel":0.0,"stepTime":14.0,"phase":"outbound","target":-1,"team":0,"cargo":{},"variant":site.members[0].variant,"started":game.time}
	for i in site.members.size():
		if float(site.members[i].hp)>0:raid.member=i;raid.variant=site.members[i].variant;break
	Thefts.ambush_raid(raid,plan,float(game.time))
	game.mythicWorld.raids.append(raid)
	print("AMBUSH at ",plan.spot," cart eta step ",Thefts.cart_eta(cart,0))
	# Camera over the scene.
	scene.game_hud.visible=false
	var layer:=CanvasLayer.new();root.add_child(layer)
	caption=Label.new();caption.position=Vector2(24,20);caption.add_theme_font_size_override("font_size",30)
	caption.add_theme_color_override("font_color",Color("fff2c8"));caption.add_theme_color_override("font_outline_color",Color.BLACK)
	caption.add_theme_constant_override("outline_size",8);layer.add_child(caption)
	var centre:=Vector2((float(site.c)+float(setting.spot.c)+float(setting.hero.c))/3.0,(float(site.r)+float(setting.spot.r)+float(setting.hero.r))/3.0)
	scene.camera_target=scene.cell_position(Vector2i(roundi(centre.x),roundi(centre.y)))
	scene.zoom=16.0
	for f in 30:scene._process(1.0/30.0);scene.update_camera();await process_frame
	var last_status:="start"
	var seconds:=0.0
	var dt:=0.5
	var stills:=0
	while seconds<1500.0:
		for k in 4:
			scene._process(dt);seconds+=dt
		scene.update_camera()
		var item: Dictionary={}
		for row: Dictionary in Thefts.incidents(game):
			if str(row.get("cart",""))==str(id):item=row
		var live_raid:=Thefts.raid_for(game,str(raid.id))
		var state_key:=str(item.get("status","")) if not item.is_empty() else str(live_raid.get("phase","gone"))
		caption.text=status_text(item,hero,live_raid)
		await process_frame
		await film_frame()
		if state_key!=last_status:
			last_status=state_key;stills+=1
			print("EVENT t=%.0f %s | hero %s at %d,%d phase %s" % [seconds,caption.text,hero.name,int(hero.c),int(hero.r),str(hero.phase)])
			await shot("%02d_%s" % [stills,state_key])
		if not item.is_empty() and item.status in ["returned","lost"]:
			for k in 20:scene._process(dt);await process_frame;await film_frame()
			break
	print("FRAMES ",frame_no," SECONDS ",seconds)
	var final_item: Dictionary={}
	for row: Dictionary in Thefts.incidents(game):
		if str(row.get("cart",""))==str(id):final_item=row
	print("RESULT ",JSON.stringify(final_item))
	quit()
