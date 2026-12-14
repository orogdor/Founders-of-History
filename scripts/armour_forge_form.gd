extends RefCounted
## One indexed and skinned surface per new outfit, including relief, edging
## and rivets. Coordinates are in the neutral Founders character's bind pose.
## Distant LOD skips tiny fittings, preserves seam endpoints and uses
## coarser rings. Both levels share the same vertex buffer and bindings.
const Inlays=preload("res://scripts/forge_inlays.gd")
const BONES := ["pelvis","spine_01","spine_02","spine_03","clavicle_l","clavicle_r","upperarm_l","upperarm_r","thigh_l","thigh_r"]
const CHEST := 0
const SHOULDER := 1
const HEM := 2
const RIM := 3
const CLOTH := 4
const SHADE := 5
const STUD := 6
const BELT := 7
const SIGIL := 8
const BAND := 9
const SCALE_TILE := 10
const FLUTED := 11
const CHEVRON := 12
const JACK := 13
const SASH := 14
const MANTLE := 15
const COLLAR := 16
const CLASP_PAINT := [CLOTH,CLOTH,CLOTH,RIM,CLOTH,STUD,SHADE,SIGIL]
const WAIST := 1.067
const NECK := 1.546
const SEGMENTS := 32
const FAN := 14
var d: Dictionary
var rig: Dictionary
var vertices:=PackedVector3Array()
var normals:=PackedVector3Array()
var colours:=PackedColorArray()
var uv:=PackedVector2Array()
var local:=PackedVector2Array()
var joints:=PackedInt32Array()
var weights:=PackedFloat32Array()
var indices:=PackedInt32Array()
var far_indices:=PackedInt32Array()
var shoulder_side:=0
# A quill is rigid, unlike a sleeve. Blend it at the root rather than
# smearing the neighbouring bones along its decorative tip.
var feather_anchor:=0.
var braid_carrier:=false

static func bindings(skin: Skin) -> Dictionary:
	var ids: Dictionary={}
	if skin==null:return ids
	for i: int in skin.get_bind_count():
		var key:=str(skin.get_bind_name(i)).to_lower()
		if key in BONES:ids[key]=i
	return ids if ids.size()==BONES.size() else {}

## Projected anchors and the render mesh share the same profiles. Symbols
## are in actor-local bind space (+X is the actor's left, facing the viewer).
static func handles(config: Dictionary,actor: Node3D=null) -> Dictionary:
	var shape:=new()
	shape.d=config
	var lateral:=7.*TAU/SEGMENTS
	var bust:=1.36 if config.chest_style=="quilted" else 1.345
	var pts:={
		"chest_width":shape.torso(bust,lateral),
		"chest_curve":shape.torso(bust,0.),
		"waist_width":shape.belt_point(lateral,0.,.005),
		"belt_width":shape.belt_point(0.,-1.,0.),
	}
	if config.hem_count>0:
		var hem_lip:=.006+.00012*float(config.hem_overlap)
		pts.hem_length=shape.skirt_point(0.,1.,hem_lip)
		pts.hem_flare=shape.skirt_point(lateral,1.,hem_lip)
	for s: int in [1,-1]:
		var key:="left_" if s==1 else "right_"
		if config[key+"count"]>0:
			var lip:=.011+.00017*float(config[key+"overlap"])
			var length:=.35+.65/float(config[key+"count"])
			pts[key+"width"]=shape.shoulder_point(s,0.,1.,lip)
			pts[key+"height"]=shape.shoulder_point(s,0.,.17*length,-.002)
	if actor!=null:
		var list:=actor.find_children("*","Skeleton3D",true,false)
		if not list.is_empty():
			var skeleton:=list[0] as Skeleton3D
			for bone: String in BONES:
				var index:=skeleton.find_bone(bone)
				if index<0:return pts
				shape.rig[bone]=index
			for key: String in pts:
				shape.shoulder_side=1 if key.begins_with("left_") else (-1 if key.begins_with("right_") else 0)
				var p: Vector3=pts[key]
				shape.skin_point(p)
				var result:=Vector3.ZERO
				for i: int in range(shape.weights.size()-4,shape.weights.size()):
					if shape.weights[i]<=0.:continue
					var joint:=shape.joints[i]
					result+=shape.weights[i]*(skeleton.get_bone_global_pose(joint)*skeleton.get_bone_global_rest(joint).affine_inverse()*p)
				pts[key]=result
	return pts

func bake(config: Dictionary,bones: Dictionary) -> ArrayMesh:
	d=config
	rig=bones
	draw_torso()
	draw_belt()
	draw_hem()
	draw_drape()
	for s: int in [1,-1]:
		shoulder_side=s
		draw_shoulder(s)
	shoulder_side=0
	var arrays: Array=[]
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX]=vertices
	arrays[Mesh.ARRAY_NORMAL]=normals
	arrays[Mesh.ARRAY_COLOR]=colours
	arrays[Mesh.ARRAY_TEX_UV]=uv
	arrays[Mesh.ARRAY_TEX_UV2]=local
	if not rig.is_empty():
		arrays[Mesh.ARRAY_BONES]=joints
		arrays[Mesh.ARRAY_WEIGHTS]=weights
	arrays[Mesh.ARRAY_INDEX]=indices
	var mesh:=ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays,[],{.014:far_indices})
	mesh.set_meta("forge_near_faces",indices.size()/3)
	mesh.set_meta("forge_far_faces",far_indices.size()/3)
	return mesh

func bind_four(a: int,b: int,c: int,e: int,wa: float,wb: float,wc: float,we: float) -> void:
	# No temporary arrays in this per-vertex path. The mesh keeps a
	# maximum of four joint influences, including at the hip transition.
	joints.append(a);joints.append(b);joints.append(c);joints.append(e)
	weights.append(wa);weights.append(wb);weights.append(wc);weights.append(we)

func skin_point(p: Vector3) -> void:
	# Two-dimensional bind weights follow the existing jacket seam. Outer
	# shoulder leaves rotate with the arm; the inner edge follows the yoke.
	if shoulder_side!=0:
		var arm:=.10+.90*smoothstep(.142,.32,feather_anchor if feather_anchor>0. else absf(p.x))
		var upper: int=rig.upperarm_l if shoulder_side==1 else rig.upperarm_r
		var clavicle: int=rig.clavicle_l if shoulder_side==1 else rig.clavicle_r
		bind_four(upper,clavicle,rig.spine_03,0,arm,(1.-arm)*.76,(1.-arm)*.24,0.)
	elif p.y<1.005:
		var bend:=smoothstep(.0,.195,1.005-p.y)*.45
		var left:=smoothstep(-.202,.202,p.x)
		var spine:=.28*(1.-smoothstep(.0,.078,1.005-p.y))
		bind_four(rig.pelvis,rig.thigh_l,rig.thigh_r,rig.spine_01,1.-bend-spine,bend*left,bend*(1.-left),spine)
	elif p.y>1.438:
		var arm:=smoothstep(.069,.234,absf(p.x))*smoothstep(1.438,1.55,p.y)*.65
		var upper: int=rig.upperarm_l if p.x>=0. else rig.upperarm_r
		var clavicle: int=rig.clavicle_l if p.x>=0. else rig.clavicle_r
		bind_four(rig.spine_03,clavicle,upper,0,1.-arm,arm*.55,arm*.45,0.)
	else:
		var hip:=.72*(1.-smoothstep(1.005,1.233,p.y))
		var low:=(1.-hip)*(1.-smoothstep(1.079,1.269,p.y))
		var top:=(1.-hip-low)*smoothstep(1.181,1.438,p.y)
		bind_four(rig.pelvis,rig.spine_01,rig.spine_02,rig.spine_03,hip,low,maxf(0.,1.-hip-low-top),top)

func vertex(p: Vector3,n: Vector3,zone: int,tone: float,coord: Vector2) -> void:
	local.append(Vector2(p.x,p.y))
	if rig.is_empty() and shoulder_side!=0:
		# The fitting stand is a hanging garment, not a rigid T-pose.
		var pivot:=Vector3(.19*shoulder_side,1.46,0.)
		var hang:=Basis(Vector3.BACK,-1.355*shoulder_side*smoothstep(.145,.327,feather_anchor if feather_anchor>0. else absf(p.x)))
		p=pivot+hang*(p-pivot)
		n=hang*n
	vertices.append(p)
	normals.append(n)
	var front:=smoothstep(.066,.143,p.z)
	# Shoulder and skirt strips need no chest mask. Reuse that channel
	# to pick their broad outer plate for the player's trim pattern.
	if zone in [SHOULDER,HEM,MANTLE]:front=1. if braid_carrier else 0.
	colours.append(Color(float(zone)/16.,tone,front,.5+p.z))
	uv.append(coord)
	if not rig.is_empty():skin_point(p)

func connect_rings(first: int,stride: int,rows: int,flip: bool,step: int,target: PackedInt32Array) -> void:
	var rise:=2 if step>1 and rows>=5 else 1
	var at:=target.size()
	var columns:=(stride-1)/step
	var bands:=(rows-2+rise)/rise
	target.resize(at+6*columns*bands)
	for i: int in range(0,rows-1,rise):
		var current:=first+i*stride
		var jump:=mini(rise,rows-1-i)*stride
		for j: int in range(0,stride-1,step):
			var a:=current+j
			var b:=a+jump
			target[at]=a
			target[at+1]=a+step if flip else b
			target[at+2]=b if flip else a+step
			target[at+3]=a+step
			target[at+4]=b+step if flip else b
			target[at+5]=b if flip else b+step
			at+=6

## Shared normals across a smoothly hammered face; a new strip at a hard
## edge gives it a real crease. Last column repeats first on closed bands.
func strip(rows: Array,zone: int,flip:=false,looped:=true,tones: Array=[],near_only:=false) -> void:
	var start:=vertices.size()
	var columns:int=rows[0].size()
	var n:=rows.size()
	for i: int in n:
		var points: PackedVector3Array=rows[i]
		var below: PackedVector3Array=rows[maxi(i-1,0)]
		var above: PackedVector3Array=rows[mini(i+1,n-1)]
		var v:=float(i)/(n-1)
		var tone:=1. if tones.is_empty() else float(tones[i])
		for j: int in columns:
			var nx:=j+1 if j<columns-1 else (1 if looped else j)
			var px:=j-1 if j>0 else (columns-2 if looped else 0)
			var normal:=(points[nx]-points[px]).cross(above[j]-below[j])
			normal=normal.normalized() if normal.length_squared()>1e-14 else Vector3.BACK
			vertex(points[j],-normal if flip else normal,zone,tone,Vector2(float(j)/(columns-1),v))
	connect_rings(start,columns,n,flip,1,indices)
	if not near_only:
		var skip:=4 if columns==SEGMENTS+1 else (2 if columns%2==1 else 1)
		connect_rings(start,columns,n,flip,skip,far_indices)

func boss(p: Vector3,out: Vector3,size: float,zone:=STUD) -> void:
	var n:=out.normalized()
	var u:=Vector3.UP.cross(n).normalized()
	if u.length_squared()<.3:u=Vector3.RIGHT
	var v:=n.cross(u)
	var center:=vertices.size()
	vertex(p+n*size*.62,n,zone,1.,Vector2(.5,.5))
	for i: int in 6:
		var a:=i*TAU/6.
		var radial:=u*cos(a)+v*sin(a)
		vertex(p+radial*size-n*size*.10,(n+radial*1.35).normalized(),zone,.69,Vector2(cos(a),sin(a))*.5+Vector2.ONE*.5)
		indices.append_array(PackedInt32Array([center,center+1+(i+1)%6,center+1+i]))

func star(p: Vector3,out: Vector3,size: float) -> void:
	var n:=out.normalized()
	var u:=Vector3.UP.cross(n).normalized()
	var v:=n.cross(u)
	var center:=vertices.size()
	vertex(p+n*size*.21,n,SIGIL,1.,Vector2.ZERO)
	for i: int in 16:
		var a:=i*TAU/16.
		var radial:=u*cos(a)+v*sin(a)
		var radius:=size*(.32 if i%2 else (.72 if i%4 else 1.))
		vertex(p+radial*radius,(n+radial*.5).normalized(),SIGIL,.66 if i%2 else .93,Vector2.ZERO)
		indices.append_array(PackedInt32Array([center,center+1+(i+1)%16,center+1+i]))
	boss(p+n*size*.2,n,size*.19,CLOTH)

func waist() -> float:
	return .197+float(d.waist_width)*.0004

func belt_half() -> float:
	return .016+.00031*float(d.belt_width)

func ellipsoid(angle: float,width: float,depth: float,y: float,zc: float=.024) -> Vector3:
	var x:=sin(angle)
	var z:=cos(angle)
	# Softened rectangular section: the front is broad, the sides round.
	return Vector3(signf(x)*pow(absf(x),.87)*width,y,zc+signf(z)*pow(absf(z),.79)*depth)

func torso(y: float,a: float,offset:=0.) -> Vector3:
	var t:=smoothstep(WAIST,1.376,y)
	var neck:=smoothstep(1.404,1.57,y)
	var wide:=.217+.00052*float(d.chest_width)
	var width:=lerpf(lerpf(waist(),wide,t),.149,neck)
	var depth:=lerpf(.161,.169+.00051*float(d.chest_curve),t)
	depth=lerpf(depth,.122,neck)
	var c:=maxf(0.,cos(a))
	var ridge:=.00019*float(d.chest_ridge)*pow(c,32.)*sin(clampf((y-WAIST)/(NECK-WAIST),0.,1.)*PI)
	var relief:=0.
	var envelope:=smoothstep(1.09,1.169,y)*(1.-smoothstep(1.412,1.512,y))
	if d.chest_style=="ribbed":
		# Flutes carry the profile around the back, fading under the
		# collar. Their peaks occupy every fourth angular subdivision.
		relief=.017*pow(.5+.5*cos(a*8.),1.8)*envelope
	elif d.chest_style=="brigandine":
		# Staggered padded panels meet along the rows of fasteners.
		relief=.0065*(1.-cos(a*8.)*cos((y-1.165)*PI/.058))*envelope
	elif d.chest_style=="quilted":
		# Offsetting alternate puffed rows creates a true padded surface.
		relief=.009*(1.+cos(a*8.)*cos((y-1.11)*PI/.05))*envelope
	var p:=ellipsoid(a,width+offset+relief,depth+offset+relief,y,.004)
	if cos(a)<0.:
		var back:=lerpf(.168,.185,t)+.002*neck+offset+relief
		p.z=-.004-back*pow(-cos(a),.79)
	p.z+=ridge-.020*neck
	p.y-=.061*pow(c,2.)*neck
	return p

func torso_ring(y: float,off:=0.) -> PackedVector3Array:
	var pts:=PackedVector3Array()
	for i: int in SEGMENTS+1:pts.append(torso(y,(float(i)/SEGMENTS-.5)*TAU,off))
	return pts

func draw_torso() -> void:
	var rows: Array=[]
	var heights: Array=[1.052,1.105,1.165,1.222,1.28,1.345,1.393,1.43,1.474,1.507,1.534,NECK]
	var shades: Array=[.58,.81,.94,.96,1.,1.,.98,.96,.96,.95,.8,.69]
	if d.chest_style=="quilted":
		heights=[1.052,1.11,1.16,1.21,1.26,1.31,1.36,1.41,1.46,1.507,1.534,NECK]
	for h: float in heights:rows.append(torso_ring(h))
	var panel:=CHEST
	if d.chest_style=="ribbed":panel=FLUTED
	if d.chest_style=="brigandine":panel=JACK
	strip(rows,panel,false,true,shades)
	match d.chest_style:
		"banded","chevron":draw_bands(d.chest_style=="chevron")
		"lamellar":draw_tiles()
		"brigandine":draw_studs()
		"crosswrap":draw_sashes()
	draw_collar()
	for i: int in range(0,SEGMENTS,2):
		var a:=(float(i)/SEGMENTS-.5)*TAU
		var n:=Vector3(sin(a),.33,cos(a))
		if d.collar_style=="rolled":boss(torso(1.517,a,.0025),n,.0053)
		boss(torso(1.116,a,.002),Vector3(sin(a),0,cos(a)),.0047)
	if d.chest_style not in ["smooth","ribbed","quilted"]:return
	for h: float in [1.185,1.28,1.383]:
		for s: int in [-1,1]:
			var a:=(.775+(1.383-h)*2.1)*s
			boss(torso(h,a,.0004),Vector3(sin(a),.12,cos(a)),.0052)

func draw_collar() -> void:
	var neckbase:=torso_ring(NECK,.003)
	var neckseam:=neckbase.duplicate()
	var neckhigh:=neckbase.duplicate()
	var rolled:=neckbase.duplicate()
	var inner:=neckbase.duplicate()
	var foot:=torso_ring(NECK-.004,.005)
	var fold:=PackedVector3Array()
	var rise:=.021+.00053*float(d.collar)
	var style:=str(d.collar_style)
	for j: int in SEGMENTS+1:
		var a:=(float(j)/SEGMENTS-.5)*TAU
		var p:=neckbase[j]
		var front:=maxf(0.,cos(a))
		var side:=absf(sin(a))
		var high:=Vector3(p.x*.77,p.y+rise,(p.z-.014)*.80+.014)
		var lower:=p+Vector3(0,.001,0)
		var rolled_up:=.003
		match style:
			"shawl":
				# The fold crosses just below one collarbone. Broad in
				# front and narrow at the shoulders, like gathered wool.
				var fall:=.073*pow(maxf(0.,cos(a-.32)),9.)+.031*front
				lower=torso(NECK-.021-fall,a,.034)
				foot[j]=torso(NECK-.029-fall,a,.028)
				fold.append(lower.lerp(high,.40)+Vector3(.021*sin(a),.013,.051*cos(a)))
			"gorget":
				var drop:=.045*front+.025*pow(front,12.)
				lower=torso(NECK-.018-drop,a,.030)
				foot[j]=torso(NECK-.026-drop,a,.022)
				high+=Vector3(.022*sin(a),.021*side,.039*cos(a))
				fold.append(torso(NECK-.007,a,.036))
				rolled_up=.009
			"fan":
				# A flared, fluted fan grows up behind the neck. It never
				# rotates with the head: part of the mantle, not the helm.
				var spread:=1.-smoothstep(-.40,.63,cos(a))
				var curl:=cos(a*12.)*.012*spread
				lower=torso(NECK-.027-.040*front,a,.026)
				foot[j]=torso(NECK-.035-.040*front,a,.019)
				high+=Vector3((.022+.059*spread+curl)*sin(a),(.071+.76*rise)*spread+curl,(.036+.061*spread+curl)*cos(a))
				fold.append(torso(NECK-.003,a,.016))
				rolled_up=.007
		neckseam[j]=lower
		neckhigh[j]=high
		rolled[j]=high+Vector3(0,rolled_up,0)
		var tuck:=.93 if style=="fan" else .76
		inner[j]=Vector3(rolled[j].x*tuck,rolled[j].y-.007,(rolled[j].z-.014)*tuck+.014)
	strip([foot,neckseam],RIM,false,true,[.57,1.])
	if fold.is_empty():strip([neckseam,neckhigh],CLOTH,false,true,[.53,.95])
	else:strip([neckseam,fold,neckhigh],CLOTH if style=="shawl" else COLLAR,false,true,[.78,1.,.75])
	strip([neckhigh,rolled,inner],RIM,false,true,[.76,1.,.43])

	if not fold.is_empty():draw_clasp(neckseam,fold,style)

## Press the clasp into the actual front fold, not a fixed point in space:
## width, collar rise, chest cut and bind weights must all stay editable.
## No extra node, material, draw or distant triangles.
func draw_clasp(seam: PackedVector3Array,fold: PackedVector3Array,style: String) -> void:
	var points: Array=Inlays.WHEEL_XYZ
	var faces: Array=Inlays.WHEEL_TRIS
	var j:=SEGMENTS/2
	if style=="shawl":
		j+=1
		points=Inlays.LEAF_XYZ
		faces=Inlays.LEAF_TRIS
	elif style=="fan":
		points=Inlays.SHELL_XYZ
		faces=Inlays.SHELL_TRIS
	elif d.buckle_style=="lozenge":
		points=Inlays.KITE_XYZ
		faces=Inlays.KITE_TRIS
	var placed:=PackedVector3Array()
	placed.resize(points.size()/3)
	for i in placed.size():
		var k:=i*3
		var p:=Vector3(points[k],points[k+1],points[k+2])*.00001
		var next:=j+signi(points[k])
		var across:=absf(p.x)/.058
		var a:=seam[j].lerp(seam[next],across)
		var b:=fold[j].lerp(fold[next],across)
		placed[i]=a.lerp(b,.47+p.y*12.)+Vector3.BACK*p.z
	for k in range(0,faces.size(),4):
		var a:=placed[faces[k]]
		var b:=placed[faces[k+1]]
		var c:=placed[faces[k+2]]
		var n:=(c-a).cross(b-a).normalized()
		var zone: int=CLASP_PAINT[faces[k+3]]
		var start:=vertices.size()
		vertex(a,n,zone,1.,Vector2.ZERO)
		vertex(b,n,zone,1.,Vector2.ZERO)
		vertex(c,n,zone,1.,Vector2.ZERO)
		indices.append(start);indices.append(start+1);indices.append(start+2)

func band_ring(y: float,offset: float,angle_rise: float) -> PackedVector3Array:
	if angle_rise<=0.:return torso_ring(y,offset)
	var pts:=PackedVector3Array()
	for i: int in SEGMENTS+1:
		var a:=(float(i)/SEGMENTS-.5)*TAU
		pts.append(torso(y+absf(sin(a))*angle_rise,a,offset))
	return pts

func draw_bands(pointed: bool) -> void:
	# Independent curved laminae sit above a continuous base. Raised lips
	# and folded undersides are resolved without another draw surface.
	for row: int in (3 if pointed else 4):
		var y:=1.108+(.082 if pointed else .073)*row
		var tilt:=.096-.009*row if pointed else 0.
		var foot:=band_ring(y,.023,tilt)
		var edge:=band_ring(y+.006,.021,tilt)
		var mid:=band_ring(y+.047,.014,tilt)
		var top:=band_ring(y+(.109 if pointed else .086),.003,tilt)
		strip([edge,mid,top],CHEVRON if pointed else BAND,false,true,[.91,1.,.43])
		strip([foot,edge],RIM,false,true,[.97,.64],true)
		strip([band_ring(y,-.002,tilt),foot],SHADE,false,true,[.33,.81],true)
		for j: int in [-6,-4,4,6]:
			var a:=TAU*float(j)/SEGMENTS
			var p:=torso(y+.017+absf(sin(a))*tilt,a,.020)
			boss(p,Vector3(sin(a),.12,cos(a)),.0052)

func draw_studs() -> void:
	# The dipped textile profile marks the actual attachment points.
	# Highlights are small raised bosses and disappear at distance.
	for row: int in 5:
		for col: int in 8:
			var a:=TAU*(col+.5*(row%2))/8.
			var y:=1.165+.058*row
			for side: int in [-1,1]:
				var angle:=a+side*.075
				var p:=torso(y,angle,.003)
				boss(p,Vector3(sin(angle),.19,cos(angle)),.0064)

func draw_sashes() -> void:
	# Two fitted diagonal cloth wraps cross front and back; separate
	# radii ensure the overpass remains in front through a walk cycle.
	for side: int in [-1,1]:
		var root:=PackedVector3Array()
		var lower:=PackedVector3Array()
		var mid:=PackedVector3Array()
		var upper:=PackedVector3Array()
		var trim:=PackedVector3Array()
		for i: int in SEGMENTS+1:
			var a:=(float(i)/SEGMENTS-.5)*TAU
			var y:=1.293+side*.159*sin(a)
			var off:=.017+side*.007
			root.append(torso(y-.041,a,off))
			lower.append(torso(y-.035,a,off+.002))
			mid.append(torso(y,a,off+.006))
			upper.append(torso(y+.035,a,off+.002))
			trim.append(torso(y+.041,a,off))
		strip([lower,mid,upper],SASH,false,true,[.67,1.,.84])
		strip([root,lower],RIM,false,true,[.73,.95],true)
		strip([upper,trim],RIM,false,true,[1.,.49],true)

func draw_tiles() -> void:
	# Seams stagger across four rows. Each small shield has its own domed
	# face, rounded point and folded rim, not a tiling diffuse texture.
	var count:=16
	for row: int in 4:
		var y:=1.116+.071*row
		for col: int in count:
			var theta:=TAU*(col+.5*(row%2))/count
			var root:=PackedVector3Array()
			var middle:=PackedVector3Array()
			var lower:=PackedVector3Array()
			var tip:=PackedVector3Array()
			var tucked:=PackedVector3Array()
			for j: int in [-1,0,1]:
				var a:=theta+TAU*.487*j/count
				var rounded:=float(absi(j))
				var edge:=y-.012+.015*rounded
				root.append(torso(y+.086,a,.003))
				middle.append(torso(y+.041,a,.018-.007*rounded))
				lower.append(torso(edge+.005,a,.024-.008*rounded))
				tip.append(torso(edge,a,.025-.008*rounded))
				tucked.append(torso(edge,a,.003))
			var start:=vertices.size()
			strip([lower,middle,root],SCALE_TILE,false,false,[.94,1.,.42],true)
			# Keep each staggered point at distance. Three triangles span the
			# five silhouette vertices; the domed centre and rolled rim drop out.
			far_indices.append_array(PackedInt32Array([start,start+6,start+1,
				start+1,start+6,start+8, start+1,start+8,start+2]))
			strip([tip,lower],RIM,false,false,[.85,.54],true)
			strip([tucked,tip],SHADE,false,false,[.42,.88],true)

func belt_point(a: float,t: float,off: float) -> Vector3:
	return ellipsoid(a,waist()+.015+off,.204+off,WAIST+t*belt_half(),.004)

func belt_ring(t: float,off: float) -> PackedVector3Array:
	var pts:=PackedVector3Array()
	for i: int in SEGMENTS+1:pts.append(belt_point((float(i)/SEGMENTS-.5)*TAU,t,off))
	return pts

func draw_belt() -> void:
	var h:=belt_half()
	strip([belt_ring(-1.,0.),belt_ring(-.86,.003),belt_ring(0.,.005),belt_ring(.86,.003),belt_ring(1.,0.)],BELT,false,true,[.45,.94,1.,.94,.45])
	for s: int in [-1,1]:
		strip([belt_ring(s*1.09,-.018),belt_ring(s*1.09,-.003),belt_ring(s*.99,.001)],CLOTH,s>0,true,[.41,.84,.99])
		strip([belt_ring(s*.92,.003),belt_ring(s*.84,.005)],RIM,s>0,true,[.88,.62])
	for j: int in range(1,24):
		var a:=j*TAU/24.
		if absf(sin(a))<.32 and cos(a)>0.:continue
		boss(belt_point(a,0.,.007),Vector3(sin(a),0.,cos(a)),.0052)
	var w:=.028+float(d.buckle)*.00043
	var bh:=h+.002+float(d.buckle)*.00012
	var style:=str(d.buckle_style)
	if style!="frame":
		w+=.006
		bh+=.007
	var radii: Array=[]
	for r: Vector3 in [Vector3(w+.003,bh+.003,.210),Vector3(w,bh,.218),Vector3(w-.007,bh-.007,.220),Vector3(w-.010,bh-.010,.212)]:
		var points:=PackedVector3Array()
		for j: int in 17:
			var a:=TAU*j/16.
			var x:=sin(a)
			var y:=cos(a)
			match style:
				"frame":
					x=signf(x)*pow(absf(x),.42)
					y=signf(y)*pow(absf(y),.42)
				"lozenge":
					var scale:=1.19/(absf(x)+absf(y))
					x*=scale;y*=scale
				"rose":
					var scale:=1.+.139*cos(8.*a)
					x*=scale;y*=scale
			points.append(Vector3(x*r.x,WAIST+y*r.y,r.z))
		radii.append(points)
	strip(radii,RIM,true,true,[.44,.95,1.,.55])
	if style!="frame":
		# A solid enamel centre rather than a recoloured frame. Keep the
		# little fasteners near-only; the roundel itself carries the LOD.
		var radius:=minf(bh-.007,w-.007)
		var inset:=PackedVector3Array()
		for j: int in 17:
			var a:=TAU*j/16.
			inset.append(Vector3(radius*.17*sin(a),WAIST+radius*.17*cos(a),.219))
		strip([radii[3],inset],CLOTH,true,true,[.41,1.])
		if style=="rose" or d.mythic:star(Vector3(0,WAIST,.220),Vector3.BACK,radius*.92)
		else:
			boss(Vector3(0,WAIST,.219),Vector3.BACK,radius*.43)
			for j: int in range(0,16,4):
				var mid:=Vector3(0.,WAIST,.215)
				boss(mid.lerp(radii[2][j],.73),Vector3.BACK,.0045)
	elif d.mythic:star(Vector3(0,WAIST,.217),Vector3.BACK,minf(bh*.68,w*.69))
	else:
		var pin: Array=[]
		for k: int in [-1,0,1]:
			var y:=WAIST+.0045*k
			var z:=.223-.003*absf(k)
			pin.append(PackedVector3Array([Vector3(-w-.0007,y,z),Vector3(-w*.1,y,z-.005)]))
		strip(pin,RIM,false,false,[.52,1.,.74],true)
		boss(Vector3(-w*.1,WAIST,.217),Vector3.BACK,.0054)
	# A short leather keeper follows the actual curve, even at maximum
	# buckle width. It is not part of the continuous far silhouette.
	var loop: Array=[]
	var angle:=asin(pow((w+.032)/(waist()+.017),1./.87))
	for t: float in [-1.04,-.83,.83,1.04]:
		var span:=PackedVector3Array()
		for j: int in [-1,0,1]:
			span.append(belt_point(angle+.054*j,t,.014-.003*absf(j)))
		loop.append(span)
	strip(loop,BELT,false,false,[.36,.98,.98,.36],true)

func skirt_point(a: float,t: float,off: float) -> Vector3:
	var h:=float(d.hem_length)*.01
	var length:=.107+.218*h
	var flare:=float(d.hem_flare)*.01
	var spread:=.022+.064*h+.063*flare
	var line:=float(d.hem_curve)*.01-.5
	var y:=WAIST-belt_half()*.57-length*t-line*minf(.122,.82*length)*t*t*cos(2.*a)
	# Shape is independent of the side-to-front contour slider. Keep
	# the waist ring fixed, including during extreme shape combinations.
	match d.hem_shape:
		"pointed":
			y-=.079*t*t*pow(absf(cos(a)),7.)
		"scalloped":
			y-=(.024+.024*cos(8.*a))*t*t
		"rider":
			# High walking vents fore and aft, pendulous at either hip.
			var slit:=pow(absf(cos(a)),22.)
			y+=minf(.109,.39*length)*t*t*slit-.022*t*absf(sin(a))
			off+=.009*t*(1.-slit)
		"pennon":
			# Six leaf-like points alternating with shorter side panels.
			var point:=absf(sin(a*3.))
			y-=.087*t*t*(1.-point)
			off+=.012*t*(1.-point)
		"tabs":
			# Group adjacent columns into wide faces and inset narrow
			# vertical channels; these notches move with the edge strips.
			var notch:=maxf(0.,-cos(8.*a))
			y-=.052*t*(1.-notch)
			off-=.012*t*notch
			a+=.146*sin(8.*a)
	var x:=waist()+.001+spread*pow(maxf(0.,t),.89)
	var z:=.170+(.022+.016*h+.019*flare)*t+.038*h*t*t
	return ellipsoid(a,x+off,z+off,y,.005-.044*t-.017*t*h)

func skirt_ring(t: float,off: float) -> PackedVector3Array:
	var pts:=PackedVector3Array()
	for i: int in SEGMENTS+1:pts.append(skirt_point((float(i)/SEGMENTS-.5)*TAU,t,off))
	return pts

func draw_hem() -> void:
	var count:=int(d.hem_count)
	for i: int in count:
		var step:=1./count
		var lap:=float(d.hem_overlap)*.01
		var start:=maxf(0.,(i-.085-.36*lap)*step)
		var end:=(i+1.)*step
		var offset:=.006+.012*lap
		var p0:=skirt_ring(start,-.004)
		var p1:=skirt_ring(lerpf(start,end,.45),.001)
		var p2:=skirt_ring(lerpf(start,end,.95),offset*.91)
		var p3:=skirt_ring(end,offset)
		var p4:=skirt_ring(end,offset-.012)
		braid_carrier=i==count-1
		strip([p0,p1,p2],HEM,true,true,[.39,.86,1.])
		strip([p2,p3],RIM,true,true,[.70,1.])
		strip([p3,p4],SHADE,true,true,[.91,.54])
		for j: int in range(1,SEGMENTS,3):
			var a:=(float(j)/SEGMENTS-.5)*TAU
			var p:=skirt_point(a,lerpf(start,end,.77),offset*.79)
			boss(p,Vector3(sin(a),.2,cos(a)),.0048)
		if d.mythic and i==count-1:
			for s: int in [-1,1]:
				var p:=skirt_point(.44*s,lerpf(start,end,.52),offset*.57)
				star(p,Vector3(.34*s,.15,1.),minf(.022,.38*(p0[16].y-p3[16].y)))

# Only the centre of the belt is dressed. The side silhouette and the
# chosen hem remain visible; the free lower edge follows the same hip and
# thigh weights as the tassets rather than swinging on a rigid new bone.
func draw_drape() -> void:
	var style:=str(d.drape_style)
	if style=="none":return
	var twin:=style=="twin"
	var panels: Array=[-1,1] if twin else [0]
	var columns:=4 if twin else 8
	var length:=.168+.253*float(d.drape_length)*.01
	var flare:=float(d.hem_flare)*.01
	var full:=float(d.hem_length)*.01
	var hem:=.105+.218*full
	var depth:=(.214+.021*full+.021*flare) if d.hem_count>0 else .192
	for side: int in panels:
		var rows: Array=[]
		for row: int in 7:
			var t:=float(row)/6.
			var pts:=PackedVector3Array()
			for i: int in columns+1:
				var u:=float(i)/columns*2.-1.
				var x:=u*(.031 if twin else .068)*(1.+.129*t)
				x+=side*(.064+.029*t)
				var drop:=t*length
				match style:
					"kite":
						drop+=.073*t*t*t*(1.-absf(u))
						x*=1.-.21*t*t
					"fork":
						drop-=.079*t*t*t*pow(1.-absf(u),4.)
					"twin":
						drop+=.028*t*t*t*(1.-side*u)
					_:
						drop+=.009*t*t*(1.-u*u)
				var y:=WAIST-belt_half()*.70-drop
				var pleat:=.004*cos(u*PI*(1. if twin else 2.))*(.67+.78*t)
				# The first row is tucked just behind the actual belt.
				var z:=lerpf(.193,.219,smoothstep(0.,.034,drop))
				z+=maxf(0.,depth-.215)*smoothstep(0.,hem*.81,drop)
				z-=.018*smoothstep(hem+.072,hem+.248,drop)
				z+=pleat-x*x*.55
				pts.append(Vector3(x,y,z))
			rows.append(pts)
		strip(rows,SASH,true,false,[.42,.84,.93,.95,.93,1.,.75])

func shoulder_point(s: int,a: float,t: float,off: float) -> Vector3:
	var prefix:="left_" if s>0 else "right_"
	var width:=float(d[prefix+"width"])*.01
	var height:=float(d[prefix+"height"])*.01
	var theta:=-.156+(float(d[prefix+"angle"])*.01-.5)*.40
	var curve:=float(d[prefix+"curve"])*.01
	var axial:=Vector3(s*cos(theta),-sin(theta),0.)
	var radial:=Vector3(s*sin(theta),cos(theta),0.)
	var center:=Vector3(s*.212,1.455,-.048)
	var edge:=absf(sin(a*.81))
	var delta:=-.069+(.218+width*.091)*t
	delta-=.025*edge*edge*smoothstep(.04,1.,t)
	var slope:=smoothstep(.0,.44,t)
	var lift:=.083+.033*width+.022*slope
	lift+=.028*curve*sin(PI*t)+.014*width*t*t
	var depth:=lerpf(.153,.107+.025*width,t)+.020*curve*sin(PI*t)
	var peak:=.047*height*(1.-t*.62)
	var vertical:=cos(a)
	var wrap:=sin(a)
	match d[prefix+"shape"]:
		"square":
			# A broad, nearly planar roof and more upright returns.
			vertical=signf(vertical)*pow(absf(vertical),.57)
			wrap=signf(wrap)*pow(absf(wrap),.67)
			delta+=.047*edge*edge*t
			lift+=.011*t
		"leaf":
			# A tapered teardrop, long at its spine and short at the lip.
			delta+=t*(.056*pow(maxf(0.,vertical),5.)-.022*edge)
			depth*=1.-.19*t
			lift+=.014*maxf(0.,vertical)*sin(PI*t)
			# Nested leaf points on the exposed outer edges.
			delta+=t*(.009*cos(9.*a)+.009*maxf(0.,vertical))
			depth+=.008*t*cos(9.*a)
		"mantle":
			# Drape cloth over the shoulder and fuller towards the front
			# and back. The folds are cross-sections, not drawn stripes.
			delta+=t*(.078*edge-.027*maxf(0.,vertical)+.009*cos(10.*a))
			lift+=.009*t*cos(10.*a)-.013*t
			depth+=t*(.025+.013*cos(10.*a))
			peak-=.008*t
		"crested":
			var crest:=pow(maxf(0.,vertical),8.)
			var middle:=sin(t*PI)
			lift+=.078*crest*middle+.030*t*crest
			delta+=.014*t*edge-.035*middle*crest
			# Fluted shoulders narrowing towards the crest.
			var ridge:=cos(11.*a)*t*.79
			delta+=.011*ridge
			depth+=.011*t+.009*ridge
			lift+=.007*ridge
		"gryphon":
			var spine:=pow(maxf(0.,vertical),3.)
			lift+=.040*spine*t+.011*cos(8.*a)*t
			delta+=t*(.017*cos(8.*a)-.035*spine)
			depth+=.015*t
		"wing":
			# Upswept shoulder silhouette using the same joint weights.
			var crest:=pow(maxf(0.,vertical),3.)
			lift+=.079*pow(t,1.55)*crest
			delta+=t*(.012*cos(6.*a)-.077*crest)
			depth+=.012*t
	return center+axial*delta+radial*vertical*(lift+off)+Vector3(0.,peak,wrap*(depth+off))

func shoulder_ring(s: int,t: float,off: float) -> PackedVector3Array:
	var pts:=PackedVector3Array()
	for i: int in FAN+1:
		var a:=(float(i)/FAN-.5)*3.47
		pts.append(shoulder_point(s,a,t,off))
	return pts

func draw_shoulder(s: int) -> void:
	var prefix:="left_" if s>0 else "right_"
	var count:=int(d[prefix+"count"])
	var style:=str(d[prefix+"shape"])
	var lap:=float(d[prefix+"overlap"])*.01
	var first:=1. if count==1 else .35+.65/count
	var step:=(1.-first)/maxi(1,count-1)
	var flip:=s<0
	for i: int in count:
		var start:=0. if i==0 else first+step*(i-1.-.05-.44*lap)
		var end:=first+i*step
		var offset:=.008+.017*lap
		var base:=shoulder_ring(s,start,-.005)
		var yoke:=shoulder_ring(s,lerpf(start,end,.17),-.002)
		var inner:=shoulder_ring(s,lerpf(start,end,.34),.001)
		var outer:=shoulder_ring(s,lerpf(start,end,.64),offset*.59)
		var margin:=shoulder_ring(s,lerpf(start,end,.959),offset)
		var tip:=shoulder_ring(s,end,offset+.003)
		var lip:=shoulder_ring(s,end,offset-.011)
		braid_carrier=i==0
		strip([base,yoke,inner,outer,margin],MANTLE if style=="mantle" else SHOULDER,flip,false,[.42,.73,.92,1.,.94])
		strip([margin,tip],RIM,flip,false,[.71,1.])
		strip([tip,lip],SHADE,flip,false,[.94,.52])
		for side: int in [0,FAN]:
			var contour:=PackedVector3Array()
			var trim:=PackedVector3Array()
			var key:=1 if side==0 else FAN-1
			for r: PackedVector3Array in [base,yoke,inner,outer,margin,tip]:
				contour.append(r[side])
				trim.append(r[side].lerp(r[key],.155)+Vector3(0.,0.,-.001 if side==0 else .001))
			strip([contour,trim],RIM,flip!=(side==0),false,[.42,1.],true)
		for j: int in [1,4,7,10,13]:
			var p:=outer[j]
			var n:=(outer[j+1]-outer[j-1]).cross(margin[j]-outer[j]).normalized()*s
			boss(p-n*.0006,n,.0058)
		if d.mythic and i==0:
			for side: int in [-1,1]:
				var j:=FAN/2+side*5
				var p:=inner[j].lerp(outer[j],.43)
				var n:=(outer[j+1]-outer[j-1]).cross(outer[j]-inner[j]).normalized()*s
				star(p+n*.0009,n,.025)
		if style=="gryphon" and i==0:draw_feathers(s,margin)

func draw_feathers(s: int,margin: PackedVector3Array) -> void:
	# Each foot meets an actual vertex retained by both LODs. A single
	# set of weights per vane keeps the whole folded sheet on that vertex.
	var side:="left_" if s>0 else "right_"
	var span:=.87+.0026*float(d[side+"width"])
	var height:=.83+.0032*float(d[side+"height"])
	for blade: int in 3:
		var root:=margin[10-2*blade]
		feather_anchor=absf(root.x)
		var rise:=(.068+.020*blade)*height
		var reach:=(.071-.013*blade)*span
		var axis:=Vector3(-s*rise,reach,.012-.021*blade)*10.
		var crossbar:=Vector3(s*reach,rise,.011).normalized()
		var rows: Array=[]
		for j: int in 5:
			var barbs:=PackedVector3Array()
			for col: int in 3:
				var k:=j*9+col*3
				var p:=Vector3(Inlays.VANE_XYZ[k],Inlays.VANE_XYZ[k+1],Inlays.VANE_XYZ[k+2])*.00001
				barbs.append(root+crossbar*p.x+axis*p.y+Vector3.BACK*p.z)
			rows.append(barbs)
		var start:=vertices.size()
		strip(rows,SIGIL,s<0,false,[.42,.85,1.,.98,.83],true)
		# Do not decimate away the centre vertex at the root or tip.
		for index: int in ([1,6,7, 1,7,8, 6,13,7, 7,13,8] if s<0 else [1,7,6, 1,8,7, 6,7,13, 7,8,13]):
			far_indices.append(start+index)
	feather_anchor=0.
