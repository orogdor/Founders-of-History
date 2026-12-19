extends RefCounted

## Optional close view in the existing creature inspector. Nothing here ticks
## the settlement, opens an unexplored tile, or keeps an unloaded actor alive.
const Catalog=preload("res://scripts/mythic_catalog.gd")
const Life=preload("res://scripts/mythic_village_life.gd")
const LABELS:={
	"hone":"Sharpening a blade","show_find":"Showing a find",
	"saw":"Sawing wood","harvest":"Picking berries",
	"chop":"Chopping wood","hammer":"Hammering","sharpen":"Sharpening a blade",
	"dig":"Digging a pit","wind":"Tying a snare","inspect":"Examining a find",
	"tinker":"Fitting parts","scrape":"Working a hide","drum":"Playing the drum",
	"tell":"Telling a story","eat_bowl":"Eating","feast":"Eating the offering",
	"gnaw":"Eating","roast":"Roasting food","drink":"Drinking","dance":"Dancing",
	"sit_rest":"Resting by the fire","laugh":"Laughing","slumber":"Sleeping",
	"scoop":"Drawing water","pour":"Pouring water","water_walk":"Fetching water",
	"haul":"Carrying logs","shoulder":"Carrying a boulder","lookout":"Keeping watch",
	"listen":"Listening","sniff":"Following a scent","smash":"Breaking stone",
	"push":"Rolling a boulder","signal":"Sounding the horn","cast_stone":"Throwing a stone",
	"pick":"Tending plants","rumble":"Warning intruders","stomp":"Stamping the ground",
	"feint":"Dodging","lunge":"Lunging","brace":"Standing guard","cleave":"Striking",
	"skulk":"Sneaking","prowl":"Prowling","walk":"Walking","rummage":"Sorting finds",
	"spar":"Training","parry":"Parrying","stretch":"Stretching","pilfer":"Stashing loot",
	"count":"Counting loot","idle":"At rest","alert":"Keeping watch","sleep":"Sleeping"
}
var watched:WeakRef
var last_target:Vector3
var last_bearing:float
var target_bearing:float
var sampled_at:Vector3
var sampled_heading:float
var sampled_clip:String
var framing:Vector2
var check_after:=0.
var old_target:Vector3
var old_zoom:float
var close_zoom:float
var last_member:=-1
var current_site:=-1
var watch:Button
var leave:Button
var row:HBoxContainer

static func available(actor:Node3D,site_id:int)->bool:
	if not is_instance_valid(actor) or actor.is_queued_for_deletion() or not actor.is_visible_in_tree():return false
	if actor.has_meta("tent_sleepers") or actor.has_meta("death_until") or not actor.has_meta("motion_started"):return false
	var context:Dictionary=actor.get_meta("actor",{})
	if context.get("raid",true) or int(context.site.id)!=site_id:return false
	var index:=int(context.member)
	var members:Array=context.site.get("members",[])
	return Life.has_life(context.site) and index>=0 and index<members.size() and float(members[index].hp)>0.

func next_actor(world:Node,site_id:int)->Node3D:
	var next:Node3D
	var best:=999999
	for ref:WeakRef in world.models:
		var actor:Node3D=ref.get_ref()
		if not available(actor,site_id):continue
		var m:=int(actor.get_meta("actor").member)
		var score:=m if m>last_member else m+10000
		if score<best:
			best=score
			next=actor
	return next

func refresh(host:Node,world:Node,site:Dictionary)->void:
	var eligible:bool=host.detail_mode and Life.has_life(site) and world.seen(site)
	row.visible=eligible and next_actor(world,int(site.id))!=null
	leave.visible=watched!=null
	if watched==null:
		watch.text=tr("Watch village life")
		return
	var actor:Node3D=watched.get_ref()
	if not available(actor,int(site.id)):return
	var clip:String=actor.get_meta("clip","idle")
	var label:String=LABELS.get(clip,"At rest")
	var loaded:bool=actor.get_meta("loaded",false)
	if clip=="lift":label="Setting down a load" if loaded else "Lifting a load"
	elif clip=="water_walk" and loaded:label="Carrying water"
	watch.text=tr(label)
	watch.tooltip_text=tr("Watch the next resident")

func choose(host:Node,world:Node,site:Dictionary)->void:
	if site.is_empty() or not host.detail_mode or not world.seen(site) or host.battle_view!=null:return
	var actor:=next_actor(world,int(site.id))
	if not actor:return
	if watched==null:
		old_zoom=host.zoom
		old_target=host.camera_target
	watched=weakref(actor)
	current_site=int(site.id)
	last_member=actor.get_meta("actor").member
	close_zoom=clampf(float(Catalog.entry(site.kind).height)*3.9,6.6,14.)
	var pos:=actor.global_position
	last_target=Vector3(pos.x,0,pos.z)
	host.camera_target=last_target
	host.zoom=close_zoom
	host.update_camera()
	pick_angle(actor)
	last_bearing=target_bearing
	framing=shot(actor)
	frame_camera(host.camera,actor)
	refresh(host,world,site)

func stop(host:Node,restore_position:=true)->void:
	last_member=-1
	current_site=-1
	if watched==null:return
	watched=null
	leave.hide()
	watch.text=tr("Watch village life")
	watch.tooltip_text=tr("Follow a resident on the detail map")
	if not host.detail_mode or host.battle_view!=null or not is_equal_approx(host.zoom,close_zoom):return
	host.zoom=old_zoom
	if restore_position and host.camera_target.is_equal_approx(last_target):host.camera_target=old_target
	host.update_camera()

func update(host:Node,world:Node,site_id:int,delta:float)->void:
	if watched==null:return
	var actor:Node3D=watched.get_ref()
	if not row.is_visible_in_tree() or not host.detail_mode or host.battle_view!=null or current_site!=site_id or not available(actor,site_id):
		stop(host)
		return
	# Manual pan, zoom or another camera command always wins.
	if not host.camera_target.is_equal_approx(last_target) or not is_equal_approx(host.zoom,close_zoom):
		stop(host,false)
		return
	if not world.seen(actor.get_meta("actor").site):
		stop(host)
		return
	if not host.paused and not host.simulation_paused:
		var goal:=actor.global_position
		goal.y=0.
		if last_target.distance_squared_to(goal)>.0001:
			last_target=last_target.lerp(goal,1.-exp(-8.*delta))
			host.camera_target=last_target
			host.update_camera()
		check_after-=delta
		if check_after<=0.:
			check_after=.5
			if sampled_at.distance_squared_to(goal)>3. or absf(angle_difference(sampled_heading,actor.rotation.y))>1.1 or sampled_clip!=actor.get_meta("clip",""):
				pick_angle(actor)
		last_bearing=lerp_angle(last_bearing,target_bearing,1.-exp(-2.7*delta))
		framing=framing.lerp(shot(actor),1.-exp(-6.*delta))
	frame_camera(host.camera,actor)

# Try oblique views from both sides of the hands. Reject camera positions
# through a surveyed building, resource tree, cliff or the back of a den.
# This runs at selection and at most twice a second while following.
func pick_angle(actor:Node3D)->void:
	var ctx:Dictionary=actor.get_meta("actor")
	var site:Dictionary=ctx.site
	var survey=ctx.record.get("surveys",{}).get(site.id)
	var p:=Vector2(actor.position.x,actor.position.z)
	var h:=float(Catalog.entry(site.kind).height)
	sampled_at=actor.global_position
	sampled_at.y=0.
	sampled_heading=actor.rotation.y
	sampled_clip=actor.get_meta("clip","")
	var prefer:=1.27 if sampled_clip in ["chop","smash","push","stomp"] else .86
	if sampled_clip=="scrape":prefer=1.81
	target_bearing=sampled_heading-prefer
	if survey==null:return
	var best:=INF
	for offset:float in [-prefer,prefer,-1.62,1.62,-.38,.38,-2.14,2.14,PI]:
		var angle:=sampled_heading+offset
		var forward:=Vector2(sin(angle),cos(angle))
		var penalty:=absf(absf(offset)-prefer)*2.
		for i in range(1,7):
			var q:=p+forward*h*float(i)*.45
			if survey.obstacles_at(q,.32) or survey.altitude(q)>actor.position.y+h*(.38+.10*i):penalty+=6.
			if site.kind=="troll" and q.y<survey.base.y-.8 and absf(q.x-survey.base.x)<4.4:penalty+=6.
			for rect:Dictionary in survey.plots:
				var v:=q-Vector2(rect.at)
				if absf(v.dot(rect.right))<rect.half.x+.26 and absf(v.dot(rect.front))<rect.half.y+.38:penalty+=8.
		if penalty<best:
			target_bearing=angle
			best=penalty
		if best==0.:break

static func shot(actor:Node3D)->Vector2:
	# Height and distance in body lengths. Ease to a wider shot for
	# overhead strikes so a change of activity never snaps the camera.
	var clip:String=actor.get_meta("clip","idle")
	if clip in ["slumber","tinker","wind","pick","inspect","harvest","sniff","push","pilfer","dig"]:return Vector2(.34,2.71)
	if clip in ["chop","smash","cast_stone","signal","rumble"]:return Vector2(.60,3.28)
	return Vector2(.48,2.71)

func frame_camera(camera:Camera3D,actor:Node3D)->void:
	var h:=float(Catalog.entry(str(actor.get_meta("kind"))).height)
	var out:=Vector3(sin(last_bearing),.37,cos(last_bearing)).normalized()
	var side:=Vector3.UP.cross(out).normalized()
	var focus:=Vector3(last_target.x,actor.global_position.y+h*framing.x,last_target.z)+side*.29*h
	camera.global_position=focus+out*h*framing.y
	camera.look_at(focus)
