extends SceneTree
## Blender fittings: contact at the actual posed LOD anchors, not just AABBs.
const Form=preload("res://scripts/armour_forge_form.gd")
const Body=preload("res://scripts/armour_forge.gd")
const Hat=preload("res://scripts/helmet_forge.gd")
const Data=preload("res://scripts/forge_inlays.gd")
var checks:=0
var failed:=0

func check(ok:bool,label:String)->void:
	checks+=1
	if not ok:
		failed+=1
		printerr("FAIL: ",label)

func shoulders(width:int,side:int)->void:
	var cfg:=Body.defaults("mil_plate_cuirass")
	cfg.left_width=width
	cfg.left_height=100-width
	cfg.left_count=1 if width==0 else 5
	cfg.left_angle=100-width
	cfg.left_shape="gryphon"
	cfg=Body.clean("mil_plate_cuirass",cfg)
	var f:=Form.new()
	f.d=cfg
	f.shoulder_side=side
	for i in Form.BONES.size():f.rig[Form.BONES[i]]=i
	f.draw_shoulder(side)
	# Lookup each middle foot by its shader UV. The adjacent plate edge is
	# drawn at the same bind position with the same four bone influences.
	var roots:=0
	for i in f.vertices.size():
		if roundi(f.colours[i].r*16)!=Form.SIGIL or f.uv[i]!=Vector2(.5,0.):continue
		var shared:=false
		for j in i:
			if roundi(f.colours[j].r*16)!=Form.SHOULDER or f.vertices[j]!=f.vertices[i]:continue
			shared=f.far_indices.has(j) and f.far_indices.has(i)
			for k in 4:
				if f.joints[i*4+k]!=f.joints[j*4+k] or f.weights[i*4+k]!=f.weights[j*4+k]:shared=false
			if shared:break
		check(shared,"Vane foot locked to cap in both LODs")
		roots+=1
	check(roots==3,"Three complete feather anchors")

func crests(style:String,tilt:int,size:int,near:bool)->void:
	var f:=Hat.new()
	f.configure("dome","open",{"ornament":style,"angle":tilt,"size":size,"ornament_shift":tilt})
	f.tier=2 if near else 0
	var anchor:=f.ornament_origin()
	var count:=0
	var radius:=.016
	if style=="plume":
		f.draw_plume()
		anchor+=Basis(Vector3.RIGHT,f.angle*.57)*Vector3.UP*.032
		count=Data.PLUME_TRIS.size()/4 if near else Data.PLUME_FAR_TRIS.size()/4
		radius=.022
	else:
		f.draw_brush(style=="transverse")
		anchor+=Vector3.UP*.026
		count=Data.BRUSH_TRIS.size()/4 if near else Data.BRUSH_FAR_TRIS.size()/4
	var minimum:=INF
	for i in range(f.xyz.size()-count*3,f.xyz.size()):
		minimum=minf(minimum,anchor.distance_to(f.xyz[i]))
	check(minimum<radius,"Seated "+style+" at tilt "+str(tilt)+" size "+str(size))

func _initialize()->void:
	# This checks the workshop and cuts of the later ages; the new ones are in heritage_attire.gd.
	load("res://scripts/attire.gd").enabled=false
	for value in [0,50,100]:
		for side in [-1,1]:shoulders(value,side)
		for ornament in ["plume","brush","transverse"]:
			for size in [0,100]:
				for near in [false,true]:crests(ornament,value,size,near)
	for style in ["rolled","gorget","shawl","fan"]:
		for width in [0,100]:
			var f:=Form.new()
			f.d=Body.defaults("mil_plate_cuirass")
			f.d.collar_style=style
			f.d.chest_width=width
			f.d.collar=100-width
			f.draw_collar()
			var near_only:=0
			for i in f.indices:
				if i not in f.far_indices and f.uv[i]==Vector2.ZERO and roundi(f.colours[i].r*16)==Form.SIGIL:
					near_only+=1
			check(near_only==0 if style=="rolled" else near_only>0,"Clasp gated by folded collar "+style)
	print("FORGE_INLAYS checks=",checks," failures=",failed)
	quit(1 if failed>0 else 0)
