extends SceneTree
func _initialize():
	var R=preload("res://scripts/research_rules.gd")
	var state:={"time":0.,"ages":[0,0],"cities":[],"research":[R.new_research(),R.new_research()]}
	var pick:String=R.auto_topic(state,0)
	var fails:=0
	if pick=="" or R.tech_block(state.research[0],pick)!="":fails+=1;print("FAIL pick ",pick)
	state.research[0].autoContinue=false
	print("AUTO_PICK ",pick)
	print("RESEARCH_AUTO ","OK" if fails==0 else "FAIL")
	quit(fails)
