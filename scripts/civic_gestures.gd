extends RefCounted
## Lengths and moments of the public gestures. The body (tools/human_moves/life.gd) and the held
## objects (civic_art.gd, civic_games.gd) share one phase, even when far figures are updated rarely.
const SECONDS:={"fire_chat":5.6,"relax":6.2,"play_table":4.3,"show_goods":5.1,"shopping":4.8,"drum":1.34,
	"lyre":2.68,"psaltery":2.68,"dulcimer":1.34,"piano":2.68,"clap":1.34,"cheer":2.7,"garden_visit":4.6,"hoop_toss":3.35,"skittles":3.18,
	"ball_kick":2.75,"watch_scan":5.4,"read_board":5.9}
const SEATED:=["fire_chat","relax","play_table"]
const THROWS:=["hoop_toss","skittles","ball_kick"]
const RELEASE:=.41
const LAND:=.69

static func pulse(t:float,a:float,b:float,c:float,d:float)->float:
	return smoothstep(a,b,t)*(1.-smoothstep(c,d,t))
