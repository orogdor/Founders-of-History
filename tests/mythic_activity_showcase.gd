extends SceneTree
const Folk=preload("res://scripts/folk.gd")
## Orkide, goblinite ja trollide tegevuste klipid ükshaaval (tööriist käes, õiges asendis).
## godot --path . --resolution 1600x900 -s tests/mythic_activity_showcase.gd -- <kaust> [liik] [klipp]
## Ilma kaustata kontrollib, et iga liigi iga tegevuse klipp on olemas ja istuja/põlvitaja puus laskub.
const MythicWorld=preload("res://scripts/mythic_world.gd")
const Motion=preload("res://scripts/mythic_creature_motion.gd")
const Village=preload("res://scripts/mythic_village_life.gd")
## klipp -> klipi osa, mille kaadrit näidata (löögid tõste tipus)
const MOMENT:={"chop":.5,"smash":.5,"hammer":.5,"stretch":.15,"drink":.5,"lift":.3,"scoop":.3,"rummage":.78,"gnaw":.42}
var out_dir:=""
var problems:=0

func _initialize() -> void:
	var a:=OS.get_cmdline_user_args();if a.size()>0:out_dir=a[0]
	call_deferred("run")

## Kõik klipid, mida küla elu (mythic_village_life.gd) sellele liigile annab.
func clips_for(kind: String) -> Array:
	var out: Array=["idle"]
	var variants: Dictionary=Village.VARIANTS.get(kind,{})
	for act in variants:
		for c in variants[act]:if not c in out:out.append(c)
	match kind:
		"orc":out.append_array(["chop","scrape","tend","spar","lift","scoop","haul"])
		"goblin":out.append_array(["dig","lift","scoop","haul","prowl","count","hammer"])
		"troll":out.append_array(["smash","push","lift","shoulder"])
	for key:String in Motion.Poses.LOCAL[kind]:
		if key not in out:out.append(key)
	for key:String in Motion.Poses.SHARED:
		if kind=="troll" and key in ["scoop","pour","water_walk","hone"]:continue
		if key not in out:out.append(key)
	return out

func run() -> void:
	var w:=Node3D.new();root.add_child(w)
	var cam:=Camera3D.new();cam.fov=35;w.add_child(cam)
	if out_dir!="":
		var env:=WorldEnvironment.new();var e:=Environment.new();var sky:=Sky.new();sky.sky_material=ProceduralSkyMaterial.new();e.background_mode=Environment.BG_SKY;e.sky=sky
		e.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR;e.ambient_light_color=Color("aeb8c4");e.ambient_light_energy=0.7;e.tonemap_mode=Environment.TONE_MAPPER_ACES;e.tonemap_exposure=0.9;env.environment=e;w.add_child(env)
		var sun:=DirectionalLight3D.new();sun.rotation_degrees=Vector3(-40,40,0);sun.shadow_enabled=true;w.add_child(sun)
		var g:=MeshInstance3D.new();var pm:=PlaneMesh.new();pm.size=Vector2(400,400);g.mesh=pm;var gm:=StandardMaterial3D.new();gm.albedo_color=Color(0.36,0.45,0.27);g.material_override=gm;w.add_child(g)
	var ui:=CanvasLayer.new();w.add_child(ui);var label:=Label.new();label.position=Vector2(560,20);label.add_theme_font_size_override("font_size",40)
	label.add_theme_color_override("font_outline_color",Color.BLACK);label.add_theme_constant_override("outline_size",10);ui.add_child(label)
	var mw:=MythicWorld.new()
	var args:=OS.get_cmdline_user_args()
	for kind in ["orc","goblin","troll"]:
		if args.size()>1 and args[1]!=kind:continue
		var clips:=clips_for(kind)
		if args.size()>2:clips=[args[2]]
		var cols:=6;var tw:=320;var th:=360
		var sheet:=Image.create(tw*cols,th*ceili(clips.size()/float(cols)),false,Image.FORMAT_RGBA8)
		for i in clips.size():
			var clip: String=clips[i]
			var model:=mw.instantiate_creature(kind,i)
			w.add_child(model);model.rotation.y=0.6
			var player: AnimationPlayer=model.get_meta("player")
			if not player.has_animation(clip):problems+=1;print("PUUDUB KLIPP ",kind," ",clip);model.free();continue
			mw.set_clip(model,clip,false)
			player.stop();player.play(clip,0.0)   # ilma üleminekuta: kaader näitab puhast asendit
			var length:=player.get_animation(clip).length
			player.seek(length*float(MOMENT.get(clip,.25)),true)
			player.speed_scale=0.0
			var skeleton:=model.find_child("Skeleton3D",true,false) as Skeleton3D
			var hips:=skeleton.get_bone_global_pose(Folk.bone(skeleton,"root")).origin.y
			var stand:=skeleton.get_bone_global_rest(Folk.bone(skeleton,"root")).origin.y
			var stance: String=Motion.CLIPS.get(clip,["","",""])[2]
			if stance in ["sit","kneel","crouch"] and hips>stand*.8:problems+=1;print("PUUS EI LASKUNUD ",kind," ",clip," ",snappedf(hips,0.01),"/",snappedf(stand,0.01))
			if Motion.TOOLS.has(clip):
				var holder: Node3D=model.get_meta("tool_holder") if model.has_meta("tool_holder") else null
				var tool_name:="Tool_"+str(Motion.TOOLS[clip])
				var tool: Node3D=model.get_node_or_null(tool_name) if holder==null or not holder.has_node(tool_name) else holder.get_node(tool_name)
				if tool==null or not tool.visible:
					problems+=1;print("TÖÖRIIST PUUDUB ",kind," ",clip)
			MythicWorld.WorkPose.animate(model,kind,clip,clip in ["water_walk","pour","haul","shoulder"],player)
			if MythicWorld.WorkPose.KITS.has(clip):
				if not model.has_meta("work_pose") or not model.get_meta("work_pose").kit.visible:
					problems+=1;print("KÄEASEND PUUDUB ",kind," ",clip)
			if out_dir!="":
				var head:=skeleton.get_bone_global_rest(Folk.bone(skeleton,"head")).origin.y*1.15
				cam.position=model.position+Vector3(head*1.5,head*.75,head*2.1);cam.look_at(model.position+Vector3(0,head*.48,0))
				label.text=clip
				await process_frame;await process_frame
				var img:=root.get_texture().get_image();img.convert(Image.FORMAT_RGBA8)
				var s:=img.get_height();img=img.get_region(Rect2i(img.get_width()/2-int(s*.45),0,int(s*.9),s));img.resize(tw,th,Image.INTERPOLATE_LANCZOS)
				sheet.blit_rect(img,Rect2i(0,0,tw,th),Vector2i((i%cols)*tw,(i/cols)*th))
			model.free()
		print("LIIK ",kind," klippe ",clips.size())
		if out_dir!="":sheet.save_png("%s/tegevused_%s.png" % [out_dir,kind]);print("PILT ",kind)
	mw.free()
	print("MYTHIC_ACTIVITIES_OK" if problems==0 else "MYTHIC_ACTIVITIES_VIGU %d" % problems)
	quit(0 if problems==0 else 1)
