extends "res://tests/player_campaign.gd"
## Staged field regression using a real saved world and its actual terrain.
## Use -- path/to/town.json. This moves the starting checkpoint to the
## border of a ruin square. The crossing uses ordinary movement and collision.
const Survey=preload("res://scripts/world_discoveries.gd")
const Field=preload("res://scripts/player_field.gd")
const Grid=preload("res://scripts/campaign_grid.gd")
const Campaign=preload("res://scripts/campaign_state.gd")

func border()->Dictionary:
	for site:Dictionary in host.game.landmarks:
		if site.kind!="ruins" or site.get("claimedBy")!=null or site.get("destroyedV276",false) or int(site.get("surveyStage",0))!=0:continue
		var target:=Journey.tile_of(site)
		if not Journey.at_tile(host.game,target).is_empty():continue
		if host.game.explored[0].has("%d:%d"%[target.x,target.y]):continue
		for d:Vector2i in [Vector2i.RIGHT,Vector2i.DOWN,Vector2i.LEFT,Vector2i.UP]:
			var at:=target-d
			if at.x<=0 or at.y<=0 or at.x>=Grid.COLS-1 or at.y>=Grid.ROWS-1:continue
			var a:Dictionary=host.grid[at.y*Grid.COLS+at.x]
			var b:Dictionary=host.grid[target.y*Grid.COLS+target.x]
			if not a.land or not b.land or a.get("river",false) or b.get("river",false):continue
			if not Journey.at_tile(host.game,at).is_empty():continue
			return {"from":at,"site":site,"to":target,"dir":d}
	return {}

func open_pass(d:Vector2)->bool:
	for i in 37:
		var offset:=float((i+1)/2)*(4. if i%2 else -4.)
		var point:=d*Vector2(111.,96.)+d.orthogonal()*offset
		var open:Variant=Field.on_land(walker,point)
		if open==null:continue
		var valid:=true
		for j in 15:
			var spot:=point+d*.5*j
			if Field.on_land(walker,spot)==null:
				valid=false
				break
		if valid:
			walker.pos=open
			walker.yaw=atan2(-d.x,-d.y)
			walker.apply_camera()
			return true
	return false

func run()->void:
	var args:=OS.get_cmdline_user_args()
	if args.is_empty() or not FileAccess.file_exists(args[0]):
		print("Supply a campaign with a player town and unexplored ruins.")
		quit(2)
		return
	started=Time.get_ticks_msec()
	root.size=Vector2i(1280,720)
	RenderingServer.render_loop_enabled=false
	snapshot="user://unused-%d.json"%OS.get_process_id()
	host=load("res://main.tscn").instantiate()
	root.add_child(host)
	current_scene=host
	await process_frame
	await restore(args[0])
	walker=host.fpv_walker
	var field:=border()
	if field.is_empty() or Journey.capital(host.game).is_empty():
		print("Missing field fixture.")
		await end_run(2)
		return
	var site:Dictionary=field.site
	print("EXPEDITION ",field)
	var p:=Journey.enter(host.game)
	if p.calling.is_empty():Journey.swear(p,"Koit","traveller",host.game.time)
	var d:=Vector2(field.dir)
	Campaign.reveal(host.game,0,field.from.x,field.from.y,0)
	# Exercise the saved checkpoint for an adventurer already on a journey.
	Journey.save_place(p,field.from,Vector3.ZERO,0.,0.)
	p.chapter="road"
	p.quest={"c":field.from.x,"r":field.from.y}
	p.tracking="ruins"
	key(KEY_H)
	await frames(3)
	session=walker.hero
	expect(walker.active and walker.tile==field.from,"resume at checkpoint")
	if not walker.active:
		await end_run(1)
		return
	expect(Campaign.visible_now(host.game,0,p.location) and not Campaign.visible_now(host.game,0,site),"own tile grants sight, chart alone does not")
	expect(session.goal.get("title","")=="Ruins","revealed landmark on compass")
	var passable:=open_pass(d)
	expect(passable,"a dry border")
	inspect("on border")
	if passable:
		send(KEY_W,true)
		for frame in 200:
			await process_frame
			if walker.tile==field.to or not walker.active:break
		send(KEY_W,false)
		await frames(5)
	inspect("crossed")
	expect(walker.active and walker.tile==field.to and walker.current_tile()==field.to,"continuous handover on foot")
	expect(Journey.tile_of(p.location)==field.to and Campaign.visible_now(host.game,0,site),"arrived with new vision")
	expect(p.chapter=="vow","road survey concludes")
	expect(host.detail_root.get_meta("ruin_id","")==str(site.id),"scene owns the unclaimed ruins")
	if failures>0:
		await end_run(1)
		return
	var center:Vector2=host.detail_root.get_meta("relic_center",Vector2.ZERO)
	expect(not Survey.adventurer_at(host.game,site,center),"no interaction from the border")
	session.command("survey","survey")
	expect(site.get("surveyStage",0)==0,"remote survey denied")
	# Reset on the same square to an open spot on the ring around the entrance.
	var destination:Variant=null
	for i in 32:
		destination=Field.on_land(walker,center+Vector2.from_angle(TAU*i/32.)*7.)
		if destination!=null:break
	expect(destination!=null,"walkable site")
	if destination==null:
		await end_run(1)
		return
	walker.pos=destination
	walker.velocity=Vector3.ZERO
	walker.apply_camera()
	await frames(4)
	key(KEY_E)
	await frames(1)
	expect(session.service.get("site","")=="ruins" and walker.holds_clock() and session.book.page=="town","E opens the ruin")
	if not walker.holds_clock():
		await end_run(1)
		return
	var xp:int=p.xp
	session.book.apply("survey","survey")
	expect(site.get("surveyStage",0)==1,"read the real landmark")
	session.book.apply("survey","survey")
	expect(site.get("surveyStage",0)==1,"no second step while clock stopped")
	key(KEY_ESCAPE)
	# Skip the middle of the wait without changing campaign time or rewards.
	site.surveyReadyAt=host.game.time+.25
	await frames(6)
	key(KEY_E)
	await frames(1)
	session.book.apply("survey","survey")
	expect(site.get("surveyStage",0)==2,"examine")
	session.book.apply("survey","preserve")
	expect(site.get("ruinResolution","")=="preserved" and p.xp==xp+35,"record and experience")
	session.command("survey","recover")
	expect(site.get("ruinResolution","")=="preserved" and p.xp==xp+35,"no double reward")
	verify_record()
	await end_run(1 if failures>0 else 0)
