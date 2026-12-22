extends SceneTree
## Cosmetic role separation through the same issue and dressing entry points
## as the equipment preview and the in-world soldiers.
const Heroes=preload("res://scripts/hero_wardrobe.gd")
const Rules=preload("res://scripts/wardrobe_issue.gd")
const Humans=preload("res://scripts/human_factory.gd")
const Tailor=preload("res://scripts/tailor_outfits.gd")
const Preview=preload("res://scripts/equipment_workshop.gd")
var checks:=0
var failures:=0
var looks:=0
var soldiers:=0
var pairs:=0

func _initialize()->void:
	# These cuts dress the Renaissance and later, and the earlier look when the new wardrobe is switched off.
	load("res://scripts/attire.gd").enabled=false
	run.call_deferred()

func check(ok:bool,what:String)->void:
	checks+=1
	if not ok:
		failures+=1
		printerr("FAIL ",what)

func issue(kind:String,kit:Dictionary={},uniform:String="standard",grade:String="standard")->Dictionary:
	return Tailor.Wardrobe.military(kind,Rules.era_of(kind),Color("2d918a"),uniform,grade,kit).pieces

func ordinary()->void:
	for kind:String in Rules.PATTERNS.data.army:
		var age:=Rules.era_of(kind)
		var base:Array=Rules.PATTERNS.data.army[kind]
		for uniform:String in ["standard","field"]:
			for grade:String in ["mobilized","standard","elite"]:
				var stock:=issue(kind,{},uniform,grade)
				var clean:=true
				var humble:=true
				for id:String in stock:
					# Stone Age ornaments come from the village wardrobe, not the army book.
					if not Rules.PATTERNS.data.items.has(id):continue
					var f:Dictionary=stock[id].f
					var pattern:Dictionary=Rules.PATTERNS.data.items[id]
					if f.has("forge_helmet") or f.has("crest") or f.has("armour_forge") or f.has("armour_mark"):
						clean=false
					if f.has("armour_site"):
						var device:Vector4=Tailor.material_for(f).get_shader_parameter("uDevice")
						if device.w>=0.:humble=false
					if pattern.slot in Rules.FINISH_SLOTS and not f.get("rank_and_file",false):humble=false
					if f.mat!=pattern.f.mat and not (age==0 and id=="mil_team_sash"):clean=false
					if pattern.get("team",false) and f.c1!="#"+Rules.pigment(Color("2d918a")).to_html(false):clean=false
				check(humble and clean,kind+" "+grade+" "+uniform+" muted stock material and team dye")
				if uniform=="standard":
					# Stone Age ornaments are extra village pieces; the camp tunic
					# trades the hide belt for the woven team belt.
					var issued: Array=stock.keys().filter(func(k):return Rules.PATTERNS.data.items.has(k) and not (kind=="axeman" and k=="mil_team_sash"))
					var listed: Array=base.filter(func(k):return not (kind=="axeman" and k=="stone_hide_belt"))
					check(issued==listed,kind+" original standard issue cuts")
				soldiers+=1
		var dress:=issue(kind,{},"dress")
		check(not dress.values().any(func(piece):return piece.f.has("rank_and_file")),kind+" paid dress is exempt")
		var design:=Rules.generate(kind,541)
		var before:=design.duplicate(true)
		var user_pieces:=issue(kind,design)
		check(design==before and not user_pieces.values().any(func(piece):return piece.f.has("rank_and_file")),kind+" authored generation stays exempt")
		check(Rules.pattern_cost(kind,{}).is_empty() and Rules.fitting_time(kind,"standard",{})==0.,kind+" no kit price change")

func camp_outfit()->void:
	for uniform:String in ["standard","field"]:
		var stock:=issue("axeman",{},uniform)
		var coat:Dictionary=stock.mil_hide_armor
		check(coat.id=="mil_team_tunic_male" and coat.f.mat=="leather" and coat.f.armour_site==13,uniform+" sleeved hide silhouette")
		check(stock.stone_hide_trousers.f.c1!=coat.f.c1 and stock.mil_team_sash.f.armour_site==14,uniform+" separate legs and team belt")
		var saved:={"body":"mil_hide_armor","legs":"wraps"}
		var custom:=issue("axeman",saved,uniform)
		check(custom.mil_hide_armor.id=="mil_hide_armor_male" and custom.stone_fur_boots.f.leg_style=="wraps",uniform+" saved cut and leg choice preserved")
	check(issue("axeman",{},"dress").mil_hide_armor.id=="mil_hide_armor_male","no camp override on paid dress")
	check(issue("bronze_axeman").values().all(func(p):return p.f.get("armour_site",0)<13),"camp cut limited to Stone Age")

func profiles()->void:
	for age in 7:
		var kind:=Heroes.kind_for_age(age)
		check(Rules.era_of(kind)==age,"Legal carrier "+kind)
		var generated:={}
		for key in [-5,-4,-3,0,1,2,3,511]:
			var choice:=Heroes.look(age,key)
			check(choice.style!="myth" and choice==Heroes.look(age,key),kind+" repeatable, mythic opt-in")
			generated[choice.style]=true
		check(generated.size()==3,kind+" three identities")
		var seen:={}
		for style:String in Heroes.options(age):
			var look:=Heroes.look(age,7,style)
			var kit:Dictionary=look.kit
			var tag:=kind+" "+style
			check(look.kind==kind and look.style==style and look.issue=="standard" and look.grade=="standard",tag+" neutral issue")
			check(kit.head==Heroes.HEADS[age] and kit.body==Heroes.BODIES[age],tag+" fixed base articles")
			check(kit.head in Rules.CAPS[age] and kit.body in Rules.ARMOUR[age],tag+" period cuts")
			check(Rules.clean(kind,JSON.parse_string(JSON.stringify(kit)))==kit,tag+" save-safe appearance")
			var key:=JSON.stringify(kit,"",true)
			check(not seen.has(key),tag+" distinct outfit")
			seen[key]=true
			var pieces:=issue(kind,kit)
			var head:Dictionary=pieces[kit.head].f
			var body:Dictionary=pieces[kit.body].f
			check(not head.has("rank_and_file") and not body.has("rank_and_file"),tag+" automatic hero stays dressed")
			check((head.has("forge_helmet"))==(age in [1,2,3,4]),tag+" precision helmet only on supported cuts")
			check((body.has("armour_forge"))==(age<=4),tag+" precision suit only on supported cuts")
			if age in [1,2,3,4]:
				check(kit.helmet_front in Rules.HelmetFront.options(kit.head) and kit.forge_helmet.crown in Rules.HelmetFront.crowns(kit.head),tag+" legal front and crown")
				check((kit.forge_helmet.has("sides") and kit.armour_forge.mythic)==(style=="myth"),tag+" fantasy opt-in")
			if age==0:
				check(head.mat=="fur" and body.mat=="leather" and not kit.has("crest"),tag+" no metal armour or crest at start")
			looks+=1
		var manual:=Rules.clean(kind,Rules.generate(kind,570))
		var saved:=manual.duplicate(true)
		var result:=Heroes.look(age,8,"raven",manual)
		check(result.kit==saved and manual==saved,kind+" explicit designs are neither merged nor modified")
		check(Heroes.look(age,4,"bad").kit==Heroes.look(age,4).kit,kind+" corrupt identifier fallback")
	check(Heroes.look(-1).kind==Heroes.kind_for_age(0) and Heroes.look(100).kind==Heroes.kind_for_age(6),"Out of range age clamped")

func dress_pairs()->void:
	for age in 7:
		var identity:=Heroes.look(age,55,"raven")
		var file:String="axeman_v262" if age==0 else identity.kind
		var p:PackedScene=load("res://assets/soldiers/split/"+file+".glb")
		for active in [false,true]:
			var a:=p.instantiate() as Node3D
			root.add_child(a)
			var supplied:Dictionary=identity.kit if active else {}
			var ok:=Humans.dress_soldier(a,identity.kind,0,380,1.66 if age==0 else 1.,identity.issue,identity.grade,supplied)
			check(ok and Humans.is_dressed_soldier(a),file+" soldier uses actual rig")
			if ok:
				Humans.follow_soldier(a,.02)
				var cap:=a.find_child("HelmetFront",true,false) as MeshInstance3D
				var shell:=a.find_child("ArmourForge",true,false) as MeshInstance3D
				check((cap!=null)==(active and age in [1,2,3,4]),file+" fitted hero head")
				check((shell!=null)==(active and age<=4),file+" fitted hero suit")
				if cap!=null:check(cap.skin!=null and cap.visibility_range_end==Humans.SOLDIER_DETAIL_DISTANCE,file+" shared visibility gate")
				if shell!=null:check(shell.skin!=null and shell.visibility_range_end==Humans.SOLDIER_DETAIL_DISTANCE,file+" fitted body binding")
			a.free()
		pairs+=1

func workshop()->void:
	var manual:=Rules.clean("infantry",{"head":"mil_iron_riveted_helm","body":"mil_mail_shirt","helmet_front":"spectacles",
		"forge_helmet":{"sides":"ram","side_size":45,"ornament":"tail","crest_dye":"ochre"},
		"armour_forge":{"left_shape":"gryphon","left_count":3,"mythic":true,"badge_size":60},"armour_mark":"knot"})
	var saved:Dictionary=JSON.parse_string(JSON.stringify(manual))
	var saved_before:=saved.duplicate(true)
	var dialog:=Preview.new()
	dialog.popup_window=false
	root.add_child(dialog)
	dialog.open("infantry",0,"standard","standard",saved)
	await process_frame
	var cap:=dialog.actor.find_child("HelmetFront",true,false) as MeshInstance3D
	check(dialog.draft==manual,"Player-authored standard kit round-trips via workshop")
	check(saved==saved_before,"Workshop does not modify the source save")
	check(cap!=null and cap.mesh.get_meta("helmet_sides")=="ram" and cap.mesh.get_meta("helmet_ornament")=="tail","Player retains side and top ornaments")
	check(dialog.actor.find_child("ArmourForge",true,false)!=null,"Player retains detailed shoulder silhouette")
	dialog.queue_free()
	await process_frame

func run()->void:
	Tailor.data()
	ordinary()
	camp_outfit()
	profiles()
	dress_pairs()
	await workshop()
	print("HERO_WARDROBE checks=",checks," issued=",soldiers," styles=",looks," pairs=",pairs," failures=",failures)
	quit(0 if failures==0 else 1)
