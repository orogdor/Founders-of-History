extends SceneTree
func _initialize():
	var L=preload("res://scripts/labor_allocation.gd")
	var site:={"type":"house","ready":false}
	var city:={"team":0,"economy":{"buildings":[site,site.duplicate(),site.duplicate(),{"type":"hall","ready":true}]}}
	var fails:=0
	if L.auto_builders(city,5.)!=1.:fails+=1;print("FAIL small town ",city.builderCount)
	if L.auto_builders(city,42.)!=3.:fails+=1;print("FAIL capped by sites ",city.builderCount)
	for i in 10:city.economy.buildings.append(site.duplicate())
	if L.auto_builders(city,90.)!=6.:fails+=1;print("FAIL max ",city.builderCount)
	print("AUTO_BUILDERS ","OK" if fails==0 else "FAIL")
	quit(fails)
