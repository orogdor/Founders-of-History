extends RefCounted
## Standing crops at their real size. The designed field is a small plan that is
## stretched over the plot; its plants stand for the crop on the design table
## and from afar, these stalks replace them in the detail map.
const PAINT=preload("res://scripts/near_meadow.gdshader")
const REACH:=78.0
## height, stalk colour, ear colour, ear length, awn length, rows per metre
const CROPS:={
	"barley":[.82,"9f9a78","ada482",.075,.13,3.2],
	"wheat":[1.08,"a09873","b1a47b",.085,.03,3.2],
	"rye":[1.42,"949774","a7a27e",.105,.05,3.2],
	"beans":[.62,"5f7f3c","6c8a44",0.,0.,2.2],
}
static var meshes:Dictionary={}
static var material:ShaderMaterial

static func mesh(crop:String)->ArrayMesh:
	if meshes.has(crop):return meshes[crop]
	var rule:Array=CROPS[crop]
	var r:=RandomNumberGenerator.new()
	r.seed=hash(crop)
	var v:=PackedVector3Array();var n:=PackedVector3Array();var c:=PackedColorArray();var ix:=PackedInt32Array()
	var strip:=func(points:Array,half:float,side:Vector3,tone:Color,from:float,to:float)->void:
		var first:=v.size()
		for k in points.size():
			var t:=float(k)/(points.size()-1)
			var w:float=half*(1. if points.size()==2 else sin(PI*(.12+.80*t)))
			tone.a=lerpf(from,to,t)
			for s:float in [-1.,1.]:
				v.append(points[k]+side*w*s);n.append((Vector3.UP+side*s*.4).normalized());c.append(tone)
			if k>0:
				var q:=first+k*2
				ix.append_array([q-2,q-1,q,q-1,q+1,q])
	for b in (4 if crop=="beans" else 5):
		var a:=TAU*b*.382+r.randf()
		var ray:=Vector3(cos(a),0,sin(a));var side:=Vector3(-ray.z,0,ray.x)
		var root:=ray*r.randf_range(.01,.09)
		var high:float=rule[0]*r.randf_range(.84,1.08)
		var lean:=ray*high*r.randf_range(.03,.16)
		var tone:=Color(rule[1]).lerp(Color(rule[2]),r.randf()*.6).srgb_to_linear()
		var top:=root+lean+Vector3.UP*high
		strip.call([root,root+lean*.3+Vector3.UP*high*.55,top],.0042,side,tone,0.,.8)
		if crop=="beans":
			for k in 5:
				var at:=root.lerp(top,.25+k*.17);var way:=ray.rotated(Vector3.UP,k*2.4)
				strip.call([at,at+way*.07+Vector3.UP*.03,at+way*.15],.034,Vector3(-way.z,0,way.x),tone.lightened(.05*k),.4,.9)
			continue
		for k in 2:
			var at:=root+lean*.2*(k+1)+Vector3.UP*high*(.24+.26*k);var way:=ray.rotated(Vector3.UP,2.1*k+1.)
			strip.call([at,at+way*.08+Vector3.UP*.07,at+way*.19+Vector3.DOWN*.02],.0075,Vector3(-way.z,0,way.x),tone,.3,.7)
		# Nodding ear: two crossed spindles, then the awns.
		var axis:=(lean.normalized()*.55+Vector3.UP*.8).normalized()
		var ear:=Color(rule[2]).srgb_to_linear()*r.randf_range(.92,1.12)
		for turn in 2:
			var s:=side if turn==0 else axis.cross(side).normalized()
			strip.call([top,top+axis*rule[3]*.5,top+axis*rule[3]],.0085,s,ear,.8,1.)
		for k in 3:
			var way:=(axis+side*(k-1)*.22).normalized()
			strip.call([top+axis*rule[3]*.55,top+axis*rule[3]*.7+way*rule[4]],.0011,side,ear.lightened(.12),.9,1.)
	var arrays:=[];arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX]=v;arrays[Mesh.ARRAY_NORMAL]=n;arrays[Mesh.ARRAY_COLOR]=c;arrays[Mesh.ARRAY_INDEX]=ix
	var result:=ArrayMesh.new()
	result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	meshes[crop]=result
	return result

## Sow the ready field of `model` in the space of `view`.
static func sow(view:Node3D,model:Node3D,height_at:Callable)->Node3D:
	var plan:Node3D=model.get_child(0)
	var crop:=str(plan.get_meta("field_crop",""))
	if not CROPS.has(crop):return null
	if material==null:
		material=ShaderMaterial.new()
		material.shader=PAINT
		material.set_shader_parameter("reach",REACH)
	var rect:Rect2=plan.get_meta("field_bounds")
	var pose:=view.global_transform.affine_inverse()*plan.global_transform
	var size:=Vector2(rect.size.x*pose.basis.x.length(),rect.size.y*pose.basis.z.length())
	# The balk is drawn at the scale of the stretched plan.
	var inner:=size-Vector2(pose.basis.x.length(),pose.basis.z.length())*.98
	if inner.x<1. or inner.y<1.:return null
	var east:=pose.basis.x.normalized();var south:=pose.basis.z.normalized()
	var middle:=pose*Vector3(rect.get_center().x,0,rect.get_center().y)
	var rows:=clampi(int(inner.y*float(CROPS[crop][5])),1,110)
	var along:=clampi(int(inner.x*4.6),1,220)
	while rows*along>8000:along-=1
	var r:=RandomNumberGenerator.new()
	r.seed=hash(Vector2i(middle.x*8.,middle.z*8.))
	# Heights on a coarse grid: the field itself follows the same ground.
	var gx:=clampi(ceili(inner.x/2.5),1,40);var gz:=clampi(ceili(inner.y/2.5),1,40)
	var high:=PackedFloat32Array()
	for z in gz+1:
		for x in gx+1:
			var p:=middle+east*(float(x)/gx-.5)*inner.x+south*(float(z)/gz-.5)*inner.y
			high.append(height_at.call(p.x,p.z))
	var root:=Node3D.new()
	root.name="FieldGrain"
	var half:=Vector2i(2 if inner.x>18. else 1,2 if inner.y>18. else 1)
	var lists:={}
	for row in rows:
		for k in along:
			if r.randf()<.05:continue
			var u:=clampf((k+r.randf())/along,0.,.9999);var w:=clampf((row+.5+r.randf_range(-.16,.16))/rows,0.,.9999)
			var a:=mini(int(u*gx),gx-1);var b:=mini(int(w*gz),gz-1)
			var fu:=u*gx-a;var fw:=w*gz-b;var i:=b*(gx+1)+a
			var y:=lerpf(lerpf(high[i],high[i+1],fu),lerpf(high[i+gx+1],high[i+gx+2],fu),fw)
			var p:=middle+east*(u-.5)*inner.x+south*(w-.5)*inner.y
			var turn:=r.randf()*TAU;var big:=r.randf_range(.86,1.10)*(1.+.07*sin(p.x*.5)*sin(p.z*.43))
			var tone:=r.randf_range(.88,1.12)*(1.+.08*sin(p.x*.23+p.z*.31))
			var cell:=Vector2i(int(u*half.x),int(w*half.y))
			if not lists.has(cell):lists[cell]=PackedFloat32Array()
			lists[cell].append_array([cos(turn)*big,0.,sin(turn)*big,p.x,0.,big,0.,y+.03,-sin(turn)*big,0.,cos(turn)*big,p.z,tone,tone,tone,1.])
	for cell:Vector2i in lists:
		var many:=MultiMesh.new()
		many.transform_format=MultiMesh.TRANSFORM_3D
		many.use_colors=true
		many.mesh=mesh(crop)
		many.instance_count=lists[cell].size()/16
		many.buffer=lists[cell]
		var node:=MultiMeshInstance3D.new()
		node.multimesh=many
		node.material_override=material
		node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		node.visibility_range_end=REACH+30.
		root.add_child(node)
	return root
