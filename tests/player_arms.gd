extends SceneTree
## godot --headless -s res://tests/player_arms.gd
## Camera-space grip and wardrobe regressions using real kit definitions.
const Hands=preload("res://scripts/player_arms.gd")
const Kit=preload("res://scripts/player_kit.gd")
const Items=preload("res://scripts/player_items.gd")
const Motion=preload("res://scripts/human_motion.gd")
var checks:=0
var failures:=0

func expect(ok: bool,reason: String) -> void:
	checks+=1
	if not ok:
		failures+=1
		printerr("PLAYER ARMS: ",reason)

func _initialize() -> void:
	run.call_deferred()

static func kit(id: String,era: int) -> Dictionary:
	var p:={"bag":[],"gear":{}}
	for key: String in [id,Kit.item(id).get("ammo",""),Items.SHIELD[mini(era,3)],Items.HEAD[era],Items.BODY[era]]:
		if key=="":continue
		var uid:=int(p.bag.size())+1
		p.bag.append({"id":key,"uid":uid,"wear":100,"count":1})
		p.gear[Items.catalog[key].slot]=uid
	Kit.ensure(p,era)
	return p

func verify_grip(h: Node3D,style: String) -> void:
	var right: MeshInstance3D=h.get_node("HeldEquipment/RightPalm")
	var weapon: Node3D=h.get_node("HeldEquipment/Weapon")
	var left: MeshInstance3D=h.get_node("HeldEquipment/LeftPalm")
	for palm in [right,left]:
		if not palm.visible:continue
		expect(palm.transform.is_finite() and is_equal_approx(palm.basis.determinant(),1.),"right-handed palm basis")
	if style=="bow":
		expect(weapon.position.is_equal_approx(left.position),"bow stays in the supporting hand")
		var nock: Node3D=h.get_node("HeldEquipment/NockedArrow")
		if nock.visible:
			for i in 2:
				var string: MeshInstance3D=h.get_node("HeldEquipment/Bowstring%d"%i)
				var knot:=string.transform*(Vector3.DOWN*.5)
				expect(knot.distance_to(nock.position)<.001,"nock joins bowstring")
	elif style=="crossbow":
		var bolt:=weapon.get_node("Bolt") as Node3D
		for i in 2:
			var thread:=weapon.get_node("Bowstring%d"%i) as MeshInstance3D
			var nut:=thread.transform*(Vector3.DOWN*.5)
			expect(nut.distance_to(bolt.position)<.001,"crossbow slider and string")
	elif style!="gun":
		expect(weapon.position.is_equal_approx(right.position),"grip on weapon")
	if h.has_node("HeldEquipment/Shield"):
		var board: Node3D=h.get_node("HeldEquipment/Shield")
		expect(left.position.is_equal_approx(board.position),"shield follows hand")

func run() -> void:
	var camera:=Camera3D.new()
	root.add_child(camera)
	camera.fov=68.
	camera.position=Vector3(4.,2.,-3.)
	camera.rotation.y=.56
	camera.near=.05
	var hands:=Hands.new()
	camera.add_child(hands)
	var count:=0
	for id: String in Items.catalog:
		var item: Dictionary=Items.catalog[id]
		if item.kind!="weapon":continue
		count+=1
		var era:=int(item.age)
		var p:=kit(id,era)
		var stats:=Kit.stats(p)
		var original:=JSON.stringify(p)
		expect(stats.weapon==id,"real kit equips "+id)
		hands.sync(p,stats,era)
		var held:=hands.get_node("HeldEquipment")
		var weapon:=held.get_node("Weapon") as Node3D
		expect(weapon.has_node(id),"missing first-person model "+id)
		var display: MeshInstance3D=weapon.get_node(id)
		for surface in display.mesh.get_surface_count():
			var first: ShaderMaterial=display.get_active_material(surface)
			var original_material:=display.mesh.surface_get_material(surface)
			expect(is_equal_approx(float(first.get_shader_parameter("uCameraDepth")),Hands.Parts.CAMERA_DEPTH),"camera depth "+id)
			if stats.style not in ["gun","crossbow"]:
				expect(first!=original_material,"keep the arsenal material "+id)
				if original_material is ShaderMaterial:
					expect(not original_material.get_shader_parameter("uCameraDepth"),"no projection on world model")
		expect(held.has_node("Shield")!=stats.ranged,"shield stowed for "+id)
		hands.sync(p,stats,era)
		expect(hands.get_child_count()<=2 and hands.get_node("HeldEquipment")==held,"stable rig on repeated sync")
		var at_rest:=weapon.transform
		hands.animate(.14,1.25,not stats.ranged,stats.ranged)
		expect(not weapon.transform.is_equal_approx(at_rest),"guard or aim responds "+id)
		var at_guard:=weapon.transform
		hands.animate(0.,1.5,false,false)
		expect(weapon.transform.is_equal_approx(at_guard),"pause holds grip "+id)
		verify_grip(hands,stats.style)
		var target:=camera.to_global(Vector3(0,0,-6))
		hands.strike({"position":target,"hit":true})
		hands.animate(.025,.7,false,false)
		var fx:=hands.get_node("StrikeEffects") as Node3D
		expect(fx.visible,"active contact "+id)
		if stats.style in ["bow","crossbow"]:
			if stats.style=="bow":expect(not held.get_node("NockedArrow").visible,"only one arrow in flight")
			else:expect(not weapon.get_node("Bolt").visible,"only one bolt in flight")
			var flight:=fx.get_node("Flight") as Node3D
			var start:=flight.global_position
			camera.position+=Vector3(.34,.48,-.41)
			expect(flight.global_position.is_equal_approx(start),"arrow free of moving camera")
		if stats.style=="gun":expect(weapon.get_node("Flare").visible,"shot flare "+id)
		hands.animate(.135,.7,false,false)
		var impact:=fx.get_node("Impact") as Node3D
		expect(impact.global_position.is_equal_approx(target),"impact at hit position")
		expect(not weapon.transform.is_equal_approx(at_guard),"attack responds "+id)
		hands.hurt()
		for i in 22:
			hands.animate(.035,.65,false,false)
			verify_grip(hands,stats.style)
		for consumable in ["bandage","salve","ration"]:
			hands.use_item(consumable)
			hands.animate(.25,.0,false,false)
			expect(held.get_node("Provision").visible and not weapon.visible,"lift "+consumable)
			hands.animate(.48,.0,false,false)
			expect(not held.get_node("Provision").visible and weapon.visible,"return weapon")
			verify_grip(hands,stats.style)
		expect(not fx.visible,"old impact expired")
		if stats.style in ["bow","crossbow"]:
			var nock:=held.get_node("NockedArrow" if stats.style=="bow" else "Weapon/Bolt") as Node3D
			expect(nock.visible,"nock restored")
			hands.sync({"bag":[]},stats,era)
			hands.animate(.0,0.,false,false)
			expect(not nock.visible,"empty quiver")
		hands.strike({"position":target,"hit":true})
		hands.clear_effects()
		if id in ["knife_flint","gladius"]:
			hands.strike()
			hands.animate(stats.delay*.20,0.,false,false)
			var point:=weapon.transform*(Vector3.BACK*float(Hands.POINT[id]))
			expect(absf(point.x)<.001 and absf(point.y)<.001,"blade point reaches the reticle")
			expect(absf(weapon.position.x)>.09,"hilt leaves blade visible")
		expect(not fx.visible,"tile switch clears effects")
		expect(JSON.stringify(p)==original,"visual animation must never mutate saves")
	for era in 7:
		var p:=kit(Items.MELEE[era],era)
		var stats:=Kit.stats(p)
		var actor:=Hands.third_person(p,stats,era)
		root.add_child(actor)
		expect(actor.scale.is_equal_approx(Vector3.ONE*1.66),"champion height")
		expect(actor.has_meta("human_player"),"idle animations attached")
		expect(actor.has_meta("held_weapon"),"visible weapon on foot")
		var shield:=actor.find_child("EquippedShield",true,false) as MeshInstance3D
		expect(shield!=null,"shield follows the left palm")
		expect(not shield.material_override.get_shader_parameter("uCameraDepth"),"portrait uses world depth")
		actor.rotation.y=Hands.pose_portrait(actor)
		expect(actor.get_meta("human_player").current_animation.ends_with("_ready"),"weapon ready in portrait")
		Motion.new().apply(actor,.75,false)
		actor.free()
	var archery:=kit("bow_composite",1)
	var archer:=Hands.third_person(archery,Kit.stats(archery),1)
	root.add_child(archer)
	expect(archer.find_child("String",true,false)!=null,"bowstring follows the bow")
	expect(archer.find_child("ShoulderStrap",true,false)!=null,"shield stowed while bow is in use")
	expect(Hands.pose_portrait(archer)>.0,"turn bow towards viewer")
	archer.free()
	var empty:={"bag":[]}
	Kit.ensure(empty,0)
	hands.sync(empty,Kit.stats(empty),0)
	hands.strike()
	hands.animate(.07,.0,true,false)
	expect(hands.get_node("HeldEquipment/Weapon").get_child_count()==0,"no hidden default weapon")
	verify_grip(hands,"fist")
	hands.movement_pose(.16,Vector2.RIGHT,.5,false,0.,true,.32)
	hands.animate(.16,0.,false,false)
	var rig:Node3D=hands.get_node("HeldEquipment")
	expect(rig.rotation.z>.15,"directional roll")
	var dodge:=rig.transform
	hands.animate(0.,0.,false,false)
	expect(rig.transform.is_equal_approx(dodge),"paused dodge")
	hands.movement_pose(.16,Vector2.ZERO,.5,true,-7.,false,.32)
	hands.movement_pose(.02,Vector2.ZERO,.5,false,0.,false,.32)
	hands.animate(.02,0.,false,false)
	expect(rig.position.y<-.025,"landing absorbs fall")
	camera.free()
	await process_frame
	print("PLAYER ARMS weapons=%d checks=%d failures=%d"%[count,checks,failures])
	quit(1 if failures>0 else 0)
