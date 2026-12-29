extends RefCounted
## A named map marker, never an army entry. The player's character grants
## sight only on their own tile; charting an adjacent tile does not expose
## the people inside it. The game already handles fog for recently seen land.
const Campaign=preload("res://scripts/campaign_state.gd")
const Journey=preload("res://scripts/player_journey.gd")
const Arms=preload("res://scripts/player_arms.gd")
const Travel=preload("res://scripts/player_travel.gd")
const Motion=preload("res://scripts/human_motion.gd")

static func reveal(host:Node,at:Vector2i)->void:
	var old:=int(host.game.get("visionRevision",0))
	Campaign.reveal(host.game,0,at.x,at.y,1)
	if int(host.game.get("visionRevision",0))!=old:host.refresh_fog()

static func show(host:Node,visible:Dictionary)->void:
	var record:Variant=host.game.get("playerHero")
	if not record is Dictionary or record.get("calling","")=="" or float(record.get("hp",0.))<=0.:return
	var loc:Variant=record.get("location")
	if not loc is Dictionary or not loc.has("c") or not loc.has("r"):return
	var tile:=Journey.tile_of(loc)
	if tile.x<0 or tile.y<0 or tile.x>=Journey.Grid.COLS or tile.y>=Journey.Grid.ROWS:return
	if not host.game.explored[0].has("%d:%d"%[tile.x,tile.y]):return
	var stamp:=str([host.game.seed,record.get("name",""),record.get("age",0),record.get("gear",{})])
	visible.player=true
	var icon:Node3D=host.hero_markers.get("player")
	if is_instance_valid(icon) and icon.get_meta("look","")!=stamp:
		icon.queue_free()
		icon=null
	if not is_instance_valid(icon):
		# Save data may have only been migrated on the first hero visit.
		# Build the display from a copy, never grant items on a map refresh.
		var sample:Dictionary=record.duplicate(true)
		var age:=clampi(int(sample.get("age",0)),0,6)
		Journey.Kit.ensure(sample,age)
		icon=Node3D.new()
		icon.name="PlayerHero"
		var actor:=Arms.third_person(sample,Journey.Kit.stats(sample),age)
		actor.scale=Vector3.ONE*.45
		icon.add_child(actor)
		icon.set_meta("look",stamp)
		var title:=Label3D.new()
		title.name="Name"
		title.position.y=.92
		title.pixel_size=.008
		title.font_size=29
		title.modulate=Color("fbe5a0")
		title.billboard=BaseMaterial3D.BILLBOARD_ENABLED
		icon.add_child(title)
		host.raid_root.add_child(icon)
		host.hero_markers.player=icon
		icon.set_meta("motion",Motion.new())
		icon.get_meta("motion").apply(actor,.75,false)
	var title:Label3D=icon.get_node("Name")
	title.text="%s  ·  %d"%[record.get("name",""),int(record.get("level",1))]
	if record.has("passage"):title.text+="\n"+Travel.status(record)
	# Keep the name above the ferry but avoid drawing a second figure on water.
	icon.get_child(0).visible=record.get("passage",{}).get("phase","") not in ["sail","rescue"]
	var place:Vector3=host.cell_position(tile)
	# Keep the marker outside the town emblem in its home square.
	if not Journey.at_tile(host.game,tile).is_empty():place+=Vector3(-1.26,0.,1.16)
	else:place+=Vector3(clampf(float(loc.get("x",0.))/112.5,-1.,1.),0.,clampf(float(loc.get("z",0.))/97.5,-1.,1.))*.83
	var route:=Travel.steps(record)
	var yaw:=float(loc.get("yaw",0.))+PI
	if not route.is_empty():
		var next:=Journey.tile_of(route[0])
		var duration:=Travel.Passage.Movement.duration(tile,next,Travel.Passage.SPEED)
		var heading:Vector3=host.cell_position(next)-host.cell_position(tile)
		yaw=atan2(heading.x,heading.z)
		place+=heading*clampf(float(record.passage.progress)/maxf(.01,duration),0.,1.)
		icon.get_meta("motion").apply(icon.get_child(0),host.elapsed,true)
		icon.set_meta("walking",true)
	elif icon.get_meta("walking",false):
		icon.set_meta("walking",false)
		icon.get_meta("motion").apply(icon.get_child(0),.75,false)
	if record.get("passage",{}).get("phase")=="sail":
		var vessel:Node3D=host.ship_markers.get(str(int(record.passage.ship)))
		if is_instance_valid(vessel):place=vessel.position
	place.y=host.world_marker_height(place)
	icon.position=place
	icon.rotation.y=yaw
