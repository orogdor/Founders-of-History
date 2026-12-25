extends RefCounted
## Parts that tell the trade of a house from the street and from above:
## stacks, signs, hoists, belfries, ovens, porticoes, cloth and awnings.
const Mesh_=preload("res://scripts/heritage_mesh.gd")
const Roofs=preload("res://scripts/heritage_roofs.gd")
const Walls=preload("res://scripts/heritage_walls.gd")
const SIGNS:=["loaf","shears","anvil","tankard","jug","ring","hide","barrel","scales","book","cross","shield","fish","sheep","wheel","saw","key","bow","shuttle","pick","grapes","boot","hammer","flask","sun"]
var m:Mesh_
var walls:Walls
var age:=0
var seed_:=0
var spec:Dictionary
## Filled by the shell: ranges (largest first), front wall, side walls, top height.
var ranges:Array=[]
var front:Walls.Wall
## Street side of the main range; differs from `front` when a wing stands before it.
var face:Walls.Wall
var sides:Array=[]
var rear:Walls.Wall
var plate:=3.
var peak:=0.
var deck:=-1.
## This storey stands on another one.
var raised:=false
## Terrace in front of a set-back storey: [outline, height].
var terrace_low:Array=[]
## Ground plans of what already stands on an earth roof.
var busy:Array=[]
var outline:=PackedVector2Array()
var make_roof:Callable
## Mouths of the stacks, for smoke.
var flues:Array=[]

## Whatever stands beside a house on the ground goes on this far below its floor: on a slope
## the lower side of the plot lies deeper than the floor.
const DIG:=.9

func run(list:Array)->void:
	for entry in list:
		var e:Dictionary=entry if entry is Dictionary else {"mark":entry}
		m.group="marks"
		if has_method(e.mark):call(e.mark,e)
	m.group="marks"

func dir3(v:Vector2)->Vector3:
	return Vector3(v.x,0,v.y)

func main_range()->Roofs.Span:
	return ranges[0] if not ranges.is_empty() else null

func roof_y(r:Roofs.Span,across:float)->float:
	return r.plate+(r.width*.5-absf(across))*r.slope

# ------------------------------------------------------------------ smoke
func chimney(e:Dictionary)->void:
	var mat:String=e.get("mat","brick")
	var size:float=e.get("size",.72)
	var up:float=e.get("up",.95)
	var place:String=e.get("at","ridge")
	var color:=Color.WHITE
	var r:=main_range()
	if int(e.get("range",0))<ranges.size() and int(e.get("range",0))>0:r=ranges[int(e.range)]
	if place=="outside" or r==null:
		# Outside breast against the rear or a side wall, narrowing at the eaves.
		var w:Walls.Wall=rear if rear else front
		if place=="outside" and e.get("side",false) and not sides.is_empty():w=sides[posmod(seed_,sides.size())]
		if w==null:return
		var s:=w.length()*float(e.get("t",.5))
		var top:=(peak if r==null or not e.get("side",false) else maxf(plate+1.2,peak))+up*.6
		var along:=(w.b-w.a).normalized()
		var depth:=size*.72
		var base:=w.at(s,0,.18+depth*.5)
		var turn:=atan2(w.out.x,w.out.y)
		var shoulder:=minf(plate*.86,3.4)
		m.box(base+Vector3.UP*(shoulder-DIG)*.5,Vector3(size*2.1,shoulder+DIG,depth),mat,color,turn)
		for sgn:float in [-1.,1.]:
			var p:=base+dir3(along)*sgn*size*1.05+Vector3.UP*shoulder
			var q:=base+dir3(along)*sgn*size*.5+Vector3.UP*(shoulder+.62)
			m.beam(p-dir3(along)*sgn*.12,q-dir3(along)*sgn*.12,dir3(w.out),depth,.24,"stoneslab" if mat!="brick" else "claytile",color)
		m.box(base+Vector3.UP*(shoulder+.3),Vector3(size*1.35,.62,depth*.96),mat,color,turn)
		m.box(base+Vector3.UP*((shoulder+top)*.5),Vector3(size,top-shoulder,depth*.92),mat,color,turn)
		crown(base+Vector3.UP*top,Vector3(size,0,depth*.92),turn,mat)
		return
	var t:float=e.get("t",.72)
	var line:=r.length
	var across:float=e.get("across",0.)*r.width*.5
	var along3:=dir3((r.at(1.,0.)-r.at(0.,0.)).normalized())
	var turn_:=atan2(along3.x,along3.z)
	var foot:=r.point(line*t,across,r.plate-.1)
	var top_:=r.ridge()+up
	m.box(Vector3(foot.x,(foot.y+top_)*.5,foot.z),Vector3(size,top_-foot.y,size*1.25),mat,color,turn_)
	# Lead or mortar flashing where the stack meets the covering.
	var skirt:=roof_y(r,across)+.10
	m.box(Vector3(foot.x,skirt,foot.z),Vector3(size+.14,.10,size*1.25+.14),mat,color.darkened(.12),turn_)
	crown(Vector3(foot.x,top_,foot.z),Vector3(size,0,size*1.25),turn_,mat)

func crown(at:Vector3,size:Vector3,turn:float,mat:String)->void:
	flues.append(at+Vector3.UP*.45)
	m.box(at+Vector3.UP*-.16,Vector3(size.x+.12,.09,size.z+.12),mat,Color.WHITE.darkened(.06),turn)
	m.box(at+Vector3.UP*.04,Vector3(size.x+.16,.11,size.z+.16),mat,Color.WHITE,turn)
	m.box(at+Vector3.UP*.10,Vector3(size.x*.62,.04,size.z*.62),"paint",Color("1d1a18"),turn)
	if mat in ["brick","rubble"]:
		for sgn:float in [-1.,1.]:
			var z:=Vector3(sin(turn),0,cos(turn))*size.z*.24*sgn
			m.turned(at+z+Vector3.UP*.08,[[.13,0.],[.11,.30],[.13,.34],[.09,.34]],"claytile",Color(1.02,.98,.95),8)

## Clay smoke jars standing on a flat roof.
func smokejar(e:Dictionary)->void:
	var c:=center()
	for i in int(e.get("n",1)):
		m.turned(Vector3(c.x+.8*i-.3,deck if deck>0. else peak-.2,c.y-.9+.3*i),[[.24,0.],[.30,.25],[.20,.55],[.13,.72],[.17,.80]],"mudplaster",Color(.92,.80,.70),10)

func smokehole(_e:Dictionary)->void:
	var r:=main_range()
	if r==null:return
	var at:=r.point(r.length*.5,0.,r.ridge()+.22)
	var along:=dir3((r.at(1.,0.)-r.at(0.,0.)).normalized())
	for sgn:float in [-1.,1.]:
		m.pole(at+along*.55*sgn+Vector3.DOWN*.15,at+along*.55*sgn+Vector3.UP*.34,.04,.04,"timber",walls.timber,5)
	var cap:Roofs.Span=Roofs.Span.new(rect_about(r.at(r.length*.5,0.),r.at(1.,0.)-r.at(0.,0.),1.0,1.5),at.y+.32,42.)
	cap.over=[.12,.12]
	cap.verge=[.1,.1]
	cap.ends=["gable","gable"]
	make_roof.call(str(spec.cover),cap)
	m.group="marks"

func rect_about(c:Vector2,axis:Vector2,width:float,length:float)->PackedVector2Array:
	var a:=axis.normalized()*length*.5
	var s:=Vector2(-axis.y,axis.x).normalized()*width*.5
	return PackedVector2Array([c-a-s,c-a+s,c+a+s,c+a-s])

## Boarded turret with louvres over an open hall hearth.
func louvre(e:Dictionary)->void:
	var r:=main_range()
	if r==null:return
	var t:float=e.get("t",.5)
	var c:=r.at(r.length*t,0.)
	var axis:=(r.at(1.,0.)-r.at(0.,0.)).normalized()
	var size:float=e.get("size",1.)
	var base:=r.ridge()-size*.42*r.slope
	var top:=r.ridge()+size*.95
	turret(c,axis,size,base,top,"slats",str(e.get("cover",spec.cover)),52.,0.)

func turret(c:Vector2,axis:Vector2,size:float,base:float,top:float,style:String,cover:String,pitch:float,spire:float)->void:
	var q:=rect_about(c,axis,size,size)
	for i in 4:
		var w:=Walls.Wall.new()
		w.a=q[i]
		w.b=q[(i+1)%4]
		w.out=((w.a+w.b)*.5-c).normalized()
		w.low=base
		w.top=top
		w.ground=false
		w.kind="boards"
		w.plain=true
		var width:=w.length()
		var open:=minf(size*.95,(top-base)*.55)
		w.openings=[{"from":width*.16,"to":width*.84,"sill":top-open-.12,"head":top-.12,"type":"window","style":"slats"}]
		if style=="open":
			w.openings[0].type="door"
			w.openings[0].style="gap"
		walls.build(w)
		for s:float in [0.,width]:
			m.group="marks"
			m.beam(w.at(s,base,.0),w.at(s,top,.0),Vector3(w.out.x,0,w.out.y),.12,.12,"timber",walls.timber)
	m.group="marks"
	if spire>0.:pyramid(c,axis,size*.5+.18,top,spire,cover)
	else:
		var cap:Roofs.Span=Roofs.Span.new(rect_about(c,axis,size,size),top,pitch)
		cap.over=[.16,.16]
		cap.verge=[.14,.14]
		cap.ends=["hip","hip"]
		make_roof.call(cover,cap)
	m.group="marks"

## Broach spire over a square, with a splayed foot.
func pyramid(c:Vector2,axis:Vector2,half:float,base:float,height:float,cover:String)->void:
	m.group="roof"
	var data:Dictionary=Roofs.COVERS[cover]
	var a:=dir3(axis.normalized())
	var s:=dir3(Vector2(-axis.y,axis.x).normalized())
	var mid:=Vector3(c.x,0,c.y)
	var rows:=[[half,base],[half*.72,base+height*.10],[0.02,base+height]]
	for k in 2:
		for i in 4:
			var n:=[a,s,-a,-s]
			var u:Vector3=n[i]
			var v:Vector3=n[(i+1)%4]
			var p0:Vector3=mid+(u-v)*rows[k][0]+Vector3.UP*rows[k][1]
			var p1:Vector3=mid+(u+v)*rows[k][0]+Vector3.UP*rows[k][1]
			var p2:Vector3=mid+(u+v)*rows[k+1][0]+Vector3.UP*rows[k+1][1]
			var p3:Vector3=mid+(u-v)*rows[k+1][0]+Vector3.UP*rows[k+1][1]
			var h:=(p3-p0).length()
			var wide:float=rows[k][0]
			var up:float=rows[k+1][0]
			var pts:=PackedVector3Array([p0,p1,p2,p3])
			var uv:=PackedVector2Array([Vector2(-wide,-k),Vector2(wide,-k),Vector2(up,-k-h),Vector2(-up,-k-h)])
			if (p1-p0).cross(p2-p0).dot(u)<0.:
				pts.reverse()
				uv.reverse()
			m.face(pts,uv,data.mat,walls_tint(cover)*(1.-.03*(i%2)))
	var tip:=mid+Vector3.UP*(base+height)
	m.turned(tip-Vector3.UP*.06,[[.05,0.],[.09,.10],[.02,.22],[.02,.55]],"paint",Color("c8a24a"),7)
	m.group="marks"

func walls_tint(cover:String)->Color:
	return spec.get("tints",{}).get(cover,Color.WHITE)

# --------------------------------------------------------------- churches
func belfry(e:Dictionary)->void:
	var r:=main_range()
	if r==null:return
	var t:float=e.get("t",.12)
	var axis:=(r.at(1.,0.)-r.at(0.,0.)).normalized()
	var size:float=e.get("size",1.5)
	var base:=r.ridge()-size*.5*r.slope
	turret(r.at(r.length*t,0.),axis,size,base,r.ridge()+float(e.get("up",1.7)),"open",str(e.get("cover",spec.cover)),60.,float(e.get("spire",3.2)))
	bell(r.at(r.length*t,0.),r.ridge()+float(e.get("up",1.7))-.35,size*.28)
	if e.get("cross",false):cross_at(r.at(r.length*t,0.),r.ridge()+float(e.get("up",1.7))+float(e.get("spire",3.2))+.35,axis)

func bell(c:Vector2,y:float,radius:float)->void:
	m.turned(Vector3(c.x,y-radius*2.,c.y),[[radius,0.],[radius*.78,radius*.4],[radius*.6,radius*1.3],[radius*.3,radius*1.75],[0.,radius*1.9]],"paint",Color("a9803c"),10)

func cross_at(c:Vector2,y:float,axis:Vector2)->void:
	var p:=Vector3(c.x,y,c.y)
	var s:=dir3(Vector2(-axis.y,axis.x).normalized())
	m.beam(p-Vector3.UP*.1,p+Vector3.UP*.85,s,.09,.07,"paint",Color("caa24b"))
	m.beam(p+Vector3.UP*.55-s*.27,p+Vector3.UP*.55+s*.27,Vector3.UP,.09,.07,"paint",Color("caa24b"))

func cross(_e:Dictionary)->void:
	var r:=main_range()
	if r:cross_at(r.at(-.05,0.),r.ridge()+.3,r.at(1.,0.)-r.at(0.,0.))

## Masonry tower beside or behind the main range.
func tower(e:Dictionary)->void:
	var r:=main_range()
	if r==null:return
	var size:float=e.get("size",3.)
	var high:float=e.get("high",9.)
	var axis:=(r.at(1.,0.)-r.at(0.,0.)).normalized()
	var side:=Vector2(-axis.y,axis.x)
	var c:Vector2
	match str(e.get("at","rear")):
		"rear":c=r.at(r.length+size*.5-.15,0.)
		"side":c=r.at(r.length*.86,r.width*.5+size*.5-.2)
		_:c=r.at(r.length*float(e.get("t",.5)),0.)
	var q:=rect_about(c,axis,size,size)
	var mat:String=e.get("wall",spec.wall)
	for i in 4:
		var w:=Walls.Wall.new()
		w.a=q[i]
		w.b=q[(i+1)%4]
		w.out=((w.a+w.b)*.5-c).normalized()
		w.top=high
		w.kind=mat
		var k:Dictionary=Walls.KINDS[mat]
		w.ends=[k.thick*.5,-k.thick*.5,k.thick*.5,-k.thick*.5]
		var mid:=w.length()*.5
		w.openings=[{"from":mid-.42,"to":mid+.42,"sill":high-1.95,"head":high-.45,"arch":.42,"pointed":spec.get("pointed",false),"type":"window","style":"slats"}]
		if high>7.:w.openings.append({"from":mid-.12,"to":mid+.12,"sill":high*.45,"head":high*.45+.9,"type":"window","style":"slit"})
		walls.build(w)
		m.group="marks"
		walls.trim(w,high-.16,high+.02,k.thick*.5,.07,"ashlar",walls.stone)
		walls.trim(w,high-2.35,high-2.21,k.thick*.5,.05,"ashlar",walls.stone)
	if e.has("spire"):pyramid(c,axis,size*.5+.34,high,e.spire,str(e.get("cover",spec.cover)))
	else:battlement(q,high,mat)
	if e.get("cross",false):cross_at(c,high+float(e.get("spire",0.))+.3,axis)

func battlement(q:PackedVector2Array,y:float,mat:String)->void:
	var outer:String=Walls.KINDS[mat].outer
	for i in q.size():
		var a:=q[i]
		var b:=q[(i+1)%q.size()]
		var d:=(b-a).normalized()
		var length:=a.distance_to(b)+.5
		var turn:=atan2(-d.y,d.x)
		var mid:=(a+b)*.5
		m.box(Vector3(mid.x,y+.28,mid.y),Vector3(length,.56,.42),outer,walls.stone,turn)
		var n:=maxi(2,roundi(length/1.3))
		for k in n:
			var p:=mid+d*(lerpf(-length*.5,length*.5,(k+.5)/n))
			m.box(Vector3(p.x,y+.92,p.y),Vector3(length/n*.56,.74,.42),outer,walls.stone,turn)
			m.box(Vector3(p.x,y+1.32,p.y),Vector3(length/n*.56+.10,.09,.52),"ashlar",walls.stone,turn)
	var poly:=PackedVector3Array()
	var uv:=PackedVector2Array()
	for p in q:
		poly.append(Vector3(p.x,y+.08,p.y))
		uv.append(p)
	if (poly[1]-poly[0]).cross(poly[2]-poly[0]).y<0.:
		poly.reverse()
		uv.reverse()
	m.face(poly,uv,"stoneslab",walls.stone.darkened(.1))

func turrets(e:Dictionary)->void:
	var radius:float=e.get("r",1.25)
	var high:float=e.get("high",peak+1.)
	for p in outline:
		var c:=Vector3(p.x,0,p.y)
		# A corner turret on an upper storey rests on moulded corbels.
		var foot:=[[.05,-1.5],[radius*.42,-1.12],[radius*.46,-1.02],[radius*.70,-.72],[radius*.74,-.62],[radius*.98,-.30],[radius*1.05,-.20],[radius*1.05,-.04],[radius,.02]] if raised else [[radius*1.12,0.],[radius,.7]]
		m.turned(c,foot+[[radius,high-.7],[radius*1.16,high-.25],[radius*1.16,high+.35]],Walls.KINDS[spec.wall].outer,walls.stone,14)
		m.turned(c+Vector3.UP*(high+.35),[[radius*1.32,-.05],[radius*.6,1.25],[0.01,2.6]],Roofs.COVERS[str(e.get("cover",spec.cover))].mat,walls_tint(str(e.get("cover",spec.cover))),14)

func buttress(e:Dictionary)->void:
	for w:Walls.Wall in sides+([rear] if rear and e.get("rear",false) else []):
		if w.plain or w.length()<3.:continue
		var n:=maxi(1,roundi(w.length()/float(e.get("bay",3.4))))
		var half:float=Walls.KINDS[w.kind].thick*.5
		var h:=w.top*.78
		for i in n+1:
			var s:=clampf(w.length()*i/n,.12,w.length()-.12)
			if w.openings.any(func(o):return s>o.from-.42 and s<o.to+.42):continue
			var turn:=atan2(w.out.x,w.out.y)
			m.box(w.at(s,h*.31-DIG*.5,half+.42),Vector3(.56,h*.62+DIG,.84),"ashlar",walls.stone,turn)
			m.box(w.at(s,h*.75,half+.26),Vector3(.52,h*.5,.52),"ashlar",walls.stone,turn)
			for step:Array in [[h*.62,.84,.52,.26],[h,.52,.0,.42]]:
				var p:=w.at(s,step[0]-.02,half+step[1])
				var q:=w.at(s,step[0]+step[3],half+step[2])
				m.beam(p,q,w.at(1,0)-w.at(0,0),.58,.09,"stoneslab",walls.stone)

# -------------------------------------------------------------------- trade
func sign(e:Dictionary)->void:
	m.group="signs"
	if front==null:return
	var name:String=e.get("icon","loaf")
	var id:=SIGNS.find(name)
	if id<0:return
	var size:float=e.get("size",.86)
	var y:float=minf(plate_low()-.10,3.55) if not e.has("y") else e.y
	y=maxf(y,2.75)
	var half:float=Walls.KINDS[front.kind].thick*.5+front.shift*0.
	var s:=clampf(front.length()*float(e.get("t",.88)),.3,front.length()-.3)
	var root:=front.at(s,y+.30,half)
	var out:=dir3(front.out)
	var tip:=root+out*(size+.42)
	m.beam(root,tip,Vector3.UP,.07,.06,"paint",Color("2e2a27"))
	m.beam(root+Vector3.DOWN*.55,root+out*.55,Vector3.UP,.04,.04,"paint",Color("2e2a27"))
	var mid:=root+out*(size*.5+.30)+Vector3.DOWN*(size*.5+.13)
	for sgn:float in [-.34,.34]:m.beam(mid+out*size*sgn+Vector3.UP*size*.5,mid+out*size*sgn+Vector3.UP*(size*.5+.14),out,.025,.025,"paint",Color("2e2a27"))
	var cell:=Vector2(id%5,id/5)/5.
	var along:=out*size*.5
	var up:=Vector3.UP*size*.5
	var face_:=out.cross(Vector3.UP).normalized()*.035
	for side:float in [1.,-1.]:
		var a:=mid-along*side-up+face_*-side
		var b:=mid+along*side-up+face_*-side
		var pts:=PackedVector3Array([a,b,b+up*2.,a+up*2.])
		var uv:=PackedVector2Array([cell+Vector2(.004,.196),cell+Vector2(.196,.196),cell+Vector2(.196,.004),cell+Vector2(.004,.004)])
		if (pts[1]-pts[0]).cross(pts[2]-pts[0]).dot(face_*-side)<0.:
			pts.reverse()
			uv.reverse()
		m.face(pts,uv,"signs",Color.WHITE)
	for edge:Array in [[-along-up,along-up],[along-up,along+up],[along+up,-along+up],[-along+up,-along-up]]:
		m.beam(mid+edge[0],mid+edge[1],out.cross(Vector3.UP),.09,.05,"timber",walls.timber)

func plate_low()->float:
	return front.top if front else plate

func awning(e:Dictionary)->void:
	m.group="signs"
	if front==null:return
	var half:float=Walls.KINDS[front.kind].thick*.5
	var best:Dictionary={}
	for o:Dictionary in front.openings:
		if best.is_empty() or o.to-o.from>best.to-best.from:best=o
	var from:float=best.from-.35 if not best.is_empty() else front.length()*.2
	var to:float=best.to+.35 if not best.is_empty() else front.length()*.8
	from=maxf(from,.1)
	to=minf(to,front.length()-.1)
	var y:float=minf((best.head if not best.is_empty() else 2.2)+.38,front.top-.12)
	var reach:float=e.get("reach",1.35)
	var low:=y-.52
	var colours:=[Color(e.get("a","b8493a")),Color(e.get("b","e8dcc0"))]
	var n:=maxi(4,roundi((to-from)/.36))
	for i in n:
		var s0:=lerpf(from,to,float(i)/n)
		var s1:=lerpf(from,to,float(i+1)/n)
		var c:Color=colours[i%2]
		var rows:=4
		for k in rows:
			var t0:=float(k)/rows
			var t1:=float(k+1)/rows
			var h:=func(t:float)->float:return lerpf(y,low,t)-sin(PI*t)*.09
			m.face(PackedVector3Array([front.at(s0,h.call(t1),half+reach*t1),front.at(s1,h.call(t1),half+reach*t1),front.at(s1,h.call(t0),half+reach*t0),front.at(s0,h.call(t0),half+reach*t0)]),
				PackedVector2Array([Vector2(s0,t1),Vector2(s1,t1),Vector2(s1,t0),Vector2(s0,t0)]),"cloth",c)
		m.quad(front.at(s0,low-.20-.05*(i%2),half+reach),front.at(s1,low-.20-.05*(i%2),half+reach),front.at(s1,low,half+reach),front.at(s0,low,half+reach),"cloth",c.darkened(.06))
	for s:float in [from+.05,to-.05]:
		m.pole(front.at(s,0,half+reach-.04),front.at(s,low+.04,half+reach-.04),.045,.04,"timber",walls.timber,6)

## Lean-to roof over the shop front, carried on brackets or posts.
func pentice(e:Dictionary)->void:
	if front==null:return
	var half:float=Walls.KINDS[front.kind].thick*.5
	var reach:float=e.get("reach",1.)
	var top:=minf(front.top-.08,float(e.get("y",2.95)))
	var from:float=-front.ends[0] if e.get("full",true) else front.length()*.2
	var to:float=front.length()+front.ends[2] if e.get("full",true) else front.length()*.8
	var a:=front.at(from,0,half)
	var b:=front.at(to,0,half)
	var c:=front.at(from,0,half+reach)
	var d:=front.at(to,0,half+reach)
	make_roof.call(str(e.get("cover",spec.cover)),[Vector2(a.x,a.z),Vector2(b.x,b.z),Vector2(c.x,c.z),Vector2(d.x,d.z),top,top-reach*tan(deg_to_rad(float(e.get("pitch",28.)))),.10])
	m.group="marks"
	var n:=maxi(1,roundi((to-from)/2.1))
	for i in n+1:
		var s:=clampf(lerpf(from,to,float(i)/n),from+.12,to-.12)
		var low:=top-reach*tan(deg_to_rad(float(e.get("pitch",28.))))
		if e.get("posts",false):
			if front.openings.any(func(o):return o.type=="door" and s>o.from-.1 and s<o.to+.1):continue
			m.beam(front.at(s,-DIG,half+reach-.08),front.at(s,low,half+reach-.08),dir3(front.out),.14,.14,"timber",walls.timber)
		else:m.beam(front.at(s,low-.62,half),front.at(s,low-.02,half+reach-.12),front.at(1,0)-front.at(0,0),.10,.10,"timber",walls.timber)

## A tiled eave between two storeys, round the open walls. It keeps the rain off the thicker
## wall below and gives a slim house a broader foot.
func skirt(e:Dictionary)->void:
	var ring:Array=e.walls
	var cover:=str(e.get("cover",spec.cover))
	var reach:float=e.get("reach",.5)
	var fall:=tan(deg_to_rad(float(e.get("pitch",30.))))
	var out_:=reach+minf(Roofs.COVERS[cover].over,.4)
	const BACK:=.16
	for w:Walls.Wall in ring:
		var half:float=Walls.KINDS[w.kind].thick*.5
		var along:=(w.b-w.a).normalized()
		var top:float=w.top+.20
		var turn:=[0.,0.]
		for end in 2:
			var p:=w.a if end==0 else w.b
			for q:Walls.Wall in ring:
				# Two eaves meet in a hip at a corner and in a valley where the house turns inward.
				if q!=w and (q.a.distance_to(p)<.02 or q.b.distance_to(p)<.02) and absf(q.out.dot(w.out))<.7:turn[end]=signf(q.out.dot(-along if end==0 else along))
		var from:float=-w.ends[0]
		var to:float=w.length()+w.ends[2]
		var a:=w.at(from+BACK*turn[0],0,half-BACK)
		var b:=w.at(to-BACK*turn[1],0,half-BACK)
		var c:=w.at(from-out_*turn[0],0,half+reach)
		var d:=w.at(to+out_*turn[1],0,half+reach)
		var low:=top-(reach+BACK)*fall
		make_roof.call(cover,[Vector2(a.x,a.z),Vector2(b.x,b.z),Vector2(c.x,c.z),Vector2(d.x,d.z),top,low,0.])
		m.group="marks"
		var n:=maxi(1,roundi((to-from)/1.7))
		for i in n+1:
			var s:=clampf(lerpf(from,to,float(i)/n),from+.14,to-.14)
			m.beam(w.at(s,low-.42,half),w.at(s,low-.03,half+reach-.04),w.at(1,0)-w.at(0,0),.09,.09,"timber",walls.timber)

func hoist(e:Dictionary)->void:
	var r:=main_range()
	if r==null or (front==null and face==null):return
	var w:Walls.Wall=face if face else front
	var axis:=(r.at(1.,0.)-r.at(0.,0.)).normalized()
	var root:Vector2
	var y:float
	if absf(axis.dot(w.out))<.6:
		# Eaves to the street: the loading door sits in a dormer.
		dormers({"n":1,"w":1.5,"door":true})
		var sgn:=1. if (r.at(0.,1.)-r.at(0.,0.)).dot(w.out)>0. else -1.
		root=r.at(r.length*.5,sgn*r.width*.5*.62)
		y=r.plate+r.width*.5*.38*r.slope+1.35+.62
	else:
		root=(w.a+w.b)*.5+w.out*(Walls.KINDS[w.kind].thick*.5+float(spec.get("jetty",0.))*spec.get("storeys",[]).size())
		y=peak-.95
	m.group="signs"
	var out:=dir3(w.out)
	var across:=dir3((w.b-w.a).normalized())
	var p:=Vector3(root.x,y,root.y)
	m.beam(p-out*.8,p+out*1.5,Vector3.UP,.20,.18,"timber",walls.timber)
	m.beam(p-Vector3.UP*.85,p-Vector3.UP*.08+out*.95,across,.11,.11,"timber",walls.timber)
	var wheel:=p+out*1.30-Vector3.UP*.24
	m.pole(wheel-across*.05,wheel+across*.05,.17,.17,"timber",walls.timber.lightened(.1),12)
	var low:float=maxf(1.9,y-3.4)
	var line:=wheel+out*.16
	m.pole(line,Vector3(line.x,low,line.z),.018,.018,"paint",Color("b59c6c"),4)
	m.turned(Vector3(line.x,low-.75,line.z),[[.0,0.],[.24,.03],[.30,.25],[.24,.52],[.07,.66],[.11,.76]],"cloth",Color(.86,.76,.55),9)

## Domed bread oven built against the wall with its own stack.
func oven(e:Dictionary)->void:
	var w:Walls.Wall=null
	for candidate:Walls.Wall in sides+([rear] if rear else []):
		if candidate.plain or candidate.length()<2.4:continue
		w=candidate
		if posmod(seed_,2)==0:break
	if w==null:return
	var half:float=Walls.KINDS[w.kind].thick*.5
	var radius:float=e.get("r",1.15)
	var c:=w.at(w.length()*.42,0,half+radius*.62)
	var mat:String=e.get("mat","mudplaster")
	m.turned(c,[[radius*1.08,-DIG],[radius*1.08,.72],[radius,.80]],"rubble" if age>=2 else "fieldstone",walls.stone,14)
	m.turned(c+Vector3.UP*.80,[[radius,0.],[radius*.94,.38],[radius*.72,.76],[radius*.38,1.0],[0.,1.08]],mat,Color(1.,.95,.88),14)
	var stack:=c+dir3(w.out)*-radius*.42+Vector3.UP*1.35
	m.box(Vector3(stack.x,(1.35+plate+1.1)*.5,stack.z),Vector3(.62,plate+1.1-1.0,.55),mat if age<3 else "brick",Color.WHITE,atan2(w.out.x,w.out.y))
	crown(Vector3(stack.x,plate+1.25,stack.z),Vector3(.62,0,.55),atan2(w.out.x,w.out.y),mat if age<3 else "brick")

## Lengths of dyed cloth drying from poles under the eaves.
func cloths(e:Dictionary)->void:
	m.group="signs"
	var dyes:=[Color("a8382f"),Color("2f5d84"),Color("c99631"),Color("5c7a3c"),Color("7a3e63")]
	var list:=[front]+sides if e.get("all",false) else [front]
	for w:Walls.Wall in list:
		if w==null or w.plain:continue
		var half:float=Walls.KINDS[w.kind].thick*.5
		var y:=maxf(w.top-.25,2.6)+float(e.get("lift",0.))
		var n:=clampi(roundi(w.length()/1.35),1,6)
		for i in n:
			var s:=lerpf(.5,w.length()-.5,(i+.5)/n)
			var out:=half+1.05
			m.pole(w.at(s,y,half-.1),w.at(s,y+.12,out),.035,.03,"timber",walls.timber,5)
			var c:Color=dyes[(i+seed_)%5]
			var long:=1.5+.35*sin(i*2.7+seed_)
			for k in 3:
				var a0:=lerpf(half+.16,out-.06,float(k)/3.)
				var a1:=lerpf(half+.16,out-.06,float(k+1)/3.)
				var sway:=Vector3((w.b-w.a).normalized().x,0,(w.b-w.a).normalized().y)*.07
				m.quad(w.at(s,y-long,a0)+sway*(k%2),w.at(s,y-long,a1)+sway*((k+1)%2),w.at(s,y+.06,a1),w.at(s,y+.06,a0),"cloth",c.darkened(.05*(k%2)))

func banner(e:Dictionary)->void:
	m.group="signs"
	if front==null:return
	var half:float=Walls.KINDS[front.kind].thick*.5
	var colours:=[Color(e.get("a","a5322c")),Color(e.get("b","d6b04c"))]
	for t:float in e.get("t",[.2,.8]):
		var s:=front.length()*t
		var y:=maxf(front.top+.9,3.8)
		var foot:=front.at(s,.0,half+.35)
		m.pole(foot,foot+Vector3.UP*(y+.8),.055,.04,"timber",walls.timber,6)
		m.turned(foot+Vector3.UP*(y+.8),[[.05,0.],[.10,.08],[.0,.26]],"paint",colours[1],7)
		var side:=dir3((front.b-front.a).normalized())
		var out:=dir3(front.out)
		var top:=foot+Vector3.UP*(y+.62)
		m.pole(top-side*.05,top+side*.86,.025,.02,"timber",walls.timber,5)
		var p:=[top+side*.05,top+side*.82]
		var h:=Vector3.DOWN*1.75
		m.quad(p[0]+h+out*.10,p[1]+h+out*.02,p[1],p[0],"cloth",colours[0])
		m.quad(p[0]+h*.62+out*.075,p[1]+h*.62+out*.03,p[1]+h*.40+out*.03,p[0]+h*.40+out*.06,"cloth",colours[1])

# ------------------------------------------------------------ classical
func column(at:Vector3,high:float,kind:String,r:=.20)->void:
	match kind:
		"minoan":
			m.turned(at,[[r*1.35,0.],[r*1.35,.10]],"ashlar",walls.stone,14)
			m.turned(at+Vector3.UP*.10,[[r*.82,0.],[r*1.05,high-.52]],"paint",Color("9c2f26"),14)
			m.turned(at+Vector3.UP*(high-.42),[[r*1.05,0.],[r*1.62,.13],[r*1.55,.22],[r*1.05,.25]],"paint",Color("25211f"),14)
			m.box(at+Vector3.UP*(high-.085),Vector3(r*3.3,.17,r*3.3),"paint",Color("25211f"))
		"tuscan":
			m.box(at+Vector3.UP*.07,Vector3(r*2.9,.14,r*2.9),"ashlar",walls.stone.lightened(.05))
			m.turned(at+Vector3.UP*.14,[[r*1.38,0.],[r*1.34,.10],[r*1.06,.15],[r,.22],[r*1.02,high*.33],[r*.84,high-.48],[r*.98,high-.45],[r*.84,high-.40],[r*1.30,high-.28]],"limewash",Color(1.,.97,.9),14)
			m.box(at+Vector3.UP*(high-.07),Vector3(r*3.,.14,r*3.),"ashlar",walls.stone.lightened(.05))
		_:
			m.box(at+Vector3.UP*.10,Vector3(.42,.2,.42),"fieldstone" if age<2 else "ashlar",walls.stone)
			m.pole(at+Vector3.UP*.18,at+Vector3.UP*high,r*.62,r*.55,"timber",walls.timber,8)

## A columned porch across the front. top: "pediment", "flat" or "pent".
func portico(e:Dictionary)->void:
	if front==null:return
	var half:float=Walls.KINDS[front.kind].thick*.5
	var reach:float=e.get("reach",1.9)
	var share:float=e.get("share",.8)
	var mid:=front.length()*.5
	for o:Dictionary in front.openings:
		if o.type=="door":mid=(o.from+o.to)*.5
	var span:=front.length()*share
	var from:=maxf(0.,mid-span*.5)
	var to:=minf(front.length(),from+span)
	from=maxf(0.,to-span)
	var kind:String=e.get("column","tuscan")
	var n:int=e.get("n",4)
	var high:float=e.get("high",minf(front.top-.45,3.4))
	var radius:float=e.get("r",.19)
	var base:=.16
	var c:=front.at((from+to)*.5,(base-DIG)*.5,half+reach*.5)
	var turn:=atan2(front.out.x,front.out.y)
	m.group="footing"
	m.box(c,Vector3(to-from+.5,base+DIG,reach+.5),"ashlar",walls.stone,turn)
	m.group="marks"
	for i in n:
		var s:=lerpf(from+radius*1.4,to-radius*1.4,float(i)/(n-1))
		if n%2==1 and kind!="timber" and front.openings.any(func(o):return o.type=="door" and absf((o.from+o.to)*.5-s)<.5):continue
		column(front.at(s,base,half+reach-radius*1.5),high-base,kind,radius)
	var lintel:=front.at((from+to)*.5,high+.15,half+reach-radius*1.5)
	var colour:=Color("9c2f26") if kind=="minoan" else walls.stone.lightened(.04)
	var mat:="timber" if kind in ["minoan","timber"] else "ashlar"
	if kind=="timber":colour=walls.timber
	m.box(lintel,Vector3(to-from+.16,.30,radius*2.6),mat,colour,turn)
	for s:float in [from+.12,to-.12]:m.box(front.at(s,high+.15,half+reach*.5-radius),Vector3(radius*2.,.30,reach-radius*1.5),mat,colour,turn)
	match str(e.get("top","pent")):
		"flat":
			m.box(front.at((from+to)*.5,high+.36,half+reach*.5+.06),Vector3(to-from+.44,.13,reach+.36),"claydeck" if kind=="minoan" else "ashlar",Color.WHITE,turn,true)
			if kind=="minoan":
				var count:=maxi(4,roundi((to-from)/.34))
				for i in count:
					var s:=lerpf(from+.05,to-.05,float(i)/(count-1))
					m.pole(front.at(s,high+.22,half+reach-.3),front.at(s,high+.22,half+reach+.17),.065,.065,"timber",Color("e3c98f"),8)
		"pediment":
			var a:=front.at(from-.05,0,half+reach)
			var b:=front.at(to+.05,0,half+reach)
			var d:=front.at(from-.05,0,half)
			var f:=front.at(to+.05,0,half)
			var r:Roofs.Span=Roofs.Span.new(PackedVector2Array([Vector2(a.x,a.z),Vector2(b.x,b.z),Vector2(f.x,f.z),Vector2(d.x,d.z)]),high+.30,float(e.get("pitch",19.)))
			r.over=[.20,.20]
			r.verge=[.18,0.]
			r.ends=["gable","gable"]
			var main:=main_range()
			if main and absf((main.at(1.,0.)-main.at(0.,0.)).normalized().dot(front.out))<.5:r.ends[1]={"join":[main.plate,main.slope,main.width*.5]}
			make_roof.call("romantile",r)
			m.group="marks"
			var tri:=Walls.Wall.new()
			tri.a=Vector2(a.x,a.z)
			tri.b=Vector2(b.x,b.z)
			tri.out=front.out
			tri.low=high
			tri.top=high+.30
			tri.kind="romanplaster"
			tri.plain=true
			walls.gable(tri,r.ridge()-r.plate,99.,"romanplaster")
			m.group="marks"
			var peak_:=front.at((from+to)*.5,r.ridge()+.10,half+reach+.05)
			var medallion:=front.at((from+to)*.5,high+.30+(r.ridge()-r.plate)*.42,half+reach+.24)
			m.pole(medallion,medallion+dir3(front.out)*.06,minf(.42,(r.ridge()-r.plate)*.27),minf(.42,(r.ridge()-r.plate)*.27),"paint",Color("a63a2c"),16)
			for i in 3:
				var place:Vector3=[peak_,front.at(from+.1,high+.36,half+reach+.05),front.at(to-.1,high+.36,half+reach+.05)][i]
				m.turned(place,[[.12,0.],[.09,.12],[.20,.34],[.10,.52],[0.,.62]],"limewash",Color(1.,.95,.86),8)
		_:
			var a:=front.at(from-.1,0,half)
			var b:=front.at(to+.1,0,half)
			var d:=front.at(from-.1,0,half+reach)
			var f:=front.at(to+.1,0,half+reach)
			make_roof.call(str(e.get("cover",spec.cover)),[Vector2(a.x,a.z),Vector2(b.x,b.z),Vector2(d.x,d.z),Vector2(f.x,f.z),minf(front.top-.05,high+.32+reach*.42) if front.top>high+.6 else high+.32+reach*.30,high+.32,.05])
	m.group="marks"

## Projecting timber gallery at an upper floor.
func balcony(e:Dictionary)->void:
	var street:=front
	if face:front=face
	gallery(e)
	front=street

func gallery(e:Dictionary)->void:
	if front==null:return
	var y:float=e.get("y",front.top+.05)
	var reach:float=e.get("reach",.95)
	var half:float=Walls.KINDS[front.kind].thick*.5+float(spec.get("jetty",0.))
	var from:=0.
	var to:=front.length()
	var turn:=atan2(front.out.x,front.out.y)
	m.box(front.at((from+to)*.5,y,half+reach*.5),Vector3(to-from,.10,reach),"boards",walls.timber,turn,true)
	var n:=maxi(2,roundi((to-from)/.95))
	for i in n+1:
		var s:=lerpf(from+.08,to-.08,float(i)/n)
		m.beam(front.at(s,y-.12,half-.2),front.at(s,y-.12,half+reach+.12),Vector3.UP,.13,.12,"timber",walls.timber)
		m.beam(front.at(s,y,half+reach-.06),front.at(s,y+(.95 if not e.has("roof") else float(e.roof)),half+reach-.06),dir3(front.out),.10,.10,"timber",walls.timber)
	m.beam(front.at(from,y+.92,half+reach-.06),front.at(to,y+.92,half+reach-.06),Vector3.UP,.10,.10,"timber",walls.timber)
	for i in int((to-from)/.24):
		var s:=from+.12+i*.24
		m.beam(front.at(s,y+.05,half+reach-.06),front.at(s,y+.90,half+reach-.06),dir3(front.out),.035,.035,"timber",walls.timber)
	if e.has("roof"):
		var a:=front.at(from,0,half)
		var b:=front.at(to,0,half)
		var d:=front.at(from,0,half+reach)
		var f:=front.at(to,0,half+reach)
		make_roof.call(str(e.get("cover",spec.cover)),[Vector2(a.x,a.z),Vector2(b.x,b.z),Vector2(d.x,d.z),Vector2(f.x,f.z),y+float(e.roof)+reach*.4,y+float(e.roof),.05])
		m.group="marks"

# --------------------------------------------------------------- flat roofs
func center()->Vector2:
	var c:=Vector2.ZERO
	for p in outline:c+=p
	return c/maxf(1.,outline.size())

## Attic room on the terrace, as on the faience town mosaic from Knossos.
func cabin(e:Dictionary)->void:
	if deck<0. or outline.size()!=4:return
	var size:=Vector2(outline[0].distance_to(outline[1]),outline[1].distance_to(outline[2]))
	var wide:float=clampf(size.x*float(e.get("w",.5)),1.9,5.)
	var deep:float=clampf(size.y*float(e.get("d",.36)),1.8,4.)
	var ax:=(outline[1]-outline[0]).normalized()
	var ay:=(outline[2]-outline[1]).normalized()
	var u:float=e.get("u",.5)
	var v:float=e.get("v",.3)
	var c:=outline[0]+ax*lerpf(wide*.5+.3,size.x-wide*.5-.3,u)+ay*lerpf(deep*.5+.3,size.y-deep*.5-.3,v)
	var q:=PackedVector2Array([c-ax*wide*.5-ay*deep*.5,c+ax*wide*.5-ay*deep*.5,c+ax*wide*.5+ay*deep*.5,c-ax*wide*.5+ay*deep*.5])
	var high:float=e.get("high",2.1)
	for i in 4:
		var w:=Walls.Wall.new()
		w.a=q[i]
		w.b=q[(i+1)%4]
		w.out=((w.a+w.b)*.5-c).normalized()
		w.low=deck
		w.top=deck+high
		w.ground=false
		w.kind=spec.get("upper",spec.wall)
		var k:Dictionary=Walls.KINDS[w.kind]
		w.ends=[k.thick*.5,-k.thick*.5,k.thick*.5,-k.thick*.5]
		var mid:=w.length()*.5
		w.openings=[{"from":mid-.4,"to":mid+.4,"sill":deck+.75,"head":deck+1.6,"type":"window","style":"shutter"}]
		walls.build(w)
	busy.append(q)
	terrace(q,deck+high,.16,float(e.get("over",.12)))
	if e.get("horns",false):horns({"q":q,"y":deck+high+.2,"size":.55})

func terrace(q:PackedVector2Array,y:float,lip:float,over:float)->void:
	m.group="roof"
	var grown:=Geometry2D.offset_polygon(q,over+.18,Geometry2D.JOIN_MITER)
	var edge:PackedVector2Array=grown[0]
	slab(edge,y,y+lip,"claydeck",Color(1.02,.98,.93))
	# Brush and reed under the clay stick out all round.
	for i in edge.size():
		var a:=edge[i];var b:=edge[(i+1)%edge.size()]
		var d:=(b-a).normalized();var out:=Vector2(d.y,-d.x)
		if Geometry2D.is_point_in_polygon((a+b)*.5+out*.03,edge):out=-out
		var n:=int(a.distance_to(b)/.125)
		for k in n:
			var p:=a.lerp(b,(k+.5)/n)-out*.045
			var turn:=fposmod(sin(k*12.9898+i*78.233)*43758.5453,1.)-.5
			m.place("sedge_a" if k%2==0 else "sedge_b",Walls.Mesh_.seat(Vector3(p.x,y-.015,p.y),Vector3(out.x*.35,-1.,out.y*.35),Vector3(-out.x,0,-out.y),Vector3(1.05,.62+.3*absf(turn),.5),turn*.5),Color(.93,.86,.72)*(1.+turn*.3))
	m.group="marks"

func slab(edge:PackedVector2Array,y0:float,y1:float,mat:String,color:Color)->void:
	var ids:=Geometry2D.triangulate_polygon(edge)
	for i in range(0,ids.size(),3):
		var p:=PackedVector3Array()
		var uv:=PackedVector2Array()
		for k in 3:
			p.append(Vector3(edge[ids[i+k]].x,y1,edge[ids[i+k]].y))
			uv.append(edge[ids[i+k]])
		if (p[1]-p[0]).cross(p[2]-p[0]).y<0.:
			p.reverse()
			uv.reverse()
		m.face(p,uv,mat,color)
		for k in 3:p[k].y=y0
		p.reverse()
		uv.reverse()
		m.face(p,uv,mat,color.darkened(.35))
	for i in edge.size():
		var a:=edge[i]
		var b:=edge[(i+1)%edge.size()]
		var d:=(b-a).normalized()
		var out:=Vector2(d.y,-d.x)
		if Geometry2D.is_point_in_polygon((a+b)*.5+out*.03,edge):
			var swap:=a
			a=b
			b=swap
		else:pass
		var p:=Vector3(a.x,y0,a.y)
		var q:=Vector3(b.x,y0,b.y)
		var normal:=(q-p).cross(Vector3.UP)
		var test:=Vector2(normal.x,normal.z).normalized()
		if Geometry2D.is_point_in_polygon((a+b)*.5+test*.03,edge):
			var swap2:=p
			p=q
			q=swap2
		m.quad(p,q,q+Vector3.UP*(y1-y0),p+Vector3.UP*(y1-y0),mat,color.darkened(.08),Vector2(a.x+a.y,0))

## Horns of consecration along the parapet of a Cretan hall.
func horns(e:Dictionary)->void:
	var q:PackedVector2Array=e.get("q",outline)
	var y:float=e.get("y",deck+.42)
	var size:float=e.get("size",.72)
	var best:=0
	for i in q.size():
		if (q[i]+q[(i+1)%q.size()]).y>(q[best]+q[(best+1)%q.size()]).y:best=i
	var a:=q[best]
	var b:=q[(best+1)%q.size()]
	var d:=dir3((b-a).normalized())
	var n:=maxi(2,roundi(a.distance_to(b)/1.35))
	for i in n:
		var p:=a.lerp(b,(i+.5)/n)
		var c:=Vector3(p.x,y,p.y)
		m.beam(c-d*size*.46+Vector3.UP*.10,c+d*size*.46+Vector3.UP*.10,Vector3.UP,.22,.22,"limewash",Color.WHITE)
		for sgn:float in [-1.,1.]:
			var from:=c+d*size*.36*sgn+Vector3.UP*.16
			m.pole(from,from+Vector3.UP*size*.78+d*size*.14*sgn,.13,.02,"limewash",Color.WHITE,7)

## Light roof on posts for summer evenings on the terrace.
func loggia(e:Dictionary)->void:
	if e.get("low",false):
		if terrace_low.is_empty():return
		var kept:=[outline,deck]
		outline=terrace_low[0]
		deck=terrace_low[1]
		var plan_:=e.duplicate()
		plan_.erase("low")
		plan_.v=.5
		loggia(plan_)
		outline=kept[0]
		deck=kept[1]
		return
	if deck<0. or outline.size()!=4:return
	var ax:=(outline[1]-outline[0])
	var ay:=(outline[2]-outline[1])
	var u:float=e.get("u",.5)
	var v:float=e.get("v",.7)
	var c:=outline[0]+ax*u+ay*v
	var w:=minf(ax.length()*.5,float(e.get("w",2.6)))
	var d:=minf(ay.length()*.42,float(e.get("d",2.2)))
	var q:=PackedVector2Array([c-ax.normalized()*w*.5-ay.normalized()*d*.5,c+ax.normalized()*w*.5-ay.normalized()*d*.5,c+ax.normalized()*w*.5+ay.normalized()*d*.5,c-ax.normalized()*w*.5+ay.normalized()*d*.5])
	busy.append(q)
	for p in q:
		if e.get("columns",false):column(Vector3(p.x,deck,p.y),2.05,"minoan",.12)
		else:m.pole(Vector3(p.x,deck,p.y),Vector3(p.x,deck+2.05,p.y),.06,.05,"timber",walls.timber,6)
	var edge:PackedVector2Array=Geometry2D.offset_polygon(q,.24,Geometry2D.JOIN_MITER)[0]
	m.group="roof"
	slab(edge,deck+2.05,deck+2.15,str(e.get("mat","oldreed")),Color(e.get("tint","ffffff")))
	m.group="marks"

## An earth roof is a room without a ceiling: people dry, store and mend there.
func roof_life()->void:
	var tops:=[]
	if deck>=0. and outline.size()>=3:tops.append([outline,deck])
	if not terrace_low.is_empty():tops.append(terrace_low)
	m.group="marks"
	for t:int in tops.size():
		var poly:PackedVector2Array=tops[t][0]
		var y:float=tops[t][1]+.012
		var box:=Rect2(poly[0],Vector2.ZERO)
		for p in poly:box=box.expand(p)
		var spots:=[]
		for i in 90:
			var p:=box.position+box.size*Vector2(chance(i*2+t*31),chance(i*2+1+t*31))
			if not clear_spot(p,.72,poly,spots):continue
			spots.append(p)
			if spots.size()>=clampi(int(box.get_area()/5.),2,8):break
		for i in spots.size():
			var at:=Vector3(spots[i].x,y,spots[i].y)
			var turn:=float(int(chance(i+300)*4.))*PI*.5+(chance(i+310)-.5)*.5
			match (i+seed_+t)%5:
				0:drying(at,turn,i)
				1:jars(at,i)
				2:bundle(at,turn)
				3:mend(at,i)
				4:roller(at,turn)

func chance(i:int)->float:
	return fposmod(sin(float(i)*12.9898+float(seed_)*4.1414)*43758.5453,1.)

func clear_spot(p:Vector2,room:float,poly:PackedVector2Array,others:Array)->bool:
	if not Geometry2D.is_point_in_polygon(p,poly):return false
	for i in poly.size():
		if Geometry2D.get_closest_point_to_segment(p,poly[i],poly[(i+1)%poly.size()]).distance_to(p)<room:return false
	for q:PackedVector2Array in busy:
		if Geometry2D.is_point_in_polygon(p,q):return false
		for i in q.size():
			if Geometry2D.get_closest_point_to_segment(p,q[i],q[(i+1)%q.size()]).distance_to(p)<room*.8:return false
	return not others.any(func(o):return Vector2(o).distance_to(p)<room*1.75)

## Grain, figs or herbs spread on a mat.
func drying(at:Vector3,turn:float,i:int)->void:
	m.box(at+Vector3.UP*.012,Vector3(1.35,.024,.92),"wattle",Color(1.08,.98,.78),turn)
	var what:Color=[Color(1.25,1.02,.55),Color(.74,.42,.30),Color(.62,.68,.36)][(seed_+i)%3]
	for k in 3:
		var p:=at+Vector3((k-1)*.38,.02,(chance(k+i*7)-.5)*.24).rotated(Vector3.UP,turn)
		m.turned(p,[[.25,0.],[.19,.045],[.08,.085],[0.,.095]],"thatch",what,9)

func jars(at:Vector3,i:int)->void:
	for k in 3:
		var a:=TAU*k/3.+chance(i+k)*1.2
		var s:=.75+.5*chance(i*3+k)
		var shape:=[]
		for q:Array in [[.09,0.],[.17,.10],[.21,.24],[.17,.39],[.09,.47],[.115,.53],[.075,.53]]:shape.append([q[0]*s,q[1]*s])
		m.turned(at+Vector3(cos(a),0,sin(a))*.27,shape,"claytile",Color(1.02,.86,.70)*(.85+.3*chance(k+i)),12)

func bundle(at:Vector3,turn:float)->void:
	for k in 9:
		var row:=0 if k<5 else 1
		var off:=Vector3(0.,.055+row*.085,((k if row==0 else k-5)-(2. if row==0 else 1.5))*.105)
		var half:=Vector3(.78+.12*chance(k+40),0,.03*(chance(k+50)-.5))
		m.pole(at+(off-half).rotated(Vector3.UP,turn),at+(off+half).rotated(Vector3.UP,turn),.052,.044,"oldreed",Color(1.05,.98,.80)*(.9+.2*chance(k)),6)

## Fresh clay trodden into a leak.
func mend(at:Vector3,i:int)->void:
	var p:=PackedVector3Array();var uv:=PackedVector2Array()
	for k in 11:
		var a:=-TAU*k/11.
		var far:=.62*(.72+.45*chance(k+i*13))
		p.append(at+Vector3(cos(a)*far*1.25,.004,sin(a)*far));uv.append(Vector2(cos(a),sin(a))*far)
	if (p[1]-p[0]).cross(p[2]-p[0]).y<0.:
		p.reverse();uv.reverse()
	m.face(p,uv,"claydeck",Color(.70,.60,.50))
	m.box(at+Vector3(.35,.10,.2),Vector3(.30,.20,.22),"wattle",Color(.95,.85,.7),.6)

## The stone that rolls the clay tight after rain.
func roller(at:Vector3,turn:float)->void:
	var x:=Vector3(1,0,0).rotated(Vector3.UP,turn);var z:=Vector3(0,0,1).rotated(Vector3.UP,turn)
	m.pole(at-x*.36+Vector3.UP*.15,at+x*.36+Vector3.UP*.15,.15,.15,"rubble",Color(.92,.90,.86),12)
	for s:float in [-1.,1.]:m.pole(at+x*s*.40+Vector3.UP*.15,at+x*s*.12+z*.95+Vector3.UP*.05,.026,.022,"timber",walls.timber,6)

func ladder(_e:Dictionary)->void:
	if deck<0. or sides.is_empty():return
	var w:Walls.Wall=sides[0]
	var half:float=Walls.KINDS[w.kind].thick*.5
	var s:=w.length()*.3
	for off:float in [-.24,.24]:m.pole(w.at(s+off,0,half+1.05),w.at(s+off,deck+.85,half+.06),.04,.035,"timber",walls.timber,5)
	for i in int(deck/.34):
		var t:=(i+1)*.34/(deck+.85)
		m.pole(w.at(s-.27,t*(deck+.85),lerpf(half+1.05,half+.06,t)),w.at(s+.27,t*(deck+.85),lerpf(half+1.05,half+.06,t)),.026,.026,"timber",walls.timber,5)

# -------------------------------------------------------------- prehistoric
## Crossed rafters above the ridge ends, as on carved house models.
func finials(e:Dictionary)->void:
	var r:=main_range()
	if r==null:return
	for end in 2:
		if str(r.ends[end])!="gable":continue
		var x:float=-r.verge[end]+.06 if end==0 else r.length+r.verge[end]-.06
		for sgn:float in [-1.,1.]:
			var low:=r.point(x,sgn*(r.width*.5+r.over[0]),r.plate-r.over[0]*r.slope+.30)
			var top:=r.point(x,0.,r.ridge()+.30)
			var d:=(top-low).normalized()
			m.pole(low,top+d*float(e.get("up",.85)),.085,.05,"timber",walls.timber,7)

func skull(_e:Dictionary)->void:
	if front==null:return
	var half:float=Walls.KINDS[front.kind].thick*.5
	var c:=front.at(front.length()*.5,front.top+.95,half+.12)
	var out:=dir3(front.out)
	m.place("skull",Walls.Mesh_.seat(c-out*.10,out),Color("9c8a63"))

## Timber platform on short piles, for houses on wet shores.
func piles(_e:Dictionary)->void:
	if outline.size()<3:return
	m.group="footing"
	var edge:PackedVector2Array=Geometry2D.offset_polygon(outline,.85,Geometry2D.JOIN_MITER)[0]
	slab(edge,.0,.10,"boards",walls.timber)
	for i in edge.size():
		var a:=edge[i]
		var b:=edge[(i+1)%edge.size()]
		var n:=maxi(1,roundi(a.distance_to(b)/1.25))
		for k in n:
			var p:=a.lerp(b,float(k)/n)
			m.pole(Vector3(p.x,-.6,p.y),Vector3(p.x,.34+.12*sin(k*3.3+i),p.y),.10,.09,"timber",walls.timber,7)
	m.group="marks"

func antlers(e:Dictionary)->void:
	skull(e)

# ----------------------------------------------------------------- defence
func watch(_e:Dictionary)->void:
	if deck<0. or outline.size()!=4:return
	battlement(outline,deck,spec.get("upper",spec.wall))
	var c:=outline[0].lerp(outline[2],.5)
	var axis:=(outline[1]-outline[0]).normalized()
	var size:=minf(2.3,minf(outline[0].distance_to(outline[1]),outline[1].distance_to(outline[2]))*.6)
	turret(c,axis,size,deck,deck+2.3,"slats","shingle",50.,2.4)

func keep(_e:Dictionary)->void:
	if deck<0. or outline.size()!=4:return
	battlement(outline,deck,spec.get("upper",spec.wall))
	turrets({"r":1.2,"high":deck+1.7,"cover":"slate"})

## Gabled dormers with hoist doors along the front slope.
func dormers(e:Dictionary)->void:
	var r:=main_range()
	if r==null:return
	var n:int=e.get("n",2)
	var axis:=(r.at(1.,0.)-r.at(0.,0.)).normalized()
	var across:=(r.at(0.,1.)-r.at(0.,0.)).normalized()
	var sgn:=1. if across.y>=0. else -1.
	var out:=across*sgn
	var wide:float=e.get("w",1.35)
	for i in n:
		var c:=r.at(r.length*(i+.5)/n,sgn*r.width*.5*.62)
		var y:=r.plate+r.width*.5*.38*r.slope
		var top:=y+1.35
		var side:=axis*wide*.5
		var back:=c-out*maxf(.4,(top-y)/r.slope)
		var w:=Walls.Wall.new()
		w.a=c-side
		w.b=c+side
		w.out=out
		w.low=y-.2
		w.top=top
		w.ground=false
		w.kind=e.get("wall","boards")
		w.openings=[{"from":wide*.22,"to":wide*.78,"sill":y+.25,"head":top-.12,"type":"window","style":"boards" if e.get("door",false) else "lattice" if age>=3 else "shutter"}]
		walls.build(w)
		var gable_:=w
		var cap:Roofs.Span=Roofs.Span.new(PackedVector2Array([c-side,c+side,back+side,back-side]),top,48.)
		cap.over=[.16,.16]
		cap.verge=[.22,0.]
		var plate_there:=r.plate+(r.width*.5-absf(sgn*r.width*.5*.62)+maxf(.4,(top-y)/r.slope))*r.slope
		cap.ends=["gable",{"join":[plate_there,r.slope,r.width]}]
		make_roof.call(str(spec.cover),cap)
		walls.gable(gable_,wide*.5*cap.slope,99.,w.kind)
		for s:float in [-1.,1.]:
			var cheek:=Walls.Wall.new()
			cheek.a=c+side*s
			cheek.b=back+side*s
			cheek.out=axis*s
			cheek.low=y-.2
			cheek.top=top
			cheek.ground=false
			cheek.kind=w.kind
			cheek.plain=true
			walls.build(cheek)
	m.group="marks"

# ------------------------------------------------- parts chosen by the player
## Covered walk along every other free side of the main range.
func veranda(e:Dictionary)->void:
	var street:=front
	for w:Walls.Wall in sides+([rear] if rear else []):
		if w.plain or w.length()<1.6:continue
		front=w
		portico({"column":e.get("column","timber"),"top":"pent" if deck<0. else "flat","n":maxi(2,roundi(w.length()/2.6)+1),"share":1.,"reach":1.2,"cover":spec.cover if deck<0. else "boards"})
	front=street

func plinth(e:Dictionary)->void:
	if outline.size()<3:return
	m.group="footing"
	var mat:="fieldstone" if age<2 else "ashlar"
	var edge:PackedVector2Array=Geometry2D.offset_polygon(outline,.62,Geometry2D.JOIN_MITER)[0]
	ring_slab(edge,outline,.17,mat)
	if e.get("steps",false):ring_slab(Geometry2D.offset_polygon(outline,1.02,Geometry2D.JOIN_MITER)[0],edge,.085,mat)
	m.group="marks"

func ring_slab(outer:PackedVector2Array,inner:PackedVector2Array,high:float,mat:String)->void:
	# Quadrilaterals between the two outlines keep the joints of the paving true.
	for i in outer.size():
		var a:=outer[i]
		var b:=outer[(i+1)%outer.size()]
		var near:=func(p:Vector2)->Vector2:
			var best:=inner[0]
			for q in inner:
				if q.distance_to(p)<best.distance_to(p):best=q
			return best
		var c:Vector2=near.call(b)
		var d:Vector2=near.call(a)
		var top:=PackedVector3Array([Vector3(a.x,high,a.y),Vector3(b.x,high,b.y),Vector3(c.x,high,c.y),Vector3(d.x,high,d.y)])
		var uv:=PackedVector2Array([a,b,c,d])
		if (top[1]-top[0]).cross(top[2]-top[0]).y<0.:
			top.reverse()
			uv.reverse()
		m.face(top,uv,mat,walls.stone)
		var p:=Vector3(a.x,0,a.y)
		var q:=Vector3(b.x,0,b.y)
		var out:=(Vector3(a.x-d.x,0,a.y-d.y)+Vector3(b.x-c.x,0,b.y-c.y))
		if (q-p).cross(Vector3.UP).dot(out)<0.:
			var swap:=p
			p=q
			q=swap
		m.quad(p,q,q+Vector3.UP*high,p+Vector3.UP*high,mat,walls.stone.darkened(.1),Vector2(a.x+a.y,0))
