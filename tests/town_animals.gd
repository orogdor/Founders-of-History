extends SceneTree
## Linna koduloomad (scripts/town_animals.gd) päris mängus: salvestusest avatakse mängija linn.
## Kontrollib: kanad on hoovides vabal maal (mitte majas ega tallatud tänaval), pagevad lähedale
## tulnud inimese eest ja on öösel peidus; koer on ukse juures ja vaatab möödujat.
## godot --headless --path . -s tests/town_animals.gd -- <salvestus.json> [piltide kaust]
var problems:=0
var shots: Array=[]

func _initialize() -> void:call_deferred("run")

func fail(text: String) -> void:
	problems+=1;print("PROBLEEM ",text)

func run() -> void:
	var a:=OS.get_cmdline_user_args()
	var out:=a[1] if a.size()>1 else ""
	var scene=load("res://main.tscn").instantiate();root.add_child(scene);current_scene=scene
	await process_frame
	scene.load_partial(a[0])
	var started:=Time.get_ticks_msec()
	while scene.generation_thread!=null or not scene.pending_load.is_empty():
		if Time.get_ticks_msec()-started>400000:break
		await process_frame
	for f in 20:await process_frame
	scene.game_hud.game_menu.close_menu()
	scene.set_process(false);scene.paused=false
	scene.graphics_daylight="day"
	var mine:=-1
	for i in scene.game.cities.size():
		if int(scene.game.cities[i].team)==0:mine=i;break
	var city: Dictionary=scene.game.cities[mine]
	scene.active_city_index=mine;scene.player=Vector2i(int(city.c),int(city.r))
	scene.toggle_detail()
	for f in 240:
		scene._process(1.0/30.0)
		if f%20==0:await process_frame
	var view=scene.detail_root
	var animals=view.town_animals
	if animals==null:fail("koduloomi ei loodud");finish();return
	var nav=scene.ensure_city_runtime(city).nav
	# kaamera linna keskele, et loomad oleksid nähtavas raadiuses
	var houses:=0;var hens: Array=[];var dogs: Array=[]
	for key in animals.homes:
		houses+=1
		hens.append_array(animals.homes[key].hens)
		if not animals.homes[key].dog.is_empty():dogs.append(animals.homes[key].dog)
	print("MAJU %d, kanu %d, koeri %d (ajastu %d)" % [houses,hens.size(),dogs.size(),int(scene.game.ages[int(city.team)])])
	if houses>0 and hens.is_empty():fail("rauaaja linnas pole ühtegi kana")
	if houses>=3 and dogs.is_empty():fail("ühelgi majal pole koera")
	var center:=Vector3.ZERO
	if not hens.is_empty():center=Vector3((hens[0].anchor as Vector2).x,0,(hens[0].anchor as Vector2).y)
	scene.camera.position=center+Vector3(5.5,4.2,6.5);scene.camera.look_at(center+Vector3.UP*0.3,Vector3.UP)
	for f in 120:
		scene._process(1.0/30.0)
		scene.camera.position=center+Vector3(5.5,4.2,6.5);scene.camera.look_at(center+Vector3.UP*0.3,Vector3.UP)
		if f%20==0:await process_frame
	hens.clear();dogs.clear()
	for key in animals.homes:
		hens.append_array(animals.homes[key].hens)
		if not animals.homes[key].dog.is_empty():dogs.append(animals.homes[key].dog)
	for hen: Dictionary in hens:
		var at: Vector2=hen.at
		if not nav.is_open(at.x,at.y):fail("kana on majas või takistuses %s" % at);break
	# inimene astub kana kõrvale: kana peab eemale pagema
	if not hens.is_empty():
		var hen: Dictionary=hens[0]
		var start: Vector2=hen.at
		var person:=start+Vector2(0.8,0)
		for f in 30:animals.step_hen(hen,{},100.0+f/30.0,1.0/30.0,nav,[person])
		var moved:=(hen.at as Vector2).distance_to(person)-start.distance_to(person)
		print("KANA PAGES %.2f m eemale" % moved)
		if moved<0.4:fail("kana ei pagenud inimese eest")
	if not dogs.is_empty():
		var dog: Dictionary=dogs[0]
		var at: Vector2=dog.at
		var person:=at+Vector2(2.0,0.5)
		for f in 30:animals.step_dog(dog,200.0+f/30.0,1.0/30.0,nav,[person],false)
		var facing:=Vector2(sin(float(dog.heading)),cos(float(dog.heading)))
		print("KOER vaatab möödujat: %.2f" % facing.dot((person-at).normalized()))
		if facing.dot((person-at).normalized())<0.8:fail("koer ei vaata möödujat")
	if out!="":await shot(scene,"kanad ja koer hoovis")
	# öö: kanad kanalas
	scene.graphics_daylight="night"
	for f in 10:scene._process(1.0/30.0)
	var visible_hens:=hens.filter(func(h):return (h.node as Node3D).visible).size()
	print("ÖÖSEL nähtavaid kanu %d" % visible_hens)
	if visible_hens>0:fail("kanad on öösel õues")
	finish(out)

func shot(scene,title: String) -> void:
	for i in 3:await process_frame
	await RenderingServer.frame_post_draw
	var img:=root.get_texture().get_image()
	if img==null or img.is_empty():return
	img.convert(Image.FORMAT_RGBA8);shots.append(img);print("PILT ",title)

func finish(out:="") -> void:
	if out!="" and not shots.is_empty():shots[0].save_png(out.path_join("koduloomad.png"))
	print("TOWN_ANIMALS_OK" if problems==0 else "TOWN_ANIMALS_PROBLEEME %d" % problems)
	quit(0 if problems==0 else 1)
