extends RefCounted
## Turns a described posture into bone rotations of the game's human skeleton.
##
## A posture is a Dictionary of channels in skeleton space: metres, Y up, the person faces +Z,
## the left side is +X. Angles are degrees. Missing channels keep the clip's base posture.
##   hip   Vector3  pelvis moved from standing (x side, y up, z forward)
##   tilt  Vector3  pelvis turned (x forward lean, y turn left, z lean to the right)
##   sp    Vector3  bend of the whole back relative to the pelvis, same axes
##   nk    Vector3  neck and head relative to the chest, same axes
##   fl fr Vector3  ankle moved from its standing place
##   tl tr Vector3  foot turned (x toes down, y toes left, z)
##   kl kr float    knee pushed outward
##   hl hr Vector3  grip centre of the hand in skeleton space      (contacts with the world)
##   al ar Vector3  grip centre relative to the shoulder, turning with the chest (free arms)
##   dl dr Vector3  direction of a held shaft, from the little finger to the thumb; ZERO = a loose wrist
##   xl xr Vector3  axis a tool is swung about; keeps its edge facing the way it travels
##   ul ur float    twist of the forearm when the hand is loose (0 = thumb forward, 90 = palm down)
##   wl wr Vector3  extra wrist bend (x down/up, y sideways)
##   el er Vector3  where the elbow points
##   gl gr float    fingers: 0 flat, 0.25 relaxed, 1 closed
##   sl sr Vector3  shoulder blade: x forward, y up (degrees)
##   two   float    if > 0: the left hand holds the same shaft this far above the right hand
##   fore  float    if > 0: the left hand supports what the right one points, this far along it
##   tws   float    -1 turns the left hand the other way round on that shaft
const VECTORS:=["hip","tilt","sp","nk","fl","fr","tl","tr","hl","hr","al","ar","dl","dr","wl","wr","el","er","sl","sr","xl","xr"]
const FLOATS:=["kl","kr","ul","ur","gl","gr","two","tws","rl","rr","fore"]
const SPINE:=["spine_01","spine_02","spine_03"]
const FINGERS:=["index","middle","ring","pinky"]

var skeleton: Skeleton3D
var id: Dictionary={}
var parent: PackedInt32Array
var rest_local: Array[Transform3D]=[]
var rest: Array[Transform3D]=[]
var turn: Array[Basis]=[]       # global rotation away from rest
var at: PackedVector3Array      # global joint position
var grip_local: Dictionary={}   # hand bone -> Transform3D of the closed fist
var curl_axis: Dictionary={}
var missed:=0.0                 # how far the hands stayed from their targets in this clip
var miss_note:=""

func _init(target: Skeleton3D) -> void:
	skeleton=target
	for i in target.get_bone_count():
		id[target.get_bone_name(i)]=i
		parent.append(target.get_bone_parent(i));rest_local.append(target.get_bone_rest(i))
		rest.append(target.get_bone_global_rest(i));turn.append(Basis.IDENTITY);at.append(Vector3.ZERO)
	for s in ["l","r"]:
		var hand: Transform3D=rest[id["hand_"+s]]
		var f: Vector3=rest[id["middle_01_"+s]].origin-hand.origin;var length:=f.length();f=f.normalized()
		var a: Vector3=rest[id["index_01_"+s]].origin-rest[id["pinky_01_"+s]].origin;a=(a-f*a.dot(f)).normalized()
		var palm: Vector3=a.cross(f) if s=="r" else f.cross(a)
		# Same frame as HumanRig.grip_frame: X along the fingers, Y from the little finger to the thumb.
		grip_local[s]=hand.affine_inverse()*Transform3D(Basis(f,a,f.cross(a)).orthonormalized(),hand.origin+f*length*0.85+palm*length*0.32)
		for finger in FINGERS+["thumb"]:
			for n in ["01","02","03"]:
				var b: int=id["%s_%s_%s"%[finger,n,s]]
				var dir: Vector3=(rest[id["%s_%s_%s"%[finger,"0%d"%(int(n)+1) if n!="03" else "04_leaf",s]]].origin-rest[b].origin).normalized()
				var toward: Vector3=palm if finger!="thumb" else (palm*0.55-a*0.75+f*0.25).normalized()
				curl_axis[b]=dir.cross(toward).normalized()

static func rot(v: Vector3) -> Basis:
	# yaw, then lean forward, then lean sideways
	return Basis.from_euler(Vector3(deg_to_rad(v.x),deg_to_rad(v.y),deg_to_rad(v.z)),EULER_ORDER_YXZ)

func place(bone: int) -> void:
	var p:=parent[bone]
	at[bone]=at[p]+turn[p]*(rest[bone].origin-rest[p].origin)

func follow(bone: int) -> void:
	place(bone);turn[bone]=turn[parent[bone]]

## Basis that takes the frame (main axis, side) at rest to (main axis, side) now.
static func carry(a0: Vector3,b0: Vector3,a1: Vector3,b1: Vector3) -> Basis:
	return frame(a1,b1)*frame(a0,b0).transposed()

static func frame(a: Vector3,b: Vector3) -> Basis:
	var x:=a.normalized();var y:=b-x*b.dot(x)
	if y.length_squared()<1e-10:y=x.cross(Vector3(0.31,0.77,0.55))
	y=y.normalized();return Basis(x,y,x.cross(y))

## Two-bone chain: returns the middle joint; the end is clamped to the reachable distance.
static func bend(root: Vector3,goal: Vector3,a: float,b: float,pole: Vector3) -> Array:
	var d:=goal-root;var dist:=clampf(d.length(),absf(a-b)+0.002,(a+b)*0.9992)
	var axis:=d.normalized() if d.length_squared()>1e-9 else Vector3.DOWN
	var along:=(a*a+dist*dist-b*b)/(2.0*dist)
	var side:=pole-axis*pole.dot(axis)
	if side.length_squared()<1e-8:side=axis.cross(Vector3.RIGHT)
	side=side.normalized()
	return [root+axis*along+side*sqrt(maxf(0.0,a*a-along*along)),root+axis*dist,side]

func v3(p: Dictionary,k: String) -> Vector3:return p.get(k,Vector3.ZERO)

## Solves the posture; when a hand cannot quite get to its place, the body leans and the tool comes
## closer until it can, as a person would.
var miss: Dictionary={"l":Vector3.ZERO,"r":Vector3.ZERO}
func solve(p: Dictionary) -> void:
	solve_once(p)
	var q:=p
	for pass_ in 7:
		var both:=float(p.get("two",0.0))!=0.0
		var e: Vector3=(miss.l+miss.r) if not (both and miss.l!=Vector3.ZERO and miss.r!=Vector3.ZERO) else (miss.l+miss.r)*0.6
		if e.length()<0.008:break
		if pass_==0:q=p.duplicate()
		var side:=(miss.l-miss.r) as Vector3
		if both and miss.l!=Vector3.ZERO and q.has("hr"):q.hr=(q.hr as Vector3)-(miss.l as Vector3)*0.55
		q.hip=v3(q,"hip")+Vector3(e.x*0.22,minf(0.0,e.y)*0.28,e.z*0.22)
		q.tilt=v3(q,"tilt")+Vector3(clampf(maxf(0.0,e.z)*34.0-e.y*26.0,-8.0,8.0),0,0)
		q.sp=v3(q,"sp")+Vector3(clampf(maxf(0.0,e.z)*34.0-e.y*26.0,-8.0,8.0),clampf(-side.z*38.0,-7.0,7.0),clampf(-e.x*30.0,-6.0,6.0))
		solve_once(q)
	for s in ["l","r"]:
		var error: float=(miss[s] as Vector3).length()
		if error>missed:missed=error;miss_note=s+str((p.get("h"+s,Vector3.ZERO) as Vector3).snapped(Vector3.ONE*0.01))

func solve_once(p: Dictionary) -> void:
	var pelvis: int=id["pelvis"]
	turn[0]=Basis.IDENTITY;at[0]=Vector3.ZERO
	turn[pelvis]=rot(v3(p,"tilt"))
	var hip:=v3(p,"hip")
	# The pelvis comes down until both feet reach their places.
	var ankles: Dictionary={}
	for s in ["l","r"]:ankles[s]=rest[id["foot_"+s]].origin+v3(p,"f"+s)
	var drop:=0.0
	for pass_ in 3:
		at[pelvis]=rest[pelvis].origin+hip+Vector3(0,-drop,0)
		var over:=0.0
		for s in ["l","r"]:
			var thigh: int=id["thigh_"+s]
			var joint: Vector3=at[pelvis]+turn[pelvis]*(rest[thigh].origin-rest[pelvis].origin)
			var limit:=(leg(s,0)+leg(s,1))*float(p.get("r"+s,0.9965))
			var flat:=Vector2(joint.x-ankles[s].x,joint.z-ankles[s].z).length()
			var allowed:=sqrt(maxf(0.0,limit*limit-flat*flat))
			over=maxf(over,joint.y-ankles[s].y-allowed)
		if over<=0.0005:break
		drop+=over
	# back
	var back:=v3(p,"sp");var share:=0.0
	var parts:=[0.36,0.34,0.30]
	var prev:=pelvis
	for i in 3:
		var b: int=id[SPINE[i]];place(b)
		turn[b]=turn[prev]*rot(back*parts[i]);prev=b
	var chest: int=prev
	var neck: int=id["neck_01"];place(neck);turn[neck]=turn[chest]*rot(v3(p,"nk")*0.42)
	var head: int=id["Head"];place(head);turn[head]=turn[neck]*rot(v3(p,"nk")*0.58)
	for s in ["l","r"]:
		solve_leg(p,s,ankles[s])
	solve_arm(p,"r",chest,Vector3.INF,Vector3.ZERO)
	var two:=float(p.get("two",0.0))
	if two!=0.0:
		var hand: int=id["hand_r"]
		var g: Transform3D=Transform3D(turn[hand]*rest[hand].basis,at[hand])*(grip_local["r"] as Transform3D)
		var axis:=g.basis.y.normalized()
		solve_arm(p,"l",chest,g.origin+axis*two,axis*float(p.get("tws",1.0)))
	elif float(p.get("fore",0.0))>0.0:
		var hand: int=id["hand_r"]
		var g: Transform3D=Transform3D(turn[hand]*rest[hand].basis,at[hand])*(grip_local["r"] as Transform3D)
		solve_arm(p,"l",chest,g.origin+g.basis.x.normalized()*float(p.fore)-g.basis.y.normalized()*0.035,Vector3.ZERO)
	else:solve_arm(p,"l",chest,Vector3.INF,Vector3.ZERO)

func grip(s: String) -> Vector3:
	var hand: int=id["hand_"+s]
	return (Transform3D(turn[hand]*rest[hand].basis,at[hand])*(grip_local[s] as Transform3D)).origin

func leg(s: String,n: int) -> float:
	var a:=["thigh_","calf_","foot_"]
	return (rest[id[a[n+1]+s]].origin-rest[id[a[n]+s]].origin).length()

func solve_leg(p: Dictionary,s: String,ankle: Vector3) -> void:
	var thigh: int=id["thigh_"+s];var calf: int=id["calf_"+s];var foot: int=id["foot_"+s];var ball: int=id["ball_"+s]
	var side:=1.0 if s=="l" else -1.0
	place(thigh)
	var toes:=v3(p,"t"+s)
	var facing:=(turn[id["pelvis"]]*Vector3.BACK);facing.y=0.0
	var foot_yaw:=Basis(Vector3.UP,deg_to_rad(toes.y))*Vector3.BACK
	var pole:=(facing.normalized()*0.5+foot_yaw*0.5)+Vector3.RIGHT*side*(0.07+float(p.get("k"+s,0.0)))+Vector3.UP*0.25
	var r:=bend(at[thigh],ankle,leg(s,0),leg(s,1),pole)
	var knee: Vector3=r[0];var end: Vector3=r[1]
	var u0: Vector3=rest[calf].origin-rest[thigh].origin;var l0: Vector3=rest[foot].origin-rest[calf].origin
	turn[thigh]=carry(u0,Vector3.BACK,knee-at[thigh],r[2])
	turn[calf]=carry(l0,Vector3.BACK,end-knee,r[2])
	at[calf]=knee;at[foot]=end
	turn[foot]=Basis(Vector3.UP,deg_to_rad(toes.y))*rot(Vector3(toes.x,0,toes.z))
	place(ball)
	# Toes stay flat on the ground while the heel lifts.
	turn[ball]=turn[foot]*rot(Vector3(-clampf(toes.x,0.0,55.0)*clampf(1.0-maxf(0.0,ankle.y-0.32)*6.0,0.0,1.0),0,0))
	follow(id["ball_leaf_"+s])

func solve_arm(p: Dictionary,s: String,chest: int,forced: Vector3,forced_axis: Vector3) -> void:
	var collar: int=id["clavicle_"+s];var upper: int=id["upperarm_"+s];var lower: int=id["lowerarm_"+s];var hand: int=id["hand_"+s]
	var side:=1.0 if s=="l" else -1.0
	place(collar);turn[collar]=turn[chest]
	var a: float=(rest[lower].origin-rest[upper].origin).length();var b: float=(rest[hand].origin-rest[lower].origin).length()
	var free:=not forced.is_finite() and not p.has("h"+s)
	var goal:=forced if forced.is_finite() else Vector3.ZERO
	var neutral: Vector3=at[collar]+turn[collar]*(rest[upper].origin-rest[collar].origin)
	if not forced.is_finite():
		goal=p["h"+s] if p.has("h"+s) else neutral+turn[chest]*((p.get("a"+s,Vector3(side*0.06,-0.55,0.07)) as Vector3))
	# The shoulder blade follows a high or far reach.
	var reach:=(turn[chest].transposed()*(goal-neutral))/(a+b)
	var blade:=v3(p,"s"+s)
	var raise:=clampf(reach.y*24.0,-11.0,24.0)+blade.y
	var forward:=clampf(reach.z*17.0-3.0,-9.0,15.0)+blade.x
	turn[collar]=turn[chest]*Basis(Vector3.BACK,deg_to_rad(raise*side))*Basis(Vector3.UP,deg_to_rad(-forward*side))
	place(upper)
	var axis:=forced_axis if forced_axis!=Vector3.ZERO else v3(p,"d"+s)
	var pole: Vector3=p.get("e"+s,Vector3(side*0.42,-0.75,-0.5))
	if free:pole=turn[chest]*pole
	var grip: Transform3D=grip_local[s]
	var u0: Vector3=rest[lower].origin-rest[upper].origin;var l0: Vector3=rest[hand].origin-rest[lower].origin
	var hinge0:=Vector3.BACK   # at rest the elbow folds forward
	var wrist:=goal
	var hand_turn:=Basis.IDENTITY
	var r: Array=[]
	var grip_offset:=Vector3.ZERO
	for step in 5:
		wrist=goal-grip_offset
		r=bend(at[upper],wrist,a,b,pole)
		var elbow: Vector3=r[0]
		var fore:=(Vector3(r[1])-elbow).normalized()
		# The inside of the elbow looks away from the pole.
		var inner: Vector3=-(r[2] as Vector3)
		var lower_free:=carry(l0,hinge0,fore,inner)
		if axis!=Vector3.ZERO:
			var y:=axis.normalized()
			# The knuckles follow the forearm round the shaft; along a shaft in line with the arm
			# the inside of the elbow decides, so the fist never flips over.
			var x:=(fore-y*fore.dot(y))+(inner-y*inner.dot(y))*0.22
			x=x.normalized() if x.length_squared()>1e-6 else inner
			var spin:=v3(p,"x"+s)
			if spin!=Vector3.ZERO:
				var edge:=spin.cross(y)
				if edge.length_squared()>0.01:
					# The edge leads as far as the wrist can follow it: turned back towards the
					# forearm just enough.
					edge=(edge.normalized()+x*0.2).normalized()
					var limit_:=float(p.get("wrist",76.0))-4.0;var away:=edge.signed_angle_to(x,y)
					var low:=0.0;var high:=1.0
					if rad_to_deg(edge.angle_to(fore))<=limit_:high=0.0
					else:
						for halve in 9:
							var u:=(low+high)*0.5
							if rad_to_deg(edge.rotated(y,away*u).angle_to(fore))<=limit_:high=u
							else:low=u
					x=edge.rotated(y,away*high)
			var want:=Basis(x,y,x.cross(y))
			# bone_global = want * grip_local^-1 ; turn = bone_global * rest^-1
			hand_turn=want*(grip.basis.transposed())*(rest[hand].basis.orthonormalized().transposed())
			# A wrist bends at most about 75 degrees away from the forearm.
			var bent:=(hand_turn*l0.normalized()).angle_to(fore)
			var most:=deg_to_rad(float(p.get("wrist",76.0)))
			if bent>most:
				var fix_axis:=(hand_turn*l0.normalized()).cross(fore)
				if fix_axis.length_squared()>1e-9:hand_turn=Basis(fix_axis.normalized(),bent-most)*hand_turn
		else:
			var twist:=float(p.get("u"+s,0.0))
			# rest: palm down, thumb forward; hanging arm with the thumb forward = 0
			hand_turn=Basis(fore,deg_to_rad(twist*side))*lower_free
		var w:=v3(p,"w"+s)
		if w!=Vector3.ZERO:
			var f: Vector3=(hand_turn*l0).normalized();var thumb: Vector3=hand_turn*Vector3.BACK
			thumb=(thumb-f*thumb.dot(f)).normalized()
			hand_turn=Basis(thumb,deg_to_rad(w.x*side))*Basis(thumb.cross(f),deg_to_rad(w.y*side))*hand_turn
		grip_offset=hand_turn*(rest[hand].basis.orthonormalized()*grip.origin)
	var elbow: Vector3=r[0];var end: Vector3=r[1]
	var inner: Vector3=-(r[2] as Vector3)
	turn[upper]=carry(u0,hinge0,elbow-at[upper],inner)
	var plain:=carry(l0,hinge0,end-elbow,inner)
	# The forearm takes half of the hand's twist.
	var rel:=(plain.transposed()*hand_turn).get_rotation_quaternion()
	var line:=l0.normalized()
	var part:=Vector3(rel.x,rel.y,rel.z).dot(line)
	var angle:=2.0*atan2(part,rel.w);angle=wrapf(angle,-PI,PI)
	# A wrapped half-angle jumps by 198 degrees when the palm rolls
	# through +/- PI. Return the twist smoothly to neutral at that seam.
	var share:=0.55*(1.0-smoothstep(1.65,PI,absf(angle)))
	turn[lower]=plain*Basis(line,angle*share)
	at[lower]=elbow;at[hand]=end;turn[hand]=hand_turn
	miss[s]=wrist-end if (wrist-end).length()>0.002 and not free else Vector3.ZERO
	fingers(p,s)

func fingers(p: Dictionary,s: String) -> void:
	var g:=clampf(float(p.get("g"+s,0.25)),0.0,1.0)
	var i:=0
	for finger in FINGERS:
		var spread:=0.88+0.06*i
		for n in 3:
			var b: int=id["%s_0%d_%s"%[finger,n+1,s]]
			place(b)
			var most: float=[74.0,92.0,58.0][n]
			turn[b]=turn[parent[b]]*Basis(curl_axis[b],deg_to_rad(most*g*spread))
		follow(id["%s_04_leaf_%s"%[finger,s]]);i+=1
	for n in 3:
		var b: int=id["thumb_0%d_%s"%[n+1,s]];place(b)
		turn[b]=turn[parent[b]]*Basis(curl_axis[b],deg_to_rad([26.0,38.0,44.0][n]*g))
	follow(id["thumb_04_leaf_"+s])

func local_rotation(bone: int) -> Quaternion:
	var p:=parent[bone]
	var g:=turn[bone]*rest[bone].basis
	var pg:=turn[p]*rest[p].basis if p>=0 else Basis.IDENTITY
	return (pg.inverse()*g).orthonormalized().get_rotation_quaternion().normalized()

func pelvis_position() -> Vector3:
	var b: int=id["pelvis"];var p:=parent[b]
	return (Transform3D(turn[p]*rest[p].basis,at[p]).affine_inverse())*at[b]

## The same moment for the thirteen bones of the simple soldier figures, each relative to its parent.
## Their arms hang down at rest and what they hold continues the hand (-Y), its upper side towards +Z.
const Rig:=preload("res://scripts/human_rig.gd")
const FIGURE:={"B":"","C":"B","H":"C","UR":"C","FR":"UR","HR":"FR","UL":"C","FL":"UL","HL":"FL","TL":"B","SL":"TL","TR":"B","SR":"TR"}
const LIMBS:={"U":["upperarm_","lowerarm_","upperArm_"],"F":["lowerarm_","hand_","forearm_"],"T":["thigh_","calf_","thigh_"],"S":["calf_","foot_","shin_"]}
func figure(aimed: Array) -> Dictionary:
	var g: Dictionary={"B":turn[id["pelvis"]],"C":turn[id["spine_03"]],"H":turn[id["Head"]]}
	for part: String in LIMBS:
		for S: String in ["L","R"]:
			var names: Array=LIMBS[part];var s:=S.to_lower();var b: int=id[names[0]+s]
			var dir: Vector3=(rest[id[names[1]+s]].origin-rest[b].origin).normalized()
			g[part+S]=turn[b]*Basis(Rig._arc(dir,(Rig.REFERENCE_DIR[names[2]+S] as Vector3).normalized())).inverse()
	for S: String in ["L","R"]:
		var s:=S.to_lower();var hand: int=id["hand_"+s]
		var grip_:=(turn[hand]*rest[hand].basis.orthonormalized()*(grip_local[s] as Transform3D).basis).orthonormalized()
		g["H"+S]=Basis(-grip_.z,-grip_.x,grip_.y) if S in aimed else Basis(grip_.z,-grip_.y,grip_.x)
	var out: Dictionary={}
	for short in FIGURE:
		var up: String=FIGURE[short]
		out[short]=((g[up] as Basis).transposed()*(g[short] as Basis) if up!="" else g[short] as Basis).orthonormalized().get_rotation_quaternion()
	return out
