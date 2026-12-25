extends RefCounted
## The stones of the baked masonry as real relief near the camera. Their outlines come out of
## the coverings themselves (tools/heritage/trace_stones.py), so every stone keeps its colour
## and place and only gains a body: whole stones, not a ruled line, then close a footing.
const Book=preload("res://assets/heritage/stones.json")
const TILE:=2.
## How far the highest stone of a covering stands out of its wall, in metres.
const CROWN:={"fieldstone":.058,"rubble":.030,"ashlar":.016}
static var cut:={}

class Stone:
	var at:Vector2          # middle on the map in metres, v down
	var box:Rect2           # reach around it: x along the wall, y up
	var v:PackedVector3Array
	var uv:PackedVector2Array
	var i:PackedInt32Array
	var mirrored:PackedInt32Array

static func has(name:String)->bool:
	return CROWN.has(name)

static func of(name:String)->Array:
	if cut.has(name):return cut[name]
	var result:=[]
	var shares:Array=[1.]+Book.data[name].rings
	for entry:Dictionary in Book.data[name].stones:
		var s:=Stone.new()
		s.at=Vector2(entry.at[0],entry.at[1])
		var n:int=entry.rim.size()
		for k in shares.size():
			for i in n:
				var p:=Vector2(entry.rim[i][0],entry.rim[i][1])*float(shares[k])
				if k==0:s.box=s.box.expand(Vector2(p.x,-p.y))
				s.v.append(Vector3(p.x,-p.y,-.004 if k==0 else float(entry.high[k-1][i])*float(CROWN[name])))
				s.uv.append(s.at+p)
				if k==0:continue
				var j:=(i+1)%n
				var a:=k*n+i;var b:=a-n;var c:=(k-1)*n+j;var d:=k*n+j
				s.i.append_array(PackedInt32Array([a,b,c,a,c,d]))
		var top:=s.v.size()
		s.v.append(Vector3(0,0,float(entry.top)*float(CROWN[name])));s.uv.append(s.at)
		for i in n:s.i.append_array(PackedInt32Array([top,top-n+i,top-n+(i+1)%n]))
		s.mirrored=s.i.duplicate()
		for i in range(0,s.i.size(),3):s.mirrored[i+1]=s.i[i+2];s.mirrored[i+2]=s.i[i+1]
		result.append(s)
	cut[name]=result
	return result

## Lays the stones of one face into a batch. `pose` puts x along the wall, y up and z out of
## it; `shift` is the place on the map at x = 0. spans: free stretches along the wall. limit
## gives the greatest height of a stone's middle, lid the height no stone rises above.
static func lay(b,name:String,pose:Transform3D,shift:float,spans:Array,low:float,limit:Callable,lid:float,tint:Color,line:Variant=null)->int:
	var plain:=pose.basis.x.dot(pose.basis.y.cross(pose.basis.z))>0.
	var before:int=b.v.size()
	var drawn:int=b.i.size()
	# Metres where two coverings meet, repeats of the map elsewhere.
	var unit:=1. if line!=null else 1./TILE
	for s:Stone in of(name):
		for span:Array in spans:
			for k in range(ceili((shift+span[0]-s.box.size.x*.5-s.at.x)/TILE),floori((shift+span[1]+s.box.size.x*.5-s.at.x)/TILE)+1):
				var x:=s.at.x+TILE*k-shift
				# Less than half a stone at a corner is left to the neighbouring face.
				if x+s.box.end.x*.35<span[0] or x+s.box.position.x*.35>span[1]:continue
				var high:float=limit.call(x)
				for j in range(ceili((-high-s.at.y)/TILE),floori((-low-s.at.y)/TILE)+1):
					var y:=-(s.at.y+TILE*j)
					var v:=s.v
					var place:=pose*Transform3D(Basis.IDENTITY,Vector3(x,y,0.))
					var first:int=b.v.size()
					if x+s.box.position.x<span[0]+.03 or x+s.box.end.x>span[1]-.03 or y+s.box.end.y>lid:
						v=trimmed(v,Vector3(x,y,0.),span[0],span[1],lid)
						place=pose
					b.v.append_array(place*v)
					b.uv.append_array(Transform2D(Vector2(unit,0.),Vector2(0.,unit),Vector2(TILE*k,TILE*j)*unit)*s.uv)
					for q in s.i if plain else s.mirrored:b.i.append(first+q)
	var added:int=b.v.size()-before
	if added<1:return 0
	fill(b,added,pose.basis.z.normalized(),pose.basis.x.normalized(),1. if plain else -1.,tint,line)
	return (b.i.size()-drawn)/3

## A stone at a corner, a jamb or under a beam is dressed to it and dies into the wall.
static func trimmed(v:PackedVector3Array,at:Vector3,from:float,to:float,lid:float)->PackedVector3Array:
	var result:=v.duplicate()
	for i in v.size():
		var p:=v[i]+at
		var room:=minf(p.x-from,to-p.x)
		p.x=clampf(p.x,from,to)
		p.y=minf(p.y,lid)
		if p.z>0.:p.z*=smoothstep(-.05,.035,room)
		result[i]=p
	return result

static func fill(b,count:int,normal:Vector3,along:Vector3,hand:float,tint:Color,line:Variant)->void:
	var n:=PackedVector3Array();n.resize(count);n.fill(normal)
	var c:=PackedColorArray();c.resize(count);c.fill(tint)
	var t:=PackedFloat32Array([along.x,along.y,along.z,hand])
	while t.size()<count*4:t.append_array(t)
	t.resize(count*4)
	b.n.append_array(n);b.c.append_array(c);b.t.append_array(t)
	if line!=null:
		var l:=PackedVector2Array();l.resize(count);l.fill(line)
		b.uv2.append_array(l)

## One dressed slab with worn arrises, cut from the middle of a single block of the map so that
## no joint of the masonry runs across it. x along its length, y up, z across; `key` picks it.
static func slab(shell,pose:Transform3D,size:Vector3,tint:Color,key:int)->void:
	var blocks:=of("ashlar")
	var s:Stone=blocks[posmod(key,blocks.size())]
	var zoom:=minf(1.,minf(s.box.size.x*.92/(size.x+.02),s.box.size.y*.92/(size.z+size.y+.02)))
	var c:=minf(.018,size.y*.22)
	var h:=size*.5
	var slant:=.006*sin(key*2.4)
	# Outline of the cross section from the back foot over the top to the front foot.
	var section:=[Vector2(-h.y,-h.z),Vector2(h.y-c,-h.z),Vector2(h.y,-h.z+c),Vector2(h.y-slant,h.z-c),Vector2(h.y-c-slant,h.z),Vector2(-h.y,h.z)]
	var run:=0.
	var whole:=size.z+size.y*2.
	for i in section.size()-1:
		var p:Vector2=section[i];var q:Vector2=section[i+1]
		var wide:=p.distance_to(q)
		var points:=PackedVector3Array([Vector3(h.x,p.x,p.y),Vector3(-h.x,p.x,p.y),Vector3(-h.x,q.x,q.y),Vector3(h.x,q.x,q.y)])
		var uv:=PackedVector2Array()
		for k in 4:uv.append(s.at+Vector2(points[k].x*zoom,clampf(((run if k<2 else run+wide)-whole*.5)*zoom,-s.box.size.y*.46,s.box.size.y*.46)))
		var out:=Vector3(0,(q.y-p.y),-(q.x-p.x))
		if (points[1]-points[0]).cross(points[2]-points[0]).dot(out)<0.:points.reverse();uv.reverse()
		shell.face(pose*points,uv,SLAB,tint)
		run+=wide
	for end:float in [-1.,1.]:
		var points:=PackedVector3Array();var uv:=PackedVector2Array()
		for p:Vector2 in section:points.append(Vector3(h.x*end,p.x,p.y));uv.append(s.at+Vector2(p.y,-p.x)*zoom)
		if (points[1]-points[0]).cross(points[2]-points[0]).dot(Vector3(end,0,0))<0.:points.reverse();uv.reverse()
		shell.face(pose*points,uv,SLAB,tint)

const SLAB:="solid:ashlar"

## A flat boulder as it came out of the field, laid as a step: nobody has squared it.
static func flag(shell,pose:Transform3D,size:Vector3,tint:Color,key:int)->void:
	var blocks:=of("ashlar")
	var s:Stone=blocks[posmod(key,blocks.size())]
	var zoom:=minf(1.,minf(s.box.size.x*.94/size.x,s.box.size.y*.94/size.z))
	var n:=11
	var rings:=[]
	for ring:Array in [[1.035,-.5],[1.,.18],[.95,.42],[.86,.5]]:
		var row:=[]
		for i in n:
			var a:=TAU*(i+.35*sin(key*1.7+i*2.6))/n
			# Between an oval and a rectangle, with a corner knocked off here and there.
			var p:=Vector2(cos(a),sin(a))
			p/=pow(pow(absf(p.x),3.4)+pow(absf(p.y),3.4),1./3.4)
			p*=float(ring[0])*(.985+.05*sin(key*2.1+i*3.7))
			row.append(Vector3(p.x*size.x*.5,float(ring[1])*size.y+.010*sin(key+i*1.3)*float(ring[0]>.9 and ring[1]>0.),p.y*size.z*.5))
		rings.append(row)
	for k in rings.size()-1:
		for i in n:
			var j:=(i+1)%n
			cut_face(shell,pose,[rings[k][i],rings[k][j],rings[k+1][j],rings[k+1][i]],Vector3(rings[k][i].x+rings[k][j].x,.12,rings[k][i].z+rings[k][j].z),s,zoom,tint)
	cut_face(shell,pose,rings[-1],Vector3.UP,s,zoom,tint)

static func cut_face(shell,pose:Transform3D,points:Array,out:Vector3,s:Stone,zoom:float,tint:Color)->void:
	var p:=PackedVector3Array(points)
	var uv:=PackedVector2Array()
	var half:=s.box.size*.47
	for q in p:
		var away:=Vector2(q.x,q.z).normalized()*(p[0].y-q.y)*.6 if out!=Vector3.UP else Vector2.ZERO
		uv.append(s.at+((Vector2(q.x,q.z)+away)*zoom).clamp(-half,half))
	if (p[1]-p[0]).cross(p[2]-p[0]).dot(out)<0.:p.reverse();uv.reverse()
	shell.face(pose*p,uv,SLAB,tint)
