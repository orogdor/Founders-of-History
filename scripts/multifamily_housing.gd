extends RefCounted

const Budget=preload("res://scripts/house_family_budget.gd")
const Economy=preload("res://scripts/economy_rules.gd")

# A late Roman street house with a separately rented upper room.  Pompeian
# evidence describes street stairs and independently rented upper rooms:
# https://www.gutenberg.org/ebooks/42715 (chapter on shops and pergulae).
# The game's Iron Age includes the late Roman period; earlier ages keep their
# existing houses. The probability makes this an occasional urban infill.
static func offer(state:Dictionary,city:Dictionary,position:Vector2,shape:int,plan:Dictionary,quote:Dictionary,stock:Dictionary,wallet:Dictionary)->bool:
 var team:=int(city.team)
 var era:=int(state.ages[team])
 if era<2 or "iron_markets" not in state.research[team].known:return false
 if era>2 and not plan.get("plotRoof",false):return false
 if float(city.economy.realms[team].pop)<24. or shape!=1 or plan.has("upper"):return false
 if posmod(hash(Vector2i(position.round())),3)!=0:return false
 if plan.get("rooms",[]).size()<2 and not plan.get("plotRoof",false):return false
 var combined:Dictionary=quote.cost.duplicate()
 for good:String in quote.cost:
  combined[good]=float(combined.get(good,0.))+ceilf(float(quote.cost[good])*.6)
 var fee:=Budget.price(combined)
 if Budget.savings(wallet)<fee or not Economy.can_afford(stock,combined):return false
 if plan.get("plotRoof",false):
  var top:=preload("res://scripts/plot_house.gd").upper_floor(plan)
  if top.is_empty():return false
  plan.upper=top
  plan.urbanTenementV1=true
  quote.cost=combined
  quote.fee=fee
  quote.label+=" · "+TranslationServer.translate("upper rental room")
  return true
 var room:Dictionary=plan.rooms[1]
 if room.get("type","")!="rect":return false
 var a:=Vector2(float(room.a.x),float(room.a.y))
 var b:=Vector2(float(room.b.x),float(room.b.y))
 var mirrored:bool=plan.get("mirroredCourt",false)
 var edge:=maxf(a.x,b.x) if mirrored else minf(a.x,b.x)
 var start:=edge+(55. if mirrored else -55.)
 var middle:=(a.y+b.y)*.5
 var boundary:=PackedVector2Array()
 if not plan.get("yard") is Array:return false
 for vertex:Dictionary in plan.yard:boundary.append(Vector2(float(vertex.x),float(vertex.y)))
 if boundary.size()<3 or not Geometry2D.is_point_in_polygon(Vector2(start,middle),boundary):return false
 # The upper floor follows the actual walls, not a stretched generic model.
 # Its outside stairs occupy the existing title on the courtyard side.
 var openings:Array=plan.get("openings",[]).filter(func(item):return item.type=="window").duplicate(true)
 openings.append({"type":"door","group":"outer","style":"plank","point":{"x":edge,"y":middle}})
 plan.upper={"rooms":plan.rooms.duplicate(true),"inner":plan.get("inner",[]).duplicate(true),"wallRuns":[],"wallFinishes":[],"openings":openings,"items":plan.get("items",[]).filter(func(item):return item.type in ["bed","table"]).duplicate(true),"wallStyle":plan.wallStyle,"wallScale":100,"build":"wall","stairs":{"start":{"x":start,"y":middle},"end":{"x":edge,"y":middle}}}
 plan.urbanTenementV1=true
 quote.cost=combined
 quote.fee=fee
 quote.label+=" · "+TranslationServer.translate("upper rental room")
 return true
