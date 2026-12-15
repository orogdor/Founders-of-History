extends SceneTree
func _initialize():
	var Board=preload("res://scripts/town_notice_board.gd")
	var state:={"time":100.,"ages":[1],"cities":[{"id":3,"team":0,"name":"Testi","c":1,"r":2,"economy":{"realms":[{"pop":10,"resources":{}}]}}],"research":[{"ageWait":{"id":"iron","missing":{"plank":8.}}}]}
	Board.observe(state)
	var hit:=Board.items(state).filter(func(i):return i.kind=="era")
	print("ERA_WAIT ",hit.map(func(i):return i.text))
	Board.observe(state);Board.era_wait(state,state.cities[0])
	var ok:=hit.size()==1 and Board.items(state).filter(func(i):return i.kind=="era").size()==1 and str(hit[0].text).find("8")>=0
	print("ERA_WAIT_NOTICE ","OK" if ok else "FAIL")
	quit(0 if ok else 1)
