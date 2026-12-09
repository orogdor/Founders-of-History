extends SceneTree
# Geometry invariant in shared atlas coordinates: the spring has a real
# upper shoulder, rock paint stops inland, and downstream remains low.
const Terraces=preload("res://scripts/cliff_ground.gd")

func _initialize()->void:
	run.call_deferred()

func run()->void:
	var field:=Terraces.new()
	var site:={"at":Vector2(3500.,6500.),"yaw":0.0,"size":Vector3(6.2,9.8,5.15),"variant":0,"spring":true}
	field.index_cascade(site)
	var base:Vector2=site.at
	var section:=PackedFloat32Array()
	for d in range(-65,16):
		section.append(field.lift(base+Vector2(3.1,d)))
	if section[0]>0.001 or section[-1]>0.001:
		quit_error("Slope must merge back into untouched surface on both sides")
		return
	if section[65-16]<7. or section[65-25]<5. or section[65-34]<2.:
		quit_error("No continuous upper bench behind the spring lip")
		return
	if field.lift(base+Vector2(34.,-16.))>.05:
		quit_error("Cliff apron must fade laterally, not raise a separate map region")
		return
	if field.terrace_sample(base+Vector2(3.1,-3.3)).z<.45 or field.terrace_sample(base+Vector2(3.1,-24.)).z>.01:
		quit_error("Only the cut, not the valley shelf, should be exposed rock")
		return
	# Simulate the outgoing channel underneath its own source.
	var sample:=base+Vector2(0.,-8.)
	var channel:={"a":base+Vector2(0,-20),"b":base+Vector2(0,20),"width":4.}
	for z in [-8.,3.,7.]:
		field.belts.channels[field.belts.bin_at(base+Vector2(0.,z))]=[channel]
	if field.belts.clearance(sample)>=0. or field.lift(sample)<8. or field.lift(base+Vector2(0.,7.))>.01:
		quit_error("A headwater shelf must cover the old inlet but never its downstream pool")
		return
	var beside:=Terraces.new()
	site.side_feed=true
	beside.index_cascade(site)
	var adjacent:={"a":base+Vector2(-30,20),"b":base+Vector2(30,20),"width":29.}
	beside.belts.channels[beside.belts.bin_at(sample)]=[adjacent]
	if beside.lift(sample)<7.8 or beside.lift(base+Vector2(0.,2.))>.001 or beside.lift(base+Vector2(0.,20.))>.001:
		quit_error("A side cascade should seat its bank without damming the through-stream")
		return
	var jump:=0.
	for i in range(section.size()-1):
		jump=maxf(jump,absf(section[i+1]-section[i]))
	print("CASCADE_TERRACE_OK section=",section[49]," shoulder=",section[40]," max_profile_step=",jump)
	quit()

func quit_error(message:String)->void:
	printerr(message)
	quit(1)
