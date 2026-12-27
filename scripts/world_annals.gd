extends RefCounted

# Small save-friendly snapshots, one per era. Only surveyed land is drawn.
const NATIONS=preload("res://scripts/match_setup.gd").NATIONS
const COLORS=["e4b85c","d76655","5a9ee0","87bd6d","bc83cb","5ec9bf","e89865","c9c4a0"]
const ERAS=["Stone Age","Bronze Age","Iron Age","Middle Ages","Renaissance","Industrial Age","Modern Age"]
const RULERS=["Aren","Dara","Eren","Lira","Miro","Nara","Orin","Tora","Vera","Yara"]

static func record(state:Dictionary,row:Dictionary)->void:
 if not state.has("annals"):state.annals=[]
 var copy:=row.duplicate()
 copy.erase("units")
 copy.time=row.get("time",state.get("time",0.))
 state.annals.append(copy)
 if state.annals.size()>1024:state.annals.pop_front()

static func tick(state:Dictionary,territory:Dictionary)->void:
 if float(state.time)<float(state.get("annalReview",0.)):return
 state.annalReview=state.time+60.
 if not state.has("dynasties"):state.dynasties={}
 if not state.has("eraMaps"):state.eraMaps={}
 var age:=0
 for city:Dictionary in state.cities:
  var team:=int(city.team)
  var k:=str(team)
  age=maxi(age,int(state.ages[team]))
  if not city.has("recordedSovereign"):
   record(state,{"kind":"Founded","name":city.name,"teams":[team],"time":city.get("foundedAt",state.time)})
  elif int(city.recordedSovereign)!=team:
   record(state,{"kind":"Conquest","name":city.name,"teams":[city.recordedSovereign,team]})
  city.recordedSovereign=team
  if city.get("besieged",false)!=city.get("recordedSiege",false):
   city.recordedSiege=city.get("besieged",false)
   record(state,{"kind":"Siege begins" if city.recordedSiege else "Siege ends","teams":[team],"name":city.name})
  if int(city.get("revoltCount",0))>int(city.get("recordedRevolts",0)):
   city.recordedRevolts=city.revoltCount
   record(state,{"kind":"Revolt","teams":[team],"name":city.name})
  var house:Dictionary=state.dynasties.get(k,{"seat":city.name,"generation":0,"era":-1})
  if int(house.era)<int(state.ages[team]):
   house.generation+=1
   house.era=int(state.ages[team])
   house.name=RULERS[posmod(hash([int(state.seed),team,int(house.generation)]),RULERS.size())]
   state.dynasties[k]=house
   record(state,{"kind":"Succession","teams":[team],"name":"%s %d · %s"%[house.name,house.generation,house.seat]})
 if territory.is_empty() or state.get("explored",[]).is_empty():return
 var cells:={}
 for key in territory:
  var team:=int(territory[key].get("team",-1))
  if team<0 or (team!=0 and not state.explored[0].has(key)):continue
  if not cells.has(str(team)):cells[str(team)]=[]
  var xy:=str(key).split(":")
  cells[str(team)].append(int(xy[0])+int(xy[1])*1024)
 state.eraMaps[str(age)]=cells
 if not state.has("eraSeats"):state.eraSeats={}
 var seats:=[]
 for city:Dictionary in state.cities:
  if not city.has("c") or not city.has("r"):continue
  if int(city.team)!=0 and not state.explored[0].has("%d:%d"%[city.c,city.r]):continue
  seats.append({"c":city.c,"r":city.r,"name":city.name,"team":city.team})
 state.eraSeats[str(age)]=seats

static func nation(team:int)->String:
 if team==90:return TranslationServer.translate("Raiders")
 return TranslationServer.translate(NATIONS[team]) if team>=0 and team<NATIONS.size() else str(team)

static func map_texture(cells:Dictionary,seats:Array=[])->ImageTexture:
 var bounds:=Rect2i()
 var first:=true
 for group in cells.values():
  for p in group:
   var at:=Vector2i(int(p)%1024,int(p)/1024)
   if first:bounds=Rect2i(at,Vector2i.ONE);first=false
   bounds=bounds.expand(at)
 # Scale each cell before drawing borders so one-tile corridors remain visible.
 var image:=Image.create((bounds.size.x+3)*4,(bounds.size.y+3)*4,false,Image.FORMAT_RGBA8)
 image.fill(Color("192c39"))
 for key in cells:
  var color:=Color(COLORS[int(key)%COLORS.size()])
  var owned:={}
  for p in cells[key]:owned[int(p)]=true
  for p in owned:
   var x: int=(int(p)%1024-bounds.position.x+1)*4
   var y: int=(int(p)/1024-bounds.position.y+1)*4
   image.fill_rect(Rect2i(x,y,4,4),color)
   if not owned.has(p-1):image.fill_rect(Rect2i(x,y,1,4),color.lightened(.38))
   if not owned.has(p-1024):image.fill_rect(Rect2i(x,y,4,1),color.lightened(.38))
   if not owned.has(p+1):image.fill_rect(Rect2i(x+3,y,1,4),color.darkened(.44))
   if not owned.has(p+1024):image.fill_rect(Rect2i(x,y+3,4,1),color.darkened(.44))
 for seat:Dictionary in seats:
  var x: int=(int(seat.c)-bounds.position.x+1)*4+2
  var y: int=(int(seat.r)-bounds.position.y+1)*4+2
  if x<4 or x>=image.get_width()-4 or y<4 or y>=image.get_height()-4:continue
  for r in range(-4,5):
   var w:=4-absi(r)
   image.fill_rect(Rect2i(x-w,y+r,2*w+1,1),Color("0c1825"))
   if w>=2:image.fill_rect(Rect2i(x-w+2,y+r,2*w-3,1),Color.WHITE)
 return ImageTexture.create_from_image(image)

static func show_in(body:VBoxContainer,state:Dictionary)->void:
 var panel:=VBoxContainer.new()
 body.add_child(panel)
 var tabs:=HBoxContainer.new()
 panel.add_child(tabs)
 var view:=TextureRect.new()
 view.custom_minimum_size.y=225
 view.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
 view.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
 view.texture_filter=CanvasItem.TEXTURE_FILTER_NEAREST
 panel.add_child(view)
 var caption:=Label.new()
 caption.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
 panel.add_child(caption)
 var group:=ButtonGroup.new()
 for key in state.get("eraMaps",{}):
  var tab:=Button.new()
  tab.text=TranslationServer.translate(ERAS[int(key)])
  tab.toggle_mode=true
  tab.button_group=group
  var paint:=func():
   var seats:Array=state.get("eraSeats",{}).get(key,[])
   view.texture=map_texture(state.eraMaps[key],seats)
   var counts:=PackedStringArray()
   for id in state.eraMaps[key]:counts.append("%s %d"%[nation(int(id)),state.eraMaps[key][id].size()])
   caption.text=TranslationServer.translate("Mapped tiles")+" · "+" · ".join(counts)
   if not seats.is_empty():caption.text+="\n"+TranslationServer.translate("Towns")+" · "+", ".join(seats.map(func(v):return str(v.name)))
  tab.pressed.connect(paint)
  tabs.add_child(tab)
  tab.button_pressed=true
  paint.call()
 var sales:Dictionary=state.get("realmSales",{})
 var teams:=range(state.ages.size())
 teams.sort_custom(func(a,b):return float(sales.get(str(a),0))>float(sales.get(str(b),0)))
 for team in teams:
  var line:=Label.new()
  var house:Dictionary=state.get("dynasties",{}).get(str(team),{})
  line.text=TranslationServer.translate("%s · %s of %s · sales %.1f")%[nation(team),house.get("name","—"),house.get("seat","—"),sales.get(str(team),0.)]
  line.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
  line.add_theme_color_override("font_color",Color(COLORS[team%COLORS.size()]).lightened(.35))
  panel.add_child(line)
 var events:Array=state.get("annals",[]).duplicate()
 events.sort_custom(func(a,b):return a.time>b.time)
 var lines:=PackedStringArray()
 for row in events:
  var participants:=PackedStringArray()
  for team in row.get("teams",[]):participants.append(nation(int(team)))
  var info:=str(row.get("name",""))
  if row.has("winner"):info+=" · "+(TranslationServer.translate("Winner · %s")%nation(int(row.winner)) if row.winner!=null else TranslationServer.translate("Draw"))
  lines.append("%02d:%02d   %s   %s   %s"%[int(row.time)/60,int(row.time)%60,TranslationServer.translate(str(row.kind).capitalize())," → ".join(participants),info])
 var logbook:=Label.new()
 logbook.text="\n".join(lines)
 logbook.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
 panel.add_child(logbook)
