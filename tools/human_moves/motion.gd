extends RefCounted
## Clip description -> posture at any moment.
##   {"len":seconds, "loop":bool, "base":posture, "keys":[[0..1, changes, "hit"?], ...], "lead":seconds, "life":0..1}
## or {"len":…, "loop":…, "at":Callable(t 0..1)->posture}
##
## Every channel runs through its keys on a monotone curve: it slows down where it turns back,
## keeps its speed where it passes through, and never overshoots. A key marked "hit" is reached
## at full speed and stops dead there. "lead" lets the hips start before the back and the hands,
## the way force travels through a real body.
const Solver:=preload("res://tools/human_moves/solver.gd")
const USUAL:={"el":Vector3(0.42,-0.75,-0.5),"er":Vector3(-0.42,-0.75,-0.5),"al":Vector3(0.055,-0.58,0.02),"ar":Vector3(-0.055,-0.58,0.02),"gl":0.25,"gr":0.25}
const LEAD:={"hip":1.0,"tilt":1.0,"sp":0.5,"nk":-0.4,"kl":1.0,"kr":1.0}

var spec: Dictionary
var times: PackedFloat64Array
var tracks: Dictionary={}   # channel -> Array of values (Vector3/float)
var hits: Array=[]
var loop:=true

func _init(clip: Dictionary,solver: Solver=null) -> void:
	spec=clip;loop=clip.get("loop",true)
	if clip.has("at"):return
	var keys: Array=clip["keys"]
	var base: Dictionary=clip.get("base",{})
	var full: Array=[]
	var current:=base.duplicate()
	for key in keys:
		# A key names only what changes from the key before it.
		if (key[1] as Dictionary).get("reset",false):current=base.duplicate()
		current=current.duplicate();current.merge(key[1],true);current.erase("reset")
		times.append(float(key[0]));full.append(current);hits.append(key.size()>2 and str(key[2])=="hit")
	var names: Dictionary={}
	for pose in full:
		for k in pose:names[k]=true
	# A hand that is free in one key and on a target in another: the free one is measured,
	# so the whole clip can run between places in the world.
	for s in ["l","r"]:
		if not names.has("h"+s) or solver==null:continue
		for i in full.size():
			var target_last:=-1;var free_last:=-1
			for j in range(0,i+1):
				if (keys[j][1] as Dictionary).has("h"+s):target_last=j
				if (keys[j][1] as Dictionary).has("a"+s):free_last=j
			if full[i].has("h"+s) and target_last>=free_last:continue
			var pose: Dictionary=(full[i] as Dictionary).duplicate();pose.erase("h"+s)
			solver.solve(pose)
			full[i]["h"+s]=solver.grip(s)
		names.erase("a"+s)
	for name in names:
		var row: Array=[]
		for pose in full:row.append(pose.get(name,USUAL.get(name,Vector3.ZERO if name in Solver.VECTORS else 0.0)))
		tracks[name]=row

	if spec.get("arc",false) and tracks.has("hr"):
		for i in times.size():
			var at: Dictionary={}
			for k in ["hr","hip"]:at[k]=tracks[k][i] if tracks.has(k) else Vector3.ZERO
			reach.append(((at.hr as Vector3)-shoulder(at)).length())

var reach: Array=[]
static func shoulder(p: Dictionary) -> Vector3:return Vector3(-0.18,1.40,0.0)+(p.get("hip",Vector3.ZERO) as Vector3)

func pose(t: float) -> Dictionary:
	var length: float=spec.len
	var out: Dictionary={}
	if spec.has("at"):out=spec.at.call(fposmod(t,1.0) if loop else clampf(t,0.0,1.0))
	else:
		var lead:=float(spec.get("lead",0.0))/length
		if not loop:lead*=clampf(minf(t,1.0-t)*7.0,0.0,1.0)   # begins and ends exactly in its first and last posture
		for name in tracks:
			out[name]=sample(tracks[name],t+lead*float(LEAD.get(name,0.0)))
	if spec.get("arc",false) and tracks.has("hr"):
		# A swinging hand goes round the shoulder, not straight past the face.
		var far:=float(sample(reach,t));var pivot:=shoulder(out)
		var line:=(out.hr as Vector3)-pivot
		if line.length()>0.05 and line.length()<far:out.hr=pivot+line.normalized()*lerpf(line.length(),far,0.85)
	var life:=float(spec.get("life",0.0))
	if life>0.0:
		var beats:=maxf(1.0,roundf(length/3.4))
		var b:=sin(t*TAU*beats)
		out.sp=(out.get("sp",Vector3.ZERO) as Vector3)+Vector3(-0.9*b*life,0,0)
		for s in ["l","r"]:out["s"+s]=(out.get("s"+s,Vector3.ZERO) as Vector3)+Vector3(0,1.6*b*life,0)
		out.nk=(out.get("nk",Vector3.ZERO) as Vector3)+Vector3(0.6*b*life,0,0)
	return out

func sample(row: Array,t: float) -> Variant:
	var n:=times.size()
	if n==1:return row[0]
	if loop:t=fposmod(t,1.0)
	else:t=clampf(t,times[0],times[n-1])
	var i:=n-1
	for k in n:
		if times[k]>t:i=k-1;break
	if not loop:i=clampi(i,0,n-2)
	var a: Variant=knot(row,i);var b: Variant=knot(row,i+1);var z: Variant=knot(row,i-1);var c: Variant=knot(row,i+2)
	var t0:=when(i);var t1:=when(i+1);var h:=t1-t0
	if t<t0:t+=1.0
	var u:=clampf((t-t0)/maxf(h,1e-6),0.0,1.0)
	var arrive: bool=hits[posmod(i+1,n)];var left: bool=hits[posmod(i,n)]
	if row[0] is Vector3:
		var v:=Vector3.ZERO
		for axis in 3:v[axis]=curve(z[axis],a[axis],b[axis],c[axis],when(i-1),t0,t1,when(i+2),u,arrive,left)
		return v
	return curve(z,a,b,c,when(i-1),t0,t1,when(i+2),u,arrive,left)

func knot(row: Array,i: int) -> Variant:
	var n:=row.size()
	return row[posmod(i,n)] if loop else row[clampi(i,0,n-1)]

func when(i: int) -> float:
	var n:=times.size()
	if loop:return times[posmod(i,n)]+floorf(float(i)/n)
	if i<0:return times[0]-(times[1]-times[0])
	if i>=n:return times[n-1]+(times[n-1]-times[n-2])
	return times[i]

static func slope(d0: float,d1: float,h0: float,h1: float) -> float:
	if d0*d1<=0.0:return 0.0
	var w1:=2.0*h1+h0;var w2:=h1+2.0*h0
	return (w1+w2)/(w1/d0+w2/d1)

static func curve(z: float,a: float,b: float,c: float,tz: float,ta: float,tb: float,tc: float,u: float,arrive: bool,left: bool) -> float:
	var h:=maxf(tb-ta,1e-6);var h0:=maxf(ta-tz,1e-6);var h1:=maxf(tc-tb,1e-6)
	var d:=(b-a)/h;var dz:=(a-z)/h0;var dc:=(c-b)/h1
	var m0:=0.0 if left else slope(dz,d,h0,h)
	var m1:=d*2.4 if arrive else slope(d,dc,h,h1)
	var u2:=u*u;var u3:=u2*u
	return (2*u3-3*u2+1)*a+(u3-2*u2+u)*h*m0+(-2*u3+3*u2)*b+(u3-u2)*h*m1

## Several clips written as one: helpers for the clip files.
static func with(base: Dictionary,changes: Dictionary) -> Dictionary:
	var out:=base.duplicate();out.merge(changes,true);return out

static func pulse(t: float,a: float,b: float,c: float,d: float) -> float:
	return smoothstep(a,b,t)*(1.0-smoothstep(c,d,t))

## The same movement with left and right exchanged.
static func mirror(p: Dictionary) -> Dictionary:
	var out: Dictionary={}
	for k: String in p:
		var v: Variant=p[k];var name:=k
		if k.length()==2 and k[1] in ["l","r"] and k!="sl_":name=k[0]+("r" if k[1]=="l" else "l")
		if v is Vector3:v=Vector3(v.x,-v.y,-v.z) if k in ["tilt","sp","nk","tl","tr"] else v if k in ["wl","wr","sl","sr"] else Vector3(v.x,-v.y,-v.z) if k in ["xl","xr"] else Vector3(-v.x,v.y,v.z)
		out[name]=v
	return out

static func mirrored(clip: Dictionary) -> Dictionary:
	var c:=clip.duplicate()
	if c.has("base"):c.base=mirror(c.base)
	if c.has("keys"):c["keys"]=c["keys"].map(func(k):return [k[0],mirror(k[1])]+k.slice(2))
	if c.has("at"):
		var old: Callable=clip.at
		c.at=func(t: float) -> Dictionary:return mirror(old.call(t))
	return c

## Adds the same channels to every moment of a clip (a basket held through all of it, say).
static func holding(clip: Dictionary,more: Dictionary) -> Dictionary:
	var c:=clip.duplicate()
	c["keys"]=c["keys"].map(func(k):return [k[0],with(k[1],more)]+k.slice(2));return c
