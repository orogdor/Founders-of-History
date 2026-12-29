extends SceneTree
const Drops=preload("res://scripts/player_drops.gd")
const J=preload("res://scripts/player_journey.gd")
const Kit=J.Kit
const Combat=preload("res://scripts/player_combat.gd")
const TILE=Vector2i(1,2)
const POS=Vector3(48.,3.,15.)
var checks:=0
var failures:=0

func expect(ok:bool,what:String)->void:
	checks+=1
	if not ok:
		failures+=1
		push_error(what)

func adventurer(age:int)->Dictionary:
	var p:=J.enter({"ages":[age]})
	J.swear(p,"Paju","warden",5.)
	J.auto_bind(p)
	J.save_place(p,TILE,POS,0.,0.)
	return p

func equipment(age:int)->void:
	var p:=adventurer(age)
	var melee:=J.shortcut(p,1)
	if not Kit.is_equipped(p,melee.uid):Kit.use(p,melee.uid)
	var before:=Kit.weight(p)
	Drops.drop(p,melee.uid,10.)
	expect(Kit.is_equipped(p,melee.uid) and p.get("finds",[]).is_empty(),"can't drop worn equipment")
	Kit.wear(p,"weapon")
	Kit.use(p,melee.uid)
	Drops.drop(p,melee.uid,10.)
	expect(Kit.stack(p,melee.uid).is_empty() and p.finds.size()==1,"dropped")
	expect(Drops.recover(p,TILE+Vector2i.RIGHT,POS,11.)=="","wrong tile")
	expect(Drops.recover(p,TILE,POS+Vector3.UP*4.,11.)=="","tower floor")
	expect(Drops.recover(p,TILE,POS+Vector3.RIGHT*3.,11.)=="","out of reach")
	p=J.enter({"ages":[age],"playerHero":JSON.parse_string(JSON.stringify(p))})
	Drops.recover(p,TILE,POS,200.)
	var taken:=J.shortcut(p,1)
	expect(not taken.is_empty() and taken.id==melee.id and taken.wear==99,"same item and condition after loading")
	expect(is_equal_approx(Kit.weight(p),before) and p.finds.is_empty(),"weight unchanged")
	expect(Drops.recover(p,TILE,POS,200.)=="","claimed once")
	Kit.add(p,"oak_pin")
	var pin_uid:=0
	for st in p.bag:
		if st.id=="oak_pin":pin_uid=int(st.uid)
	Drops.drop(p,pin_uid,201.)
	expect(pin_uid>0 and p.finds.is_empty() and Kit.count(p,"oak_pin")==1,"no lost quest item")
	var ration:=J.shortcut(p,4)
	Drops.drop(p,ration.uid,400.)
	expect(Kit.count(p,"ration")==1,"one unit from stack")
	expect(Drops.recover(p,TILE,POS,1300.)=="" and p.finds.is_empty(),"expires at 15 minutes")

func _initialize()->void:
	run.call_deferred()

func shared_sack()->void:
	# At 31.7 kg a batch of five arrows still fits, a hide does not. Test
	# both an exact overlap and an overweight item a little closer to us.
	for distance:float in [0.,1.]:
		var p:={"bag":[]}
		Kit.ensure(p,0)
		Kit.add(p,"wood",63)
		Kit.add(p,"flint",1)
		J.save_place(p,TILE,POS+Vector3.RIGHT*distance,0.,0.)
		Drops.leave(p,"arrow",5,100,0.)
		J.save_place(p,TILE,POS,0.,0.)
		Drops.leave(p,"hide",1,100,0.)
		var before:=p.duplicate(true)
		expect(Drops.closest(p,TILE,POS,1.,true).get("id")=="arrow","pickup prompt prefers a fitting item")
		expect(Drops.closest(p,TILE,POS,1.,false).get("id")=="arrow" and p==before,"compass matches without taking anything")
		Drops.recover(p,TILE,POS,1.)
		expect(Kit.count(p,"arrow")==5 and p.finds.size()==1,"pickup takes only the fitting batch")
		before=p.duplicate(true)
		expect(Drops.recover(p,TILE,POS,1.)!="" and p==before,"unavailable item retained with space warning")
		Kit.remove(p,"wood",1)
		Drops.recover(p,TILE,POS,1.)
		expect(Kit.count(p,"hide")==1 and p.finds.is_empty(),"previously blocked item collected once")

func seams()->void:
	var world:=Node3D.new()
	root.add_child(world)
	var bags:=Drops.new()
	for direction:Vector2i in [Vector2i.RIGHT,Vector2i.LEFT,Vector2i.UP,Vector2i.DOWN,Vector2i(1,-1)]:
		var p:=adventurer(0)
		var location:=Vector3(direction.x*112.,3.,direction.y*97.)
		var foot:=Vector3(-direction.x*113.,3.,-direction.y*98.)
		var tile:=TILE+direction
		J.save_place(p,TILE,location,0.,0.)
		Drops.leave(p,"wood",1,100,0.)
		var before:=Kit.count(p,"wood")
		bags.sync(world,p,tile)
		var visible_here:=false
		if is_instance_valid(bags.holder):
			for child in bags.holder.get_children():
				if child is MeshInstance3D and child.get_aabb().get_center().distance_to(foot)<.7:
					visible_here=true
		expect(visible_here,"translated sack model at the tile seam")
		expect(Drops.recover(p,tile,foot+Vector3.UP*4.,1.)=="","different floor across seam")
		expect(Drops.closest(p,tile,foot,1.,true).get("id")=="wood","pickup prompt across seam")
		Drops.recover(p,tile,foot,1.)
		expect(Kit.count(p,"wood")==before+1 and p.finds.is_empty(),"seam pickup from adjacent tile")
		expect(Drops.recover(p,TILE,location,1.)=="","no duplicate on return to original tile")
	# The hero can still stand six metres beyond the ordinary tile boundary.
	var p:=adventurer(0)
	J.save_place(p,TILE,Vector3(105.,3.,0.),0.,0.)
	Drops.leave(p,"wood",1,100,0.)
	bags.sync(world,p,TILE+Vector2i.RIGHT)
	expect(is_instance_valid(bags.holder),"reachable across outer edge of transition")
	Drops.recover(p,TILE+Vector2i.RIGHT,Vector3(-118.5,3.,0.),1.)
	expect(p.finds.is_empty(),"pickup at edge of transition")
	J.save_place(p,TILE,Vector3(103.,3.,0.),0.,0.)
	Drops.leave(p,"wood",1,100,0.)
	bags.sync(world,p,TILE+Vector2i.RIGHT)
	expect(not is_instance_valid(bags.holder),"outside transition plus reach is culled")
	expect(Drops.closest(p,TILE+Vector2i.RIGHT,Vector3(-118.5,3.,0.),1.,false).get("id")=="wood","compass still tracks distant sacks")
	world.free()

func run()->void:
	for age in 7:equipment(age)
	shared_sack()
	seams()
	var p:=adventurer(0)
	var stack:=J.shortcut(p,4)
	var count:=int(stack.count)
	for i in Drops.LIMIT:Drops.leave(p,"wood",1,100,0.)
	Drops.drop(p,stack.uid,1.)
	expect(p.finds.size()==Drops.LIMIT and stack.count==count,"bounded, no deletion when ground is full")
	var world:=Node3D.new()
	root.add_child(world)
	var bags:=Drops.new()
	bags.sync(world,p,TILE)
	var base:=bags.holder
	expect(base.get_child_count()>0,"real satchel model")
	bags.sync(world,p,TILE)
	expect(base==bags.holder,"reuse")
	bags.sync(world,p,TILE+Vector2i.DOWN)
	await process_frame
	expect(not is_instance_valid(base) and world.get_child_count()==0,"no hidden models remain")
	world.free()
	p=adventurer(0)
	# A backpack can be full by count even when the next find is tiny.
	p.bag=[]
	p.gear.weapon=0
	for i in Kit.MAX_STACKS:
		p.bag.append({"id":"knife_flint","count":1,"wear":100,"uid":100+i})
	Combat.finish(p,{"kind":"hunt","name":"Deer","species":"deer","id":"one","max":10},42.)
	expect(p.get("finds",[]).size()==1,"combat overflow stays on the ground")
	Drops.recover(p,TILE,POS,43.)
	expect(p.finds.size()==1,"claim stays available while full")
	p.bag=[]
	Drops.recover(p,TILE,POS,50.)
	expect(p.finds.is_empty() and p.bag.size()==1,"recover once after making space")
	p.finds=[null,1,{},{"id":"unknown"}]
	Drops.clean(p,51.)
	expect(p.finds.is_empty(),"ignore malformed saves")
	print("DROPS checks=",checks," failures=",failures)
	quit(1 if failures>0 else 0)
