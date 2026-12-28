extends RefCounted
## Scripted player for realm_openings.gd, supplied only as an explicit fourth argument.
## Like a player, approve one proposed hamlet at a time, never grant funds or territory.
const Charter=preload("res://scripts/village_charter.gd")
var approvals:={}
func act(scene,step:int)->void:
	if step%6!=0:return
	for home:Dictionary in scene.game.cities:
		if int(home.team)!=0:continue
		home.domesticOrders=true
		if not Charter.allowed(home) or home.has("villageOrderV1") or int(approvals.get(home.id,0))>=2:continue
		if int(approvals.get(home.id,0))>0 and int(home.get("villageTrips",0))==0:continue
		var choices:=Charter.proposals(scene,home)
		if not choices.is_empty() and Charter.approve(scene,home,choices[0]):
			approvals[home.id]=int(approvals.get(home.id,0))+1
			print("CHARTER ",scene.game.time," ",home.id," ",choices[0].type)
