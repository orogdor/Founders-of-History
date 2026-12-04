extends SceneTree
## Rätsepa maja kujundaja: avab paneeli, valib rõivaid ja kangaid, salvestab ja kontrollib, et linlased saavad uued riided.
## Käivita: godot --path . --resolution 1280x800 -s tests/tailor_panel.gd -- <pilt.png> <ajastu 0-2>
const TailorPanel=preload("res://scripts/tailor_panel.gd")
const Tailor=preload("res://scripts/tailor_outfits.gd")
const Humans=preload("res://scripts/human_factory.gd")
var out:=""
func _initialize():
	out=OS.get_cmdline_user_args()[0];call_deferred("run")
func run():
	var era:=int(OS.get_cmdline_user_args()[1])
	var layer:=CanvasLayer.new();root.add_child(layer)
	var panel:=TailorPanel.new();layer.add_child(panel)
	assert(panel.open_tailor(era,{}),"Paneel peab avanema")
	var got: Array=[]
	panel.accepted.connect(func(d):got.append(d))
	for f in 6:await process_frame
	# vali teine kuub ja muuda kangast
	var slots:=Tailor.slots_for(era,"male")
	var kuub:=Tailor.variants(era,"male","kuub")
	if kuub.size()>1:
		panel.design().pieces["kuub"]={"id":str(kuub[1].id),"f":kuub[1].f.duplicate(true)}
	panel.slot="kuub";var f: Dictionary=panel.design().pieces.kuub.f
	if era>0:f.mat="wool";f.pat="stripes";f.c1="#9a3b2a";f.c2="#cbb995";f.trim="zigzag";f.stitch="running";f.weave="twill"
	f.wear=0.4
	panel.refresh_person();panel.rebuild_side()
	for i in 20:await process_frame
	root.get_texture().get_image().save_png(out)
	panel.accept()
	assert(got.size()==1 and got[0].has(Tailor.key_of(era,"male")) and got[0].has(Tailor.key_of(era,"female")),"Salvestus peab andma mõlema soo kujunduse")
	# linlane saab salvestatud kujunduse
	Tailor.set_city({"economy":{"buildings":[{"type":"tailor","ready":true,"tailorOutfits":got[0]}]}})
	var p:=Humans.create("man",era,"",42);root.add_child(p)
	assert(str(p.get_node("Body").get_meta("hc_outfit","")).contains("\"custom\":true"),"Linlane peab kandma rätsepa kujundust")
	Tailor.set_city({})
	print("TAILOR_PANEL_OK ",out," pesad ",slots.size())
	quit()
