extends SceneTree
const Front=preload("res://scripts/helmet_front.gd")
const Rules=preload("res://scripts/wardrobe_issue.gd")
var failures:=0
var checks:=0

func check(result: bool,message: String) -> void:
	checks+=1
	if not result:
		failures+=1
		printerr("FAIL: ",message)

func hits(mesh: Mesh,x: float,y: float) -> bool:
	var a:=mesh.surface_get_arrays(0)
	var pts: PackedVector3Array=a[Mesh.ARRAY_VERTEX]
	var ids: PackedInt32Array=a[Mesh.ARRAY_INDEX]
	for i in range(0,ids.size(),3):
		var hit: Variant=Geometry3D.ray_intersects_triangle(Vector3(x,y,.4),Vector3.FORWARD,pts[ids[i]],pts[ids[i+1]],pts[ids[i+2]])
		if hit!=null and hit.z>.09:return true
	return false

func _initialize() -> void:
	# This checks the workshop and cuts of the later ages; the new ones are in heritage_attire.gd.
	load("res://scripts/attire.gd").enabled=false
	var eyes:=[-.05,.05]
	var bronze: Vector3=Front.paint({"mat":"bronze"}).get_shader_parameter("facing")
	var iron: Vector3=Front.paint({"mat":"iron"}).get_shader_parameter("facing")
	var steel: Vector3=Front.paint({"mat":"steel"}).get_shader_parameter("facing")
	check(bronze.x>bronze.z and iron.z>iron.x and steel.length()>iron.length(),"Actual materials distinguish bronze, iron and steel")
	check(Front.paint({"mat":"steel","surface":3}).get_shader_parameter("facing").length()<steel.length(),"Darkened helmet finish still changes the model")
	for cut: String in Front.FORMS:
		for form: String in Front.options(cut):
			var mesh:=Front.build(cut,form,6)
			var arrays:=mesh.surface_get_arrays(0)
			check(mesh.get_surface_count()==1,"Single draw for "+cut+"/"+form)
			check(arrays[Mesh.ARRAY_INDEX].size()/3 < 849,"Bounded mesh size")
			check(arrays[Mesh.ARRAY_BONES][0]==6 and arrays[Mesh.ARRAY_WEIGHTS][0]==1.0,"Actual Head bind")
			check(Front.build(cut,form,6)==mesh,"Mesh shared by same form/bind")
			for x: float in eyes:
				check(not hits(mesh,x,1.687),"Eye really open through "+form)
			check(hits(mesh,0.,1.80),"Crown covers forehead")
	var viking:=Front.build("mil_spangenhelm","spectacles",-1)
	check(hits(viking,0.,1.687) and hits(viking,.05,1.713),"Spectacle rings and nose bridge actually surround eyes")
	var slit:=Front.build("mil_great_helm","slit",-1)
	var paired:=Front.build("mil_great_helm","paired",-1)
	var taper:=Front.build("mil_great_helm","tapered",-1)
	check(not hits(slit,0.,1.687) and hits(paired,0.,1.687),"Single opening and paired openings are geometrically distinct")
	check(hits(paired,.076,1.703) and not hits(taper,.076,1.703),"Angled outer slits rise above straight slits")
	check(hits(paired,.05,1.638),"Closed plate really covers lower face")
	for cut: String in ["mil_great_helm","mil_spangenhelm","mil_bronze_helmet"]:
		var id: String={"mil_great_helm":"knight","mil_spangenhelm":"man_at_arms","mil_bronze_helmet":"bronze_axeman"}[cut]
		for form: String in Front.options(cut):
			var kit:={"head":cut,"helmet_front":form}
			check(Rules.clean(id,kit).get("helmet_front","")==form,"Valid face survives save cleaning")
			check(Rules.pattern_cost(id,kit)==Rules.pattern_cost(id,{"head":cut}),"Eye opening alone does not change stock")
	check(not Rules.clean("bronze_axeman",{"head":"mil_bronze_helmet","helmet_front":"paired"}).has("helmet_front"),"No great helm slits on Bronze helmet")
	check(Rules.helmet_front_options("spearman",{}).is_empty(),"No metal cut in Stone Age")
	check(Rules.helmet_front_options("modern_infantry",{}).is_empty(),"No medieval face on modern helmet")
	check(not Rules.clean("man_at_arms",{"head":"mil_mail_coif","helmet_front":"slit"}).has("helmet_front"),"Cloth or mail headwear never gets a face plate")
	var spec:={"head":"mil_great_helm","helmet_front":"tapered"}
	check(Rules.generate_piece("knight","head",123,spec,true).get("helmet_front","")=="tapered","Lock cuts preserves eye-opening geometry")
	print("HELMET_FRONT checks=",checks," failures=",failures)
	quit(0 if failures==0 else 1)
