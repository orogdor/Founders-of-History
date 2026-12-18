extends BaseButton

const Weather=preload("res://scripts/local_weather.gd")
var condition:=""
var night:=false
var last_caption:=""

func refresh(weather:Dictionary,hour:float)->void:
	if weather.is_empty():return
	var sky:=Weather.condition(weather)
	var dark:=hour<6.0 or hour>=18.0
	if condition!=sky or night!=dark:
		condition=sky
		night=dark
		queue_redraw()
	var growth:=roundi((weather.harvest-1.)*100.)
	var key:=str([condition,weather.season,growth,weather.water,weather.get("event"),TranslationServer.get_locale()])
	if key==last_caption:return
	last_caption=key
	tooltip_text=tr(Weather.SEASONS[weather.season])+" · "+tr(sky)+"\n"+tr("Crop growth %+d%%  ·  Water per person %.2f/min")%[growth,weather.water]
	if weather.has("event"):tooltip_text+="\n"+tr(weather.event)
	accessibility_name=tooltip_text

func _draw()->void:
	var k:=minf(size.x,size.y)/40.
	draw_set_transform(size*.5,0.,Vector2(k,k))
	var sky:=Color("193342") if not is_hovered() else Color("28556b")
	draw_circle(Vector2.ZERO,18.,sky,true,-1.,true)
	draw_arc(Vector2.ZERO,18.,0.,TAU,48,Color("d4ae62"),1.7,true)
	var clear:=condition=="Clear sky"
	var showers:=condition in ["Rain","Snow","Sleet"]
	if clear or condition=="Partly cloudy":
		var sun:=Vector2.ZERO if clear else Vector2(-5,-5)
		if night:
			draw_circle(sun,8.,Color("fff3c9"),true,-1.,true)
			draw_circle(sun+Vector2(4,-3),7.4,sky,true,-1.,true)
		else:
			for i in 8:
				var ray:=Vector2.from_angle(PI*i*.25)
				draw_line(sun+ray*8.6,sun+ray*(12. if clear else 9.5),Color("efb752"),1.8,true)
			draw_circle(sun,6.6,Color("ffcd54"),true,-1.,true)
			draw_circle(sun+Vector2(-1,-1),4.6,Color("ffea92"),true,-1.,true)
	if not clear:
		var y:float=-3. if showers else 3.
		draw_line(Vector2(-7,y+2),Vector2(7,y+2),Color("819eb3"),10.,true)
		for p:Vector3 in [Vector3(-7,y+2,5),Vector3(0,y-1,7),Vector3(7,y+2,5)]:
			draw_circle(Vector2(p.x,p.y),p.z,Color("93b0c5"),true,-1.,true)
			draw_circle(Vector2(p.x,p.y-1),p.z-.9,Color("e1edf0"),true,-1.,true)
	if showers:
		for i in [-1,0,1]:
			var p:=Vector2(7*i,8 if i!=0 else 10)
			if condition=="Rain" or (condition=="Sleet" and i!=0):
				draw_line(p+Vector2(1,-2),p+Vector2(-2,3),Color("65caf8"),2.1,true)
			else:
				for j in 3:
					var v:=Vector2.from_angle(j*PI/3.)*2.9
					draw_line(p-v,p+v,Color.WHITE,1.35,true)
