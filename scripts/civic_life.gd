extends RefCounted
const Aside=preload("res://scripts/aside.gd")
## Reserve places, not extra actors. Both the offscreen simulation and the
## village renderer ask for the same resident's destination.
const C=preload("res://scripts/civic_catalog.gd")
const Districts=preload("res://scripts/district_context.gd")
const Shifts=preload("res://scripts/resident_shifts.gd")
const Families=preload("res://scripts/resident_families.gd")
const LABELS:={
	"draw_water":"Drawing water","rinse_linen":"Washing linen","mend_net":"Mending a net","sort_grain":"Sorting grain",
	"count_goods":"Checking cargo","quay_trade":"Bargaining","watch_brief":"Reporting to the watch","trail_news":"Sharing news of the road",
	"share_bread":"Sharing bread","family_chat":"Talking with neighbours","patch_clothes":"Mending clothes",
	"knapping":"Shaping flint","bronze_trade":"Exchanging bronze","inspect_arms":"Inspecting arms","guild_talk":"Trading guild news",
	"read_news":"Reading a broadsheet","shift_change":"Changing shifts","city_commute":"Meeting commuters",
	"shelter":"Sheltering from rain","loading":"Loading freight","parade":"Marching on parade","drink":"Drinking at the inn",
	"shopping":"Choosing goods at the market","show_goods":"Showing goods at the market","fire_chat":"Talking by the fire",
	"square_chat":"Talking in the square","relax":"Resting on a bench",
	"play_table":"Playing a board game","drum":"Playing the drum",
	"clap":"Clapping along","garden_visit":"Tending flowers",
	"hoop_toss":"Throwing hoops","skittles":"Playing skittles","ball_kick":"Kicking a ball",
	"cheer":"Cheering on a friend","lyre":"Plucking the lyre",
	"psaltery":"Playing the psaltery","dulcimer":"Playing the hammered dulcimer",
	"piano":"Playing the keyboard",
	"guild_meeting":"Reviewing the guild ledger","lecture":"Attending a public lecture",
	"broadsheet":"Reading a printed notice","star_chart":"Consulting a star chart",
	"technical_class":"Studying a machine drawing","timetable":"Checking train times",
	"rail_parcel":"Handling a railway parcel","lab_demo":"Following a science demonstration",
	"flight_manifest":"Checking the flight manifest"
}

static func spot(group:Array,p:Dictionary,offset:Vector2,face:Vector2,action:String)->void:
	var q:=C.at(p,offset)
	var look:=C.at(p,face)
	group.append([action,q.x,q.y,look.x,look.y,p.x,p.z,p.kind])

static func collect(life:Dictionary,city:Dictionary,buildings:Array,now:float,age:int)->void:
	Aside.breathe()
	var markets:=[]
	var seats:=[]
	var kids:=[]
	var games:=[]
	var music:=[]
	var green:=[]
	var square:=[]
	var fair:=[]
	var next:=INF
	for ctx:Dictionary in Districts.contexts(city):
		var offset:=Vector2.ZERO if is_same(ctx,city) else Vector2((int(ctx.c)-int(city.c))*225.,(int(ctx.r)-int(city.r))*195.)
		for item:Dictionary in C.entries(ctx):
			if not C.ready(item,now):
				next=minf(next,item.readyAt)
				continue
			if item.kind in C.LINES or item.kind=="lamp":continue
			var p:=item.duplicate()
			p.x+=offset.x
			p.z+=offset.y
			match p.kind:
				"square":
					if age==0:
						for k in C.BENCH_COUNT:
							var seat:=C.seat_offset(k)
							spot(square,p,seat,Vector2.ZERO,"fire_chat")
					else:
						# From the Bronze Age a neighbour can tend the market
						# stall. It never counts as a shop, production or income.
						spot(fair,p,C.STAND+Vector2(0,-.789),C.STAND+Vector2(0,1.1),"show_goods")
						for side in [-1,1]:spot(fair,p,C.STAND+Vector2(.618*side,.924),C.STAND+Vector2(0,-.61),"shopping")
						for k in 4:
							var center:=Vector2(-2.51 if k<2 else 1.94,1.66 if k<2 else -1.32)
							var partner:=Vector2(.44,.62) if k%2==0 else Vector2(-.44,-.62)
							spot(square,p,center+partner,center-partner,"square_chat")
						for k in C.BENCH_COUNT:
							# Leave the seats nearest the standing pairs empty.
							if k not in [0,3]:spot(seats,p,C.seat_offset(k),Vector2.ZERO,"relax")
				"seat":
					for x in [-.43,.43]:spot(seats,p,Vector2(x,0.),Vector2(x*.24,2.),"relax")
				"game":
					for side in [1,-1]:spot(games,p,Vector2(0.,.94*side),Vector2.ZERO,"play_table")
				"play":
					spot(kids,p,Vector2(0.,1.24),Vector2(0.,-1.25),"hoop_toss" if age<3 else "skittles" if age<6 else "ball_kick")
					for side in [1,-1]:spot(kids,p,Vector2(1.43*side,.21),Vector2.ZERO,"cheer")
				"music":
					spot(music,p,Vector2(0.,.61 if age>=5 else .55),Vector2.ZERO,C.MELODY[age])
					for side in [1,-1]:spot(music,p,Vector2(1.07*side,.91),Vector2.ZERO,"clap")
				"garden":spot(green,p,Vector2(0.,.92),Vector2.ZERO,"garden_visit")
	life.layoutAt=minf(life.layoutAt,next)
	for b:Dictionary in buildings:
		if b.type not in ["market","trading_post","merchant_house"] or b.get("disabled",false) or not b.get("ready",false) or b.get("virtual",false) or b.get("hp",1)<=0:continue
		var d:=LocalNavigation.door(b)
		var front:=Vector2(d.x-b.x,d.z-b.z).normalized()
		if front==Vector2.ZERO:front=Vector2.DOWN
		var stall:=C.create("market",Vector2(d.x,d.z),Vector2.DOWN.angle()-front.angle())
		for x in ([-1.25,1.25,-2.36,2.36] if b.type=="market" else [-1.25,1.25]):
			spot(markets,stall,Vector2(x,.92 if absf(x)<2 else 1.84),Vector2(x*.55,-1.34),"shopping")
	life.publicRevision=city.get("publicRevision",0)
	life.publicAge=age
	if markets.is_empty() and square.is_empty() and games.is_empty() and kids.is_empty() and music.is_empty() and seats.is_empty() and green.is_empty():
		life.erase("commons")
		return
	# Mix the first pair from each place before assigning the remainder.
	# In a small settlement neighbours can still play together at one table.
	var places:=[]
	var kinds:=[square,markets,games,music,seats,green]
	for group:Array in kinds:places.append_array(group.slice(0,2))
	for group:Array in kinds:places.append_array(group.slice(2))
	var young:=0
	var free:=[]
	# When everyone has a job, give short market visits first to workers
	# who can actually get there after their shift and before closing.
	var nearby:=[]
	var workers:=[]
	var destination:Variant=null
	if not fair.is_empty():destination=Vector2(fair[0][1],fair[0][2])
	elif not markets.is_empty():destination=Vector2(markets[0][1],markets[0][2])
	for person:Dictionary in life.people:
		if Families.child(person,now):
			person.publicIndex=young
			young+=1
		elif person.get("job",[]).is_empty():free.append(person)
		elif destination!=null and Shifts.offset(str(person.get("jobKind","")),int(person.id))==0.:
			var job:Array=person.job
			var walk:=Vector2(job[0],job[1]).distance_to(destination)
			# Allow for the approach from the street, then time at the stall.
			if walk/1.6+float(person.get("phase",0.))<43.:nearby.append(person)
			else:workers.append(person)
		else:workers.append(person)
	var adults:=free+nearby+workers
	for i in adults.size():adults[i].publicIndex=i
	# Keep one rotation per time slot, never a separate random draw by
	# each visitor. Real shops and the temporary stall can both be visited.
	var early:=[]
	if not fair.is_empty():
		early.append_array(fair)
		early.append_array(markets.slice(0,2))
		for group:Array in [square,music,games,green,seats]:early.append_array(group.slice(0,2))
		for group:Array in kinds:early.append_array(group.slice(2))
	var morning:=mini(square.size(),2) if not markets.is_empty() else 0
	var first_game:=mini(square.size(),2)+mini(markets.size(),2)
	var first_song:=first_game+mini(games.size(),2)
	var afternoon:=first_game if not games.is_empty() or not music.is_empty() else 0
	life.commons={"early":early,"free":free.size(),"nearby":nearby.size(),"morning":morning,
		"afternoon":afternoon,"concert":first_song if not music.is_empty() else afternoon,
		"places":places,"kids":kids,"adults":adults.size(),"children":young,"square":square}

# Visibility and the routine must rotate together. Otherwise a crowded
# city gradually stops showing the actual visitors as the days pass.
static func priority(person:Dictionary,group:Dictionary,now:float,young:bool,family:=false)->int:
	Aside.breathe()
	var count:=int(group.children if young else group.adults)
	if count<=0:return 2147483647
	var day:=floori((now+480.)/Families.DAY)
	var id:=int(person.get("publicIndex",person.id))
	if young or family:return posmod(id-day,count)
	var available:=int(group.get("free",count))
	if id<available:return posmod(id-day,available)
	var local:=int(group.get("nearby",0))
	if id<available+local:return available+posmod(id-available-day,local)
	available+=local
	if count>available:return available+posmod(id-available-day,count-available)
	return posmod(id-day,count)

static func plan(person:Dictionary,life:Dictionary,now:float,base:Dictionary)->Dictionary:
	Aside.breathe()
	if not life.has("commons"):return base
	var before_shift:bool=base.activity=="eat" and base.get("beforeShift",false)
	if not before_shift and base.activity not in ["idle","chat","play","family"]:return base
	var group:Dictionary=life.commons
	var young:bool=base.activity=="play"
	var slots:Array=group.kids if young else group.places
	var count:=int(group.children if young else group.adults)
	if count==0 or slots.is_empty():return base
	var rank:=priority(person,group,now,young,base.activity=="family")
	var early:bool=not young and base.activity!="family" and C.market_hours(now) and not group.get("early",[]).is_empty()
	if early:slots=group.early
	if base.activity=="family":
		# A brief evening gathering, then home. Never interrupt a family
		# returning from a timed performance or send children out alone.
		var minute:=fposmod(now+480.,Families.DAY)
		if minute<1140. or minute>=1200. or Families.child(person,now) or life.has("cultureReturnV1"):return base
		slots=group.square
	if rank>=slots.size():return base
	# Change tables together on the town clock, not individually when
	# work shifts end. Two neighbours cannot reserve the same seat.
	var clock:=fposmod(now+480.,Families.DAY)
	if not young and not early and base.activity!="family":
		# Games after lunch, music at three. In small towns even the first
		# available pair gets a turn at both places before the market reopens.
		var first:=0
		if clock<780.:first=int(group.morning)
		elif clock<900.:first=int(group.afternoon)
		elif clock<1020.:first=int(group.get("concert",group.afternoon))
		rank=(rank+first)%slots.size()
	var slot:Array=slots[rank]
	# The market closes at dusk irrespective of a night worker's shift.
	if before_shift and (slot[0] not in ["shopping","show_goods"] or not C.market_hours(now)):return base
	if slot[0]=="shopping" and (clock<420. or clock>=1080.):return base
	return {"activity":slot[0],"goal":Vector2(slot[1],slot[2]),"face":Vector2(slot[3],slot[4]),
		"civicCenter":Vector2(slot[5],slot[6]),"venue":slot[7]}

# Short games of tag on the public side of the hall. Only children with
# spare time and no place on a court participate. Reuse normal pathfinding.
const COURSE:=[Vector2(-3,2),Vector2(1,2),Vector2(3,5),Vector2(-2,5)]
static func chase(person:Dictionary,life:Dictionary,now:float,plan:Dictionary)->void:
	Aside.breathe()
	var count:=int(life.get("children",0))
	var reserved:=mini(count,life.get("commons",{}).get("kids",[]).size())
	if count-reserved<2 or not person.has("publicIndex"):return
	var day:=floori((now+480.)/Families.DAY)
	var slot:=posmod(int(person.publicIndex)-day,count)-reserved
	if slot<0 or slot>=COURSE.size():return
	# They run two laps, then play in place. The same turn boundary is
	# observed by both the detailed view and long offscreen updates.
	var cycle:=fposmod(now,120.)
	if cycle>=32.:
		plan.nextPlayTurn=now+120.-cycle
		return
	var position:=posmod(slot+floori(cycle/4.)+day,COURSE.size())
	var corner:Vector2=COURSE[position]
	var front:Array=life.get("squareFront",[0,1])
	var direction:=Vector2(front[0],front[1])
	var hall:Array=life.square
	plan.goal=Vector2(hall[0],hall[1])+direction.orthogonal()*corner.x+direction*corner.y
	plan.chasing=true
	plan.nextPlayTurn=now+4.-fposmod(cycle,4.)
