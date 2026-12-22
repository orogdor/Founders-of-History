extends SceneTree
const Model=preload("res://scripts/house_plan_model.gd")
const Defaults=preload("res://data/house_default_designs.json")
const Plan=preload("res://scripts/house_plan_geometry.gd")
const Sites=preload("res://scripts/house_site_plans.gd")
func _initialize() -> void:
 # The shells of the later periods and of --classic-houses; the houses up to
 # the Middle Ages have their own test, heritage_houses.gd.
 preload("res://scripts/heritage_types.gd").active=false
 var model=Model.new();root.add_child(model)
 var design:Dictionary=Defaults.data.house.duplicate(true);design.roofMat="reed"
 model.rebuild(design)
 var course=model.find_child("OverlappingReedCourses",true,false)
 assert(course is MeshInstance3D and course.mesh.get_surface_count()>0,"Reed roof must have overlapping courses")
 assert(course.mesh.surface_get_material(0) is ShaderMaterial,"Reed courses must use the varied reed material")
 assert(model.find_child("ReedEaveFringe",true,false) is MeshInstance3D,"Reed roof must include cut eave strands")
 var fires: Array=design.items.filter(func(item):return item.type=="fire")
 assert(not fires.is_empty(),"Fixture must contain a hearth")
 var fire:Vector3=model.local(Plan.point(fires[0].point));var point:=Vector2(fire.x,fire.z)
 assert(covered(model,point)==0,"Roof must leave a smoke opening above the hearth")
 design.items=design.items.filter(func(item):return item.type!="fire");model.rebuild(design)
 assert(covered(model,point)>0,"Roof should cover the same point without a hearth")
 design.roofMat="bark";model.rebuild(design)
 assert(model.find_child("OverlappingReedCourses",true,false)==null,"Bark roof must not receive reed courses")
 assert(model.find_child("ReedEaveFringe",true,false)==null,"Bark roof must not receive reed strands")
 assert(model.find_child("RoofDeck",true,false).mesh.surface_get_material(0) is StandardMaterial3D,"Bark roof must keep its own material")
 var hall:Dictionary=Defaults.data.hall.duplicate(true);hall.roofMat="reed";model.rebuild(hall)
 assert(model.find_child("OverlappingReedCourses",true,false) is MeshInstance3D,"Rectangular reed roof must have courses")
 assert(model.find_child("HouseWallLog",true,false) is MeshInstance3D,"Timber hall must show horizontal logs")
 hall.wallStyle="halftimber";model.rebuild(hall)
 assert(model.find_child("HouseWallBrace",true,false) is MeshInstance3D,"Half-timbered walls must show wooden braces")
 for style in ["stave","bamboo"]:
  hall.wallStyle=style;model.rebuild(hall)
  assert(model.find_child("HouseWallStave",true,false) is MeshInstance3D,"Upright timber and bamboo walls must show vertical poles")
 hall.wallStyle="weave";model.rebuild(hall)
 assert(model.find_child("HouseWovenBranches",true,false) is MeshInstance3D,"Wattle walls must show woven branches")
 check_stone_eaves(model)
 check_l_roof(model)
 print("HOUSE_ROOF_COURSES_OK");model.queue_free();quit()

func check_stone_eaves(model: Node3D) -> void:
 var plans:=[Defaults.data.house,Sites.design("house",0,0),Sites.design("house",1,0)]
 for plan in plans:
  model.rebuild(plan)
  var deck: MeshInstance3D=model.find_child("RoofDeck",true,false)
  assert(deck!=null,"The Stone Age house must have a roof")
  var wall_height:=0.88*float(plan.get("wallScale",100))/100.0
  assert(absf(deck.mesh.get_aabb().position.y-wall_height*0.5)<0.045,
   "Round, rectangular and polygonal Stone Age eaves should reach halfway down the wall")

func check_l_roof(model: Node3D) -> void:
 var design:=Sites.design("house",2,0)
 assert(design.roofForm=="hip" and design.openings[0].style=="hide","Stone Age L preset should use a hipped reed roof and hide entrance")
 design.roofForm="gable"
 var outer:=Plan.point(design.rooms[0].a)
 var horizontal:=Plan.point(design.rooms[0].b)
 var vertical:=Plan.point(design.rooms[1].b)
 var notch:=Vector2(vertical.x,horizontal.y)
 var horizontal_end:=Vector2(horizontal.x,outer.y)
 var vertical_end:=Vector2(outer.x,vertical.y)
 var joint:=(outer+notch)*0.5
 var ridge_x:=Vector2(lerpf(notch.x,horizontal.x,0.65),joint.y)
 var ridge_z:=Vector2(joint.x,lerpf(notch.y,vertical.y,0.65))
 var yard:=(notch+Vector2(horizontal.x,vertical.y))*0.5
 model.rebuild(design)
 assert(is_equal_approx(roof_height(model,model.local(ridge_x)),roof_height(model,model.local(ridge_z))),
  "Both wings must reach the same ridge height")
 var valley:=joint.lerp(notch,0.65)
 var seam_height:=roof_height(model,model.local(valley))
 assert(seam_height>1.46 and seam_height<roof_height(model,model.local(ridge_x)),
  "A continuous sloped valley must join the two ridges")
 for offset in [Vector2(0.06,-0.06),Vector2(-0.06,0.06)]:
  var adjacent: Vector3=model.local(valley)+Vector3(offset.x,0.0,offset.y)
  assert(absf(roof_height(model,adjacent)-seam_height)<0.14,"Both sides of the valley must meet")
 assert(roof_height(model,model.local(yard))<0.0,"The missing corner must stay open")
 var wall_edge:=Vector2(ridge_x.x,notch.y+0.095*Plan.PX_PER_M)
 assert(roof_height(model,model.local(wall_edge))>1.46,"The roof must clear the outermost wall logs")
 var depth:=(notch.y-outer.y)*0.26
 var low_edge:=Vector2(ridge_x.x,notch.y+depth-0.007*Plan.PX_PER_M)
 assert(absf(roof_height(model,model.local(low_edge))-0.73)<0.10,"The L roof skirt must reach mid-wall")
 assert(model.find_child("OverlappingReedCourses",true,false) is MeshInstance3D,"L roof must keep reed courses")
 assert(model.find_child("StoneHouseFooting",true,false) is MeshInstance3D,"L house should have a stone base")
 assert(model.find_child("StoneHouseDoorPost",true,false) is MeshInstance3D,"L house should frame the entrance with structural posts")
 var l_roof: MeshInstance3D=model.get_node("RoofDeckL0")
 assert(l_roof.mesh.surface_get_material(0).shader==Model.PaintedMaterials.RELIEF_SHADER,
  "L reed roof needs the same painted relief as the stock round house and hall")

 var gable_door:=Plan.point(design.openings[0].point)
 var hipped_eave:=gable_door+Vector2(0.0,(notch.x-outer.x)*0.26-0.007*Plan.PX_PER_M)
 design.roofForm="hip"
 model.rebuild(design)
 assert(roof_height(model,model.local(hipped_eave))>1.36,"The lowered hip must leave the entrance clear")
 design.roofForm="gable"

 design.items.append({"type":"fire","point":{"x":joint.x+14.0,"y":joint.y}})
 model.rebuild(design)
 assert(roof_height(model,model.local(joint+Vector2(14.0,0.0)))<0.0,"The hearth vent must cut the common roof")

 # A freehand L can also have the opposite winding and an angled plan.
 var angle:=PI/6
 var points:=[]
 for point in [vertical_end,vertical,notch,horizontal,horizontal_end,outer]:
  var rotated: Vector2=outer+(point-outer).rotated(angle)
  points.append({"x":rotated.x,"y":rotated.y})
 design.rooms=[{"type":"free","points":points}]
 design.items=[]
 design.erase("siteShape")
 design.roofMat="bark"
 model.rebuild(design)
 assert(roof_height(model,model.local(outer+(ridge_x-outer).rotated(angle)))>1.46,"Freehand L must cover the horizontal wing")
 assert(roof_height(model,model.local(outer+(ridge_z-outer).rotated(angle)))>1.46,"Freehand L must cover the vertical wing")
 assert(roof_height(model,model.local(outer+(yard-outer).rotated(angle)))<0.0,"Freehand L must leave its yard uncovered")
 assert(model.find_child("OverlappingReedCourses",true,false)==null,"Bark L roof must keep its own material")
 design.roofForm="hip"
 model.rebuild(design)
 assert(model.has_node("RoofDeckL4") and model.has_node("RoofDeckL5"),"Hipped L roof must cover both gable ends with slopes")
 assert(model.find_child("RoofDeckEnd",true,false)==null,"Hipped ends must have no vertical gables")
 assert(roof_height(model,model.local(outer+(yard-outer).rotated(angle)))<0.0,"Hipped L roof must leave its yard uncovered")

func roof_height(model: Node3D,point: Vector3) -> float:
 var highest:=-1.0
 for child in model.get_children():
  if not str(child.name).begins_with("RoofDeckL"):continue
  assert(child.get_meta("house_roof",false),"The preview must be able to hide every L roof slope")
  var vertices: PackedVector3Array=child.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
  for i in range(0,vertices.size(),3):
   var hit: Variant=Geometry3D.ray_intersects_triangle(point+Vector3.UP*20.0,Vector3.DOWN,vertices[i],vertices[i+1],vertices[i+2])
   if hit is Vector3:highest=maxf(highest,hit.y)
 return highest

func covered(model:Node,point:Vector2) -> int:
 var found:=0
 for child in model.get_children():
  if child.name not in ["RoofDeck","OverlappingReedCourses"] or not child is MeshInstance3D:continue
  var vertices:PackedVector3Array=child.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
  for i in range(0,vertices.size(),3):
   var a:=Vector2(vertices[i].x,vertices[i].z);var b:=Vector2(vertices[i+1].x,vertices[i+1].z);var c:=Vector2(vertices[i+2].x,vertices[i+2].z)
   if Geometry2D.is_point_in_polygon(point,PackedVector2Array([a,b,c])):found+=1
 return found
