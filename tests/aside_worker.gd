extends SceneTree
## The second core: jobs stop when the game wants its turn, never run beside it, and finish
## when asked to. People on screen walk evenly between irregular economic steps.
const Aside:=preload("res://scripts/aside.gd")
const View:=preload("res://scripts/detail_view.gd")
const Life:=preload("res://scripts/village_life.gd")
var failures:=0
var count:=0
var seen:=[]

func check(value: bool,label: String) -> void:
	if not value:failures+=1;push_error(label)

func _initialize() -> void:run.call_deferred()

func long_job() -> void:
	seen.append(Aside.inside())
	for i in 400000:
		count+=1;Aside.breathe()
	Aside.later(func():seen.append("later:%s"%Aside.inside()))
	Aside.settled(func():seen.append("settled:%s"%Aside.inside()))

func run() -> void:
	var aside:=Aside.new();aside.start(self)
	check(not Aside.inside(),"The main thread is never inside a job")
	aside.submit(long_job);aside.submit(func():seen.append("second"))
	aside.release();OS.delay_msec(4);aside.pause()
	var held:=count
	check(held>0 and held<400000,"A job is cut into slices");OS.delay_msec(6)
	check(count==held,"A paused job does nothing")
	check(aside.busy(),"The rest of the work is remembered")
	aside.drain()
	check(count==400000 and not aside.busy(),"Draining finishes every job")
	check(seen==[true,"second","later:false","settled:false"],"Calls that need nodes run on the main thread: "+str(seen))
	check(aside.stuck==0,"No pause ran out of time")
	aside.submit(long_job);aside.release();aside.forget();check(not aside.busy(),"A new game starts without old jobs")
	# A town that comes into focus: its begun step is finished, a waiting one is dropped, and
	# the work for the others stays where it was.
	var near:={"id":1};var far:={"id":2};count=0;seen.clear()
	aside.submit(long_job,false,near);aside.submit(func():seen.append("far"),false,far);aside.submit(func():seen.append("near again"),false,near)
	aside.release();OS.delay_msec(4);aside.hand_over(near)
	check(count==400000 and not seen.has("near again") and aside.jobs.size()==1,"The step of the town in focus is finished alone: %d %s"%[count,seen])
	aside.submit(func():seen.append("soon"),true);aside.drain()
	check(seen.find("soon")>0 and seen.find("soon")<seen.find("far") and not seen.has("near again"),"Work for the camera goes first: "+str(seen))
	check(aside.stuck==0,"Handing a town over ran out of time")
	aside.close()
	# A walk of 2 m/s, seen at 60 frames a second, with steps that come late or early.
	var view:=View.new();view.sim_step=.1
	var steps:=[.1,.117,.1,.133,.1,.117,.1,.1,.15,.117];var at:=0.0;var next:=0.0;var k:=0;var sim:=Vector2.ZERO
	var moves:=[];var last:=Vector2.ZERO
	while at<6.0:
		if at>=next:
			sim=Vector2(at*2.0,0);next+=steps[k%steps.size()];k+=1
		var shown:=view.smooth_point("walker",sim,at)
		if at>1.0:moves.append(shown.x-last.x)
		last=shown;at+=1.0/60.0
	moves.sort()
	check(moves[0]>.012 and moves[-1]<.055,"Nobody stops or jumps between steps: %.3f–%.3f m a frame"%[moves[0],moves[-1]])
	view.free()
	var actor:={};last=Vector2.ZERO;at=0.0;moves.clear()
	while at<16.0:
		var shown:=Life.on_the_way(actor,Vector2(floorf(at/2.0)*4.2,0),at)
		if at>5.0:moves.append(shown.x-last.x)
		last=shown;at+=1.0/60.0
	moves.sort();check(moves[0]>.015 and moves[-1]<.06,"A traveller walks evenly between two reports: %.3f–%.3f"%[moves[0],moves[-1]])
	print("ASIDE_WORKER failures=%d"%failures)
	quit(1 if failures else 0)
