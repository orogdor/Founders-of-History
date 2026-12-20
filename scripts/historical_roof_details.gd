extends RefCounted
## Detail pieces go into the existing per-roof joinery batch. They inherit
## the roof preview toggle and disappear in two stages at a distance.
const R=preload("res://scripts/envelope_roofs.gd")
const Kit=preload("res://scripts/envelope_kit.gd")
const Profiles=preload("res://scripts/envelope_profiles.gd")
const Schedule=preload("res://scripts/historical_roof_profiles.gd")
const Plan=preload("res://scripts/house_plan_geometry.gd")

static func point(f,v:Vector2,lift:=0.) -> Vector3:
	return R.position(v,R.level(f.planes,v)+lift)

static func blocked(f,a:Vector2,b:Vector2) -> bool:
	return f.cuts.any(func(c:Vector3):return absf(R.height(c,a))<.002 and absf(R.height(c,b))<.002)

static func terrace(model:Node3D,kit:Kit,p:Dictionary,f) -> void:
	var wall:PackedVector2Array=f.wall
	var sign_:=-1. if Geometry2D.is_polygon_clockwise(wall) else 1.
	var palace:bool=p.historicalPlanV1.begins_with("knossos")
	var noble:bool=palace or p.proportionsV1.kind in Schedule.FINE
	var band:="Whitewash" if p.wallStyle=="aegeanPlaster" else "Adobe"
	var cap:="CaenStone" if noble else "Adobe"
	var depth:=.212 if noble else .167
	var rise:=.385 if noble else .265
	for i in wall.size():
		var a:=wall[i]
		var b:=wall[(i+1)%wall.size()]
		var normal:=a.direction_to(b).orthogonal()*sign_
		if Profiles.shared(p,normal) or blocked(f,a,b):continue
		var length:=a.distance_to(b)
		var axis:=R.position(normal,0.)
		var left:=point(f,a)
		var right:=point(f,b)
		var runs:=[Vector2(0,1)]
		if normal.dot(f.fall)>.95 and length>.78:
			# Gap between two parapet sections. Select an outlet off the
			# axis of an entrance, never halfway down the high edge.
			for t:float in [.19,.81,.34,.66,.5]:
				var end:=left.lerp(right,t)
				var door:=false
				for o in p.get("openings",[]):
					if o.type!="door":continue
					var at:Vector3=model.local(Plan.point(o.point))
					if Vector2(at.x-end.x,at.z-end.z).length()<maxf(.78,float(o.get("spanPx",0))*.5/Plan.PX_PER_M+.19):
						door=true
						break
				if door:continue
				var drain:=Kit.Face.new(kit,end,axis)
				drain.piece("Scupper" if noble else "Spout",0,.054,.21,.23,.145,.69)
				runs=[Vector2(0,t-.102/length),Vector2(t+.102/length,1.)]
				break
		for portion:Vector2 in runs:
			var start:=left.lerp(right,portion.x)
			var stop:=left.lerp(right,portion.y)
			var above:=Vector3.UP*(rise*.5-.028)
			R.member(kit,band,start+above,stop+above,rise+.079,depth)
			R.member(kit,cap,start+Vector3.UP*rise,stop+Vector3.UP*rise,.083,depth+.056)
			if palace:
				R.member(kit,"OxidePaint",start+Vector3.UP*(rise-.071),stop+Vector3.UP*(rise-.071),.062,depth+.022,Kit.FRAME)
		kit.place(cap,left+Vector3.UP*rise*.55,Vector3(depth+.07,rise*1.25,depth+.07),Basis.IDENTITY)
		# Close-set poles carry the earth. Only their cut ends protrude.
		if length<1.6:continue
		var count:=clampi(floori(length/.76),2,18)
		for j in count:
			var foot:=left.lerp(right,(j+.5)/count)
			var face:=Kit.Face.new(kit,foot,axis)
			face.piece("BeamCap",0,-.139,.038,.112,.127,.33,Kit.FRAME)

static func trusses(kit:Kit,p:Dictionary,f,top:float) -> void:
	# Leave workshops and market halls open. Tie beams, struts and rafters
	# meet the roof planes at the real pitch, including intermediate bents.
	var eave:PackedVector2Array=f.wall
	if f.planes.size()!=2 or eave.size()!=4:return
	var box:=Rect2(eave[0],Vector2.ZERO)
	for v in eave:box=box.expand(v)
	var span_x:=absf(f.planes[0].x)>.001
	var start:=Vector2(box.get_center().x,box.position.y) if span_x else Vector2(box.position.x,box.get_center().y)
	var end:=Vector2(start.x,box.end.y) if span_x else Vector2(box.end.x,start.y)
	var half:=Vector2(box.size.x*.5,0) if span_x else Vector2(0,box.size.y*.5)
	var n:=clampi(ceili(start.distance_to(end)*Schedule.scale_of(p)/3.45),1,10)
	for i in n+1:
		var mid:=start.lerp(end,float(i)/n)
		var a:=R.position(mid-half,top)
		var b:=R.position(mid+half,top)
		var apex:=point(f,mid,-.075)
		var stage:=Kit.MASS if i==0 or i==n else Kit.FRAME
		R.member(kit,"Heartwood",a,b,.155,.156,stage)
		R.member(kit,"HewnPost",a.lerp(b,.5),apex,.127,.145,stage)
		for foot:Vector3 in [a,b]:
			R.member(kit,"BeamCap",foot,apex,.152,.151,stage)
			R.member(kit,"Heartwood",foot.lerp(apex,.57),a.lerp(b,.5),.084,.095,Kit.FRAME)
	for sign_:float in [-1.,1.]:
		R.member(kit,"Heartwood",R.position(start+half*sign_,top),R.position(end+half*sign_,top),.195,.172)
	R.member(kit,"HewnPost",point(f,start,-.115),point(f,end,-.115),.171,.166)

static func vents(model:Node3D,kit:Kit,p:Dictionary,f) -> void:
	for vent:Vector2 in model.roof_vents:
		if not Geometry2D.is_point_in_polygon(vent,f.wall):continue
		var base:=point(f,vent)
		var reach:float=.32*f.pitch
		var medieval:bool=p.proportionsV1.age==3 and p.roofMat not in ["reed","thatch","roofplank"]
		if medieval:
			# A corbelled masonry stack crosses the exposed hearth. Its
			# shoulder starts below the downhill side, not at a fixed level.
			var rise:=reach+1.12
			var foot:=-reach-.12
			kit.place("Brick",base+Vector3.UP*(rise+foot)*.5,Vector3(.676,rise-foot,.68),Basis.IDENTITY)
			for offset:float in [-.24,0.]:
				kit.place("HewnQuoin",base+Vector3.UP*(rise+offset),Vector3(.79,.115,.79),Basis.IDENTITY)
			kit.place("Iron",base+Vector3.UP*(rise+.063),Vector3(.47,.032,.47),Basis.IDENTITY,Kit.FRAME)
			continue
		var flat:bool=p.roofMat=="earth"
		var finish:="Adobe" if flat else "Brick" if p.roofMat=="romanTile" else "OakRail"
		var height:=reach+.092
		var depth:=height+reach+.117
		var foot:=base+Vector3.UP*(height-depth*.5)
		for axis:Vector3 in [Vector3.BACK,Vector3.RIGHT,Vector3.FORWARD,Vector3.LEFT]:
			var edge:=Kit.Face.new(kit,foot,axis)
			edge.piece(finish,0,0,.304,.708,depth,.113)
			edge.piece("Heartwood",-.235,depth*.5+.113,.237,.073,.284,.073,Kit.FRAME)
		if flat:
			kit.place("Adobe",base+Vector3.UP*(height+.246),Vector3(.903,.097,.87),Basis.IDENTITY)
		else:
			var top:=Kit.Face.new(kit,base+Vector3.UP*(height+.22),Vector3.BACK)
			var clay:bool=p.roofMat=="romanTile"
			for side:float in [-1.,1.]:
				top.rail("Brick" if clay else "OakRail",Vector2(0.,.179),Vector2(.48*side,-.053),0.,.079,.921,Kit.MASS)
			top.piece("RidgeTile" if clay else "BeamCap",0,.189,0.,.099,.062,.929,Kit.FRAME)

static func shared_gutters(kit:Kit,f) -> void:
	for line:Vector3 in f.gutter:
		for i in f.eave.size():
			var a:Vector2=f.eave[i]
			var b:Vector2=f.eave[(i+1)%f.eave.size()]
			if absf(R.height(line,a))>.002 or absf(R.height(line,b))>.002:continue
			R.member(kit,"Heartwood",point(f,a,-.034),point(f,b,-.034),.121,.173)

# Timber lucarnes, after the light wooden dormers in Viollet-le-Duc,
# vol. VI, figs. 7–8. The closed shutters are a detail, not a new room.
const LOFTS:=["house","inn","warehouse","guildhall","merchant_house","library","university","infirmary","weaver","academy","master_workshop","taberna"]

static func lofts(model:Node3D,kit:Kit,p:Dictionary,f,room:Dictionary) -> void:
	if p.proportionsV1.age!=3 or p.proportionsV1.kind not in LOFTS:return
	if p.roofMat not in ["slate","shingle","norseShingle","tile"] or f.pitch<.75:return
	if room!=p.rooms[0] or f.planes.size()!=2 or room.type!="rect":return
	var outward:=Vector2.RIGHT if absf(f.planes[0].x)>.1 else Vector2.DOWN
	if Profiles.shared(p,outward):return
	var scale_m:=Schedule.scale_of(p)
	var front:=Vector3(outward.x,0.,outward.y)
	var along:=Vector3.UP.cross(front)
	var wall:=Rect2(f.wall[0],Vector2.ZERO)
	for v in f.wall:wall=wall.expand(v)
	var span:float=wall.size.dot(outward)
	var width:float=wall.size.dot(outward.orthogonal().abs())
	var run:float=span*.5-.19/scale_m
	var rise:float=1.62/scale_m
	if run*f.pitch<rise+.14 or width*scale_m<4.2:return
	var n:=clampi(floori(width*scale_m/5.15),1,3)
	var centre:=wall.get_center()+outward*run
	var half:=.608/scale_m
	var sill:=.973/scale_m
	var bays:=[]
	for wing in p.rooms:
		if wing==room:continue
		var outline:=PackedVector2Array()
		for q in Plan.room_polygon(wing):
			var local:Vector3=model.local(q)
			outline.append(Vector2(local.x,local.z))
		bays.append(outline)
	var count:=0
	var st:=R.new_surface(model.roof_surface_material())
	var last_x:=-INF
	# Keep the entire front and the projecting hood clear of the return.
	# Try the space just beside an obstruction before dropping this bay.
	for j in n:
		var q:Vector2
		var found:=false
		for shift:float in [0.,-.10,.10,-.20,.20,-.30,.30]:
			var x:=width*((j+.5)/n-.5+shift)
			if absf(x)>width*.5-half-.42 or x-last_x<half*3.1:continue
			q=centre+Vector2(along.x,along.z)*x
			var outside:=q+outward*(.62/scale_m)
			var clear:=true
			for wing in bays:
				if Geometry2D.is_point_in_polygon(outside,wing):
					clear=false
					break
				for edge in Plan.edges(wing):
					if Geometry2D.get_closest_point_to_segment(outside,edge.a,edge.b).distance_to(outside)<half+.38:clear=false
			if not clear:continue
			last_x=x
			found=true
			break
		if not found:continue
		var rear:Vector2=q-outward*(rise/f.pitch)
		if model.roof_vents.any(func(v:Vector2):return Geometry2D.get_closest_point_to_segment(v,q,rear).distance_to(v)<half+.48):continue
		if not Geometry2D.is_point_in_polygon(rear,f.wall):continue
		var base:=point(f,q)
		var face:=Kit.Face.new(kit,base,front)
		var trim:="Heartwood" if p.roofMat!="slate" else "OakRail"
		var w:=half*.83
		var wy:=sill*.5
		face.piece("Iron",0,wy,-.047,w*2.,sill,.109)
		face.piece("Screen",0,wy,.019,w*1.71,sill*.84,.081,Kit.FRAME)
		face.piece("DripSill",0,.017,.024,half*1.99,.107,.253)
		face.piece(trim,0,sill-.067,0.,half*1.92,.133,.123)
		face.piece(trim,0,wy,.081,.071,sill,.066,Kit.FRAME)
		face.piece(trim,0,wy*1.19,.079,w*1.9,.06,.062,Kit.FRAME)
		# Boarded cheeks extend exactly to the main roof surface.
		for sign_:float in [-1.,1.]:
			face.piece(trim,sign_*w,wy,0.,.11,sill+.081,.143)
			face.rail(trim,Vector2(sign_*half,sill-.05),Vector2(0,rise-.03),.124,.095,.134,Kit.MASS)
			for k in 6:
				var y:=sill*(k+.5)/6.
				var depth:float=sill*(k+1)/(6.*f.pitch)
				face.piece(trim,sign_*w,y,-depth*.5,.087,sill/5.7,depth,Kit.FRAME)
			var corner:=base+along*half*sign_+Vector3.UP*sill
			var apex:=base+Vector3.UP*rise
			var quad:=[corner+front*.185,corner-front*(sill/f.pitch),apex-front*(rise/f.pitch),apex+front*.185]
			var slope:=corner.distance_to(apex)
			var coords:=[Vector2(0,0),Vector2(-sill/f.pitch-.185,0),Vector2(-rise/f.pitch-.185,-slope),Vector2(0,-slope)]
			var density:Vector2=Vector2.ONE*scale_m/preload("res://scripts/historical_roof_materials.gd").SIZE[p.roofMat]
			for idx in [0,2,1,0,3,2] if sign_>0 else [0,1,2,0,2,3]:
				st.set_uv(coords[idx]*density)
				st.add_vertex(quad[idx])
			R.member(kit,trim,quad[0],quad[1],.084,.09)
		for k in 5:
			face.piece("Whitewash",0,sill+(rise-sill)*(k+.5)/5.,-.036,half*1.81*(1.-(k+.92)/5.),(rise-sill)/4.8,.12,Kit.FRAME)
		face.piece(trim,0,(rise+sill)*.5,.045,.086,rise-sill,.091,Kit.FRAME)
		face.piece(trim,0,rise+.039,.108,.073,.27,.078,Kit.FRAME)
		R.member(kit,trim,base+Vector3.UP*rise+front*.236,point(f,rear),.086,.092)
		count+=1
	if count:R.finish(model,st,"DormerCovers",true)

# The outer shade above a usable Egyptian roof is a light screen on
# painted posts (Perrot and Chipiez II, pp. 33–34, figs. 18–19).
# It is not another habitable storey. Never obstruct a hearth opening.
static func summer_shade(model:Node3D,kit:Kit,p:Dictionary,f,room:Dictionary) -> void:
	if p.proportionsV1.age!=1 or p.roofMat!="earth" or p.rooms[0]!=room or room.type!="rect":return
	if p.proportionsV1.kind not in ["house","farm","scriptorium","study","weaver"]:return
	if p.proportionsV1.kind=="house" and p.proportionsV1.variant<0:return
	var unit:=1./Schedule.scale_of(p)
	var box:=Rect2(f.wall[0],Vector2.ZERO)
	for v in f.wall:box=box.expand(v)
	box=box.grow(-.49*unit)
	if box.size.x<2.12*unit or box.size.y<2.59*unit:return
	var size:=Vector2(minf(box.size.x,3.54*unit),minf(box.size.y*.61,2.52*unit))
	var patch:=Rect2(box.position,size)
	var clear:=false
	for x:float in [1.,0.]:
		for z:float in [0.,1.]:
			patch.position=box.position+(box.size-size)*Vector2(x,z)
			if model.roof_vents.any(func(v:Vector2):return patch.grow(.58*unit).has_point(v)):continue
			clear=true
			break
		if clear:break
	if not clear:return
	var bed:=patch.grow(-.154*unit)
	var corners:=[bed.position,Vector2(bed.end.x,bed.position.y),bed.end,Vector2(bed.position.x,bed.end.y)]
	var high:=point(f,bed.get_center()).y+1.94*unit
	for i in corners.size():
		var toe:=point(f,corners[i])
		var cap:=R.position(corners[i],high)
		var axis:=R.position(corners[(i+1)%4],high)
		kit.place("CaenStone",toe,Vector3(.269,.205,.269)*unit,Basis.IDENTITY)
		kit.place("OxidePaint",(toe+cap)*.5,Vector3(.118*unit,high-toe.y,.118*unit),Basis.IDENTITY)
		kit.place("VerdigrisPaint",cap-Vector3.UP*.14*unit,Vector3(.215,.169,.215)*unit,Basis.IDENTITY,Kit.FRAME)
		R.member(kit,"Heartwood",cap,axis,.143*unit,.144*unit)
		R.member(kit,"OxidePaint",cap+Vector3.UP*.104*unit,axis+Vector3.UP*.104*unit,.087*unit,.152*unit,Kit.FRAME)
	var slats:=clampi(floori(size.x/(.26*unit)),6,14)
	for i in slats:
		var x:=bed.position.x+bed.size.x*(i+.5)/slats
		R.member(kit,"OakRail",Vector3(x,high+.086*unit,patch.position.y),Vector3(x,high+.086*unit,patch.end.y),.089*unit,.099*unit,Kit.FRAME)
	# One screen of woven reed spans the battens. Its ties lie over the
	# joins, leaving a little sag in the unbound strips.
	var mat:=preload("res://scripts/historical_roof_materials.gd").screen(model.texture_variant)
	var st:=R.new_surface(mat)
	for i in 12:
		var corners3:=[]
		var uv:=[]
		for j in 4:
			var u:=float(i+(1 if j in [1,2] else 0))/12.
			var v:=1. if j>1 else 0.
			var x:=patch.position.x+size.x*u
			var z:=patch.position.y+size.y*v
			var y:=high+(.186-.034*absf(sin(PI*u*3.)))*unit
			corners3.append(Vector3(x,y,z))
			uv.append(Vector2(u,v)*size/(.95*unit))
		for j in [0,1,2,0,2,3]:
			st.set_uv(uv[j])
			st.add_vertex(corners3[j])
	R.finish(model,st,"TerraceShade",true)
	for i in 4:
		var mid:=lerpf(patch.position.x,patch.end.x,i/3.)
		kit.place("CedarStile",Vector3(mid,high+.175*unit,patch.get_center().y),Vector3(.059*unit,.062*unit,size.y),Basis.IDENTITY,Kit.FRAME)

# A full portico has a single roof above the entire row of columns.
# The low edge projects past the architrave, with the flashing against
# the high wall. Keep the rear edge underneath the principal cornice.
static func portico(model:Node3D,p:Dictionary,a:Vector3,b:Vector3,beam:float,wall:float,unit:float) -> void:
	var first:int=model.get_child_count()
	var front:=a.z+.51*unit
	var rear:=a.z-2.04*unit
	var left:=a.x-.17*unit
	var right:=b.x+.17*unit
	var outer:=beam+.32*unit
	var rise:=minf((front-rear)*tan(deg_to_rad(Schedule.angle(p))),maxf(.04*unit,wall-outer-.065*unit))
	var poly:=PackedVector2Array([Vector2(left,rear),Vector2(right,rear),Vector2(right,front),Vector2(left,front)])
	var slope:=rise/(front-rear)
	var planes:Array[Vector3]=[Vector3(0.,-slope,outer+slope*front)]
	var density:=preload("res://scripts/historical_roof_materials.gd").density(p)
	R.deck(model,poly,planes,"PorticoRoof",density,1./unit)
	var kit:=Kit.new()
	var trim:="OxidePaint" if p.roofMat=="earth" else "Heartwood"
	var toe:=Vector3(left,outer-.074*unit,front)
	var end:=Vector3(right,outer-.074*unit,front)
	R.member(kit,trim,toe,end,.12*unit,.081*unit)
	# Support the full projection with rafters over the flat soffit.
	var count:=clampi(ceili((right-left)/(.81*unit)),2,24)
	for i in count+1:
		var low:=toe.lerp(end,float(i)/count)
		var high:=low+Vector3(0.,rise,rear-front)
		R.member(kit,trim,low,high,.112*unit,.113*unit,Kit.MASS if i in [0,count] else Kit.FRAME)
		if rise>.34*unit:
			R.member(kit,"HewnPost",high,Vector3(high.x,outer-.06*unit,high.z),.094*unit,.092*unit,Kit.FRAME)
	kit.install(model,"PorticoRafters",model.texture_variant)
	model.mark_roof_parts(first)
