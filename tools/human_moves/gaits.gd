extends RefCounted
## Ways of getting around. One cycle is two steps; the left heel lands at 0.
## "stride" is the ground covered in one cycle (metres in skeleton space); HumanClips.STRIDES repeats
## it so that the feet stay where they land at any speed.
const M:=preload("res://tools/human_moves/motion.gd")
const TOE:=Vector2(-0.071,0.143)     # ball of the foot seen from the ankle (y, z)
const HEEL:=Vector2(-0.086,-0.045)

## Strides shared with HumanClips.STRIDES (which multiplies them by the size of the person).
const STRIDE:={"walk":1.62,"walk_carry":1.36,"walk_shoulder":1.42,"walk_water":1.24,"walk_tool":1.6,"walk_staff":1.42,"walk_elder":0.98,"walk_formal":1.6,
	"walk_patrol":1.5,"walk_hurt":1.0,"walk_plough":1.2,"sneak":1.12,"jog":2.75,"jog_armed":2.7,"sprint":3.7,"panic":3.3,"skip":2.0,"crew_haul":1.0,"walk_lead":1.45}

static func pitch_offset(deg: float) -> Vector2:
	var a:=deg_to_rad(deg);var p:=TOE if deg>0.0 else HEEL
	return p-Vector2(p.x*cos(a)-p.y*sin(a),p.x*sin(a)+p.y*cos(a))

static func ramp(p: float,points: Array) -> float:
	for i in range(1,points.size()):
		if p<=points[i][0]:
			var u: float=(p-points[i-1][0])/maxf(1e-6,points[i][0]-points[i-1][0])
			u=u*u*(3.0-2.0*u)
			return lerpf(points[i-1][1],points[i][1],u)
	return points[-1][1]

## Foot at phase p (0 = this foot lands): [height, forward, pitch].
static func foot(p: float,o: Dictionary) -> Array:
	var s: float=o.stance;var stride: float=o.stride
	var front: float=stride*s*float(o.get("front",0.47))
	var land:=float(o.get("land",-20.0));var push:=float(o.get("push",46.0))
	var z:=0.0;var y:=0.0;var pitch:=0.0
	if p<=s:
		z=front-stride*p
		var u:=p/s
		pitch=ramp(u,[[0.0,land],[0.16,0.0],[float(o.get("heel_off",0.6)),0.0],[1.0,push]])
	else:
		var u:=(p-s)/(1.0-s);var h:=1.0-s
		var a:=front-stride*s;var b:=front;var m:=-stride*h
		z=(2*u*u*u-3*u*u+1)*a+(u*u*u-2*u*u+u)*m+(-2*u*u*u+3*u*u)*b+(u*u*u-u*u)*m
		var kick:=float(o.get("kick",0.0))
		y=float(o.lift)*pow(sin(PI*pow(u,0.8)),1.3)+kick*pow(sin(PI*clampf(u/0.72,0,1)),1.6)
		pitch=ramp(u,[[0.0,push],[0.2,push*1.18+kick*60.0],[0.72,float(o.get("toe_up",-6.0))],[0.9,land*1.05],[1.0,land]])
	var off:=pitch_offset(pitch)
	return [y+off.x,z+off.y,pitch]

static func gait(o: Dictionary) -> Dictionary:
	return {"len":o.get("len",1.0),"loop":true,"rate":o.get("rate",30.0),"at":func(p: float) -> Dictionary:
		var out: Dictionary={}
		var l:=foot(fposmod(p,1.0),o);var r:=foot(fposmod(p+0.5,1.0),o)
		var limp:=float(o.get("limp",0.0))
		var width:=float(o.get("width",-0.035));var bias:=float(o.get("z",0.0))
		out.fl=Vector3(width,l[0],l[1]+bias);out.fr=Vector3(-width,r[0],r[1]*(1.0-limp*0.35)+bias)
		out.tl=Vector3(l[2],float(o.get("toes",7.0)),0);out.tr=Vector3(r[2],-float(o.get("toes",7.0)),0)
		var mid: float=o.stance*0.5
		var c:=cos(TAU*(p-mid));var bounce:=cos(TAU*2.0*(p-mid-float(o.get("bob_at",0.0))))
		out.hip=Vector3(float(o.get("sway",0.022))*c,-float(o.get("sink",0.03))+float(o.get("bob",0.018))*bounce-limp*0.05*maxf(0.0,-c),float(o.get("surge",0.0))*sin(TAU*2.0*p))
		var yaw:=float(o.get("twist",6.0));var roll:=float(o.get("roll",3.5))
		var w:=cos(TAU*(p-0.02))
		out.tilt=Vector3(float(o.get("lean",3.0)),-yaw*w,roll*c+limp*7.0*maxf(0.0,-c))
		var chest:=float(o.get("chest",1.7))
		out.sp=Vector3(float(o.get("back",1.0))+1.2*bounce,yaw*chest*cos(TAU*(p-0.05)),-roll*1.15*c+float(o.get("side",0.0)))
		out.nk=Vector3(float(o.get("chin",-3.0))-1.2*bounce,-yaw*(chest-1.0)*w,roll*0.25*c)
		for s in ["l","r"]:
			var side:=1.0 if s=="l" else -1.0
			var u:=-side*cos(TAU*(p-float(o.get("arm_lag",0.04))))   # left arm goes forward with the right leg
			u=u*float(o.get("swing",1.0))
			var f: Vector3=o.get("arm_front",Vector3(-0.01,-0.545,0.19));var b: Vector3=o.get("arm_back",Vector3(0.075,-0.55,-0.13))
			var a:=b.lerp(f,0.5+0.5*u);a.y-=(1.0-u*u)*float(o.get("arm_dip",0.03))
			out["a"+s]=Vector3(a.x*side,a.y,a.z);out["u"+s]=float(o.get("palm",22.0));out["g"+s]=float(o.get("fist",0.3))
			out["e"+s]=o.get("elbow",Vector3(0.35,-0.35,-1.0))*Vector3(side,1,1)
			out["s"+s]=Vector3(u*5.0,1.5*bounce,0)
		if o.has("hold"):
			var hold: Variant=o.hold.call(p,out) if o.hold is Callable else o.hold
			out.merge(hold,true)
		return out}

static func clips(who: String) -> Dictionary:
	var female:=who=="woman";var child:=who=="child"
	var S:=STRIDE
	var walk:={"stance":0.62,"stride":S.walk,"lift":0.045,"len":1.12,"sway":0.02 if female else 0.028,"roll":5.5 if female else 3.2,"twist":7.5 if female else 5.0,
		"width":-0.062 if female else -0.03,"toes":3.0 if female else 8.0,"arm_front":Vector3(-0.02,-0.545,0.17) if female else Vector3(0.0,-0.54,0.21),
		"arm_back":Vector3(0.10,-0.55,-0.14) if female else Vector3(0.09,-0.545,-0.15),"back":-1.0 if female else 1.5,"bob":0.017 if female else 0.02}
	if child:walk.merge({"bob":0.032,"lift":0.075,"twist":8.0,"swing":1.0,"arm_front":Vector3(0.02,-0.50,0.27),"arm_back":Vector3(0.12,-0.52,-0.22),"chin":-7.0,"len":0.9,"lean":2.0},true)
	var c: Dictionary={}
	c.walk=gait(walk)
	c.walk_formal=gait(M.with(walk,{"stride":S.walk_formal,"lift":0.08,"back":-3.0,"chin":-1.0,"lean":1.0,"arm_front":Vector3(-0.02,-0.50,0.30),"arm_back":Vector3(0.05,-0.545,-0.17),"fist":0.75,"palm":10.0,"toes":4.0}))
	# old people: short flat steps, bent back, small arms
	c.walk_elder=gait(M.with(walk,{"stride":S.walk_elder,"stance":0.68,"lift":0.02,"push":24.0,"land":-7.0,"sink":0.055,"bob":0.008,"lean":9.0,"back":17.0,"chin":-19.0,"twist":3.0,"len":1.35,
		"arm_front":Vector3(0.0,-0.52,0.19),"arm_back":Vector3(0.05,-0.53,0.02),"sway":0.034,"width":0.005}))
	# a staff planted beside every other step
	c.walk_staff=gait(M.with(walk,{"stride":S.walk_staff,"lean":5.0,"back":4.0,"len":1.2,"hold":func(p: float,_o: Dictionary) -> Dictionary:
		var q:=fposmod(p-0.42,1.0)   # the staff touches down with the right foot's opposite step
		var z:=0.0;var y:=0.0
		if q<0.62:z=0.40-S.walk_staff*q*0.72
		else:
			var u:=(q-0.62)/0.38;u=u*u*(3-2*u);z=lerpf(0.40-S.walk_staff*0.62*0.72,0.40,u);y=0.07*sin(PI*u)
		return {"hr":Vector3(-0.33,1.08+y,z*0.72+0.12),"dr":Vector3(0.02,1.0,-0.12+z*0.42),"gr":0.9,"er":Vector3(-0.8,-0.7,-0.3)}}))
	# spear or tool upright at the side
	c.walk_patrol=gait(M.with(walk,{"stride":S.walk_patrol,"back":-1.0,"chin":-1.0,"len":1.16,"hold":func(p: float,_o: Dictionary) -> Dictionary:
		var b:=cos(TAU*2.0*(p-0.31))
		return {"ar":Vector3(-0.085,-0.36+0.008*b,0.23),"dr":Vector3(0.0,1.0,0.10+0.03*b),"gr":0.92,"er":Vector3(-0.35,-0.7,-0.8)}}))
	# axe, pick, hoe or oar across the right shoulder
	c.walk_tool=gait(M.with(walk,{"stride":S.walk_tool,"hold":func(p: float,_o: Dictionary) -> Dictionary:
		var b:=cos(TAU*2.0*(p-0.31))
		return {"ar":Vector3(-0.05,-0.21+0.008*b,0.29),"dr":Vector3(0.10,0.62,-0.78),"gr":0.92,"er":Vector3(-0.35,-1.0,0.1),"sr":Vector3(0,5,0)}}))
	# load hugged in front with both arms
	c.walk_carry=gait(M.with(walk,{"stride":S.walk_carry,"stance":0.65,"lean":-4.0,"back":-5.0,"chin":4.0,"sink":0.05,"bob":0.012,"twist":4.0,"len":1.1,"width":0.0,"hold":func(p: float,_o: Dictionary) -> Dictionary:
		var b:=cos(TAU*2.0*(p-0.29));var x:=0.012*cos(TAU*(p-0.31))
		return {"al":Vector3(-0.10+x,-0.335+0.01*b,0.33),"ar":Vector3(0.10+x,-0.335+0.01*b,0.33),"ul":-62.0,"ur":-62.0,"gl":0.42,"gr":0.42,
			"el":Vector3(0.75,-1.0,-0.2),"er":Vector3(-0.75,-1.0,-0.2)}}))
	# timber or sack on the shoulder, one hand steadying it, the other free
	c.walk_shoulder=gait(M.with(walk,{"stride":S.walk_shoulder,"stance":0.65,"sink":0.05,"lean":4.0,"side":-5.0,"twist":3.5,"bob":0.013,"len":1.12,"hold":func(p: float,_o: Dictionary) -> Dictionary:
		var b:=cos(TAU*2.0*(p-0.29))
		return {"ar":Vector3(0.02,0.10+0.006*b,0.24),"ur":60.0,"gr":0.45,"er":Vector3(-0.7,-0.6,0.3),"sr":Vector3(0,9,0),"nk":Vector3(-1,0,-9)}}))
	# full bucket in the right hand: the body leans away and the arm hangs heavy
	c.walk_water=gait(M.with(walk,{"stride":S.walk_water,"stance":0.66,"sink":0.04,"side":9.0,"bob":0.011,"len":1.06,"hold":func(p: float,_o: Dictionary) -> Dictionary:
		var w:=sin(TAU*2.0*p)
		return {"ar":Vector3(-0.10,-0.575,0.03+0.014*w),"dr":Vector3(0.0,0.05,1.0),"gr":1.0,"sr":Vector3(0,-6,0),
			"al":Vector3(0.24,-0.47,0.05-0.05*cos(TAU*p)),"gl":0.15}}))
	# hands on the plough: the whole body pushes
	c.walk_plough=gait(M.with(walk,{"stride":S.walk_plough,"stance":0.67,"lean":14.0,"back":6.0,"chin":-14.0,"sink":0.07,"bob":0.01,"lift":0.07,"len":1.15,"z":-0.05,"width":0.02,"hold":func(p: float,_o: Dictionary) -> Dictionary:
		var j:=0.012*sin(TAU*3.0*p)
		return {"hl":Vector3(0.23,0.92+j,0.47),"hr":Vector3(-0.23,0.92-j,0.47),"dl":Vector3(-0.25,0.35,-1.0),"dr":Vector3(0.25,0.35,-1.0),"gl":1.0,"gr":1.0,
			"el":Vector3(0.8,-0.3,-0.6),"er":Vector3(-0.8,-0.3,-0.6)}}))
	c.walk_hurt=gait(M.with(walk,{"stride":S.walk_hurt,"stance":0.66,"limp":1.0,"lean":8.0,"back":10.0,"chin":-10.0,"sink":0.05,"lift":0.025,"len":1.3,"hold":func(p: float,_o: Dictionary) -> Dictionary:
		return {"ar":Vector3(0.22,-0.33,0.17),"ur":70.0,"gr":0.3,"er":Vector3(-0.8,-0.6,0.0),"al":Vector3(0.16,-0.52,0.08+0.08*cos(TAU*p))}}))
	# hunters: low, slow, the foot tested before it takes weight
	c.sneak=gait(M.with(walk,{"stride":S.sneak,"stance":0.7,"lift":0.13,"land":6.0,"toe_up":14.0,"push":26.0,"sink":0.19,"bob":0.012,"lean":24.0,"back":15.0,"chin":-30.0,"len":2.0,"twist":4.0,"width":0.015,"hold":func(p: float,_o: Dictionary) -> Dictionary:
		var b:=sin(TAU*p)
		return {"ar":Vector3(-0.10,-0.34,0.27+0.02*b),"dr":Vector3(0.12,0.2,1.0),"gr":0.9,"er":Vector3(-0.9,-0.4,-0.6),"al":Vector3(0.12,-0.36,0.27-0.03*b),"ul":70.0,"gl":0.15}}))
	var run:={"stance":0.37,"stride":S.jog,"lift":0.09,"kick":0.17,"land":-9.0,"push":50.0,"front":0.40,"heel_off":0.42,"toe_up":4.0,"len":0.74,"sway":0.012,"roll":3.5,"twist":7.0,"width":-0.05,
		"bob":-0.034,"sink":0.075,"lean":9.0,"back":4.0,"chin":-8.0,"arm_front":Vector3(-0.07,-0.17,0.30),"arm_back":Vector3(0.09,-0.36,-0.13),"arm_dip":0.05,"palm":5.0,"fist":0.65,"elbow":Vector3(0.3,-0.75,-1.0),"toes":4.0,"arm_lag":0.02}
	if female:run.merge({"roll":4.5,"arm_front":Vector3(-0.09,-0.16,0.26),"arm_back":Vector3(0.15,-0.33,-0.08),"width":-0.07},true)
	if child:run.merge({"bob":-0.05,"kick":0.22,"arm_front":Vector3(0.0,-0.18,0.33),"arm_back":Vector3(0.2,-0.38,-0.17)},true)
	c.jog=gait(run)
	c.jog_armed=gait(M.with(run,{"stride":S.jog_armed,"hold":func(p: float,_o: Dictionary) -> Dictionary:
		var b:=cos(TAU*2.0*p)
		return {"ar":Vector3(-0.09,-0.42+0.012*b,0.10),"dr":Vector3(0.05,0.12,1.0),"gr":0.95,"er":Vector3(-0.5,-0.4,-1.0)}}))
	c.sprint=gait(M.with(run,{"stride":S.sprint,"stance":0.29,"lift":0.13,"kick":0.27,"front":0.36,"len":0.62,"lean":17.0,"back":5.0,"chin":-15.0,"push":58.0,"bob":-0.03,"sink":0.09,"twist":9.0,
		"arm_front":Vector3(-0.09,-0.06,0.36),"arm_back":Vector3(0.11,-0.37,-0.26),"fist":0.4}))
	# fleeing: arms thrown about, the head turned back over the shoulder now and then
	c.panic=gait(M.with(run,{"stride":S.panic,"stance":0.31,"lift":0.12,"kick":0.2,"front":0.38,"len":0.6,"lean":13.0,"back":-4.0,"chin":-4.0,"twist":11.0,"hold":func(p: float,_o: Dictionary) -> Dictionary:
		var a:=sin(TAU*p);var b:=cos(TAU*p)
		return {"al":Vector3(0.21,0.16+0.13*a,0.26+0.07*b),"ar":Vector3(-0.21,0.16-0.13*a,0.26-0.07*b),"ul":35.0,"ur":35.0,"gl":0.12,"gr":0.12,"el":Vector3(1,-0.5,-0.1),"er":Vector3(-1,-0.5,-0.1),"nk":Vector3(-9,22*a,0)}}))
	c.skip=gait(M.with(run,{"stride":S.skip,"stance":0.44,"lift":0.2,"kick":0.03,"len":0.78,"lean":1.0,"back":-3.0,"chin":-6.0,"bob":-0.06,"front":0.45,"swing":1.0,"arm_front":Vector3(0.09,-0.28,0.42),"arm_back":Vector3(0.22,-0.45,-0.3),"fist":0.25}))
	return c
