extends SceneTree
# Run with the real Compatibility renderer. Diagnostic compares isolated
# height projections separated by one old 6.8m horizontal repeat.
const HEIGHT=preload("res://assets/painted/nature/ground_micro_height.png")
var mat:=ShaderMaterial.new()
func _initialize()->void:
	run.call_deferred()
func frame(kind:int,dx:float)->Image:
	mat.set_shader_parameter("mode",kind)
	mat.set_shader_parameter("offset",dx)
	for i in 2:await process_frame
	await RenderingServer.frame_post_draw
	return root.get_texture().get_image()
func difference(a:Image,b:Image)->float:
	var sum:=0.
	var count:=0
	for j in range(10,355,4):
		for i in range(10,530,4):
			var x:=a.get_pixel(i,j);var y:=b.get_pixel(i,j)
			sum+=absf(x.r-y.r)+absf(x.g-y.g)+absf(x.b-y.b)
			count+=3
	return 255.*sum/count
func zones(a:Image)->Vector3i:
	var counts:=Vector3i.ZERO
	for j in range(10,355,3):
		for i in range(10,530,3):
			var c:=a.get_pixel(i,j)
			if c.r>.65:counts.x+=1
			if c.g>.65:counts.y+=1
			if c.b>.38:counts.z+=1
	return counts
func run()->void:
	if DisplayServer.get_name()=="headless":quit(3);return
	root.size=Vector2i(540,360)
	var panel:=ColorRect.new();root.add_child(panel);panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var shader:=Shader.new()
	shader.code="""shader_type canvas_item;
#include "res://scripts/coastal_pigment.gdshaderinc"
#include "res://scripts/landscape_pasture.gdshaderinc"
#include "res://scripts/ground_micro_patch.gdshaderinc"
uniform int mode=0;
uniform float offset=0.;
void fragment() {
    vec2 p=UV*vec2(56.,45.)+vec2(offset,0.);
    vec2 uv=p/vec2(6.8,7.3);
    vec2 dx=dFdx(uv),dy=dFdy(uv);
    vec3 out_ink;
    if(mode==0)out_ink=textureGrad(ground_micro_height,uv,dx,dy).rgb;
    else if(mode==1)out_ink=sample_micro_fields(uv,dx,dy,micro_frame_weight(p,vec2(.52,.46)));
    else{
        vec2 atlas=UV*vec2(84.,66.)+vec2(3920.,5850.);
        out_ink=pasture_cover_zones(atlas,pasture_fields(atlas));
    }
    COLOR=vec4(out_ink,1.);
}"""
	mat.shader=shader;mat.set_shader_parameter("ground_micro_height",HEIGHT);panel.material=mat
	RenderingServer.global_shader_parameter_set(&"founders_coast_phase",.74)
	var old_left:=await frame(0,0.)
	var old_right:=await frame(0,6.8)
	var new_left:=await frame(1,0.)
	var new_right:=await frame(1,6.8)
	var diag:=await frame(2,0.)
	var old:=difference(old_left,old_right)
	var changed:=difference(new_left,new_right)
	var zones_found:=zones(diag)
	print("PASTURE_MATERIAL old_repeat=",old," new_offset=",changed," nearby_zone_samples=",zones_found)
	quit(0 if old<.25 and changed>6. and zones_found.x>70 and zones_found.y>70 and zones_found.z>70 else 1)
