extends RefCounted
## Seven formations from the Kelden field recording. No scripted movement or hits.
const Combat=preload("res://scripts/folk_combat.gd")
const Sim=preload("res://scripts/battle_simulation.gd")
const State=Sim.State
# Troop, head count, side, centre X and Z in metres
const ARMY:=[
	["knight",4,0,-92.,-8.],
	["man_at_arms",8,0,-83.,1.],
	["iron_archer",4,0,-97.,3.],
	["troll",2,0,-88.,9.],
	["orc",6,1,80.,-8.],
	["orc",6,1,80.,1.],
	["orc",5,1,82.,9.],
]

static func make(cell:Dictionary,army:=ARMY)->Dictionary:
	var units=[]
	for i in army.size():
		var row=army[i]
		var kind=row[0]
		if kind in ["orc","troll"]:units.append(Combat.band(kind,3,row[2],i,row[1]))
		else:
			var u={"kind":kind,"team":row[2],"menCount":row[1],"armyId":i}
			u.hp=float(Sim.DATA.data.troops[kind].hp)*row[1]/State.soldier_count(u)
			u.maxHp=u.hp
			units.append(u)
	var b=State.create(cell,units)
	assert(State.initialize_men(b))
	for i in army.size():
		var u=b.squads[i]
		for m in u.men:
			m.x+=army[i][3]-u.x
			m.z+=army[i][4]-u.z
		u.x=army[i][3]
		u.z=army[i][4]
		u.deployment={"x":u.x,"z":u.z}
		u.anchor=u.deployment.duplicate()
		u.advance=true
		u.releaseAt=0
		u.combatMode="auto"
	return b
