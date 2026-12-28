extends "res://tests/allied_muster.gd"
const SeaAid=preload("res://scripts/ai_navy.gd")

func passage(recall:bool)->void:
	var s:=border()
	s.research[2].known.append_array(["shipbuilding","ocean_sailing"])
	s.explored[2]["25:10"]=1
	Diplomacy.set_relation(s,1,0,"war")
	Diplomacy.claim(s,1,s.cities[0])
	Diplomacy.negotiate(s,0,2,"alliance")
	check(Diplomacy.call_defence(s,0,2,1).is_empty(),"Alliance request")
	var cells:=[]
	for r in 20:
		for c in 32:
			cells.append({"land":c<=11 or c>=16,"c":c,"r":r})
	var dist:=SeaAid.Naval.sea_distances(cells)
	var ship:={"c":15,"r":10,"path":[],"hp":150.,"kind":"transport","id":9,"team":2}
	s.ships.append(ship)
	var column:=army(s,2,11,16,4,"spearman",{"rations":0.})
	var reserve:=army(s,2,12,16,2,"spearman",{"rations":3.})
	reserve.homeGuard=3
	var legal:=func(p):return p.c<=11 or p.c>=16
	var routes:=func(a,b,t):return line(a,b,t) if (a.c<=11)==(b.c<=11) else null
	var request:=SeaAid.island_request(s,2,routes)
	check(request.get("ally")==0 and SeaAid.overseas_enemies(s,2,routes).is_empty(),"The transport can only help the ally, never invade for it")
	check(not SeaAid.send_relief(s,ship,request,cells,dist,legal,routes) and column.has("marchMinutes"),"Pack before setting out")
	s.cities[2].economy.realms[2].resources.bread=200.
	s.time+=60.
	Supply.review(s,routes)
	check(SeaAid.send_relief(s,ship,request,cells,dist,legal,routes),"Provisioned troops board")
	if not ship.has("defencePassage"):return
	check(column.embarked==ship.id and column.c==16 and ship.path.size()==3 and not reserve.has("embarked"),"Reserve stays and ship must travel")
	check(SeaAid.island_request(s,2,routes).is_empty(),"A second vessel does not duplicate the mission")
	SeaAid.Naval.advance_ship_movement(s,ship,cells,dist,SeaAid.Naval.step_duration(ship,cells))
	check(ship.c==14 and column.embarked==9,"One real sailing step")
	if recall:
		Diplomacy.set_relation(s,1,0,"neutral")
		SeaAid.follow_relief(s,ship,cells,dist,legal,routes)
		check(ship.path.size()==1 and ship.path[0].c==15,"Recall returns to the departure coast")
	SeaAid.Naval.advance_ship_movement(s,ship,cells,dist,80.)
	SeaAid.follow_relief(s,ship,cells,dist,legal,routes)
	check(column.get("embarked")==null and ship.cargo==null and not ship.has("defencePassage"),"Disembark exactly once")
	if recall:
		check(column.c==16 and not column.has("reliefFor") and column.path.is_empty(),"No defence or conquest after peace")
	else:
		check(column.c==11 and column.reliefFor==0 and column.reliefTown==1 and column.path.size()==1 and column.path[0].c==10 and not column.has("landedFor"),"Finish on foot to the threatened town")

func _initialize()->void:
	var old:=Vector2i(SeaAid.Grid.COLS,SeaAid.Grid.ROWS)
	SeaAid.Grid.set_size(Vector2i(32,20))
	passage(false)
	passage(true)
	SeaAid.Grid.set_size(old)
	print("ISLAND_DEFENCE checks=",checks," failures=",failures)
	quit(0 if failures==0 else 1)
