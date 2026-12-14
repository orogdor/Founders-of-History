extends SceneTree
const Notices=preload("res://scripts/town_notice_board.gd")
var failures:=0
func _initialize()->void:
	run.call_deferred()
func check(ok:bool,desc:String)->void:
	if ok:return
	failures+=1;push_error(desc)
func run()->void:
	var own:Dictionary={"id":7,"team":0,"c":4,"r":7,"name":"Taaramäe","economy":{"realms":[{"pop":3,"housingCapacity":8.0,"foodShortage":true}]}}
	var rival:Dictionary={"id":8,"team":1,"c":15,"r":7,"name":"Metsola"}
	var game:Dictionary={"time":120.,"cities":[own,rival]}
	Notices.observe(game)
	check(Notices.unread(game)==1,"New realm has one board reminder, not every frame")
	game.time=180.;Notices.observe(game)
	check(Notices.unread(game)==1,"Brief shortage is not promoted")
	game.time=210.;Notices.observe(game)
	check(Notices.unread(game)==2 and Notices.items(game)[0].kind=="food","Persistent shortage produces one useful notice")
	game.time=245.;Notices.observe(game)
	check(Notices.unread(game)==2,"Ongoing shortage is deduplicated")
	Notices.world_message(game,{"notice_id":"raider-7","city":7,"text":"Test raid","c":3,"r":7})
	Notices.world_message(game,{"notice_id":"raider-7","city":7,"text":"Test raid","c":3,"r":7})
	Notices.world_message(game,{"notice_id":"raider-8","city":8,"text":"Rival raid"})
	check(Notices.unread(game)==3 and Notices.items(game)[0].c==3,"Only the player's raid is promoted and coordinates survive")
	Notices.mark_read(game,int(Notices.items(game)[0].id))
	check(Notices.unread(game)==2,"One read notice decreases unread count exactly once")
	Notices.mark_read(game)
	check(Notices.unread(game)==0 and Notices.items(game).size()==3,"Read clears badge but keeps history")
	game.mythicWorld={"raids":[{"id":"goblin-1","kind":"goblin","team":0,"target":7,"phase":"outbound","c":5,"r":4}]}
	game.time=250.;Notices.observe(game)
	game.mythicWorld.raids[0].phase="returning"
	game.mythicWorld.raids[0].cargo={"wood":3}
	game.time=256.;Notices.observe(game)
	check(Notices.unread(game)==2 and Notices.items(game)[0].text.contains("3"),"Real mythic raid produces warning and material outcome")
	var reloaded:Dictionary=JSON.parse_string(JSON.stringify(game))
	check(Notices.unread(reloaded)==2 and Notices.items(reloaded)[0].city==7,"Notice and read state survive save/load encoding")
	print("TOWN_NOTICE_BOARD 9 checks, ",failures," failures")
	quit(0 if failures==0 else 1)
