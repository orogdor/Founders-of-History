extends SceneTree
## Work on the look of the land beside the picture: jobs that read a tile are finished before
## the tile goes, a save does not wait for them, and the faster height gives the same land.
const Aside=preload("res://scripts/aside.gd")
const Terrain=preload("res://scripts/detail_terrain.gd")
const Cover=preload("res://scripts/detail_ground_cover.gd")
var failures:=0
func check(ok:bool,text:String)->void:
	if not ok:failures+=1;push_error(text)

func _initialize()->void:run.call_deferred()

func run()->void:
	heights()
	await jobs()
	print("SMOOTH_CROSSING_OK" if failures==0 else "failures %d"%failures)
	quit(1 if failures>0 else 0)

func heights()->void:
	var r:=RandomNumberGenerator.new();r.seed=7
	var values:=PackedVector4Array()
	for i in 289:values.append(Vector4(0,0,r.randf()*20.,0))
	var grid:=Terrain.rendered_height_grid(values);var worst:=0.
	for i in 4000:
		var p:=Vector2(r.randf_range(-116,116),r.randf_range(-101,101))
		if i<33:p=Vector2(-112.5+i*225./32.,-97.5+i*195./32.)
		worst=maxf(worst,absf(Terrain.visual_rendered_height([],values,p.x,p.y)-Terrain.rendered_height_on_grid(grid,p.x,p.y)))
	check(worst<.001,"The land lies %f away from its mesh"%worst)

func jobs()->void:
	var aside:=Aside.new();aside.start(self);aside.headless=false
	# A tile that goes while its grass is being planted: the job ends first.
	var tile:=Cover.new();tile.biome="grassland"
	var seen:=[]
	aside.submit_look(func()->void:
		for i in 400:
			OS.delay_usec(100);Aside.breathe()
		seen.append(tile.biome),[tile])
	aside.release();OS.delay_msec(4);aside.pause()
	check(seen.is_empty(),"The job did not stop for the frame")
	tile.free()
	check(seen==["grassland"],"The tile went before the job that read it")
	# A job for a tile that is gone already does not run.
	var gone:=Cover.new()
	aside.submit_look(func()->void:seen.append("late"),[gone])
	gone.free()
	aside.share(3000)
	check(seen.size()==1,"A job ran for a tile that is gone")
	# Saving finishes the game's own work and leaves out what is only for the eye.
	var before:=aside.dropped
	aside.submit_look(func()->void:seen.append("look"),[])
	aside.submit(func()->void:seen.append("town"))
	aside.drain()
	check(seen.back()=="town" and not "look" in seen and aside.dropped==before+1,"A save waits for grass, or forgets a town")
	aside.close()
	await process_frame
