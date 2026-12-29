class_name HumanMotion
extends RefCounted
## Inimestel mängitakse liigutusteegi klippe (scripts/human_clips.gd, kirjeldused tools/human_moves),
## lihtsatel kauguskujudel arvutatakse poos siin.
const Clips=preload("res://scripts/human_clips.gd")
const Rig=preload("res://scripts/human_rig.gd")
const BONES := ["hips","spine","chest","neck","head","upperArm_L","forearm_L","hand_L","upperArm_R","forearm_R","hand_R","thigh_L","shin_L","foot_L","thigh_R","shin_R","foot_R"]
var last_time: Variant=null
var motion_move: Variant=null
var motion_work: Variant=null
var work_clock: Variant=null
var phase:=0.0
var current_clip:=""
var clip_phase:=0.0
var player_id:=0
const STRIDE_METRES:=2.45
var previous_point: Variant=null
var stride_phase:=0.0
var impact:=false
var previous_contact:=-1.0

func distance_at(point: Vector2) -> float:
	var distance:=0.0
	if previous_point!=null:distance=point.distance_to(previous_point)
	previous_point=point
	return distance if distance<8.0 else 0.0

func contact(unit_phase: float,threshold:=0.60) -> void:
	impact=previous_contact>=0.0 and previous_contact<threshold and unit_phase>=threshold
	previous_contact=unit_phase

static func smooth_ease(a: float,b: float,t: float) -> float:
	var x:=clampf((t-a)/(b-a),0,1)
	return x*x*(3-2*x)

static func damp(old: float,target: float,dt: float,speed: float) -> float:
	return old+(target-old)*(1-exp(-clampf(dt,0,0.12)*speed))

static func point(poses: Dictionary,name: String,x: float,y:=0.0,z:=0.0,weight:=1.0) -> void:
	var old: Vector3=poses[name]
	poses[name]=old.lerp(Vector3(x,y,z),weight)

func calculate(time: float,moving: bool,action: String="",work_rate:=1.0,metres: float=-1.0) -> Dictionary:
	var t:=time+phase
	var dt:=0.0 if last_time==null else clampf(time-float(last_time),0,2.0)
	last_time=time
	if work_clock==null:work_clock=time
	work_clock=float(work_clock)+dt*clampf(work_rate,0,4)
	var work_t: float=work_clock+phase
	if motion_move==null:motion_move=1.0 if moving else 0.0
	if motion_work==null:motion_work=1.0 if not action.is_empty() and not moving and action!="carry" else 0.0
	motion_move=damp(motion_move,1.0 if moving else 0.0,dt,11)
	motion_work=damp(motion_work,1.0 if not action.is_empty() and not moving and action!="carry" else 0.0,dt,9)
	var locomotion: float=motion_move
	var work: float=motion_work*(1-locomotion)
	var poses: Dictionary={};for name in BONES:poses[name]=Vector3.ZERO
	var breath:=sin(t*1.65);var balance:=sin(t*0.55)
	point(poses,"spine",0.012*breath,0,0.014*balance)
	point(poses,"chest",0.017*breath,0.015*balance)
	point(poses,"head",-0.014*breath,0.055*sin(t*0.43))
	point(poses,"upperArm_L",-0.11,0,0.08);point(poses,"upperArm_R",-0.11,0,-0.08)
	point(poses,"forearm_L",-0.23);point(poses,"forearm_R",-0.23)
	var hip_y:=0.50+0.004*breath
	if metres>=0.0:stride_phase=fposmod(stride_phase+metres*TAU/STRIDE_METRES,TAU)
	var angle:=t*7.6 if metres<0.0 else phase+stride_phase
	var stride:=sin(angle)
	var lift_l:=maxf(0,sin(angle+1.05));var lift_r:=maxf(0,sin(angle+1.05+PI))
	point(poses,"thigh_L",-0.56*stride,0,0.027,locomotion);point(poses,"thigh_R",0.56*stride,0,-0.027,locomotion)
	point(poses,"shin_L",0.66*lift_l,0,0,locomotion);point(poses,"shin_R",0.66*lift_r,0,0,locomotion)
	point(poses,"foot_L",-0.23*lift_l+0.12*maxf(0,-stride),0,0,locomotion);point(poses,"foot_R",-0.23*lift_r+0.12*maxf(0,stride),0,0,locomotion)
	point(poses,"upperArm_L",0.42*stride,0,0.08,locomotion);point(poses,"upperArm_R",-0.42*stride,0,-0.08,locomotion)
	point(poses,"forearm_L",-0.30-0.12*lift_l,0,0,locomotion);point(poses,"forearm_R",-0.30-0.12*lift_r,0,0,locomotion)
	point(poses,"spine",0.075,0.045*stride,0.028*stride,locomotion);point(poses,"chest",0.01,-0.055*stride,0,locomotion);point(poses,"head",-0.03,-0.025*stride,0,locomotion)
	hip_y+=locomotion*(0.007+0.012*(1-cos(angle*2.0))*0.5)
	if work>0.0001 and action in ["mine","chop","forge","build","work","saw","mill","train"]:
		var mining:=action=="mine";var chopping:=action in ["chop","forge"]
		var duration:=1.85 if mining else (1.45 if chopping else 1.12)
		var u:=fposmod((work_t+phase*0.06)/duration,1.0)
		if action in ["chop","mine"]:contact(u)
		var wind:=smooth_ease(0.04,0.43,u)*(1-smooth_ease(0.45,0.62,u))
		var strike:=smooth_ease(0.44,0.61,u)*(1-smooth_ease(0.63,0.90,u))
		var reach:=1.0 if mining else (0.9 if chopping else 0.55)
		point(poses,"upperArm_R",-0.36-1.45*reach*wind+0.72*strike,0,-0.18,work)
		point(poses,"forearm_R",-0.62-0.43*wind+0.23*strike,0,0,work)
		point(poses,"upperArm_L",-0.24-(1.32 if mining else (0.95 if chopping else 0.25))*wind,0,0.16,work)
		point(poses,"forearm_L",-0.42-0.36*wind,0,0,work)
		point(poses,"spine",0.17+0.24*strike,0.16*wind-0.13*strike,0.05,work)
		point(poses,"chest",-0.04,0.12*wind-0.1*strike,0,work)
		point(poses,"head",-0.12,0,0,work)
		point(poses,"thigh_L",-0.18,0,0.06,work);point(poses,"thigh_R",0.12,0,-0.05,work);point(poses,"shin_L",0.18,0,0,work)
		hip_y-=0.018*work*strike
	elif work>0.0001 and action in ["weave","dress_stone","sew"]:
		var cycle:=Clips.activity_pose(action,fposmod(work_t/float(Clips.ACTIVITY_SECONDS[action]),1.0))
		for bone: String in cycle.poses:
			var joint: Vector3=cycle.poses[bone]
			point(poses,bone,joint.x,joint.y,joint.z,work)
		hip_y-=maxf(0.0,.50-float(cycle.hip_y))*work
	elif work>0.0001 and action=="quest_pickup":
		# Reach to the ground, settle on one knee, clutch the item, then rise.
		var u:=fposmod(work_t/2.1,1.0)
		var lower:=smoothstep(0.0,.38,u)*(1.0-smoothstep(.57,.98,u))
		var hold:=smoothstep(.42,.64,u)
		point(poses,"spine",.48*lower,0,.08*lower,work)
		point(poses,"chest",.21*lower,0,0,work)
		point(poses,"head",-.27*lower,0,0,work)
		point(poses,"thigh_L",-.91*lower,0,.08,work)
		point(poses,"thigh_R",-.37*lower,0,-.09,work)
		point(poses,"shin_L",1.20*lower,0,0,work)
		point(poses,"shin_R",.92*lower,0,0,work)
		point(poses,"upperArm_R",-.53-.50*lower+.22*hold,0,-.13,work)
		point(poses,"forearm_R",-.11-.92*hold,0,0,work)
		point(poses,"upperArm_L",-.34-.50*lower,0,.17,work)
		point(poses,"forearm_L",-.34-.65*hold,0,0,work)
		hip_y-=.15*lower*work
	elif work>0.0001 and action in ["gather","plant","farm"]:
		var u:=fposmod(work_t/2.2,1.0)
		var reach:=smooth_ease(0.12,0.4,u)*(1-smooth_ease(0.68,0.93,u))
		point(poses,"spine",0.58+0.13*reach,0,0,work)
		point(poses,"chest",0.16,0,0,work);point(poses,"head",-0.32,0,0,work)
		point(poses,"upperArm_L",-0.6-0.4*reach,0,0.10,work);point(poses,"upperArm_R",-0.65-0.44*reach,0,-0.10,work)
		point(poses,"forearm_L",-0.36-0.18*reach,0,0,work);point(poses,"forearm_R",-0.36-0.17*reach,0,0,work)
		point(poses,"thigh_L",-0.43,0,0.06,work);point(poses,"thigh_R",-0.34,0,-0.06,work)
		point(poses,"shin_L",0.62,0,0,work);point(poses,"shin_R",0.44,0,0,work)
		hip_y-=0.035*work
	elif work>0.0001 and action in ["fishing","hunt"]:
		var u:=fposmod(work_t/3.1,1.0)
		var cast:=smooth_ease(0.26,0.55,u)*(1-smooth_ease(0.63,0.85,u))
		point(poses,"upperArm_R",-1.10-0.8*cast,0,-0.1,work);point(poses,"forearm_R",-0.6+0.26*cast,0,0,work)
		point(poses,"upperArm_L",-0.72,0,0.1,work);point(poses,"forearm_L",-0.76,0,0,work)
		point(poses,"spine",0.10-0.09*cast,0.12*cast,0,work)
		point(poses,"thigh_L",-0.14,0,0,work);point(poses,"thigh_R",0.08,0,0,work)
	elif work>0.0001 and action=="water":
		var wave:=sin(work_t*2.8)
		point(poses,"upperArm_L",-0.96+0.16*wave,0,0.18,work);point(poses,"upperArm_R",-0.96-0.16*wave,0,-0.18,work)
		point(poses,"forearm_L",-0.83,0,0,work);point(poses,"forearm_R",-0.83,0,0,work);point(poses,"spine",0.10,0,0,work)
	elif work>0.0001 and action=="study":
		var u:=fposmod(work_t/5.0,1.0)
		var draw:=smooth_ease(0,0.15,u)*(1-smooth_ease(0.55,0.65,u))
		var talk:=smooth_ease(0.62,0.7,u)*(1-smooth_ease(0.92,1,u))
		point(poses,"spine",0.25*draw+0.05,0.10*talk,0,work);point(poses,"head",-0.30*draw+0.05*talk,0.15*talk*sin(work_t*2),0,work)
		point(poses,"upperArm_R",-0.60-0.25*draw-0.6*talk,0.15*sin(work_t*3)*draw,-0.10,work);point(poses,"forearm_R",-0.40-0.5*talk,0,0,work)
		point(poses,"upperArm_L",-0.20-0.3*talk,0,0.12,work);point(poses,"forearm_L",-0.45-0.4*talk*maxf(0,sin(work_t*2.4)),0,0,work)
	elif work>0.0001 and action=="herd":
		var u:=fposmod(work_t/6.0,1.0)
		var wave:=smooth_ease(0.70,0.78,u)*(1-smooth_ease(0.85,0.95,u))
		point(poses,"upperArm_R",-0.85-0.9*wave,0,-0.18,work);point(poses,"forearm_R",-0.65+0.3*wave,0,0,work)
		point(poses,"upperArm_L",-0.25,0,0.10,work);point(poses,"forearm_L",-0.40,0,0,work)
		point(poses,"spine",0.06,0.25*sin(work_t*0.4),0,work);point(poses,"head",0,0.45*sin(work_t*0.33),0,work)
		point(poses,"thigh_L",-0.06,0,0.05,work)
	elif work>0.0001 and action in ["sit","eat"]:
		var u:=fposmod(work_t/3.2,1.0)
		var bite:=smooth_ease(0.1,0.3,u)*(1-smooth_ease(0.45,0.6,u)) if action=="eat" else 0.0
		point(poses,"thigh_L",-1.5,0,0.22,work);point(poses,"thigh_R",-1.5,0,-0.22,work)
		point(poses,"shin_L",0.08,0,0,work);point(poses,"shin_R",0.16,0,0,work)
		point(poses,"spine",0.12,0,0,work);point(poses,"head",-0.06+0.04*sin(work_t*0.6),0.2*sin(work_t*0.4),0,work)
		point(poses,"upperArm_L",-0.45,0,0.18,work);point(poses,"forearm_L",-0.6,0,0,work)
		point(poses,"upperArm_R",-0.45-0.75*bite,0,-0.18,work);point(poses,"forearm_R",-0.6-1.25*bite,0,0,work)
		hip_y-=0.40*work
	elif work>0.0001 and action=="play":
		var hop:=maxf(0,sin(work_t*5.2))
		point(poses,"upperArm_L",-1.6-0.4*hop,0,0.4,work);point(poses,"upperArm_R",-1.5-0.5*hop,0,-0.4,work)
		point(poses,"forearm_L",-0.3,0,0,work);point(poses,"forearm_R",-0.3,0,0,work)
		point(poses,"thigh_L",-0.35*hop,0,0.05,work);point(poses,"thigh_R",-0.35*hop,0,-0.05,work)
		point(poses,"shin_L",0.6*hop,0,0,work);point(poses,"shin_R",0.6*hop,0,0,work);hip_y+=0.10*work*hop
	elif work>0.0001 and action=="guard":
		point(poses,"upperArm_R",-1.05,0,-0.22,work);point(poses,"forearm_R",-0.85,0,0,work)
		point(poses,"upperArm_L",-0.15,0,0.12,work);point(poses,"forearm_L",-0.3,0,0,work)
		point(poses,"thigh_L",-0.08,0,0.08,work);point(poses,"thigh_R",0.06,0,-0.04,work)
		point(poses,"spine",0.02,0.30*sin(work_t*0.35),0,work);point(poses,"head",0,0.55*sin(work_t*0.27+1),0,work)
	elif work>0.0001 and action=="talk":
		var g1:=maxf(0,sin(work_t*1.9));var g2:=maxf(0,sin(work_t*1.3+2.1))
		point(poses,"upperArm_R",-0.30-0.55*g1,0,-0.12-0.15*g1,work);point(poses,"forearm_R",-0.55-0.75*g1,0,0,work)
		point(poses,"upperArm_L",-0.20-0.35*g2,0,0.10+0.1*g2,work);point(poses,"forearm_L",-0.45-0.55*g2,0,0,work)
		point(poses,"head",-0.06+0.08*sin(work_t*2.7),0.18*sin(work_t*0.7),0,work);point(poses,"spine",0.03,0.08*sin(work_t*0.5),0,work)
	elif work>0.0001 and action=="dig":
		var u:=fposmod(work_t/1.7,1.0)
		var lift:=smooth_ease(0.05,0.40,u)*(1-smooth_ease(0.42,0.58,u))
		var push:=smooth_ease(0.42,0.58,u)*(1-smooth_ease(0.70,0.95,u))
		point(poses,"upperArm_R",-0.95-0.75*lift+0.45*push,0,-0.12,work);point(poses,"forearm_R",-0.70-0.30*lift,0,0,work)
		point(poses,"upperArm_L",-0.70-0.65*lift+0.40*push,0,0.12,work);point(poses,"forearm_L",-0.85-0.25*lift,0,0,work)
		point(poses,"spine",0.30+0.25*push,0,0,work);point(poses,"chest",0.08,0,0,work);point(poses,"head",-0.18,0,0,work)
		point(poses,"thigh_L",-0.30-0.15*push,0,0.06,work);point(poses,"thigh_R",0.10,0,-0.05,work);point(poses,"shin_L",0.35+0.2*push,0,0,work)
		hip_y-=0.03*work*push
	elif work>0.0001 and action not in ["hit","brace"]:
		var wave:=sin(work_t*3.2)
		point(poses,"upperArm_L",-0.54+0.25*wave,0,0.06,work);point(poses,"upperArm_R",-0.54-0.25*wave,0,-0.06,work)
		point(poses,"forearm_L",-0.55,0,0,work);point(poses,"forearm_R",-0.55,0,0,work);point(poses,"spine",0.12,0,0,work)
	if action=="hit":
		# võpatus: ülakeha ja pea löögist eemale, käed üles kaitseks (ka liikudes)
		point(poses,"spine",-0.22,0.12,0,0.85);point(poses,"chest",-0.12,0,0,0.85);point(poses,"head",-0.25,-0.2,0,0.85)
		point(poses,"upperArm_L",-0.95,0,0.3,0.7);point(poses,"upperArm_R",-0.8,0,-0.3,0.7)
		point(poses,"forearm_L",-1.2,0,0,0.7);point(poses,"forearm_R",-1.1,0,0,0.7)
	if action=="brace" and work>0.0001:
		# madal valmisasend: põlved kõverdatud, ülakeha ettepoole, relv/kilp ees
		point(poses,"thigh_L",-0.75,0,0.12,work);point(poses,"thigh_R",-0.2,0,-0.1,work)
		point(poses,"shin_L",0.95,0,0,work);point(poses,"shin_R",0.65,0,0,work)
		point(poses,"spine",0.3,0,0,work);point(poses,"head",-0.2,0,0,work)
		point(poses,"upperArm_R",-0.9,0,-0.2,work);point(poses,"forearm_R",-0.7,0,0,work)
		point(poses,"upperArm_L",-0.85,0,0.25,work);point(poses,"forearm_L",-1.0,0,0,work)
		hip_y-=0.09*work
	if action=="carry":
		point(poses,"upperArm_L",-0.80,0,0.12,0.93);point(poses,"upperArm_R",-0.80,0,-0.12,0.93)
		point(poses,"forearm_L",-1.07,0,0,0.93);point(poses,"forearm_R",-1.07,0,0,0.93)
		point(poses,"chest",-0.04,0,0,0.55)
	if action=="stalk":
		point(poses,"spine",0.55,0,0,0.9);point(poses,"chest",0.12,0,0,0.9);point(poses,"head",-0.38,0,0,0.9)
		point(poses,"upperArm_R",-1.0,0,-0.18,0.9);point(poses,"forearm_R",-0.85,0,0,0.9)
		point(poses,"upperArm_L",-0.65,0,0.15,0.9);point(poses,"forearm_L",-0.7,0,0,0.9);hip_y-=0.09*0.9
	return {"poses":poses,"hip_y":hip_y}

static func find_skeleton(node: Node) -> Skeleton3D:
	if node is Skeleton3D:return node
	for child in node.get_children():
		var result:=find_skeleton(child)
		if result!=null:return result
	return null

# Each motion driver normally keeps the same actor for thousands of frames.
# Clothing changes add attachments but keep the skeleton; a replaced/reparented
# rig is re-resolved before writing any bone state.
var cached_rig_model_id:=0
var cached_skeleton:Skeleton3D

func skeleton_for(model: Node) -> Skeleton3D:
	var model_id:=model.get_instance_id()
	if cached_rig_model_id==model_id and is_instance_valid(cached_skeleton):
		if cached_skeleton==model or model.is_ancestor_of(cached_skeleton):
			return cached_skeleton
	cached_rig_model_id=model_id
	cached_skeleton=find_skeleton(model)
	if cached_skeleton!=null and cached_skeleton.is_inside_tree():person_scale=maxf(0.05,cached_skeleton.global_basis.get_scale().y)
	return cached_skeleton

var contacts=preload("res://scripts/human_contact_pose.gd").new()

# ---------------------------------------------------------------- käitumiskiht
# Kõik allolev on ainult välimus: simulatsiooni olekut, töö tempot ega asukohta ei muudeta.
## Töörütmi seis (vt Clips.ROUTINES).
var state_moving:=false
var state_action:="?"   # ei vasta ühelegi tegevusele: esimene kaader algab uue seisuga
var base_idle:=""
var routine_steps: Array=[]
var routine_index:=0
var routine_round:=0
var segment_clip:=""
var segment_left:=0.0
## Ühekordne üleminek (istuma, püsti, koorma tõstmine) enne/pärast korduvat tegevust.
var once_clip:=""
var once_left:=0.0
var last_still_action:=""
var was_moving:=false
var speed_average:=0.0
var gait:=""
var gait_hold:=0.0
var pending_gait:=""
## Pööramine: kutsuja annab suuna, inimene keerab sinna sujuvalt (ja kallutab käänakus keha).
var visual_yaw: Variant=null
var target_yaw:=0.0
var written_yaw:=0.0
var turn_rate:=0.0
var turn_time: Variant=null
const TURN_RATE_MOVING:=9.0
const TURN_RATE_STILL:=8.0
const TURN_MAX_SPEED:=7.5
const ACCENT_DISTANCE:=45.0
## Pilk: kutsuja võib anda maailmapunkti (nt vestluskaaslase pea), kuhu inimene vaatab.
## null = vaatab otse. Pea pöörab sujuvalt ja kuni HEAD_LIMIT radiaani keha suhtes.
var look_point: Variant=null
var head_yaw:=0.0
var head_pitch:=0.0
const HEAD_LIMIT:=0.95
const PACED:=["walk","walk_tool","walk_staff","walk_patrol","walk_water","jog","jog_armed","sprint","skip"]
## Pilk ringi: seisja (ootamas, istumas, valvamas, söömas) vaatab aeg-ajalt kõrvale ja tagasi,
## valvur laiemalt; kõndija heidab vahel pilgu kõrvale. Töö ajal vaadatakse tööd (pea otse).
const GLANCE_ACTIONS:={"":0.6,"idle":0.6,"sit":0.55,"rest":0.5,"wait":0.65,"waiting":0.65,"eat":0.4,"guard":0.9,"talk":0.35,"bench":0.5,"warm":0.4,"hungry":0.3}
var current_action:=""
## Löögiheli: tegevused ja klipid ning löögi hetk klipi pikkuse osana (impact=true sel kaadril).
const IMPACT_ACTIONS:=["chop","mine","build","forge","dress_stone"]
const IMPACT_CLIPS:={"chop":0.58,"chop_low":0.60,"activity_mine":0.63,"activity_forge":0.62,"hammer_wall":0.60,"hammer_kneel":0.60,"activity_dress_stone":0.61}
## Inimese luustiku mõõtkava maailmas (täiskasvanul 0,95): sammu pikkus ja jooksma hakkamise kiirus.
var person_scale:=0.9456
var held:=""

func apply(model: Node,time: float,moving: bool,action: String="",work_rate:=1.0,metres: float=-1.0,support:=Callable()) -> void:
	var dt:=0.0 if turn_time==null else clampf(time-float(turn_time),0,0.5)
	# A second visual update of a paused simulation must not count the same
	# step twice. Previously skipped steps still belong to the next sample.
	if turn_time!=null and dt<=0.0 and metres>0.0:metres=0.0
	current_action=action
	# Kaugvaate säästmine: kaugel olev inimene arvutab liigutuse harvem (aeg liigub edasi sama
	# kiiresti, ainult kaadrite vahel jääb asend paigale). Pööre on igal kaadril sujuv.
	# A change of task must start on the same tick at every camera distance.
	# Time skipped before it belongs to the old task.
	var changed:=(moving!=state_moving or action!=state_action) and model.has_meta("human_player")
	if model is Node3D and skip_far_frame(model as Node3D) and not changed:
		turn_time=time
		contacts.clear();impact=false
		if metres>0.0:skipped_metres+=metres
		skipped_gaze_time+=dt
		if not model.has_meta("motion_no_turn"):turn(model,dt,moving)
		return
	if changed and skipped_gaze_time>0.0:last_time=turn_time
	if metres>=0.0:metres+=skipped_metres
	skipped_metres=0.0
	contacts.clear()
	impact=false
	if moving or action not in IMPACT_ACTIONS:previous_contact=-1.0
	var skeleton:=skeleton_for(model)
	if skeleton==null:return
	turn_time=time
	if model is Node3D and not model.has_meta("motion_no_turn"):turn(model,dt,moving)
	animate_pose(model,skeleton,time,moving,action,work_rate,metres)
	# The head still follows the conversation at the same rate when a
	# distant character only samples a new skeleton pose every eighth frame.
	if model is Node3D:accent(model,skeleton,moving,dt+skipped_gaze_time)
	skipped_gaze_time=0.
	if model is Node3D and (support.is_valid() or action=="carry"):
		contacts.adjust(model,skeleton,support,action=="carry")

## Kaugusel põhinev uuendamise sagedus: alla 55 m iga kaader, 55–110 m iga teine, kaugemal iga
## neljas (inimesed jagatakse kaadrite vahel ühtlaselt). Kaugelt ei paista vahe välja.
const FAR_EVERY_2:=55.0
const FAR_EVERY_4:=110.0
static var far_lod:=true
var lod_frame:=0
var skipped_metres:=0.0
var skipped_gaze_time:=0.0
## People off screen update every eighth frame; distant people drop their shadow
## at medium shadow quality.
const OFFSCREEN_EVERY:=8
const SHADOW_DISTANCE:=45.0
static var shadow_quality:=1
var shadow_far:=false
func skip_far_frame(model: Node3D) -> bool:
	if not far_lod or not model.is_inside_tree():return false
	var camera:=model.get_viewport().get_camera_3d()
	if camera==null:return false
	var d2:=camera.global_position.distance_squared_to(model.global_position)
	var far_shadow:=shadow_quality<2 and d2>SHADOW_DISTANCE*SHADOW_DISTANCE
	if far_shadow!=shadow_far:
		shadow_far=far_shadow
		set_person_shadow(model,not far_shadow)
	var every:=1 if d2<FAR_EVERY_2*FAR_EVERY_2 else 2 if d2<FAR_EVERY_4*FAR_EVERY_4 else 4
	if not camera.is_position_in_frustum(model.global_position+Vector3(0,1,0)):every=OFFSCREEN_EVERY
	lod_frame+=1
	# A body that has never been posed still stands in its rest pose with the arms out;
	# when the game is paused no later frame would correct it.
	if every==1 or turn_time==null or cached_rig_model_id!=model.get_instance_id():return false
	return (lod_frame+int(model.get_instance_id()%OFFSCREEN_EVERY))%every!=0

static func set_person_shadow(model: Node3D,on: bool) -> void:
	var casters:Array=model.get_meta("shadow_casters",[])
	if casters.is_empty():
		for node in model.find_children("*","MeshInstance3D",true,false):
			if (node as MeshInstance3D).cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_ON:casters.append(node)
		model.set_meta("shadow_casters",casters)
	for node in casters:
		if is_instance_valid(node):(node as MeshInstance3D).cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_ON if on else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

## Sujuv pööre: kutsuja kirjutab rotation.y igal kaadril (või ainult suuna muutudes);
## siin keeratakse nähtav suund sinna piiratud nurkkiirusega.
func turn(model: Node3D,dt: float,moving: bool) -> void:
	var y:=model.rotation.y
	if visual_yaw==null:
		visual_yaw=y;target_yaw=y;written_yaw=y;return
	if not is_equal_approx(y,written_yaw):target_yaw=y
	if dt<=0.0:
		model.rotation.y=float(visual_yaw);written_yaw=model.rotation.y;return
	var diff:=wrapf(target_yaw-float(visual_yaw),-PI,PI)
	var step:=0.0
	if dt>0.45 or absf(diff)<0.0005:step=diff   # pikk paus (mudel polnud nähtav): kohe õigesse suunda
	else:
		step=diff*(1.0-exp(-dt*(TURN_RATE_MOVING if moving else TURN_RATE_STILL)))
		step=clampf(step,-TURN_MAX_SPEED*dt,TURN_MAX_SPEED*dt)
	visual_yaw=wrapf(float(visual_yaw)+step,-PI,PI)
	turn_rate=damp(turn_rate,step/dt if dt>0.0 else 0.0,dt,10.0)
	model.rotation.y=float(visual_yaw);written_yaw=model.rotation.y

## Väikesed lisaliigutused animatsiooni peale: käänakus kallutab keha sissepoole ja pea vaatab
## pöörde suunda ette.
func accent(model: Node3D,skeleton: Skeleton3D,moving: bool,dt:=1.0/30.0) -> void:
	var rig: Variant=Rig.of(skeleton)
	if rig==null or not model.is_visible_in_tree():return
	var pending:=wrapf(target_yaw-float(visual_yaw if visual_yaw!=null else target_yaw),-PI,PI)
	var lean:=clampf(-turn_rate*maxf(speed_average,1.2)*0.03,-0.16,0.16) if moving else 0.0
	# pilgu suund keha suhtes (sujuvalt); pöörde ettevaatamine liidetakse
	var want_yaw:=0.0;var want_pitch:=0.0
	if look_point is Vector3 and not moving and rig.index.has("head"):
		# A seated listener or a child looks up to the presenter. Use the
		# animated base of the head and the rig's scaled eye offset.
		var eye:=skeleton.to_global(skeleton.get_bone_global_pose(rig.index.head).origin)+Vector3.UP*(.085*person_scale)
		var local:=model.global_basis.inverse()*((look_point as Vector3)-eye)
		var flat:=Vector2(local.x,local.z).length()
		var angle:=atan2(local.x,local.z)
		if flat>0.05 and absf(angle)<=2.3:
			want_yaw=clampf(angle,-HEAD_LIMIT,HEAD_LIMIT)
			want_pitch=clampf(atan2(local.y,flat),-0.35,0.3)
	if look_point==null and turn_time!=null:want_yaw=glance(float(turn_time),moving)
	var follow:=1.0-exp(-clampf(dt,0.0,0.2)*5.0)
	head_yaw=lerpf(head_yaw,want_yaw,follow);head_pitch=lerpf(head_pitch,want_pitch,follow)
	var look:=clampf(pending*0.55+head_yaw,-HEAD_LIMIT,HEAD_LIMIT)
	if absf(lean)<0.004 and absf(look)<0.01 and absf(head_pitch)<0.01:return
	var camera:=model.get_viewport().get_camera_3d()
	if camera!=null and camera.global_position.distance_squared_to(model.global_position)>ACCENT_DISTANCE*ACCENT_DISTANCE:return   # kaugelt ei paista
	var to_skeleton:=skeleton.global_transform.basis.inverse()*model.global_transform.basis
	var up:=(to_skeleton*Vector3.UP).normalized();var forward:=(to_skeleton*Vector3.BACK).normalized()
	# Kõik maailmapöörded loetakse enne muutmist (luustik arvutatakse ümber ainult üks kord).
	var turns: Array=[]
	if absf(lean)>=0.004 and rig.index.has("spine"):turns.append([int(rig.index["spine"]),forward,lean])
	if absf(look)>=0.01 and rig.index.has("head"):
		if rig.index.has("neck"):turns.append([int(rig.index["neck"]),up,look*0.4])
		turns.append([int(rig.index["head"]),up,look*0.6])
	if absf(head_pitch)>=0.01 and rig.index.has("head"):
		var side:=(to_skeleton*Vector3.RIGHT).normalized()
		turns.append([int(rig.index["head"]),side,-head_pitch])
	var frames: Array=[]
	for t in turns:frames.append(skeleton.get_bone_global_pose(t[0]).basis.orthonormalized())
	for i in turns.size():
		var t: Array=turns[i];var g: Basis=frames[i]
		# pööre ümber luustiku telje, väljendatud luu enda ruumis: local' = local * (G⁻¹ R G)
		var local:=Basis(skeleton.get_bone_pose_rotation(t[0]))
		var spin:=g.inverse()*Basis(t[1],t[2])*g
		skeleton.set_bone_pose_rotation(t[0],(local*spin).orthonormalized().get_rotation_quaternion())

## Pilgu suund keha suhtes (rad), kui kedagi kindlat ei vaadata: iga 4,5–7 s järel üks pilk
## kõrvale (1,5–3 s), siis tagasi otse. Igaühel oma rütm (faasi järgi).
func glance(time: float,moving: bool) -> float:
	var reach: float=0.3 if moving else float(GLANCE_ACTIONS.get(current_action,-1.0))
	if reach<=0.0:return 0.0
	var period:=4.5+fposmod(phase*7.3,2.5)
	var t:=time+phase*13.0
	var round_:=floori(t/period);var u:=fposmod(t,period)/period
	var side:=1.0 if posmod(hash(round_)+int(phase*100.0),2)==0 else -1.0
	var amount:=reach*(0.45+0.55*float(posmod(hash(round_*7+3),100))/100.0)
	if moving and posmod(round_,3)!=0:return 0.0   # kõndija vaatab harvem kõrvale
	return side*amount*smooth_ease(0.15,0.25,u)*(1.0-smooth_ease(0.55,0.68,u))

func animate_pose(model: Node,skeleton: Skeleton3D,time: float,moving: bool,action: String,work_rate: float,metres: float) -> void:
	if model.has_meta("human_player"):
		var player: Variant=model.get_meta("human_player")
		if is_instance_valid(player):
			play_clip(model,player,time,moving,action,work_rate,metres);return
	var result:=calculate(time,moving,action,work_rate,metres)
	if skeleton.has_meta("human_rig"):
		skeleton.get_meta("human_rig").apply_pose(result);return
	for name in BONES:
		var i:=skeleton.find_bone(name)
		if i>=0:skeleton.set_bone_pose_rotation(i,Basis.from_euler(result.poses[name],EULER_ORDER_XYZ).get_rotation_quaternion())
	var hips:=skeleton.find_bone("hips")
	if hips>=0:
		var p:=skeleton.get_bone_rest(hips).origin;p.y=result.hip_y;skeleton.set_bone_pose_position(hips,p)

## Nähtava tööriista liik ("" = käed vabad).
static func tool_in_hand(model: Node) -> String:
	if model.has_meta("held_weapon"):
		var weapon: Variant=model.get_meta("held_weapon")
		if is_instance_valid(weapon) and (weapon as Node3D).visible:return str((weapon as Node).get_meta("tool_style",""))
	if model.has_meta("held_style"):return str(model.get_meta("held_style"))
	if not model.has_meta("job_tool"):return ""
	var prop: Variant=model.get_meta("job_tool")
	return str((prop as Node).get_meta("tool_style","")) if is_instance_valid(prop) and (prop as Node3D).visible else ""

static func jitter(seed: int,step: int) -> float:
	return 0.7+float(absi(hash("%d:%d" % [seed,step]))%600)/1000.0

## Lõigu pikkus animatsiooniaja sekundites.
static func segment_length(player: AnimationPlayer,clip: String,cycles: float,seed: int,step: int) -> float:
	var length:=player.get_animation(clip).length
	if clip in Clips.ONCE or cycles<1.0:return length*maxf(cycles,0.05)
	if cycles<=1.0:return length
	return length*maxf(1.0,roundf(cycles*jitter(seed,step)))

## Valib töörütmi järgmise olemasoleva lõigu.
func next_segment(player: AnimationPlayer,idle_clip: String,seed: int) -> void:
	for attempt in routine_steps.size():
		var step: Array=routine_steps[routine_index%routine_steps.size()]
		routine_index+=1;routine_round+=1
		var clip:=str(step[0])
		if clip.is_empty():clip=idle_clip
		if player.has_animation(clip):
			segment_clip=clip;segment_left=segment_length(player,clip,float(step[1]),seed,routine_round);return
	segment_clip="";segment_left=0.0

## Liigutusteegi klipp: valik tegevuse, töörütmi ja kiiruse järgi; sujuv üleminek;
## aeg mänguajast (paus peatab liigutuse).
func play_clip(model: Node,player: AnimationPlayer,time: float,moving: bool,action: String,work_rate: float,metres: float=-1.0) -> void:
	var passed:=0.0 if last_time==null else clampf(time-float(last_time),0,2.0)
	var dt:=minf(passed,0.25)
	last_time=time
	var seed:=int(model.get_meta("human_seed",0))+int(phase*1000.0)
	var child:=model.has_meta("human_child")
	if moving and metres>=0.0 and dt>0.0:speed_average=damp(speed_average,metres/passed,dt,4.0)   # also right when a distant person is posed less often
	elif not moving:speed_average=damp(speed_average,0.0,dt,6.0)
	var tool:=tool_in_hand(model)
	if tool!=held:
		held=tool;state_action="?";base_idle="";gait=""
	if base_idle.is_empty():
		base_idle=Clips.idle_for(seed,str(model.get_meta("human_body","")) in ["woman","girl"],child,tool)
		if not player.has_animation(base_idle):base_idle="idle"
	if moving!=state_moving or action!=state_action:
		state_moving=moving;state_action=action
		var previous_still:=last_still_action if not was_moving else ""
		once_clip="";once_left=0.0
		if not moving:
			routine_steps=Clips.routine(action,child,tool)
			routine_index=absi(seed)%maxi(1,routine_steps.size());routine_round=0
			next_segment(player,base_idle,seed)
			var exit_clip:=str(Clips.EXIT.get(previous_still,""))
			var enter_clip:=str(Clips.ENTER.get(action,""))
			if not exit_clip.is_empty() and previous_still!=action and Clips.EXIT.get(action,"")=="" and player.has_animation(exit_clip):
				once_clip=exit_clip
			elif not enter_clip.is_empty() and not current_clip.is_empty() and not Clips.EXIT.has(previous_still) and player.has_animation(enter_clip):
				once_clip=enter_clip
			if not once_clip.is_empty():once_left=player.get_animation(once_clip).length
			last_still_action=action
	if moving and not was_moving:
		# A fresh departure is not a continuation of the last sprint.
		gait="";pending_gait="";gait_hold=0.0
	was_moving=moving
	if moving:
		var wanted:=Clips.locomotion(action,speed_average,seed,child,gait,tool,person_scale/0.9456)
		var armed:=tool.begins_with("w_") and gait.begins_with(tool+"_") and wanted.begins_with(tool+"_")
		if wanted==gait or not (armed or (gait in PACED and wanted in PACED)):
			gait_hold=0.0;pending_gait="";gait=wanted
		else:
			if wanted!=pending_gait:pending_gait=wanted;gait_hold=0.0
			gait_hold+=passed
			if gait_hold>=0.4:gait=wanted;gait_hold=0.0;pending_gait=""
		begin_clip(player,gait,true,action,seed)
		var length:=player.current_animation_length
		player.advance(metres*length/(Clips.stride(current_clip)*person_scale) if metres>=0.0 else passed)
		clip_phase=player.current_animation_position/length
		return

	# Keep a person's own tempo and consume the whole interval at sparse LOD.
	# Each segment only takes its share, so a change of task does not discard
	# the end of the frame and make later strikes drift with the frame rate.
	var remaining:=passed
	if not action.is_empty():remaining*=clampf(work_rate,0.6,1.6)*(0.93+float(absi(seed)%15)*0.01)
	while true:
		var once:=not once_clip.is_empty()
		var left:=once_left if once else segment_left
		begin_clip(player,once_clip if once else segment_clip,false,action,seed)
		var length:=player.current_animation_length
		var advance:=minf(remaining,left) if left>0.0 else remaining
		if action in IMPACT_ACTIONS and IMPACT_CLIPS.has(current_clip):
			# Test the whole swept interval, including a wrap past the last frame.
			var strike:=float(IMPACT_CLIPS[current_clip])
			if clip_phase>=strike:strike+=1.0
			impact=clip_phase+advance/length>=strike
		player.advance(advance)
		clip_phase=player.current_animation_position/length
		if left<=0.0:break # Missing routine, playing the fallback pose.
		remaining-=advance
		if once:
			once_left-=advance
			if once_left<=0.0:once_clip=""
		else:
			segment_left-=advance
			if segment_left<=0.0:next_segment(player,base_idle,seed)
		if remaining<=0.000001:break

func begin_clip(player: AnimationPlayer,clip: String,moving: bool,action: String,seed: int) -> void:
	var replaced:=player_id!=player.get_instance_id()
	if not replaced and clip==current_clip:return
	if clip.is_empty() or not player.has_animation(clip):
		clip="interact" if not action.is_empty() and player.has_animation("interact") else "idle"
		if not replaced and clip==current_clip:return
	player_id=player.get_instance_id()
	impact=false
	var first:=current_clip.is_empty() or replaced
	var blend:=0.18 if clip in Clips.ONCE or current_clip in Clips.ONCE else Clips.BLEND
	if moving and current_clip.begins_with("activity_sit_"):blend=0.55
	player.play(clip,0.0 if first else blend)
	var length:=player.current_animation_length
	# All walking/running clips start on the same foot. Keep that foot on
	# its half of the cycle when changing pace, equipment or visible body.
	if (replaced and current_clip==clip) or (moving and Clips.is_stride(current_clip) and Clips.is_stride(clip)):
		player.seek(clip_phase*length)
	elif Clips.START.has(clip):
		player.seek(float(Clips.START[clip])*length)
	elif not clip in Clips.ONCE and (first or (not moving and not clip in Clips.GESTURES)):
		player.seek(fposmod(phase*1.37+float(absi(seed)%97)*0.113+float(routine_round)*0.37,length))
	current_clip=clip
	clip_phase=player.current_animation_position/length
