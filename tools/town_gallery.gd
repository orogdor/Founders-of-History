extends "res://tools/early_village.gd"
const Cat=preload("res://data/house_editor_catalog.json")
const Steps=preload("res://scripts/early_house_build.gd")
const Kit=preload("res://scripts/early_house_kit.gd")
const SPECIAL=["house","house@1","courtyard_house","bronze_noble_house"]
var pos:Dictionary={}
var field:Node3D
var trees:Array=[]
var water:MeshInstance3D
var coordinates:Array=[]
var view:=View.new()
func prepare()->void:
	setup()
	root.size=Vector2i(1050,700)
	camera.fov=32
	camera.environment.fog_density=.0031
	camera.environment.tonemap_exposure=.853
	sun.directional_shadow_max_distance=67.
	for node in stage.get_children():
		if node==camera or node==sun:continue
		if node is MeshInstance3D:
			if not node.mesh is PlaneMesh:field=node
			continue
		trees.append(node)
		coordinates.append(node.position)
	water=MeshInstance3D.new()
	water.mesh=PlaneMesh.new()
	water.mesh.size=Vector2(90,90)
	var surf:=ShaderMaterial.new()
	surf.shader=Shader.new()
	surf.shader.code="""shader_type spatial;
		varying vec2 world;
		void vertex(){world=(MODEL_MATRIX*vec4(VERTEX,1.)).xz;}
		float wave(vec2 p){
			return sin(p.x*3.+sin(p.y*6.))*sin(p.y*20.+sin(p.x*4.))*.33+sin(p.y*44.+p.x*10.+sin(p.x*9.))*.2+sin(p.y*68.-p.x*17.+sin(p.x*24.))*.1;
		}
		void fragment(){
			vec2 w=world+vec2(.34*sin(world.y*.92),.28*sin(world.x*.95));
			float f=wave(w), t=.5+.3*sin(w.x*.94+w.y*.37)+f*.48;
			ALBEDO=mix(vec3(.015,.07,.104),vec3(.039,.165,.158),t)+.096*pow(max(0.,f*1.6),5.);
			NORMAL=normalize(NORMAL + (VIEW_MATRIX*vec4(f*.13,0.,wave(w.yx)*.21,0.)).xyz);
			ROUGHNESS=.42; SPECULAR=.2;
		}"""
	water.material_override=surf
	stage.add_child(water)
func frame(wrapper:Node3D,key:String)->void:
	var high:=0.
	var low:=0.
	var maximum:=Vector3(-1e6,-1e6,-1e6)
	var minimum:=-maximum
	var angle:float={"fisher":-.48,"fisher@1":-.48,"courtyard_house":-.46,"bronze_noble_house":.47,"house":.363,"house@1":.445,"bridge":.95,"dock":.98,"dock@1":.98,"harbor":-.45}.get(key,.53)
	var up_angle:float=.36 if key=="house" else .4 if key=="house@1" else .48
	var kind=key.get_slice("@",0)
	if kind in ["well","story_circle","field","flax_farm","vegetable_garden","quarry","watch_site","pasture","claypit","archery","dock","bridge","bronze_town"]:up_angle=.62
	if kind in ["watchtower","stonetower","gatehouse"]:up_angle=.31
	var aim:=Vector3(sin(angle)*cos(up_angle),sin(up_angle),cos(angle)*cos(up_angle))
	var basis:=Basis.looking_at(-aim,Vector3.UP)
	var local:=basis.transposed()
	var vs:=PackedVector3Array()
	var nodes=wrapper.find_children("*","MeshInstance3D",true,false)
	if wrapper is MeshInstance3D:nodes.append(wrapper)
	for node:MeshInstance3D in nodes:
		if node.mesh==null or not node.is_visible_in_tree() or node.name.contains("Smoke") or node.name.contains("Vapor"):continue
		var b:=node.get_aabb()
		var t:=node.global_transform
		for i in 8:
			var p:=t*b.get_endpoint(i)
			maximum=maximum.max(p)
			minimum=minimum.min(p)
		for j in node.mesh.get_surface_count():
			var points=node.mesh.surface_get_arrays(j)[Mesh.ARRAY_VERTEX]
			if points==null:continue
			var stride:=maxi(1,floori(points.size()/3200.))
			var m:=Transform3D(local,Vector3.ZERO)*t
			for i in range(0,points.size(),stride):
				if kind=="dock" and (t*points[i]).y<-.12:continue
				vs.append(m*points[i])
	if vs.is_empty():print("EMPTY ",key);return
	var cx:=0.
	var cy:=0.
	var cz:=0.
	var slope:=tan(deg_to_rad(camera.fov)*.5)
	var scale:=1.
	for k in 4:
		var x1:=-1e8
		var x0:=1e8
		var y1:=-1e8
		var y0:=1e8
		if k==0:
			cz=-999999.
			for v in vs:cz=maxf(cz,maxf(abs(v.x)/1.5,abs(v.y))/slope+v.z)
		for v in vs:
			var d:=maxf(.05,(cz-v.z)*slope)
			x1=maxf(x1,(v.x-cx)/(1.5*d))
			x0=minf(x0,(v.x-cx)/(1.5*d))
			y1=maxf(y1,(v.y-cy)/d)
			y0=minf(y0,(v.y-cy)/d)
		var distance:=cz-(local*((minimum+maximum)*.5)).z
		cx+=.5*(x1+x0)*1.5*slope*distance
		cy+=.5*(y1+y0)*slope*distance
		if k<3:
			scale=maxf((x1-x0)*.5/.873,(y1-y0)*.5/.818)
			cz+=distance*(scale-1.)*.87
	camera.global_transform=Transform3D(basis,basis*Vector3(cx,cy,cz))
	var middle:=(minimum+maximum)*.5
	var extent:=maxf(maximum.x-minimum.x,maximum.z-minimum.z)
	var wide:=maxf(.75,extent*.122)
	field.visible=kind not in ["dock","harbor","bridge"]
	field.scale=Vector3(wide,minf(wide,1.3),wide)
	field.position=Vector3(middle.x,0,middle.z)
	var adjustment:=maxf(.86,extent*.128)
	for i in trees.size():
		var p:Vector3=coordinates[i]
		var behind:=Vector3(p.x,-.16,p.z*1.25)
		behind=behind.rotated(Vector3.UP,angle)
		trees[i].position=Vector3(middle.x+behind.x*adjustment,-.14,middle.z+behind.z*adjustment)
	water.visible=kind in ["dock","harbor","bridge"]
	water.position=Vector3(0,.01,0)
	if kind=="harbor":water.position.z=45.0
	if kind in ["bridge","dock"]:water.position.y=-.086 if kind=="dock" else .042
	if kind in ["bridge","dock"]:
		for tree in trees:tree.position-=Vector3.UP*18.
	stage.get_child(2).position.y= -1.6 if kind in ["bridge","dock"] else -.018
	print("BOX ",key," ",minimum," ",maximum," ",camera.position)
func capture_picture(key:String)->void:
	await process_frame
	await RenderingServer.frame_post_draw
	var im:=root.get_texture().get_image()
	var err:=im.save_jpg(dest.path_join(key+".jpg"),.936)
	if err!=OK:
		push_error("Could not save gallery image "+key)
		quit(1)
	print("SHOT ",key," ",err," ",im.get_size())
func run()->void:
	var args:=OS.get_cmdline_user_args()
	dest=args[0]
	var mode=args[1]
	if mode!="audit":
		var err:=DirAccess.make_dir_recursive_absolute(dest)
		if err!=OK:
			push_error("Cannot create output directory "+dest)
			quit(1)
			return
		prepare()
	var keys:Array=SPECIAL.duplicate()
	for k in Cat.data.catalog:
		if int(Cat.data.catalog[k].get("era",0)) in [0,1] and not k in keys:keys.append(k)
	var i:=0
	var hits:=0
	for key in keys:
		var age:=Period.age_of(key)
		var typ:String=key.get_slice("@",0)
		var plan:=Period.get_plan(key)
		if mode=="first" and not key in SPECIAL:continue
		if mode=="rest" and key in SPECIAL:continue
		if mode=="list" and not args.slice(2).has(key):continue
		if mode in ["one","two"] and (key in SPECIAL or age!=(0 if mode=="one" else 1)):continue
		if mode!="audit":print("RENDERING ",key)
		var b:=view.create_designed_building(typ,age,{},1,1)
		if b==null:print("SKIP ",key);continue
		if mode=="audit":root.add_child(b)
		else:stage.add_child(b)
		var yes:=Steps.supported(b)
		var extra:=1 if b.has_meta("early_parts") else 0
		for n in b.find_children("*","MeshInstance3D",true,false):
			if n.has_meta("early_parts"):extra+=1
		var check:=false
		if yes:
			var settings:=Steps.prepare(b,plan)
			if mode!="audit":
				Steps.update(settings,1.)
				frame(b,key)
			for progress in [.12,.4,.7,.95]:
				Steps.update(settings,progress)
				if progress==.4:check=settings.stage==1 and (settings.has("fort") or settings.has("dock") or (settings.has("site") and not settings.groups[1].is_empty() and settings.groups[1][0].visible) or (is_instance_valid(settings.get("frame")) and settings.frame.visible))
				if mode!="audit":await capture_picture(key+"-"+str(roundi(progress*100)))
			if check and extra>0:hits+=1
		elif mode!="audit":frame(b,key)
		if mode!="audit":await capture_picture(key)
		print("TEST ",key," ",age," ",yes," ",extra," ",check," ",Kit.enabled(plan,age))
		b.free()
		i+=1
	print("RESULT ",i," ",hits)
	view.free()
	Model.clear_cache()
	if is_instance_valid(stage):stage.free()
	quit()
