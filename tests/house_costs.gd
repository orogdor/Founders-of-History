extends SceneTree
const Survey=preload("res://scripts/house_plan_survey.gd")
func _initialize() -> void:
 var samples:Array=JSON.parse_string(FileAccess.get_file_as_string("res://tests/house_survey_web_reference.json"))
 for sample in samples:
  var estimate=Survey.estimate(sample.design)
  # The two original stone huts now have an 86 px walkable doorway. Keep
  # checking both the original web dimensions and the reduced masonry.
  if sample.design.id=="house":
   var web:Dictionary=sample.design.duplicate()
   web.erase("id")
   var old_bill:=Survey.estimate(web)
   for kind in sample.estimate:
    assert(int(old_bill.get(kind,0))==int(sample.estimate[kind]),"Web hut estimate changed for "+str(kind))
   var current_bill:=old_bill.duplicate()
   current_bill.stone-=1
   assert(estimate==current_bill,"Only the wider opening should reduce the hut cost")
   continue
  print("HOUSE_ESTIMATE ",JSON.stringify(estimate))
  for kind in sample.estimate:
   assert(int(estimate.get(kind,0))==int(sample.estimate[kind]),"House estimate differs from web for "+str(kind))
 print("HOUSE_ESTIMATE_OK");quit()
