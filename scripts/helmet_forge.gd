extends RefCounted
## Procedural prop for a single stylised Head bone. Build the near surface and
## a lightweight silhouette in one indexed draw. Troops never own a callback.
const BROW:=1.736
var eye:=1.689
const EDGE:=1.175
const IRON:=Color(0,0,1)
const GOLD:=Color(0,1,0)
const DYE:=Color(1,0,0)
const IVORY:=Color(1,1,0)
const LEATHER:=Color(1,0,1)
const SIDE_FORMS:=["horns","ram","wings","antlers","crescent","fins"]
var params: Dictionary
var form:String
var crown:String
var ornament:String
var sides:String
var brow:String
var nape:String
var side_scale:float
var side_angle:float
var side_shift:float
var layout:String
var grille:String
var sweep_peak:float
var finish:String
var rx:float
var rz:float
var lift:float
var width:float
var neck:float
var chin:float
var nasal_drop:float
var scale_decor:float
var angle:float
var shift:float
var eyes:bool
var closed:bool
var half:float
var spread:float
var gap:float
var slope:float
var arc:float
var tier:=0
var xyz:=PackedVector3Array()
var normals:=PackedVector3Array()
var colours:=PackedColorArray()
var ids:=PackedInt32Array()

func signed_value(key:String)->float:
	return (float(params.get(key,50))-50.)*.02

func configure(default_crown:String,front:String,detail:Dictionary)->void:
	params=detail
	form=front
	crown=detail.get("crown",default_crown)
	ornament=detail.get("ornament","none")
	sides=detail.get("sides","none")
	if ornament in SIDE_FORMS:
		sides=ornament
		ornament="none"
	brow=detail.get("brow","plain")
	nape=detail.get("nape","plain")
	finish=detail.get("ornament_finish","natural")
	layout=detail.get("side_layout","pair")
	grille=detail.get("grille","bars")
	sweep_peak=.042*signed_value("sweep")
	width=signed_value("width")
	rx=.105+.008*width
	rz=.132+.005*width
	lift=float({"cone":.157,"barrel":.116,"bascinet":.154,"phrygian":.157,"sallet":.118,"segmented":.132,
		"sugarloaf":.166,"attic":.133,"lobster":.115,"fluted":.140}.get(crown,.123))
	lift+=.029*signed_value("height")
	neck=signed_value("neck")
	chin=signed_value("bevor")
	nasal_drop=signed_value("nose_drop")
	scale_decor=1.+.42*signed_value("size")
	angle=signed_value("angle")
	shift=signed_value("ornament_shift")
	# Older combined designs used the crest dials to pose the sides too.
	side_scale=1.+.42*signed_value("side_size") if params.has("side_size") else scale_decor
	side_angle=signed_value("side_angle") if params.has("side_angle") else angle
	side_shift=signed_value("side_shift") if params.has("side_shift") else shift
	closed=form in ["slit","paired","tapered","oval_eyes","lower_mask","hex","beak","bellows"]
	eyes=closed or form in ["spectacles","corinthian","arched"]
	var precise:=not params.is_empty()
	eye=1.6965+.009*signed_value("eye_level") if precise else 1.689
	spread=(.040 if precise else .045)+.008*signed_value("spacing")
	half=(.029 if precise else .034)+.009*signed_value("opening")
	half=minf(half,minf(spread-.004,edge_x()-.004-spread))
	gap=float({"spectacles":.020,"lower_mask":.015,"oval_eyes":.017,"corinthian":.017,"arched":.016,"bellows":.0105}.get(form,.012))
	gap+=.006*signed_value("v_opening")
	slope=(.008 if form=="tapered" else .003 if form in ["spectacles","corinthian","arched"] else 0.)+.010*signed_value("tilt")
	var curve:=float({"spectacles":.82,"lower_mask":.65,"oval_eyes":.94,"corinthian":.55,"hex":.45,"arched":.89,"bellows":.24}.get(form,.10))
	var rounding:=signed_value("rounding")
	arc=lerpf(curve,1. if rounding>0. else 0.,absf(rounding))
	if form=="slit":
		spread=0.
		half=minf(.080+.013*signed_value("opening"),edge_x()-.005)

	if precise and eyes:
		# Tilt around the avatar's pupil, not around the bridge. Narrow slots
		# have less vertical travel; leave their contours smooth at the limit.
		var pupil:=(.035-spread)/half
		var travel:=maxf(.0015,gap*radius_at(pupil)-.003)
		var center:=eye+pupil*slope-1.6965
		eye=1.6965+travel*tanh(center/travel)-pupil*slope

func edge_x()->float:
	return rx*sin(EDGE)

func guides()->Dictionary:
	var points:={
		"height":ring(0.,1.),"sweep":ring(0.,1.),"width":ring(PI*.5,0.),
		"neck":skirt(PI,1.),"angle":ornament_origin(),"size":ornament_origin()+Vector3.UP*.105*scale_decor,
		"ornament_shift":ornament_origin(),
	}
	if sides!="none":
		var side:=-1. if layout=="right" else 1.
		points.side_shift=side_origin(side)
		points.side_angle=points.side_shift
		points.side_size=side_origin(side)+Vector3(side*.10,.085,0)*side_scale
		if ornament=="none":
			points.ornament_shift=points.side_shift
			points.angle=points.side_angle
			points.size=points.side_size
	if closed or form=="corinthian":points.bevor=face(.058,lower(.058))
	if form in ["nasal","corinthian","spectacles","arched"]:points.nose_drop=face(0,nose_bottom())
	if eyes:
		points.eye_level=face(-spread,eye)
		var outer:=spread+half
		points.opening=face(outer,eye+slope)
		points.v_opening=face(spread,eye+gap)
		points.tilt=face(outer-half*.20,eye+gap+slope*.8)
		if form!="slit":points.spacing=face(spread-half,eye-slope)
	return points

func bake(bind:int)->ArrayMesh:
	tier=1 if params.is_empty() else 2
	draw()
	var near:=ids
	ids=PackedInt32Array()
	tier=0
	draw()
	var n:=xyz.size()
	var arrays: Array=[]
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX]=xyz
	arrays[Mesh.ARRAY_NORMAL]=normals
	arrays[Mesh.ARRAY_COLOR]=colours
	arrays[Mesh.ARRAY_INDEX]=near
	# Stable pigment coordinates in the unposed model; don't slide the brush
	# pattern over the face when the wearer turns or walks.
	var uv:=PackedVector2Array()
	var uv2:=PackedVector2Array()
	uv.resize(n);uv2.resize(n)
	for i in n:
		uv[i]=Vector2(xyz[i].x,xyz[i].y-1.6)
		uv2[i]=Vector2(xyz[i].z,0.)
	arrays[Mesh.ARRAY_TEX_UV]=uv
	arrays[Mesh.ARRAY_TEX_UV2]=uv2
	if bind>=0:
		var bones:=PackedInt32Array()
		var weights:=PackedFloat32Array()
		bones.resize(n*4);weights.resize(n*4)
		for i in n:
			bones[i*4]=bind
			weights[i*4]=1.
		arrays[Mesh.ARRAY_BONES]=bones
		arrays[Mesh.ARRAY_WEIGHTS]=weights
	var mesh:=ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays,[],{.019:ids})
	mesh.set_meta("helmet_near_faces",near.size()/3)
	mesh.set_meta("helmet_far_faces",ids.size()/3)
	return mesh

func put(v:Vector3,n:Vector3,c:Color)->void:
	xyz.append(v)
	normals.append(n)
	colours.append(c)

func triangle(a:Vector3,b:Vector3,c:Vector3,ink:Color)->void:
	var n:=(c-a).cross(b-a)
	if n.length_squared()<1e-17:return
	n=n.normalized()
	var k:=xyz.size()
	put(a,n,ink);put(b,n,ink);put(c,n,ink)
	ids.append(k);ids.append(k+1);ids.append(k+2)

## Smooth normals only where the drawing calls for a continuous curved
## surface. Hardware, bevels and inlays keep their own sharp normals.
func quad(a:Vector3,b:Vector3,c:Vector3,d:Vector3,ink:Color,na:=Vector3.ZERO,nb:=Vector3.ZERO,nc:=Vector3.ZERO,nd:=Vector3.ZERO)->void:
	var first:=(c-a).cross(b-a)
	var second:=(d-a).cross(c-a)
	if first.length_squared()<1e-17:
		triangle(a,c,d,ink)
		return
	if second.length_squared()<1e-17:
		triangle(a,b,c,ink)
		return
	if na==Vector3.ZERO:
		na=(first+second).normalized()
		if na.is_zero_approx():na=first.normalized()
		nb=na;nc=na;nd=na
	elif na.dot(first)<0.:
		na=-na;nb=-nb;nc=-nc;nd=-nd
	var k:=xyz.size()
	put(a,na,ink);put(b,nb,ink);put(c,nc,ink);put(d,nd,ink)
	ids.append(k);ids.append(k+1);ids.append(k+2)
	ids.append(k);ids.append(k+2);ids.append(k+3)

func stud(at:Vector3,n:Vector3,r:float,ink:=GOLD,facets:=6)->void:
	if tier==2:facets=maxi(facets,16 if r>=.012 else 8)
	var side:=n.cross(Vector3.UP).normalized()
	if side.is_zero_approx():side=Vector3.RIGHT
	var top:=side.cross(n)
	for i in facets:
		var a:=TAU*i/facets
		var b:=TAU*(i+1)/facets
		var va:=(side*cos(a)+top*sin(a))*r
		var vb:=(side*cos(b)+top*sin(b))*r
		var point:=at+n*r*.59
		if tier<2:
			triangle(at+va,at+vb,point,ink*(.76+.22*sin(a+.7)))
			continue
		var p:=at+va
		var q:=at+vb
		var na:=(n*.67+va/r).normalized()
		var nb:=(n*.67+vb/r).normalized()
		if r>=.012:
			var u:=at+va*.77+n*r*.33
			var v:=at+vb*.77+n*r*.33
			quad(p,q,v,u,ink*.80,na,nb,nb,na)
			p=u;q=v
		var k:=xyz.size()
		put(p,na,ink*.80);put(q,nb,ink*.80);put(point,n,ink)
		ids.append(k);ids.append(k+1);ids.append(k+2)

func side_axis(a:float)->Vector3:
	return Vector3(sin(a),0,cos(a))

func ring(a:float,t:float,extra:=0.)->Vector3:
	var curve:=sqrt(maxf(0.,1.-t*t))
	var offset:=0.
	match crown:
		"barrel":
			curve=1.-.065*t-.09*pow(t,5.)
			if t>=1.:curve=0.
		"cone":curve=lerpf(curve,1.-t,.73*smoothstep(0.,.70,t))
		"segmented":curve=lerpf(curve,1.-t,.37*smoothstep(0.,.70,t))
		"phrygian":
			curve=lerpf(curve,1.-t,.55*smoothstep(0.,.66,t))
			offset=.071*pow(t,3.8)
		"bascinet":
			curve=lerpf(curve,1.-t,.53*smoothstep(0.,.73,t))
			offset=-.056*t*t
		"sallet":offset=-.025*t*t
		"fluted":
			# Swell the crown into eight continuous hammered ribs. Keep the
			# bead and the crest socket round so add-ons still sit flush.
			curve*=1.+.111*sin(t*PI)*(.5+.5*cos(a*8.))
			curve=lerpf(curve,1.-t,.21*smoothstep(.15,.83,t))
		"attic":
			curve*=1.+.055*sin(t*PI)
			offset=.018*t*t
		"lobster":
			curve*=1.+.032*sin(t*PI)
			offset=-.015*t*t
		"sugarloaf":
			curve=lerpf(curve,1.-t,.67*smoothstep(.36,.9,t))
			offset=-.009*t*t
	return Vector3(sin(a)*(rx*curve+extra),BROW+t*lift,cos(a)*(rz*curve+extra)+offset-.003+sweep_peak*pow(t,3.))

func ring_normal(a:float,t:float)->Vector3:
	if t>.999:return Vector3.UP
	var dh:=ring(a,minf(t+.001,.9999))-ring(a,maxf(t-.001,0.))
	var du:=Vector3(cos(a)*rx,0.,-sin(a)*rz)
	if crown=="fluted":du=ring(a+.002,t)-ring(a-.002,t)
	return du.cross(dh).normalized()

func skirt(a:float,t:float,extra:=0.)->Vector3:
	var back:=smoothstep(.0,1.,-cos(a))
	var hem:=1.676-.044*back-.029*neck
	if closed:
		hem=lerpf(lower(edge_x()),1.617-.022*neck,smoothstep(EDGE,2.38,a if a<=PI else TAU-a))
	elif form in ["spectacles","corinthian","arched"]:
		hem=lerpf(lower(edge_x()),1.626-.027*neck,smoothstep(EDGE,2.18,a if a<=PI else TAU-a))
	var pos:=ring(a,0.,extra)
	pos.y=lerpf(BROW,hem,t)
	pos.z-=back*pow(t,2.)*(.076 if crown=="sallet" else .006)
	if crown=="lobster":
		pos.z-=back*pow(t,1.33)*.050
		pos.x*=1.+.073*t
	return pos

func draw()->void:
	var count: int=[12,16,32][tier]
	if crown=="fluted" and tier==0:count=16
	var levels: Array=[0.,.46,.82,1.] if tier==0 else [0.,.30,.58,.82,.955,1.] if tier==1 else [0.,.14,.28,.42,.55,.68,.78,.87,.94,.984,1.]
	if crown=="barrel":levels[-2]=.992
	for i in count:
		var a:=TAU*i/count
		var b:=TAU*(i+1)/count
		var p:=ring(a,0.)
		var q:=ring(b,0.)
		var pn:=ring_normal(a,0.)
		var qn:=ring_normal(b,0.)
		for j in range(1,levels.size()):
			var t:float=levels[j]
			var u:=ring(a,t)
			var v:=ring(b,t)
			var un:=ring_normal(a,t)
			var vn:=ring_normal(b,t)
			var ink:=IRON*(.70+.14*t+.017*sin(i*.88))
			if crown=="barrel" and t>=1.:
				quad(p,q,v,u,ink)
			else:quad(p,q,v,u,ink,pn,qn,vn,un)
			p=u;q=v;pn=un;qn=vn
		draw_band(i,a,b)
	draw_nape()
	if crown=="segmented" or (crown=="bascinet" and tier>0):draw_bands()
	if crown in ["brim","comb"]:draw_brim(count)
	if crown=="attic":draw_attic()
	if crown=="lobster":draw_lobster()
	if crown=="sugarloaf":draw_bands()
	if brow!="plain":draw_brow()
	if nape!="plain":draw_curtain()
	if eyes:draw_mask()
	else:
		if form=="nasal":draw_nasal()
		if form=="cheeks":draw_cheeks()
		if form=="aegis":draw_aegis()
	if ornament in ["brush","transverse"]:draw_brush(ornament=="transverse")
	elif ornament=="plume":draw_plume()
	elif ornament=="tail":draw_tail()
	if crown=="comb" or ornament=="ridge":draw_ridge()
	if sides!="none":draw_sides()

func draw_band(i:int,a:float,b:float)->void:
	var profile: Array=[Vector2(.001,.010),Vector2(.002,-.006)]
	if tier>=1:
		profile=[Vector2(.000,.018),Vector2(.003,.014),Vector2(.004,-.003),Vector2(.002,-.007),Vector2(-.008,-.007)]
	if tier==2:
		profile=[Vector2(-.002,.021),Vector2(.002,.021),Vector2(.004,.019),Vector2(.003,.017),
			Vector2(.004,.014),Vector2(.005,.001),Vector2(.005,-.003),Vector2(.003,-.006),Vector2(-.008,-.006)]
	for k in range(1,profile.size()):
		var p:Vector2=profile[k-1]
		var q:Vector2=profile[k]
		var aa:=ring(a,0.,p.x)+Vector3.UP*p.y
		var ab:=ring(b,0.,p.x)+Vector3.UP*p.y
		var ba:=ring(a,0.,q.x)+Vector3.UP*q.y
		var bb:=ring(b,0.,q.x)+Vector3.UP*q.y
		var ink:=IRON*.70
		if tier==1:
			ink=[GOLD*.82,IRON*.63,GOLD*.84,LEATHER*.35][k-1]
		elif tier==2:
			ink=[IRON*.27,GOLD*.91,IRON*.34,IRON*.80,IRON*.64,GOLD*.81,GOLD*.46,LEATHER*.36][k-1]
		quad(aa,ab,bb,ba,ink)
	if tier>0 and i%(2 if tier==1 else 4)==0 and (brow=="plain" or cos(a)<.16):
		var point:=ring(a,0.,.004)+Vector3.UP*.007
		if tier==2:stud(point,side_axis(a),.0062,IRON*.41,8)
		stud(point+side_axis(a)*.002,side_axis(a),.0042,GOLD)

func nape_edge(a:float,above:float)->Vector3:
	var t:=1.-above/(BROW-skirt(a,1.).y)
	return skirt(a,t,.002)

func draw_nape()->void:
	var n:int=[8,12,24][tier]
	for i in n:
		var a:=EDGE+(TAU-2.*EDGE)*i/n
		var b:=EDGE+(TAU-2.*EDGE)*(i+1)/n
		var count:=3 if tier==2 else 1
		for j in count:
			var start:=float(j)/count
			var end:=float(j+1)/count
			quad(skirt(a,start),skirt(b,start),skirt(b,end),skirt(a,end),IRON*(.68+.13*end),
					side_axis(a),side_axis(b),side_axis(b),side_axis(a))
		if tier==0 or nape!="plain":continue
		var p:=skirt(a,1.,.002)
		var q:=skirt(b,1.,.002)
		quad(p,q,nape_edge(b,.005),nape_edge(a,.005),GOLD*.70)
		if tier==2:
			quad(p,q,skirt(b,1.,-.009),skirt(a,1.,-.009),LEATHER*.42)
			quad(nape_edge(a,.009),nape_edge(b,.009),nape_edge(b,.012),nape_edge(a,.012),IRON*.38)
			if i%4==2:stud(nape_edge(a,.018),side_axis(a),.0035,GOLD*.87)
	for sign_x:float in [-1.,1.]:
		var a:=sign_x*EDGE
		var p:=skirt(a,1.,.001)
		var q:=skirt(a,0.,.001)
		if not eyes:
			quad(p,q,skirt(a,0.,-.011),skirt(a,1.,-.011),LEATHER*.47)
			if tier>0:quad(p,q,skirt(a+.055*sign_x,0.,.001),skirt(a+.055*sign_x,1.,.001),GOLD*.73)
		if tier==2:
			var h:=Vector3(sign_x*(rx+.0015),1.711,.002)
			var axis:=Vector3.RIGHT*sign_x
			stud(h,axis,.017,IRON*.41,12)
			stud(h+axis*.004,axis,.014,GOLD*.93,12)
			stud(h+axis*.008,axis,.009,IRON*.79,12)
			stud(h+axis*.012,axis,.0045,GOLD,8)

func draw_bands()->void:
	var paths:=4 if crown=="segmented" else 2
	var steps:int=[3,5,10][tier]
	for path in paths:
		var a:=path*TAU/paths
		var side:=Vector3(cos(a),0.,-sin(a))
		var prev:Vector3
		var prev_side:Vector3
		var prev_norm:Vector3
		for j in range(steps+1):
			var t:=sin(PI*.5*float(j)/steps)
			var n:=ring_normal(a,t)
			var p:=ring(a,t)+n*.003
			var w:=side*lerpf(.0105,.0060,t*t)
			if j:
				quad(prev-prev_side,prev+prev_side,p+w,p-w,IRON*.95,prev_norm,prev_norm,n,n)
				if tier==2:
					for s:float in [-1.,1.]:
						var l:=prev+s*prev_side
						var r:=p+s*w
						quad(l,r,r-n*.004,l-prev_norm*.004,IRON*.41)
						quad(l,r,p+w*s*.82+n*.0006,prev+prev_side*s*.82+prev_norm*.0006,GOLD*.69)
			if tier==2 and j in [2,5,8]:stud(p+n*.0005,n,.0039,GOLD,8)
			prev=p;prev_side=w;prev_norm=n
	if tier>0:stud(ring(0,1.)+Vector3.UP*.004,Vector3.UP,.010,GOLD,8)

func draw_brim(count:int)->void:
	for i in count:
		var a:=TAU*i/count
		var b:=TAU*(i+1)/count
		var left:=ring(a,0.,-.004)
		var right:=ring(b,0.,-.004)
		var p:=ring(a,0.,.033+.012*absf(cos(a)))
		var q:=ring(b,0.,.033+.012*absf(cos(b)))
		if crown=="comb":
			p.y+=-.016+.040*pow(absf(cos(a)),3.)
			q.y+=-.016+.040*pow(absf(cos(b)),3.)
		else:
			p.y-=.016-.008*cos(a)
			q.y-=.016-.008*cos(b)
		quad(left,right,q,p,IRON*.87)
		if tier>0:quad(p,q,q-Vector3.UP*.005,p-Vector3.UP*.005,GOLD*.88)
		if tier==2:quad(p,q,q.lerp(right,.08)+Vector3.UP*.001,p.lerp(left,.08)+Vector3.UP*.001,GOLD*.86)

func lower(x:float)->float:
	var f:=clampf(absf(x)/edge_x(),0.,1.)
	match form:
		"lower_mask":return 1.636+.009*f-.009*chin
		"arched":return 1.648+.019*smoothstep(.15,.80,f)-.033*smoothstep(.78,1.,f)
		"spectacles":return 1.651+.018*smoothstep(.57,1.,f)-.012*(1.-smoothstep(.0,.22,f))
		"corinthian":return 1.587+.026*pow(f,1.7)-chin*.017
		"bellows":return 1.580+.023*f-.012*chin
		"beak":return 1.585+.026*f-.012*chin
		_:return 1.591+.010*f*f-.012*chin

func face(x:float,y:float,reveal:=0.)->Vector3:
	var t:=clampf(absf(x)/edge_x(),0.,1.)
	var edge:=rz*cos(EDGE)-.003
	var z:=lerpf((.139 if params.is_empty() else .133)+width*.004,edge,pow(t,2.9))
	var brow:=smoothstep(1.712,BROW,y)
	z=lerpf(z,rz*sqrt(maxf(0.,1.-pow(x/rx,2.)))-.003,brow)
	z-=(1.-t)*.017*(1.-smoothstep(1.59,1.651,y))
	if form=="beak":
		z+=maxf(0.,1.-absf(y-1.651)*14.)*.068*pow(1.-t,1.35)
	elif form=="bellows":
		var ridge:=1.-absf(fposmod((y-1.600)/.020,1.)*2.-1.)
		var envelope:=smoothstep(1.59,1.61,y)*(1.-smoothstep(1.65,1.679,y))
		z+=envelope*(.022+ridge*.018)*(1.-t*t)
	elif form in ["tapered","hex","corinthian","arched"]:
		z+=.012*(1.-smoothstep(0.,.35,t))*(1.-brow)
	return Vector3(x,y,z+reveal)

func face_normal(x:float,y:float)->Vector3:
	var h:=face(x+.0005,y)-face(x-.0005,y)
	var v:=face(x,y+.0005)-face(x,y-.0005)
	return h.cross(v).normalized()

func face_strip(x1:float,x2:float,b1:float,b2:float,t1:float,t2:float,c:Color,raised:=0.)->void:
	if form=="bellows" and tier==2 and raised==0. and maxf(b1,b2)<1.65:
		# Sample the folds on both sides of each punched interval. Unlike a
		# decal these ridges change the silhouette in the workshop side view.
		for k in 5:
			var y:=1.610+.010*k
			if y>maxf(b1,b2)+.0001 and y<minf(t1,t2)-.0001:
				var ink:=c*(.65 if k%2 else 1.17)
				quad(face(x1,b1),face(x2,b2),face(x2,y),face(x1,y),ink)
				b1=y;b2=y
	if tier==2 and raised==0.:
		quad(face(x1,b1),face(x2,b2),face(x2,t2),face(x1,t1),c,face_normal(x1,b1),face_normal(x2,b2),face_normal(x2,t2),face_normal(x1,t1))
	else:quad(face(x1,b1,raised),face(x2,b2,raised),face(x2,t2,raised),face(x1,t1,raised),c)

## One polyline for each cut edge, mirrored about the avatar's nose.
## The two open spans are empty geometry, including the back of the visor.
func radius_at(s:float)->float:
	var d:=absf(s)
	var round_shape:=sqrt(maxf(0.,1.-s*s))
	var radius:=lerpf(1.,round_shape,arc)
	if form=="hex":radius=lerpf(maxf(.04,minf(1.,(1.-d)*3.2)),round_shape,arc)
	if form=="tapered":radius*=1.-s*.19
	if form=="lower_mask" or form=="corinthian":
		radius*=1.-.24*d*d
	return radius

func aperture(x:float)->Vector2:
	var s:=clampf((x-spread)/half,-1.,1.)
	var radius:=radius_at(s)
	var mid:=eye+s*slope
	if form=="arched":
		mid+=.008*smoothstep(.18,.95,s)
		radius*=1.-.25*smoothstep(.14,1.,s)
	# Preserve a little rim over the upturned outer edge of the half-mask.
	var bottom:=maxf(1.655,lower(x)+.010) if form in ["spectacles","arched"] else 1.655
	var lo:=clampf(mid-gap*radius,bottom,1.715)
	var hi:=clampf(mid+gap*radius,maxf(lo,1.663),1.723)
	return Vector2(lo,hi)

func draw_mask()->void:
	var inner:=maxf(0.,spread-half)
	var outer:=spread+half
	var extent:=edge_x()
	var n:int=[5,6,12 if form=="bellows" else 14][tier]
	var xs:Array[float]=[0.]
	if inner>0.:
		if tier==2:xs.append(inner*.60)
		xs.append(inner)
	for i in range(1,n):
		var u:float=.5-.5*cos(PI*i/n)
		xs.append(lerpf(inner,outer,u))
	xs.append(outer)
	for j in range(1,tier+1):xs.append(lerpf(outer,extent,float(j)/(tier+1)))
	xs.append(extent)
	var vents:=closed and form!="lower_mask" and grille!="plain" and tier==2
	if vents:
		for k in 4:
			var center:=vent_center(k)
			var radius:=vent_radius()
			var n_points:=2 if grille=="bars" else 5 if grille=="dots" else 3
			for j in n_points:xs.append(center+radius*(2.*j/(n_points-1)-1.))
		xs.sort()
	for side:float in [-1.,1.]:
		for i in range(1,xs.size()):
			var x:=xs[i-1]
			var y:=xs[i]
			if y-x<.0000005:continue
			var a:=x*side
			var b:=y*side
			var mid:=(x+y)*.5
			var l:=aperture(x)
			var r:=aperture(y)
			var low1:=lower(a)
			var low2:=lower(b)
			var ink:=IRON*(.84-.18*mid/extent)
			var hole:=mid>=inner and mid<=outer
			if form=="corinthian":
				var start:=inner+(outer-inner)*.25
				if mid<start:
					low1=1.647;low2=1.647
			if vents:
				draw_vent_interval(a,b,low1,low2,ink)
				low1=1.650;low2=1.650
			elif form=="beak" or tier==2:
				var break1:=lerpf(low1,l.x,.69) if form!="beak" else 1.650
				var break2:=lerpf(low2,r.x,.69) if form!="beak" else 1.650
				face_strip(a,b,low1,low2,break1,break2,ink*.80)
				low1=break1;low2=break2
			face_strip(a,b,low1,low2,l.x,r.x,ink)
			if not hole:face_strip(a,b,l.x,r.x,l.y,r.y,ink*.94)
			if tier>0 and hole:
				face_strip(a,b,l.y,r.y,l.y+.005,r.y+.005,ink*.74)
				face_strip(a,b,l.y+.005,r.y+.005,BROW,BROW,ink)
			else:face_strip(a,b,l.y,r.y,BROW,BROW,ink)
			if hole and tier:
				for k in 2:
					var v:=face(a,l[k])
					var w:=face(b,r[k])
					var dy:=(1. if k else -1.)*.0025
					quad(v,w,w-Vector3.BACK*.005,v-Vector3.BACK*.005,IRON*.24)
					if tier==2:
						quad(v,w,face(b,r[k]+dy,.0018),face(a,l[k]+dy,.0018),GOLD*.91 if k else IRON)
				if (x==inner and inner>0.) or y==outer:
					var ex:=a if x==inner else b
					var h:=l if x==inner else r
					var start:=face(ex,h.x)
					var end:=face(ex,h.y)
					quad(start,end,end-Vector3.BACK*.005,start-Vector3.BACK*.005,IRON*.32)
			if tier>0 and (form!="corinthian" or low1<1.646):
				var u:=lower(a)
				var v:=lower(b)
				if form=="corinthian" and mid<inner+(outer-inner)*.25:continue
				face_strip(a,b,u,v,u+.005,v+.005,GOLD*.80,.0015)
				if tier==2:
					quad(face(a,u,.0015),face(b,v,.0015),face(b,v,-.009),face(a,u,-.009),LEATHER*.35)
					face_strip(a,b,u+.006,v+.006,u+.009,v+.009,IRON*.44,.001)
		if tier==2:
			for u:float in [.39,.69,.92]:
				var sx:=extent*u*side
				if form!="corinthian" or absf(sx)>.037:
					var rim:=.005 if form in ["spectacles","arched"] else .015
					stud(face(sx,lower(sx)+rim,.002),Vector3.BACK,.0036,GOLD)
	if form in ["spectacles","corinthian","lower_mask","hex","beak","arched"] and tier>0:
		draw_nasal()
	elif form not in ["slit","bellows"] and tier==2:
		var dy:=maxf(.003,minf(.007,inner*.64))
		for s:float in [-1.,1.]:
			quad(face(0,BROW,.004),face(s*dy,BROW,.001),face(s*dy,lower(0),.001),face(0,lower(0),.007),IRON*.96)

func vent_center(k:int)->float:
	return .024+.014*k

func vent_radius()->float:
	return .0031 if grille=="bars" else .0045

func vent_gap(x:float,k:int)->Vector2:
	var t:=clampf((absf(x)-vent_center(k))/vent_radius(),-1.,1.)
	var dy:=.010
	if grille=="dots":dy=.0047*sqrt(maxf(0.,1.-t*t))
	if grille=="diamond":dy=.009*(1.-absf(t))
	var y:=1.633+(k-1.5)*.0019+.0015*maxf(0.,-chin)
	return Vector2(y-dy,y+dy)

## The lower grille shares its boundary samples with the main plate.
## A close-up sees the dark, recessed return lip and a genuine hole.
func draw_vent_interval(a:float,b:float,low1:float,low2:float,ink:Color)->void:
	var x:=absf((a+b)*.5)
	var k:=roundi((x-.024)/.014)
	if k<0 or k>3 or absf(x-vent_center(k))>vent_radius():
		face_strip(a,b,low1,low2,1.650,1.650,ink*.80)
		return
	var l:=vent_gap(a,k);var r:=vent_gap(b,k)
	face_strip(a,b,low1,low2,l.x,r.x,ink*.80)
	face_strip(a,b,l.y,r.y,1.650,1.650,ink*.80)
	for j in 2:
		var v:=face(a,l[j]);var w:=face(b,r[j])
		quad(v,w,w-Vector3.BACK*.007,v-Vector3.BACK*.007,IRON*.26 if j else IRON)
	if grille=="bars":
		for edge:float in [a,b]:
			if absf(absf(absf(edge)-vent_center(k))-vent_radius())<.000001:
				var p:=face(edge,l.x)
				var q:=face(edge,l.y)
				quad(p,q,q-Vector3.BACK*.007,p-Vector3.BACK*.007,IRON*.29)

func nose_bottom()->float:
	if form=="beak":return 1.618
	if form=="lower_mask":return lower(0.)+.001
	if form=="corinthian":return 1.636-.016*nasal_drop
	if form=="arched":return 1.643-.015*nasal_drop
	if form=="spectacles":return 1.634-.017*nasal_drop
	if form=="nasal":return 1.641-.021*nasal_drop
	return 1.640

func draw_nasal()->void:
	var half_bridge:=minf(.010,spread-half-.001) if eyes else .011
	var low:=nose_bottom()
	var parts:Array[float]=[BROW,1.712,1.685,lerpf(1.685,low,.57),low]
	if form=="beak":parts=[BROW,1.712,1.685,1.651,low]
	for i in range(1,parts.size()):
		var y1:=parts[i-1]
		var y2:=parts[i]
		var x1:=half_bridge*(1.+.38*smoothstep(1.71,BROW,y1)+.26*(1.-smoothstep(low,low+.014,y1)))
		var x2:=half_bridge*(1.+.38*smoothstep(1.71,BROW,y2)+.26*(1.-smoothstep(low,low+.014,y2)))
		var l:=face(0,y1,.009)
		var r:=face(0,y2,.009)
		for s:float in [-1.,1.]:
			var a:=face(s*x1,y1,.002)
			var b:=face(s*x2,y2,.002)
			quad(a,b,r,l,IRON*.98)
			if tier:
				quad(a,b,b-Vector3.BACK*.005,a-Vector3.BACK*.005,GOLD*.75)
				if tier==2:quad(l,r,r.lerp(b,.24)+Vector3.BACK*.001,l.lerp(a,.24)+Vector3.BACK*.001,GOLD*.88)
	if form=="arched" and tier==2:
		for s:float in [-1.,1.]:
			var foot:=face(0,low-.004,.009)
			var wing:=face(.017*s,low+.006,.003)
			var tip:=face(0,low+.026,.011)
			triangle(foot,wing,tip,GOLD*.95)
			triangle(tip,wing,wing+Vector3.UP*.004,IRON*.84)
	if tier:stud(face(0,low+.008,.010),Vector3.BACK,minf(.0036,half_bridge*.75),GOLD)

func draw_cheeks()->void:
	for s:float in [-1.,1.]:
		var outline: Array[Vector3]=[
			Vector3(s*rx,1.718,-.009),Vector3(s*rx*.91,1.726,.054),
			Vector3(s*rx*.82,1.662,.082),Vector3(s*rx*.52,1.630,.104),
			Vector3(s*rx*.69,1.600,.069),Vector3(s*rx*.95,1.631,.010)]
		var center:=Vector3(s*rx*1.04,1.659,.048)
		if tier==2:
			cheek_panel(outline,center,s)
			stud(center,Vector3.RIGHT*s,.006,GOLD,8)
			continue
		for i in outline.size():
			var a:=outline[i]
			var b:=outline[(i+1)%outline.size()]
			if tier:
				quad(a,b,b.lerp(center,.12),a.lerp(center,.12),GOLD*.74)
				triangle(a.lerp(center,.12),b.lerp(center,.12),center,IRON*(.67+.12*sin(i)))
			else:triangle(a,b,center,IRON*.70)

func fibres(natural:Color)->Color:
	if params.has("crest_dye"):return Color.WHITE if natural==DYE else Color.WHITE*.73
	if finish in ["natural","dyed"] and natural==DYE:return Color.WHITE
	return accent(natural)

func accent(natural:Color)->Color:
	match finish:
		"dyed":return DYE
		"metal":return IRON
		"gilt":return GOLD
		_:return natural

func ornament_origin()->Vector3:
	var top:=ring(0.,1.)
	if crown=="barrel":return top+Vector3.BACK*shift*.056
	# Slide over the supported cap arc, including forward-leaning profiles.
	# Exact binding prevents the crest snapping back to the peak at full travel.
	var a:=PI if shift<0. else 0.
	var u:=absf(shift)
	var arc_end:=.62
	if crown=="phrygian" and shift>0.:arc_end=clampf(.305-3.75*sweep_peak,.145,.62)
	elif crown=="bascinet" and shift<0.:arc_end=clampf(.54+6.*sweep_peak,.28,.62)
	var t:=cos(u*arc_end)
	var p:=ring(a,t)
	if crown=="comb" and ornament!="ridge":p.y+=.071*t
	return p

func tube(path:Array[Vector3],radii:Array[float],ink:Color,segments:int,fluted:=false)->void:
	var last:=PackedVector3Array()
	var orientation:=Vector3.FORWARD
	for i in path.size():
		var dir:=(path[mini(i+1,path.size()-1)]-path[maxi(i-1,0)]).normalized()
		var axis:=dir.cross(orientation).normalized()
		if axis.is_zero_approx():axis=dir.cross(Vector3.UP).normalized()
		orientation=axis.cross(dir).normalized()
		var current:=PackedVector3Array()
		for j in segments:
			var a:=TAU*j/segments
			current.append(path[i]+(axis*cos(a)+orientation*sin(a))*radii[i])
		if i>0:
			var t:=float(i)/(path.size()-1)
			for j in segments:
				var k:=(j+1)%segments
				var color:=ink*(.76+.18*sin(float(j)*TAU/segments))
				if fluted:
					color*=.66+.34*t
					if i==1 or (i==3 and tier==2):color=GOLD*.93
				quad(last[j],last[k],current[k],current[j],color)
		if i==0 or i==path.size()-1:
			for j in segments:triangle(current[j],current[(j+1)%segments],path[i],ink*.63)
		last=current

func side_origin(side:float)->Vector3:
	var z:=.005+side_shift*.051
	return Vector3(side*(rx-.004)*sqrt(maxf(.0,1.-pow(z/rz,2.))),BROW+.024,z)

func draw_sides()->void:
	var ink:=accent(IVORY)
	for s:float in [-1.,1.]:
		if (layout=="right" and s>0.) or (layout=="left" and s<0.):continue
		var root:=side_origin(s)
		var rot:=Basis(Vector3.RIGHT,side_angle*(.34 if sides=="wings" or sides=="ram" else .51))
		var steps:=11 if tier==2 else 5
		var sections:=8 if tier==2 else 4
		var socket:=Vector3.RIGHT*s
		if tier==2:
			tube([root-socket*.012,root+socket*.004,root+socket*.014,root+socket*.018],[.042,.039,.034,.033],GOLD,12)
			tube([root+socket*.006,root+socket*.011],[.038,.0365],IRON,12)
		elif sides in ["fins","wings"]:
			# The swept blades begin just outside the cap, so keep a compact
			# socket in the distance mesh as well as in close views.
			tube([root-socket*.014,root+socket*.014],[.027,.023],GOLD*.82,4)
		var path:Array[Vector3]=[]
		var radii:Array[float]=[]
		match sides:
			"horns","crescent","ram":
				if sides=="ram":steps+=5
				for i in range(steps+1):
					var u:=float(i)/steps
					var p:=Vector3.ZERO
					if sides=="horns":
						p=Vector3(s*(.161*u+.043*sin(PI*u)),.040*u+.149*u*u,-.064*sin(u*PI)+.028*u*u)
					elif sides=="crescent":
						p=Vector3(s*(.092*sin(u*PI)-.031*u*u),.124-.124*cos(PI*u),-.032*u)
					else:
						var r:=.112-.066*u
						var a:=u*TAU*1.03
						p=Vector3(s*(.070*sin(minf(1.,u*4.)*PI*.50)+u*.044),r*cos(a)+.045,-r*sin(a))
						# Lift the curl above even the high, wide fantasy shoulder plates.
						p.y*=smoothstep(0.,.18,u)
					path.append(root+rot*p*side_scale)
					var flute:=1.-.065*(i%2) if tier==2 else 1.
					radii.append(.034*pow(1.-u,.74)*flute*sqrt(side_scale))
				tube(path,radii,ink,sections,true)
			"antlers":
				for i in 7:
					var v:=float(i)/6.
					var p:=Vector3(s*(.027*v+.122*sqrt(v)),.215*v,-.083*v*v)
					path.append(root+rot*p*side_scale)
					radii.append((1.-v)*.020*sqrt(side_scale))
				tube(path,radii,ink,sections,true)
				for i in range(1,5):
					var side:=1. if i%2 else -1.
					var p:=path[i]
					var t:=p+rot*Vector3(s*.052*side,.034,.034*side)*side_scale
					var end:=t+rot*Vector3(s*.012*side,.065,.028)*side_scale
					tube([p,t,end],[.010,.007,.0],ink,5 if tier else 3)
			"fins":draw_fins(root,s,rot)
			"wings":
				var pieces:=6 if tier else 4
				for j in pieces:
					var u:=float(j)/(pieces-1)
					var point:=Vector3(s*(.103+.082*u),.202-.149*u,-.036-.139*u)
					var side:=Vector3(s*.013,-.024,-.017)*(1.12-.29*u)
					var base:=root+Vector3(s*.011,.007-j*.003,.001)
					var mid:=base+rot*(point*.53+Vector3(s*.014,-.028,.002))*side_scale
					var tip:=base+rot*point*side_scale
					leaf(base,mid,tip,rot*side*side_scale,Vector3(s*.009,0.,.008),accent(GOLD if j in [0,5] else IVORY))
				if tier==2:stud(root+socket*.021,socket,.013,GOLD,8)

func leaf(base:Vector3,mid:Vector3,tip:Vector3,side:Vector3,relief:Vector3,ink:Color)->void:
	var l:=mid+side
	var r:=mid-side
	var peak:=mid+relief
	triangle(base,l,peak,ink*.66);triangle(base,peak,r,ink*.46)
	triangle(l,tip,peak,ink);triangle(peak,tip,r,ink*.76)
	if tier==2:
		triangle(l,base,tip,ink*.55);triangle(base,r,tip,ink*.32)
		var glint:=peak.lerp(l,.19)+relief*.095
		triangle(base,peak,glint,GOLD*.65);triangle(glint,peak,tip,GOLD*.85)

func draw_plume()->void:
	var start:=ornament_origin()
	var rot:=Basis(Vector3.RIGHT,angle*.57)
	var tip:=start+rot*Vector3.UP*.032
	tube([start-Vector3.UP*.038,start+Vector3.UP*.016,tip-Vector3.UP*.006,tip],[.022,.017,.024,.022],GOLD,8 if tier else 4)
	if tier:stud(tip+Vector3(0.,-.011,.021),Vector3.BACK,.007,accent(DYE),8)
	var count:=9 if tier==2 else 5
	var steps:=6 if tier==2 else 2
	for i in count:
		var t:=(float(i)/(count-1)-.5)*2.
		var bend:=(1.-absf(t))*.082
		var x:=.090*t
		var height:=.121+bend
		var depth:=-.133+.074*sin(i*1.68)
		var ink:=fibres(DYE if i%4 else IVORY)
		var last_m:=tip+rot*Vector3(t*.009,-.010,0.)
		var last_l:=last_m-Vector3.RIGHT*.004
		var last_r:=last_m+Vector3.RIGHT*.004
		for j in range(1,steps+1):
			var u:=float(j)/steps
			var arch:=sin(u*2.08)
			var curl:=depth*u*u
			var point:=tip+rot*Vector3(x*u,height*arch+curl*.28,curl)*scale_decor
			var w:=rot*Vector3(.022,.008*t,.012*sin(i*1.17))*scale_decor*maxf(0.,sin(u*PI))
			var rib:=point+rot*Vector3(0,.004,.006)*sin(u*PI)
			var l:=point-w
			var r:=point+w
			quad(last_l,l,rib,last_m,ink*(.55+.41*u))
			quad(last_m,rib,r,last_r,ink*(.41+.30*u))
			if tier==2:
				quad(last_m+Vector3.BACK*.0006,rib+Vector3.BACK*.0006,rib.lerp(r,.10)+Vector3.BACK*.0006,last_m.lerp(last_r,.10)+Vector3.BACK*.0006,GOLD*.80)
			last_m=rib;last_l=l;last_r=r

func draw_brush(across:bool)->void:
	var origin:=ornament_origin()
	var spin:=Basis(Vector3.RIGHT,angle*.42)
	var sweep:=Vector3.RIGHT if across else Vector3.FORWARD
	var lateral:=Vector3.BACK if across else Vector3.RIGHT
	var count:=34 if tier==2 else 8
	var last:Array[Vector3]=[]
	var ink:=fibres(DYE)
	var socket:=origin+Vector3.UP*.026
	tube([origin-Vector3.UP*.040,socket],[.024,.016],GOLD,8 if tier else 4)
	for i in range(count+1):
		var t:=float(i)/count
		var a:=(t-.5)*2.1
		var dir:=sweep*sin(a)+Vector3.UP*cos(a)
		var axis:=spin*dir
		var fan:=spin*lateral
		var base:=socket+(axis-Vector3.UP)*.129*scale_decor
		var h:=.107+.021*sin(t*PI)
		if tier==2:h+=.004*sin(i*2.3)+.004*(i%2)
		var height:=h*scale_decor
		var end:=base+axis*height
		var w:=fan*.028*scale_decor
		var point:Array[Vector3]=[base-w*.53,base+w*.53,base+w*.68+axis*.017,end+w*.39,end-w*.39,base-w*.68+axis*.017]
		if i:
			for j in 6:
				var k:=(j+1)%6
				var dye:=ink*(.82+.14*sin(i*2.3))
				if tier and i%9==0:dye=fibres(IVORY)*.94
				var c:=GOLD*.92 if j in [1,5] else IRON*.48 if j==0 else dye
				quad(last[j],last[k],point[k],point[j],c)
			if tier==2:
				# Tapered tufts break the outline in close-up while the low-detail
				# version keeps one continuous readable crest.
				for j in [3,4]:
					var curl:=w*(.18 if j==3 else -.18)
					var tip:=point[j].lerp(last[j],.61)+axis*(.009+.004*sin(i*2.83))*scale_decor+curl
					triangle(last[j],point[j],tip,ink*(.84+.13*sin(i*.94)))
		if i==0 or i==count:
			for j in range(1,5):triangle(point[0],point[j],point[j+1],ink*.63)
		last=point

func draw_ridge()->void:
	var previous:Array[Vector3]=[]
	var steps:=20 if tier==2 else 9
	var adorned:=ornament=="ridge"
	var offset:=shift*.035 if adorned else 0.
	var height:=(.071 if crown=="comb" else .040)*(scale_decor if adorned else 1.)
	for i in range(steps+1):
		var u:=float(i)/steps
		var a:=PI*u
		var p:=ring(0. if u<.5 else PI,sin(a))
		var tip:=p+Vector3(0,height*sin(a)+.002,offset*sin(a))
		if adorned and brow=="raven":
			tip.y+=.013*(1.-smoothstep(.0,.45,u))
		if adorned:tip.z+=angle*.048*sin(a)
		var lateral:=Vector3.RIGHT*(.009+.004*sin(a))
		var point:Array[Vector3]=[p-Vector3.UP*.010-lateral,p-Vector3.UP*.010+lateral,tip+lateral*.28,tip-lateral*.28]
		if i:
			for j in [1,2,3]:
				var k:int=(j+1)%4
				quad(previous[j],previous[k],point[k],point[j],accent(GOLD) if j==2 and adorned else IRON*.86)
			if tier==2 and adorned and brow=="raven":
				for s in [0,1]:
					var t0:=previous[3-s]
					var t1:=point[3-s]
					var out:=(.0007 if s==1 else -.0007)*Vector3.RIGHT
					quad(t0+out,t1+out,t1.lerp(point[s],.21)+out,t0.lerp(previous[s],.21)+out,GOLD*.78)
		previous=point

## Crown-specific silhouettes. Their mount points follow the same live ring
## as the shell so the attachments track width, height and sweep changes.
func draw_attic()->void:
	var count:=28 if tier==2 else 10
	for i in count:
		var a:=(float(i)/count-.5)*3.76
		var b:=(float(i+1)/count-.5)*3.76
		var p:=ring(a,0.,.002)+Vector3.UP*.010
		var q:=ring(b,0.,.002)+Vector3.UP*.010
		var ta:=.18+.28*pow(maxf(0.,cos(a)),3.)
		var tb:=.18+.28*pow(maxf(0.,cos(b)),3.)
		var r:=ring(a,ta,.016)
		var s:=ring(b,tb,.016)
		quad(p,q,s,r,IRON*(.76+.18*cos(a)))
		if tier==2:
			quad(r,s,ring(b,tb,-.004),ring(a,ta,-.004),IRON*.52)
			quad(r,s,s.lerp(q,.13)+side_axis(b)*.001,r.lerp(p,.13)+side_axis(a)*.001,GOLD*.95)
			if i in [3,6,9,18,21,24]:
				stud(p.lerp(r,.7),side_axis(a),.0042,GOLD*.94,7)

func draw_lobster()->void:
	var count:=18 if tier==2 else 8
	for i in count:
		var a:=(float(i)/count-.5)*2.84
		var b:=(float(i+1)/count-.5)*2.84
		var p:=ring(a,0.,.002)+Vector3.UP*.004
		var q:=ring(b,0.,.002)+Vector3.UP*.004
		var r:=p+Vector3(0.,-.015,.070)*pow(cos(a),1.4)
		var s:=q+Vector3(0.,-.015,.070)*pow(cos(b),1.4)
		quad(p,q,s,r,IRON*.78)
		if tier==2:
			quad(r,s,s-Vector3.UP*.004,r-Vector3.UP*.004,GOLD*.83)
			quad(p,q,q.lerp(s,.13)+Vector3.UP*.001,p.lerp(r,.13)+Vector3.UP*.001,IRON*.41)
	if tier==2:
		for k in range(1,4):
			var t:=float(k)*.19
			for i in 20:
				var a:=1.33+(TAU-2.66)*i/20.
				var b:=1.33+(TAU-2.66)*(i+1)/20.
				var start:=t-.07*cos(a)
				var end:=t-.07*cos(b)
				var r1:=.007*minf(1.,4.*sin(PI*i/20.))
				var r2:=.007*minf(1.,4.*sin(PI*(i+1)/20.))
				quad(ring(a,start,r1),ring(b,end,r2),ring(b,end+.059,.001),ring(a,start+.059,.001),IRON*.73)

func draw_aegis()->void:
	if tier<2:
		draw_cheeks()
		return
	for s:float in [-1.,1.]:
		var axis:=Vector3.RIGHT*s
		var frame: Array[Vector3]=[
			Vector3(s*(rx+.008),1.719,.004),Vector3(s*rx,1.721,.045),
			Vector3(s*rx*.91,1.689,.067),Vector3(s*rx*.72,1.665,.089),
			Vector3(s*rx*.42,1.629,.108),Vector3(s*rx*.50,1.592,.093),
			Vector3(s*rx*.74,1.607,.058),Vector3(s*rx*.95,1.647,.016)]
		var pivot:=Vector3(s*(rx-.009),1.653,.078)
		cheek_panel(frame,pivot,s)
		var center:=Vector3((rx+.009)*s,1.680,.033)
		stud(center,axis,.025,GOLD*.93,14)
		stud(center+axis*.007,axis,.020,IRON*.76,12)
		stud(center+axis*.016,axis,.010,GOLD,10)
		stud(pivot,Vector3(s*.6,0.,.8),.007,GOLD,8)

func brow_pos(a:float,h:float,outer:=.007)->Vector3:
	var p:=ring(a,0.,outer)+Vector3.UP*(.007+h)
	if crown=="attic":p+=side_axis(a)*.002+Vector3.UP*.004
	if crown=="lobster":p.y+=.008
	return p

func brow_line(a:Vector2,b:Vector2,ink:Color,thick:float)->void:
	var delta:=Vector2((b.x-a.x)*rx,b.y-a.y)
	var right:=Vector2(-delta.y,delta.x).normalized()*thick
	right.x/=rx
	quad(brow_pos(a.x-right.x,a.y-right.y),brow_pos(a.x+right.x,a.y+right.y),
		brow_pos(b.x+right.x,b.y+right.y),brow_pos(b.x-right.x,b.y-right.y),ink)

func draw_brow()->void:
	if tier<2:
		if brow in ["sunburst","raven"]:stud(brow_pos(0.,.007),Vector3.BACK,.020,GOLD*.93)
		return
	match brow:
		"rope":
			for k in 2:
				for i in 72:
					var a:=-1.38+2.76*i/72.
					var b:=a+2.76/72.
					var t:=TAU*i/8.+k*PI
					var u:=t+TAU/8.
					var p:=brow_pos(a,.003*sin(t),.0075+.0018*cos(t))
					var q:=brow_pos(b,.003*sin(u),.0075+.0018*cos(u))
					var w:=Vector3.UP*.0023
					quad(p-w,p+w,q+w,q-w,GOLD*(.75+.23*cos(t)))
		"meander":
			for i in 14:
				var a:=-1.40+i*.20
				var stripe: Array[Vector2]=[
					Vector2(a,-.005),Vector2(a+.146,-.005),Vector2(a+.146,.002),
					Vector2(a+.056,.002),Vector2(a+.056,-.001),
					Vector2(a+.100,-.001),Vector2(a+.100,-.002)]
				# Paired gold lines form the hooked key inside the narrow band.
				for j in range(1,stripe.size()):brow_line(stripe[j-1],stripe[j],GOLD*.94,.0011)
				brow_line(Vector2(a+.195,-.005),Vector2(a+.195,.006),GOLD*.83,.0011)
				brow_line(Vector2(a,.006),Vector2(a+.195,.006),GOLD*.89,.0011)
		"laurel":
			for s:float in [-1.,1.]:
				for i in 9:
					var a:=(.045+.135*i)*s
					var p:=brow_pos(a,0.)
					var q:=brow_pos(a+.13*s,0.)
					brow_line(Vector2(a,0.),Vector2(a+.145*s,0.),GOLD*.72,.0016)
					for d:float in [-1.,1.]:
						var tip:=q+Vector3.UP*(.010*d+.003)+side_axis(a)*.002
						var peak:=p.lerp(tip,.46)+side_axis(a)*.005
						var left:=peak-Vector3.UP*.005-side_axis(a)*.002
						var right:=peak+Vector3.UP*.005-side_axis(a)*.002
						triangle(p,left,peak,GOLD*.64);triangle(p,peak,right,GOLD*.84)
						triangle(peak,left,tip,GOLD*.71);triangle(peak,tip,right,GOLD)
			stud(brow_pos(0.,0.,.009),Vector3.BACK,.011,GOLD,10)
		"raven":draw_raven()
		"sunburst":
			var center:=brow_pos(0.,.009,.013)
			var axis:=Vector3.BACK
			for i in 12:
				var a:=TAU*i/12.
				var ray:=Vector3(cos(a),sin(a),0.)
				var cross_ray:=Vector3(-ray.y,ray.x,0.)
				var p:=center+ray*.012
				var t:=center+ray*(.027 if i%2 else .033)-axis*.003
				if t.y<1.726:continue
				triangle(p-cross_ray*.005,p+axis*.004,t,GOLD*.76)
				triangle(p+axis*.004,p+cross_ray*.005,t,GOLD)
			stud(center,axis,.018,GOLD,16)
			stud(center+axis*.006,axis,.014,IRON*.53,12)
			stud(center+axis*.011,axis,.009,accent(DYE),8)

const MAIL:=Color(0,1,1)
func curtain_point(a:float,t:float,outer:=0.)->Vector3:
	var depth:=clampf(-cos(a),0.,1.)
	var rim:=skirt(a,1.,.003)
	var start:=skirt(a,.33,.003)
	var p:=start.lerp(rim,t)
	p.y-=.014*(1.-t)*smoothstep(.59,.95,absf(sin(a)))
	p.y-=minf(maxf(0.,rim.y-1.583),.026+depth*.007)*t
	p.y+=.014*smoothstep(.22,.38,cos(a))*t*t
	p.z-=depth*.012*t
	return p+side_axis(a)*(.004*t+outer)

func draw_curtain()->void:
	var divisions:=18 if tier==2 else 8
	var count:=3 if tier==2 and nape!="mail" else 1
	var extent:=TAU-2.*EDGE
	for i in divisions:
		var a:=EDGE+(extent*i)/divisions
		var b:=EDGE+(extent*(i+1))/divisions
		var ink:=MAIL*.55 if nape=="mail" else IRON*.71
		quad(curtain_point(a,0.),curtain_point(b,0.),curtain_point(b,1.),curtain_point(a,1.),ink,
			side_axis(a),side_axis(b),side_axis(b),side_axis(a))
		if tier<2:continue
		if nape=="mail":
			quad(curtain_point(a,.91,.002),curtain_point(b,.91,.002),
				curtain_point(b,1.,.002),curtain_point(a,1.,.002),GOLD*.67)
			continue
		for k in count:
			var start:=float(k)/count
			var end:=float(k+1)/count
			var p:=curtain_point(a,start,.001)
			var q:=curtain_point(b,start,.001)
			var r:=curtain_point(a,end,.006)
			var s:=curtain_point(b,end,.006)
			if nape=="lames":
				quad(p,q,s,r,IRON*(.72-.041*k),side_axis(a),side_axis(b),side_axis(b),side_axis(a))
				quad(r,s,s.lerp(q,.14)+side_axis(b)*.001,r.lerp(p,.14)+side_axis(a)*.001,GOLD*.78)
				if i in [1,5,12,16]:stud(p.lerp(s,.56),side_axis(a),.0032,GOLD*.94)
			else:
				var peak:=curtain_point((a+b)*.5,end-.12,.009)
				var tip:=curtain_point((a+b)*.5,end+.012,.007)
				r=r.lerp(p,.25);s=s.lerp(q,.25)
				triangle(p,q,peak,IRON*.81)
				triangle(p,peak,r,IRON*.92)
				triangle(q,s,peak,IRON*.68)
				triangle(r,peak,tip,GOLD*.77)
				triangle(peak,s,tip,GOLD*.65)

func draw_tail()->void:
	var origin:=ornament_origin()
	var socket:=origin+Vector3.UP*.036
	tube([origin-Vector3.UP*.026,socket-Vector3.UP*.012,socket],[.024,.018,.023],GOLD,8 if tier else 4)
	var count:=9 if tier==2 else 4
	var steps:=12 if tier==2 else 5
	var lean:=angle*.095
	for i in count:
		var u:=2.*i/(count-1)-1.
		var a:=socket+Vector3(.013*u,-.011,0.)
		var wave:=sin(i*1.73)
		var b:=a+Vector3(u*.034,.14+.009*wave,-.066)*scale_decor
		var c:=a+Vector3(u*.059,.109,-.197+.026*wave)*scale_decor
		var d:=a+Vector3(u*.043,-.114-.029*wave+lean,-.234+.026*wave+lean*.54)*scale_decor
		var left:=a
		var right:=a
		var ink:=fibres(DYE if i%4!=3 else IVORY)
		for j in range(1,steps+1):
			var t:=float(j)/steps
			var center:=a.bezier_interpolate(b,c,d,t)
			var w:=Vector3(.012,.004*sin(i*2.),.009*cos(i))*pow(maxf(0.,sin(PI*t)),.73)*scale_decor
			quad(left,right,center+w,center-w,ink*(.58+.32*sin(t*PI)+.07*sin(i*2.)))
			left=center-w;right=center+w

func draw_fins(base:Vector3,s:float,_rot:Basis)->void:
	# A folded sail instead of another horn. The web joins adjacent ribs,
	# leaving a scalloped outline even in the low-detail draw.
	var prev_tip:=base
	var prev_mid:=base
	var prev_base:=base
	var count:=6 if tier==2 else 4
	var scale_pose:=Basis(Vector3.RIGHT,side_angle*.27)
	for i in count:
		var u:=float(i)/(count-1)
		var p:=base+Vector3(.010*s,.012-u*.022,0.)
		var rise:=Vector3(s*(.055+.112*u),.187-.157*u,-.038-.104*u)
		var tip:=p+scale_pose*rise*side_scale
		var mid:=p+scale_pose*(rise*.58+Vector3(s*.020,.003,.022))*side_scale
		if i>0:
			var notch:=tip.lerp(prev_tip,.48).lerp(base,.25)
			var ink:=accent(DYE)
			quad(prev_base,prev_mid,mid,p,ink*.48)
			triangle(prev_mid,notch,mid,ink*.83)
			triangle(prev_mid,prev_tip,notch,ink*.67)
			triangle(mid,notch,tip,ink*.98)
		if tier==2:
			tube([p,mid,tip],[.007,.005,.0],GOLD*.94,5)
		else:
			triangle(p,tip,mid,GOLD*.71)
		prev_tip=tip;prev_mid=mid;prev_base=p

func cheek_panel(frame:Array[Vector3],pivot:Vector3,s:float)->void:
	var border:Array[Vector3]=[]
	var axis:=Vector3.RIGHT*s
	for i in frame.size():
		var p:=frame[i]
		border.append(p.lerp(frame[i-1],.17))
		border.append(p.lerp(frame[(i+1)%frame.size()],.17))
	for i in border.size():
		var a:=border[i]
		var b:=border[(i+1)%border.size()]
		var na:=(axis+(a-pivot)*8.+Vector3.BACK*.37).normalized()
		var nb:=(axis+(b-pivot)*8.+Vector3.BACK*.37).normalized()
		var n:=(axis+Vector3.BACK*.46).normalized()
		var p:=a.lerp(pivot,.104)+axis*.0016
		var q:=b.lerp(pivot,.104)+axis*.0016
		quad(a,b,b-axis*.008,a-axis*.008,IRON*.38)
		quad(a,b,q,p,GOLD*.91,na,nb,nb,na)
		quad(p,q,b.lerp(pivot,.19),a.lerp(pivot,.19),IRON*.52,na,nb,nb,na)
		var k:=xyz.size()
		put(a.lerp(pivot,.19),na,IRON*.69)
		put(b.lerp(pivot,.19),nb,IRON*.69)
		put(pivot,n,IRON*.96)
		ids.append(k);ids.append(k+1);ids.append(k+2)

## Two chased wings share the center line of the optional low ridge. The
## shallow beak sits on the forehead seam and never spans the eye openings.
func draw_raven()->void:
	var focus:=brow_pos(0.,.013,.018)
	var nose:=brow_pos(0.,-.017,.018)
	for s:float in [-1.,1.]:
		var prev:Array[Vector3]=[]
		for i in 12:
			var u:=float(i)/11.
			var a:=s*(.065+.99*u)
			var y:=.002+.014*sin(u*PI)-.005*u+.006*pow(u,7.)
			var w:=.010-.006*u
			var low:=brow_pos(a,y-w,.010)
			var axis:=brow_pos(a,y,.016-.003*u)
			var high:=brow_pos(a,y+w,.010)
			var path:Array[Vector3]=[low,axis,high]
			if i:
				quad(prev[0],prev[1],axis,low,GOLD*(.66+.08*sin(i)))
				quad(prev[1],prev[2],high,axis,GOLD*.90)
				var norm:=side_axis(a)
				quad(prev[0],low,low-norm*.007,prev[0]-norm*.007,IRON*.37)
				if i<10:
					var p:=axis+norm*.0009
					var q:=prev[0].lerp(low,.25)+norm*.0009
					triangle(p,q,p.lerp(prev[1]+norm*.0009,.45),IRON*.52)
			prev=path
		var joint:=brow_pos(s*.073,.018,.012)
		var jaw:=brow_pos(s*.071,-.001,.014)
		var turned:=brow_pos(s*.044,-.010,.019)
		var peak:=focus+Vector3.BACK*.005
		var top:=focus+Vector3.UP*.018-Vector3.BACK*.005
		triangle(top,joint,peak,GOLD*.81)
		triangle(peak,joint,jaw,IRON*.64)
		triangle(peak,jaw,turned,GOLD)
		triangle(peak,turned,nose,GOLD*(.80+.19*s))
		stud(jaw,Vector3.BACK,.0038,IRON*.42)
		stud(jaw+Vector3.BACK*.002,Vector3.BACK,.0023,DYE)
		stud(prev[1],side_axis(s*1.055),.006,GOLD*.88)
