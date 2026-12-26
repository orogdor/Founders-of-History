extends RefCounted

## Hand props are built in one common body space. Share immutable meshes
## across actors, including the intricate pieces, never a node or a pose.
const M=preload("res://scripts/mythic_creature_motion.gd")
const Camp=preload("res://scripts/folk_camp.gd")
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

static func chips(root:Node3D,mat:Material,size:float)->void:
	var spray:=joint(root,"Chips")
	var mesh:=M.box(Vector3(.058,.034,.11)*size)
	for i in 6:M.part(spray,mesh,mat,Vector3.ZERO)

## A tool or work piece from assets/mythic/tools (tools/mythic_assets/toolbox.py) in the common body space.
static func tool(root:Node3D,name:String,label:="",size:=1.)->MeshInstance3D:
	var piece:=Camp.tool(name)
	piece.name=label if not label.is_empty() else name.capitalize().replace(" ","")
	piece.scale=Vector3.ONE*size
	root.add_child(piece)
	return piece

static func build(root:Node3D,key:String)->void:
	var bone:=M.material(Color("a87d45"))
	var brass:=M.material(Color("b47625"),.48)
	var stone:=M.painted(Color("918985"),"stone")
	match key:
		"blade":
			tool(root,"blade","Knife")
			tool(root,"whetstone","Whetstone")
		"scrape":
			tool(joint(root,"Scraper"),"scraper")
		"find":
			tool(joint(root,"Find"),"find")
		"cast_stone":
			tool(root,"shot","Shot")
		"stomp":
			var ground:=joint(root,"Gravel")
			for i in 12:tool(ground,"pebble","Pebble%d"%i)
		"chop","smash":
			var weapon:=joint(root,"Grip")
			tool(weapon,"axe" if key=="chop" else "maul")
			chips(root,bone if key=="chop" else stone,1. if key=="chop" else 1.55)
		"hammer":
			tool(joint(root,"Grip"),"hammer")
			tool(root,"anvil")
			chips(root,brass,.58)
		"push","shoulder":
			tool(joint(root,"Stone"),"boulder","",.65 if key=="push" else .4)
		"logs":
			tool(joint(root,"Logs"),"logs")
		"bucket":
			var bucket:=joint(root,"Pail")
			tool(bucket,"pail")
			var level:=M.part(bucket,M.cylinder(.176,.012,.176,18),water(),Vector3(0,-.165,0))
			level.name="Water"
			var stream:=M.part(root,M.cylinder(.032,1.,.046,9),water(),Vector3.ZERO)
			stream.name="Stream"
		"gear":
			tool(joint(root,"Wheel"),"cog")
		"snare":
			tool(joint(root,"Loop"),"loop")
		"drum":
			tool(joint(root,"Drum"),"drum")
			for label:String in ["Left","Right"]:tool(joint(root,label),"drumstick")
		"feast","eat_bowl":
			tool(joint(root,"Bowl"),"bowl")
			tool(root,"bite","Bite",1.45 if key=="feast" else 1.)
		"saw":
			tool(joint(root,"Bench"),"bench")
			tool(joint(root,"Saw"),"saw")
			chips(root,bone,.42)
		"pick","harvest":
			tool(joint(root,"Sprig"),"sprig")
			if key=="harvest":
				tool(joint(root,"Basket"),"basket")
				tool(root,"fruit","Fruit")
		"signal":
			tool(joint(root,"Horn"),"horn")

static var wet:StandardMaterial3D
static func water()->StandardMaterial3D:
	if wet==null:
		wet=StandardMaterial3D.new()
		wet.albedo_color=Color(.13,.22,.24,.86)
		wet.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
		wet.roughness=.08
		wet.metallic_specular=.6
	return wet
