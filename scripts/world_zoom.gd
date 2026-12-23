extends RefCounted
## Zooming on the campaign map: every turn of the wheel changes the height by the
## same share, the camera glides there, and the place under the pointer stays put.

const NEAREST:=4.9
const FARTHEST:=294.6
const STEP:=1.17
var host: Node
var goal:=-1.0
var applied:=-1.0
var anchor: Variant=null

func turn(notches: float,pointer: Vector2) -> void:
	if applied<0.0 or not is_equal_approx(applied,host.zoom):goal=host.zoom
	goal=clampf(goal*pow(STEP,notches),NEAREST,FARTHEST);applied=host.zoom
	anchor=host.map_point(pointer) if notches<0.0 and pointer.x>=0.0 else null

func at_ground() -> bool:
	return host.zoom<=NEAREST+.05

func tick(delta: float) -> void:
	if goal<0.0 or host.detail_mode or host.battle_view!=null:goal=-1.0;applied=-1.0;return
	if not is_equal_approx(applied,host.zoom):goal=-1.0;applied=-1.0;return # another view moved the camera
	var next:=lerpf(host.zoom,goal,1.0-exp(-delta*13.0))
	if absf(next-goal)<goal*.0025:next=goal
	if anchor!=null:
		var share:=next/float(host.zoom)
		host.camera_target.x=anchor.x+(host.camera_target.x-anchor.x)*share
		host.camera_target.z=anchor.z+(host.camera_target.z-anchor.z)*share
	host.zoom=next;applied=next
	host.update_camera()
	if is_equal_approx(next,goal):goal=-1.0;applied=-1.0;anchor=null
