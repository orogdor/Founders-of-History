extends RefCounted
## Period wall construction with real openings. A wall runs from a to b; `out`
## points to the open air. All sizes are metres.
const Mesh_=preload("res://scripts/heritage_mesh.gd")

## outer/inner: facing materials. socle: masonry base. frame: how the
## carcass shows on the outside. thick: total wall.
const KINDS:={
	"wattle":{"outer":"daub","inner":"daub","thick":.16,"frame":"posts","skirt":"wattle","bay":1.15},
	"daub":{"outer":"daub","inner":"daub","thick":.20,"frame":"posts","bay":1.35},
	"split":{"outer":"daub","inner":"daub","thick":.20,"frame":"palisade","bay":.30},
	"log":{"outer":"timber","inner":"timber","thick":.22,"frame":"logs"},
	"stave":{"outer":"boards","inner":"boards","thick":.12,"frame":"staves","socle":.22,"base":"fieldstone","bay":1.9},
	"boards":{"outer":"boards","inner":"boards","thick":.10,"frame":"studs","socle":.18,"base":"fieldstone","bay":1.7},
	"turf":{"outer":"turf","inner":"boards","thick":.70,"frame":"none"},
	"fieldstone":{"outer":"fieldstone","inner":"daub","thick":.50,"frame":"none"},
	"mudbrick":{"outer":"mudbrick","inner":"mudplaster","thick":.44,"frame":"none","socle":.62,"base":"fieldstone"},
	"mudplaster":{"outer":"mudplaster","inner":"mudplaster","thick":.44,"frame":"none","socle":.62,"base":"fieldstone"},
	"aegean":{"outer":"limewash","inner":"limewash","thick":.46,"frame":"lacing","socle":.66,"base":"ashlar"},
	"aegeanstone":{"outer":"ashlar","inner":"limewash","thick":.56,"frame":"lacing","quoins":"ashlar"},
	"romanplaster":{"outer":"limewash","inner":"limewash","thick":.44,"frame":"none","socle":.42,"base":"ashlar","dado":true},
	"romanbrick":{"outer":"romanbrick","inner":"limewash","thick":.50,"frame":"none","socle":.40,"base":"ashlar","quoins":"romanbrick"},
	"romanstone":{"outer":"rubble","inner":"limewash","thick":.54,"frame":"none","quoins":"romanbrick","bands":"romanbrick"},
	"craticium":{"outer":"limewash","inner":"limewash","thick":.20,"frame":"grid","socle":.55,"base":"rubble","bay":1.15},
	"ashlar":{"outer":"ashlar","inner":"limewash","thick":.62,"frame":"none","quoins":"ashlar","plinth":true},
	"rubble":{"outer":"rubble","inner":"limewash","thick":.60,"frame":"none","quoins":"ashlar","plinth":true},
	"brick":{"outer":"brick","inner":"limewash","thick":.42,"frame":"none","quoins":"ashlar","socle":.36,"base":"ashlar"},
	"limewash":{"outer":"limewash","inner":"limewash","thick":.50,"frame":"none","quoins":"ashlar","socle":.40,"base":"rubble"},
	"timberframe":{"outer":"limewash","inner":"limewash","thick":.20,"frame":"boxframe","socle":.42,"base":"rubble","bay":1.25},
	"closestud":{"outer":"limewash","inner":"limewash","thick":.20,"frame":"closestud","socle":.42,"base":"rubble","bay":.52},
	"brickframe":{"outer":"brick","inner":"limewash","thick":.20,"frame":"boxframe","socle":.42,"base":"rubble","bay":1.25},
	"daubframe":{"outer":"daub","inner":"daub","thick":.20,"frame":"boxframe","socle":.36,"base":"fieldstone","bay":1.45},
}
var m:Mesh_
var infill:=Color.WHITE
var timber:=Color.WHITE
var stone:=Color.WHITE
var paint:=Color("8f3a2a")
var age:=0
var seed_:=0

class Wall:
	var a:Vector2
	var b:Vector2
	var out:Vector2
	var low:=0.
	var top:=2.6
	var kind:="daub"
	var openings:Array=[]      # {from,to,sill,head,type,style,...} metres along the wall
	var ends:=[0.,0.,0.,0.]    # outer start, inner start, outer end, inner end
	var corner:=[true,true]    # exterior angle at a and b
	var ground:=true
	var shift:=0.              # log courses alternate at corners
	var plain:=false           # hidden or shared face
	var closer:=0.             # inner face runs on up behind the eaves
	var braces:=0

	func length()->float:
		return a.distance_to(b)

	func at(s:float,y:float,depth:=0.)->Vector3:
		var p:=a+(b-a).normalized()*s+out*depth
		return Vector3(p.x,y,p.y)

func _init(mesh:Mesh_)->void:
	m=mesh

func profile(w:Wall)->Dictionary:
	return KINDS.get(w.kind,KINDS.daub)

func build(w:Wall)->void:
	var k:=profile(w)
	var half:float=k.thick*.5
	var name:="walls" if w.ground else "upper"
	m.group=name
	if k.frame=="logs":
		logs(w,half)
	else:
		var recess:=.035 if k.frame in ["boxframe","closestud","grid"] else 0.
		# At floor level in front of a doorway the sole plate is interrupted.
		var base:=w.low
		if w.ground and k.has("socle"):
			m.group="footing"
			var h:=minf(k.socle,w.top-w.low)
			panel(w,w.low,w.low+h,half+.045,str(k.base),stone,true)
			panel(w,w.low,w.low+h,-half,str(k.inner),infill,false)
			reveals(w,w.low,w.low+h,half+.045,-half,str(k.base),stone)
			ledge(w,w.low+h,half+.045,half-recess,stone,str(k.base))
			base=w.low+h
			m.group=name
		elif w.ground and k.get("plinth",false):
			ledge_band(w,w.low,w.low+.34,half,half+.07)
		var tone:=infill if k.outer in ["limewash","daub","mudplaster","brick"] else timber if k.outer=="boards" else stone if k.outer in ["ashlar","rubble","fieldstone"] else Color.WHITE
		if k.has("skirt") and w.ground:
			var mid:=minf(base+.95,w.top)
			panel(w,base,mid,half-.02,str(k.skirt),timber.lightened(.12),true)
			panel(w,mid,w.top,half,str(k.outer),tone,true)
		elif k.get("dado",false) and w.ground:
			var mid:=minf(w.low+1.28,w.top)
			panel(w,base,mid,half,str(k.outer),paint.lerp(Color.WHITE,.08),true)
			panel(w,mid,w.top,half,str(k.outer),tone,true)
			trim(w,mid-.03,mid+.03,half,.012,"paint",Color("e8d9b0"))
		else:panel(w,base,w.top,half-recess,str(k.outer),tone,true)
		panel(w,base,w.top+w.closer,-half,str(k.inner),infill.lerp(Color.WHITE,.3),false)
		reveals(w,base,w.top,half-recess,-half,str(k.inner) if k.outer=="boards" else str(k.outer),tone)
		if not w.plain:
			match k.frame:
				"posts":posts(w,half,k)
				"palisade":palisade(w,half)
				"staves","studs":studs(w,half,k)
				"lacing":lacing(w,half)
				"boxframe","closestud","grid":framing(w,half-recess,k,base)
			if k.has("quoins"):quoins(w,half,str(k.quoins))
			if k.has("bands") and w.top-w.low>1.6:
				var y:=w.low+1.
				while y<w.top-.5:
					trim(w,y,y+.16,half,.012,str(k.bands),Color.WHITE)
					y+=1.1
	for o:Dictionary in w.openings:opening(w,o,half)

## Splits the elevation into rectangles around the openings.
func panel(w:Wall,y0:float,y1:float,depth:float,mat:String,color:Color,outside:bool)->void:
	if y1-y0<.004:return
	var from:float=-w.ends[0] if outside else -w.ends[1]
	var to:float=w.length()+(w.ends[2] if outside else w.ends[3])
	var cuts:=[from,to]
	for o:Dictionary in w.openings:
		cuts.append(clampf(o.from,from,to))
		cuts.append(clampf(o.to,from,to))
	cuts.sort()
	for i in range(1,cuts.size()):
		var s0:float=cuts[i-1]
		var s1:float=cuts[i]
		if s1-s0<.004:continue
		var mid:=(s0+s1)*.5
		var bands:=[[y0,y1]]
		var arch:Dictionary={}
		for o:Dictionary in w.openings:
			if mid<o.from or mid>o.to:continue
			var next:=[]
			for band:Array in bands:
				if o.sill>band[0]:next.append([band[0],minf(band[1],o.sill)])
				if o.head<band[1]:next.append([maxf(band[0],o.head),band[1]])
			bands=next.filter(func(x):return x[1]-x[0]>.004)
			if o.get("arch",0.)>0.:arch=o
		for band:Array in bands:rect(w,s0,s1,band[0],band[1],depth,mat,color,outside)
		if not arch.is_empty():spandrels(w,arch,y0,y1,depth,mat,color,outside)

func rect(w:Wall,s0:float,s1:float,y0:float,y1:float,depth:float,mat:String,color:Color,outside:bool)->void:
	var a:=w.at(s0,y0,depth)
	var b:=w.at(s1,y0,depth)
	var c:=w.at(s1,y1,depth)
	var d:=w.at(s0,y1,depth)
	var u:=w.a.x*.7+w.a.y*.9
	var uv:=PackedVector2Array([Vector2(u+s0,-y0),Vector2(u+s1,-y0),Vector2(u+s1,-y1),Vector2(u+s0,-y1)])
	# Splashed earth at the foot and soft shade beneath the eaves.
	var low:=color*(lerpf(.70,1.,clampf((y0-0.)/.7,0.,1.)) if outside else .88)
	var high:=color*(lerpf(.70,1.,clampf((y1-0.)/.7,0.,1.)) if outside else .94)
	if outside and w.top-y1<.02:high=high*.97
	low.a=1.
	high.a=1.
	var tall:=y1-y0>1.1 and y0<.5 and outside
	if tall:
		var ym:=y0+.7
		var ma:=w.at(s0,ym,depth)
		var mb:=w.at(s1,ym,depth)
		var vm:=[Vector2(u+s0,-ym),Vector2(u+s1,-ym)]
		oriented(w,[a,b,mb,ma],[uv[0],uv[1],vm[1],vm[0]],mat,[low,low,color,color],outside)
		oriented(w,[ma,mb,c,d],[vm[0],vm[1],uv[2],uv[3]],mat,[color,color,high,high],outside)
	else:oriented(w,[a,b,c,d],[uv[0],uv[1],uv[2],uv[3]],mat,[low,low,high,high],outside)

func oriented(w:Wall,p:Array,uv:Array,mat:String,shades:Array,outside:bool)->void:
	var want:=Vector3(w.out.x,0,w.out.y)*(1. if outside else -1.)
	if (Vector3(p[1])-p[0]).cross(Vector3(p[2])-p[0]).dot(want)<0.:
		p=p.duplicate()
		uv=uv.duplicate()
		shades=shades.duplicate()
		p.reverse()
		uv.reverse()
		shades.reverse()
	m.face(PackedVector3Array(p),PackedVector2Array(uv),mat,Color.WHITE,PackedVector3Array(),PackedColorArray(shades))

## Masonry between a square head and the arch cut into it.
func spandrels(w:Wall,o:Dictionary,y0:float,y1:float,depth:float,mat:String,color:Color,outside:bool)->void:
	if o.head>y1+.01 or o.head-o.arch<y0-.01:return
	var points:=arch_points(o)
	for i in range(1,points.size()):
		var p:Vector2=points[i-1]
		var q:Vector2=points[i]
		oriented(w,[w.at(p.x,p.y,depth),w.at(q.x,q.y,depth),w.at(q.x,o.head,depth),w.at(p.x,o.head,depth)],
			[Vector2(p.x,-p.y),Vector2(q.x,-q.y),Vector2(q.x,-o.head),Vector2(p.x,-o.head)],mat,[color,color,color,color],outside)

static func arch_points(o:Dictionary)->Array:
	var mid:float=(o.from+o.to)*.5
	var r:float=(o.to-o.from)*.5
	var spring:float=o.head-o.arch
	var result:=[]
	var pointed:bool=o.get("pointed",false)
	for i in 13:
		var t:=float(i)/12.
		if pointed:
			# Two centred arch struck from the springing points.
			var left:=t<=.5
			var x:=t*2.-1.
			var y:=sqrt(maxf(0.,4.-pow(1.+absf(x),2.)))/sqrt(3.)
			result.append(Vector2(mid+x*r,spring+y*o.arch))
			if left:pass
		else:
			var angle:=PI*(1.-t)
			result.append(Vector2(mid+cos(angle)*r,spring+sin(angle)*o.arch))
	return result

## Jambs, sill and head through the thickness of the wall.
func reveals(w:Wall,y0:float,y1:float,outer:float,inner:float,mat:String,color:Color)->void:
	var tone:=color.darkened(.10)
	for o:Dictionary in w.openings:
		var lo:=maxf(y0,o.sill)
		var spring:float=o.head-o.get("arch",0.)
		var hi:=minf(y1,spring)
		if hi-lo>.004:
			for side in 2:
				var s:float=o.from if side==0 else o.to
				var p:=[w.at(s,lo,inner),w.at(s,lo,outer),w.at(s,hi,outer),w.at(s,hi,inner)]
				var t:=outer-inner
				var dir:=(w.b-w.a).normalized()*(1. if side==0 else -1.)
				flat(p,[Vector2(0,-lo),Vector2(t,-lo),Vector2(t,-hi),Vector2(0,-hi)],Vector3(dir.x,0,dir.y),mat,tone)
		if o.sill>y0+.004 and o.sill<=y1:
			flat([w.at(o.from,o.sill,inner),w.at(o.from,o.sill,outer),w.at(o.to,o.sill,outer),w.at(o.to,o.sill,inner)],
				[Vector2(0,0),Vector2(0,.4),Vector2(o.to-o.from,.4),Vector2(o.to-o.from,0)],Vector3.UP,mat,color)
		if o.head>y0 and o.head<=y1+.004:
			if o.get("arch",0.)>0.:
				var points:=arch_points(o)
				for i in range(1,points.size()):
					var p:Vector2=points[i-1]
					var q:Vector2=points[i]
					flat([w.at(p.x,p.y,inner),w.at(p.x,p.y,outer),w.at(q.x,q.y,outer),w.at(q.x,q.y,inner)],
						[Vector2(i*.2,0),Vector2(i*.2,.4),Vector2(i*.2+.2,.4),Vector2(i*.2+.2,0)],Vector3.DOWN,mat,tone)
			elif o.head<w.top-.004:
				flat([w.at(o.from,o.head,inner),w.at(o.from,o.head,outer),w.at(o.to,o.head,outer),w.at(o.to,o.head,inner)],
					[Vector2(0,0),Vector2(0,.4),Vector2(o.to-o.from,.4),Vector2(o.to-o.from,0)],Vector3.DOWN,mat,tone.darkened(.1))

func flat(p:Array,uv:Array,out:Vector3,mat:String,color:Color)->void:
	if (Vector3(p[2])-p[0]).cross(Vector3(p[3])-p[1]).dot(out)<0.:
		p=p.duplicate()
		uv=uv.duplicate()
		p.reverse()
		uv.reverse()
	m.face(PackedVector3Array(p),PackedVector2Array(uv),mat,color)

## Free stretches of the wall between doors at a height.
func runs(w:Wall,y0:float,y1:float,pad:=0.,outer:=true)->Array:
	var spans:=[[-w.ends[0] if outer else -w.ends[1],w.length()+(w.ends[2] if outer else w.ends[3])]]
	for o:Dictionary in w.openings:
		if o.sill>=y1 or o.head<=y0:continue
		var next:=[]
		for s:Array in spans:
			if o.from-pad>s[0]:next.append([s[0],minf(s[1],o.from-pad)])
			if o.to+pad<s[1]:next.append([maxf(s[0],o.to+pad),s[1]])
		spans=next
	return spans.filter(func(s):return s[1]-s[0]>.03)

func ledge(w:Wall,y:float,outer:float,inner:float,color:Color,mat:String)->void:
	for s:Array in runs(w,y-.05,y+.05):
		flat([w.at(s[0],y,inner),w.at(s[0],y,outer),w.at(s[1],y,outer),w.at(s[1],y,inner)],[Vector2(s[0],0),Vector2(s[0],.1),Vector2(s[1],.1),Vector2(s[1],0)],Vector3.UP,mat,color.lightened(.05))

func ledge_band(w:Wall,y0:float,y1:float,inner:float,outer:float)->void:
	for s:Array in runs(w,y0,y1):
		rect(w,s[0]-.04,s[1]+.04,y0,y1,outer,"ashlar",stone,true)
		flat([w.at(s[0]-.04,y1+.06,inner),w.at(s[0]-.04,y1,outer),w.at(s[1]+.04,y1,outer),w.at(s[1]+.04,y1+.06,inner)],[Vector2(s[0],0),Vector2(s[0],.1),Vector2(s[1],.1),Vector2(s[1],0)],Vector3(w.out.x,1,w.out.y),"ashlar",stone.lightened(.06))

func trim(w:Wall,y0:float,y1:float,depth:float,proud:float,mat:String,color:Color)->void:
	for s:Array in runs(w,y0,y1):
		var mid:=(y0+y1)*.5
		m.beam(w.at(s[0]-proud,mid,depth),w.at(s[1]+proud,mid,depth),Vector3.UP,y1-y0,proud*2.,mat,color,false)

func bar(w:Wall,s0:float,y0:float,s1:float,y1:float,width:float,depth:float,proud:float,color:Color,ends:=true)->void:
	# The middle of the beam sits so that its face stands `proud` of `depth`.
	var from:=w.at(s0,y0,depth+proud-.05)
	var to:=w.at(s1,y1,depth+proud-.05)
	m.beam(from,to,(to-from).cross(Vector3(w.out.x,0,w.out.y)),width,.10,"timber",color,ends)

func tone(i:int)->Color:
	var v:=fposmod(sin(i*12.9898+seed_*4.1)*43758.5453,1.)-.5
	var c:=timber*(1.+v*.16)
	c.a=1.
	return c

func posts(w:Wall,half:float,k:Dictionary)->void:
	var stage:=m.group
	m.group="frame"
	var n:=maxi(1,roundi(w.length()/float(k.bay)))
	for i in n+1:
		var s:=w.length()*i/n
		if (i==0 and not w.corner[0]) or (i==n and not w.corner[1]):continue
		var blocked:=false
		for o:Dictionary in w.openings:
			if s>o.from-.10 and s<o.to+.10:blocked=true
		if blocked:continue
		m.pole(w.at(s,w.low-.05,half-.02),w.at(s,w.top,half-.02),.085,.075,"timber",tone(i),7,false)
	m.pole(w.at(-w.ends[0]-.12,w.top-.05,half-.03),w.at(w.length()+w.ends[2]+.12,w.top-.05,half-.03),.09,.08,"timber",timber,7)
	m.group=stage

func palisade(w:Wall,half:float)->void:
	var stage:=m.group
	var i:=0
	for s:Array in runs(w,w.low+.1,w.low+.6):
		var n:=maxi(1,roundi((s[1]-s[0])/.27))
		for j in n:
			i+=1
			var x:=lerpf(s[0],s[1],(j+.5)/n)
			m.group="frame" if j%4==0 else stage
			var top:=w.top-.02+(sin(i*7.3)*.03)
			m.pole(w.at(x,w.low-.05,half-.045),w.at(x,top,half-.045),.128,.112,"timber",tone(i),6,false)
	m.group="frame"
	m.pole(w.at(-w.ends[0]-.15,w.top-.04,half),w.at(w.length()+w.ends[2]+.15,w.top-.04,half),.10,.09,"timber",timber,7)
	m.group=stage

func studs(w:Wall,half:float,k:Dictionary)->void:
	var stage:=m.group
	m.group="frame"
	var n:=maxi(1,roundi(w.length()/float(k.bay)))
	for i in n+1:
		var s:=w.length()*i/n
		if (i==0 and not w.corner[0]) or (i==n and not w.corner[1]):continue
		if w.openings.any(func(o):return s>o.from-.12 and s<o.to+.12 and o.sill<w.top-.3):continue
		if k.frame=="staves":m.pole(w.at(s,w.low,half),w.at(s,w.top,half),.13,.12,"timber",tone(i),8,false)
		else:bar(w,s,w.low,s,w.top,.17,half,.05,tone(i))
	for y:float in [w.low+.12,w.top-.09]:
		for s:Array in runs(w,y-.1,y+.1):bar(w,s[0]-.04,y,s[1]+.04,y,.19,half,.06,tone(int(y*9.)))
	m.group=stage

## Cretan masonry: horizontal timbers in the wall and round joists above.
func lacing(w:Wall,half:float)->void:
	var stage:=m.group
	var red:=paint
	for y:float in [w.low+(.72 if w.ground else .06),w.top-.62]:
		if y<w.low or y>w.top-.2:continue
		trim(w,y,y+.13,half,.022,"timber",red)
	m.group="detail" if w.length()>9. else stage
	var n:=maxi(2,roundi((w.length()+w.ends[0]+w.ends[2])/.46))
	for i in n:
		var s:=lerpf(-w.ends[0]+.16,w.length()+w.ends[2]-.16,float(i)/(n-1))
		m.pole(w.at(s,w.top-.14,half-.05),w.at(s,w.top-.14,half+.15),.075,.075,"timber",Color("d7c08e") if i%2==0 else red,8)
	m.group=stage

func quoins(w:Wall,half:float,mat:String)->void:
	var stage:=m.group
	var y:=w.low+(.36 if w.ground else 0.)
	var i:=0
	var tall:=.34 if mat!="romanbrick" else .30
	while y<w.top-.05:
		var h:=minf(tall-.018,w.top-y)
		for end in 2:
			if not w.corner[end]:continue
			var long:=.52 if (i+end+(0 if absf(w.out.x)>absf(w.out.y) else 1))%2==0 else .30
			var s:float=-w.ends[0] if end==0 else w.length()+w.ends[2]
			var sgn:=1. if end==0 else -1.
			if w.openings.any(func(o):return absf((o.from+o.to)*.5-s)<(o.to-o.from)*.5+long+.05 and o.sill<y+h and o.head>y):continue
			var p:=w.at(s-sgn*.022,y+h*.5,half)
			var q:=w.at(s+sgn*long,y+h*.5,half)
			m.beam(p,q,Vector3.UP,h,.046,mat,(stone if mat=="ashlar" else Color.WHITE)*(.98+.06*sin(i*5.1+end)),true)
		y+=tall
		i+=1
	m.group=stage

## Posts, rails and braces of a carpentered wall.
func framing(w:Wall,depth:float,k:Dictionary,base:float)->void:
	var stage:=m.group
	m.group="frame"
	var close:bool=k.frame=="closestud"
	var grid:bool=k.frame=="grid"
	var proud:=.045
	var thick:=.17 if not grid else .13
	var h:=w.top-base
	for s:Array in runs(w,base,base+.1):bar(w,s[0],base+.09,s[1],base+.09,.18,depth,proud+.012,tone(1))
	for s:Array in runs(w,w.top-.12,w.top):bar(w,s[0],w.top-.09,s[1],w.top-.09,.18,depth,proud+.012,tone(2))
	var marks:=[-w.ends[0]+thick*.5,w.length()+w.ends[2]-thick*.5]
	for o:Dictionary in w.openings:
		marks.append(o.from-thick*.5)
		marks.append(o.to+thick*.5)
	marks.sort()
	var posts_:=[]
	for i in marks.size():
		posts_.append(marks[i])
		if i+1>=marks.size():break
		var a:float=marks[i]
		var b:float=marks[i+1]
		if w.openings.any(func(o):return o.from>a-.05 and o.to<b+.05):continue
		var n:=maxi(1,roundi((b-a)/float(k.bay)))
		for j in range(1,n):posts_.append(lerpf(a,b,float(j)/n))
	posts_.sort()
	for i in posts_.size():
		var wide:=thick*1.25 if i==0 or i==posts_.size()-1 else thick
		if close and i>0 and i<posts_.size()-1:wide=thick*.85
		bar(w,posts_[i],base+.14,posts_[i],w.top-.14,wide,depth,proud,tone(i+5),false)
	var rail:=base+h*.52
	for i in range(1,posts_.size()):
		var a:float=posts_[i-1]+thick*.4
		var b:float=posts_[i]-thick*.4
		if b-a<.12:continue
		var hole:Dictionary={}
		for o:Dictionary in w.openings:
			if o.from>posts_[i-1]-.02 and o.to<posts_[i]+.02:hole=o
		if not hole.is_empty():
			if hole.sill>base+.25:bar(w,a,hole.sill-.07,b,hole.sill-.07,.13,depth,proud+.02,tone(i))
			if hole.head<w.top-.30:bar(w,a,hole.head+.07,b,hole.head+.07,.13,depth,proud,tone(i+3))
			if hole.sill>base+.75 and not close:bar(w,(a+b)*.5,base+.15,(a+b)*.5,hole.sill-.12,.12,depth,proud-.008,tone(i+9),false)
			continue
		var edge:=i==1 or i==posts_.size()-1
		if not close or b-a>.8:
			bar(w,a,rail,b,rail,.13,depth,proud-.006,tone(i+1),false)
		if grid:continue
		if close:continue
		var up:=(i%2==0)!=(w.braces%2==0)
		match w.braces:
			0,1:
				if edge or posts_.size()<4:
					# Tension brace curving from the post to the sill.
					var sgn:=1. if i==1 else -1.
					var x0:float=a if i==1 else b
					var reach:=minf(b-a,.95)
					curve(w,x0,w.top-.35,x0+sgn*reach,rail+.12,depth,proud-.01,tone(i),.10)
					curve(w,x0,rail-.35,x0+sgn*reach,base+.22,depth,proud-.01,tone(i+2),.10)
			2:
				bar(w,a,base+.2 if up else rail-.08,b,rail-.08 if up else base+.2,.12,depth,proud-.012,tone(i),false)
				if edge:bar(w,a,rail+.08 if up else w.top-.2,b,w.top-.2 if up else rail+.08,.12,depth,proud-.012,tone(i+4),false)
			3:
				# St Andrew's cross below the rail.
				bar(w,a,base+.2,b,rail-.08,.11,depth,proud-.012,tone(i),false)
				bar(w,a,rail-.08,b,base+.2,.11,depth,proud-.016,tone(i+1),false)
	m.group=stage

func curve(w:Wall,s0:float,y0:float,s1:float,y1:float,depth:float,proud:float,color:Color,bow:float)->void:
	var last:=Vector2(s0,y0)
	var d:=Vector2(s1-s0,y1-y0)
	var side:=Vector2(-d.y,d.x).normalized()*bow*signf(d.x)*-1.
	for i in range(1,5):
		var t:=i/4.
		var p:=Vector2(s0,y0)+d*t+side*sin(PI*t)
		var step:=(p-last).normalized()*.02
		bar(w,last.x-step.x,last.y-step.y,p.x+step.x,p.y+step.y,.14,depth,proud,color,false)
		last=p

func logs(w:Wall,half:float)->void:
	var stage:=m.group
	var r:=.135
	var rise:=.235
	var y:=w.low+r+w.shift*rise*.5
	var i:=0
	while y<w.top+r*.6:
		m.group="frame" if i%3==0 else stage
		var spans:=runs(w,y-.08,y+.08,-.02,true)
		for s:Array in spans:
			var a:float=s[0]
			var b:float=s[1]
			if a<=-w.ends[0]+.01 and w.corner[0]:a-=.24+.05*sin(i*3.1)
			if b>=w.length()+w.ends[2]-.01 and w.corner[1]:b+=.24+.05*sin(i*4.7)
			m.pole(w.at(a,y),w.at(b,y),r*(1.03 if i%2==0 else .96),r*(.96 if i%2==0 else 1.03),"timber",tone(i)*Color(1.12,1.07,1.),8)
		y+=rise
		i+=1
	m.group=stage

# ------------------------------------------------------------------ gables
## The triangle or trapezium above a wall plate. crop: height of a half hip.
func gable(w:Wall,rise:float,crop:float,kind:String,holes:Array=[],bend:=.5)->void:
	var k:Dictionary=KINDS.get(kind,KINDS.daub)
	var half:float=k.thick*.5
	var recess:=.035 if k.frame in ["boxframe","closestud","grid"] else 0.
	var from:float=-w.ends[0]
	var to:float=w.length()+w.ends[2]
	var mid:=lerpf(from,to,bend)
	var outer:String=k.outer
	var tone_:=infill if outer in ["limewash","daub","mudplaster","brick"] else timber if outer in ["boards","timber"] else stone if outer in ["ashlar","rubble","fieldstone"] else Color.WHITE
	if k.frame=="logs":outer="boards"
	m.group="upper"
	var top:=w.top+rise
	var cut:=w.top+crop if crop<rise else top
	var at_height:=func(y:float)->Vector2:
		var t:=clampf((y-w.top)/rise,0.,1.)
		return Vector2(lerpf(from,mid,t),lerpf(to,mid,t))
	var levels:=[w.top,cut]
	for o:Dictionary in holes:
		levels.append(o.sill)
		levels.append(o.head)
	levels.sort()
	for face_ in 2:
		var depth:=half-recess if face_==0 else -half
		var mat:=outer if face_==0 else str(k.inner)
		var color:=tone_ if face_==0 else infill.lerp(Color.WHITE,.3)
		for i in range(1,levels.size()):
			var y0:float=levels[i-1]
			var y1:float=levels[i]
			if y1-y0<.01:continue
			var lo:Vector2=at_height.call(y0)
			var hi:Vector2=at_height.call(y1)
			var spans:=[[lo.x,lo.y,hi.x,hi.y]]
			for o:Dictionary in holes:
				if o.sill>y0+.001 or o.head<y1-.001:continue
				var next:=[]
				for part:Array in spans:
					if o.from>=part[1] or o.to<=part[0]:next.append(part);continue
					next.append([part[0],o.from,minf(part[2],o.from),o.from])
					next.append([o.to,part[1],o.to,maxf(part[3],o.to)])
				spans=next
			for s:Array in spans:
				oriented(w,[w.at(s[0],y0,depth),w.at(s[1],y0,depth),w.at(s[3],y1,depth),w.at(s[2],y1,depth)] if s[3]-s[2]>.005 else [w.at(s[0],y0,depth),w.at(s[1],y0,depth),w.at((s[2]+s[3])*.5,y1,depth)],
					[Vector2(s[0],-y0),Vector2(s[1],-y0),Vector2(s[3],-y1),Vector2(s[2],-y1)] if s[3]-s[2]>.005 else [Vector2(s[0],-y0),Vector2(s[1],-y0),Vector2((s[2]+s[3])*.5,-y1)],
					mat,[color,color,color,color] if s[3]-s[2]>.005 else [color,color,color],face_==0)
	var hole:=Wall.new()
	hole.a=w.a
	hole.b=w.b
	hole.out=w.out
	hole.low=w.top
	hole.top=top
	hole.kind=kind
	hole.ground=false
	hole.openings=holes
	if not holes.is_empty():
		reveals(hole,w.top,top,half-recess,-half,outer,tone_)
		for o:Dictionary in holes:
			if o.get("loft",false):opening(hole,o,half)
	if w.plain:return
	m.group="frame"
	var depth:=half-recess
	var width:float=to-from
	match k.frame:
		"boxframe","closestud","grid":
			var pitch_:=.17
			bar(w,from,w.top+.09,to,w.top+.09,.19,depth,.06,tone(3))
			# Principal rafters follow the roof.
			var under:=.12
			var share:=minf(1.,crop/rise)
			var peak_:=Vector2(mid,top-under)
			var left:=Vector2(from+.05,w.top+.02)
			var right:=Vector2(to-.05,w.top+.02)
			var p:=left.lerp(peak_,share)
			var q:=right.lerp(peak_,share)
			bar(w,left.x,left.y,p.x,p.y,pitch_,depth,.05,tone(4),false)
			bar(w,right.x,right.y,q.x,q.y,pitch_,depth,.05,tone(5),false)
			if share<1.:bar(w,p.x,p.y-.06,q.x,q.y-.06,pitch_,depth,.05,tone(6),false)
			var collars:=[.42] if rise<3.4 else [.30,.60]
			for c:float in collars:
				if rise*c>crop-.25:continue
				var e:Vector2=at_height.call(w.top+rise*c)
				var cut_:=holes.filter(func(o):return o.sill<w.top+rise*c+.08 and o.head>w.top+rise*c-.08)
				if not cut_.is_empty():
					bar(w,e.x+.1,w.top+rise*c,cut_[0].from,w.top+rise*c,.15,depth,.045,tone(6))
					bar(w,cut_[-1].to,w.top+rise*c,e.y-.1,w.top+rise*c,.15,depth,.045,tone(6))
				else:bar(w,e.x+.1,w.top+rise*c,e.y-.1,w.top+rise*c,.15,depth,.045,tone(6))
			var n:=maxi(2,roundi(width/(1.15 if k.frame!="closestud" else .6)))
			for i in range(1,n):
				var s:=lerpf(from,to,float(i)/n)
				var reach:float=rise*(1.-absf(s-mid)/(width*.5))-.14
				if reach<.35 or holes.any(func(o):return s>o.from-.12 and s<o.to+.12):continue
				if crop<rise:reach=minf(reach,crop)
				bar(w,s,w.top+.15,s,w.top+reach,.13,depth,.036,tone(i+8),false)
		"posts","palisade":
			var n:=maxi(2,roundi(width/1.3))
			for i in range(1,n):
				var s:=lerpf(from,to,float(i)/n)
				var reach:=minf(rise*(1.-absf(s-mid)/(width*.5))-.05,crop)
				if reach<.3 or holes.any(func(o):return s>o.from-.1 and s<o.to+.1):continue
				m.pole(w.at(s,w.top,half-.02),w.at(s,w.top+reach,half-.02),.08,.07,"timber",tone(i),6,false)
		"staves","studs","logs":
			bar(w,from,w.top+.06,to,w.top+.06,.18,depth,.05,tone(3))
		"lacing":
			trim(w,w.top+.03,w.top+.16,half,.022,"timber",paint)

# ---------------------------------------------------------------- openings
func opening(w:Wall,o:Dictionary,half:float)->void:
	var stage:=m.group
	m.group="marks" if o.get("loft",false) else "upper"
	if o.type=="door" and o.style!="boards":door(w,o,half)
	else:window(w,o,half)
	m.group=stage

func door(w:Wall,o:Dictionary,half:float)->void:
	var width:float=o.to-o.from
	var head:float=o.head
	var style:String=o.style
	var arch:float=o.get("arch",0.)
	var stonework:bool=profile(w).outer in ["ashlar","rubble","fieldstone","brick","romanbrick","limewash","mudbrick","mudplaster"] and profile(w).frame in ["none","lacing"]
	if style=="gap":
		if arch>0.:voussoirs(w,o,half)
		return
	var dress:=stone if stonework else timber
	var frame:="ashlar" if stonework and age>=2 else "timber"
	# Casing
	if arch>0.:voussoirs(w,o,half)
	if frame=="ashlar" and arch<=0.:
		for s:float in [o.from-.09,o.to+.09]:m.beam(w.at(s,o.sill,half),w.at(s,head+.02,half),(w.at(1,0)-w.at(0,0)),.20,.09,"ashlar",stone)
		m.beam(w.at(o.from-.24,head+.13,half),w.at(o.to+.24,head+.13,half),Vector3.UP,.25,.13,"ashlar",stone.lightened(.03))
	elif arch<=0.:
		var tall:=age==1 and stonework
		for s:float in [o.from+.05,o.to-.05]:m.beam(w.at(s,o.sill,half+.01),w.at(s,head,half+.01),(w.at(1,0)-w.at(0,0)),.14,.12,"timber",paint if tall else timber)
		m.beam(w.at(o.from-.20,head+.07,half+.01),w.at(o.to+.20,head+.07,half+.01),Vector3.UP,.20,.15,"timber",paint if tall else timber)
	m.box(w.at((o.from+o.to)*.5,o.sill+.02,half*.5),Vector3(width+.1 if absf(w.out.y)>.5 else half*2.+.3,.07,half*2.+.3 if absf(w.out.y)>.5 else width+.1),"ashlar" if age>1 else "fieldstone",stone.darkened(.05))
	match style:
		"open":
			m.group="frame"
			# Braced lintel over a working front.
			for i in 2:
				var s:float=o.from if i==0 else o.to
				var sgn:=1. if i==0 else -1.
				if width>1.9:m.beam(w.at(s,head-.62,half-.06),w.at(s+sgn*.62,head,half-.06),Vector3(w.out.x,0,w.out.y),.11,.13,"timber",timber)
			if width>3.4:
				m.beam(w.at((o.from+o.to)*.5,0,half-.08),w.at((o.from+o.to)*.5,head,half-.08),Vector3(w.out.x,0,w.out.y),.17,.17,"timber",timber)
		"hide":
			for i in 3:
				var s0:float=lerpf(o.from+.1,o.to-.1,i/3.)*.35+o.from*.65+.03
				m.quad(w.at(s0,.12,half-.06+.05*i),w.at(s0+.16,.10,half+.0+.03*i),w.at(s0+.14,head-.02,half-.02),w.at(s0,head-.02,half-.05),"hide",Color(.95,.88,.78))
		"tent":pass
		_:
			m.group="signs"
			var leaves:=2 if width>1.5 or style=="double" else 1
			var each:=(width-.16)/leaves
			for i in leaves:
				var left:=i==0 and leaves==2 or leaves==1 and (seed_+int(w.a.x))%2==0
				var hinge:float=o.from+.09 if left else o.to-.09
				leaf(w,hinge,1. if left else -1.,each,o.sill+.06,head-arch*.0-.03,half+.06,deg_to_rad(104.+7.*i) if leaves==1 or width>2.2 else deg_to_rad(112.),style,arch)

func leaf(w:Wall,hinge:float,sgn:float,width:float,low:float,high:float,depth:float,angle:float,style:String,arch:=0.)->void:
	var dir:=(w.b-w.a).normalized()*sgn
	var turned_:=dir*cos(angle)+w.out*sin(angle)
	var start:=w.at(hinge,0.,depth)
	var axis:=Vector3(turned_.x,0,turned_.y)
	var face_:=axis.cross(Vector3.UP).normalized()
	var top:=high-arch*.55
	var color:=timber.lightened(.06)
	var mat:="wattle" if style=="wattle" else "boards"
	for side:float in [1.,-1.]:
		var o:=face_*.028*side
		var a:=start+o+Vector3.UP*low
		var b:=start+o+axis*width+Vector3.UP*low
		var c:=b+Vector3.UP*(top-low)
		var d:=a+Vector3.UP*(top-low)
		if side>0.:m.quad(b,a,d,c,mat,color,Vector2(.13,-low))
		else:m.quad(a,b,c,d,mat,color,Vector2(.13,-low))
	m.beam(start+axis*(width-.0)+Vector3.UP*low,start+axis*width+Vector3.UP*top,axis,.03,.056,"timber",timber)
	m.beam(start+Vector3.UP*top,start+axis*width+Vector3.UP*top,axis,.0,.056,"timber",timber,false)
	for y:float in [low+.30,top-.30]:
		for side:float in [1.,-1.]:
			var iron:=age>=2 and side>0.
			m.beam(start+face_*.036*side+Vector3.UP*y,start+face_*.036*side+axis*width*.88+Vector3.UP*y,Vector3.UP,.05 if iron else .12,.02,"paint" if iron else "timber",Color("2c2a28") if iron else timber.darkened(.1))
	if age>=2:
		var ring:=start+axis*width*.86+Vector3.UP*(low+1.0)
		m.box(ring+face_*.05,Vector3(.07,.11,.07),"paint",Color("2c2a28"),atan2(face_.x,face_.z))

func voussoirs(w:Wall,o:Dictionary,half:float)->void:
	var points:=arch_points(o)
	var mid:=Vector2((o.from+o.to)*.5,o.head-o.arch)
	var ring:=.24 if age>=3 else .20
	var mat:="ashlar" if age>=3 else "romanbrick"
	for i in range(1,points.size()):
		var p:Vector2=points[i-1]
		var q:Vector2=points[i]
		var n:=((p+q)*.5-mid).normalized()
		var c:Vector2=(p+q)*.5+n*ring*.5
		var d:=(q-p)
		m.beam(w.at(c.x-d.x*.53,c.y-d.y*.53,half),w.at(c.x+d.x*.53,c.y+d.y*.53,half),w.at(n.x,n.y)-w.at(0,0),ring,.07,mat,(stone if mat=="ashlar" else Color.WHITE)*(.95+.09*float(i%2)))
	for s:float in [o.from-.10,o.to+.10]:
		m.beam(w.at(s,o.sill,half),w.at(s,o.head-o.arch,half),w.at(1,0)-w.at(0,0),.20,.07,mat,stone if mat=="ashlar" else Color.WHITE)

func window(w:Wall,o:Dictionary,half:float)->void:
	var width:float=o.to-o.from
	var tall:float=o.head-o.sill
	var style:String=o.style
	var arch:float=o.get("arch",0.)
	var k:=profile(w)
	var masonry:bool=k.frame in ["none"] and k.outer!="turf"
	var mid:float=(o.from+o.to)*.5
	if style in ["hole","slit"]:
		if style=="slit" or age==0:
			if style=="slit" and age>=2:
				for s:float in [o.from-.07,o.to+.07]:m.beam(w.at(s,o.sill-.06,half),w.at(s,o.head+.06,half),w.at(1,0)-w.at(0,0),.16,.05,"ashlar",stone)
			return
	if arch>0.:voussoirs(w,o,half)
	elif masonry and age>=2:
		for s:float in [o.from-.07,o.to+.07]:m.beam(w.at(s,o.sill,half),w.at(s,o.head,half),w.at(1,0)-w.at(0,0),.15,.07,"ashlar",stone)
		m.beam(w.at(o.from-.18,o.head+.09,half),w.at(o.to+.18,o.head+.09,half),Vector3.UP,.18,.10,"ashlar",stone)
	if masonry:m.beam(w.at(o.from-.16,o.sill-.05,half+.03),w.at(o.to+.16,o.sill-.05,half+.03),Vector3.UP,.10,.16,"ashlar" if age>=2 else "timber",stone if age>=2 else timber)
	var deep:=half-.10 if half>.18 else half-.03
	var colour:=paint if age==1 else timber
	if age==1:
		# The Town Mosaic shows red sashes divided by a cross.
		for s:float in [o.from+.04,o.to-.04]:m.beam(w.at(s,o.sill,half+.01),w.at(s,o.head,half+.01),w.at(1,0)-w.at(0,0),.10,.08,"timber",colour)
		for y:float in [o.sill+.04,o.head-.04]:m.beam(w.at(o.from,y,half+.01),w.at(o.to,y,half+.01),Vector3.UP,.10,.08,"timber",colour)
		m.beam(w.at(mid,o.sill,deep),w.at(mid,o.head,deep),w.at(1,0)-w.at(0,0),.06,.06,"timber",colour)
		m.beam(w.at(o.from,(o.sill+o.head)*.5,deep),w.at(o.to,(o.sill+o.head)*.5,deep),Vector3.UP,.06,.06,"timber",colour)
		backing(w,o,deep-.04,"cloth",Color(.86,.72,.44))
		return
	match style:
		"hatch":
			# Lower shutter let down as a counter, upper one propped as a canopy.
			var far:=half+.62
			flat([w.at(o.from,o.sill,half),w.at(o.from,o.sill,far),w.at(o.to,o.sill,far),w.at(o.to,o.sill,half)],[Vector2(0,o.from),Vector2(.6,o.from),Vector2(.6,o.to),Vector2(0,o.to)],Vector3.UP,"boards",timber.lightened(.1))
			flat([w.at(o.from,o.sill-.05,half),w.at(o.from,o.sill-.05,far),w.at(o.to,o.sill-.05,far),w.at(o.to,o.sill-.05,half)],[Vector2(0,o.from),Vector2(.6,o.from),Vector2(.6,o.to),Vector2(0,o.to)],Vector3.DOWN,"boards",timber.darkened(.3))
			m.beam(w.at(o.from,o.sill-.025,far),w.at(o.to,o.sill-.025,far),Vector3.UP,.06,.04,"timber",timber)
			for s:float in [o.from+.12,o.to-.12]:
				m.beam(w.at(s,o.sill-.5,half),w.at(s,o.sill-.05,far-.1),w.at(1,0)-w.at(0,0),.07,.07,"timber",timber)
				m.beam(w.at(s,o.head-.02,far+.02),w.at(s,o.head-.52,half),w.at(1,0)-w.at(0,0),.03,.03,"timber",timber)
			for side in 2:
				flat([w.at(o.from,o.head,half),w.at(o.from,o.head+.06,far+.1),w.at(o.to,o.head+.06,far+.1),w.at(o.to,o.head,half)],[Vector2(0,o.from),Vector2(.7,o.from),Vector2(.7,o.to),Vector2(0,o.to)],Vector3.UP if side==0 else Vector3.DOWN,"boards",shutter_paint if side==0 else timber.darkened(.2))
			for i in 4:goods(w.at(lerpf(o.from+.2,o.to-.2,i/3.),o.sill,half+.32),i)
			return
		"slats":
			var n:=maxi(2,roundi(tall/.17))
			for i in n:
				var y:=lerpf(o.sill+.05,o.head-.05,(i+.5)/n)
				m.beam(w.at(o.from,y,half-.02),w.at(o.to,y,half-.02),Vector3(w.out.x,.8,w.out.y),.13,.02,"timber",timber.lightened(.08))
			return
		"boards":
			# Closed loading doors of a loft.
			for side in 2:
				flat([w.at(o.from,o.sill,deep),w.at(o.to,o.sill,deep),w.at(o.to,o.head,deep),w.at(o.from,o.head,deep)],[Vector2(o.from,-o.sill),Vector2(o.to,-o.sill),Vector2(o.to,-o.head),Vector2(o.from,-o.head)],Vector3(w.out.x,0,w.out.y)*(1. if side==0 else -1.),"boards",shutter_paint)
			m.beam(w.at(mid,o.sill,deep+.02),w.at(mid,o.head,deep+.02),w.at(1,0)-w.at(0,0),.05,.05,"timber",timber)
			for y:float in [o.sill+tall*.2,o.sill+tall*.8]:m.beam(w.at(o.from+.05,y,deep+.02),w.at(o.to-.05,y,deep+.02),Vector3.UP,.06,.03,"paint",Color("2c2a28"))
		"shutter":
			grille(w,o,deep,colour)
			shutters(w,o,half)
		"gothic":
			var sub:=maxi(2,roundi(width/.62)) if width>.8 else 1
			for i in range(1,sub):
				var s:=lerpf(o.from,o.to,float(i)/sub)
				m.beam(w.at(s,o.sill,deep),w.at(s,o.head-arch*(.42 if sub==2 else .55),deep),w.at(1,0)-w.at(0,0),.09,.12,"ashlar",stone)
			if arch>.35 and width>.85:ring(w,Vector2(mid,o.head-arch*.55),minf(width*.18,arch*.30),deep)
			backing(w,o,deep-.05,"lattice",Color(1,1,1))
		_:
			if age>=3:
				var sub:=clampi(roundi(width/.62),1,6)
				for i in range(0,sub+1):
					var s:=lerpf(o.from+.03,o.to-.03,float(i)/sub)
					m.beam(w.at(s,o.sill,deep),w.at(s,o.head-arch*.4,deep),w.at(1,0)-w.at(0,0),.07,.08,"timber",timber)
				for y:float in [o.sill+.03,o.sill+tall*.62,o.head-.03]:
					if arch<=0. or y<o.head-arch:m.beam(w.at(o.from,y,deep),w.at(o.to,y,deep),Vector3.UP,.07,.08,"timber",timber)
				backing(w,o,deep-.05,"lattice",Color.WHITE)
				if o.get("shutters",false):shutters(w,o,half)
			else:
				grille(w,o,deep,Color("3a3632") if age==2 else colour)
				if age==2 and o.get("shutters",true):shutters(w,o,half)

func backing(w:Wall,o:Dictionary,depth:float,mat:String,color:Color)->void:
	if o.get("arch",0.)>0.:
		var spring:float=o.head-o.arch
		m.face(corners(w,o.from,o.to,o.sill,spring,depth),PackedVector2Array([Vector2(o.from,-o.sill),Vector2(o.to,-o.sill),Vector2(o.to,-spring),Vector2(o.from,-spring)]),mat,color)
		var points:=arch_points(o)
		for i in range(1,points.size()):
			var p:Vector2=points[i-1]
			var q:Vector2=points[i]
			m.face(PackedVector3Array([w.at(p.x,spring,depth),w.at(q.x,spring,depth),w.at(q.x,q.y,depth),w.at(p.x,p.y,depth)]),PackedVector2Array([Vector2(p.x,-spring),Vector2(q.x,-spring),Vector2(q.x,-q.y),Vector2(p.x,-p.y)]),mat,color)
	else:m.face(corners(w,o.from,o.to,o.sill,o.head,depth),PackedVector2Array([Vector2(o.from,-o.sill),Vector2(o.to,-o.sill),Vector2(o.to,-o.head),Vector2(o.from,-o.head)]),mat,color)

## A few recognisable wares on the counter.
func goods(at:Vector3,i:int)->void:
	var stage:=m.group
	m.group="detail"
	match wares:
		"bread":m.turned(at,[[.0,0.],[.13,.0],[.15,.05],[.10,.11],[0.,.13]],"paint",Color("b9803f").darkened(.08*(i%2)),8)
		"cloth":m.beam(at+Vector3(-.0,.07,0),at+Vector3(0,.07,0)+Vector3(.0,.0,.001)+Vector3(.28,0,0),Vector3.UP,.14,.14,"cloth",[Color("a63d32"),Color("3f6d8c"),Color("c79a3a"),Color("5d7a46")][i%4])
		"pots":m.turned(at,[[.06,0.],[.12,.09],[.11,.18],[.05,.23],[.07,.27]],"paint",Color("b0673f").lightened(.12*(i%3)),9)
		"metal":m.beam(at+Vector3(-.12,.03,0),at+Vector3(.16,.03,.05),Vector3.UP,.05,.06,"paint",Color("55585c").lightened(.12*(i%2)))
		_:m.turned(at,[[.10,0.],[.15,.12],[.14,.13]],"wattle",Color(1,.92,.8),9)
	m.group=stage

func corners(w:Wall,s0:float,s1:float,y0:float,y1:float,depth:float)->PackedVector3Array:
	return PackedVector3Array([w.at(s0,y0,depth),w.at(s1,y0,depth),w.at(s1,y1,depth),w.at(s0,y1,depth)])

func ring(w:Wall,center:Vector2,radius:float,depth:float)->void:
	for i in 8:
		var a:=TAU*i/8.
		var b:=TAU*(i+1)/8.
		m.beam(w.at(center.x+cos(a)*radius,center.y+sin(a)*radius,depth),w.at(center.x+cos(b)*radius,center.y+sin(b)*radius,depth),Vector3(w.out.x,0,w.out.y),.10,.07,"ashlar",stone)

func grille(w:Wall,o:Dictionary,depth:float,color:Color)->void:
	var stage:=m.group
	m.group="detail"
	var width:float=o.to-o.from
	var n:=maxi(1,roundi(width/.2))
	for i in range(1,n):
		var s:=lerpf(o.from,o.to,float(i)/n)
		m.beam(w.at(s,o.sill,depth),w.at(s,o.head,depth),w.at(1,0)-w.at(0,0),.03,.03,"timber",color,false)
	m.beam(w.at(o.from,(o.sill+o.head)*.5,depth),w.at(o.to,(o.sill+o.head)*.5,depth),Vector3.UP,.03,.03,"timber",color,false)
	m.group=stage

func shutters(w:Wall,o:Dictionary,half:float)->void:
	var each:float=(o.to-o.from)*.5
	for i in 2:
		var s:float=o.from-.03 if i==0 else o.to+.03
		if (i==0 and s-each<-w.ends[0]) or (i==1 and s+each>w.length()+w.ends[2]):continue
		if w.openings.any(func(p):return p!=o and p.from<s+(each if i==1 else 0.) and p.to>s-(each if i==0 else 0.)):continue
		leaf_flat(w,s,-1. if i==0 else 1.,each,o.sill,o.head,half+.045)

func leaf_flat(w:Wall,s:float,sgn:float,width:float,low:float,high:float,depth:float)->void:
	var color:=timber.lightened(.05)
	if age>=3:color=shutter_paint
	var a:=w.at(s,low,depth)
	var b:=w.at(s+sgn*width,low,depth+.05)
	var up:=Vector3.UP*(high-low)
	var mat:="boards"
	for side in 2:
		var p:=[a,b,b+up,a+up]
		flat(p,[Vector2(s,-low),Vector2(s+width,-low),Vector2(s+width,-high),Vector2(s,-high)],Vector3(w.out.x,0,w.out.y)*(1. if side==0 else -1.),mat,color)
	for y:float in [low+.14,high-.14]:
		m.beam(a.lerp(b,.04)+Vector3.UP*(y-low)+Vector3(w.out.x,0,w.out.y)*.012,a.lerp(b,.96)+Vector3.UP*(y-low)+Vector3(w.out.x,0,w.out.y)*.012,Vector3.UP,.07,.02,"timber",color.darkened(.15))

var shutter_paint:=Color.WHITE
var wares:=""
