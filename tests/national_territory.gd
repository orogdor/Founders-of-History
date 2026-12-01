extends SceneTree
const Territory = preload("res://scripts/city_territory.gd")
var failures := 0

func check(ok: bool, label: String) -> void:
	if not ok:
		push_error(label)
		failures += 1

func _initialize() -> void:
	var land = func(p):return {"land":true} if absi(int(p.c))<40 and absi(int(p.r))<40 else null
	var city := {"c":10,"r":10,"id":2,"team":0,"economy":{"realms":[{"pop":8}]}}
	var allocated := Territory.allocate_territory([city],land,func(_c):return 2)
	check(allocated.territory.size()==150,"An eight-person city should have twice its previous 75 tiles")
	check(Territory.county_tile_limit(6)==864,"Mature city quota")
	var village := {"kind":"village","c":30,"r":30,"claimedBy":1}
	var other := {"kind":"village","c":32,"r":30,"claimedBy":0}
	var coast = func(p):return {"land":int(p.r)!=31} if int(p.c)<34 else null
	var with_village := Territory.national_territory(allocated.territory,[village],coast)
	check(with_village.size()==154 and with_village["30:30"].team==1,"Claimed coastal village grants only its four dry tiles")
	var both := Territory.national_territory({},[other,village],coast)
	check(both==Territory.national_territory({},[village,other],coast),"Village overlap independent of input order")
	check(both["32:30"].team==0 and both["30:30"].team==1,"Both village centers are protected")
	village.claimedBy=null
	check(Territory.national_territory({},[village],land).is_empty(),"Neutral village")
	village.claimedBy=1
	village.destroyedV276=true
	check(Territory.national_territory({},[village],land).is_empty(),"Destroyed village")
	village.erase("destroyedV276")
	village.c=10;village.r=10
	check(Territory.national_territory(allocated.territory,[village],land)==allocated.territory,"City jurisdiction takes priority")
	print("NATIONAL_TERRITORY failures=",failures)
	quit(1 if failures>0 else 0)
