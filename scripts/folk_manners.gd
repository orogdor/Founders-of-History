extends RefCounted
## Bearing of orcs, goblins and trolls: how each goes about the duties of mythic_village_life.gd.
##
## Own movements for the weapon in hand, a pace that suits the errand, sentries that walk their beat, thieves that
## stop and listen, torches after dark, a shield line of orcs, goblins behind their huts, a troll that stands its ground.
## Looks only: who does what, strength, raids and saves follow the same rules as before.
const Folk=preload("res://scripts/folk.gd")
const Camp=preload("res://scripts/folk_camp.gd")
const Effects=preload("res://scripts/mythic_effects.gd")
const Equipment=preload("res://scripts/mythic_equipment.gd")
## Metres a second at which the feet of each gait stand still on the ground.
const GAIT:={
	"orc":{"walk":1.35,"run":3.60,"sneak":1.44,"carry":1.41,"hurt":.94},
	"goblin":{"walk":1.44,"run":2.18,"sneak":1.70,"carry":.85,"hurt":.93},
	"troll":{"walk":1.06,"run":4.40,"sneak":1.15,"carry":1.71,"hurt":.76}}
const RUN:={"orc":3.7,"goblin":3.0,"troll":3.1}
## Movements of the armed: the clip of the village -> endings of w_<family>_...
const ARMED:={"brace":["ready"],"cleave":["power_1","power_2"],"attack":["attack_1","attack_2","attack_3"],"spar":["attack_1","attack_3","attack_2"],"lunge":["attack_1","attack_2"],
	"feint":["ready"],"parry":["guard_1"],"walk":["carry"],"march":["carry"],"run":["run"],"run_armed":["run"],"idle":["stand"],"alert":["ready"],"cheer":["cheer"]}
const LONG:=["spear","polearm","javelin"]

static func rank_of(model: Node3D,site: Dictionary,member: int) -> String:
	if not model.has_meta("rank"):
		model.set_meta("rank",Equipment.rank(str(site.kind),int(site.id),member,str(site.members[member].get("role",""))=="stone_thrower"))
	return str(model.get_meta("rank"))

## The movement that is played for a clip: with the weapon in hand it is that weapon's own.
static func shown(model: Node3D,clip: String,player: AnimationPlayer) -> String:
	if not bool(model.get_meta("armed",false)):return clip
	var family:=str(model.get_meta("arms",""))
	if family.is_empty() or not ARMED.has(clip):return clip
	if model.get_meta("kind","")=="orc" and clip in ["attack","cleave"] and model.has_meta("duel_target"):
		return preload("res://scripts/folk_duel.gd").stroke(player,family,model.get_meta("duel_target"),int(model.get_meta("stroke",0)))
	if model.get_meta("rank","")=="shaman" and clip in ["walk","march"] and player.has_animation("staff"):return "staff"
	var list: Array=ARMED[clip];var ending: String=list[posmod(int(model.get_meta("stroke",0)),list.size())]
	if clip=="brace" and not str((model.get_meta("loadout",{}) as Dictionary).get("shield","")).is_empty():ending="hold_wall"
	var own:="w_%s_%s"%[family,ending]
	return own if player.has_animation(own) else clip

static func gait(kind: String,clip: String,armed: bool) -> float:
	var table: Dictionary=GAIT.get(kind,GAIT.orc)
	if clip in ["run","run_armed","escape"]:return table.run
	if clip in ["prowl","skulk"]:return table.sneak
	if clip=="hurt":return table.hurt
	return table.carry if armed and clip in ["walk","march"] and kind!="orc" else table.walk

## Rate of the steps, so that no foot slides.
static func steps(kind: String,clip: String,armed: bool,speed: float) -> float:return clampf(speed/gait(kind,clip,armed),.3,1.7)

static func dark(time: float) -> bool:
	var hour:=fposmod(8.+time/60.,24.);return hour>=20. or hour<5.5

## Refines a duty for one figure: place, clip, `speed` (share of the ordinary pace) and `stride`.
static func refine(model: Node3D,site: Dictionary,member: int,life: Dictionary,places: Dictionary,now: float) -> void:
	var kind:=str(site.kind);var rank:=rank_of(model,site,member);var time:=now+member*3.7;var fire: Vector2=places.fire
	life.speed={"sneak":.62,"track":.8,"council":.85,"oversee":.82,"rite":.85,"tally":.9,"trap":.8}.get(life.act,1.)
	match str(life.act):
		"guard":
			if str(life.clip) in ["alert","idle","lookout"] and kind!="troll":
				# The beat of a sentry: to one side, back, to the other; now and then a hand above the eyes.
				var out: Vector2=fire.direction_to(places.lookout);var side:=out.orthogonal();var leg:=floori(time/17.);var post: Vector2=places.lookout
				var step: float=[0.,2.7,0.,-2.4][posmod(leg,4)]
				life.goal=post+side*step;life.face=life.goal+out.rotated([0.,.35,0.,-.35][posmod(leg,4)])*6.
				var beat:=fposmod(time,17.);life.clip="idle" if beat<11. else "lookout" if beat<14.6 else "alert"
				if kind=="goblin":life.clip="listen" if beat<6. else "lookout" if beat<11. else "alert"
				life.speed=.72
			life.torch=dark(now)
		"patrol":
			life.torch=dark(now) and kind!="troll"
			if kind=="orc":life.stride="march"
		"sneak":
			# A thief moves in short rushes and freezes in between.
			life.stride="skulk"
			if fposmod(time,5.2)>3.9:life.hold=true
		"train":
			var dummy: Vector2=places.get("dummy",fire);var away:=dummy.direction_to(life.goal);life.goal=dummy+away*(2.0 if str(model.get_meta("arms","")) in LONG else 1.5)
		"oversee":
			if rank=="chief" and kind=="orc":life.stride="march"
	var age:=int(model.get_meta("period",site.get("age",0)))
	if age>=3:late_routine(kind,rank,age,site,member,life,now)
	if float(site.members[member].hp)<float(site.members[member].get("maxHp",1.))*.35 and life.act not in ["sleep","sit","eat"]:life.stride="hurt";life.speed=.62

## One performance of the scheduled job. The economy still owns work, loot, knowledge
## and the duty itself. Use campaign time so a camera cut resumes the same operation.
const SMITHING:=[
	["hammer","hammer","hone","hammer"],
	["hammer","hone","hone","hammer"],
	["saw","hammer","hammer","hone"],
	["hammer","hone","hammer","saw"],
]
static func late_routine(kind: String,rank: String,age: int,site: Dictionary,member: int,life: Dictionary,now: float) -> void:
	var age_index:=mini(age,6)-3
	var turn:=fposmod(now+int(site.id)*3.,24.)
	match kind:
		"orc":
			match str(life.act):
				"craft":
					life.clip=SMITHING[age_index][floori(turn/6.)]
				"oversee":
					if rank=="chief" and turn<4.:life.clip="greet"
				"train":
					# Throwers practise casting at the dummy with a work prop in place of their held stone.
					if site.members[member].get("role","")=="stone_thrower" and turn<6.:
						life.clip="cast_stone";life.armed=false
				"tend":
					# Clear the ground, plant, then tend a sapling in the grove.
					life.clip="dig" if turn<7. else "pick" if turn<16. else "tend"
		"goblin":
			match str(life.act):
				"craft":
					var skills: Array=site.get("crafts",[])
					if skills.is_empty():
						life.clip="rummage" if turn<6. else "tinker"
					else:
						var skill: String=skills[posmod(floori(now/20.),skills.size())]
						var beat:=fposmod(now,20.)
						life.clip="inspect" if beat<4. else "tinker" if beat>16. else {"metalwork":"hammer","carpentry":"saw","orc_tools":"hone"}.get(skill,"tinker")
				"loot","salvage":
					if not site.get("loot",{}).is_empty():
						life.clip="rummage" if turn<9. else "count" if turn<17. else "inspect"
				"sit":
					# With just three goblins the boss is also the workshop hand.
					# He can still show off a real prize to the others after work.
					if rank=="chief" and turn<8. and not site.get("loot",{}).is_empty():life.clip="show_find"
		"troll":
			match str(life.act):
				"smash":
					life.clip="stretch" if turn<4. else "smash" if turn<20. else "scratch"
				"track":
					life.clip="sniff" if turn<12. else "listen" if turn<18. else "lookout"
				"boulder":
					if turn>=20.:life.clip="stretch"

## Switch the whole equipment set together. An alarm, death or departure also clears a
## light left over from watch duty. Motion.show_tool handles the prop for the new clip.
static func hands(model: Node3D,armed: bool,light:=false) -> void:
	if not model.has_meta("armed") or bool(model.get_meta("armed"))!=armed:
		model.set_meta("armed",armed)
		Equipment.show_gear(model,armed)
	torch(model,armed and light)

# ------------------------------------------------------------------ torches
## A burning torch needs a free left hand.
static func torch(model: Node3D,lit: bool) -> void:
	var held: Node3D=model.get_meta("torch") if model.has_meta("torch") else null
	if lit:
		var set_: Dictionary=model.get_meta("loadout",{})
		if not str(set_.get("shield","")).is_empty() or set_.get("weapon","") in Equipment.TWO_HANDED:lit=false
	if not lit:
		if held!=null and is_instance_valid(held):held.visible=false
		return
	if held==null:
		var skeleton:=model.find_child("Skeleton3D",true,false) as Skeleton3D
		if skeleton==null or not Folk.is_figure(skeleton):return
		var hand:=skeleton.find_bone("hand_l");var hold:=BoneAttachment3D.new();hold.name="TorchHand";hold.bone_name="hand_l";skeleton.add_child(hold)
		held=Camp.tool("torch");held.transform=skeleton.get_bone_global_rest(hand).affine_inverse()*Folk.grip(skeleton,"l")
		var size:=1. if model.get_meta("kind","orc")=="orc" else .62;held.scale=Vector3.ONE*size;hold.add_child(held)
		var flame:=Effects.fire(.20);flame.position=Vector3(0,.68,0);held.add_child(flame);model.set_meta("torch",held)
	held.visible=true

# ------------------------------------------------------------------ alarm
## Place of a figure when strangers come near, seen from the middle of the camp. `dir` points at them.
static func post(site: Dictionary,member: int,dir: Vector2,places: Dictionary) -> Vector2:
	var fire: Vector2=places.fire;var side:=dir.orthogonal();var kind:=str(site.kind)
	if kind=="orc":
		# A line between the strangers and the hearth: chief ahead, shields abreast, throwers and shaman behind.
		var front:=fire+dir*(float(places.seat)+4.4)
		match Equipment.rank(kind,int(site.id),member,str(site.members[member].get("role",""))=="stone_thrower"):
			"chief":return front+dir*1.3
			"shaman":return front-dir*3.4+side*1.1
			"hunter":return front-dir*1.9+side*([-1.6,1.6,.2][posmod(member,3)])
		var k:=0
		for i in range(2,member):
			if float(site.members[i].hp)>0. and Equipment.rank(kind,int(site.id),i,str(site.members[i].get("role",""))=="stone_thrower") in ["warrior","hand"]:k+=1
		return front+side*(1.55*(floori((k+1)/2.))*(1. if k%2 else -1.)+(.8 if k==0 else 0.))
	if kind=="goblin":
		# Behind the walls, peeping out at the side.
		var huts:=[]
		for p: Dictionary in places.get("plots",[]):
			if p.role in ["hall","home","materials","food"]:huts.append(p)
		if huts.is_empty():return fire
		var hut: Dictionary=huts[posmod(member*3+int(site.id),huts.size())];var half: Vector2=Camp.FOOT.get("goblin_%s"%hut.role,Vector2(1.7,1.3))
		return hut.at-dir*(maxf(half.x,half.y)*float(hut.scale)+.55)+side*(1. if member%2 else -1.)*(half.x*float(hut.scale)*.8)
	return fire+dir*float(places.seat)*.5
