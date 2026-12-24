extends RefCounted
## Historical roofs over any four-sided range, plus cones, apses, polygonal
## hips, pents and terraces. All sizes are metres; pitches are degrees.
const Mesh_=preload("res://scripts/heritage_mesh.gd")
## thick: depth of the covering at the eave. step: exposed length of one
## course, matched to the baked map. over: eaves, verge: gable projection.
const COVERS:={
	"thatch":{"piece":["tuft_a","tuft_b"],"mat":"thatch","thick":.30,"step":.50,"over":.52,"verge":.42,"pitch":48,"ridge":"straw","soft":true},
	"reed":{"piece":["sedge_a","sedge_b"],"mat":"oldreed","thick":.30,"step":.50,"over":.52,"verge":.40,"pitch":50,"ridge":"straw","soft":true},
	"turf":{"mat":"turf","thick":.24,"step":1.,"over":.30,"verge":.22,"pitch":38,"ridge":"turf","soft":true},
	"bark":{"mat":"bark","thick":.07,"step":.50,"over":.42,"verge":.34,"pitch":42,"ridge":"poles"},
	"hide":{"mat":"hide","thick":.03,"step":1.,"over":.16,"verge":.12,"pitch":52,"ridge":"poles"},
	"boards":{"mat":"boards","thick":.07,"step":1.,"over":.42,"verge":.36,"pitch":40,"ridge":"board"},
	"shingle":{"piece":["shake_a","shake_b"],"wide":.148,"mat":"shingle","thick":.05,"step":.2222,"over":.40,"verge":.30,"pitch":48,"ridge":"board"},
	"claytile":{"piece":["clay_a","clay_b"],"wide":.1667,"mat":"claytile","thick":.045,"step":.2,"over":.36,"verge":.24,"pitch":50,"ridge":"tile"},
	"slate":{"piece":["slate_a"],"wide":.20,"mat":"slate","thick":.035,"step":.1818,"over":.30,"verge":.16,"pitch":54,"ridge":"lead"},
	"stoneslab":{"piece":["slab_a"],"wide":.29,"mat":"stoneslab","thick":.07,"step":.2857,"over":.30,"verge":.16,"pitch":44,"ridge":"stone"},
	"romantile":{"mat":"romantile","thick":.07,"step":.4,"over":.46,"verge":.26,"pitch":23,"ridge":"tile"},
}
var m:Mesh_
var spec:Dictionary
var cover:Dictionary
var tint:=Color.WHITE
var timber:=Color.WHITE
var noise:=0

func _init(mesh:Mesh_,cover_name:String,colour:Color,wood:Color,seed_:int)->void:
	m=mesh
	cover=COVERS[cover_name]
	tint=colour
	timber=wood
	noise=seed_

func jitter(i:int,j:int)->float:
	return fposmod(sin(float(i)*12.9898+float(j)*78.233+noise*3.7)*43758.5453,1.)-.5

## One range with a ridge. q0-q1 is the front wall line, q3-q2 the rear one.
## ends: "gable", "half", "hip" or {"join": [plate, tan, half span]} where the
## range runs into the slope of a larger roof.
class Span:
	var q:PackedVector2Array
	var plate:float
	var pitch:float
	var over:Array   # left, right eave
	var verge:Array  # front, rear
	var ends:Array
	var sag:=0.
	var notches:Array=[] # {side, from, to, y}
	var width:float
	var length:float
	var slope:float

	func _init(quad_:PackedVector2Array,plate_:float,pitch_:float)->void:
		q=quad_
		plate=plate_
		pitch=pitch_
		slope=tan(deg_to_rad(pitch_))
		width=(q[0].distance_to(q[1])+q[3].distance_to(q[2]))*.5
		length=((q[0]+q[1])*.5).distance_to((q[3]+q[2])*.5)

	func ridge()->float:
		return plate+width*.5*slope

	## Plan point: metres back from the front wall, metres right of the ridge.
	func at(along:float,across:float)->Vector2:
		var s:=along/length
		var u:=across/width+.5
		return q[0].lerp(q[1],u).lerp(q[3].lerp(q[2],u),s)

	func point(along:float,across:float,y:float)->Vector3:
		var p:=at(along,across)
		if sag>0.:
			var x:=clampf(along/length,0.,1.)
			y-=sag*4.*x*(1.-x)*clampf(1.-absf(across)/(width*.5),0.,1.)
		return Vector3(p.x,y,p.y)

	## How far the covering runs past (negative) or short of an end wall at
	## the height where the slope is `run` metres from the eave edge.
	func inset(end:int,run:float,y:float,eave:float)->float:
		var e:Variant=ends[end]
		var project:float=verge[end]
		if e is Dictionary:return -clampf((y-float(e.join[0]))/float(e.join[1]),0.,float(e.join[2]))
		var total:=width*.5+eave
		match e:
			"hip":return minf(-project+run*steep(end),length*.5)
			"half":return minf(-project+maxf(0.,run-total*.52)*steep(end),length*.5)
		return -project

	func steep(end:int)->float:
		var total:=width*.5+maxf(over[0],over[1])
		var share:=1. if ends[end]=="hip" else .48
		return minf(.92,(length*.5+float(verge[end]))/(total*share))

func gable_kind(e:Variant)->String:
	return "join" if e is Dictionary else str(e)

func build(r:Span,hang:Array=[])->void:
	m.group="roof"
	for side in 2:slope(r,side)
	for end in 2:
		if gable_kind(r.ends[end]) in ["hip","half"]:hip(r,end)
		elif gable_kind(r.ends[end])=="gable":bargeboard(r,end)
	ridge(r)
	weights(r)
	underside(r)
	rafters(r)

## Modelled pieces: a full row at the eave, and here and there one that has
## slipped or been replaced. Straw gets a fringe at the eave only.
func loose(a:Vector3,b:Vector3,up:Vector3,row:int,key:int)->void:
	var along:=b-a
	var length:=along.length()
	if length<.3:return
	along/=length
	var z:=along.cross(up).normalized()
	if z.y<0.:z=-z
	var names:Array=cover.piece
	if cover.get("soft",false):
		if row>0:
			# Every course ends in cut straw that lies over the one below.
			var few:=int(length/.20)
			for i in few:
				var p:=a.lerp(b,(i+.5+.35*jitter(i,row*5+key))/few)+z*(-.030+.03*jitter(i,row+key))-up*(.03+.05*jitter(i+7,row))
				m.place(names[(i+row)%names.size()],Mesh_.seat(p,(z+Vector3(-up.x,0,-up.z)*.55),up,Vector3(1.15,.95+.5*absf(jitter(i,row+key)),.75),jitter(i,key+row*3)*.34),tint*(.97+jitter(i,row*11+key)*.34))
			return
		var n:=int(length/.085)
		for i in n:
			var p:=a.lerp(b,(i+.5)/n)+Vector3.DOWN*(float(cover.thick)*(.35+.55*(i%3)*.5))+Vector3(-up.x,0,-up.z)*.03
			m.place(names[i%names.size()],Mesh_.seat(p,Vector3(-up.x,.15,-up.z),up,Vector3(1.1,1.+.5*absf(jitter(i,key)),1.1),jitter(i,key+3)*.3),tint*(1.+jitter(i,key+5)*.28))
		return
	var wide:float=cover.wide
	var n:=int(length/wide)
	for i in n:
		if row>0 and jitter(i+key,row*7)+.5>.16:continue
		var p:=a.lerp(b,(i+.5)/n)+z*(.004 if row==0 else .007)-up*(.022 if row==0 else .03*(jitter(i,row)+.5))
		var pose:=Mesh_.seat(p,z,up,Vector3.ONE,jitter(i+key,row+3)*(.05 if row==0 else .16))
		var c:=shade(tint,i+key,row,.34)
		if jitter(i,row+key+9)>.36:c=c.lerp(Color(.80,.80,.70),.35)
		m.place(names[int((jitter(i+key,row+5)+.5)*names.size()*.999)],pose,c)

func ridge_tiles(a:Vector3,b:Vector3,size:float)->void:
	var length:=a.distance_to(b)
	var n:=maxi(1,roundi(length/.335))
	var along:=(b-a)/length
	var kind:="cap" if cover.mat=="romantile" else "ridge"
	for i in n:
		var p:=a.lerp(b,(i+.5)/n)
		var y:=(Vector3.UP-along*along.y).normalized()
		m.place(kind,Transform3D(Basis(along*(length/n)/.335,y*size,along.cross(y)*size),p),shade(tint,i,77,.26).darkened(.04))

func shade(base:Color,i:int,j:int,span:=.10)->Color:
	return base*(1.+jitter(i,j)*span)

## Straw is renewed piece by piece: pale new patches, grey old ones.
func mended(tone:Color,along:float,up:float)->Color:
	var field:=sin(along*.83+noise)*sin(up*1.21+noise*1.7)+.55*sin(along*2.1-up*1.3+noise*.6)
	if field>.55:return tone.lerp(Color(1.42,1.22,.80)*tone.get_luminance()/tint.get_luminance(),.62)
	if field<-.75:return tone.lerp(Color(.62,.60,.54),.45)
	return tone

## Poles laid on the straw against the wind, tied across, with stones at the eaves.
func weights(r:Span)->void:
	if not cover.get("soft",false) or cover.ridge!="straw" or r.length<3.:return
	var many:=posmod(noise,3)!=2
	var lift:float=cover.thick+.055
	m.group="roof"
	for side in 2:
		var eave:float=r.over[side]
		var sgn:=-1. if side==0 else 1.
		var total:=r.width*.5+eave
		var lay:=func(along:float,d:float)->Vector3:
			return r.point(along,sgn*(total-d),r.plate+(d-eave)*r.slope+lift)
		var span:=func(d:float)->Vector2:
			var y:=r.plate+(d-eave)*r.slope
			return Vector2(r.inset(0,d,y,eave),r.length-r.inset(1,d,y,eave))
		# Rods along the slope.
		for share:float in ([.20,.50,.80] if many else [.80]):
			var d:=total*share
			var reach:Vector2=span.call(d)
			var from:=reach.x+.12;var to:=reach.y-.12
			var n:=maxi(1,ceili((to-from)/2.2))
			for i in n:
				var a:=lerpf(from,to,float(i)/n)-.12;var b:=lerpf(from,to,float(i+1)/n)+.12
				var mid:=(a+b)*.5
				if r.notches.any(func(c):return c.side==side and mid>c.from-1.1 and mid<c.to+1.1):continue
				m.pole(lay.call(maxf(a,from),d+.03*jitter(i,side)),lay.call(minf(b,to),d+.03*jitter(i+5,side)),.030,.024,"timber",timber.darkened(.12),5,false)
		if not many:continue
		# Poles down it, crossing over the ridge.
		var count:=maxi(2,roundi(r.length/1.55))
		for i in count:
			var along:=lerpf(.35,r.length-.35,(i+.5+.25*jitter(i,side+3))/count)
			if r.notches.any(func(c):return c.side==side and along>c.from-.2 and along<c.to+.2):continue
			var top:=total*.98
			var low:=total*.06
			var ends:Vector2=span.call(top)
			if along<ends.x or along>ends.y:top=total*.55
			ends=span.call(top)
			if along<ends.x or along>ends.y:continue
			m.pole(lay.call(along,low)+Vector3.UP*.03,lay.call(along+.10*jitter(i,9),top)+Vector3.UP*.07,.038,.026,"timber",timber,6)
			m.place("foot",Mesh_.seat(lay.call(along,low)+Vector3.DOWN*.05,Vector3(lay.call(along,0.)-lay.call(along,.5)),Vector3.UP,Vector3.ONE*(.42+.2*jitter(i,side+7)),jitter(i,4)),Color(.82,.80,.76))

## The courses of one slope from eave to ridge.
func slope(r:Span,side:int)->void:
	var eave:float=r.over[side]
	var sgn:=-1. if side==0 else 1.
	var total:=r.width*.5+eave
	var climb:=sqrt(1.+r.slope*r.slope)
	var step:float=cover.step
	var rows:=maxi(1,ceili(total*climb/step))
	var lip:float=cover.thick
	var tilt:=0. if cover.get("soft",false) else minf(.028,lip*.55)
	var away:=r.point(0.,sgn,0.)-r.point(0.,0.,0.)
	var n:=maxi(1,ceili(r.length/(.8 if r.sag>0. or cover.get("soft",false) else 6.)))
	var soft:bool=cover.get("soft",false)
	for k in rows:
		var d0:=float(k)*step/climb
		var d1:=minf(float(k+1)*step/climb,total)
		if d1-d0<.004:continue
		var x0:=total-d0
		var x1:=total-d1
		var y0:=r.plate+(r.width*.5-x0)*r.slope
		var y1:=r.plate+(r.width*.5-x1)*r.slope
		var spans:=[]
		var a0:=r.inset(0,d0,y0,eave)
		var a1:=r.inset(0,d1,y1,eave)
		var b0:=r.length-r.inset(1,d0,y0,eave)
		var b1:=r.length-r.inset(1,d1,y1,eave)
		spans.append([a0,b0,a1,b1])
		for cut:Dictionary in r.notches:
			if cut.side!=side or y0>=cut.y:continue
			var next:=[]
			for s:Array in spans:
				if cut.to<=s[0] or cut.from>=s[1]:next.append(s);continue
				if cut.from>s[0]:next.append([s[0],cut.from,s[2],cut.from])
				if cut.to<s[1]:next.append([cut.to,s[1],cut.to,s[3]])
			spans=next
		for s:Array in spans:
			if s[1]-s[0]<.01 and s[3]-s[2]<.01:continue
			if cover.has("piece"):
				var up:=(r.point(s[0],sgn*x1,y1)-r.point(s[0],sgn*x0,y0)).normalized()
				loose(r.point(s[0],sgn*x0,y0+lip+tilt),r.point(s[1],sgn*x0,y0+lip+tilt),up,k,side*100)
			var pieces:=clampi(ceili(n*(s[1]-s[0])/r.length),1,40)
			for i in pieces:
				var t0:=float(i)/pieces
				var t1:=float(i+1)/pieces
				var l0:=lerpf(s[0],s[1],t0)
				var l1:=lerpf(s[0],s[1],t1)
				var u0:=lerpf(s[2],s[3],t0)
				var u1:=lerpf(s[2],s[3],t1)
				# Each course lies on the one below: lifted at its lower edge.
				var wave0:=jitter(int(l0*3.),k)*.045 if soft else 0.
				var wave1:=jitter(int(l1*3.),k)*.045 if soft else 0.
				var p:=[r.point(l0,sgn*x0,y0+lip+tilt+wave0),r.point(l1,sgn*x0,y0+lip+tilt+wave1),r.point(u1,sgn*x1,y1+lip),r.point(u0,sgn*x1,y1+lip)]
				var uv:=[Vector2(l0,-k*step),Vector2(l1,-k*step),Vector2(u1,-(k*step+(d1-d0)*climb)),Vector2(u0,-(k*step+(d1-d0)*climb))]
				var tone:=shade(tint,int(l0*2.)+side*31,k,.13)
				if soft:tone=mended(tone,l0+side*13.,float(k)*step)
				tone=tone.darkened(.16*(1.-minf(1.,d0/1.1))) if soft else tone
				if soft:
					# The butts of a course are beaten to a round nose.
					var nose:=[Vector3(p[0]).lerp(p[3],.20)+Vector3.UP*.034,Vector3(p[1]).lerp(p[2],.20)+Vector3.UP*.034]
					var seam:=[Vector2(uv[0]).lerp(uv[3],.20),Vector2(uv[1]).lerp(uv[2],.20)]
					plate([p[0],p[1],nose[1],nose[0]],[uv[0],uv[1],seam[1],seam[0]],Vector3.UP,tone.darkened(.07))
					plate([nose[0],nose[1],p[2],p[3]],[seam[0],seam[1],uv[2],uv[3]],Vector3.UP,tone)
				else:plate(p,uv,Vector3.UP,tone)
				if tilt>0. or k==0 or soft:
					var drop:=Vector3.DOWN*(lip if k==0 else .085 if soft else tilt)
					plate([p[0]+drop,p[1]+drop,p[1],p[0]],[Vector2(l0,.0),Vector2(l1,.0),Vector2(l1,-drop.length()),Vector2(l0,-drop.length())],away,tone.darkened(.24 if soft else .35))
		if cover.mat=="romantile" and k==0:imbrices(r,side,eave,total,climb)
	if cover.ridge=="poles" and lip<.05:return
	# Cut ends of the straw at a verge, or the sides of the last tiles.
	for end in 2:
		if gable_kind(r.ends[end])!="gable" and gable_kind(r.ends[end])!="half":continue
		var stop:=total*(1. if gable_kind(r.ends[end])=="gable" else .52)
		var steps:=5
		for k in steps:
			var d0:=stop*k/steps
			var d1:=stop*(k+1)/steps
			var row:=[]
			for d:float in [d0,d1]:
				var y:=r.plate+(r.width*.5-(total-d))*r.slope
				var x:=r.inset(0,d,y,eave) if end==0 else r.length-r.inset(1,d,y,eave)
				row.append(r.point(x,sgn*(total-d),y))
				row.append(r.point(x,sgn*(total-d),y+lip))
			var uv:=[Vector2(d0*climb,0),Vector2(d1*climb,0),Vector2(d1*climb,-lip),Vector2(d0*climb,-lip)]
			if not soft:
				row[0].y-=.03
				row[2].y-=.03
				row[1].y+=tilt*.5
				row[3].y+=tilt*.5
			elif cover.has("piece"):
				var out3:Vector3=(r.point(-1.,0.,0.)-r.point(0.,0.,0.))*(1. if end==0 else -1.)
				var n_:=int(row[1].distance_to(row[3])/.15)
				for i in n_:
					var p:Vector3=row[1].lerp(row[3],(i+.5)/n_)+Vector3.DOWN*(.05+.12*(i%3)*.5)+out3*.012
					m.place(cover.piece[i%2],Mesh_.seat(p,out3,(row[3]-row[1]).cross(out3)*(1. if (row[3]-row[1]).cross(out3).y>0. else -1.),Vector3(1.,.85,.8),jitter(i,k)*.4),tint*(.92+jitter(i,k+9)*.24))
			plate([row[0],row[2],row[3],row[1]],uv,(r.point(-1.,0.,0.)-r.point(0.,0.,0.))*(1. if end==0 else -1.),tint.darkened(.20))

## A four-cornered face turned towards `out`, whichever way the range runs.
func plate(p:Array,uv:Array,out:Vector3,color:Color,mat:="")->void:
	var name:String=mat if mat!="" else cover.mat
	var normal:Vector3=(p[2]-p[0]).cross(p[3]-p[1])
	if normal.dot(out)<0.:
		m.face(PackedVector3Array([p[1],p[0],p[3],p[2]]),PackedVector2Array([uv[1],uv[0],uv[3],uv[2]]),name,color)
	else:
		m.face(PackedVector3Array([p[0],p[1],p[2],p[3]]),PackedVector2Array([uv[0],uv[1],uv[2],uv[3]]),name,color)

## Half-round cover tiles over every joint, open at the eave.
func imbrices(r:Span,side:int,eave:float,total:float,climb:float)->void:
	var sgn:=-1. if side==0 else 1.
	var pitch_:=.4
	var n:=maxi(2,roundi((r.length+r.verge[0]+r.verge[1])/pitch_))
	for i in n+1:
		var along:float=lerpf(-r.verge[0]+.09,r.length+r.verge[1]-.09,float(i)/n)
		var from:=0.
		var to:=total
		for end in 2:
			var depth:=along if end==0 else r.length-along
			if r.ends[end] is Dictionary:
				if depth<0.:to=0.
				continue
			if gable_kind(r.ends[end])=="gable":continue
			var free:=0. if r.ends[end]=="hip" else total*.52
			to=minf(to,free+(depth+r.verge[end])/r.steep(end))
		for cut:Dictionary in r.notches:
			if cut.side==side and along>cut.from and along<cut.to:from=maxf(from,(cut.y-r.plate)/r.slope+eave)
		if to-from<.1:continue
		var h:=func(d:float)->float:return r.plate+(d-eave)*r.slope+float(cover.thick)+.012
		var a:=r.point(along,sgn*(total-from+.03),h.call(from))
		var b:=r.point(along,sgn*(total-to),h.call(to))
		half_pipe(a,b,.082,shade(tint,i,side,.2),7)
		if from==0.:
			var away:=Vector3(a.x-b.x,0,a.z-b.z).normalized()
			m.place("antefix",Mesh_.seat(a+away*.012+Vector3.UP*.035,away),shade(tint,i,side+4,.16).lightened(.06))

func half_pipe(a:Vector3,b:Vector3,radius:float,color:Color,sides:=6,mat:="")->void:
	var axis:=(b-a).normalized()
	var x:=axis.cross(Vector3.UP).normalized()
	var up:=x.cross(axis)
	var length:=a.distance_to(b)
	var name:String=mat if mat!="" else "claytile"
	for i in sides:
		var p:=x*cos(PI*i/sides)+up*sin(PI*i/sides)
		var q:=x*cos(PI*(i+1)/sides)+up*sin(PI*(i+1)/sides)
		var g:=PI*radius/sides
		m.face(PackedVector3Array([a+p*radius,b+p*radius,b+q*radius,a+q*radius]),PackedVector2Array([Vector2(i*g,0),Vector2(i*g,-length),Vector2((i+1)*g,-length),Vector2((i+1)*g,0)]),name,color,PackedVector3Array([p,p,q,q]))
	# A dark mouth reads as the hollow end of the tile.
	var rim:=PackedVector3Array()
	var uv:=PackedVector2Array()
	for i in sides+1:
		rim.append(a+(x*cos(PI*i/sides)+up*sin(PI*i/sides))*radius)
		uv.append(Vector2.ZERO)
	m.face(rim,uv,name,color.darkened(.55))

func hip(r:Span,end:int)->void:
	var eave:=maxf(r.over[0],r.over[1])
	var total:=r.width*.5+eave
	var climb:=sqrt(1.+r.slope*r.slope)
	var first:=0. if r.ends[end]=="hip" else total*.52
	var step:float=cover.step
	var rows:=ceili((total-first)*climb/step)
	var lip:float=cover.thick
	var soft:bool=cover.get("soft",false)
	var tilt:=0. if soft else minf(.028,lip*.55)
	var where:=func(d:float,sgn:float,lift:float)->Vector3:
		var y:float=r.plate+(r.width*.5-(total-d))*r.slope
		var x:=r.inset(end,d,y,eave)
		return r.point(x if end==0 else r.length-x,sgn*(total-d),y+lift)
	var lean:=sqrt(1.+pow(r.slope/maxf(.2,r.steep(end)),2.))*r.steep(end)
	for k in rows:
		var d0:=first+k*step/climb
		var d1:=minf(first+(k+1)*step/climb,total)
		if d1-d0<.004:continue
		var p:=[where.call(d0,-1.,lip+tilt),where.call(d0,1.,lip+tilt),where.call(d1,1.,lip),where.call(d1,-1.,lip)]
		if cover.has("piece"):loose(p[0],p[1],(p[3]+p[2]-p[0]-p[1]).normalized(),k,300+end*50)
		var v0:=(d0-first)*lean
		var v1:=(d1-first)*lean
		var uv:=[Vector2(-(total-d0),-v0),Vector2(total-d0,-v0),Vector2(total-d1,-v1),Vector2(-(total-d1),-v1)]
		var tone:=shade(tint,7+end*5,k,.12)
		if soft:tone=tone.darkened(.16*(1.-minf(1.,(d0-first)/1.1)))
		plate(p,uv,Vector3.UP,tone)
		if tilt>0. or k==0:
			var drop:=Vector3.DOWN*(lip if k==0 else tilt)
			plate([p[0]+drop,p[1]+drop,p[1],p[0]],[Vector2(uv[0].x,0),Vector2(uv[1].x,0),Vector2(uv[1].x,-drop.length()),Vector2(uv[0].x,-drop.length())],(r.point(-1.,0.,0.)-r.point(0.,0.,0.))*(1. if end==0 else -1.),tone.darkened(.24 if soft else .35))
	# Arris tiles or rolls close the two external angles.
	var kind:String=cover.ridge
	for sgn:float in [-1.,1.]:
		var a:Vector3=where.call(first,sgn,lip)
		var b:Vector3=where.call(total,sgn,lip)
		match kind:
			"tile":
				half_pipe(a,b,.10 if cover.mat=="romantile" else .085,tint.darkened(.06),7)
				ridge_tiles(a,b,1. if cover.mat=="romantile" else .86)
			"straw","turf":pass
			"lead","stone":m.beam(a,b,Vector3.UP,.05,.13,"slate",Color(.72,.74,.78))
			_:m.beam(a,b,Vector3.UP,.05,.16,"timber",timber)

## The two ends of the ridge line on top of the covering.
func ridge_line(r:Span)->Array:
	var ends:=[]
	for end in 2:
		var eave:float=maxf(r.over[0],r.over[1])
		var x:=r.inset(end,r.width*.5+eave,r.ridge(),eave)
		ends.append(x if end==0 else r.length-x)
	return ends

func ridge(r:Span)->void:
	var ends:=ridge_line(r)
	if ends[1]-ends[0]<.25:
		if cover.get("soft",false):
			var top:=r.point((ends[0]+ends[1])*.5,0.,r.ridge()+cover.thick)
			m.turned(top-Vector3.UP*.34,[[.44,0.],[.30,.26],[.14,.44],[.0,.5]],cover.mat,tint.darkened(.12),9)
		return
	var n:=maxi(1,ceili((ends[1]-ends[0])/1.7)) if r.sag>0. or cover.get("soft",false) else 1
	var line:=[]
	for i in n+1:line.append(r.point(lerpf(ends[0],ends[1],float(i)/n),0.,r.ridge()+cover.thick))
	match str(cover.ridge):
		"straw","turf":
			var drop:=.52 if cover.ridge=="straw" else .36
			var run:=drop/r.slope
			var out:Vector3=(line[1]-line[0]).normalized().cross(Vector3.UP).normalized()
			var tone:=tint.darkened(.10).lerp(Color(1.08,1.02,.9),.2)
			for i in n:
				var a:Vector3=line[i]
				var b:Vector3=line[i+1]
				for sgn:float in [1.,-1.]:
					var o:Vector3=out*sgn
					var low:=o*run+Vector3.DOWN*(drop-.09)
					var top:=o*run*.18+Vector3.UP*.10
					var p:=[a+low,b+low,b+top,a+top]
					var len:=(b-a).length()
					var uv:=[Vector2(i*1.7,.4),Vector2(i*1.7+len,.4),Vector2(i*1.7+len,-.2),Vector2(i*1.7,-.2)]
					plate(p,uv,o+Vector3.UP,tone)
					plate([p[0]+Vector3.DOWN*.09,p[1]+Vector3.DOWN*.09,p[1],p[0]],uv,o,tone.darkened(.18))
				var c:=out*run*.18+Vector3.UP*.10
				plate([a-c+Vector3.UP*.2,b-c+Vector3.UP*.2,b+c,a+c],[Vector2(0,0),Vector2(1.7,0),Vector2(1.7,-.2),Vector2(0,-.2)],Vector3.UP,tone)
			# Liggers: split hazel pinned across the roll.
			m.group="detail"
			var span:float=(line[n]-line[0]).length()
			var count:=maxi(3,roundi(span/.31))
			for i in count:
				var a:Vector3=line[0].lerp(line[n],(i+.5)/count)
				for sgn:float in [1.,-1.]:
					var along:Vector3=(line[n]-line[0]).normalized()*.26
					m.beam(a+out*sgn*run*.92+Vector3.DOWN*(drop*.82)-along,a+out*sgn*run*.35+Vector3.DOWN*.02+along,Vector3.UP,.03,.03,"timber",timber)
			m.group="roof"
		"tile":
			for i in n:
				half_pipe(line[i]-Vector3.UP*.03,line[i+1]-Vector3.UP*.03,.13 if cover.mat=="romantile" else .11,tint.darkened(.05),8)
				ridge_tiles(line[i]-Vector3.UP*.028,line[i+1]-Vector3.UP*.028,1.2 if cover.mat=="romantile" else 1.02)
		"lead","stone":
			for i in n:m.beam(line[i],line[i+1],Vector3.UP,.07,.22,"slate" if cover.ridge=="lead" else "stoneslab",Color(.78,.80,.84) if cover.ridge=="lead" else tint)
		"poles":
			for i in n:m.pole(line[i]+Vector3.UP*.04,line[i+1]+Vector3.UP*.04,.06,.05,"timber",timber,6)
		_:
			for i in n:
				for sgn:float in [1.,-1.]:
					var out:Vector3=(line[i+1]-line[i]).normalized().cross(Vector3.UP).normalized()*sgn
					var lean:=(out+Vector3.DOWN*r.slope).normalized()
					m.beam(line[i]+lean*.09+Vector3.UP*.035,line[i+1]+lean*.09+Vector3.UP*.035,lean,.21,.035,"timber",timber)

func bargeboard(r:Span,end:int)->void:
	if cover.get("soft",false) or cover.ridge in ["poles","stone"]:return
	var eave:=maxf(r.over[0],r.over[1])
	var x:float=-r.verge[end] if end==0 else r.length+r.verge[end]
	for side in 2:
		var sgn:=-1. if side==0 else 1.
		var total:float=r.width*.5+r.over[side]
		var a:=r.point(x,sgn*total,r.plate-r.over[side]*r.slope-.03)
		var b:=r.point(x,0.,r.ridge()-.03)
		m.beam(a,b,Vector3.UP,.20 if cover.mat!="romantile" else .13,.045,"timber",timber)

## Boarded or thatched soffit seen from inside and below the eaves.
func underside(r:Span)->void:
	var mat:="boards" if not cover.get("soft",false) else str(cover.mat)
	var tone:=(timber if mat=="boards" else tint).darkened(.34)
	for side in 2:
		var eave:float=r.over[side]
		var sgn:=-1. if side==0 else 1.
		var total:=r.width*.5+eave
		var rows:=2 if r.sag<=0. else 3
		for k in rows:
			var d0:=total*k/rows
			var d1:=total*(k+1)/rows
			var y0:=r.plate+(d0-eave)*r.slope
			var y1:=r.plate+(d1-eave)*r.slope
			var cut:=0.
			var open:=[0.,0.]
			for notch:Dictionary in r.notches:
				if notch.side==side:
					cut=notch.y
					open=[notch.from,notch.to]
			var spans:=[[r.inset(0,d0,y0,eave),r.length-r.inset(1,d0,y0,eave),r.inset(0,d1,y1,eave),r.length-r.inset(1,d1,y1,eave)]]
			if cut>y0:
				var s:Array=spans[0]
				spans=[[s[0],open[0],s[2],open[0]],[open[1],s[1],open[1],s[3]]]
			for s:Array in spans:
				if s[1]-s[0]<.01:continue
				plate_under([r.point(s[0],sgn*(total-d0),y0),r.point(s[1],sgn*(total-d0),y0),r.point(s[3],sgn*(total-d1),y1),r.point(s[2],sgn*(total-d1),y1)],mat,tone,s,d0,d1)
	for end in 2:
		if gable_kind(r.ends[end]) not in ["hip","half"]:continue
		var eave:=maxf(r.over[0],r.over[1])
		var total:=r.width*.5+eave
		var first:=0. if r.ends[end]=="hip" else total*.52
		var y0:=r.plate+(first-eave)*r.slope
		var x0:=r.inset(end,first,y0,eave)
		var x1:=r.inset(end,total,r.ridge(),eave)
		if end==1:
			x0=r.length-x0
			x1=r.length-x1
		var p:=[r.point(x0,-(total-first),y0),r.point(x0,total-first,y0),r.point(x1,0.,r.ridge())]
		if (p[1]-p[0]).cross(p[2]-p[0]).y>0.:p=[p[1],p[0],p[2]]
		m.face(PackedVector3Array(p),PackedVector2Array([Vector2.ZERO,Vector2(total*2,0),Vector2(total,-total)]),mat,tone)

func plate_under(p:Array,mat:String,color:Color,s:Array,d0:float,d1:float)->void:
	var uv:=[Vector2(d0,s[0]),Vector2(d0,s[1]),Vector2(d1,s[3]),Vector2(d1,s[2])] if mat=="boards" else [Vector2(s[0],-d0),Vector2(s[1],-d0),Vector2(s[3],-d1),Vector2(s[2],-d1)]
	plate(p,uv,Vector3.DOWN,color,mat)

## Rafter feet under the eaves, and trusses inside an open roof.
func rafters(r:Span)->void:
	m.group="detail"
	var n:=clampi(roundi(r.length/.85),2,26)
	var rough:bool=cover.get("soft",false) or cover.ridge=="poles"
	for i in n+1:
		var along:=lerpf(.12,r.length-.12,float(i)/n)
		for side in 2:
			if r.over[side]<.15:continue
			var sgn:=-1. if side==0 else 1.
			if r.notches.any(func(c):return c.side==side and along>c.from-.1 and along<c.to+.1):continue
			var foot:=r.point(along,sgn*(r.width*.5+r.over[side]-.07),r.plate-(r.over[side]-.07)*r.slope-.06)
			var head:=r.point(along,sgn*(r.width*.5-.25),r.plate+.25*r.slope-.06)
			if rough:m.pole(foot,head,.05,.05,"timber",timber,5)
			else:m.beam(foot,head,r.point(along+.1,0,0)-r.point(along,0,0),.09,.11,"timber",timber)
	m.group="roof"

## King or crown posts over open halls; called only where the roof is seen from below.
func trusses(r:Span,every:=2.8)->void:
	m.group="ceiling"
	var n:=maxi(1,roundi(r.length/every))
	for i in range(0,n+1):
		var along:=clampf(r.length*i/n,.16,r.length-.16)
		var tie:=r.plate+.02
		var a:=r.point(along,-r.width*.5,tie)
		var b:=r.point(along,r.width*.5,tie)
		var rough:bool=cover.get("soft",false)
		var depth:=clampf(r.width*.032,.13,.26)
		var side:=(b-a).cross(Vector3.UP)
		if i>0 and i<n:
			if rough:m.pole(a,b,depth*.5,depth*.45,"timber",timber,7)
			else:m.beam(a,b,Vector3.UP,depth*1.2,depth,"timber",timber)
		var inner:=float(clampf(along,0.,r.length))
		var hipped:=false
		for end in 2:
			var reach:=inner if end==0 else r.length-inner
			if gable_kind(r.ends[end])=="hip" and reach<r.width*.5*r.steep(end):hipped=true
		if hipped or i==0 or i==n:continue
		# Rafter backs stay just under the boarding.
		var sink:=Vector3.DOWN*(depth*.62*sqrt(1.+r.slope*r.slope)+.03)
		var top:=r.point(along,0.,r.ridge())+sink
		for foot:Vector3 in [a,b]:m.beam(foot+sink,top,side,depth*.8,depth,"timber",timber)
		if r.width<6.5:m.beam((a+b)*.5,top,side,depth*.8,depth*.8,"timber",timber)
		else:
			var h:=r.width*.25*r.slope
			m.beam(r.point(along,-r.width*.25,r.plate+h-.1),r.point(along,r.width*.25,r.plate+h-.1),Vector3.UP,depth,depth*.8,"timber",timber)
	m.group="roof"

## Conical roof on a ring wall. gap = {angle, half, y}: opening for an entrance.
func cone(center:Vector2,radius:float,plate_:float,pitch:float,gap:Dictionary={},sides:=32)->float:
	m.group="roof"
	var slope_:=tan(deg_to_rad(pitch))
	var over:float=cover.over
	var total:=radius+over
	var climb:=sqrt(1.+slope_*slope_)
	var step:float=cover.step
	var rows:=ceili(total*climb/step)
	var lip:float=cover.thick
	var mid:=Vector3(center.x,0,center.y)
	var peak:=plate_+radius*slope_
	for k in rows:
		var d0:=k*step/climb
		var d1:=minf((k+1)*step/climb,total)
		if d1-d0<.004:continue
		var r0:=total-d0
		var r1:=maxf(0.,total-d1)
		var y0:=plate_+(d0-over)*slope_
		var y1:=plate_+(d1-over)*slope_
		for i in sides:
			var a:=TAU*i/sides
			var b:=TAU*(i+1)/sides
			var p:=Vector3(cos(a),0,-sin(a))
			var q:=Vector3(cos(b),0,-sin(b))
			if gap.has("angle") and y0<gap.y and absf(angle_difference((a+b)*.5,gap.angle))*radius<gap.half:continue
			var lift0:=lip+jitter(i,k)*.02
			var lift1:=lip+jitter((i+1)%sides,k)*.02
			var arc0:=r0*TAU/sides
			var tone:=shade(tint,i,k,.15).darkened(.15*(1.-minf(1.,d0/1.1)))
			var uu:=i*total*TAU/sides
			var pts:=PackedVector3Array([mid+p*r0+Vector3.UP*(y0+lift0+.018),mid+q*r0+Vector3.UP*(y0+lift1+.018),mid+q*r1+Vector3.UP*(y1+lip),mid+p*r1+Vector3.UP*(y1+lip)])
			var uv:=PackedVector2Array([Vector2(uu,-k*step),Vector2(uu+arc0,-k*step),Vector2(uu+r1*TAU/sides,-(k*step+(d1-d0)*climb)),Vector2(uu,-(k*step+(d1-d0)*climb))])
			var np:=(p*slope_+Vector3.UP).normalized()
			var nq:=(q*slope_+Vector3.UP).normalized()
			m.face(pts,uv,cover.mat,tone,PackedVector3Array([np,nq,nq,np]))
			var drop:=Vector3.DOWN*(lip if k==0 else .022)
			m.face(PackedVector3Array([pts[0]+drop,pts[1]+drop,pts[1],pts[0]]),PackedVector2Array([Vector2(uu,0),Vector2(uu+arc0,0),Vector2(uu+arc0,-drop.length()),Vector2(uu,-drop.length())]),cover.mat,tone.darkened(.28),PackedVector3Array([p,q,q,p]))
			if cover.has("piece") and not cover.get("soft",false):loose(pts[0],pts[1],(pts[2]+pts[3]-pts[0]-pts[1]).normalized(),k,i*13)
			elif k==0 and cover.has("piece"):
				for t:float in [.2,.55,.88]:
					var d:=p.lerp(q,t).normalized()
					m.place(cover.piece[i%2],Mesh_.seat(pts[0].lerp(pts[1],t)+Vector3.DOWN*lip*(.3+.4*t)+d*.02,d+Vector3.UP*.15,Vector3.UP-d*.7,Vector3(1.25,1.1,1.1),jitter(i,int(t*9.))*.3),tint*(1.+jitter(i,int(t*7.))*.3))
			if k%4==0:
				# Lining between the poles.
				var d2:=minf((k+4)*step/climb,total)
				var r2:=maxf(0.,total-d2)
				var y2:=plate_+(d2-over)*slope_
				m.face(PackedVector3Array([mid+q*r0+Vector3.UP*y0,mid+p*r0+Vector3.UP*y0,mid+p*r2+Vector3.UP*y2,mid+q*r2+Vector3.UP*y2]),PackedVector2Array([Vector2(uu+arc0,-d0),Vector2(uu,-d0),Vector2(uu,-d2),Vector2(uu+arc0,-d2)]),cover.mat,tint.darkened(.42))
	# Radial poles inside the roof.
	m.group="ceiling"
	for i in maxi(8,roundi(radius*3.4)):
		var a:=TAU*i/maxi(8,roundi(radius*3.4))+.11
		if gap.has("angle") and absf(angle_difference(a,gap.angle))*radius<gap.half+.1:continue
		var p:=Vector3(cos(a),0,-sin(a))
		m.pole(mid+p*radius+Vector3.UP*(plate_-.03),mid+p*.10+Vector3.UP*(peak-.12),.055,.035,"timber",timber,5,false)
	m.group="roof"
	return peak+lip

## Every edge of a convex outline carries a slope, except the listed gables.
func polygon(outline:PackedVector2Array,plate_:float,pitch:float,gables:Array=[],flush:Array=[])->float:
	m.group="roof"
	var line:=outline.duplicate()
	if Geometry2D.is_polygon_clockwise(line):
		line.reverse()
		var last:=line.size()-1
		gables=gables.map(func(i):return posmod(last-1-i,line.size()))
		flush=flush.map(func(i):return posmod(last-1-i,line.size()))
	var n:=line.size()
	var slope_:=tan(deg_to_rad(pitch))
	var over:float=cover.over
	var lip:float=cover.thick
	# Outward normals and the overhanging outline.
	var planes:=[]
	for i in n:
		var a:=line[i]
		var d:=(line[(i+1)%n]-a).normalized()
		var out:=Vector2(d.y,-d.x)
		if Geometry2D.is_point_in_polygon((a+line[(i+1)%n])*.5+out*.05,line):out=-out
		planes.append({"n":out,"c":out.dot(a),"over":0. if i in flush else float(cover.verge) if i in gables else over})
	var peak:=plate_
	var reach:=1000.
	for i in n:
		if i in gables:continue
		var region:=PackedVector2Array([Vector2(-reach,-reach),Vector2(reach,-reach),Vector2(reach,reach),Vector2(-reach,reach)])
		for j in n:
			region=clip(region,planes[j].n,planes[j].c+planes[j].over)
			if j==i or j in gables:continue
			# Keep the part that is nearer to edge i than to edge j.
			var normal:Vector2=planes[j].n-planes[i].n
			region=clip(region,normal,planes[j].c-planes[i].c)
		if region.size()<3:continue
		var out:Vector2=planes[i].n
		var climb:=sqrt(1.+slope_*slope_)
		var depth:=0.
		for p in region:depth=maxf(depth,planes[i].c+planes[i].over-out.dot(p))
		var step:float=cover.step
		var rows:=ceili(depth*climb/step)
		var along:=Vector2(-out.y,out.x)
		var tilt:=0. if cover.get("soft",false) else minf(.028,lip*.55)
		for k in rows:
			var lo:float=planes[i].c+planes[i].over-k*step/climb
			var band:=clip(region,out,lo)
			band=clip(band,-out,-(lo-step/climb))
			if band.size()<3:continue
			var pts:=PackedVector3Array()
			var uv:=PackedVector2Array()
			for p in band:
				var d:float=planes[i].c-out.dot(p)
				var y:=plate_+d*slope_
				peak=maxf(peak,y)
				var low:=clampf(1.-(lo-out.dot(p))/(step/climb),0.,1.)
				pts.append(Vector3(p.x,y+lip+tilt*low,p.y))
				uv.append(Vector2(along.dot(p),-(d+planes[i].over)*climb))
			if (pts[1]-pts[0]).cross(pts[2]-pts[0]).y<0.:
				pts.reverse()
				uv.reverse()
			m.face(pts,uv,cover.mat,shade(tint,i,k,.12))
			# Lower edge of the course.
			for e in band.size():
				var p:=band[e]
				var q:=band[(e+1)%band.size()]
				if absf(out.dot(p)-lo)>.002 or absf(out.dot(q)-lo)>.002 or p.distance_to(q)<.01:continue
				var y:float=plate_+(planes[i].c-lo)*slope_
				var drop:=lip if k==0 else tilt
				if drop<=0.:continue
				var a:=Vector3(p.x,y+lip+tilt,p.y)
				var b:=Vector3(q.x,y+lip+tilt,q.y)
				if (b-a).cross(Vector3.UP).dot(Vector3(out.x,0,out.y))<0.:
					var swap:=a
					a=b
					b=swap
				m.quad(a+Vector3.DOWN*drop,b+Vector3.DOWN*drop,b,a,cover.mat,tint.darkened(.3))
				if cover.has("piece"):loose(a,b,Vector3(-out.x,slope_,-out.y).normalized(),k,i*37)
		var soffit:=PackedVector3Array()
		var plain:=PackedVector2Array()
		for p in region:
			soffit.append(Vector3(p.x,plate_+(planes[i].c-out.dot(p))*slope_,p.y))
			plain.append(p)
		if (soffit[1]-soffit[0]).cross(soffit[2]-soffit[0]).y>0.:
			soffit.reverse()
			plain.reverse()
		m.face(soffit,plain,"boards" if not cover.get("soft",false) else cover.mat,(timber if not cover.get("soft",false) else tint).darkened(.36))
	return peak+lip

static func clip(poly:PackedVector2Array,normal:Vector2,limit:float)->PackedVector2Array:
	var result:=PackedVector2Array()
	for i in poly.size():
		var a:=poly[i]
		var b:=poly[(i+1)%poly.size()]
		var da:=normal.dot(a)-limit
		var db:=normal.dot(b)-limit
		if da<=0.:result.append(a)
		if (da<0.)!=(db<0.) and absf(da-db)>1e-9:
			var p:=a.lerp(b,da/(da-db))
			if result.is_empty() or result[-1].distance_to(p)>1e-5:result.append(p)
	if result.size()>1 and result[0].distance_to(result[-1])<1e-5:result.remove_at(result.size()-1)
	return result

## Height field for outlines with re-entrant corners.
func irregular(outline:PackedVector2Array,plate_:float,pitch:float)->float:
	m.group="roof"
	var rim:=PackedVector2Array()
	var grown:=Geometry2D.offset_polygon(outline,float(cover.over)*.8,Geometry2D.JOIN_MITER)
	var edge:PackedVector2Array=grown[0] if not grown.is_empty() else outline
	for i in edge.size():
		var a:=edge[i]
		var b:=edge[(i+1)%edge.size()]
		var n:=maxi(1,roundi(a.distance_to(b)/.6))
		for k in n:rim.append(a.lerp(b,float(k)/n))
	var box:=Rect2(edge[0],Vector2.ZERO)
	for p in edge:box=box.expand(p)
	var points:=rim.duplicate()
	var x:=box.position.x
	while x<box.end.x:
		var y:=box.position.y
		while y<box.end.y:
			var p:=Vector2(x,y)
			if Geometry2D.is_point_in_polygon(p,edge) and distance(p,edge)>.3:points.append(p)
			y+=.55
		x+=.55
	var slope_:=tan(deg_to_rad(pitch))
	var peak:=plate_
	var heights:=PackedFloat32Array()
	for p in points:
		var h:=plate_+(distance(p,edge)-float(cover.over)*.8)*slope_
		heights.append(h)
		peak=maxf(peak,h)
	var ids:=Geometry2D.triangulate_delaunay(points)
	for i in range(0,ids.size(),3):
		var a:=points[ids[i]]
		var b:=points[ids[i+1]]
		var c:=points[ids[i+2]]
		if not Geometry2D.is_point_in_polygon((a+b+c)/3.,edge):continue
		var p:=PackedVector3Array()
		var uv:=PackedVector2Array()
		for k in 3:
			var q:=points[ids[i+k]]
			p.append(Vector3(q.x,heights[ids[i+k]]+cover.thick,q.y))
			uv.append(Vector2(q.x,q.y))
		if (p[1]-p[0]).cross(p[2]-p[0]).y<0.:
			p.reverse()
			uv.reverse()
		m.face(p,uv,cover.mat,shade(tint,i,3,.1))
		p.reverse()
		uv.reverse()
		for k in 3:p[k]-=Vector3.UP*float(cover.thick)
		m.face(p,uv,cover.mat,tint.darkened(.4))
	for i in rim.size():
		var a:=rim[i]
		var b:=rim[(i+1)%rim.size()]
		var h:=plate_-float(cover.over)*.8*slope_
		var p:=Vector3(a.x,h,a.y)
		var q:=Vector3(b.x,h,b.y)
		m.quad(p,q,q+Vector3.UP*float(cover.thick),p+Vector3.UP*float(cover.thick),cover.mat,tint.darkened(.25))
		m.quad(q,p,p+Vector3.UP*float(cover.thick),q+Vector3.UP*float(cover.thick),cover.mat,tint.darkened(.25))
	return peak+float(cover.thick)

static func distance(p:Vector2,outline:PackedVector2Array)->float:
	var best:=INF
	for i in outline.size():
		best=minf(best,Geometry2D.get_closest_point_to_segment(p,outline[i],outline[(i+1)%outline.size()]).distance_to(p))
	return best

## Single slope against a taller wall. high0-high1 is the upper wall line and
## low0-low1 the outer wall below it.
func pent(high0:Vector2,high1:Vector2,low0:Vector2,low1:Vector2,top:float,plate_:float,sides:=.2)->void:
	m.group="roof"
	var run:=(high0+high1).distance_to(low0+low1)*.5
	var slope_:=(top-plate_)/maxf(.1,run)
	var along:=(high1-high0).normalized()
	var out:=((low0+low1)-(high0+high1)).normalized()
	var over:float=minf(cover.over,.4)
	var a:=low0+out*over-along*sides
	var b:=low1+out*over+along*sides
	var c:=high1+along*sides
	var d:=high0-along*sides
	var y:=plate_-over*slope_
	var lip:float=cover.thick
	var climb:=sqrt(1.+slope_*slope_)
	var step:float=cover.step
	var rows:=ceili((run+over)*climb/step)
	var width:=a.distance_to(b)
	var away:=Vector3(out.x,0,out.y)
	for k in rows:
		var t0:=k*step/climb/(run+over)
		var t1:=minf(1.,(k+1)*step/climb/(run+over))
		var y0:=lerpf(y,top,t0)
		var y1:=lerpf(y,top,t1)
		var p:=a.lerp(d,t0)
		var q:=b.lerp(c,t0)
		var s:=b.lerp(c,t1)
		var u:=a.lerp(d,t1)
		var pts:=[Vector3(p.x,y0+lip+.02,p.y),Vector3(q.x,y0+lip+.02,q.y),Vector3(s.x,y1+lip,s.y),Vector3(u.x,y1+lip,u.y)]
		var uv:=[Vector2(0,-k*step),Vector2(width,-k*step),Vector2(width,-(k+1)*step),Vector2(0,-(k+1)*step)]
		plate(pts,uv,Vector3.UP,shade(tint,3,k))
		var drop:=Vector3.DOWN*(lip+.02 if k==0 else .02)
		plate([pts[0]+drop,pts[1]+drop,pts[1],pts[0]],[Vector2(0,0),Vector2(width,0),Vector2(width,-drop.length()),Vector2(0,-drop.length())],away,tint.darkened(.3))
	var under:=[Vector3(a.x,y,a.y),Vector3(b.x,y,b.y),Vector3(c.x,top,c.y),Vector3(d.x,top,d.y)]
	plate(under,[Vector2.ZERO,Vector2(width,0),Vector2(width,-run),Vector2(0,-run)],Vector3.DOWN,tint.darkened(.42))
	for e:Array in [[a,d],[b,c]]:
		var p:=Vector3(e[0].x,y+lip*.5,e[0].y)
		var q:=Vector3(e[1].x,top+lip*.5,e[1].y)
		m.beam(p,q,Vector3.UP,lip+.04,.05,"timber",timber)
