extends SceneTree
# godot --headless -s res://tests/doorway_clearance.gd
# The hall, landing and job keys reproduce the Taaramäe doorway cases.
const Nav=preload("res://scripts/local_navigation.gd")
const Spacing=preload("res://scripts/person_spacing.gd")
const Plans=preload("res://scripts/building_proportions.gd")
const Motion=preload("res://scripts/human_motion.gd")
const Life=preload("res://scripts/village_life.gd")

class Street extends "res://scripts/detail_view.gd":
	func display_height(_x:float,_z:float)->float:return 1.
	func step_support(_x:float,_z:float,_previous:float)->float:return 1.

class Client extends Node:
	var game:Dictionary={"time":60.,"ages":[1],"peaceUntilV276":1200.}
	var city_runtimes:={}
	var city_created:=true
	var player:=Vector2i.ZERO
	var settler_mode:=false
	var city_nav
	var paused:=false
	var simulation_paused:=false
	var menu_open:=false
	var detail_mode:=true

var checks:=0
var failures:=0
func _initialize()->void:run.call_deferred()

func check(ok:bool,message:String)->void:
	checks+=1
	if not ok:
		failures+=1
		push_error(message)

func building(kind:String,x:float,z:float,angle:=0.)->Dictionary:
	return {"type":kind,"x":x,"z":z,"team":0,"hp":100.,"ready":true,"buildingRotationV228":angle,
		"houseDesignV354":Plans.fresh(kind,0)}

func open_grid()->LocalNavigation:
	return Nav.new(-112,-97,225,195,func(_x,_z):return true)

func thresholds()->void:
	var spacing:=Spacing.new()
	var nav:=open_grid()
	var b:=building("hall",0.,0.,.61)
	var buildings:=[b]
	nav.rebuild(buildings,[])
	spacing.bind_doors(buildings,nav)
	var step:=Nav.door(b)
	var p:=Vector2(step.x,step.z)
	check(not spacing.doorway(p).is_empty(),"Use the rotated front door")
	var a:=spacing.claim(p,"first",p,nav,null,true)
	var bside:=spacing.claim(p,"second",p,nav,null,true)
	check(nav.standing_space(a) and nav.standing_space(bside),"Do not put a waiting resident inside the room")
	check(spacing.doorway(a).is_empty() and spacing.doorway(bside).is_empty(),"Leave the full approach clear")
	check((a-p).dot(bside-p)<0.,"Use both sides of the entrance")
	check(spacing.claim(p,"passing",p,nav).is_equal_approx(p),"A passer still uses the main path")
	spacing.cells.clear()
	check(spacing.claim(p,"second",bside,nav,null,true).is_equal_approx(bside),"Do not swap sides after a neighbour leaves")
	spacing.cells.clear()
	nav.paint(a.x,a.y,.65,.65,false)
	var other:=spacing.claim(p,"first",a,nav,null,true)
	check(nav.standing_space(other) and not a.is_equal_approx(other),"Select a free side when a cart or fence blocks the first")
	b.x+=12.
	nav.rebuild(buildings,[])
	spacing.bind_doors(buildings,nav)
	check(spacing.doorway(p).is_empty() and not spacing.doorway(p+Vector2(12.,0.)).is_empty(),"A rebuilt district clears stale door reservations")

func people()->void:
	var host:=Client.new();root.add_child(host)
	var street:=Street.new();host.add_child(street);street.set_process(false)
	var nav:=open_grid();host.city_nav=nav
	var buildings:=[building("hall",0.,0.),building("fisher",-54.,72.)]
	nav.rebuild(buildings,[])
	var fisher:={"x":-54.,"z":76.,"kind":"fisher","working":false,"moving":false,"action":"fishing"}
	var gatherer:={"x":0.,"z":9.,"kind":"berries","working":false,"moving":false}
	var city:={"id":2,"c":0,"r":0,"team":0,"world":{"workers":{"fishery:16":fisher,"basic:berries":gatherer}},
		"economy":{"cargo":[],"buildings":buildings}}
	street.update_workers(city,60.,1,nav)
	var hall:Node3D=street.worker_models["basic:berries"]
	var boat:Node3D=street.worker_models["fishery:16"]
	check(absf(hall.position.x)>1.1 and absf(boat.position.x+54.)>1.1,"Neither the town hall nor the fishing landing is a waiting spot")
	check(fisher.x==-54. and fisher.z==76. and gatherer.x==0. and gatherer.z==9.,"View clearance never changes a delivery target")
	var person:={"id":7,"x":0.,"z":10.,"at":60.,"home":[0.,10.],"job":[0.,10.],"jobKind":"study","activity":"home","phase":0.,"adultAt":-1.}
	city.residentLife={"people":[person],"homes":[[0.,10.]],"square":[0.,7.]}
	var view:=Life.new();street.add_child(view);view.set_process(false)
	view.site=city;view.tile_site=city;view.site_id="city:2";view.team=0;view.host=host
	view.refresh_people()
	for i in 30:
		host.game.time+=.05
		view._process(.05)
	var actor:Dictionary=view.actors[0]
	check(absf(actor.root.position.x)>1.1 and actor.root.position.distance_to(hall.position)>.77,"A resident and a waiting worker have separate places beside the same door")
	check(person.x==0. and person.z==10. and actor.motion.current_action=="study","A doorstep appointment remains reachable")
	print("DOORS hall=",hall.position," resident=",actor.root.position," fisher=",boat.position)
	fisher.moving=true;fisher.trip=2.
	var before:Vector3=boat.position
	street.update_workers(city,61.55,1,nav)
	check(boat.position==before and not street.worker_motions["fishery:16"].state_moving,"A sea voyage cannot make the shoreside worker march in place")
	fisher.erase("trip")
	fisher.moving=false
	var time:=62.
	for age in [0,1,2,6]:
		var upright:=1.
		var side:=INF
		var holds:=true
		# Continue from the previous age's last step. Resetting x here
		# would start a four-metre return trip during the idle check.
		for frame in 140:
			fisher.moving=frame>=100
			if fisher.moving:fisher.x+=.105
			time+=.05
			street.update_workers(city,time,age,nav)
			var motion:HumanMotion=street.worker_motions["fishery:16"]
			var tool:Node3D=boat.get_meta("job_tool")
			if not tool.visible or motion.current_clip!=("walk_patrol" if fisher.moving else "stand_spear"):
				if holds:printerr("FISHING mismatch age=",age," frame=",frame," clip=",motion.current_clip," visible=",tool.visible)
				holds=false
			# Sample the animated grip in world space. Attachments update
			# later in the frame and would otherwise read a stale transform.
			var skeleton:=Motion.find_skeleton(boat)
			var hand:int=skeleton.get_meta("human_rig").index.hand_R
			var grip:Transform3D=skeleton.global_transform*skeleton.get_bone_global_pose(hand)*tool.get_parent().transform
			upright=minf(upright,(grip*tool.transform).basis.y.normalized().y)
			side=minf(side,absf((boat.global_basis.orthonormalized().inverse()*(grip.origin-boat.global_position)).x))
		check(holds,"Use a pole grip throughout idle and walking, era %d"%age)
		check(upright>.93 and side>.22,"The shaft must stay upright beside the torso, era %d"%age)
		print("FISHING age=",age," vertical=",upright," hand_side_metres=",side)
	host.free()

func run()->void:
	thresholds()
	people()
	print("DOORWAY_CLEARANCE checks=",checks," failures=",failures)
	quit(1 if failures else 0)
