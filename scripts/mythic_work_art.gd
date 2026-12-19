extends RefCounted

## Hand props are built in one common body space. Share immutable meshes
## across actors, including the intricate pieces, never a node or a pose.
const M=preload("res://scripts/mythic_creature_motion.gd")
static var scenes:Dictionary={}

static func spawn(key:String)->Node3D:
	if not scenes.has(key):
		var template:=Node3D.new()
		template.name="Activity_"+key
		build(template,key)
		own(template,template)
		var packed:=PackedScene.new()
		var result:=packed.pack(template)
		template.free()
		assert(result==OK)
		scenes[key]=packed
	return scenes[key].instantiate() as Node3D

static func own(parent:Node,root:Node)->void:
	for child in parent.get_children():
		child.owner=root
		own(child,root)

static func joint(root:Node3D,label:String)->Node3D:
	var pivot:=Node3D.new()
	pivot.name=label
	root.add_child(pivot)
	return pivot

static func hoop(root:Node3D,r:float,gauge:float,mat:Material,at:Vector3)->MeshInstance3D:
	var mesh:=TorusMesh.new()
	mesh.inner_radius=r-gauge
	mesh.outer_radius=r+gauge
	mesh.rings=18
	mesh.ring_segments=5
	return M.part(root,mesh,mat,at)

# Combine repeated fittings and staves per material, keeping only the
# animated pivots separate. Do this once, before the prototype is packed.
static func batch(root:Node3D)->void:
	var groups:Dictionary={}
	for child in root.get_children():
		if child is MeshInstance3D:
			var mat:Material=child.material_override
			if not groups.has(mat):
				var surface:=SurfaceTool.new()
				surface.begin(Mesh.PRIMITIVE_TRIANGLES)
				groups[mat]=surface
			groups[mat].append_from(child.mesh,0,child.transform)
			child.free()
	for mat:Material in groups:M.part(root,groups[mat].commit(),mat,Vector3.ZERO)

static func rock(root:Node3D,r:float)->void:
	var grey:=M.painted(Color("554f49"),"stone")
	var quartz:=M.painted(Color("808177"),"stone")
	var ball:=M.part(root,M.sphere(r),grey,Vector3.ZERO)
	ball.scale=Vector3(1.02,1.,.98)
	for i in 6:
		var a:=i*1.04
		var point:=Vector3(.28*sin(2.*a),cos(a),sin(a))*.88*r
		var seam:=M.part(root,M.sphere(.17*r),quartz,point)
		seam.scale=Vector3(1.8,1.,.87)
		seam.rotation.x=a
	batch(root)

static func chips(root:Node3D,mat:Material,size:float)->void:
	var spray:=joint(root,"Chips")
	var mesh:=M.box(Vector3(.058,.034,.11)*size)
	for i in 6:M.part(spray,mesh,mat,Vector3.ZERO)

static func build(root:Node3D,key:String)->void:
	var oak:=M.painted(Color("ad7950"),"bark")
	var dark:=M.painted(Color("694127"),"bark")
	var leather:=M.painted(Color("925a3e"),"hide")
	var bone:=M.material(Color("a87d45"))
	var brass:=M.material(Color("b47625"),.48)
	var iron:=M.material(Color("636273"),.45)
	var stone:=M.painted(Color("918985"),"stone")
	match key:
		"blade":
			var tool:=M.tool_mesh("blade",1.58)
			tool.name="Knife"
			root.add_child(tool)
			var whet:=M.part(root,M.box(Vector3(.104,.068,.25)),stone,Vector3.ZERO)
			whet.name="Whetstone"
		"scrape":
			var scraper:=joint(root,"Scraper")
			M.part(scraper,M.cylinder(.034,.65,.034,9),oak,Vector3.ZERO).rotation.z=PI*.5
			for side:float in [-1.,1.]:
				M.part(scraper,M.cylinder(.047,.14,.047,8),leather,Vector3(side*.255,0,0)).rotation.z=PI*.5
			var edge:=PackedVector2Array([Vector2(-.18,0),Vector2(-.16,-.079),Vector2(0,-.106),Vector2(.16,-.079),Vector2(.18,0)])
			M.part(scraper,M.prism(edge,.041),bone,Vector3(0,0,.026)).rotation.x=-.69
			batch(scraper)
		"find":
			var gem:=joint(root,"Find")
			var glass:=M.material(Color("368982"),.38)
			M.part(gem,M.cylinder(.093,.043,.093,10),brass,Vector3.ZERO)
			for side:float in [-1.,1.]:
				M.part(gem,M.cylinder(.070,.036,.048,6),glass,Vector3(0,side*.036,0)).rotation.x=PI if side<0. else 0.
			batch(gem)
		"cast_stone":
			var shot:=M.part(root,M.sphere(.102),stone,Vector3.ZERO)
			shot.name="Shot"
			shot.scale=Vector3(1.,.92,1.15)
		"stomp":
			var ground:=joint(root,"Gravel")
			var pebble:=M.sphere(.044)
			for i in 12:M.part(ground,pebble,stone if i%2==0 else dark,Vector3.ZERO)
		"chop","smash":
			var weapon:=M.tool_mesh("axe" if key=="chop" else "club",1.58)
			weapon.name="Grip"
			root.add_child(weapon)
			for i in 3:M.part(weapon,M.cylinder(.051,.034),leather,Vector3(0,-.46+i*.082,0))
			if key=="smash":
				# A flint head with two rawhide lashings.
				M.part(weapon,M.sphere(.2),stone,Vector3(0,.64,0)).scale=Vector3(1.05,1.3,1.)
				for y:float in [.54,.70]:hoop(weapon,.19,.021,leather,Vector3(0,y,0))
			chips(root,bone if key=="chop" else stone,1. if key=="chop" else 1.55)
		"hammer":
			var tool:=M.tool_mesh("hammer",1.45)
			tool.name="Grip"
			root.add_child(tool)
			M.part(root,M.cylinder(.31,.77,.24,10),dark,Vector3(0,.385,.94))
			hoop(root,.26,.025,iron,Vector3(0,.63,.94))
			M.part(root,M.box(Vector3(.64,.13,.32)),stone,Vector3(0,.825,.94))
			M.part(root,M.box(Vector3(.57,.05,.106)),brass,Vector3(.10,.92,.94))
			chips(root,brass,.58)
		"push","shoulder":
			rock(joint(root,"Stone"),.65 if key=="push" else .4)
		"logs":
			var bundle:=joint(root,"Logs")
			for i in 5:
				var p:=Vector3(0,.115*sin(i*TAU/5.),.115*cos(i*TAU/5.))
				M.part(bundle,M.cylinder(.082,.83+.05*cos(i),.071,8),oak if i%2==0 else dark,p).rotation.z=PI*.5
				for sign_:float in [-1.,1.]:
					M.part(bundle,M.cylinder(.057,.014,.055,8),bone,p+Vector3(sign_*(.414+.025*cos(i)),0,0)).rotation.z=PI*.5
			for x:float in [-.27,.27]:hoop(bundle,.189,.025,leather,Vector3(x,0,0)).rotation.z=PI*.5
			batch(bundle)
		"bucket":
			var bucket:=joint(root,"Pail")
			M.part(bucket,M.cylinder(.146,.29,.187,12),oak,Vector3(0,-.327,0))
			for i in 12:
				var a:=i*TAU/12.
				var board:=M.part(bucket,M.box(Vector3(.083,.32,.022)),oak if i%2==0 else dark,Vector3(.16*sin(a),-.3,.16*cos(a)))
				board.rotation=Vector3(.13,a,0)
			for y:float in [-.21,-.414]:hoop(bucket,.197+.13*y,.016,iron,Vector3(0,y,0))
			for x:float in [-.184,.184]:M.part(bucket,M.cylinder(.014,.22),iron,Vector3(x,-.11,0))
			M.part(bucket,M.cylinder(.026,.395),dark,Vector3.ZERO).rotation.z=PI*.5
			batch(bucket)
			var water:=M.material(Color("367092"),.6)
			var level:=M.part(bucket,M.cylinder(.172,.017,.172,14),water,Vector3(0,-.15,0))
			level.name="Water"
			var stream:=M.part(root,M.cylinder(.035,1.,.047),water,Vector3.ZERO)
			stream.name="Stream"
		"gear":
			var gear:=joint(root,"Wheel")
			hoop(gear,.167,.041,brass,Vector3.ZERO)
			M.part(gear,M.cylinder(.064,.12),iron,Vector3.ZERO)
			M.part(gear,M.cylinder(.037,.135),brass,Vector3.ZERO)
			for i in 12:
				var a:=i*TAU/12.
				var p:=Vector3(sin(a),0,cos(a))
				M.part(gear,M.box(Vector3(.054,.064,.068)),brass,p*.211).rotation.y=a
				if i%2==0:M.part(gear,M.box(Vector3(.036,.035,.15)),brass,p*.097).rotation.y=a
			batch(gear)
		"snare":
			var loop:=joint(root,"Loop")
			hoop(loop,.28,.021,bone,Vector3.ZERO)
			M.part(loop,M.cylinder(.031,.12),leather,Vector3(.274,0,0)).rotation.x=PI*.5
		"drum":
			var body:=joint(root,"Drum")
			M.part(body,M.cylinder(.23,.52,.33,12),leather,Vector3(0,.26,0))
			M.part(body,M.cylinder(.34,.04,.33,12),bone,Vector3(0,.54,0))
			for i in 12:
				var a:=i*TAU/12.
				var rope:=M.part(body,M.cylinder(.011,.53),bone,Vector3(.285*sin(a),.28,.285*cos(a)))
				rope.rotation=Vector3(.18,a,.22 if i%2==0 else -.22)
			hoop(body,.33,.024,dark,Vector3(0,.52,0))
			hoop(body,.237,.024,dark,Vector3(0,.04,0))
			batch(body)
			for label:String in ["Left","Right"]:
				var stick:=joint(root,label)
				M.part(stick,M.cylinder(.019,.43),oak,Vector3(0,.09,0))
				M.part(stick,M.sphere(.049),leather,Vector3(0,.3,0))
		"feast","eat_bowl":
			var bowl:=joint(root,"Bowl")
			M.part(bowl,M.cylinder(.14,.155,.264,12),dark,Vector3(0,-.08,0))
			hoop(bowl,.262,.015,oak,Vector3.ZERO)
			for i in 8:
				var a:=i*2.39
				var food:=M.part(bowl,M.sphere(.077),bone if i%3==0 else leather,Vector3(.15*sin(a),.015+.025*sin(i),.15*cos(a)))
				food.scale=Vector3(1.14,.86,.81)
			batch(bowl)
			var bite:=M.part(root,M.sphere(.118 if key=="feast" else .074),bone,Vector3.ZERO)
			bite.name="Bite"
		"saw":
			var bench:=joint(root,"Bench")
			for x:float in [-.48,.46]:
				for z:float in [.62,.98]:
					M.part(bench,M.box(Vector3(.083,.88,.086)),dark,Vector3(x,.41,z)).rotation.z=signf(x)*.12
			M.part(bench,M.box(Vector3(1.43,.14,.56)),oak,Vector3(0,.84,.80))
			M.part(bench,M.box(Vector3(.24,.09,.96)),dark,Vector3(.32,.954,.73))
			batch(bench)
			var saw:=joint(root,"Saw")
			M.part(saw,M.box(Vector3(.033,.14,.83)),iron,Vector3(0,0,.46))
			M.part(saw,M.box(Vector3(.074,.21,.17)),oak,Vector3(0,.06,0)).rotation.x=.23
			for i in 12:
				M.part(saw,M.box(Vector3(.03,.046,.046)),iron,Vector3(0,-.074,.095+.065*i)).rotation.x=PI*.25
			batch(saw)
			chips(root,bone,.42)
		"pick","harvest":
			var sprig:=joint(root,"Sprig")
			M.part(sprig,M.cylinder(.025,.43,.01),dark,Vector3(0,.215,0))
			for i in 9:
				var a:=i*2.399
				var leaf:=M.part(sprig,M.sphere(.074),M.material(Color("6f9033") if i%2==0 else Color("36501e")),Vector3(.105*sin(a),.16+i*.037,.105*cos(a)))
				leaf.scale=Vector3(.64,.32,1.92)
				leaf.rotation=Vector3(-.25,a,0)
			batch(sprig)
			if key=="harvest":
				var basket:=joint(root,"Basket")
				M.part(basket,M.cylinder(.14,.28,.219,12),oak,Vector3(0,.14,0))
				for i in 6:hoop(basket,.148+i*.014,.015,bone,Vector3(0,.035+.048*i,0))
				var berry:=M.material(Color("953328"))
				for i in 11:
					M.part(basket,M.sphere(.06),berry,Vector3(.145*sin(i*2.39),.282+.026*cos(i),.145*cos(i*2.39)))
				batch(basket)
				var fruit:=M.part(root,M.sphere(.065),berry,Vector3.ZERO)
				fruit.name="Fruit"
		"signal":
			var horn:=joint(root,"Horn")
			var p:=Vector3.ZERO
			for i in 6:
				var r:=.03+i*i*.004
				var angle:=i*.2
				var up:=Vector3(0,sin(angle),cos(angle))
				M.part(horn,M.cylinder(r,.14,.03+(i+1)*(i+1)*.004,10),bone if i!=2 else dark,p+up*.067).rotation.x=PI*.5-angle
				p+=up*.134
			hoop(horn,.172,.022,brass,p).rotation.x=PI*.5-1.
			M.part(horn,M.cylinder(.154,.012,.154,10),dark,p+Vector3(0,.011,.007)).rotation.x=PI*.5-1.
			batch(horn)
