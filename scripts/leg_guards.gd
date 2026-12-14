extends RefCounted
## Fitted over the male military cuts in wardrobe_patterns. Keep the existing
## trousers, footwear, binding and hiding masks; a single two-leg surface
## accompanies the footwear when an optional style is chosen.
const SHADER=preload("res://scripts/leg_guards.gdshader")
const STYLES:=["wraps","hide","greaves","padded"]
const CACHE_SIZE:=96
const SEGMENTS:=12
static var shapes: Dictionary={}
static var palettes: Dictionary={}

static func finish(style: int,age: int,dye: String) -> ShaderMaterial:
	var key:="%d/%d/%s"%[style,age,dye]
	if palettes.has(key):return palettes[key]
	var c:=Color(dye)
	var mat:=ShaderMaterial.new()
	mat.shader=SHADER
	mat.set_shader_parameter("stroke_atlas",preload("res://assets/painted/people/costume_brushwork.png"))
	mat.set_shader_parameter("tint",Vector3(c.r,c.g,c.b))
	mat.set_shader_parameter("style",style)
	mat.set_shader_parameter("era",age)
	if palettes.size()>=CACHE_SIZE:palettes.erase(palettes.keys()[0])
	palettes[key]=mat
	return mat

static func fit(boots: MeshInstance3D,f: Dictionary,id: String) -> void:
	var pair:=boots.get_node_or_null("LegGuards") as MeshInstance3D
	var style:=STYLES.find(f.get("leg_style",""))
	if style<0 or boots.skin==null:
		if pair!=null:pair.free()
		return
	var left:=-1
	var right:=-1
	for i in boots.skin.get_bind_count():
		match str(boots.skin.get_bind_name(i)).to_lower():
			"calf_l":left=i
			"calf_r":right=i
	if left<0 or right<0:return
	# Imported Viking boots have a markedly wider toe and calf cuff.
	var width:=2 if id=="mhc_viking_boots_male" else (0 if id=="bronze_leather_shoes_male" else 1)
	var key:="%d/%d/%d/%d"%[style,width,left,right]
	if not shapes.has(key):
		if shapes.size()>=CACHE_SIZE:shapes.erase(shapes.keys()[0])
		shapes[key]=bake(style,width,left,right)
	if pair==null:
		pair=MeshInstance3D.new()
		pair.name="LegGuards"
		pair.skin=boots.skin
		pair.skeleton=NodePath("../..")
		pair.visibility_range_end=boots.visibility_range_end
		pair.visibility_range_end_margin=boots.visibility_range_end_margin
		pair.lod_bias=boots.lod_bias
		boots.add_child(pair)
	pair.mesh=shapes[key]
	pair.material_override=finish(style,int(f.leg_age),str(f.leg_dye))

# Bind-space cross sections, starting at the ankle. Both rims curl back
# into the boot. The upper fold stays below the knee in a bent stride.
const RINGS:=[
	# height, centre Z, half width, half depth
	Vector4(.154,-.086,.034,.045),
	Vector4(.143,-.086,.062,.074),
	Vector4(.164,-.086,.063,.078),
	Vector4(.227,-.086,.068,.084),
	Vector4(.295,-.083,.080,.095),
	Vector4(.369,-.083,.093,.104),
	Vector4(.406,-.078,.094,.108),
	Vector4(.417,-.076,.096,.109),
	Vector4(.405,-.078,.034,.045),
]
const HEIGHTS:=[.0,.015,.087,.31,.55,.81,.94,.985,1.]

static func bake(style: int,width: int,left: int,right: int) -> ArrayMesh:
	var vertices:=PackedVector3Array()
	var normals:=PackedVector3Array()
	var tex:=PackedVector2Array()
	var joints:=PackedInt32Array()
	var weights:=PackedFloat32Array()
	for side in [1,-1]:
		for i in RINGS.size():
			var ring: Vector4=RINGS[i]
			var t: float=HEIGHTS[i]
			var pad:=.0
			if width==2:pad=lerpf(.025,.013,t)
			elif width==0:pad=-.017*t
			if i==0 or i==RINGS.size()-1:pad=.0
			if style==3:pad+=.004
			for j in SEGMENTS+1:
				var u:=float(j)/SEGMENTS-.5
				var x:=sin(u*TAU)
				var z:=cos(u*TAU)
				var peak:=maxf(z,0.)
				var crown:=.0
				var y:=ring.x
				if style==2:
					crown=.017*pow(peak,6.)
					y+=.031*peak*peak*t*t
				elif style==1:
					y+=.019*x*t*t
				elif style==3:
					y+=.020*peak*t*t
				var center:=lerpf(.119,.125,t)
				vertices.append(Vector3(side*(center+x*(ring.z+pad)),y,ring.y+z*(ring.w+pad)+crown))
				var normal:=Vector3(side*x,-.14,z)
				if i<2:normal.y=-1.
				elif i>=7:normal.y=1.5
				normals.append(normal.normalized())
				tex.append(Vector2(u,t))
				joints.append_array(PackedInt32Array([left if side>0 else right,0,0,0]))
				weights.append_array(PackedFloat32Array([1.,0.,0.,0.]))
	var a: Array=[]
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX]=vertices
	a[Mesh.ARRAY_NORMAL]=normals
	a[Mesh.ARRAY_TEX_UV]=tex
	a[Mesh.ARRAY_BONES]=joints
	a[Mesh.ARRAY_WEIGHTS]=weights
	a[Mesh.ARRAY_INDEX]=faces([0,1,2,3,4,5,6,7,8],1)
	var mesh:=ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,a,[],{.011:faces([0,1,3,5,7,8],1),.027:faces([0,1,4,7,8],2)})
	return mesh

static func faces(rows: Array,step: int) -> PackedInt32Array:
	var idx:=PackedInt32Array()
	var stride:=SEGMENTS+1
	for side in 2:
		var first:=side*RINGS.size()*stride
		for i in rows.size()-1:
			for j in range(0,SEGMENTS,step):
				var a: int=first+rows[i]*stride+j
				var b: int=first+rows[i+1]*stride+j
				if side==0:idx.append_array(PackedInt32Array([a,b,b+step,a,b+step,a+step]))
				else:idx.append_array(PackedInt32Array([a,b+step,b,a,a+step,b+step]))
	return idx
