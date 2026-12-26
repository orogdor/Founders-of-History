extends OmniLight3D
## Lõkke valgus (orkide, goblinite ja trollide laagrid): öösel ja hämaruses valgustab lõke
## ümbrust ja istujaid, päeval on peaaegu nähtamatu. Väreleb nagu tuli. Ainult välimus.

const RANGE:=9.0
var phase:=0.0
var strength:=1.0   # a lantern gives less than a fire
var reach:=RANGE

func _ready() -> void:
	light_color=Color("ffad5c")
	omni_range=reach*maxf(.6,get_parent().scale.x if get_parent() is Node3D else 1.0)
	omni_attenuation=1.6
	preload("res://scripts/scene_light.gd").flame(self)
	phase=randf()*10.0

func _process(_delta: float) -> void:
	var host:=get_tree().current_scene
	var hour:=12.0
	if host!=null and host.has_method("daylight_hour"):hour=host.daylight_hour()
	var elevation:=sin((hour-6.0)*PI/12.0)
	var dark:=1.0-smoothstep(-0.12,0.22,elevation)
	var t:=Time.get_ticks_msec()/1000.0+phase
	var flicker:=.08*sin(t*6.3)+.05*sin(t*10.7+1.3)+.03*sin(t*17.1)
	light_energy=(0.25+1.35*dark)*(1.0+flicker)*strength
	visible=light_energy>0.3
