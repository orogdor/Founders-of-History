extends RefCounted
## Period wall construction with real openings. A wall runs from a to b; `out`
## points to the open air. All sizes are metres.
const Mesh_=preload("res://scripts/heritage_mesh.gd")
const Materials=preload("res://scripts/heritage_materials.gd")
const Stones=preload("res://scripts/heritage_stones.gd")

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
	"romanplaster":{"outer":"limewash","inner":"limewash","thick":.44,"frame":"none","socle":.34,"base":"ashlar","dado":true},
	"romanbrick":{"outer":"romanbrick","inner":"limewash","thick":.50,"frame":"none","socle":.34,"base":"ashlar","quoins":"romanbrick"},
	"romanstone":{"outer":"rubble","inner":"limewash","thick":.54,"frame":"none","quoins":"romanbrick","bands":"romanbrick"},
	"craticium":{"outer":"limewash","inner":"limewash","thick":.20,"frame":"grid","socle":.55,"base":"rubble","bay":1.15},
	"ashlar":{"outer":"ashlar","inner":"limewash","thick":.62,"frame":"none","quoins":"ashlar","plinth":true},
	"rubble":{"outer":"rubble","inner":"limewash","thick":.60,"frame":"none","quoins":"ashlar","plinth":true},
	"brick":{"outer":"brick","inner":"limewash","thick":.42,"frame":"none","quoins":"ashlar","socle":.34,"base":"ashlar"},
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
var joint:=0

const IRON:=Color("4a4644")
## Facings spread by hand: their face is never a true plane.
const SOFT:=["daub","limewash","mudplaster","claydeck","mudbrick"]
## How far a footing stands out in front of its wall.
const PROUD:=.045
## Sections of the strip in which one covering runs out over another: height above the border
## and distance in front of the wall. They match the reach of the same seam in
## heritage_materials.gd; the last row meets the wall or slips under a timber.
const SECTIONS:={
	"coat":[[-.22,.045],[-.06,.048],[.03,.037],[.12,.015],[.25,0.]],
	"fine":[[-.16,.045],[-.03,.047],[.02,.036],[.08,.013],[.18,0.]],
	"bed":[[-.10,.045],[-.014,.048],[.020,.032],[.055,.008],[.105,-.040]],
	"sill":[[-.10,.045],[-.014,.048],[.006,.060]],
	"haunch":[[-.10,.085],[-.014,.088],[.020,.066],[.060,.014],[.11,-.045]],
	"skirt":[[-.34,-.02],[-.09,-.018],[.02,.002],[.10,.004],[.26,0.]],
	"cove":[[-.05,.045],[.005,.034],[.05,.012],[.13,-.004]],
}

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
		var above:=w.low
		var tone:=infill if k.outer in ["limewash","daub","mudplaster","brick"] else timber if k.outer=="boards" else stone if k.outer in ["ashlar","rubble","fieldstone"] else Color.WHITE
		var facing:=paint.lerp(Color.WHITE,.08) if k.get("dado",false) and w.ground else tone
		if w.ground and k.has("socle"):
			base=w.low+minf(k.socle,w.top-w.low)
			above=footing(w,k,half,recess,facing)
			m.group=name
		elif w.ground and k.get("plinth",false):
			ledge_band(w,w.low,w.low+.34,half,half+.07)
		if k.has("skirt") and w.ground:
			var rows:Array=SECTIONS.skirt
			var mid:=minf(base+.95,w.top)
			if w.top-base>.95:mid=minf(mid,w.top-rows[-1][0]-.06)
			if w.top-mid>rows[-1][0]+.05:
				var mat:=Materials.seam(str(k.skirt),str(k.outer),"skirt")
				panel(w,base,mid+rows[0][0],half-.02,str(k.skirt),timber.lightened(.12),true)
				strip(w,mid,rows,half,mat,timber.lightened(.12),tone,str(k.skirt),str(k.outer))
				panel(w,mid+rows[-1][0],w.top,half,str(k.outer),tone,true)
			else:
				panel(w,base,mid,half-.02,str(k.skirt),timber.lightened(.12),true)
				panel(w,mid,w.top,half,str(k.outer),tone,true)
		elif k.get("dado",false) and w.ground:
			var mid:=minf(w.low+1.28,w.top)
			panel(w,above,mid,half,str(k.outer),facing,true)
			panel(w,mid,w.top,half,str(k.outer),tone,true)
			trim(w,mid-.03,mid+.03,half,.012,"paint",Color("e8d9b0"))
		else:panel(w,maxf(base,above),w.top,half-recess,str(k.outer),tone,true)
		panel(w,base,w.top+w.closer,-half,str(k.inner),infill.lerp(Color.WHITE,.3),false)
		reveals(w,base,w.top,half-recess,-half,str(k.inner) if k.outer=="boards" else str(k.outer),tone)
		# A clay floor is drawn up against the walls by hand.
		if w.ground and age<2 and k.inner in SOFT and w.length()>.5:
			m.indoors=true
			var pale:=infill.lerp(Color.WHITE,.3)*.86
			strip(w,w.low+.045,SECTIONS.cove,half,Materials.seam("claydeck",str(k.inner),"cove"),Color("cdb698"),pale,"claydeck",str(k.inner),true)
			m.indoors=false
		if not w.plain:
			match k.frame:
				"posts":posts(w,half,k)
				"palisade":palisade(w,half)
				"staves","studs":studs(w,half,k)
				"lacing":lacing(w,half)
				"boxframe","closestud","grid":framing(w,half-recess,k,base)
			if k.has("quoins"):quoins(w,half,str(k.quoins))
			surface_detail(w,half,recess,maxf(base,above),k)
			if k.has("bands") and w.top-w.low>1.6:
				var y:=w.low+1.
				while y<w.top-.5:
					trim(w,y,y+.16,half,.012,str(k.bands),Color.WHITE)
					y+=1.1
	for o:Dictionary in w.openings:opening(w,o,half)

## Stones of the footing and what comes down over them. Returns where the wall proper begins.
func footing(w:Wall,k:Dictionary,half:float,recess:float,tone:Color)->float:
	var line:=w.low+minf(k.socle,w.top-w.low)
	var base:=str(k.base)
	var kind:=seam_kind(k)
	m.group="footing"
	panel(w,w.low,line,-half,str(k.inner),infill.lerp(Color.WHITE,.3),false)
	var upper:=str(k.outer) if kind in ["coat","fine"] else "mudplaster" if k.outer=="boards" or age<2 else "limewash"
	masonry(w,base,line,half,kind,upper,tone if kind in ["coat","fine"] else bedding(base),-half)
	return line+(SECTIONS[kind][-1][0] if kind in ["coat","fine"] else 0.)

## The outer face of a footing: its courses, the stones in front of them and the strip that
## ends them. `back` is the depth to which the jambs of a doorway are faced.
func masonry(w:Wall,base:String,line:float,half:float,kind:String,upper:String,tint:Color,back:float)->void:
	w_key=w.a.x*1.7+w.a.y*2.9+w.low
	var rows:Array=SECTIONS[kind]
	var face:float=half+float(rows[0][1])
	m.group="footing"
	var ends:=w.ends.duplicate()
	# Every section is mitred at its own depth, so that corners close.
	for end in 2:w.ends[end*2]*=face/half
	panel(w,w.low,line+rows[0][0],face,base,stone,true)
	reveals(w,w.low,line,face,back,base,stone)
	# Level bed on which the wall is raised; the finished wall hides it.
	if back<0.:ledge(w,line+rows[0][0],face,back,stone,base)
	var spans:=runs(w,w.low,line-.12)
	w.ends=ends
	# Mortar under a sill belongs to the footing; plaster comes with the wall.
	m.group="walls" if kind in ["coat","fine"] else "footing"
	var seam:="bed" if kind=="sill" else kind
	# Mortar is smeared up over the first course; where a sill lies on it nobody sees that.
	strip(w,line,rows,half,Materials.seam(base,upper,seam),stone,tint,base,upper,false,2.8 if kind in ["bed","haunch"] else 1.)
	if not w.plain:
		m.group="stones"
		var along:=w.at(1.,0.)-w.at(0.,0.)
		var pose:=m.pose*Transform3D(Basis(along,Vector3.UP,Vector3(w.out.x,0,w.out.y)),w.at(0.,0.,face))
		var solid:=Materials.seam(base,upper,seam,true)
		var limit:=func(s:float)->float:return line-(.11 if base=="ashlar" else .045)+(.05 if kind=="coat" else .02)*sin(s*3.3+w_key)*cos(s*1.7-w_key*2.)
		Stones.lay(m.batch(solid),base,pose,w.a.x*.7+w.a.y*.9,spans,w.low-.10,limit,INF if kind=="coat" else line+.012 if kind=="fine" else line+.004,stone,Vector2(line,Mesh_.packed(tint)))

static func seam_kind(k:Dictionary)->String:
	if k.outer in SOFT and k.frame=="none":return "coat" if k.base!="ashlar" else "fine"
	return "sill" if k.frame in ["studs","staves"] else "bed"

## Mortar or clay in which a sill beam or the first course of bricks lies.
func bedding(base:String)->Color:
	if age<2 or base=="fieldstone":return Color(.62,.53,.42)*stone.lerp(Color.WHITE,.5)
	return Color(.70,.64,.53)*stone.lerp(Color.WHITE,.5)

## A band of wall in which the upper covering runs out over the lower one. The border itself is
## drawn by the shader; the strip bends from the face of one to the face of the other. A strip
## that wanders dips behind the wall at its upper end, higher here and lower there.
func strip(w:Wall,line:float,rows:Array,half:float,mat:String,low:Color,high:Color,lower:String,upper:String,inside:=false,wander:=1.)->void:
	m.line=Vector2(line,Mesh_.packed(high))
	var u:=w.a.x*.7+w.a.y*.9
	var hand:=-1. if inside else 1.
	var out:=Vector3(w.out.x,0,w.out.y)*hand
	var e0:float=w.ends[1 if inside else 0]
	var e1:float=w.ends[3 if inside else 2]
	var y0:float=line+rows[0][0]
	var y1:float=line+rows[-1][0]
	var axis:=(w.b-w.a).normalized()
	for run:Array in runs(w,y0+.004,y1-.004,0.,not inside):
		var first:bool=run[0]<-e0+.002
		var last:bool=run[1]>w.length()+e1-.002
		var n:=maxi(1,ceili((run[1]-run[0])/(.62 if wander<=1. else .17)))
		var grid:=[]
		for r in rows.size():
			var d:float=rows[r][1]
			var s0:float=-e0*(half+d)/half if first else run[0]
			var s1:float=w.length()+e1*(half+d)/half if last else run[1]
			var normal:=out
			if r>0 and r<rows.size()-1:normal=(out-Vector3.UP*(float(rows[r+1][1])-float(rows[r-1][1]))/(float(rows[r+1][0])-float(rows[r-1][0]))).normalized()
			var row:=[]
			for i in n+1:
				var s:=lerpf(s0,s1,float(i)/n)
				var wave:=0.
				if i>0 and i<n and r>0:
					if wander>1.:wave=sin(s*4.1+w_key*3.)+.6*sin(s*9.7+w_key)+.5*sin(s*21.+w_key*2.)
					elif r<rows.size()-1:wave=sin(s*4.1+w_key*3.)+.6*sin(s*9.7+r*1.9+w_key)
				var y:float=line+rows[r][0]+wave*.006*(wander if r>1 else 1.)
				row.append([w.at(s,y,(half+d+wave*.003)*hand),normal,Vector2(u+s,-y)])
			grid.append(row)
		for r in rows.size()-1:
			for i in n:
				var c:=[grid[r][i],grid[r][i+1],grid[r+1][i+1],grid[r+1][i]]
				if (Vector3(c[1][0])-c[0][0]).cross(Vector3(c[2][0])-c[0][0]).dot(out)<0.:c.reverse()
				m.face(PackedVector3Array([c[0][0],c[1][0],c[2][0],c[3][0]]),PackedVector2Array([c[0][2],c[1][2],c[2][2],c[3][2]]),mat,low,PackedVector3Array([c[0][1],c[1][1],c[2][1],c[3][1]]))
		# The thickness of the coat shows at a jamb.
		for end in 2:
			if [first,last][end] or inside:continue
			var s:float=run[end]
			for r in rows.size()-1:
				var a:Vector3=grid[r][0 if end==0 else n][0]
				var b:Vector3=grid[r+1][0 if end==0 else n][0]
				var y:float=line+rows[r][0]
				var top:float=line+rows[r+1][0]
				flat([w.at(s,y,half-.03),a,b,w.at(s,top,half-.03)],[Vector2(0,-y),Vector2(.07,-y),Vector2(.07,-top),Vector2(0,-top)],Vector3(axis.x,0,axis.y)*(-1. if end==0 else 1.),lower if y<line else upper,(low if y<line else high).darkened(.12))
	# Below a window that reaches into the strip the border stays plain.
	for o:Dictionary in w.openings if not inside else []:
		if o.sill<=y0+.004 or o.sill>=y1-.004:continue
		rect(w,o.from,o.to,y0,minf(line,o.sill),half+float(rows[0][1]),lower,low,true)
		if o.sill>line:rect(w,o.from,o.to,line,o.sill,half,upper,high,true)

func roll(i:int)->float:
	return fposmod(sin(float(i)*78.233+float(seed_)*12.9898+w_key*3.17)*43758.5453,1.)

var w_key:=0.

func clear_of(w:Wall,s:float,y:float,pad:float)->bool:
	if s<pad-w.ends[0] or s>w.length()+w.ends[2]-pad:return false
	return not w.openings.any(func(o):return s>o.from-pad-.12 and s<o.to+pad+.12 and y>o.sill-pad-.12 and y<o.head+pad+.12)

## What a camera a few steps away should find on the face of a wall.
func surface_detail(w:Wall,half:float,recess:float,base:float,k:Dictionary)->void:
	w_key=w.a.x*1.7+w.a.y*2.9+w.low
	var out:=Vector3(w.out.x,0,w.out.y)
	var outer:String=k.outer
	var length:=w.length()
	if outer in ["rubble","fieldstone"]:
		pebbles(w,base,w.top,half,outer,5.4)
	if w.ground:
		# Loose stones and earth-fast boulders along the foot.
		if k.frame!="logs" or age<4:
			var n:=int(length/.34)
			for i in n:
				var s:=lerpf(.1,length-.1,(i+.2+.6*roll(i+40))/maxf(1.,n))
				if roll(i+90)<.30 or w.openings.any(func(o):return o.type=="door" and s>o.from-.3 and s<o.to+.3):continue
				var size:=lerpf(.32,1.05,roll(i+140)*roll(i+141))
				m.place("foot",Mesh_.seat(w.at(s,w.low-.02,half+(.05 if k.has("socle") else .0)),out,Vector3.UP,Vector3(size,size*.8,size*.75),roll(i+7)*.6-.3),stone*lerpf(.78,1.02,roll(i+60)))
	if k.has("anchor") or (age==3 and outer in ["brick","limewash"] and k.frame=="none" and not w.ground):
		var n:=int(length/2.7)
		for i in n:
			var s:=length*(i+.5)/n
			if clear_of(w,s,w.low+.12,.2):m.place("anchor",Mesh_.seat(w.at(s,w.low+.12,half),out),IRON)
	if outer in ["limewash","daub","mudplaster"] and k.frame in ["none","posts","lacing"]:
		var under:String={"daub":"wattle","mudplaster":"mudbrick"}.get(outer,"mudbrick" if age==1 else "romanbrick" if age==2 else "rubble")
		for i in int(length*(w.top-base)/6.+roll(1)*1.6):
			var s:=length*(.12+.76*roll(i+11))
			var from:=maxf(base,base+1.05 if k.has("skirt") and w.ground else base)
			if w.top-from<.95:continue
			var y:=lerpf(from+.35,w.top-.45,pow(roll(i+23),1.6))
			var size:=lerpf(.16,.44,roll(i+31))
			# A painted dado keeps its ruled border.
			if k.get("dado",false) and w.ground and absf(y-w.low-1.28)<size*1.5:continue
			if clear_of(w,s,y,size*1.7+.08):chip(w,s,y,size,half-recess,under,w.low if base-w.low<.02 else base)

func pebbles(w:Wall,y0:float,y1:float,depth:float,mat:String,density:float)->void:
	var out:=Vector3(w.out.x,0,w.out.y)
	var names:=["stone_a","stone_b","stone_c"] if mat=="rubble" else ["block_a","block_b","block_c"]
	var count:=int(w.length()*(y1-y0)*density)
	var pal:=[Color(1.02,.98,.90),Color(.86,.85,.84),Color(1.1,1.04,.94),Color(.92,.86,.78)]
	for i in count:
		var s:=w.length()*roll(i*3+200)
		var y:=lerpf(y0+.06,maxf(y0+.07,y1-.10),roll(i*3+201))
		if not clear_of(w,s,y,.10) or (w.corner[0] and s<.5) or (w.corner[1] and s>w.length()-.5):continue
		var size:=lerpf(.62,1.12,roll(i*3+202))
		m.place(names[i%3],Mesh_.seat(w.at(s,y,depth-.012),out,Vector3.UP,Vector3(size,size,size*.8),roll(i+500)*.5-.25),stone*pal[int(roll(i+320)*3.99)])

## Plaster that has come away and shows the wall beneath. The rim is drawn by the shader, as
## where the coat ends above the footing; the patch follows the face it lies on.
func chip(w:Wall,s:float,y:float,size:float,depth:float,under:String,from:float)->void:
	var stage:=m.group
	m.group="near"
	var plaster:String=profile(w).outer
	var mat:=Materials.seam(under,plaster,"patch")
	var u:=w.a.x*.7+w.a.y*.9
	var out:=Vector3(w.out.x,0,w.out.y)
	var key:=int(s*97.)
	var n:=16
	var rings:=[0.,.42,.74,1.,1.28,1.62]
	var along:=w.at(1.,0.)-w.at(0.,0.)
	var soft:=str(profile(w).frame) in ["none","posts","lacing","palisade"]
	var grid:=[]
	for ring:float in rings:
		var row:=[]
		for i in n:
			var a:=TAU*i/n
			var r:=size*(.70+.30*sin(a*2.+key)+.16*sin(a*3.+key*1.7)+.10*sin(a*5.+key*.6))
			var x:=s+cos(a)*r*ring*1.2;var h:=y+sin(a)*r*ring
			var back:=0.;var normal:=out
			if soft:
				back=swell(w,x,h,from)
				normal=(out-along*(swell(w,x+.06,h,from)-swell(w,x-.06,h,from))/.12*1.9-Vector3.UP*(swell(w,x,h+.06,from)-swell(w,x,h-.06,from))/.12*1.9).normalized()
			row.append([w.at(x,h,depth+back+(.006 if ring<1.6 else -.02)),Vector2(u+x,-h),(ring-1.)*r,normal])
		grid.append(row)
	# As light as the wall around it: see spread().
	var coat:=paint.lerp(Color.WHITE,.08) if profile(w).get("dado",false) and w.ground and y<w.low+1.28 else infill
	var tone_:=coat*lerpf(.70,1.,clampf(y/.7,0.,1.))*(1.+(swell(w,s,y,from)*1.6 if soft else 0.))
	m.line=Vector2(0.,Mesh_.packed(tone_))
	for k in rings.size()-1:
		for i in n:
			var j:=(i+1)%n
			var c:=[grid[k][i],grid[k+1][i],grid[k+1][j],grid[k][j]]
			if (Vector3(c[1][0])-c[0][0]).cross(Vector3(c[2][0])-c[0][0]).dot(out)+(Vector3(c[2][0])-c[0][0]).cross(Vector3(c[3][0])-c[0][0]).dot(out)<0.:c.reverse()
			var pts:=PackedVector3Array();var uv:=PackedVector2Array();var rise:=PackedFloat32Array();var ways:=PackedVector3Array()
			for q:Array in c:pts.append(q[0]);uv.append(q[1]);rise.append(q[2]);ways.append(q[3])
			m.rises=rise
			m.face(pts,uv,mat,Color(.88,.84,.80),ways)
	m.rises=PackedFloat32Array()
	m.group=stage

## Old ivy climbing from the foot of a wall.
func ivy(w:Wall,at:float,reach:float,count:int)->void:
	w_key=w.a.x+w.a.y*3.
	var half:float=profile(w).thick*.5
	var out:=Vector3(w.out.x,0,w.out.y)
	for i in count:
		var h:=pow(roll(i*5+900),1.25)*reach
		var s:=at+(roll(i*5+901)+roll(i*5+902)-1.)*(.35+h*.42)+sin(h*2.1+seed_)*.25
		if h>w.top-.12 or not clear_of(w,s,h,.02):continue
		var size:=lerpf(.8,1.5,roll(i*5+903))
		m.place("ivy_a" if i%2==0 else "ivy_b",Mesh_.seat(w.at(s,h+.06,half+.012),out,Vector3.UP,Vector3.ONE*size,(roll(i*5+904)-.5)*2.4),[Color("4c6a2c"),Color("5d7a34"),Color("3f5a28"),Color("708540"),Color("7d6a34")][int(roll(i+77)*4.6)])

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
		m.indoors=not outside
		for band:Array in bands:rect(w,s0,s1,band[0],band[1],depth,mat,color,outside)
		if not arch.is_empty():spandrels(w,arch,y0,y1,depth,mat,color,outside)
		m.indoors=false

## How far a hand-spread face lies behind its plane. Quiet at ends and openings, so that
## frames, corners and neighbouring panels still meet.
func swell(w:Wall,s:float,y:float,y0:float)->float:
	var calm:=smoothstep(0.,.30,s+w.ends[0])*smoothstep(0.,.30,w.length()+w.ends[2]-s)*smoothstep(0.,.22,y-y0)*smoothstep(0.,.25,w.top-y)
	for o:Dictionary in w.openings:
		calm*=smoothstep(0.,.24,absf(s-o.from))*smoothstep(0.,.24,absf(s-o.to))
		if s>o.from and s<o.to:calm*=smoothstep(0.,.2,absf(y-o.sill))*smoothstep(0.,.2,absf(y-o.head))
	var k:=w.a.x*1.7+w.a.y*2.9+seed_
	var wave:=sin(s*1.9+k)*sin(y*1.6+k*.7)+.55*sin(s*4.3+y*2.2+k*1.9)+.35*sin(s*7.1-y*6.3+k)
	return -(.016+.0085*wave)*calm

func spread(w:Wall,s0:float,s1:float,y0:float,y1:float,depth:float,mat:String,color:Color)->void:
	var nx:=maxi(1,ceili((s1-s0)/.40));var ny:=maxi(1,ceili((y1-y0)/.36))
	var u:=w.a.x*.7+w.a.y*.9
	var out:=Vector3(w.out.x,0,w.out.y)
	var along:=(w.at(1.,0.)-w.at(0.,0.))
	var foot:=w.low if y0-w.low<.02 else y0
	var rows:=[]
	for j in ny+1:
		var row:=[]
		for i in nx+1:
			var s:=lerpf(s0,s1,float(i)/nx);var y:=lerpf(y0,y1,float(j)/ny)
			var d:=swell(w,s,y,foot)
			var ds:=(swell(w,s+.06,y,foot)-swell(w,s-.06,y,foot))/.12
			var dy:=(swell(w,s,y+.06,foot)-swell(w,s,y-.06,foot))/.12
			var tone_:=color*lerpf(.70,1.,clampf(y/.7,0.,1.))*(1.+d*1.6)
			tone_.a=1.
			row.append([w.at(s,y,depth+d),(out-along*ds*1.9-Vector3.UP*dy*1.9).normalized(),Vector2(u+s,-y),tone_])
		rows.append(row)
	for j in ny:
		for i in nx:
			var c:=[rows[j][i],rows[j][i+1],rows[j+1][i+1],rows[j+1][i]]
			if (Vector3(c[1][0])-c[0][0]).cross(Vector3(c[2][0])-c[0][0]).dot(out)<0.:c.reverse()
			m.face(PackedVector3Array([c[0][0],c[1][0],c[2][0],c[3][0]]),PackedVector2Array([c[0][2],c[1][2],c[2][2],c[3][2]]),mat,Color.WHITE,PackedVector3Array([c[0][1],c[1][1],c[2][1],c[3][1]]),PackedColorArray([c[0][3],c[1][3],c[2][3],c[3][3]]))

func rect(w:Wall,s0:float,s1:float,y0:float,y1:float,depth:float,mat:String,color:Color,outside:bool)->void:
	if outside and mat in SOFT and not w.plain and w.length()>1. and str(profile(w).frame) in ["none","posts","lacing","palisade"]:
		spread(w,s0,s1,y0,y1,depth,mat,color)
		return
	var a:=w.at(s0,y0,depth)
	var b:=w.at(s1,y0,depth)
	var c:=w.at(s1,y1,depth)
	var d:=w.at(s0,y1,depth)
	var u:=w.a.x*.7+w.a.y*.9
	var uv:=PackedVector2Array([Vector2(u+s0,-y0),Vector2(u+s1,-y0),Vector2(u+s1,-y1),Vector2(u+s0,-y1)])
	# Splashed earth at the foot and soft shade beneath the eaves.
	var low:=color*(lerpf(.70,1.,clampf((y0-0.)/.7,0.,1.)) if outside else lerpf(.86,.94,clampf((y0-w.low)/1.6,0.,1.)))
	var high:=color*(lerpf(.70,1.,clampf((y1-0.)/.7,0.,1.)) if outside else lerpf(.86,.94,clampf((y1-w.low)/1.6,0.,1.)))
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
	for i in 21:
		var t:=float(i)/20.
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

## The wall plate stops at a doorway that rises into the gable.
func plates(w:Wall,from:float,to:float)->Array:
	var spans:=[[from,to]]
	for o:Dictionary in w.openings:
		if o.type!="door" or o.head<w.top+.01:continue
		var last:Array=spans.pop_back()
		if o.from>last[0]:spans.append([last[0],o.from])
		if o.to<last[1]:spans.append([o.to,last[1]])
	return spans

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
	var out:=Vector3(w.out.x,0,w.out.y)
	var from:=w.at(s0,y0,depth-.02)
	var to:=w.at(s1,y1,depth-.02)
	joint+=1
	m.hewn(from,to,out,width,proud+.02,color,.011,ends,joint)
	# Draw-bored pegs through both tenons.
	var span:=from.distance_to(to)
	if span<.45:return
	var axis:=(to-from)/span
	for end in 2:
		var p:=(from+axis*.075 if end==0 else to-axis*.075)+out*(proud+.018)
		m.place("peg",Mesh_.seat(p+axis.cross(out)*width*.16*(1. if joint%2==0 else -1.),out,Vector3.UP,Vector3.ONE,joint*.7),color.lightened(.12))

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
		m.pole(w.at(s,w.low-.05,half-.02),w.at(s,w.top,half-.02),.085,.075,"timber",tone(i),10,false)
		if age<2:m.place("lash",Mesh_.seat(w.at(s,w.top-.10,half-.02),Vector3(w.out.x,0,w.out.y),Vector3.UP,Vector3.ONE,.12*sin(i*2.1)),Color(1.05,.98,.84))
	for s:Array in plates(w,-w.ends[0]-.12,w.length()+w.ends[2]+.12):m.pole(w.at(s[0],w.top-.05,half-.03),w.at(s[1],w.top-.05,half-.03),.09,.08,"timber",timber,10)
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
			m.pole(w.at(x,w.low-.05,half-.045),w.at(x,top,half-.045),.128,.112,"timber",tone(i),9,false)
			if j%5==2:m.place("lash",Mesh_.seat(w.at(x,w.top-.09,half-.045),Vector3(w.out.x,0,w.out.y),Vector3.UP,Vector3(1.3,1.,1.3)),Color(1.05,.98,.84))
	m.group="frame"
	for s:Array in plates(w,-w.ends[0]-.15,w.length()+w.ends[2]+.15):m.pole(w.at(s[0],w.top-.04,half),w.at(s[1],w.top-.04,half),.10,.09,"timber",timber,10)
	m.group=stage

func studs(w:Wall,half:float,k:Dictionary)->void:
	var stage:=m.group
	m.group="frame"
	var foot:float=w.low+(float(k.get("socle",0.)) if w.ground else 0.)
	var n:=maxi(1,roundi(w.length()/float(k.bay)))
	for i in n+1:
		var s:=w.length()*i/n
		if (i==0 and not w.corner[0]) or (i==n and not w.corner[1]):continue
		if w.openings.any(func(o):return s>o.from-.12 and s<o.to+.12 and o.sill<w.top-.3):continue
		if k.frame=="staves":m.pole(w.at(s,foot,half),w.at(s,w.top,half),.13,.12,"timber",tone(i),8,false)
		else:bar(w,s,foot,s,w.top,.17,half,.05,tone(i))
	for y:float in [foot+.095,w.top-.09]:
		for s:Array in runs(w,y-.1,y+.1):bar(w,s[0]-.04,y,s[1]+.04,y,.19,half,.06,tone(int(y*9.)))
	m.group=stage

## Cretan masonry: horizontal timbers in the wall and round joists above.
func lacing(w:Wall,half:float)->void:
	var stage:=m.group
	var red:=paint
	# The lowest timber lies on the stones of the footing.
	for y:float in [w.low+(.665 if w.ground else .06),w.top-.62]:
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
					curve(w,x0,w.top-.35,x0+sgn*reach,rail+.04,depth,proud-.01,tone(i),.10)
					curve(w,x0,rail-.35,x0+sgn*reach,base+.10,depth,proud-.01,tone(i+2),.10)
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
			m.pole(w.at(a,y),w.at(b,y),r*(1.03 if i%2==0 else .96),r*(.96 if i%2==0 else 1.03),"timber",tone(i)*Color(1.12,1.07,1.),12)
			# Moss and clay stopped into the joint below each log.
			if y>w.low+rise:
				for face_:float in [half*.62,-half*.62]:m.pole(w.at(maxf(s[0],0.),y-rise*.5,face_),w.at(minf(s[1],w.length()),y-rise*.5,face_),.030,.030,"turf",Color(.72,.70,.52),5,false)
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
			for s:Array in plates(w,from,to):bar(w,s[0],w.top+.09,s[1],w.top+.09,.19,depth,.06,tone(3))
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
			for s:Array in plates(w,from,to):bar(w,s[0],w.top+.06,s[1],w.top+.06,.18,depth,.05,tone(3))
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
	m.box(w.at((o.from+o.to)*.5,o.sill+.02,half*.5),Vector3(width+.1 if absf(w.out.y)>.5 else half*2.+.3,.07,half*2.+.3 if absf(w.out.y)>.5 else width+.1),"ashlar" if age>1 else "fieldstone",stone.darkened(.30))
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
	# Ledges and a brace hold the boards together on the inner side.
	var iron:=age>=2
	for y:float in [low+.28,low+(top-low)*.52,top-.28]:
		var middle:=y>low+.4 and y<top-.4
		m.hewn(start-face_*.028+Vector3.UP*y+axis*.03,start-face_*.028+Vector3.UP*y+axis*(width-.04),-face_,.13,.030,timber.darkened(.06))
		if not iron:m.hewn(start+face_*.028+Vector3.UP*y+axis*.03,start+face_*.028+Vector3.UP*y+axis*(width-.04),face_,.12,.026,timber.darkened(.04))
		elif not middle:
			var at:=start+face_*.028+Vector3.UP*y
			var pose_:=Mesh_.seat(at,face_)
			pose_.basis=Basis(axis*width*.84,Vector3.UP*(1. if axis.cross(Vector3.UP).dot(face_)>0. else -1.)*1.25,face_*1.2)
			m.place("hinge",pose_,IRON)
		var n:=maxi(3,roundi(width/.17))
		for i in n:
			var x:=lerpf(.09,width-.08,float(i)/(n-1))
			if iron and (middle or style=="double"):m.place("stud",Mesh_.seat(start+face_*.028+axis*x+Vector3.UP*(y+(.0 if middle else .11)),face_),IRON)
			m.place("nail",Mesh_.seat(start-face_*.058+axis*x+Vector3.UP*(y+.03*(i%2*2-1)),-face_,Vector3.UP,Vector3.ONE,i*.6),IRON if iron else timber.darkened(.3))
	m.hewn(start-face_*.028+axis*.10+Vector3.UP*(low+.36),start-face_*.028+axis*(width-.12)+Vector3.UP*(low+(top-low)*.52-.07),-face_,.11,.026,timber.darkened(.1))
	if iron:
		var ring:=start+axis*(width-.14)+Vector3.UP*(low+1.06)
		m.place("ring",Mesh_.seat(ring+face_*.029,face_),IRON)
		m.place("latch",Mesh_.seat(ring-Vector3.UP*.17+axis*.03+face_*.029,face_),IRON)
	else:m.pole(start+axis*(width-.12)+face_*.03+Vector3.UP*(low+1.),start+axis*(width-.12)+face_*.11+Vector3.UP*(low+1.),.016,.022,"timber",timber,7)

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
		var out:=(Vector3(w.out.x,0,w.out.y)-(b-a).normalized()*.05).normalized()
		if age>=2:
			var pose_:=Mesh_.seat(a+Vector3.UP*(y-low)+out*.024,out)
			var along:=(b-a).normalized()
			pose_.basis=Basis(along*width*.80,Vector3.UP*(1. if along.cross(Vector3.UP).dot(out)>0. else -1.)*.82,out*.8)
			m.place("hinge",pose_,IRON)
		for t:float in [.16,.5,.84]:m.place("nail",Mesh_.seat(a.lerp(b,t)+Vector3.UP*(y-low+.05)+out*.012,out),IRON)

var shutter_paint:=Color.WHITE
var wares:=""
