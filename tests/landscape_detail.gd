extends SceneTree
## Ground, paving, grass, crowns and rocks of the detail map.
const Ground=preload("res://scripts/ground_layers.gd")
const Paths=preload("res://scripts/detail_period_path_materials.gd")
const Painted=preload("res://scripts/painted_building_materials.gd")
const Trees=preload("res://scripts/painted_tree_models.gd")
const Meadow=preload("res://scripts/near_meadow.gd")
const Cover=preload("res://scripts/detail_ground_cover.gd")
const Scenic=preload("res://scripts/weathered_scenery.gd")
const Nature=preload("res://scripts/detail_nature_models.gd")
var checks:=0
var failures:=0

func check(ok:bool,message:String)->void:
	checks+=1
	if ok:return
	failures+=1
	push_error(message)

func _initialize()->void:
	layers()
	streets()
	grass()
	crowns()
	rocks()
	crops()
	print("LANDSCAPE_DETAIL checks=",checks," failures=",failures)
	quit(1 if failures else 0)

func layers()->void:
	for key:String in Ground.MAPS:
		var map:TextureLayered=Ground.MAPS[key]
		check(map.get_layers()==Ground.LAYERS.size() and map.get_width()==2048 and map.get_height()==2048,key+" is below the agreed detail")
		check(map.has_mipmaps(),key+" would shimmer without mipmaps")
	var notes:Dictionary=Ground.Notes.data
	var code:String=FileAccess.get_file_as_string("res://scripts/ground_layers.gdshaderinc")
	for i in Ground.LAYERS.size():
		var name:String=Ground.LAYERS[i]
		check(notes.has(name),name+" was not baked")
		check(code.contains("%s = %d."%[name.to_upper(),i]),name+" has another place in the shader")
	check(is_equal_approx(notes.gravel.metres,2.2) and is_equal_approx(notes.basalt.metres,4.),"The shader repeats the paving at another size")
	# A compressed or smoothed map would send half a stone the wrong way.
	check(Ground.CENTRES.get_image()!=null and not Ground.CENTRES.get_image().is_compressed(),"The stone centres were compressed")

func streets()->void:
	for era:Array in [[0,"earth"],[1,"gravel"],[2,"basalt"],[3,"setts"],[5,"setts"]]:
		var mat:=Paths.finish(era[0],4,1,true)
		var layer:=int(mat.get_shader_parameter("body_layer"))
		check(Ground.LAYERS[layer]==era[1],"Age %d paves with %s"%[era[0],Ground.LAYERS[layer]])
		check((float(mat.get_shader_parameter("stone_depth"))>0.)==(layer>=4),"Only laid stone is deep")
	check(Paths.finish(6,4,1,true).get_shader_parameter("body_layer")==null,"Asphalt keeps its own surface")

func grass()->void:
	for kind in ["turf","tall","herb"]:
		var mesh:=Meadow.mesh(kind)
		check(Meadow.mesh(kind+"_lite").surface_get_array_index_len(0)/3<=40,kind+" costs too much away from the camera")
		check(mesh.surface_get_array_index_len(0)/3<=140 and mesh.get_aabb().size.y<.9,kind+" is out of scale")
	for biome in ["desert","mesa","sea"]:check(float(Meadow.habit(biome)[0])==0.,biome+" has a lawn")
	var cover:=Cover.new()
	cover.set_local_trails([[Vector2(0,0),Vector2(10,0),1.,4],[Vector2(0,20),Vector2(10,20),1.,1]])
	cover.set_areas([{"x":40.,"z":0.,"rx":5.,"rz":5.}])
	check(cover.grass_left(Vector2(5,0))==0.,"Grass grows through a paved street")
	# Even lightly used footways keep their grass clear, including the tuft margin.
	check(cover.grass_left(Vector2(5,20))==0.,"Grass grows through a footway")
	check(cover.grass_left(Vector2(5,21.1))==0.,"Grass grows over a footway edge")
	check(cover.grass_left(Vector2(5,21.5))==1.,"Grass outside a footway was cleared")
	check(cover.grass_left(Vector2(5,8))==1.,"Open ground lost its grass")
	check(cover.grass_left(Vector2(42,2))==0.,"Grass grows through a house plot")
	check(cover.blocked(Vector2(5,20),.1),"The strewn plants still keep off the footway")
	cover.free()

func crowns()->void:
	for kind:String in Trees.HEIGHTS:
		for variant in 5:
			var near:=Trees.mesh_for(kind,variant,"near") as ArrayMesh
			var close:=Trees.mesh_for(kind,variant,"close") as ArrayMesh
			check(close.surface_get_array_index_len(0)>near.surface_get_array_index_len(0)*2,"%s %d has a thin crown"%[kind,variant])
			check(close.surface_get_array_index_len(0)/3<17000,"%s %d is too heavy"%[kind,variant])
			var a:=near.get_aabb().size;var b:=close.get_aabb().size
			check(b.y<a.y*1.15 and b.x<a.x*1.35 and b.z<a.z*1.35,"%s %d outgrew its clearance"%[kind,variant])
		var twig:String=Trees.COUSINS.get(kind,kind)
		for map in ["","_shape"]:check((load(Trees.TWIGS+twig+map+".webp") as Texture2D).get_height()>=2048,twig+map+" is below the agreed detail")
	# Every bush, flower and mushroom of the ground cover exists.
	const Cover_:=preload("res://scripts/detail_ground_cover.gd")
	for climate:String in Cover_.SHRUBS:
		for bush:Array in Cover_.SHRUBS[climate]:check(Cover_.mesh_for(bush[0],bush[1])!=null and Cover_.SPREADS.has(bush[0]),"%s has no %s"%[climate,bush[0]])
	for climate:String in Cover_.CARPETS:
		for low:Array in Cover_.CARPETS[climate]:check(Cover_.mesh_for(low[0],low[1])!=null,"%s has no %s"%[climate,low[0]])
	const Wild:=preload("res://scripts/wild_flora.gd")
	for flower:String in Wild.MEADOW+Wild.WOODLAND:
		var full:=Wild.mesh_for("flower_"+flower);var light:=Wild.mesh_for("flower_"+flower,true)
		check(light.surface_get_array_index_len(0)<full.surface_get_array_index_len(0),flower+" is not lighter from afar")
		check(full.get_aabb().end.y>.05 and full.get_aabb().end.y<.75,"%s stands %.2f m"%[flower,full.get_aabb().end.y])
	for mushroom:String in Wild.FUNGI:
		var high:=Wild.mesh_for(mushroom).get_aabb().end.y
		check(high>.03 and high<.20,"%s stands %.2f m"%[mushroom,high])

func crops()->void:
	const Grain=preload("res://scripts/field_grain.gd")
	for crop:String in Grain.CROPS:
		var mesh:=Grain.mesh(crop)
		var high:=mesh.get_aabb().end.y
		check(high>.4 and high<1.8,"%s stands %.2f m high"%[crop,high])
		check(mesh.surface_get_array_index_len(0)/3<=140,crop+" is too heavy to sow")

func rocks()->void:
	for kind in ["shingle","shore_boulder","shore_shelf","ledge","bank_gravel"]:
		for variant in 2:stone(Scenic.mesh_for(kind,variant),kind)
	for kind:String in Nature.NaturalSizes:
		for variant in 3:stone(Nature.rock_mesh(kind,variant),kind)

func stone(mesh:Mesh,name:String)->void:
	var faces:int=mesh.surface_get_array_len(0)/3
	check(faces>=240 and faces<4000,"%s has %d faces"%[name,faces])
	check(mesh.get_aabb().position.is_finite() and mesh.get_aabb().size.length()<12.,name+" burst")
	check(mesh.get_aabb().position.y<-.03,name+" does not sit in the ground")
