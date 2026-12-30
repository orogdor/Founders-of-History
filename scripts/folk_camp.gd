extends RefCounted
## Tents, lodges, shanties and dens of orcs, goblins and trolls, and what stands between them.
## Models: assets/mythic/village/*.glb, made by tools/mythic_assets/camps.py. A surface carries the name of its
## covering: those of the houses (heritage_materials.gd), "gear" (attire.gdshader), "rock" and "glow".
## Looks only: plots, work places, duties and saves are those of mythic_village_plan.gd and mythic_village_life.gd.
const DIR:="res://assets/mythic/village/"
const Heritage=preload("res://scripts/heritage_materials.gd")
const Armoury=preload("res://scripts/heritage_arms.gd")
const RockKit=preload("res://scripts/rock_kit.gd")
const Effects=preload("res://scripts/mythic_effects.gd")
## Iron, leather, fur, cord and wood of each people.
const GEAR:={
	"orc":{"uMetal":"#6d6a66","uStrap":"#5a3b26","uTuft":"#4a3728","uCord":"#a48c64","uWood":"#6a4b31"},
	"goblin":{"uMetal":"#8b7148","uStrap":"#6b4a30","uTuft":"#7a6a4c","uCord":"#b39a6c","uWood":"#7b5c3c"},
	"troll":{"uMetal":"#5d5b58","uStrap":"#4a3526","uTuft":"#5a4a38","uCord":"#8c7a58","uWood":"#5e4730"}}
## Half width and half depth of the buildings, for walkers and for the worn ground around them.
const NEAR:=115.
const FOOT:={"orc_hall":Vector2(4.1,3.4),"orc_home":Vector2(2.95,2.75),"goblin_hall":Vector2(3.5,2.5),"goblin_home":Vector2(2.1,1.75)}
static var paints: Dictionary={}
## Turf does not grow over a den in the desert (set by mythic_world.gd for the tile at hand).
static var dry:=false
static var meshes: Dictionary={}
# ---------------------------------------------------------------- surfaces
static func gear(kind: String,age: int) -> ShaderMaterial:
	var key:="gear:%s:%d"%[kind,clampi(age,1,2)]
	if paints.has(key):return paints[key]
	var m: ShaderMaterial=Armoury.base_material(clampi(age,1,3)).duplicate();var tones: Dictionary=GEAR[kind]
	for name: String in tones:m.set_shader_parameter(name,Armoury.vec(tones[name]))
	if kind=="orc" and age<2:m.set_shader_parameter("uMetal",Armoury.vec("#a77d45"))
	m.set_shader_parameter("uWear",.45);m.set_shader_parameter("uMud",.7);paints[key]=m;return m
static func glow() -> StandardMaterial3D:
	if not paints.has("glow"):
		var m:=StandardMaterial3D.new();m.albedo_color=Color("#8a4a1c");m.emission_enabled=true;m.emission=Color("#ff8a2c");m.emission_energy_multiplier=.75;m.roughness=.4;paints["glow"]=m
	return paints["glow"]
## Field stone, darker and mossier than the broken rock of a quarry.
static func rock() -> ShaderMaterial:
	if not paints.has("rock"):
		var m: ShaderMaterial=RockKit.paint("stone").duplicate();m.set_shader_parameter("stone_dark",Color("574f45"));m.set_shader_parameter("stone_light",Color("9a9080"));m.set_shader_parameter("moss",.75);paints["rock"]=m
	return paints["rock"]
static func covering(name: String,kind: String,age: int) -> Material:
	match name:
		"gear":return gear(kind,age)
		"rock":return rock()
		"glow":return glow()
		"turf":
			if dry:return Heritage.surface("mudplaster")
	return Heritage.surface(name)
static func dress(node: MeshInstance3D,_name: String,kind: String,age:=0) -> void:
	for i in node.mesh.get_surface_count():
		var was:=node.mesh.surface_get_material(i);node.set_surface_override_material(i,covering(str(was.resource_name) if was!=null else "gear",kind,age))
static func has(name: String) -> bool:return ResourceLoader.exists(DIR+name+".glb")
static func model(name: String) -> Mesh:
	if not meshes.has(name):
		var scene: Node=(load(DIR+name+".glb") as PackedScene).instantiate();meshes[name]=(scene.find_children("*","MeshInstance3D",true,false)[0] as MeshInstance3D).mesh if not scene is MeshInstance3D else (scene as MeshInstance3D).mesh;scene.free()
	return meshes[name]
## Hand tools and work pieces (tools/mythic_assets/toolbox.py), in the common body space of mythic_work_art.gd.
const TOOLS:="res://assets/mythic/tools/tool_"
static func tool(name: String,kind:="orc",age:=1) -> MeshInstance3D:
	var key:="tool:"+name
	if not meshes.has(key):
		var scene: Node=(load(TOOLS+name+".glb") as PackedScene).instantiate();meshes[key]=(scene.find_children("*","MeshInstance3D",true,false)[0] as MeshInstance3D).mesh if not scene is MeshInstance3D else (scene as MeshInstance3D).mesh;scene.free()
	var node:=MeshInstance3D.new();node.mesh=meshes[key];dress(node,name,kind,age);return node
# ---------------------------------------------------------------- standing things up
static func stand(parent: Node3D,name: String,kind: String,age: int,at: Vector2,yaw:=0.,scl:=1.,far:=0.,span:=0.) -> Node3D:
	var body:=Node3D.new();body.name=name.to_pascal_case();body.position=Vector3(at.x,0,at.y);body.rotation.y=yaw;body.scale=Vector3.ONE*scl
	body.set_meta("ground_home",true)
	# Long things lie along the slope.
	if span>0.:body.set_meta("ground_span",span)
	var show:=MeshInstance3D.new();show.name="Model";show.mesh=model(name);dress(show,name,kind,age);body.add_child(show)
	# Beyond this distance a light copy with one surface takes over; small things vanish at `far`.
	var turn:=clampf(show.get_aabb().size.length()*11.,48.,NEAR);show.visibility_range_end=minf(turn,far) if far>0. else turn
	if far<=0. or far>turn:
		var light:=MeshInstance3D.new();light.name="Far";light.mesh=model(name+"_far");light.material_override=flat();light.visibility_range_begin=turn;light.visibility_range_end=far;body.add_child(light)
	parent.add_child(body);return body
static func flat() -> StandardMaterial3D:
	if not paints.has("flat"):
		var m:=StandardMaterial3D.new();m.vertex_color_use_as_albedo=true;m.vertex_color_is_srgb=true;m.roughness=.92;m.metallic_specular=.12;m.cull_mode=BaseMaterial3D.CULL_DISABLED;paints["flat"]=m
	return paints["flat"]
static func model_for(site: Dictionary,role: String,i: int) -> String:
	var kind:=str(site.kind);var age:=int(site.get("age",0));var turn:=posmod(i+int(site.get("id",0)),3)+1
	if kind=="orc":
		var settled:=bool(site.get("settled",false))
		match role:
			"hall":return "orc_hall_tent" if not settled else "orc_hall_bronze" if age<2 else "orc_hall_iron"
			"home":return ("orc_tent_%d" if not settled else "orc_lodge_%d" if age<2 else "orc_lodge_iron_%d")%turn
			"craft":return "orc_craft_metal" if settled or age>0 else "orc_craft_stone"
		return "orc_"+role
	if role in ["hall","home"]:
		var style:="stilt" if str(site.get("villageStyle","sod"))=="stilt" else "burrow"
		return "goblin_hall_"+style if role=="hall" else "goblin_%s_%d"%[style,turn]
	return "goblin_"+role
static func yaw_to(from: Vector2,to: Vector2) -> float:
	var d:=to-from;return atan2(d.x,d.y)
## The whole camp in one light mesh for the campaign map. `height` gives the land in metres of the camp at a place of it.
const SKETCH:={
	"orc":[["orc_totem","fire",7.6,.4],["orc_fire","fire",0.,0.],["orc_banner","hall",6.2,1.1]],
	"orc_settled":[["orc_tower","lookout",2.4,2.2],["orc_gate","lookout",5.5,.3]],
	"goblin":[["goblin_tower","lookout",2.6,.4],["goblin_fire","fire",0.,0.],["goblin_junk","materials",4.4,.6]],
	"troll":[["troll_fire","fire",0.,0.],["troll_ribs","rack",5.6,.3],["troll_cairn","lookout",1.6,.2],["troll_trunks","wood",3.4,2.6]]}
static func sketch(site: Dictionary,place: Dictionary,height: Callable) -> MeshInstance3D:
	var kind:=str(site.kind);var list:=[]
	for i in place.get("plots",[]).size():
		var p: Dictionary=place.plots[i]
		if ruined(site,"plot:%d"%i):continue
		list.append([model_for(site,p.role,i),p.at,p.yaw,float(p.scale)*1.3])
	if kind=="troll":list.append(["troll_den_root" if root_den(site) else "troll_den_rock",Vector2.ZERO,0.,1.3])
	var more: Array=SKETCH[kind].duplicate()
	if kind=="orc" and bool(site.get("settled",false)):
		more.append_array(SKETCH.orc_settled)
		for p: Dictionary in place.plots:
			if p.role in ["hall","home"]:
				for i in 3:
					var d: Vector2=(p.at as Vector2).normalized().rotated((i-1)*.52);list.append(["orc_palisade_%d"%(i+1),p.at+d*(5.6 if p.role=="home" else 7.),atan2(d.x,d.y),1.15])
	for item: Array in more:
		if item[0]=="goblin_tower" and ruined(site,"tower:0"):continue
		var from:=anchor(place,item[1],0);var d:=Vector2.from_angle(item[3]+from.angle());var at: Vector2=from+d*float(item[2]);list.append([item[0],at,yaw_to(at,place.fire) if item[2]>0. else 0.,1.35])
	var st:=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for item: Array in list:
		var at: Vector2=item[1];st.append_from(model(item[0]+"_far"),0,Transform3D(Basis(Vector3.UP,item[2]).scaled(Vector3.ONE*float(item[3])),Vector3(at.x,height.call(at),at.y)))
	var node:=MeshInstance3D.new();node.name="Camp";node.mesh=st.commit();node.material_override=flat()
	# Trodden ground below it.
	var earth:=SurfaceTool.new();earth.begin(Mesh.PRIMITIVE_TRIANGLES);earth.set_normal(Vector3.UP);var reach:=9. if kind=="troll" else 21. if kind=="orc" else 13.5;var mid:=Vector2(0,3.) if kind=="troll" else Vector2(place.fire)*.35;var n:=14
	for z in n+1:
		for x in n+1:
			var q:=Vector2(x,z)/n*2.-Vector2.ONE;var p:=mid+q*reach*1.25;var rim:=1.+.16*sin(q.angle()*3.+float(site.get("id",0)))+.10*sin(q.angle()*7.);earth.set_color(Color(.43,.33,.21,(1.-smoothstep(.45,.98,q.length()*1.25/rim))*.85));earth.add_vertex(Vector3(p.x,float(height.call(p))+.25,p.y))
	for z in n:
		for x in n:
			var i:=z*(n+1)+x
			for k: int in [i,i+1,i+n+1,i+1,i+n+2,i+n+1]:earth.add_index(k)
	var land:=MeshInstance3D.new();land.name="Trodden";land.mesh=earth.commit();land.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if not paints.has("trodden"):
		var m:=StandardMaterial3D.new();m.vertex_color_use_as_albedo=true;m.vertex_color_is_srgb=true;m.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA;m.roughness=1.;m.metallic_specular=0.;m.render_priority=-1;m.cull_mode=BaseMaterial3D.CULL_DISABLED;paints["trodden"]=m
	land.material_override=paints["trodden"];node.add_child(land);return node
static func root_den(site: Dictionary) -> bool:return posmod(int(site.get("id",0))*7+int(site.get("c",0)),5)<2
# Keys refer to the layout, not to the order in which the streamed nodes
# happen to be attached. Only damaged buildings need a campaign record.
const DURABILITY:={"hall":240,"home":100,"craft":120,"food":75,"materials":85,"tower":140}
static func durability(kind:String,role:String)->int:
	return roundi(float(DURABILITY.get(role,100))*(1.4 if kind=="orc" else 1.))

static func ruined(site:Dictionary,key:String)->bool:
	return float(site.get("buildingHp",{}).get(key,1.))<=0.

static func role_of(body:Node3D)->String:
	return str(body.get_meta("structure_role",body.get_meta("village_role","")))

static func identify(body:Node3D,site:Dictionary,role:String,key:String)->void:
	body.set_meta("village_role" if key.begins_with("plot:") else "structure_role",role)
	body.set_meta("plot_id",key)
	if ruined(site,key):collapse(body)

static func collapse(body:Node3D)->void:
	if body.has_meta("ruined"):return
	body.set_meta("ruined",true)
	# Keep both levels of detail on the ground, with the same timber and turf.
	for child in body.get_children():
		if child is MeshInstance3D:
			child.rotation.z=.27
			child.scale=Vector3(1.,.11,1.)
			child.position.y=.04
			child.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

static func bounds(body:Node3D,kind:String,role:String)->AABB:
	var extent:Vector2=FOOT.get(kind+"_"+role,Vector2.ONE)
	var box:=AABB(Vector3(-extent.x,0.,-extent.y),Vector3(extent.x*2.,5.,extent.y*2.))
	var shape:=body.get_node_or_null("Model") as MeshInstance3D
	if shape!=null and shape.mesh!=null:
		var art:=shape.get_aabb()
		if not FOOT.has(kind+"_"+role):return art
		box.size.y=maxf(.1,art.end.y)
	return box

## Buildings of the plan, each on its own plot and facing the common fire.
static func build(parent: Node3D,site: Dictionary,plan: Dictionary) -> void:
	var kind:=str(site.kind);var age:=int(site.get("age",0))
	for i in plan.plots.size():
		var p: Dictionary=plan.plots[i]
		var body:=stand(parent,model_for(site,p.role,i),kind,age,p.at,p.yaw,float(p.scale)*(1.14 if kind=="orc" and p.role in ["food","materials","craft"] else 1.))
		body.name=str(p.role).capitalize();identify(body,site,p.role,"plot:%d"%i)
	if not plan.has("bank_valid") or bool(plan.bank_valid):
		var at: Vector2=plan.get("cache",plan.water)
		var body:=stand(parent,kind+"_water",kind,age,at,yaw_to(at,plan.fire),1.,120.);body.name="Water";body.set_meta("village_role","water")
## The den of a troll: heaved boulders, or the roots of a fallen giant.
static func den(parent: Node3D,site: Dictionary) -> Node3D:
	return stand(parent,"troll_den_root" if root_den(site) else "troll_den_rock","troll",1,Vector2.ZERO)
static func fire(parent: Node3D,at: Vector2,size: float,lift:=.35) -> void:
	var f:=Effects.fire(size);f.position=Vector3(at.x,lift,at.y);f.set_meta("ground_home",true);f.set_meta("ground_offset",lift);parent.add_child(f)
## Hearth, seats, stores and work places at the spots where the villagers use them.
static func furnish(parent: Node3D,site: Dictionary,place: Dictionary) -> void:
	var kind:=str(site.kind);var age:=int(site.get("age",0));var hearth: Vector2=place.fire;var seat:=float(place.seat)
	fire(parent,hearth,{"orc":.62,"goblin":.5,"troll":1.}[kind],{"orc":.22,"goblin":.12,"troll":.35}[kind]);stand(parent,kind+"_fire",kind,age,hearth,{"orc":.4,"goblin":yaw_to(hearth,place.get("hall",hearth+Vector2(0,-1))),"troll":0.}[kind])
	var seats:=4 if kind=="goblin" else 5
	for i in seats:
		var a:=i*TAU/seats+.3;var r:=seat+(.105 if kind=="goblin" else .15)
		stand(parent,kind+"_seat",kind,age,hearth+Vector2(cos(a),sin(a))*r,PI*.5-a,1.,130.)
	var w: Vector2=place.wood;var to_fire:=w.direction_to(hearth);var r: Vector2=place.rack
	if kind=="troll":
		stand(parent,"troll_rocks",kind,age,w);stand(parent,"troll_bones",kind,age,r,.7,1.,150.)
		return
	stand(parent,kind+"_wood",kind,age,w,0.,1.,150.);stand(parent,kind+"_block",kind,age,w+to_fire*.8,1.1,1.,90.)
	var pot: Vector2=load("res://scripts/mythic_village_life.gd").kettle(place);stand(parent,kind+"_kettle",kind,age,pot,yaw_to(pot,hearth),1.,140.)
	if kind=="orc":
		stand(parent,"orc_hideframe",kind,age,r,yaw_to(r,hearth),1.,150.)
		stand(parent,"orc_shrine",kind,age,place.grove,yaw_to(place.grove,hearth),1.,170.);stand(parent,"orc_dummy",kind,age,place.dummy,yaw_to(place.dummy,hearth),1.,130.)
		saplings(parent,site,place)
	else:
		stand(parent,"goblin_loot",kind,age,r,yaw_to(r,hearth),1.,110.)
		for i in 6:
			var a:=i*TAU/6.0+float(site.get("id",0))*.7;var at:=Vector2(cos(a),sin(a))*float(place.patrol)*.85+hearth*.3
			stand(parent,"goblin_trap",kind,age,at,PI*.5-a,1.,80.)
static func saplings(parent: Node3D,site: Dictionary,place: Dictionary) -> void:
	if not place.has("grove_saplings"):return
	var trees=preload("res://scripts/painted_tree_models.gd");var species: String=place.grove_species
	for i in place.grove_saplings.size():
		var loc: Vector2=place.grove_saplings[i];var sapling:=MeshInstance3D.new();sapling.name="TendedSapling%d"%i
		sapling.mesh=trees.mesh_for(species,(i+int(site.id))%5,"mid");var tall: float=([2.35,3.8,2.95,6.3,4.7,5.6][i%6])/float(trees.HEIGHTS[species])
		sapling.scale=Vector3.ONE*tall;sapling.rotation.y=i*2.39;sapling.position=Vector3(loc.x,0,loc.y);sapling.set_meta("ground_home",true);parent.add_child(sapling)
# ---------------------------------------------------------------- what the people have put up around them
## [model, half width, how many, near which place, nearest, farthest, faces the fire, seen from]
const EXTRAS:={
	"orc":[["@home",3.0,2,"home",7.,13.,true,0.],["orc_totem",.95,1,"fire",6.,11.,true,0.],["orc_drum",1.15,1,"fire",5.6,10.,true,150.],["orc_dryline",2.0,1,"food",4.,8.,true,130.],["orc_quern",1.25,1,"home",3.6,8.5,true,110.],["orc_tub",1.25,1,"home",3.8,9.5,true,110.],["orc_banner",.7,2,"hall",5.,9.,true,220.],["orc_bones",1.0,1,"home",4.,8.,true,110.],["orc_hideframe",1.3,1,"materials",4.,8.,true,130.],["orc_dummy",.8,1,"dummy",2.6,4.6,true,130.]],
	"orc_settled":[["orc_tower",1.9,1,"lookout",2.6,8.,false,0.],["orc_gate",2.6,1,"lookout",4.,10.,false,0.]],
	"goblin":[["@home",2.3,2,"home",5.,9.,true,0.],["goblin_post",.45,3,"fire",4.2,9.5,true,140.],["goblin_tower",1.2,1,"lookout",1.8,6.,false,0.],["goblin_junk",1.2,2,"materials",3.,7.,true,140.],["goblin_line",1.7,1,"home",3.4,7.,true,130.],["goblin_tub",.95,1,"home",2.6,7.,true,90.],["goblin_quern",.95,1,"home",2.6,7.5,true,90.],["goblin_shrooms",.8,3,"home",2.8,8.,true,80.],["goblin_post",.45,2,"hall",3.6,7.,true,140.]],
	"troll":[["troll_pot",1.1,1,"fire",4.3,6.5,true,0.],["troll_trunks",2.4,1,"wood",3.8,9.,false,0.],["troll_clubs",1.3,1,"rack",2.6,6.5,true,160.],["troll_cairn",1.0,2,"lookout",2.,8.5,true,0.],["troll_ribs",2.3,1,"rack",4.5,10.,true,0.],["troll_bones",1.1,1,"wood",3.5,9.,true,120.]]}
## What of it stands in the way of feet: [[to the side, radius], ...] in its own measure.
const SOLID:={"@home":[[0.,2.25]],"totem":[[0.,.42]],"drum":[[0.,.72]],"dryline":[[-1.6,.1],[0.,.1],[1.6,.1]],"banner":[[0.,.1]],"bones":[[0.,.45]],"hideframe":[[-1.,.15],[0.,.15],[1.,.15]],"dummy":[[0.,.28]],"quern":[[0.,.34]],"tub":[[0.,.42]],"tower":[[0.,1.15]],"gate":[[-2.,.4],[2.,.4]],
	"post":[[0.,.08]],"junk":[[0.,.75]],"line":[[-1.4,.08],[1.4,.08]],"shrooms":[[0.,.2]],"pot":[[0.,.8]],"trunks":[[-1.,.6],[1.,.6]],"clubs":[[0.,.6]],"cairn":[[0.,.6]],"ribs":[[-1.4,.5],[1.4,.5]]}
const HEARTH:={"orc":.95,"goblin":.62,"troll":1.35}
static func bar(survey: Variant,at: Vector2,yaw: float,word: String,scl:=1.) -> void:
	if survey==null:return
	for spot: Array in SOLID.get(word,[]):survey.block(at+Vector2(cos(yaw),-sin(yaw))*float(spot[0])*scl,float(spot[1])*scl)
## Places that people walk to or work at, kept clear of everything else: [centre, radius].
static func busy(site: Dictionary,place: Dictionary) -> Array:
	var list:=[[place.fire,float(place.seat)+1.5],[place.wood,2.7],[place.rack,1.9],[place.lookout,1.1]]
	if site.kind!="troll":list.append([load("res://scripts/mythic_village_life.gd").kettle(place),1.3])
	for p: Dictionary in place.get("plots",[]):list.append([p.at,(FOOT["%s_%s"%[site.kind,p.role]].length()*float(p.scale)+.5) if p.role in ["hall","home"] else 2.5]);list.append([p.entry,1.5])
	for key: String in ["craft","dummy","water","cache"]:
		if place.has(key):list.append([place[key],1.9])
	if place.has("grove"):list.append([place.grove,3.1])
	for at: Vector2 in place.get("grove_saplings",[]):list.append([at,1.])
	if site.kind=="troll":list.append([Vector2(0,-3.2),6.3]);list.append([Vector2(0,1.2),2.4])
	return list
static func near_way(p: Vector2,ways: Array,gap: float) -> bool:
	for way: PackedVector2Array in ways:
		for i in range(1,way.size()):
			if Geometry2D.get_closest_point_to_segment(p,way[i-1],way[i]).distance_squared_to(p)<gap*gap:return true
	return false
static func anchor(place: Dictionary,name: String,n: int) -> Vector2:
	if place.has(name) and place[name] is Vector2:return place[name]
	var list:=[]
	for p: Dictionary in place.get("plots",[]):
		if p.role==name:list.append(p.at)
	return list[n%list.size()] if not list.is_empty() else place.fire
static func adorn(parent: Node3D,site: Dictionary,place: Dictionary,survey: Variant=null) -> void:
	var kind:=str(site.kind);var age:=int(site.get("age",0));var taken:=busy(site,place);var ways:=[];var base:=Vector2.ZERO
	if survey!=null:
		base=survey.base;survey.block(base+place.fire,HEARTH[kind])
		if kind!="troll":survey.block(base+load("res://scripts/mythic_village_life.gd").kettle(place),.24 if kind=="orc" else .14);survey.block(base+place.wood+(place.wood as Vector2).direction_to(place.fire)*.8,.12)
		for path: PackedVector2Array in survey.paths.values():
			var own:=PackedVector2Array()
			for p in path:own.append(p-base)
			ways.append(own)
	var free:=func(p: Vector2,r: float) -> bool:
		for spot: Array in taken:
			if p.distance_squared_to(spot[0])<pow(float(spot[1])+r,2):return false
		if near_way(p,ways,r+.7):return false
		return survey==null or survey.footprint(p+base,r)
	var list: Array=EXTRAS[kind].duplicate()
	if kind=="orc" and bool(site.get("settled",false)):list.append_array(EXTRAS.orc_settled)
	var draw:=RandomNumberGenerator.new();draw.seed=int(site.get("id",0))*977+31;var alike:=[]
	for item: Array in list:
		for n in int(item[2]):
			var from:=anchor(place,item[3],n+int(site.get("id",0)));var start:=draw.randf()*TAU
			for k in 60:
				var at: Vector2=from+Vector2.from_angle(start+k*2.4)*lerpf(item[4],item[5],float(k)/59.)
				if not free.call(at,float(item[1])):continue
				if alike.any(func(o: Array) -> bool:return o[0]==item[0] and at.distance_to(o[1])<5.5):continue
				taken.append([at,item[1]]);alike.append([item[0],at])
				var yaw:=yaw_to(at,place.fire)+draw.randf_range(-.35,.35) if item[6] else yaw_to(place.fire,at)
				# Where the families of the camp find it (folk_kin.gd): place and the way it looks.
				var word:=str(item[0]).trim_prefix(kind+"_")
				bar(survey,at+base,yaw,word,(.74 if item[0]=="@home" else 1.)*(.3 if kind=="goblin" and word in ["quern","tub"] else 1.))
				if word in ["quern","tub","dryline","line"]:
					if not place.has("work"):place.work={}
					place.work["line" if word=="dryline" else word]=[at,Vector2(sin(yaw),cos(yaw))]
				var home: bool=item[0]=="@home"
				var put:=stand(parent,model_for(site,"home",n+int(site.get("id",0))) if home else item[0],kind,age,at,yaw,.74 if home else 1.,item[7],float(item[1])*2. if float(item[1])>=1.9 else 0.)
				if home:identify(put,site,"home","extra:%d"%n)
				elif word=="tower":identify(put,site,"tower","tower:%d"%n)
				if word=="post":
					var lamp: OmniLight3D=preload("res://scripts/campfire_light.gd").new();lamp.name="Lantern";lamp.strength=.5;lamp.reach=5.2;lamp.position=Vector3(.52,1.60,.02);put.add_child(lamp)
				break
	hedge(parent,site,place,free,taken)
## Broken arcs of palisade behind the lodges of a settled clan, bits of fence behind goblin huts.
static func hedge(parent: Node3D,site: Dictionary,place: Dictionary,free: Callable,taken: Array) -> void:
	var kind:=str(site.kind);var orc:=kind=="orc"
	if kind=="troll" or orc and not bool(site.get("settled",false)):return
	var long:=3.05 if orc else 2.6;var n:=0;var centre:=Vector2.ZERO
	for p: Dictionary in place.plots:centre+=p.at/place.plots.size()
	for p: Dictionary in place.plots:
		if p.role not in (["hall","home"] if orc else ["hall","home","food"]):continue
		var out: Vector2=centre.direction_to(p.at) if centre.distance_to(p.at)>2. else -Vector2(sin(p.yaw),cos(p.yaw));var gap: float=(FOOT["%s_%s"%[kind,p.role]].length()*float(p.scale) if p.role in ["hall","home"] else 2.)+(1.9 if orc else 1.1)
		var count:=5 if p.role=="hall" else 3
		for i in count:
			var a: float=(i-(count-1)*.5)*long/gap*.98;var d:=out.rotated(a);var at: Vector2=p.at+d*gap
			if not free.call(at,.55):continue
			taken.append([at,.6]);n+=1
			stand(parent,("orc_palisade_%d"%(1+posmod(n*7,3))) if orc else "goblin_fence_%d"%(1+n%2),kind,int(site.get("age",0)),at,atan2(d.x,d.y),1.,0. if orc else 150.,long)
