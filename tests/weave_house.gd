extends SceneTree
# Test the actual imported data, workshop materials and campaign appearance.
const Atlas=preload("res://assets/painted/people/weave_house.png")
const Heroes=preload("res://scripts/hero_wardrobe.gd")
const Shields=preload("res://scripts/armorial_shields.gd")
const Rules=preload("res://scripts/wardrobe_issue.gd")
const Outfits=preload("res://scripts/tailor_outfits.gd")
const Arsenal=preload("res://scripts/weapon_arsenal.gd")
var bad:=0
var checks:=0

func check(ok: bool,reason: String) -> void:
	checks+=1
	if not ok:
		bad+=1
		printerr("FAIL: ",reason)

func _initialize() -> void:
	var image:=Atlas.get_image()
	check(image.get_size()==Vector2i(1024,512) and image.has_mipmaps(),"lossless eight-cell atlas with mips")
	var digests:={}
	for cell in 8:
		var tile:=image.get_region(Rect2i(cell%4*256,int(cell/4)*256,256,256))
		var ink:=0
		var raised:=0
		for y in range(0,256,4):
			for x in range(0,256,4):
				var texel:=tile.get_pixel(x,y)
				if texel.r>.3:ink+=1
				if texel.b>.35:raised+=1
		check(ink>90 and raised>55 and raised<3000,"tooled recess and raised thread "+str(cell))
		digests[hash(tile.get_data())]=true
	check(digests.size()==8,"all masters distinct")
	for shader: Shader in [preload("res://scripts/tailor_cloth.gdshader"),
			preload("res://scripts/armour_forge.gdshader"),preload("res://scripts/armorial_shield.gdshader")]:
		check(shader.get_shader_uniform_list().any(func(p):return p.name=="armour_plates"),"compiled binding "+shader.resource_path)
	for era in 7:
		var kind:=Heroes.kind_for_age(era)
		for style: String in Heroes.options(era):
			var kit: Dictionary=Heroes.look(era,47,style).kit
			var motif:String=Heroes.EMBLEM[style]
			check(kit.get("sword","")==(motif if kind in Rules.SWORD_UNITS else ""),"matching prop within era "+kind+" "+style)
			if kind in Rules.SHIELD_UNITS:
				var shield:=Shields.paint(kind,0,kit)
				check(shield.get_shader_parameter("mark")==Rules.MOTIFS.find(motif)+1 and shield.get_shader_parameter("armour_plates")==Atlas,"same shield motif "+kind+" "+style)
		var explicit:={"armour_mark":"knot","sword":"sun","shield_mark":"wing"}
		check(Heroes.look(era,9,"grove",explicit).kit==Rules.clean(kind,explicit),"manual mixed motifs stay independent "+kind)
	var cloth:=Outfits.material_for(Rules.PATTERNS.data.items.mil_team_tunic.f)
	check(cloth.get_shader_parameter("armour_plates")==Atlas,"tailor uses same trim atlas")
	for id:String in ["spear_flint","axe_bronze","arming_sword"]:
		var near_mesh:=Arsenal.weapon_mesh(id,true,1.)
		check(near_mesh==Arsenal.weapon_mesh(id,true,1.) and near_mesh.get_surface_count()<=2,"cached near finish "+id)
		check(Arsenal.weapon_mesh(id,false,1.)==Arsenal.weapon_mesh(id,false,1.,"R","wing"),"shared distant prop "+id)
	print("WEAVE_HOUSE ",checks-bad,"/",checks)
	quit(1 if bad else 0)
