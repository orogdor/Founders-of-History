extends SceneTree
func _initialize():
	var B=preload("res://scripts/district_builders.gd")
	var home:={"c":10,"r":10}
	var far:={"c":16,"r":10}
	var parent:={"team":0,"c":10,"r":10}
	var jobs:=[{"ctx":far,"index":0,"building":{}},{"ctx":far,"index":1,"building":{}},{"ctx":home,"index":2,"building":{}}]
	var workers:=[{"c":10,"r":10},{"c":10,"r":10}]
	var choices:=B.keep_local_shift(parent,jobs,workers,[0,1])
	var ok:=2 in choices
	print("PLAYER_LOCAL_CREW ","OK" if ok else "FAIL %s"%str(choices))
	quit(0 if ok else 1)
