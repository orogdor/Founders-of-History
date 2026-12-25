extends RefCounted
## Clip pitched roof planes to the *actual* room. A convex hull supplies
## downhill directions only. The triangulated footprint retains every notch
## in a shopfront, covered passage or rear court.
const Plan = preload("res://scripts/house_plan_geometry.gd")
const Profiles = preload("res://scripts/envelope_profiles.gd")
const Kit = preload("res://scripts/envelope_kit.gd")
const EPS := .00002
const PITCH := {"tile":.46,"romanTile":.49,"reed":.94,"thatch":.94,"roofplank":.69,
	"plank":.69,"shingle":.67,"norseShingle":.72,"slate":.63,"bark":.54,"sod":.38,
	"corrugation":.41,"metalTrim":.39,"membrane":.27,"darkCladding":.42}
const LOW := Profiles.LOW_ROOFS
const METAL := ["corrugation","metalTrim","darkCladding"]
const TILES := ["tile","romanTile"]

static func reach(plan:Dictionary,section:Profiles.Section) -> float:
	var zone := str(plan.get("regionalArchitectureV1",{}).get("climate",plan.get("roofClimate","temperate")))
	var extra:float = {"monsoon":.278,"wet":.115,"cold":.044,"dry":-.05}.get(zone,0.)
	return clampf(section.reach+extra,section.head*.5+.042,.79)

static func gradient(plan:Dictionary,section:Profiles.Section,span:float) -> float:
	var ratio := clampf(float(plan.get("roofHeight",100))*.01,.32,1.8)
	var finish := str(plan.get("roofMat","shingle"))
	var angle := float(PITCH.get(finish,.56))*ratio*section.pitch
	return minf(angle,3.8/maxf(.22,span*.5))

# A plane contains the two horizontal slopes and the vertical intercept.
static func height(plane:Vector3,p:Vector2) -> float:
	return p.x*plane.x+p.y*plane.y+plane.z

static func level(planes:Array[Vector3],point:Vector2) -> float:
	var y := INF
	for plane in planes:y=minf(y,height(plane,point))
	return y

static func slopes(poly:PackedVector2Array,plan:Dictionary,section:Profiles.Section,eave:float) -> Array[Vector3]:
	var form := str(plan.get("roofForm","gable"))
	var box := Rect2(poly[0],Vector2.ZERO)
	for p in poly:box=box.expand(p)
	var fields:Array[Vector3] = []
	if form in LOW:
		var fall := .047 if form=="earthenShed" else .013
		fields.append(Vector3(0.,-fall,eave+box.end.y*fall))
		return fields
	var across:bool = box.size.x<box.size.y and not plan.get("partyFrontage",false) and not plan.get("denseRow",false)
	if section.joint=="quoin" and plan.get("periodStyle")==4 and box.size.x<box.size.y*1.38:
		across=true
	# Face the gable towards the open working yard.
	for opening:Dictionary in plan.get("openings",[]):
		if opening.get("style")!="openWorkshop":continue
		var hit:=Plan.nearest_wall(Plan.point(opening.point),Plan.plan_geometry(plan).walls,2.)
		if not hit.is_empty():across=absf(Vector2(hit.edge.b-hit.edge.a).normalized().x)>.7
	# Party walls on the flanks must end in a gable, never a gutter.
	if Profiles.attached_row(plan):across=false
	var pitch := gradient(plan,section,box.size.x if across else box.size.y)
	if form=="hip" and not Profiles.attached_row(plan):
		var hull := Geometry2D.convex_hull(poly)
		var center := Vector2.ZERO
		for p in poly:center+=p/poly.size()
		for i in range(1,hull.size()):
			var v := hull[i-1]
			var n := v.direction_to(hull[i]).orthogonal()
			if n.dot(center-v)<0.:n = -n
			if n.length_squared()<.95:continue
			n*=pitch
			var plane := Vector3(n.x,n.y,eave-v.dot(n))
			if not fields.any(func(prior:Vector3):return prior.is_equal_approx(plane)):
				fields.append(plane)
		if fields.size()>=3:return fields
		fields.clear()
	if across:
		fields.append(Vector3(pitch,0.,eave-box.position.x*pitch))
		fields.append(Vector3(-pitch,0.,eave+box.end.x*pitch))
	else:
		fields.append(Vector3(0.,pitch,eave-box.position.y*pitch))
		fields.append(Vector3(0.,-pitch,eave+box.end.y*pitch))
	return fields

static func clip(points:PackedVector2Array,boundary:Vector3) -> PackedVector2Array:
	var result := PackedVector2Array()
	if points.is_empty():return result
	var a := points[-1]
	var da := height(boundary,a)
	for b:Vector2 in points:
		var db := height(boundary,b)
		if da*db<0.:
			result.append(a.lerp(b,da/(da-db)))
		if db<=0.:result.append(b)
		a=b
		da=db
	return result

static func position(p:Vector2,y:float) -> Vector3:
	return Vector3(p.x,y,p.y)

static func new_surface(mat:Material) -> SurfaceTool:
	var st:=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_material(mat)
	return st

static func finish(model:Node3D,st:SurfaceTool,label:String,tangents:=false) -> void:
	st.generate_normals()
	if tangents:st.generate_tangents()
	st.index()
	var mesh := st.commit()
	if mesh==null or mesh.get_surface_count()==0:return
	var part := MeshInstance3D.new()
	part.name=label
	part.mesh=mesh
	# Keep each abutting roof addressable for storey previews.
	model.add_child(part,label=="RoofDeck")

# Align shingle courses across all triangles within a slope. UV distance
# includes the vertical component so steep surfaces never stretch the paint.
static func deck(model:Node3D,poly:PackedVector2Array,planes:Array[Vector3],label:String,uv_density:=Vector2.ZERO,scale_m:=1.) -> bool:
	var triangles := Geometry2D.triangulate_polygon(poly)
	if triangles.size()<3:return false
	var cover := new_surface(model.roof_surface_material())
	var metric:=uv_density!=Vector2.ZERO
	var reed := new_surface(model.roof_surface_material()) if model.roof_material in ["reed","thatch"] else null
	var used := false
	for plane in planes:
		var ascent := Vector2(plane.x,plane.y)
		var eave := ascent.normalized().orthogonal()
		var up := ascent.normalized()*sqrt(1.+ascent.length_squared())
		for j in range(0,triangles.size(),3):
			var cell := PackedVector2Array([poly[triangles[j]],poly[triangles[j+1]],poly[triangles[j+2]]])
			for other in planes:
				if plane==other:continue
				cell=clip(cell,plane-other)
				if cell.size()<3:break
			if reed and cell.size()>=3:thatch_bands(model,reed,cell,plane,eave,up,scale_m)
			for i in range(2,cell.size()):
				var a := cell[0]
				var b := cell[i-1]
				var c := cell[i]
				var signed_area := (b-a).cross(c-a)
				if absf(signed_area)<.000001:continue
				var points := []
				var uvs := []
				for p:Vector2 in [a,b,c] if signed_area>0. else [a,c,b]:
					points.append(position(p,height(plane,p)))
					var uv:=Vector2(eave.dot(p),-up.dot(p))
					uvs.append(uv*uv_density if metric else uv*.67)
				model.emit_roof_triangle(cover,points,uvs)
				used=true
	if used:
		finish(model,cover,label,metric)
		if reed:finish(model,reed,"OverlappingReedCourses",metric)
	return used

# Split a boundary wherever two planes exchange which one lies lowest.
# Clip each band to a single facet. The overlap contributes a real shadow
# at grazing angles. The underlying continuous deck seals all boundaries.
static func thatch_bands(model:Node3D,st:SurfaceTool,cell:PackedVector2Array,plane:Vector3,eave:Vector2,up:Vector2,scale_m:=1.) -> void:
	var low := INF
	var high := -INF
	for p in cell:
		low=minf(low,p.dot(up))
		high=maxf(high,p.dot(up))
	var step := .428/scale_m
	for row in range(floori(low/step),ceili(high/step)):
		var toe := row*step
		var head := toe+step+.043/scale_m
		var edge := clip(cell,Vector3(-up.x,-up.y,toe))
		if edge.size()<3:continue
		var part := clip(edge,Vector3(up.x,up.y,-head))
		for j in range(2,part.size()):
			var a := part[0]
			var b := part[j-1]
			var c := part[j]
			var area := (b-a).cross(c-a)
			if absf(area)<.000001:continue
			var points:=[]
			var uv:=[]
			for p:Vector2 in [a,b,c] if area>0. else [a,c,b]:
				var t := (up.dot(p)-toe)/(head-toe)
				var lift := lerpf(.083,.012,t)/scale_m
				points.append(position(p,height(plane,p)+lift))
				uv.append(Vector2(eave.dot(p)*.49*scale_m+.067*row,(1.-t)*.23+posmod(row,4)*.25))
			model.emit_roof_triangle(st,points,uv)


static func edges(a:Vector2,b:Vector2,planes:Array[Vector3]) -> PackedVector2Array:
	var fractions := [0.,1.]
	for i in planes.size():
		for j in i:
			var diff := planes[i]-planes[j]
			var left := height(diff,a)
			var right := height(diff,b)
			if (left<0.)==(right<0.):continue
			var t := left/(left-right)
			if t<EPS or t>1.-EPS:continue
			var p := a.lerp(b,t)
			if absf(level(planes,p)-height(planes[i],p))<EPS:fractions.append(t)
	fractions.sort()
	var result := PackedVector2Array()
	for t:float in fractions:
		var p := a.lerp(b,t)
		if result.is_empty() or p.distance_squared_to(result[-1])>EPS*EPS:result.append(p)
	return result

static func close_sides(model:Node3D,plan:Dictionary,outline:PackedVector2Array,planes:Array[Vector3],base:float,cuts:Array=[],facing:RefCounted=null) -> void:
	var style := str(plan.get("wallStyle","plaster"))
	var finish_name := Profiles.material(model.material_for(style),style,model.texture_variant)
	var st := new_surface(finish_name)
	var module := Profiles.get_section(style).module
	var count := 0
	var reversed := Geometry2D.is_polygon_clockwise(outline)
	for i in outline.size():
		var a := outline[i]
		var b := outline[(i+1)%outline.size()]
		if cuts.any(func(c:Vector3):return absf(height(c,a))<.002 and absf(height(c,b))<.002):continue
		var breaks := edges(a,b,planes)
		var across := a.direction_to(b)
		for j in range(1,breaks.size()):
			var p := breaks[j-1]
			var q := breaks[j]
			var low := base-.008
			var left := level(planes,p)
			var right := level(planes,q)
			if maxf(left,right)<=low+EPS:continue
			if facing:
				var normal:=across.orthogonal()*(-1. if reversed else 1.)
				# At the eaves even a horizontal board lies under a sloping
				# roof. Carry the outward fall through the full relief depth.
				var mid:=p.lerp(q,.5)
				var fall:=maxf(0.,(level(planes,mid)-level(planes,mid+normal*.1))*10.)
				facing.fill(p,q,normal,low,left,right,fall)
				continue
			var quad := [position(p,low),position(p,left),position(q,right),position(q,low)]
			for index in [0,2,1,0,3,2] if reversed else [0,1,2,0,2,3]:
				var vertex:Vector3=quad[index]
				st.set_uv(Vector2(Vector2(vertex.x,vertex.z).dot(across),-vertex.y)/module)
				st.add_vertex(vertex)
				count+=1
	if facing:facing.install(model,true)
	elif count>0:finish(model,st,"RoofGableEnds")


static func member(kit:Kit,name:String,a:Vector3,b:Vector3,h:float,d:float,detail:=Kit.MASS) -> void:
	var direction := a.direction_to(b)
	var side := direction.cross(Vector3.UP).normalized()
	if side.length_squared()<.9:return
	kit.place(name,(a+b)*.5,Vector3(a.distance_to(b),h,d),Basis(direction,side.cross(direction),side),detail)

# Intersect two planes to find a hip or a ridge. Keep only the interval
# below every other plane, then split it at the real courtyard boundary.
static func ridges(kit:Kit,poly:PackedVector2Array,planes:Array[Vector3],cover:String) -> void:
	var piece := "Rushwork" if cover in ["reed","thatch"] else "RidgeTile" if cover in TILES else "MetalCap" if cover in METAL else "SlateCap" if cover=="slate" else "BeamCap"
	for i in planes.size():
		for j in i:
			var diff := planes[i]-planes[j]
			var n := Vector2(diff.x,diff.y)
			if n.length_squared()<EPS:continue
			var root := -n*diff.z/n.length_squared()
			var axis := n.orthogonal().normalized()
			var low := INF
			var high := -INF
			for p in poly:
				var at := (p-root).dot(axis)
				low=minf(low,at)
				high=maxf(high,at)
			for k in planes.size():
				if k in [i,j]:continue
				var test := planes[i]-planes[k]
				var slope := axis.dot(Vector2(test.x,test.y))
				var gap := height(test,root)
				if absf(slope)<EPS:
					if gap>EPS:high=low
					continue
				if slope>0.:high=minf(high,-gap/slope)
				else:low=maxf(low,-gap/slope)
			if high-low<.09:continue
			var line := PackedVector2Array([root+axis*low,root+axis*high])
			for segment in Geometry2D.intersect_polyline_with_polygon(line,poly):
				if segment.size()<2:continue
				var a:Vector2 = segment[0]
				var b:Vector2 = segment[-1]
				if a.distance_to(b)<.08:continue
				var v := position(a,level(planes,a)+.038)
				var w := position(b,level(planes,b)+.038)
				if piece=="Rushwork":
					member(kit,piece,v,w,.188,.31)
					var ties := clampi(roundi(a.distance_to(b)/.63),1,15)
					for k in ties:
						var t := (k+.5)/ties
						member(kit,"Rope",v.lerp(w,t-.009),v.lerp(w,t+.009),.214,.325,Kit.HARDWARE)
				else:member(kit,piece,v,w,.116,.193)
				if piece=="RidgeTile" and a.distance_to(b)>.68:
					var count := clampi(roundi(a.distance_to(b)/.48),2,18)
					for l in range(1,count):
						var t := float(l)/count
						member(kit,piece,v.lerp(w,t-.009),v.lerp(w,t+.009),.15,.215,Kit.HARDWARE)

# A ridge can end in a very asymmetric triangle at a courtyard return.
# Measure the real runs on either side of the peak. Cut members to these
# runs rather than assuming a symmetrical front or a rectangular lot.
static func gables(kit:Kit,outline:PackedVector2Array,planes:Array[Vector3],plan:Dictionary,section:Profiles.Section,top:float,age:int) -> void:
	if planes.size()!=2 or age<1:return
	var clockwise := Geometry2D.is_polygon_clockwise(outline)
	for i in outline.size():
		var a := outline[i]
		var b := outline[(i+1)%outline.size()]
		var outward := a.direction_to(b).orthogonal()*(-1. if clockwise else 1.)
		if Profiles.shared(plan,outward):continue
		var split := edges(a,b,planes)
		if split.size()==2 and section.joint in ["jetty","truss","trestle","stave"]:
			# Along re-entrant edges the roof can sit well above the
			# normal eave. Continue the lower storey's timber framing.
			var h0 := level(planes,a)-top
			var h1 := level(planes,b)-top
			if maxf(h0,h1)>.38 and a.distance_to(b)>.48:
				var p := position(a,top)
				var q := position(b,top)
				var n := position(outward,0.)
				var brace := "OxidePaint" if section.joint=="trestle" else "Heartwood"
				member(kit,brace,p+n*.018,q+n*.018,.082,.107)
				var posts := clampi(ceili(p.distance_to(q)/.94),1,14)
				for k in range(posts+1):
					var t := float(k)/posts
					var h := lerpf(h0,h1,t)-.09
					if h<.14:continue
					var face := Kit.Face.new(kit,p.lerp(q,t),n)
					face.piece(brace,0,h*.5,.014,.078,h,.081,Kit.FRAME)
					if k<posts and minf(h0,h1)>.47:
						var x := p.direction_to(q).dot(face.basis.x)*p.distance_to(q)/posts
						face.rail(brace,Vector2(0.,h-.04),Vector2(x,.035),.012,.064,.073,Kit.FRAME)
		if split.size()!=3:continue
		var top_point := split[1]
		var y := maxf(top+.047,maxf(level(planes,a),level(planes,b))-.015)
		var rise := level(planes,top_point)-y
		if rise<.41:continue
		var f := Kit.Face.new(kit,position(top_point,y),position(outward,0.))
		var runs := Vector2.ZERO
		for p in [a,b]:
			var x := position(p-top_point,0.).dot(f.basis.x)
			var full_height := level(planes,top_point)-level(planes,p)
			runs[int(x>0.)] = absf(x)*minf(1.,rise/maxf(.001,full_height))
		if minf(runs.x,runs.y)<.32:continue
		frame_end(f,runs,rise,section,age,plan.get("build","wall")=="open")

# Brick street houses of the early modern Low Countries. The rise, span
# and number of ledges scale with the roof. The coping projects beyond
# the tiled verge, while the central loft shutter is a blind exterior detail.
static func stepped_end(f:Kit.Face,runs:Vector2,rise:float) -> void:
	var half := minf(runs.x,runs.y)
	var steps := clampi(roundi(rise/.44),2,5)
	var crown := minf(.32,half*.185)
	var length := runs.x+runs.y
	var center := (runs.y-runs.x)*.5
	f.piece("Cornice",center,-.025,.078,length+.14,.148,.247)
	for i in 2:
		var sign_ := -1. if i==0 else 1.
		var run := runs[i]
		var depth := (run-crown)/steps
		for j in steps:
			var end := run-depth*j
			var x := sign_*(end-depth*.5)
			var bottom := rise*(1.-end/run)-.052
			var top := rise*(1.-(end-depth)/run)+.204
			f.piece("Brick",x,(bottom+top)*.5,.017,depth+.003,top-bottom,.338)
			f.piece("CaenStone",x,top+.018,.046,depth+.048,.081,.38)
			if j==0:
				f.piece("Pier",sign_*(end-.044),.107,.194,.121,.211,.097,Kit.FRAME)
	f.piece("Brick",0,rise+.039,.017,crown*2.,.634,.338)
	f.piece("Cornice",0,rise+.35,.065,crown*2.+.117,.12,.366)
	f.piece("Key",0,rise+.423,.042,crown*.85,.15,.254,Kit.FRAME)
	if half<1.17:return
	var w := clampf(half*.317,.374,.563)
	var h := minf(.67,rise*.52)
	f.piece("Iron",0,h*.53+.107,.027,w+.076,h+.094,.104)
	f.piece("Shutter",0,h*.53+.107,.101,w,h,.093,Kit.FRAME)
	f.piece("DripSill",0,.083,.093,w+.18,.083,.25)
	f.piece("StoneHead",0,h+.153,.082,w*1.3,.141,.182,Kit.FRAME)
	for sign_:float in [-1.,1.]:
		f.piece("Stud",sign_*half*.54,rise*.252,.081,.122,.122,.109,Kit.HARDWARE)


static func frame_end(f:Kit.Face,runs:Vector2,rise:float,section:Profiles.Section,age:int,on_posts:=false) -> void:
	var joint := section.joint
	var length := runs.x+runs.y
	var center := (runs.y-runs.x)*.5
	# Brick steps need a wall below them, not the posts of an open hall.
	if age==4 and joint=="quoin" and not on_posts and rise>.74 and minf(runs.x,runs.y)>.82:
		stepped_end(f,runs,rise)
		return
	if joint in ["truss","jetty","trestle","stave","lash","hurdle","notch","batten","canopy","lap"]:
		var brace := "OxidePaint" if joint=="trestle" else "OakRail" if joint in ["lash","hurdle","canopy"] else "Heartwood"
		var w := .075 if brace=="OakRail" else .108
		f.piece(brace,center,-.059,.014,length-.047,w,.117)
		f.piece("HewnPost",0,(rise-.116)*.5,.018,w,rise-.116,.129)
		for index in 2:
			var x := runs[index]*(-1. if index==0 else 1.)
			f.rail(brace,Vector2(x*.948,-.079),Vector2(0.,rise-.123),.015,w,.111,Kit.MASS)
			if absf(x)>.61 and rise>.61:
				f.rail(brace,Vector2(0.,.046),Vector2(x*.528,rise*.443),.018,w*.73,.084)
			if absf(x)>1.4 and joint in ["jetty","truss","trestle","stave"]:
				f.piece(brace,x*.688,rise*.135,.021,w*.79,rise*.269,.094,Kit.FRAME)
		if joint=="jetty" and rise>1.05:
			f.piece("Heartwood",center*.41,rise*.581,.032,length*.41,.092,.098,Kit.FRAME)
		return
	var stone := joint in ["megalith","rubble","quoin","dressed","buttress","ashlar","order"]
	var brick := joint in ["bond","flattile","bay","net"]
	if stone or brick:
		var pale := stone or joint=="bond"
		f.piece("Cornice" if pale else "Brick",center,-.068,.021,length-.053,.126,.112)
		if joint in ["order","buttress","quoin"] and age>=2:
			for i in 2:
				var x := runs[i]*(-1. if i==0 else 1.)
				f.rail("CaenStone",Vector2(x*.938,-.016),Vector2(0.,rise-.126),.022,.118,.123,Kit.MASS)
	elif age>=5:
		f.piece("PressedSteel",center,-.047,.009,length-.03,.081,.082)
	if rise<.73 or length<1.6 or age<3:return
	# A *closed* loft ventilator, unlike a walk-through opening. Keep it
	# beneath the verge and clear of any real windows on the floor below.
	var w := minf(.58,minf(runs.x,runs.y)*.65)
	var h := minf(.58,rise*.396)
	var y := rise*.377
	var metal := age>=5 and not stone
	var lintel := "DripSill" if stone else "Brick" if brick else "Steel" if metal else "OakRail"
	f.piece("Iron",0,y,.009,w,h,.051)
	f.piece("ZincVent" if metal else "Louvre" if age>=4 else "Screen",0,y,.068,w,h,.085,Kit.FRAME)
	for sign_:float in [-1.,1.]:
		f.piece(lintel,0,y+sign_*(h*.5+.03),.039,w+.127,.079,.139,Kit.FRAME)


static func verge(kit:Kit,poly:PackedVector2Array,planes:Array[Vector3],plan:Dictionary,section:Profiles.Section,reach_m:float,age:int,abutments:Array=[]) -> void:
	var cover := str(plan.get("roofMat","shingle"))
	var flat:bool = plan.get("roofForm") in LOW
	var modern := age==6 or cover in METAL
	var reed:bool = cover in ["reed","thatch"]
	var trim := "OakRail" if reed else "PressedSteel" if modern else "Brick" if cover in TILES else "OxidePaint" if age==3 and section.joint in ["stave","trestle"] else "Heartwood"
	var parapet:bool = plan.get("roofForm")=="roofTerrace"
	var clockwise := Geometry2D.is_polygon_clockwise(poly)
	for i in poly.size():
		var a := poly[i]
		var b := poly[(i+1)%poly.size()]
		var outward := a.direction_to(b).orthogonal()*(-1. if clockwise else 1.)
		if abutments.any(func(c:Vector3):return absf(height(c,a))<.002 and absf(height(c,b))<.002):continue
		var normal := position(outward,0.)
		var flush:bool = Profiles.shared(plan,outward) or plan.get("plotRoof",false)
		var inset := normal*(-.067 if flush else 0.)
		var cuts := edges(a,b,planes)
		for j in range(1,cuts.size()):
			var p := cuts[j-1]
			var q := cuts[j]
			if p.distance_to(q)<.05:continue
			var v := position(p,level(planes,p))+inset
			var w := position(q,level(planes,q))+inset
			if flat:
				var y := .076 if parapet else -.046
				var thickness := .285 if parapet else .133
				var name := "Whitewash" if parapet else "Adobe" if cover=="earth" else section.lintel
				member(kit,name,v+Vector3.UP*y,w+Vector3.UP*y,thickness,.134)
				if parapet:member(kit,"Steel",v+Vector3.UP*.23,w+Vector3.UP*.23,.045,.147)
				continue
			var horizontal := absf(v.y-w.y)<.01
			var thick := .164 if reed else .127 if horizontal else .141
			member(kit,trim,v+Vector3.DOWN*.045,w+Vector3.DOWN*.045,thick,.112)
			if flush or not horizontal or v.distance_to(w)<.7:continue
			var right := Vector3.UP.cross(normal)
			var axes := Basis(right,Vector3.UP,normal)
			var width := v.distance_to(w)
			# One short row of tile ends or rafter tails, not separate nodes
			# or individual tiles for the entire surface.
			if reed:
				var count := clampi(roundi(width/.165),2,42)
				for k in count:
					var mid := v.lerp(w,(k+.5)/count)
					mid+=Vector3.DOWN*(.042+.013*cos(k*7.12))
					kit.place("ReedBundle",mid,Vector3(width/count*.986,.206,.177+.031*sin(k*133.9)),axes,Kit.HARDWARE)
			elif cover in TILES:
				var repeats := clampi(roundi(width/1.26),1,7)
				for k in repeats:
					var mid := v.lerp(w,(k+.5)/repeats)
					kit.place("Imbrices",mid-normal*.035,Vector3(width/repeats,.084,.173),axes,Kit.HARDWARE)
			elif not modern and reach_m>.215:
				var count := clampi(roundi(width/.64),1,14)
				for k in count:
					var mid := v.lerp(w,(k+.5)/count)
					var d := reach_m+.074
					kit.place("BeamCap",mid-normal*(d*.5)+Vector3.DOWN*.124,Vector3(.099,.109,d),axes,Kit.FRAME)
			if cover in ["shingle","norseShingle","roofplank","plank"]:
				var repeats := clampi(roundi(width/1.34),1,7)
				for k in repeats:
					var mid := v.lerp(w,(k+.5)/repeats)
					kit.place("ShingleEnds",mid-normal*.019+Vector3.UP*.009,Vector3(width/repeats,.063,.176),axes,Kit.HARDWARE)

# Both polygons must use the same units; the earthen roof passes planner
# coordinates while the pitched builder works in metres.
static func trim_shared(poly:PackedVector2Array,floor_poly:PackedVector2Array,plan:Dictionary) -> PackedVector2Array:
	if not Profiles.attached_row(plan):return poly
	var lo := INF
	var hi := -INF
	for p in floor_poly:
		lo=minf(lo,p.x)
		hi=maxf(hi,p.x)
	for side:float in [-1.,1.]:
		if not Profiles.shared(plan,Vector2(side,0)):continue
		poly=clip(poly,Vector3(side,0.,lo if side<0. else -hi))
	return poly

# Raised parapet on the load-bearing line, not out on the projecting lip.
# A gap at the low end admits the clay or stone outlet. Do not drain onto
# a door, party wall or through an adjoining upper room.
static func mud_cap(model:Node3D,plan:Dictionary,wall:PackedVector2Array,section:Profiles.Section,base_at:Callable) -> void:
	if not section.joint in ["cob","adobe","megalith","ashlar","dressed","rubble","painted","palace","bondbeam","frieze"]:return
	var ancient := section.joint in ["adobe","cob","megalith","ashlar","rubble"]
	var band := "Adobe" if section.joint in ["adobe","cob"] else "HewnQuoin" if ancient else "Whitewash"
	var trim := "Adobe" if band=="Adobe" else "CaenStone" if ancient else section.lintel
	var up := clampf(.13+section.head*.54,.215,.34)
	var kit := Kit.new()
	var clockwise := Geometry2D.is_polygon_clockwise(wall)
	var fall_front := -INF
	for p in wall:fall_front=maxf(fall_front,p.y)
	for i in wall.size():
		var a := wall[i]
		var b := wall[(i+1)%wall.size()]
		var outward := a.direction_to(b).orthogonal()*(-1. if clockwise else 1.)
		if Profiles.shared(plan,outward):continue
		var p:Vector3=model.local(a,base_at.call(a)+.193)
		var q:Vector3=model.local(b,base_at.call(b)+.193)
		var w := p.distance_to(q)
		if w<.21:continue
		var spans := [Vector2(0,1)]
		var normal := position(outward,0.)
		if minf(a.y,b.y)>fall_front-2. and outward.y>.92 and w>1.31:
			for t:float in [.19,.81,.34,.66]:
				var location := a.lerp(b,t)
				if plan.get("openings",[]).any(func(o):return o.type=="door" and Plan.point(o.point).distance_to(location)<65.):continue
				var stub := Kit.Face.new(kit,p.lerp(q,t),normal)
				var d := maxf(.38,section.reach+.29)
				stub.piece("Spout" if ancient else "Scupper",0,.056,d*.36,.192,.116,d,Kit.FRAME)
				spans=[Vector2(0.,t-.079/w),Vector2(t+.079/w,1.)]
				break
		for portion:Vector2 in spans:
			var start := p.lerp(q,portion.x)
			var end := p.lerp(q,portion.y)
			member(kit,band,start+Vector3.UP*up*.5,end+Vector3.UP*up*.5,up,.174)
			member(kit,trim,start+Vector3.UP*up,end+Vector3.UP*up,.057,.199,Kit.FRAME)
		# The loose corner cap covers the mitre without leaving an open seam.
		kit.place(band,p+Vector3.UP*up*.58,Vector3(.191,up*1.22,.191),Basis.IDENTITY)
	kit.install(model,"RoofMudCoping",model.texture_variant)


# Normals point from a lower room into the higher wall. Test real overlap:
# two corners touching, a parallel wall across a lane or a shorter wing do
# not support a roof. Store clipping lines in model metres.
static func abutment(room:Dictionary,plan:Dictionary,upper:Array,origin:Vector2,storey:float) -> Dictionary:
	var factor:=clampf(float(room.get("heightFactor",1.)),.55,1.)
	if factor>=1. and upper.is_empty():return {}
	if room.type=="round" or not Profiles.ordinary_roof(plan):return {}
	var taller:=upper.duplicate()
	var gaps:=[]
	for polygon in upper:gaps.append(storey)
	for other:Dictionary in plan.get("rooms",[]):
		var difference:=clampf(float(other.get("heightFactor",1.)),.55,1.)-factor
		if difference<=.001:continue
		taller.append(Plan.room_polygon(other))
		gaps.append(difference*storey)
	if taller.is_empty():return {}
	var floor_poly:=Plan.room_polygon(room)
	var cuts:Array[Vector3]=[]
	var gap:=INF
	var uphill:=Vector2.ZERO
	for side:Dictionary in Plan.edges(floor_poly):
		var a:Vector2=side.a
		var length:=a.distance_to(side.b)
		if length<1.:continue
		var axis:=a.direction_to(side.b)
		var n:=axis.orthogonal()
		if Geometry2D.is_polygon_clockwise(floor_poly):n=-n
		var hit:=false
		for i in taller.size():
			for edge:Dictionary in Plan.edges(taller[i]):
				var p:Vector2=edge.a-a
				var q:Vector2=edge.b-a
				if absf(p.dot(n))>.08 or absf(q.dot(n))>.08:continue
				var lo:=maxf(0.,minf(p.dot(axis),q.dot(axis)))
				var hi:=minf(length,maxf(p.dot(axis),q.dot(axis)))
				if hi-lo<=1.:continue
				gap=minf(gap,gaps[i])
				hit=true
		if not hit:continue
		var line:=Vector3(n.x,n.y,n.dot(origin-a)/Plan.PX_PER_M)
		if cuts.any(func(c:Vector3):return c.is_equal_approx(line)):continue
		cuts.append(line)
		uphill+=n
	if cuts.is_empty():return {}
	# A wing that reaches a neighbour on the opposite side has to
	# drain along the passage, towards the yard.
	if Profiles.attached_row(plan) and absf(uphill.x)>.001:
		var side:=Vector2(-signf(uphill.x),0.)
		if Profiles.shared(plan,side):
			var outer:=-INF
			for other:Dictionary in plan.get("rooms",[]):
				for p in Plan.room_polygon(other):outer=maxf(outer,p.dot(side))
			if Array(floor_poly).any(func(p:Vector2):return p.dot(side)>=outer-.08):
				uphill.x=0.
				if uphill.is_zero_approx():uphill=Vector2.UP
	# Between opposing walls the outlet is at a free end of the passage.
	if uphill.is_zero_approx():uphill=Vector2(cuts[0].x,cuts[0].y).orthogonal()
	for c in cuts:
		var normal:=Vector2(c.x,c.y)
		if uphill.dot(normal)<0.:uphill=uphill.slide(normal)
	return {"cuts":cuts,"up":uphill.normalized(),"gap":gap}

static func wing_plane(footprint:PackedVector2Array,support:Dictionary,plan:Dictionary,top:float) -> Vector3:
	var up:Vector2=support.up
	var lo:=INF
	var hi:=-INF
	for p in footprint:
		lo=minf(lo,p.dot(up))
		hi=maxf(hi,p.dot(up))
	var run:=maxf(.01,hi-lo)
	var pitch:=gradient(plan,Profiles.get_section(plan.get("wallStyle","plaster")),run)
	if plan.get("roofForm") in LOW:pitch=.047
	# Stop below the high wall's eave, even on a very long extension.
	pitch=minf(pitch,maxf(.012,support.gap-.13)/run)
	return Vector3(up.x*pitch,up.y*pitch,top+.051-lo*pitch)

static func build(model:Node3D,outline:PackedVector2Array,top:float,plan:Dictionary,age:int,plot:bool,support:Dictionary={}) -> bool:
	if outline.size()<3 or plan.get("roofForm","") in ["none","battlement"]:return false
	var section := Profiles.get_section(plan.get("wallStyle","plaster"))
	var floor_poly := PackedVector2Array()
	for p in outline:
		var vertex:Vector3=model.local(p)
		floor_poly.append(Vector2(vertex.x,vertex.z))
	var reach_m := 0. if plot else reach(plan,section)
	var footprint := floor_poly
	var wall_line := floor_poly
	if not plot:
		var expansions := Geometry2D.offset_polygon(floor_poly,reach_m,Geometry2D.JOIN_MITER)
		if expansions.size()==1:footprint=expansions[0]
		var bearing := Geometry2D.offset_polygon(floor_poly,section.head*.48,Geometry2D.JOIN_MITER)
		if bearing.size()==1:wall_line=bearing[0]
		# The road-facing eave may project. Lateral edges must stop where
		# the adjoining house starts, even on a traditional rectangular lot.
		footprint=trim_shared(footprint,floor_poly,plan)
		wall_line=trim_shared(wall_line,floor_poly,plan)
	for cut:Vector3 in support.get("cuts",[]):
		# Clip the overhang, never the floor or the opposite wing of a concave plan.
		if Array(floor_poly).any(func(p:Vector2):return height(cut,p)>.002):continue
		footprint=clip(footprint,cut)
		wall_line=clip(wall_line,cut)
	if footprint.size()<3:return false
	var fields:Array[Vector3]=[]
	if support.is_empty():fields=slopes(footprint,plan,section,top+.051)
	else:fields.append(wing_plane(footprint,support,plan,top))
	if not deck(model,footprint,fields,"PlotRoof" if plot else "RoofDeck"):return false
	close_sides(model,plan,wall_line,fields,top,support.get("cuts",[]))
	var parts:=Kit.new()
	gables(parts,wall_line,fields,plan,section,top,age)
	verge(parts,footprint,fields,plan,section,reach_m,age,support.get("cuts",[]))
	ridges(parts,footprint,fields,str(plan.get("roofMat","shingle")))
	parts.install(model,"RoofCarpentry",model.texture_variant)
	return true


# Pairwise union at a common bearing height prevents intersecting hips
# between adjoining rooms. Do not span through a hole, change upper-floor
# bearings or overwrite a separately stepped roof (including Roman sheds).
static func rooms(plan:Dictionary,age:int) -> Array:
	var rooms_in:Array=plan.get("rooms",[])
	if age==0 or rooms_in.size()<2 or plan.get("upper") is Dictionary or plan.get("plotRoof",false):return rooms_in
	if plan.get("roofForm") not in ["gable","hip","earthenShed"]:return rooms_in
	if plan.get("roofMat")=="romanTile" and not Profiles.attached_row(plan):return rooms_in
	if rooms_in.any(func(r):return r.type=="round" or r.has("shedHigh") or not is_equal_approx(float(r.get("heightFactor",1)),1.)):return rooms_in
	var joined := Plan.room_polygon(rooms_in[0])
	for room:Dictionary in rooms_in.slice(1):
		var union := Geometry2D.merge_polygons(joined,Plan.room_polygon(room))
		if union.size()!=1 or union[0].size()<3:return rooms_in
		joined=union[0]
	var points:=[]
	for p in joined:points.append(Plan.dict_point(p))
	return [{"type":"free","points":points}]
