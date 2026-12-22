extends RefCounted
## Movements of four-legged animals. Every movement is described by where the hooves or paws are, how the
## trunk is carried and what neck, head, ears and tail do; the legs are bent to fit (hock and stifle
## together, knee and elbow together), so that feet stay on the ground and joints bend the right way.
const RATE:=24.0
const FEET:=["f_l","f_r","h_l","h_r"]

class Rig:
	var skeleton: Skeleton3D
	var rest: Dictionary={}
	var parent: Dictionary={}
	var at: Dictionary={}      # places in the pose being solved
	var turn: Dictionary={}    # turns from rest, in the space of the animal
	var order: Array=[]
	var muzzle: Vector3
	var tall: float             # height of the hip
	var trunk_low: float        # height of the belly when standing
	var short:=0.0             # how far a hoof failed to reach the ground it should stand on
	func _init(s: Skeleton3D,mouth: Vector3) -> void:
		skeleton=s;muzzle=mouth
		for i in s.get_bone_count():
			var n:=s.get_bone_name(i);order.append(n);rest[n]=s.get_bone_global_rest(i).origin
			parent[n]=s.get_bone_name(s.get_bone_parent(i)) if s.get_bone_parent(i)>=0 else ""
		trunk_low=float(s.get_meta("belly",0.0))
		tall=rest["h_thigh_l"].y if rest.has("h_thigh_l") else rest["thigh_l"].y
	func has(n: String) -> bool:return rest.has(n)
	func put(n: String,b: Basis) -> void:
		var p: String=parent[n]
		at[n]=at[p]+(turn[p] as Basis)*(rest[n]-rest[p]) if p!="" else rest[n]
		turn[n]=b
	func follow(n: String,own: Basis=Basis.IDENTITY) -> void:put(n,(turn[parent[n]] as Basis)*own)

static func rx(a: float) -> Basis:return Basis(Vector3.RIGHT,a)
static func euler(v: Vector3) -> Basis:   # degrees: x nose down, y turn to the left, z roll
	return Basis(Vector3.UP,deg_to_rad(v.y))*Basis(Vector3.RIGHT,deg_to_rad(v.x))*Basis(Vector3.BACK,deg_to_rad(v.z))

## p: hip (offset), body (turn of the pelvis), loin, chest, neck1, neck2, head (turns in degrees), jaw, ears,
## tail1..3, and for every foot: f_l = [toe offset from rest, pitch of the foot in degrees, how freely the wrist folds].
static func solve(r: Rig,p: Dictionary) -> void:
	r.at.clear();r.turn.clear()
	r.put("root",Basis.IDENTITY)
	r.at["root"]=p.get("hip",Vector3.ZERO)
	r.put("pelvis",euler(p.get("body",Vector3.ZERO)))
	for n in ["loin","chest","neck1","neck2","head"]:r.follow(n,euler(p.get(n,Vector3.ZERO)))
	for n in ["tail1","tail2","tail3"]:r.follow(n,euler(p.get(n,Vector3.ZERO)))
	if r.has("jaw"):r.follow("jaw",euler(Vector3(p.get("jaw",0.0),0,0)))
	for s in ["l","r"]:
		var e: Vector3=p.get("ear_"+s,Vector3.ZERO);r.follow("ear_"+s,euler(e if s=="l" else Vector3(e.x,-e.y,-e.z)))
	var k:=1
	while r.has("trunk%d"%k):
		r.follow("trunk%d"%k,euler(p.get("trunk%d"%k,Vector3.ZERO)));k+=1
	for f in FEET:
		var spec: Array=p.get(f,[Vector3.ZERO,0.0,0.3]);leg(r,f.left(1),f.right(1),spec)
	r.at["root"]=p.get("hip",Vector3.ZERO)

static func leg(r: Rig,key: String,side: String,spec: Array) -> void:
	var names:=(["f_scapula_","f_upper_","f_fore_","f_cannon_","f_foot_","f_toe_"] if key=="f" else ["h_thigh_","h_shin_","h_cannon_","h_foot_","h_toe_"]).map(func(n):return n+side)
	var toe: String=names.back();var foot: String=names[-2]
	var pitch:=rx(deg_to_rad(float(spec[1])))
	var goal: Vector3=r.rest[toe]+(spec[0] as Vector3)-pitch*(r.rest[toe]-r.rest[foot])
	var first:=0
	if key=="f":
		var top: String=names[0];var base: Vector3=r.at["chest"]+(r.turn["chest"] as Basis)*(r.rest[top]-r.rest["chest"])
		var d0: Vector3=r.rest[foot]-r.rest[top];var d1:=goal-base
		var swing:=atan2(-d1.z,-d1.y)-atan2(-d0.z,-d0.y)
		r.put(top,Basis(Vector3.RIGHT,clampf(swing*0.34,-0.36,0.36))*(r.turn["chest"] as Basis));first=1
	var a: String=names[first];var b: String=names[first+1];var c: String=names[first+2]
	r.put(a,Basis.IDENTITY)
	var from: Vector3=r.at[a];var d:=goal-from
	var v1: Vector3=r.rest[b]-r.rest[a];var v2: Vector3=r.rest[c]-r.rest[b];var v3: Vector3=r.rest[foot]-r.rest[c]
	# sideways reach first, then everything happens in the plane of the leg
	var side0:=v1.x+v2.x+v3.x
	var roll:=atan2(d.x-side0,maxf(0.05,-d.y))
	var tilt:=Basis(Vector3.BACK,roll)
	d=tilt.transposed()*d
	var want:=Vector2(d.y,d.z).length()
	var fold:=float(spec[2])
	var bend:=func(q: float) -> Array:
		if key=="h":return [0.0,1.22*q,(1.22-1.30)*q]
		return [0.30*q,-0.95*q+0.0,(-0.95+(1.15+1.15*fold if q>0.0 else 0.10))*q] if fold>0.5 else [0.42*q,-0.92*q,(-0.92+(1.02 if q>0.0 else 0.10))*q]
	var length:=func(q: float) -> float:
		var t: Array=bend.call(q);var s:=rx(t[0])*v1+rx(t[1])*v2+rx(t[2])*v3;return Vector2(s.y,s.z).length()
	var lo:=-0.42;var hi:=1.75
	if want>=length.call(lo):hi=lo;r.short=maxf(r.short,(want-length.call(lo))/r.tall)
	else:
		for i in 26:
			var m:=(lo+hi)*0.5
			if length.call(m)>want:lo=m
			else:hi=m
	var t: Array=bend.call(hi);var sum:=rx(t[0])*v1+rx(t[1])*v2+rx(t[2])*v3
	var whole:=atan2(-d.z,-d.y)-atan2(-sum.z,-sum.y)
	r.turn[a]=tilt*rx(whole+t[0]);r.put(b,tilt*rx(whole+t[1]));r.put(c,tilt*rx(whole+t[2]));r.put(foot,pitch);r.put(toe,pitch)

static func bake(r: Rig,seconds: float,loop: bool,pose: Callable,kind:="") -> Animation:
	var clip:=Animation.new();clip.length=seconds;clip.loop_mode=Animation.LOOP_LINEAR if loop else Animation.LOOP_NONE
	var count:=maxi(8,int(ceil(seconds*RATE)));var bones: Array=r.order.filter(func(n):return n!="root")
	var rows: Array=[];var lifts: Array=[]
	for k in count+1:
		if kind=="bird":bird_solve(r,pose.call(float(k)/count))
		else:solve(r,pose.call(float(k)/count))
		var row: Array=[]
		for n in bones:row.append(((r.turn[r.parent[n]] as Basis).transposed()*(r.turn[n] as Basis)).orthonormalized().get_rotation_quaternion())
		rows.append(row);lifts.append(r.at["root"])
	for i in bones.size():
		var track:=clip.add_track(Animation.TYPE_ROTATION_3D);clip.track_set_path(track,NodePath("Skeleton3D:"+bones[i]))
		var kept:=-1
		for k in count+1:
			var needed:=k==0 or k==count
			if not needed:
				var next: Quaternion=rows[k+1][i]
				for j in range(kept+1,k+1):
					if (rows[kept][i] as Quaternion).slerp(next,float(j-kept)/(k+1-kept)).angle_to(rows[j][i])>0.005:needed=true;break
			if needed:clip.rotation_track_insert_key(track,clip.length*k/count,rows[k][i]);kept=k
	var move:=clip.add_track(Animation.TYPE_POSITION_3D);clip.track_set_path(move,NodePath("Skeleton3D:root"))
	for k in count+1:clip.position_track_insert_key(move,clip.length*k/count,lifts[k])
	return clip

static func soft(a: float,b: float,x: float) -> float:
	var t:=clampf((x-a)/(b-a),0,1);return t*t*(3-2*t)
static func hump(c: float,w: float,x: float) -> float:   # one bump on a looped line
	var d:=fposmod(x-c+0.5,1.0)-0.5;return exp(-d*d/(w*w))

## Foot of a gait at phase p (0 = it lands): offset and pitch.
static func step(p: float,o: Dictionary) -> Array:
	var s: float=o.stance;var stride: float=o.stride;var front: float=stride*s*0.5+float(o.get("ahead",0.0))
	if p<=s:
		var u:=p/s;return [Vector3(0,0,front-stride*p),soft(0.62,1.0,u)*float(o.push),0.2]
	var u:=(p-s)/(1.0-s);var a:=front-stride*s;var b:=front;var m:=-stride*(1.0-s)
	var z:=(2*u*u*u-3*u*u+1)*a+(u*u*u-2*u*u+u)*m+(-2*u*u*u+3*u*u)*b+(u*u*u-u*u)*m
	var y: float=o.lift*pow(sin(PI*pow(u,0.82)),1.25)
	var pitch:=lerpf(float(o.push),float(o.flick),soft(0.0,0.32,u))*(1.0-soft(0.45,0.86,u))-float(o.get("reach",8.0))*soft(0.55,0.85,u)*(1.0-soft(0.90,1.0,u))
	return [Vector3(0,y,z),pitch,1.0]

static func feet(p: float,phases: Array,f: Dictionary,h: Dictionary) -> Dictionary:
	var out: Dictionary={}
	for i in 4:
		var o:=f if i<2 else h;out[FEET[i]]=step(fposmod(p-float(phases[i]),1.0),o)
	return out

static func add(a: Dictionary,b: Dictionary) -> Dictionary:a.merge(b,true);return a

## The neck lowered until the mouth is at a given height (metres).
static func reach_down(r: Rig,base: Dictionary,height: float,share: Vector3) -> float:
	var mouth:=func(m: float) -> float:
		var p:=base.duplicate(true);p.neck1=Vector3(share.x*m,0,0);p.neck2=Vector3(share.y*m,0,0);p.head=Vector3(share.z*m,0,0);solve(r,p)
		return (r.at["head"]+(r.turn["head"] as Basis)*(r.muzzle-r.rest["head"])).y
	var lo:=0.0;var hi:=0.0;var best:=INF
	for i in 21:
		var y: float=mouth.call(i*0.055)
		if y<best:best=y;hi=i*0.055
	if best>=height:return hi+10.0   # cannot reach
	for i in 18:
		var m:=(lo+hi)*0.5
		if mouth.call(m)>height:lo=m
		else:hi=m
	return hi

static func library(skeleton: Skeleton3D,name: String,move: Dictionary,muzzle:=Vector3.ZERO) -> AnimationLibrary:
	if str(move.get("type",""))=="bird":return bird(skeleton)
	var r:=Rig.new(skeleton,muzzle);var L:=r.tall;var out:=AnimationLibrary.new();var strides: Dictionary={}
	var kind:=str(move.get("type","hoof"));var paw:=kind=="paw" or kind=="hop";var heavy:=float(move.get("heavy",0.0));var light:=float(move.get("light",0.0));var flex:=float(move.get("flex",1.0))
	var slow:=sqrt(L/1.17)*(1.0+heavy*0.12)       # small animals step faster
	var push:=26.0 if kind=="column" else 44.0 if paw else 40.0
	var tail_swish:=func(p: float,n: float,size: float) -> Dictionary:
		var t: Dictionary={}
		for i in 3:t["tail%d"%(i+1)]=Vector3(0,sin(TAU*(p*n-i*0.13))*size*(1.0+i*0.4),0) if paw else Vector3(0,0,sin(TAU*(p*n-i*0.13))*size*(1.0+i*0.35))
		return t
	# ---- walk
	var walk:={"stance":0.63,"stride":L*(1.28 if kind!="column" else 0.95),"lift":L*0.095*(1.0+light*0.3),"push":push,"flick":push*1.75}
	var phases:=[0.25,0.75,0.0,0.5] if float(move.get("pace",0.0))==0.0 else [0.10,0.60,0.0,0.5]
	var stroll:=func(p: float) -> Dictionary:
		var q:=feet(p,phases,walk,add(walk.duplicate(),{"lift":walk.lift*0.85}))
		var two:=cos(TAU*2.0*(p-0.09));var one:=cos(TAU*(p-0.31))
		q.hip=Vector3(0.010*L*one,-0.012*L+0.010*L*two,0);q.body=Vector3(0.6*cos(TAU*2.0*(p-0.2)),2.6*sin(TAU*(p+0.02)),2.0*one)
		q.loin=Vector3(0,-2.4*sin(TAU*(p+0.02)),-1.6*one);q.chest=Vector3(0,-2.0*sin(TAU*(p+0.05)),-0.8*one)
		var nod:=cos(TAU*2.0*(p-0.34));q.neck1=Vector3(3.0+3.2*nod,0.8*one,0);q.neck2=Vector3(-1.0+1.6*nod,1.0*one,0);q.head=Vector3(-2.0-3.0*nod,0,0)
		q.merge(tail_swish.call(p,1.0,4.0));q.ear_l=Vector3(0,4.0*nod,0);q.ear_r=Vector3(0,4.0*cos(TAU*2.0*(p-0.4)),0)
		trunk_swing(q,r,p,1.0,5.0);return q
	for attempt in 12:   # steps only as long as the legs reach
		r.short=0.0
		for i in 32:solve(r,stroll.call(i/32.0))
		if r.short<0.002:break
		walk.stride*=0.96
	strides.walk=walk.stride
	out.add_animation("walk",bake(r,1.12*slow,true,stroll))
	# ---- the same, leaning into a yoke or collar
	out.add_animation("pull",bake(r,1.30*slow,true,func(p: float) -> Dictionary:
		var o:=add(walk.duplicate(),{"stance":0.68,"ahead":-0.07*L,"stride":walk.stride*0.92})
		var q:=feet(p,phases,o,add(o.duplicate(),{"lift":walk.lift*0.8}));var two:=cos(TAU*2.0*(p-0.09));var one:=cos(TAU*(p-0.31))
		q.hip=Vector3(0.010*L*one,-0.030*L+0.010*L*two,0.02*L);q.body=Vector3(2.4+0.6*two,1.6*sin(TAU*p),1.8*one);q.loin=Vector3(1.0,-1.6*sin(TAU*p),-1.4*one)
		var nod:=cos(TAU*2.0*(p-0.34));q.neck1=Vector3(14.0+3.6*nod,0,0);q.neck2=Vector3(5.0+2.0*nod,0,0);q.head=Vector3(-8.0-3.0*nod,0,0);q.merge(tail_swish.call(p,1.0,5.0));trunk_swing(q,r,p,1.0,5.0);return q))
	strides.pull=walk.stride*0.92
	# ---- trot
	var trot:={"stance":0.42,"stride":L*(2.15 if kind!="column" else 1.4),"lift":L*0.15,"push":push*1.15,"flick":push*2.1,"reach":12.0}
	strides.trot=trot.stride
	out.add_animation("trot",bake(r,0.70*slow,true,func(p: float) -> Dictionary:
		var q:=feet(p,[0.5,0.0,0.0,0.5],trot,add(trot.duplicate(),{"lift":trot.lift*0.8}));var two:=cos(TAU*2.0*(p-0.46))
		q.hip=Vector3(0,0.004*L+0.030*L*two,0);q.body=Vector3(-0.5,1.8*sin(TAU*p),0);q.loin=Vector3(0,-1.8*sin(TAU*p),0);q.chest=Vector3(0,-1.2*sin(TAU*p),0)
		q.neck1=Vector3(-5.0-1.6*two,0,0);q.neck2=Vector3(1.0,0,0);q.head=Vector3(5.0+1.8*two,0,0);q.merge(tail_swish.call(p,1.0,5.0));q.tail1+=Vector3(14.0 if not paw else 8.0,0,0);trunk_swing(q,r,p,2.0,6.0);return q))
	# ---- gallop
	var fast:={"stance":0.27,"stride":L*(3.5+light*0.6 if kind!="column" else 2.0),"lift":L*0.22,"push":push*1.3,"flick":push*2.5,"reach":16.0,"ahead":0.04*L}
	strides.run=fast.stride
	var beat:=[0.40,0.54,0.02,0.14] if kind!="hop" else [0.52,0.58,0.0,0.02]
	out.add_animation("run",bake(r,0.52*slow*(1.0-light*0.08),true,func(p: float) -> Dictionary:
		var q:=feet(p,beat,fast,add(fast.duplicate(),{"ahead":0.10*L}));var s:=sin(TAU*(p-0.10));var c:=cos(TAU*(p-0.10))
		q.hip=Vector3(0,-0.035*L+0.055*L*cos(TAU*(p-0.86))*(1.0 if kind!="hop" else 1.8),0);q.body=Vector3(5.0*s*(1.0 if kind!="hop" else 2.2),0,1.5*c)
		q.loin=Vector3(-6.0*c*flex,0,0);q.chest=Vector3(-3.5*c*flex-2.0*s,0,-1.0*c);q.neck1=Vector3(12.0+7.0*c-3.0*s,0,0);q.neck2=Vector3(2.0+4.0*c,0,0);q.head=Vector3(-7.0-6.0*c,0,0)
		q.tail1=Vector3(40.0+8.0*c if not paw else 26.0+10.0*c,0,3.0*s);q.tail2=Vector3(12.0+10.0*sin(TAU*(p-0.3)),0,4.0*c);q.tail3=Vector3(6.0*cos(TAU*(p-0.5)),0,4.0*s)
		q.ear_l=Vector3(0,-26.0,0) if not paw else Vector3(-20.0,0,0);q.ear_r=q.ear_l;trunk_swing(q,r,p,1.0,9.0);return q))
	# ---- standing: rests a hind leg, looks about, ears and tail at flies
	out.add_animation("idle",bake(r,8.0,true,func(p: float) -> Dictionary:
		var rest_:=soft(0.10,0.18,p)*(1.0-soft(0.60,0.68,p));var turn:=soft(0.22,0.30,p)*(1.0-soft(0.44,0.52,p))-soft(0.68,0.76,p)*(1.0-soft(0.86,0.94,p));var breath:=sin(TAU*p*3.0)
		var q: Dictionary={"hip":Vector3(0.022*L*rest_,-0.006*L*rest_+0.0015*L*breath,0),"body":Vector3(0,0,-1.8*rest_),"loin":Vector3(0,0,1.4*rest_),"chest":Vector3(0.3*breath,0,0.4*rest_)}
		if not paw and kind!="column":q.h_r=[Vector3(0,0.006*L*rest_,0.05*L*rest_),24.0*rest_,0.2]
		q.neck1=Vector3(4.0*sin(TAU*p)+2.0*rest_,12.0*turn,0);q.neck2=Vector3(2.0*sin(TAU*(p+0.1)),11.0*turn,0);q.head=Vector3(-3.0*sin(TAU*p),12.0*turn,2.0*turn)
		q.ear_l=Vector3(0,30.0*(hump(0.14,0.012,p)+hump(0.19,0.012,p))-22.0*hump(0.62,0.05,p),0);q.ear_r=Vector3(0,30.0*(hump(0.52,0.012,p)+hump(0.57,0.012,p))-22.0*hump(0.34,0.05,p),0)
		if float(move.get("wag",0.0))>0.0:q.merge(tail_swish.call(p,20.0,15.0*(0.35+0.65*maxf(0.0,sin(TAU*p)))))
		else:
			for i in 3:q["tail%d"%(i+1)]=Vector3(0,0,(16.0+i*5.0)*(sin(TAU*(p*5.0-i*0.10))*(hump(0.30,0.09,p)+hump(0.80,0.08,p)))+2.0*sin(TAU*(p-i*0.1)))
		q.jaw=2.0+3.0*maxf(0.0,sin(TAU*p*9.0))*(soft(0.0,0.05,p)*(1.0-soft(0.2,0.25,p))) if not paw else 9.0+3.0*sin(TAU*p*12.0) if float(move.get("wag",0.0))>0.0 else 0.0
		trunk_swing(q,r,p,2.0,9.0);return q))
	# ---- alert
	out.add_animation("alert",bake(r,3.0,true,func(p: float) -> Dictionary:
		var b:=sin(TAU*p*2.0);var q: Dictionary={"hip":Vector3(0,0.002*L*b,0),"neck1":Vector3(-9.0,0,0),"neck2":Vector3(-4.0,0,0),"head":Vector3(9.0+0.8*b,6.0*sin(TAU*p),0),"ear_l":Vector3(8.0,10.0+6.0*hump(0.5,0.04,p),0),"ear_r":Vector3(8.0,10.0,0)}
		q.tail1=Vector3(16.0 if paw else 6.0,0,0);trunk_swing(q,r,p,1.0,5.0);return q))
	# ---- grazing or eating from the ground: bites, chews, moves on a hand's breadth, looks up
	if not (kind=="column"):
		var low: Dictionary={"hip":Vector3(0,-0.012*L,-0.02*L),"body":Vector3(3.0,0,0),"chest":Vector3(4.0,0,0),"f_l":[Vector3(0,0,0.09*L),0.0,0.2],"f_r":[Vector3(0,0,-0.09*L),10.0,0.2]}
		var share:=Vector3(86.0,30.0,-52.0) if not paw else Vector3(78.0,34.0,4.0)
		var down:=reach_down(r,low,0.012*L+0.012,share)
		if down>9.0:
			low.body=Vector3(6.0,0,0);low.hip=Vector3(0,-0.02*L,-0.03*L);low.f_l[0]=Vector3(0.05*L,0,0.17*L);low.f_r[0]=Vector3(-0.05*L,0,-0.10*L);share=Vector3(94.0,28.0,-44.0);down=fposmod(reach_down(r,low,0.012*L+0.012,share),10.0)
		out.add_animation("graze",bake(r,7.0,true,func(p: float) -> Dictionary:
			var q:=low.duplicate(true);var up:=soft(0.74,0.82,p)*(1.0-soft(0.93,1.0,p))*0.55;var pull_:=sin(TAU*p*7.0);var side:=sin(TAU*p)*0.8+sin(TAU*p*2.0)*0.4;var d:=down*(1.0-up)-0.018*maxf(0.0,pull_)
			q.neck1=Vector3(share.x*d,7.0*side,0);q.neck2=Vector3(share.y*d,6.0*side,0);q.head=Vector3(share.z*d-3.0*maxf(0.0,pull_),5.0*side,3.0*pull_*(1.0-up));q.jaw=3.0+4.0*sin(TAU*p*14.0)
			q.ear_l=Vector3(0,22.0*hump(0.2,0.012,p)-14.0,0);q.ear_r=Vector3(0,22.0*hump(0.55,0.012,p)-14.0,0);q.merge(tail_swish.call(p,6.0,9.0*(0.3+0.7*maxf(0.0,sin(TAU*p*2.0)))));return q))
	else:
		out.add_animation("graze",bake(r,7.0,true,func(p: float) -> Dictionary:
			var g:=0.5-0.5*cos(TAU*p);var q: Dictionary={"neck1":Vector3(6.0-4.0*g,0,0),"head":Vector3(4.0-8.0*g,4.0*sin(TAU*p),0),"jaw":3.0+3.0*sin(TAU*p*9.0)}
			q.trunk1=Vector3(6.0-18.0*g,0,0);q.trunk2=Vector3(4.0+38.0*g,0,0);q.trunk3=Vector3(-6.0+62.0*g,0,0);q.trunk4=Vector3(-30.0+70.0*g,0,0)
			q.ear_l=Vector3(0,16.0*sin(TAU*p*3.0),0);q.ear_r=q.ear_l;q.merge(tail_swish.call(p,3.0,10.0));return q))
	# ---- lying, lying down, getting up
	var laid:=lying(r,L,kind)
	var stand_:={"hip":Vector3.ZERO}
	out.add_animation("lie",bake(r,8.0,true,func(p: float) -> Dictionary:
		var q:=laid.duplicate(true);var b:=sin(TAU*p*3.0);q.hip+=Vector3(0,0.002*L*b,0);var turn:=sin(TAU*p)*10.0;q.neck1+=Vector3(2.0*b*0.3,turn*0.5,0);q.neck2+=Vector3(0,turn*0.5,0);q.head+=Vector3(0,turn*0.6,0)
		q.jaw=2.0+4.0*maxf(0.0,sin(TAU*p*10.0)) if not paw else 0.0;q.ear_l=Vector3(0,26.0*(hump(0.3,0.012,p)+hump(0.35,0.012,p)),0);q.ear_r=Vector3(0,26.0*hump(0.7,0.012,p),0);trunk_swing(q,r,p,1.0,3.0);return q))
	out.add_animation("lie_down",bake(r,2.2*sqrt(slow),false,func(p: float) -> Dictionary:return between(stand_,laid,soft(0.0,0.62,p),soft(0.35,1.0,p),L,kind)))
	out.add_animation("rise",bake(r,1.9*sqrt(slow),false,func(p: float) -> Dictionary:return between(laid,stand_,soft(0.30,1.0,p),soft(0.0,0.70,p),L,kind,p)))
	# ---- struck, dying
	out.add_animation("hit",bake(r,0.55,false,func(p: float) -> Dictionary:
		var k:=soft(0.0,0.22,p)*(1.0-soft(0.35,1.0,p));return {"hip":Vector3(0.03*L*k,-0.05*L*k,-0.03*L*k),"body":Vector3(-3.0*k,4.0*k,0),"neck1":Vector3(-16.0*k,10.0*k,0),"head":Vector3(12.0*k,14.0*k,8.0*k),"jaw":14.0*k,"ear_l":Vector3(0,-30.0*k,0),"ear_r":Vector3(0,-30.0*k,0)}))
	out.add_animation("death",bake(r,1.7*sqrt(slow),false,func(p: float) -> Dictionary:
		var buckle:=soft(0.0,0.42,p);var over:=soft(0.26,0.72,p);var low_:=r.trunk_low;var half:=float(r.rest["h_thigh_l"].x)*1.55
		var y:=lerpf(-0.42*L*buckle,-(float(r.rest["pelvis"].y)-half),over)
		var q: Dictionary={"hip":Vector3(0.20*L*over,y,0),"body":Vector3(0,0,-88.0*over),"neck1":Vector3(10.0*buckle*(1.0-over)+4.0*over,-5.0*over,0),"neck2":Vector3(4.0*over,-4.0*over,0),"head":Vector3(-6.0*over,0,0),"jaw":8.0*over}
		for f in FEET:
			var s:=1.0 if f.ends_with("l") else -1.0;var fore:=1.0 if f.begins_with("f") else -1.0;var base: Vector3=r.rest[f.left(1)+"_toe_"+f.right(1)]
			# lying on his right side, legs stretched out before him
			var lie_at:=Vector3(0.20*L-base.y*0.80,half+s*absf(base.x)*0.55-0.0,base.z+fore*0.16*L);var now:=Vector3(base.x,base.y+0.05*L*sin(PI*over)*(1.0 if s>0 else 0.2),base.z-fore*0.05*L*buckle)
			q[f]=["aim",now.lerp(lie_at,over),over]
		return dead_legs(r,q)))
	# ---- attack
	var way:=str(move.get("attack","gore"))
	out.add_animation("attack",bake(r,{"rear":1.9,"bite":0.85}.get(way,1.1)*sqrt(slow),false,func(p: float) -> Dictionary:
		if way=="rear":
			var k:=soft(0.0,0.36,p)*(1.0-soft(0.62,1.0,p));var paddle:=sin(TAU*p*3.2);var q: Dictionary={"hip":Vector3(0,-0.17*L*k,0.10*L*k),"body":Vector3(-46.0*k,0,0),"loin":Vector3(-4.0*k,0,0),"neck1":Vector3(14.0*k,0,0),"neck2":Vector3(8.0*k,0,0),"head":Vector3(18.0*k,8.0*paddle*k,0),"jaw":12.0*k,"tail1":Vector3(20.0*k,0,0),"ear_l":Vector3(0,-28.0*k,0),"ear_r":Vector3(0,-28.0*k,0)}
			q.h_l=[Vector3(0,0,0.10*L*k),0.0,0.2];q.h_r=[Vector3(0,0,0.02*L*k),0.0,0.2];q.f_l=[Vector3(0,(0.86+0.10*paddle)*L*k,(0.02+0.10*paddle)*L*k),70.0*k,1.0];q.f_r=[Vector3(0,(0.80-0.10*paddle)*L*k,(-0.05-0.10*paddle)*L*k),80.0*k,1.0];return q
		if way=="bite":
			var back:=soft(0.0,0.28,p)*(1.0-soft(0.30,0.48,p));var out_:=soft(0.30,0.50,p)*(1.0-soft(0.62,1.0,p));var q: Dictionary={"hip":Vector3(0,-0.10*L*back-0.05*L*out_,-0.12*L*back+0.20*L*out_),"body":Vector3(3.0*back-4.0*out_,0,0),"loin":Vector3(7.0*back-5.0*out_,0,0),"neck1":Vector3(14.0*back+8.0*out_,0,0),"neck2":Vector3(-10.0*back+2.0*out_,0,0),"head":Vector3(-6.0*back-6.0*out_,12.0*sin(TAU*p*3.0)*out_,8.0*sin(TAU*p*3.0)*out_),"jaw":30.0*soft(0.22,0.40,p)*(1.0-soft(0.48,0.54,p))+4.0*out_,"tail1":Vector3(24.0*(back+out_),0,0),"ear_l":Vector3(-24.0*(back+out_),0,0),"ear_r":Vector3(-24.0*(back+out_),0,0)}
			q.f_l=[Vector3(0,0.10*L*hump(0.44,0.07,p),0.26*L*out_),20.0*hump(0.42,0.07,p),0.8];q.f_r=[Vector3(0,0,0.06*L*out_),0.0,0.3];return q
		var b:=soft(0.0,0.34,p)*(1.0-soft(0.36,0.55,p));var g:=soft(0.36,0.56,p)*(1.0-soft(0.66,1.0,p));var q: Dictionary={"hip":Vector3(0,-0.04*L*b-0.03*L*g,-0.10*L*b+0.16*L*g),"body":Vector3(2.0*b,0,0),"neck1":Vector3(30.0*b+14.0*g,0,0),"neck2":Vector3(22.0*b-6.0*g,0,0),"head":Vector3(26.0*b-20.0*g,8.0*g,10.0*g),"tail1":Vector3(20.0*(b+g),0,0),"ear_l":Vector3(0,-26.0*(b+g),0),"ear_r":Vector3(0,-26.0*(b+g),0)}
		q.f_l=[Vector3(0,0.07*L*hump(0.47,0.06,p),0.20*L*g),18.0*hump(0.45,0.06,p),0.8];q.trunk1=Vector3(-30.0*g,0,0);q.trunk2=Vector3(-40.0*g,0,0);q.trunk3=Vector3(-40.0*g,0,0);return q))
	if paw and kind!="hop":
		out.add_animation("sit",bake(r,5.0,true,func(p: float) -> Dictionary:
			var b:=sin(TAU*p*3.0);var q: Dictionary={"hip":Vector3(0,-0.60*L+0.002*L*b,0.10*L),"body":Vector3(-41.0,0,0),"loin":Vector3(-3.0,0,0),"chest":Vector3(4.0,0,0),"neck1":Vector3(18.0,8.0*sin(TAU*p),0),"neck2":Vector3(8.0,6.0*sin(TAU*p),0),"head":Vector3(14.0,8.0*sin(TAU*p),4.0*sin(TAU*p*2.0)),"jaw":8.0+3.0*sin(TAU*p*14.0)}
			q.h_l=[Vector3(0.10*L,0,0.30*L),0.0,0.2];q.h_r=[Vector3(-0.10*L,0,0.30*L),0.0,0.2];q.f_l=[Vector3(0,0,-0.12*L),0.0,0.2];q.f_r=[Vector3(0,0,-0.12*L),0.0,0.2]
			q.tail1=Vector3(38.0,14.0*sin(TAU*p*8.0),0);q.tail2=Vector3(0,14.0*sin(TAU*(p*8.0-0.1)),0);return q))
		out.add_animation("sniff",bake(r,3.0,true,func(p: float) -> Dictionary:
			var o:=add(walk.duplicate(),{"stride":walk.stride*0.7,"lift":walk.lift*0.7});var q:=feet(p*2.0,phases,o,o);q.hip=Vector3(0,-0.04*L,0);q.body=Vector3(4.0,0,0);var d:=reach_cache(r,L)
			q.neck1=Vector3(70.0*d,10.0*sin(TAU*p),0);q.neck2=Vector3(44.0*d,12.0*sin(TAU*p+0.4),0);q.head=Vector3(8.0*d,10.0*sin(TAU*p*2.0),0);q.merge(tail_swish.call(p,6.0,14.0));return q))
		strides.sniff=walk.stride*0.7
	skeleton.get_parent().set_meta("strides",strides)
	return out

static var _down: Dictionary={}
static func reach_cache(r: Rig,L: float) -> float:
	var k:=r.skeleton.get_instance_id()
	if not _down.has(k):_down[k]=fposmod(reach_down(r,{"hip":Vector3(0,-0.04*L,0),"body":Vector3(4.0,0,0)},0.05*L,Vector3(70.0,44.0,8.0)),10.0)
	return _down[k]

static func trunk_swing(q: Dictionary,r: Rig,p: float,n: float,size: float) -> void:
	if not r.has("trunk1"):return
	for i in 4:q["trunk%d"%(i+1)]=(q.get("trunk%d"%(i+1),Vector3.ZERO) as Vector3)+Vector3(sin(TAU*(p*n-i*0.12))*size*0.5,0,sin(TAU*(p*n*0.5-i*0.10) if n>1.0 else TAU*(p-i*0.10))*size*0.6)

## Belly on the ground. Hoofed animals fold the legs under them, paws are laid out in front.
static func lying(r: Rig,L: float,kind: String) -> Dictionary:
	var chest: float=r.rest["chest"].y
	var q: Dictionary={}
	if kind=="paw" or kind=="hop":
		q={"hip":Vector3(0,-0.66*L,0),"body":Vector3(-6.0,0,0),"loin":Vector3(0,0,0),"chest":Vector3(2.0,0,0),"neck1":Vector3(6.0,0,0),"neck2":Vector3(4.0,0,0),"head":Vector3(2.0,0,0)}
		for f in ["f_l","f_r"]:q[f]=[Vector3(0.0,0.0,0.34*L),0.0,0.0]
		for f in ["h_l","h_r"]:q[f]=[Vector3(0.14*L*(1.0 if f=="h_l" else -1.0),0.0,0.30*L),0.0,0.2]
		q.tail1=Vector3(46.0,20.0,0);return q
	var low:=r.trunk_low*0.94 if r.trunk_low>0.0 else 0.52*L
	q={"hip":Vector3(0,-low,0),"body":Vector3(-2.0,0,-9.0),"loin":Vector3(0,0,4.0),"chest":Vector3(0,0,4.0),"neck1":Vector3(-6.0,0,0),"neck2":Vector3(-2.0,0,0),"head":Vector3(7.0,0,0)}
	q.f_l=[Vector3(0.02*L,0.02*L,-0.10*L),118.0,1.0];q.f_r=[Vector3(-0.02*L,0.02*L,-0.02*L),118.0,1.0]
	q.h_l=[Vector3(0.24*L,0.02*L,0.36*L),46.0,0.2];q.h_r=[Vector3(-0.02*L,0.02*L,0.34*L),46.0,0.2];q.tail1=Vector3(20.0,0,14.0);return q

static func between(a: Dictionary,b: Dictionary,front: float,rear: float,L: float,kind: String,p:=-1.0) -> Dictionary:
	var q: Dictionary={};var middle:=(front+rear)*0.5
	for k in ["hip","body","loin","chest","neck1","neck2","head","tail1"]:q[k]=(a.get(k,Vector3.ZERO) as Vector3).lerp(b.get(k,Vector3.ZERO),rear if k in ["hip","tail1"] else middle)
	# whichever end goes first tips the trunk
	q.body+=Vector3((front-rear)*(22.0 if p<0.0 else -22.0),0,0)*(1.0 if kind!="paw" else -0.6)
	if p<0.0:q.hip+=Vector3(0,-0.02*L*sin(PI*front),0)
	for f in FEET:
		var x: Array=a.get(f,[Vector3.ZERO,0.0,0.3]);var y: Array=b.get(f,[Vector3.ZERO,0.0,0.3]);var u:=front if f.begins_with("f") else rear
		q[f]=[(x[0] as Vector3).lerp(y[0],u)+Vector3(0,0.05*L*sin(PI*u),0),lerpf(x[1],y[1],u),lerpf(x[2],y[2],u)]
	return q

## Legs of an animal that has fallen: simply turned with the body and half bent.
static func dead_legs(r: Rig,q: Dictionary) -> Dictionary:
	for f in FEET:
		var a: Array=q[f];var toe: String=f.left(1)+"_toe_"+f.right(1);q[f]=[(a[1] as Vector3)-r.rest[toe],30.0*float(a[2]),0.3]
	return q

# ------------------------------------------------------------------ poultry
static func bird_solve(r: Rig,p: Dictionary) -> void:
	r.at.clear();r.turn.clear();r.put("root",Basis.IDENTITY);r.at["root"]=p.get("hip",Vector3.ZERO)
	r.put("body",euler(p.get("body",Vector3.ZERO)))
	for n in ["neck1","neck2","head"]:r.follow(n,euler(p.get(n,Vector3.ZERO)))
	r.follow("jaw",euler(Vector3(p.get("jaw",0.0),0,0)));r.follow("tail1",euler(p.get("tail1",Vector3.ZERO)))
	for s in ["l","r"]:
		var m:=1.0 if s=="l" else -1.0
		for w in ["wing_","wing2_"]:
			var e: Vector3=p.get(w,Vector3.ZERO);r.follow(w+s,euler(Vector3(e.x,e.y*m,e.z*m)))
		var spec: Array=p.get("leg_"+s,[Vector3.ZERO,0.0]);var pitch:=rx(deg_to_rad(float(spec[1])))
		var toe: String="toe_"+s;var foot: String="foot_"+s;var goal: Vector3=r.rest[toe]+(spec[0] as Vector3)
		var a: String="thigh_"+s;var b: String="shin_"+s;r.put(a,Basis.IDENTITY)
		var v1: Vector3=r.rest[b]-r.rest[a];var v2: Vector3=r.rest[foot]-r.rest[b];var v3: Vector3=r.rest[toe]-r.rest[foot];var d: Vector3=goal-(r.at[a] as Vector3)
		var length:=func(q: float) -> float:
			var k:=rx(-0.5*q)*v1+rx(0.75*q)*v2+rx(-0.75*q)*v3;return Vector2(k.y,k.z).length()
		var lo:=-0.9;var hi:=1.9;var want:=Vector2(d.y,d.z).length()
		if want>=length.call(lo):hi=lo
		else:
			for i in 22:
				var q:=(lo+hi)*0.5
				if length.call(q)>want:lo=q
				else:hi=q
		var sum:=rx(-0.5*hi)*v1+rx(0.75*hi)*v2+rx(-0.75*hi)*v3;var whole:=atan2(-d.z,-d.y)-atan2(-sum.z,-sum.y)
		r.turn[a]=rx(whole-0.5*hi);r.put(b,rx(whole+0.75*hi));r.put(foot,rx(whole-0.75*hi));r.put(toe,pitch)

static func bird(skeleton: Skeleton3D) -> AnimationLibrary:
	var r:=Rig.new(skeleton,Vector3.ZERO);var L:=r.tall;var out:=AnimationLibrary.new();var strides:={"walk":L*1.15,"run":L*2.2}
	var legs:=func(p: float,stance: float,stride: float,lift: float) -> Dictionary:
		var q: Dictionary={}
		for i in 2:
			var s:=step(fposmod(p-i*0.5,1.0),{"stance":stance,"stride":stride,"lift":lift,"push":26.0,"flick":62.0});q["leg_l" if i==0 else "leg_r"]=[s[0],s[1]]
		return q
	out.add_animation("walk",bake(r,0.62,true,func(p: float) -> Dictionary:
		var q: Dictionary=legs.call(p,0.60,strides.walk,L*0.26);var u:=fposmod(p*2.0,1.0);var held:=u-soft(0.55,0.95,u)   # the head stays, then darts ahead
		q.hip=Vector3(0.010*L*cos(TAU*(p-0.3)),0.012*L*cos(TAU*2.0*p),0);q.body=Vector3(2.0,0,3.0*cos(TAU*(p-0.3)));q.neck1=Vector3(-12.0*(held-0.2),0,0);q.neck2=Vector3(-10.0*(held-0.2),0,0);q.head=Vector3(20.0*(held-0.2),0,0);q.tail1=Vector3(2.0*sin(TAU*2.0*p),0,0);return q,"bird"))
	out.add_animation("run",bake(r,0.34,true,func(p: float) -> Dictionary:
		var q: Dictionary=legs.call(p,0.38,strides.run,L*0.36);var f:=sin(TAU*p*2.0);q.hip=Vector3(0,0.05*L*absf(sin(TAU*p)),0);q.body=Vector3(12.0,0,3.0*sin(TAU*p));q.neck1=Vector3(16.0,0,0);q.neck2=Vector3(8.0,0,0);q.head=Vector3(-18.0,0,0);q.jaw=14.0
		q.wing_=Vector3(0,-10.0,62.0+34.0*f);q.wing2_=Vector3(0,-34.0,20.0+26.0*sin(TAU*(p*2.0-0.15)));return q,"bird"))
	out.add_animation("idle",bake(r,5.0,true,func(p: float) -> Dictionary:
		var j:=func(n: float) -> float:return soft(0.0,0.08,fposmod(n,1.0))   # birds look in jerks
		var look:=[0.0,34.0,-26.0,12.0,48.0,-10.0];var k:=int(p*6.0)%6;var y:=lerpf(look[k],look[(k+1)%6],soft(0.80,0.95,fposmod(p*6.0,1.0)))
		var q: Dictionary={"hip":Vector3(0,0.004*L*sin(TAU*p*4.0),0),"neck1":Vector3(-3.0,y*0.2,0),"neck2":Vector3(0,y*0.3,0),"head":Vector3(0,y*0.5,8.0*sin(TAU*p*2.0)),"tail1":Vector3(4.0*hump(0.4,0.03,p),0,0),"wing_":Vector3(0,0,16.0*hump(0.7,0.03,p)),"wing2_":Vector3(0,-10.0*hump(0.7,0.03,p),0)}
		q.leg_r=[Vector3(0,0.10*L*soft(0.2,0.25,p)*(1.0-soft(0.5,0.55,p)),0),30.0*soft(0.2,0.25,p)*(1.0-soft(0.5,0.55,p))];return q,"bird"))
	out.add_animation("graze",bake(r,3.2,true,func(p: float) -> Dictionary:   # scratches with a foot, steps back, pecks
		var peck:=0.0
		for c in [0.36,0.46,0.55,0.72,0.82]:peck=maxf(peck,hump(c,0.028,p))
		var bow_:=soft(0.26,0.33,p)*(1.0-soft(0.86,0.96,p));var q: Dictionary={"hip":Vector3(0,-0.10*L*bow_,-0.05*L*bow_),"body":Vector3(26.0*bow_+8.0*peck,0,0),"neck1":Vector3(58.0*bow_+16.0*peck,0,0),"neck2":Vector3(30.0*bow_+12.0*peck,0,0),"head":Vector3(-34.0*bow_+6.0*peck,0,0),"jaw":12.0*peck,"tail1":Vector3(-10.0*bow_,0,0)}
		for i in 2:
			var t:=(p-0.03-i*0.10)/0.09;var k:=sin(PI*clampf(t,0,1));q["leg_l" if i==0 else "leg_r"]=[Vector3(0,0.20*L*k,L*0.42*sin(TAU*clampf(t,0,1))),40.0*k]
		return q,"bird"))
	out.add_animation("lie",bake(r,4.0,true,func(p: float) -> Dictionary:return {"hip":Vector3(0,-0.60*L+0.004*L*sin(TAU*p*2.0),0),"neck1":Vector3(-26.0,0,0),"neck2":Vector3(-10.0,6.0*sin(TAU*p),0),"head":Vector3(34.0,8.0*sin(TAU*p),0),"wing_":Vector3(0,0,6.0)},"bird"))
	skeleton.get_parent().set_meta("strides",strides);return out
