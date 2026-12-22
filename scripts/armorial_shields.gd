extends RefCounted
## A shared mesh for each silhouette, one surface and a simpler distant LOD.
## Teams, paint, bindings and individual emblems are material overrides.
const Rules=preload("res://scripts/wardrobe_issue.gd")
const Match=preload("res://scripts/match_setup.gd")
const DEFAULTS:={"bronze_spearman":"oval","bronze_axeman":"round","infantry":"oval","javelinman":"round","man_at_arms":"heater"}
const SIZE:={"round":Vector2(.345,.345),"oval":Vector2(.314,.443),"kite":Vector2(.312,.477),"heater":Vector2(.349,.402)}
static var meshes: Dictionary={}
static var paints: Dictionary={}
static var stripped: Dictionary={}

static func shape_for(kind: String,spec: Dictionary) -> String:
	if kind not in Rules.SHIELD_UNITS:return ""
	var choice:=str(spec.get("shield",""))
	return choice if choice in Rules.style_options(kind,"shield",spec) else str(DEFAULTS[kind])

static func paint(kind: String,team: int,spec: Dictionary) -> ShaderMaterial:
	var dye:=Match.tint(team)
	var mark:=str(spec.get("shield_mark",spec.get("armour_mark","")))
	var code:=Rules.MOTIFS.find(mark)+1
	var age:=Rules.era_of(kind)
	var edging:=str(spec.get("edging",""))
	var trim:=Color(str(Rules.EDGE_COLOUR.get(edging,"845132")))
	var shiny: bool=spec.get("surface","")=="burnished"
	var base:=Color("d59047") if age==1 else Color("8fa4af")
	if age>1 and spec.get("surface","")=="darkened":base=Color("657083")
	var timber:=age==1 or code==0
	var pointed:=shape_for(kind,spec)=="kite"
	var key:="%s:%s:%s:%d:%s:%s:%s"%[dye.to_html(),trim.to_html(),base.to_html(),code,shiny,timber,pointed]
	if not paints.has(key):
		var mat:=ShaderMaterial.new()
		mat.shader=preload("res://scripts/armorial_shield.gdshader")
		mat.set_shader_parameter("armour_plates",preload("res://assets/painted/people/weave_house.png"))
		mat.set_shader_parameter("hide_paint",preload("res://assets/painted/people/leather.webp"))
		mat.set_shader_parameter("timber_paint",preload("res://assets/painted/wood.webp"))
		mat.set_shader_parameter("tincture",Color.from_hsv(dye.h,clampf(dye.s*.84+.11,.23,.69),.55))
		mat.set_shader_parameter("wood_face",timber)
		mat.set_shader_parameter("pointed",pointed)
		mat.set_shader_parameter("border",trim.darkened(.16))
		mat.set_shader_parameter("leaf",Color(["f0d091","ffce6b","f0eee3","f4d293"][code]))
		mat.set_shader_parameter("metal",base)
		mat.set_shader_parameter("polished",shiny)
		mat.set_shader_parameter("mark",code)
		paints[key]=mat
	return paints[key]

static func mesh_for(shape: String) -> ArrayMesh:
	if not SIZE.has(shape):return null
	if not meshes.has(shape):meshes[shape]=Board.new().make(shape)
	return meshes[shape]

static func visual(kind: String,team: int,spec: Dictionary) -> MeshInstance3D:
	var age:=Rules.era_of(kind)
	var heritage:=preload("res://scripts/heritage_arms.gd")
	if heritage.Attire.on(age) and heritage.ISSUE.has(kind):return heritage.shield(kind,age,team,spec)
	var shape:=shape_for(kind,spec)
	if shape.is_empty():return null
	var visual_mesh:=MeshInstance3D.new()
	visual_mesh.name="ArmorialShield"
	visual_mesh.mesh=mesh_for(shape)
	visual_mesh.material_override=paint(kind,team,spec)
	return visual_mesh

## These authored boards have a distinct shield_face primitive plus a rim
## sharing a surface with the left sleeve. Keep the sleeve and all other gear.
static func replace(model: Node3D,skeleton: Skeleton3D,kind: String,team: int,spec: Dictionary) -> void:
	if kind not in Rules.SHIELD_UNITS and not (preload("res://scripts/attire.gd").on(Rules.era_of(kind)) and preload("res://scripts/heritage_arms.gd").ISSUE.has(kind)):return
	var bone:=skeleton.find_bone("forearm_L")
	if bone<0:return
	var gear:=model.find_child("SoldierGear",true,false) as MeshInstance3D
	if gear==null or gear.mesh==null or gear.skin==null:return
	var key:=gear.mesh.get_instance_id()
	var rider:=kind not in Rules.SHIELD_UNITS
	if not stripped.has(key):stripped[key]=strip_board(gear,skeleton,bone,rider)
	if stripped[key]==null:return
	var board:=visual(kind,team,spec)
	if board==null:return
	gear.mesh=stripped[key]
	# A rider's gear layer also holds the horse, so it stays at every distance.
	gear.set_meta("armorial_mounted" if rider else "armorial_rebuilt",true)
	var attachment:=BoneAttachment3D.new()
	attachment.name="ArmorialBoard"
	attachment.bone_name="forearm_L"
	skeleton.add_child(attachment)
	attachment.add_child(board)
	# Tilt follows the split soldier's existing left forearm bind frame.
	var normal:=Vector3(.53,-.78,-.32).normalized()
	var tangent:=Vector3(.16,-.49,.85).cross(normal).normalized()
	board.transform=Transform3D(Basis(tangent,normal.cross(tangent),normal),Vector3(.106,-.303,-.067))
	if kind in ["javelinman","bronze_axeman"]:board.scale*=.91

## The detailed body has its own shoulders, elbows and shorter reach.
## Use its *actual* left palm. The chest frame keeps the painted face upright
## while the wrist rolls through idle, walking and the raised-wall pose.
static func attach_near(model: Node3D,rig: Variant,detail_distance: float) -> void:
	var far:=model.find_child("ArmorialShield",true,false) as MeshInstance3D
	if far==null or not rig.index.has("hand_L") or not rig.index.has("chest"):return
	var sk: Skeleton3D=rig.skeleton
	var grip: Node3D=rig.grip_frame("hand_L")
	var torso: Node3D=rig.prop_frame("chest")
	var fitted:=FittedShield.new()
	fitted.name="FittedShield"
	fitted.mesh=far.mesh
	fitted.material_override=far.material_override
	fitted.hand=rig.index.hand_L
	fitted.chest=rig.index.chest
	fitted.palm=grip.position
	fitted.mount=torso.basis.scaled(far.scale/1.66)*Basis(Vector3.UP,.085)
	grip.free();torso.free()
	far.visibility_range_begin=detail_distance
	far.visibility_range_begin_margin=3.
	fitted.visibility_range_end=detail_distance
	fitted.visibility_range_end_margin=3.
	sk.add_child(fitted)
	sk.skeleton_updated.connect(fitted.follow)
	fitted.follow()

class FittedShield extends MeshInstance3D:
	var hand: int
	var chest: int
	var palm: Vector3
	var mount: Basis

	func follow() -> void:
		var sk:=get_parent() as Skeleton3D
		var b:=sk.get_bone_global_pose(chest).basis*mount
		var center:=sk.get_bone_global_pose(hand)*palm
		# Center of the right-hand loop, as seen from the painted front.
		transform=Transform3D(b,center-b*Vector3(.088,.025,-.121))

static func strip_board(gear: MeshInstance3D,skeleton: Skeleton3D,bone: int,painted:=false) -> ArrayMesh:
	var skin:=gear.skin
	var bind:=-1
	for i in skin.get_bind_count():
		if skin.get_bind_bone(i)==bone or skin.get_bind_name(i)==skeleton.get_bone_name(bone):
			bind=i;break
	if bind<0:return null
	var face:=-1
	var source:=gear.mesh
	for s in source.get_surface_count():
		var material:=source.surface_get_material(s)
		if material!=null and material.resource_name=="shield_face":face=s
	if face<0 and not painted:return null
	var out:=ArrayMesh.new()
	var pose:=skin.get_bind_pose(bind)
	for s in source.get_surface_count():
		if s==face:continue
		var arrays:=source.surface_get_arrays(s)
		var points: PackedVector3Array=arrays[Mesh.ARRAY_VERTEX]
		var joints=arrays[Mesh.ARRAY_BONES];var weights=arrays[Mesh.ARRAY_WEIGHTS]
		var indices=arrays[Mesh.ARRAY_INDEX]
		if joints!=null and weights!=null and indices!=null and not indices.is_empty():
			var stride:=int(joints.size()/maxi(1,points.size()))
			var keep:=PackedInt32Array()
			for i in range(0,indices.size(),3):
				var on_arm:=true;var outside:=false
				for corner in 3:
					var v: int=indices[i+corner]
					var at:=v*stride
					if int(joints[at])!=bind or float(weights[at])<.95:
						on_arm=false;break
					var p:=pose*points[v]
					if p.x*p.x+p.z*p.z>.061*.061 or p.y<-.27:outside=true
				if on_arm and outside:continue
				keep.append(indices[i]);keep.append(indices[i+1]);keep.append(indices[i+2])
			if keep.is_empty():continue
			arrays[Mesh.ARRAY_INDEX]=keep
		out.add_surface_from_arrays(source.surface_get_primitive_type(s),arrays)
		out.surface_set_material(out.get_surface_count()-1,source.surface_get_material(s))
	return out if out.get_surface_count()>0 else null

class Board:
	var positions:=PackedVector3Array()
	var normals:=PackedVector3Array()
	var uv:=PackedVector2Array()
	var data:=PackedVector2Array()
	var triangles:=PackedInt32Array()
	var distant:=PackedInt32Array()
	var half: Vector2

	func point(p: Vector3,n: Vector3,zone: float,radius:=0.) -> int:
		positions.append(p);normals.append(n.normalized())
		uv.append(Vector2(p.x,p.y)/half*.5+Vector2(.5,.5))
		data.append(Vector2(radius,zone))
		return positions.size()-1

	func contour(shape: String) -> PackedVector2Array:
		var result:=PackedVector2Array()
		if shape=="round" or shape=="oval":
			for i in 32:result.append(Vector2.from_angle(TAU*i/32.-PI*.5)*half)
		else:
			var side: Array
			if shape=="kite":
				side=[Vector2(0,-1),Vector2(.21,-.78),Vector2(.48,-.46),Vector2(.72,-.12),Vector2(.91,.18),Vector2(1,.42),Vector2(.98,.61),Vector2(.91,.75),Vector2(.76,.87),Vector2(.55,.95),Vector2(.28,.99),Vector2(0,1)]
			else:
				side=[Vector2(0,-1),Vector2(.29,-.84),Vector2(.54,-.66),Vector2(.76,-.43),Vector2(.9,-.17),Vector2(.97,.09),Vector2(1,.41),Vector2(1,.94),Vector2(.68,.89),Vector2(.36,.908),Vector2(0,1)]
			for p: Vector2 in side:result.append(p*half)
			for i in range(side.size()-2,0,-1):result.append(side[i]*Vector2(-1,1)*half)
		return result

	func ring(path: PackedVector2Array,r: float,z: float,zone: float,slope: float) -> PackedInt32Array:
		var indices:=PackedInt32Array()
		for q: Vector2 in path:
			var p:=q*r
			var n:=q.normalized()
			indices.append(point(Vector3(p.x,p.y,z),Vector3(n.x*sin(slope),n.y*sin(slope),cos(slope)),zone,r))
		return indices

	func stitch(a: PackedInt32Array,b: PackedInt32Array,idx: PackedInt32Array,reverse:=false) -> void:
		for i in a.size():
			var j:=(i+1)%a.size()
			if reverse:idx.append_array([a[i],b[i],b[j],a[i],b[j],a[j]])
			else:idx.append_array([a[i],b[j],b[i],a[i],a[j],b[j]])

	func fan(center: int,loop: PackedInt32Array,idx: PackedInt32Array,reverse:=false) -> void:
		for i in loop.size():
			var j:=(i+1)%loop.size()
			if reverse:idx.append_array([center,loop[i],loop[j]])
			else:idx.append_array([center,loop[j],loop[i]])

	func rivet(center: Vector3,r: float) -> void:
		var rim:=PackedInt32Array()
		for k in 6:
			var d:=Vector2.from_angle(k*TAU/6.)
			var n:=Vector3(d.x,d.y,.5)
			rim.append(point(center+Vector3(d.x,d.y,0)*r,n,4.))
		fan(point(center+Vector3(0,0,r*.82),Vector3.BACK,4.),rim,triangles)

	# Padded leather loops on the reverse, only present at close distance.
	func loop(x: float) -> void:
		var last:=PackedInt32Array()
		for q: Vector2 in [Vector2(-.158,.006),Vector2(-.105,-.121),Vector2(.065,-.121),Vector2(.13,.006)]:
			var row:=PackedInt32Array()
			for i in 6:
				var p:=Vector2.from_angle(i*TAU/6.)
				var n:=Vector3(p.x,0,-p.y)
				row.append(point(Vector3(x,q.x,q.y)+n*.018,n,5.))
			if not last.is_empty():stitch(last,row,triangles,true)
			last=row

	func make(shape: String) -> ArrayMesh:
		half=SIZE[shape]
		var path:=contour(shape)
		var front:=point(Vector3(0,0,.043),Vector3.BACK,0.)
		var inner:=ring(path,.5,.034,0.,.13)
		var face:=ring(path,.93,.005,0.,.23)
		fan(front,inner,triangles);stitch(inner,face,triangles)
		var inset:=ring(path,.93,.005,3.,-.53)
		var lip:=ring(path,.945,.014,3.,-.62)
		stitch(inset,lip,triangles)
		var crown:=ring(path,.945,.014,2.,-.24)
		var bevel:=ring(path,.982,.012,2.,.3)
		var outer:=ring(path,1.,.002,2.,1.15)
		stitch(crown,bevel,triangles);stitch(bevel,outer,triangles)
		var edge:=ring(path,1.,-.029,2.,1.68)
		stitch(outer,edge,triangles)
		var rear:=ring(path,.97,-.038,2.,2.82)
		stitch(edge,rear,triangles)
		var back:=ring(path,.97,-.038,1.,PI)
		var back_center:=point(Vector3(0,0,.004),Vector3.FORWARD,1.)
		fan(back_center,back,triangles,true)
		loop(-.088);loop(.088)
		# The suggested distance is a geometric tolerance, not a hard camera cut.
		fan(front,face,distant);stitch(crown,edge,distant);fan(back_center,back,distant,true)
		stitch(inset,lip,distant);stitch(edge,rear,distant)
		# Physical highlights around the edge; no extra per-rivet draw calls.
		for i in range(0,path.size(),2):
			var at:=path[i]*.857
			rivet(Vector3(at.x,at.y,.009),.0105)
		var boss:=PackedVector2Array()
		var rad:=.066 if shape in ["round","oval"] else .044
		for i in 16:boss.append(Vector2.from_angle(TAU*i/16.)*rad)
		var foot:=ring(boss,1.11,.041,3.,1.45)
		var rim:=ring(boss,1.,.051,3.,.75)
		stitch(rim,foot,triangles)
		var gold:=ring(boss,1.,.051,4.,.78)
		var inside:=ring(boss,.81,.057,4.,.12)
		stitch(inside,gold,triangles)
		var dome:=ring(boss,.81,.057,2.,1.32)
		var shoulder:=ring(boss,.61,.077,2.,.83)
		stitch(shoulder,dome,triangles)
		fan(point(Vector3(0,0,.088),Vector3.BACK,2.),shoulder,triangles)
		var arrays:=[];arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX]=positions;arrays[Mesh.ARRAY_NORMAL]=normals
		arrays[Mesh.ARRAY_TEX_UV]=uv;arrays[Mesh.ARRAY_TEX_UV2]=data
		arrays[Mesh.ARRAY_INDEX]=triangles
		var mesh:=ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays,[],{.034:distant})
		return mesh
