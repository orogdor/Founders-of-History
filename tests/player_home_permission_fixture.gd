extends SceneTree
var checks:=0
var failures:=0
func _initialize()->void:run.call_deferred()
func expect(ok:bool,label:String)->void:
 checks+=1
 if not ok:failures+=1;printerr("FAIL ",label)
func run()->void:
 var args:=OS.get_cmdline_user_args()
 if not args.is_empty() and not ProjectSettings.load_resource_pack(args[0],false):quit(5);return
 var ext:=GDExtensionManager.load_extension("res://addons/terrain_3d/terrain.gdextension")
 if ext!=OK and not ClassDB.class_exists("Terrain3D"):quit(5);return
 var rules=load("res://scripts/housing_rules.gd")
 var growth=load("res://scripts/residential_growth.gd")
 var main=load("res://scripts/main.gd")
 if [rules,growth,main].any(func(script):return script==null or not script.can_instantiate()):quit(6);return
 var old_auto:={"type":"house","plannedByCity":true,"streetHome":true}
 var manual:={"type":"house","clipped":false}
 var field:={"type":"field","plannedByCity":true}
 var existing:={"type":"house","ready":true,"ownerAuto":true}
 var ongoing:={"type":"house","ready":false,"ownerAuto":true}
 var region:={"landOffers":[old_auto.duplicate(),manual.duplicate()],"landRevision":13}
 var own:={"team":0,"landOffers":[old_auto,manual,field],"landRevision":1,"districts":{"1:0":region},"economy":{"buildings":[existing,ongoing]}}
 var ai:={"team":1,"landOffers":[old_auto],"landRevision":1}
 expect(not rules.auto_plots_allowed(own),"old and new player cities with no setting default off")
 expect(rules.auto_plots_allowed(ai),"AI towns default to infill")
 expect(not rules.may_settle_offer(own,old_auto),"existing automatic offer cannot start a home")
 expect(rules.may_settle_offer(own,manual),"explicit player-approved residential parcel remains eligible")
 expect(rules.may_settle_offer(own,field),"other parcels remain eligible")
 # Exercise the actual residential survey entry. With an unapproved city it
 # must short-circuit before asking its host for plot, road or family data.
 growth.offer(null,{"team":0})
 var host:Node=main.new()
 expect(not str(host.settle_offer(own,own,old_auto,"family",{})).is_empty(),"real settlement entry rejects the stale automatic offer")
 # This isolated controller never enters the tree to release its map nodes.
 for feature in [host.fantasy_sites,host.mythic_world]:host.add_child(feature)
 host.free()
 rules.withdraw_disabled_auto_plots(own)
 expect(own.landOffers==[manual,field] and own.landRevision==2,"clear automatic listing and invalidate city markers")
 expect(region.landOffers==[manual] and region.landRevision==14,"same policy applies in linked villages")
 expect(own.economy.buildings==[existing,ongoing],"no built or started home is removed")
 rules.withdraw_disabled_auto_plots(own)
 expect(own.landRevision==2 and region.landRevision==14,"cleanup is idempotent and only refreshes changed tiles")
 rules.withdraw_disabled_auto_plots(ai)
 expect(ai.landOffers==[old_auto] and ai.landRevision==1 and rules.may_settle_offer(ai,old_auto),"opponent construction unaffected")
 own.residentialGrowth=true
 expect(not rules.auto_plots_allowed(own),"legacy flag alone must not grant building permission")
 rules.set_auto_plots_allowed(own,true)
 expect(rules.auto_plots_allowed(JSON.parse_string(JSON.stringify(own))),"new player consent survives a save round-trip")
 own.landOffers.append(old_auto)
 rules.withdraw_disabled_auto_plots(own)
 expect(own.landOffers.has(old_auto) and rules.may_settle_offer(own,old_auto),"explicitly opting back in still works")
 own.privateHomeConstruction=false
 expect(not rules.may_settle_offer(own,old_auto) and not rules.may_settle_offer(own,manual),"separate ban still pauses every private home")
 print("PLAYER_HOME_PERMISSION checks=",checks," failures=",failures)
 quit(0 if failures==0 else 1)
