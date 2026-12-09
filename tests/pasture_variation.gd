extends SceneTree
# Run with the real Compatibility renderer. Diagnostic compares isolated
# height and clover at their source period, including the preceding two-frame shader.
const HEIGHT=preload("res://assets/painted/nature/ground_micro_height.png")
const GRASS=preload("res://assets/painted/nature/wild_grass.png")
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
# Normalised recurrence and contrast prevent a blurred/flat replacement from
# passing just because it has a different mean. This measures a material, not FPS.
func recurrence(a:Image,b:Image)->Vector2:
	var s:=0.;var t:=0.;var ss:=0.;var tt:=0.;var st:=0.;var count:=0.
	for j in range(10,355,4):
		for i in range(10,530,4):
			var x:=a.get_pixel(i,j).get_luminance();var y:=b.get_pixel(i,j).get_luminance()
			s+=x;t+=y;ss+=x*x;tt+=y*y;st+=x*y;count+=1.
	var v:=maxf(ss-s*s/count,0.)
	return Vector2((st-s*t/count)/maxf(.000001,sqrt(v*maxf(0.,tt-t*t/count))),255.*sqrt(v/count))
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
uniform sampler2D wild_grass : source_color, repeat_enable, filter_linear_mipmap;
uniform int mode=0;
uniform float offset=0.;
void fragment() {
    vec2 p=UV*vec2(56.,45.)+vec2(offset,0.);
    vec2 uv=p/vec2(6.8,7.3);
    vec2 dx=dFdx(uv),dy=dFdy(uv);
    vec3 out_ink;
    if(mode==0)out_ink=textureGrad(ground_micro_height,uv,dx,dy).rgb;
    else if(mode==1)out_ink=micro_height(uv,dx,dy,micro_stamps(p));
    else if(mode>=3){
        float old_weight=smoothstep(.34,.66,pasture_noise(p*.091+vec2(.52,.46)*1.18));
        if(mode==3){
            vec2 ax=vec2(.521,.854)*.824;
            out_ink=mix(textureGrad(ground_micro_height,uv,dx,dy).rgb,
                textureGrad(ground_micro_height,micro_turn(uv,ax)+vec2(.375,.718),micro_turn(dx,ax),micro_turn(dy,ax)).rgb,
                old_weight);
        } else {
            vec2 guv=vec2(-p.y,p.x)*.1725+vec2(.5*.17,.46*.24);
            vec2 gx=dFdx(guv),gy=dFdy(guv);
            vec2 ax=vec2(.78,.626)*1.24;
            if(mode==4)out_ink=mix(textureGrad(wild_grass,guv,gx,gy),
                textureGrad(wild_grass,micro_turn(guv,ax)+vec2(.34,.71),micro_turn(gx,ax),micro_turn(gy,ax)),
                smoothstep(.21,.79,old_weight*.67+.46*.33)).rgb;
            else out_ink=micro_texture(wild_grass,guv,gx,gy,micro_stamps(p)).rgb;
        }
    } else{
        vec2 atlas=UV*vec2(84.,66.)+vec2(3920.,5850.);
        out_ink=pasture_cover_zones(atlas,pasture_fields(atlas));
    }
    COLOR=vec4(out_ink,1.);
}"""
	mat.shader=shader;mat.set_shader_parameter("ground_micro_height",HEIGHT);mat.set_shader_parameter("wild_grass",GRASS);panel.material=mat
	RenderingServer.global_shader_parameter_set(&"founders_coast_phase",.74)
	var old_left:=await frame(0,0.)
	var old_right:=await frame(0,6.8)
	var new_left:=await frame(1,0.)
	var new_right:=await frame(1,6.8)
	var previous_height:=recurrence(await frame(3,0.),await frame(3,6.8))
	var current_height:=recurrence(new_left,new_right)
	var previous_clover:=recurrence(await frame(4,0.),await frame(4,1./.1725))
	var current_clover:=recurrence(await frame(5,0.),await frame(5,1./.1725))
	var diag:=await frame(2,0.)
	var old:=difference(old_left,old_right)
	var changed:=difference(new_left,new_right)
	var zones_found:=zones(diag)
	print("PASTURE_MATERIAL old_repeat=",old," new_offset=",changed," nearby_zone_samples=",zones_found)
	print("CLOSE_GROUND_MOTIFS (correlation, contrast): height previous=",previous_height," now=",current_height,
		"; clover previous=",previous_clover," now=",current_clover)
	var detiled:=current_height.x<previous_height.x-.10 and current_clover.x<previous_clover.x-.10
	var crisp:=current_height.y>previous_height.y*.72 and current_clover.y>previous_clover.y*.72
	quit(0 if detiled and crisp and old<.25 and changed>6. and zones_found.x>70 and zones_found.y>70 and zones_found.z>70 else 1)
