extends RefCounted
## Dimensioned Blender parts adapted to the editable wall spans. Y up, +Z out.
## One indexed material per group, with two lighter index lists for distance.
const Catalog=preload("res://data/house_editor_catalog.json")
const Plan=preload("res://scripts/house_plan_geometry.gd")
const Profiles=preload("res://scripts/envelope_profiles.gd")
const Entry=preload("res://scripts/stone_house_entry.gd")
const Library=preload("res://assets/domestic/early/early_parts.glb")
const Atlas=preload("res://assets/domestic/early/craft.png")
const Paint=preload("res://scripts/early_craft.gdshader")
const STAIN=["fff3df","d3c3a9","d0b596","e2dacf","eec398","ebd6b7","fff6df","baa38f"]
static var sources:Dictionary={}
static var materials:Dictionary={}
static var straw_materials:Dictionary={}
static var clay_materials:Dictionary={}
const Straw=preload("res://scripts/early_thatch.gdshader")
const STRAW=["d6bd9f","f7e3c9","cabb99","dcb98b","f2dcba","e5cc99","d6c6a9","d5c1a8"]

static func reed(texture:Texture2D,variation:int)->Material:
	var idx:=posmod(variation,STRAW.size())
	if not straw_materials.has(idx):
		var m:=ShaderMaterial.new()
		m.shader=Straw
		m.set_shader_parameter("surface_fields",preload("res://assets/domestic/shell/surface_fields.png"))
		m.set_shader_parameter("craft",Atlas)
		m.set_shader_parameter("painted_reed",texture)
		m.set_shader_parameter("tint",Color(STRAW[idx]))
		straw_materials[idx]=m
	return straw_materials[idx]

static func earth(original:StandardMaterial3D,variation:int)->StandardMaterial3D:
	var i:=posmod(variation,STAIN.size())
	if not clay_materials.has(i):
		var m:=original.duplicate() as StandardMaterial3D
		m.albedo_color=Color(STAIN[i]) * Color("dcc1a7")
		m.heightmap_scale=1.28
		m.set_meta("painted_depth",.0256)
		clay_materials[i]=m
	return clay_materials[i]

var sets:Array=[[],[],[]]

static func enabled(plan:Dictionary,age:int)->bool:
	return age in [0,1] and Catalog.data.catalog.has(str(plan.get("id",""))) and not plan.get("upperLevel",false) and not OS.get_cmdline_user_args().has("--classic-homes")

static func init_sources()->void:
	if sources.is_empty():
		var lib:=Library.instantiate()
		for o:MeshInstance3D in lib.find_children("*","MeshInstance3D",true,false):
			if o.mesh and o.mesh.get_surface_count()==1:sources[str(o.name)]=o.mesh
		lib.free()

static func finish(variant:int)->Material:
	var idx:=posmod(variant,STAIN.size())
	if not materials.has(idx):
		var m:=ShaderMaterial.new()
		m.shader=Paint
		m.set_shader_parameter("surface_fields",preload("res://assets/domestic/shell/surface_fields.png"))
		m.set_shader_parameter("craft",Atlas)
		m.set_shader_parameter("stain",Color(STAIN[idx]))
		materials[idx]=m
	return materials[idx]

func add(id:String,at:Vector3,axes:Basis,scale:Vector3,level:=1)->void:
	if scale.length_squared()<.0001 or absf(axes.determinant())<.00001:return
	sets[level].append([id,Transform3D(axes*Basis.from_scale(scale),at)])

func between(a:Vector3,b:Vector3,width:=1.,level:=0)->void:
	var axis:=a.direction_to(b)
	if axis.is_zero_approx():return
	var right:=axis.cross(Vector3.BACK if absf(axis.y)>.9 else Vector3.UP).normalized()
	add("FramePole",a,Basis(right,axis,right.cross(axis)),Vector3(width,a.distance_to(b),width),level)

func install(owner_node:Node3D,label:String,stage:int,variant:int,reach:float)->void:
	init_sources()
	var builder:=SurfaceTool.new()
	builder.begin(Mesh.PRIMITIVE_TRIANGLES)
	var cuts:Array[int]=[]
	var count:=0
	for group:Array in sets:
		for piece:Array in group:
			var src:Mesh=sources.get(piece[0])
			if not src:continue
			builder.append_from(src,0,piece[1])
			count+=src.surface_get_array_index_len(0)
		cuts.append(count)
	if count==0:return
	var arr:=builder.commit_to_arrays()
	var idx:PackedInt32Array=arr[Mesh.ARRAY_INDEX]
	var lods:Dictionary={}
	if cuts[1]>0 and cuts[1]<idx.size():lods[.026]=idx.slice(0,cuts[1])
	if cuts[0]>0 and cuts[0]<cuts[1]:lods[.070]=idx.slice(0,cuts[0])
	var m:=ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arr,[],lods,Mesh.ARRAY_FLAG_COMPRESS_ATTRIBUTES)
	m.surface_set_material(0,finish(variant))
	var ob:=MeshInstance3D.new()
	ob.name=label
	ob.mesh=m
	ob.set_meta("early_stage",stage)
	ob.set_meta("early_parts",true)
	if reach>0:
		ob.visibility_range_end=reach
		ob.visibility_range_end_margin=3.
	owner_node.add_child(ob)

static func allowed(plan:Dictionary,pt:Vector2,margin:=.0)->bool:
	for key in ["yard","plot"]:
		if plan.get(key) is Array and plan[key].size()>2:
			var poly:=PackedVector2Array()
			for q in plan[key]:poly.append(Plan.point(q))
			if not Geometry2D.is_point_in_polygon(pt,poly):return false
			if margin>0:
				for side in Plan.edges(poly):
					if Plan.closest(pt,side.a,side.b).distance_to(pt)<margin:return false
	return true

static func build(model:Node3D,plan:Dictionary,spans:Array,frames:Array,age:int,variant:int)->void:
	var kit=load("res://scripts/early_house_kit.gd")
	var feet=kit.new()
	var timbers=kit.new()
	var ornaments=kit.new()
	var path=kit.new()
	var accents:=0
	var index:=0
	for span:Dictionary in spans:
		if span.group!="outer" or not (span.has("outward") or span.has("early_normal")) or not span.has("top"):continue
		var n:Vector3=span.get("outward",span.get("early_normal",Vector3.ZERO))
		if n.length_squared()<.5 or Profiles.shared(plan,Vector2(n.x,n.z)):continue
		var a:Vector3=model.local(span.a)
		var b:Vector3=model.local(span.b)
		var length:=a.distance_to(b)
		var axis:=Vector3.UP.cross(n).normalized()
		var basis:=Basis(axis,Vector3.UP,n)
		var h:float=span.top
		if length<.16 or h<.2:continue
		var face:Vector3=(a+b)*.5+n*float(model.wall_thickness(span))*.5
		var count:=clampi(roundi(length/.975),1,16)
		var step:=length/count
		var slot:=str(span.get("type",""))
		var has_base:bool=age==0 or (age==1 and plan.get("base","none")!="none")
		var yh:=minf(.91,h*1.03)
		for j in count:
			var p:=face+axis*((j+.5)*step-.5*length)
			if slot!="door" and has_base:
				# Keep the entire threshold and the lower sill clear.
				var height_factor:=yh if slot!="window" else minf(.43,yh)
				feet.add("Plinth"+str(posmod(index+variant,3)),p-n*(.047 if age==0 else .031),basis,Vector3(step*.992,height_factor,.81),0 if j%2==0 else 1)
			if age==1 and h>2.16 and not span.curved:
				# Paint in metre-wide repeats on uninterrupted lintel bands.
				var top:=h-.245
				if slot!="window" or top>model.window_band(1,span.opening.get("style","hole"),h,true).y+.13:
					ornaments.add("Paint"+str(posmod(variant+1,2)),p+n*.032+Vector3.UP*top,basis,Vector3(step,.84,1),1)
			index+=1
		if slot!="" or span.curved or length<.48:continue
		if age==1 and h>1.55:
			var bays:=maxi(1,ceili(length/2.5))
			for j in range(1,bays):
				var mid:=face+axis*(length-.16)*(float(j)/bays-.5)
				timbers.add("BoundPost",mid+n*.021,basis,Vector3(.88,h-.04,.88),1)
		elif age==0 and length>.7:
			for j in count:
				var p:=face+axis*((j+.5)*step-.5*length)
				timbers.add("BoundPost",p,basis,Vector3(.79,h,.79),1)
	for frame:Dictionary in frames:
		if accents>=6:break
		if frame.opening.get("type")!="door" or not (frame.has("outward") or frame.has("early_normal")) or frame.points.size()<2:continue
		var a:Vector2=frame.points[0]
		var b:Vector2=frame.points[1]
		for pt:Vector2 in frame.points:
			for other:Vector2 in frame.points:
				if pt.distance_squared_to(other)>a.distance_squared_to(b):a=pt;b=other
		var width:=a.distance_to(b)/Plan.PX_PER_M
		var center:Vector3=model.local((a+b)*.5)
		var n:Vector3=frame.get("outward",frame.get("early_normal",Vector3.ZERO))
		if frame.curved and plan.rooms.size()==1 and plan.rooms[0].type=="round":
			n=(center-model.local(Plan.point(plan.rooms[0].a))).normalized()
		var direction:=Vector2(n.x,n.z)
		if width<.48 or width>2.65 or n.length_squared()<.5 or Profiles.shared(plan,direction):continue
		var axis:=Vector3.UP.cross(n).normalized()
		var basis:=Basis(axis,Vector3.UP,n)
		var h:float=frame.height
		var style:=str(frame.opening.get("style",""))
		var lintel:=Entry.head(style,h) if age==0 else minf(1.78,h-.13)
		var midpoint:Vector2=Plan.point(frame.opening.point)
		accents+=1
		var face:=center+n*(.217 if age==1 else .23)
		var can_reach:=allowed(plan,midpoint+direction*.48*Plan.PX_PER_M)
		if can_reach:
			feet.add("Foot",center+n*.27,basis,Vector3(width+.12,.41,1.10),0)
		for side in [-1,1]:
			var p:Vector3=face+axis*(width*.5+.092)*side
			timbers.add("BoundPost",p,basis,Vector3(1.05,lintel+.085,1.08),0)
			for level in [.28,lintel-.113,lintel-.016]:
				timbers.add("Binding",p+Vector3.UP*level,basis,Vector3(1.08,.75,1.08),2)
		timbers.add("Lintel",face+Vector3.UP*(lintel+.09),basis,Vector3(width+.5,1.01,1.01),0)
		if age==0:
			ornaments.add("BonePendant",face+n*.09+Vector3.UP*(lintel+.112),basis,Vector3(.84,.24,.8),2)
		elif h>=2.12 and can_reach and allowed(plan,midpoint+direction*Plan.PX_PER_M*.98,.04):
			ornaments.add("Canopy",face+Vector3.UP*(lintel+.305),basis,Vector3(width+.44,.74,.675),0)
		for side in [-1,1]:
			var along:float=side*(width*.5+(.88 if age==1 and side==1 else .43))
			var at:=midpoint+Vector2(axis.x,axis.z)*along*Plan.PX_PER_M
			var clear:=true
			for opening:Dictionary in plan.get("openings",[]):
				if opening==frame.opening:continue
				if Plan.point(opening.point).distance_to(at)<.85*Plan.PX_PER_M:clear=false
			if not clear:continue
			var surface:Vector3=face+axis*along
			if frame.curved:
				var offset:=Vector3.ZERO
				if plan.rooms[0].type!="round":continue
				var origin:Vector3=model.local(Plan.point(plan.rooms[0].a))
				offset=(surface-origin).normalized()
				surface=origin+offset*(float(plan.rooms[0].r)/Plan.PX_PER_M+.107)
				basis=Basis(Vector3.UP.cross(offset),Vector3.UP,offset)
			elif not spans.any(func(s):return s.group=="outer" and not s.has("opening") and Plan.closest(at,s.a,s.b).distance_to(at)<3 and minf(s.a.distance_to(at),s.b.distance_to(at))>.16*Plan.PX_PER_M):continue
			if age==1 and h>1.85:
				ornaments.add("Banner"+str(1 if variant%2 else 3),surface+n*.046+Vector3.UP*(lintel-.014),basis,Vector3(.426,.86,1),1)
			else:
				ornaments.add("Bower",surface+n*.123+Vector3.UP*(1.053 if frame.curved else h-.08),basis,Vector3(.54,.9,1),2)
			var foot_at:=at+direction*.498*Plan.PX_PER_M
			if not allowed(plan,foot_at,14):continue
			if plan.get("items",[]).any(func(item):return Plan.point(item.point).distance_to(foot_at)<.61*Plan.PX_PER_M):continue
			if age==1:
				if side==1:continue # Leave the sweep of the outward opening door clear.
				var plant:=center+axis*along+n*.493
				path.add("Vessel",plant,basis,Vector3.ONE*.85,1)
				path.add("Herbs",plant+Vector3.UP*.38,basis,Vector3.ONE*1.24,2)
			else:
				path.add("Herbs",surface+n*.17,basis,Vector3.ONE*1.12,2)
	feet.install(model,"EarlyFoundation",0,variant,43.)
	timbers.install(model,"EarlyStructure",1,variant,54.)
	# Plantings and doorway fittings share the tint, ranges and stage.
	for tier in 3:ornaments.sets[tier].append_array(path.sets[tier])
	ornaments.install(model,"EarlyWeaving",3,variant,28.)

# Follow the exact low eave surface, including the raised door and any windows.
# No closure over smoke vents, even on a small resized or rotated hut.
func gable(sample:Callable,length:float,side:int,vents:Array,design:Dictionary)->void:
	# Two rakes, willow binding over each course, a split timber capping the seam.
	var bays:=maxi(2,roundi(length/1.26))
	var clear:=func(a:Vector3,b:Vector3)->bool:
		for vent in vents:
			if Plan.closest(vent,Vector2(a.x,a.z),Vector2(b.x,b.z)).distance_to(vent)<.36:return false
		return true
	for end in [0.,1.]:
		for i in 6:
			var a:Vector3=sample.call(end,i/6.)+Vector3.UP*.085
			var b:Vector3=sample.call(end,(i+1)/6.)+Vector3.UP*.085
			if clear.call(a,b):between(a,b,1.3,0)
		var lower:Vector3=sample.call(end,.86)
		var tip:Vector3=sample.call(end,1.)
		var scale:=.11 if str(design.id) in ["hall","barracks"] else .035
		between(lower+Vector3.UP*.088,tip+lower.direction_to(tip)*scale+Vector3.UP*.081,1.37,0)
	if side<0:return
	for i in bays:
		var a:Vector3=sample.call(float(i)/bays,1.)+Vector3.UP*.074
		var b:Vector3=sample.call(float(i+1)/bays,1.)+Vector3.UP*.074
		if not clear.call(a,b):continue
		between(a,b,1.72,0)
		var t:=a.direction_to(b)
		var cross_axis:=t.cross(Vector3.UP).normalized()
		for q in [-.05,.01,.07]:
			add("Binding",a.lerp(b,.48)+t*q,Basis(cross_axis,t,cross_axis.cross(t)),Vector3(.85,.51,.85),2)

func eave(model:Node3D,sample:Callable,length:float,variant:int)->void:
	var count:=clampi(ceili(length/.48),8,78)
	for j in count:
		var s:float=(float(j)+.5)/count
		var p:Vector3=sample.call(s,0.)
		var left:Vector3=sample.call(float(j)/count,0.)
		var right:Vector3=sample.call(float(j+1)/count,0.)
		var up:Vector3=sample.call(s,.087)-p
		var axis:=left.direction_to(right)
		var normal:=axis.cross(up).normalized()
		if normal.y<0:axis=-axis;normal=-normal
		if up.length()<.068 or absf(axis.y)>.60:continue
		if model.roof_vents.any(func(v):return Vector2(p.x,p.z).distance_to(v)<.55):continue
		var basis:=Basis(axis,up.normalized(),normal)
		var w:=left.distance_to(right)
		add("ReedLip",p+normal*.051,basis,Vector3(w*1.03,up.length()*1.34,.86),1)
		var l:Vector3=sample.call(float(j)/count,.043)+Vector3.UP*.096
		var r:Vector3=sample.call(float(j+1)/count,.043)+Vector3.UP*.096
		var tangent:=l.direction_to(r)
		var up_axis:=normal.cross(tangent).normalized()
		add("ReedCord",(l+r)*.5,Basis(tangent,up_axis,tangent.cross(up_axis)),Vector3(l.distance_to(r),.56,.56),2)
	# Lashings bridge the courses, ending below the vent collar.
	for row in [0.37,0.70]:
		var steps:=36 if row<.5 else 24
		for i in steps:
			var a:Vector3=sample.call(float(i)/steps,row)+Vector3.UP*.077
			var b:Vector3=sample.call(float(i+1)/steps,row)+Vector3.UP*.077
			if model.roof_vents.any(func(v):return Vector2(a.x,a.z).distance_to(v)<.55 or Vector2(b.x,b.z).distance_to(v)<.55):continue
			var t:=a.direction_to(b)
			var m:=t.cross(Vector3.UP).normalized()
			add("ReedCord",(a+b)*.5,Basis(t,m.cross(t),m),Vector3(a.distance_to(b),1.04,1.04),2)
	install(model,"EarlyThatch",2,variant,38.)

## Do not touch the editor model. Keep the actual roof deck, walls, door frames,
## path and courtyard wall at every range. The world-map LOD is independent.
static func set_ranges(root:Node3D,work_yard:=false)->void:
	for child in root.get_children():
		var reach:=0.
		var tag:=str(child.name)
		if tag.begins_with("ReedEaveFringe"):reach=26.
		elif tag.begins_with("OverlappingReedCourses"):reach=53.
		elif tag.begins_with("RoofRafterEnds") or tag=="DwellingWindowReveals":reach=46.
		elif work_yard and tag.begins_with("Item_") and tag.trim_prefix("Item_") in Plan.SHELTERS:reach=126.
		elif work_yard and tag in ["Item_kiln","Item_oven","Item_trough","Item_rack","Item_periodDrying","Item_periodPottery","Item_workbench","Item_logs"]:reach=88.
		elif tag.begins_with("Item_") or tag.begins_with("HouseholdYard_"):reach=58.
		elif tag in ["DwellingRubble","FacadeFittings"]:reach=72.
		if reach<=0.:continue
		var parts:=child.find_children("*","MeshInstance3D",true,false)
		if child is MeshInstance3D:parts.append(child)
		for p:MeshInstance3D in parts:
			if p.visibility_range_end==0 or p.visibility_range_end>reach:
				p.visibility_range_end=reach
				p.visibility_range_end_margin=3.0
