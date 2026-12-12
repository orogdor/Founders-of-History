extends SceneTree
## Rätsepa maja kujundaja: avab paneeli, valib rõivaid ja kangaid, salvestab ja kontrollib, et linlased saavad uued riided.
## Käivita: godot --path . --resolution 1280x800 -s tests/tailor_panel.gd -- <pilt.png> <ajastu 0-6>
const TailorPanel=preload("res://scripts/tailor_panel.gd")
const Tailor=preload("res://scripts/tailor_outfits.gd")
const Clothes=preload("res://scripts/clothing_economy.gd")
const Humans=preload("res://scripts/human_factory.gd")
var out:=""
func _initialize():
	call_deferred("run")
func run():
	var args:=OS.get_cmdline_user_args()
	if not args.is_empty():out=args[0]
	var era:=int(args[1]) if args.size()>1 else 1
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
	if not out.is_empty() and DisplayServer.get_name()!="headless":root.get_texture().get_image().save_png(out)
	panel.accept()
	assert(got.size()==1 and got[0].has(Tailor.key_of(era,"male")) and got[0].has(Tailor.key_of(era,"female")),"Salvestus peab andma mõlema soo kujunduse")
	# Saving the design is free. The player model changes only after a paid lot.
	var tailor: Dictionary={"type":"tailor","ready":true,"hp":350,"assigned":1.,"tailorOrderV1":1,"tailorOutfits":got[0]}
	var stock: Dictionary={}
	for key in ["cloth_fiber","cloth_pigment","raw_hide","tanned_hide","cloth","wool_cloth","bronze","iron","dyes","jewelry","wood","stone","steel","oil","rubber","silkcloth"]:stock[key]=20.
	var town: Dictionary={"team":0,"economy":{"realms":[{"pop":3,"resources":stock}],"buildings":[tailor]}}
	Tailor.set_city(town)
	var p:=Humans.create("man",era,"",42);root.add_child(p)
	assert(not str(p.get_node("Body").get_meta("hc_outfit","")).contains("\"custom\":true"),"Tasuta eelvaade ei ole väljaantud rõivas")
	assert(Clothes.tick(town,era,Clothes.PERIOD,[tailor]),"Töötav rätsep peab varudest rõiva tootma")
	Tailor.set_city(town)
	Humans.dress(p,era)
	assert(str(p.get_node("Body").get_meta("hc_outfit","")).contains("\"custom\":true"),"Linlane peab kandma rätsepa kujundust")
	Tailor.set_city({})
	print("TAILOR_PANEL_OK ",out," pesad ",slots.size())
	quit()
