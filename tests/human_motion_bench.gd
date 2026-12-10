extends SceneTree
## Liigutuste arvutuse kiirus: 150 inimest (töötegijad, istujad, vestlejad, kõndijad) 300 kaadrit.
## godot --headless --path . -s tests/human_motion_bench.gd
const Humans=preload("res://scripts/human_factory.gd")
const Motion=preload("res://scripts/human_motion.gd")
func _initialize() -> void:call_deferred("run")
func run() -> void:
	var world:=Node3D.new();root.add_child(world)
	var cam:=Camera3D.new();world.add_child(cam);cam.current=true;cam.position=Vector3(20,5,30)
	var acts:=["","chop","build","sit","talk","gather","carry"]
	var people: Array=[]
	for i in 150:
		var p:=Humans.create("man" if i%2==0 else "woman",0,"",i);p.scale=Vector3.ONE*1.66;p.position=Vector3(i%15*3.0,0,i/15*3.0);world.add_child(p)
		people.append([p,Motion.new(),acts[i%acts.size()],i%5==0])
	await process_frame
	print("BENCH ms/kaader 150 inimest: ",measure(people,0))
	# Kaugvaade (kaamera üle 110 m): kaugeid inimesi uuendatakse harvem (HumanMotion.skip_far_frame).
	cam.position=Vector3(20,110,140)
	print("BENCH kaugelt, harvem uuendus: ",measure(people,300))
	Motion.far_lod=false
	print("BENCH kaugelt, iga kaader: ",measure(people,600))
	Motion.far_lod=true
	quit()

func measure(people: Array,start: int) -> float:
	var t0:=Time.get_ticks_usec()
	for f in range(start,start+300):
		for q in people:
			if q[3] and f%90==0:q[0].rotation.y=f*0.05
			q[1].apply(q[0],f/30.0,q[3],q[2] if not q[3] else "",1.0,0.07 if q[3] else -1.0)
	return snappedf((Time.get_ticks_usec()-t0)/300.0/1000.0,0.001)
