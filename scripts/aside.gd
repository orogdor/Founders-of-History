extends RefCounted
## Work that would hold up a frame runs on a second processor core while the picture is
## being drawn. The worker and the game never touch the game state at the same time: the
## worker is released when drawing begins and stops at its next `breathe()` before the
## game reads input or takes its next step.
##
## A job must not use nodes. `later()` keeps a call for the main thread.

static var inside_job:=false # only the worker reads or writes this while it runs
static var worker_id:=-1
static var stop:=false
static var running:=false
static var gate:=Semaphore.new()
static var idle:=Semaphore.new()
static var longest_gap:=0
static var last_breath:=0
static var gap_trace:Array=[]
static var trace:=false

var thread:Thread
var jobs:Array=[] # what to do and the town it steps, or null
var hurried:=0 # so many of the first jobs were wanted soon
var current_town:Variant=null
var only_this:=false
var current:=false
var released:=false
var quitting:=false
var waiting_since:=0
var stuck:=0
var headless:=false
var walls_due:=false
var last_release:=0
static var afterwards:Array[Callable]=[]

func start(tree: SceneTree) -> void:
	if thread!=null:return
	gate=Semaphore.new();idle=Semaphore.new();stop=false;running=false
	afterwards.clear()
	headless=DisplayServer.get_name()=="headless"
	thread=Thread.new();thread.start(work)
	# These come before any script of the frame, and before any input reaches a control.
	tree.process_frame.connect(pause)
	tree.physics_frame.connect(pause)
	tree.root.window_input.connect(func(_event):pause())
	tree.root.size_changed.connect(pause)
	RenderingServer.frame_pre_draw.connect(release)

func live() -> bool:
	return thread!=null

func busy() -> bool:
	return current or not jobs.is_empty()

## `soon` puts the job before the others: the camera is on its way to what it makes.
func submit(job: Callable,soon:=false,town: Variant=null) -> void:
	if jobs.is_empty() and not current:waiting_since=Time.get_ticks_msec()
	if soon:jobs.insert(mini(hurried,jobs.size()),[job,town]);hurried+=1
	else:jobs.append([job,town])

## True inside a job: no nodes, no waiting for the renderer.
static func inside() -> bool:
	return running and inside_job and OS.get_thread_caller_id()==worker_id

## Keep a call that needs nodes until the main thread has its turn.
static func later(call_: Callable) -> void:
	afterwards.append(call_)

## Call at once on the main thread, or when the job has given the turn back.
static func settled(call_: Callable) -> void:
	if inside():afterwards.append(call_)
	else:call_.call()

## Long loops call this now and then. It costs next to nothing unless the game wants
## its turn back.
static func breathe() -> void:
	if not running:return
	if trace:measure()
	if not stop or OS.get_thread_caller_id()!=worker_id:return
	idle.post();gate.wait()
	if trace:last_breath=Time.get_ticks_usec()

static func measure() -> void:
	if OS.get_thread_caller_id()!=worker_id:return
	var now:=Time.get_ticks_usec();var gap:=now-last_breath
	if last_breath>0 and gap>2500:gap_trace.append([gap,get_stack()])
	last_breath=now

func work() -> void:
	worker_id=OS.get_thread_caller_id()
	while true:
		gate.wait()
		if quitting:break
		inside_job=true
		if trace:last_breath=Time.get_ticks_usec()
		while not jobs.is_empty():
			var row:Array=jobs.pop_front();current_town=row[1];current=true;hurried=maxi(0,hurried-1)
			if row[0].is_valid():row[0].call()
			current=false;current_town=null
			if only_this:stop=true
			breathe()
		inside_job=false
		idle.post()

func release() -> void:
	if released or not busy() or quitting:return
	stop=false;released=true;running=true;last_release=Time.get_ticks_msec()
	gate.post()

## Wait for the worker to stop. Measuring a house builds its mesh, and that job then waits
## for the renderer; it can only go on if the queue of the renderer is emptied here.
func settle(limit_msec:int) -> bool:
	var from:=Time.get_ticks_usec()
	while not idle.try_wait():
		var waited:=Time.get_ticks_usec()-from
		if waited>1000:RenderingServer.force_sync()
		if waited>limit_msec*1000:
			stuck+=1
			if stuck==1:push_warning("A background job did not pause in time.")
			return false
		OS.delay_usec(20)
	return true

func pause() -> void:
	if released:
		stop=true
		if not settle(400):return
		released=false;running=false
	if not afterwards.is_empty():
		var calls:=afterwards.duplicate();afterwards.clear()
		for call_:Callable in calls:
			if call_.is_valid():call_.call()

## Called once a frame after the game's own step.
func keep_going() -> void:
	if released:return
	if headless or Time.get_ticks_msec()-last_release>120:share(3000 if headless else 2000)

## Where drawing leaves no time over (a minimised window, a very fast frame) the job still
## gets a small share of the frame.
func share(usec:=2000) -> void:
	if not busy() or released:return
	release();OS.delay_usec(usec);pause()

## Finish everything that is under way: before saving, loading and leaving.
func drain() -> void:
	if thread==null:return
	pause()
	while busy():
		if released:pause();continue
		stop=false;released=true;running=true
		gate.post()
		while not settle(1000):pass
		released=false;running=false
	pause()

## A town comes into focus and the main thread runs it from now on. A step of it that has
## not begun is dropped, the time stays on the clock of the town; one that has begun is
## finished. All other work waits for its turn.
func hand_over(town: Variant) -> void:
	if thread==null:return
	pause()
	for i in range(jobs.size()-1,-1,-1):
		if jobs[i][1]==null or not is_same(jobs[i][1],town):continue
		jobs.remove_at(i)
		if i<hurried:hurried-=1
	if not current or current_town==null or not is_same(current_town,town):return
	only_this=true;stop=false;released=true;running=true
	gate.post()
	while not settle(1000):pass
	only_this=false;released=false;running=false
	pause()

func forget() -> void:
	pause();jobs.clear();hurried=0;drain();afterwards.clear();walls_due=false

func close() -> void:
	if thread==null:return
	drain();quitting=true;gate.post();thread.wait_to_finish();thread=null
