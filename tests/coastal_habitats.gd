extends SceneTree

const Coast=preload("res://scripts/coastal_habitats.gd")
const Flora=preload("res://scripts/coastal_flora.gd")
const Fauna=preload("res://scripts/habitat_fauna.gd")
const Gather=preload("res://scripts/gather_rules.gd")
const Fishery=preload("res://scripts/fishery.gd")
const Cover=preload("res://scripts/detail_ground_cover.gd")
var failures:=0

func check(ok:bool,message:String)->void:
	if not ok:
		failures+=1
		push_error(message)

func check_reed_cover()->void:
	var heights:=[]
	heights.resize(81)
	heights.fill(.42)
	var counts:={}
	for tile:Vector2i in [Vector2i(30,3),Vector2i(50,3)]:
		var kind:=Coast.kind(Coast.local_at(tile,Vector2.ZERO),347)
		var cover:=Cover.new()
		cover.setup(tile.x,tile.y,"sea",heights,[],1.0,PackedVector4Array(),[],347,true)
		cover.set_areas([{"x":0.0,"z":0.0,"rx":10.0,"rz":10.0}])
		while cover.current<cover.jobs.size():cover._process(.016)
		for job:Dictionary in cover.jobs:
			if job.name!="rush":continue
			counts[kind]=job.count
			for i in job.points.size():
				check(not cover.blocked(job.points[i],job.radii[i]),"Reeds intrude into cleared plot")
		cover.free()
	check(int(counts.get(3,0))>=1400 and int(counts.get(2,0))>0 and int(counts.get(2,0))*2<int(counts.get(3,0)),"Reedbed and mudflat density: "+str(counts))

func _initialize()->void:
	check(Coast.GROUND_TEXTURE.get_width()>=864 and Coast.GROUND_TEXTURE.get_width()==Coast.GROUND_TEXTURE.get_height(),"Missing nine coastal surface tiles")
	check_reed_cover()
	var profiles:={}
	for x in range(-620,5000,3):
		var p:=Vector2(x,190)
		profiles[Coast.kind(p,347)]=true
		check(is_zero_approx(Coast.relief(p,.72,347)),"Geology displaced sea level")
		check(absf(Coast.relief(p,6,347)-Coast.relief(p+Vector2(.01,0),6,347))<.1,"Discontinuous coastal land height")
	check(profiles.size()==9,"Missing coastal biome")
	check(Coast.section(4,6,Vector2.ZERO)>Coast.section(6,6,Vector2.ZERO),"Bank and rock shore must have different silhouettes")
	var tile:=Vector2i(26,14)
	check(Coast.local_at(tile,Vector2(112.5,0)).is_equal_approx(Coast.local_at(tile+Vector2i.RIGHT,Vector2(-112.5,0))),"District border resets the coastal profile")
	for name:String in Flora.TYPES:
		var mesh:=Flora.mesh_for(name)
		check(mesh!=null and mesh.get_surface_count()==1 and mesh.get_aabb().size.y>(.06 if name=="alpine_bloom" else .1),"Missing vegetation geometry "+name)
		var mat:ShaderMaterial=mesh.surface_get_material(0)
		check(mat.shader.code.contains("founders_wind.gdshaderinc") and (name=="juniper" or float(mat.get_shader_parameter("sway"))>0.0),"Missing wind in "+name)
	check(Flora.matches("rush",3) and not Flora.matches("rush",5),"Reeds in dunes")
	check(Fauna.is_hare({"id":1,"kind":"game"}) and not Fauna.is_hare({"id":1,"kind":"game","species":"deer"}),"Legacy game species or explicit species lost")
	for species:String in ["hare","deer"]:
		var quarry:={"kind":"game","id":1,"species":species,"x":1.0,"z":1.0,"amount":20.0}
		var building:={"type":"hunter","team":0,"x":0,"z":0,"accessEntry":{"x":0,"z":0}}
		var worker:={"kind":"hunter","phase":"work","resourceId":1,"x":1,"z":1,"work":0.0}
		var population:={"workers":{"0":worker},"resources":[quarry]}
		var economy:={"buildings":[building],"time":0.0}
		var task:={"cycle":10.0,"rate":10.0}
		Gather.gather_tree(economy,population,building,6.5,null,1.,6.5,task)
		if species=="hare":
			check(worker.phase=="return" and is_equal_approx(float(worker.get("carried",0)),6.) and is_equal_approx(quarry.amount,14.),"Hare hunt timing and meat")
		else:
			check(worker.phase=="work" and is_equal_approx(quarry.amount,20.),"Deer hunting ended too soon")
			Gather.gather_tree(economy,population,building,3.5,null,1.,3.5,task)
			check(worker.phase=="return" and is_equal_approx(float(worker.get("carried",0)),10.),"Deer yield changed")
	var bank:={"c":0,"r":12,"land":false,"fishDepth":1,"deposits":{"fish":true}}
	for col in range(80):
		bank.c=col
		if Fishery.seal_bank(bank,347):break
	var sea:={"time":0.,"seed":347}
	check(Fishery.seal_bank(bank,347) and Fishery.stock(sea,bank)==112.,"Productive seal bank missing")
	sea.fishStocks[str(bank.c)+":"+str(bank.r)]={"amount":12.0,"until":60.}
	var seal:=Fauna.seal()
	Fauna.swim_seal(seal,Vector2.ZERO,3.,Fishery.stock(sea,bank))
	check(not seal.visible,"Seal remained on depleted bank")
	sea.time=61.
	Fauna.swim_seal(seal,Vector2.ZERO,5.,Fishery.stock(sea,bank))
	check(seal.visible and seal.position.y<0.0,"Seal failed to return or dive")
	bank.fishDepth=7
	check(not Fishery.seal_bank(bank,347) and Fishery.stock(sea,bank)==96.,"Deep-water fisheries changed")
	seal.free()
	var bird:=Fauna.bird(true)
	Fauna.fly(bird,Vector3.ZERO,1.,2,true,9.)
	var before:=bird.position
	Fauna.fly(bird,Vector3.ZERO,2.,2,true,9.)
	check(bird.visible and not before.is_equal_approx(bird.position),"Gull did not circle the shoal")
	Fauna.fly(bird,Vector3.ZERO,3.,2,true,0.)
	check(not bird.visible,"Empty fishery still attracting gulls")
	bird.free()
	if failures==0:print("COASTAL_HABITATS_OK 9 shores, 5 plants, species, hunting and bird motion")
	quit(int(failures>0))
