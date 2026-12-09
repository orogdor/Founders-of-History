extends SceneTree
# Native GPU regression for the packed coastal texture under grazing footprints.
# A green habitat in an otherwise red sheet must match the same habitat in a
# solid green sheet; red pixels cannot come from its own 16-texel apron.
const W:=544
const H:=320
var mat:=ShaderMaterial.new()
var failures:=0
func _initialize()->void:
	run.call_deferred()
func make_sheet(all_green:bool)->ImageTexture:
	var im:=Image.create_empty(864,864,false,Image.FORMAT_RGBA8)
	im.fill(Color("#61bf74") if all_green else Color("#bc324b"))
	im.fill_rect(Rect2i(288,288,288,288),Color("#61bf74"));im.generate_mipmaps()
	return ImageTexture.create_from_image(im)
func take(sheet:Texture2D,layer:int)->Image:
	mat.set_shader_parameter("layer",layer);mat.set_shader_parameter("coastal_ground",sheet)
	for i in 2:await process_frame
	await RenderingServer.frame_post_draw
	return root.get_texture().get_image()
func run()->void:
	if DisplayServer.get_name()=="headless":
		printerr("A real rendering driver is required for swatch-wrap verification.")
		quit(2);return
	root.size=Vector2i(W,H)
	var draw:=ColorRect.new();root.add_child(draw);draw.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var shader:=Shader.new()
	shader.code="""shader_type canvas_item;
#include "res://scripts/coastal_pigment.gdshaderinc"
uniform int layer=4;
void fragment() {
	vec2 p=UV-.5;
	float stretch=mix(.17,1.15,UV.y);
	vec2 uv=vec2(p.x*18.+p.y*6.,p.y*7.7)/(stretch+.08);
	uv.y+=sin(uv.x*.27)*.11;
	vec4 swatch=coast_swatch(layer,uv,dFdx(uv),dFdy(uv));
	COLOR=vec4(swatch.rgb,1.);
}"""
	mat.shader=shader;draw.material=mat
	var sheet:=make_sheet(false)
	var reference:=await take(make_sheet(true),4)
	var actual:=await take(sheet,4)
	var control:=await take(sheet,3)
	var peak:=0.;var mean:=0.;var bad:=0;var ctrl:=0.;var n:=0
	for y in range(5,H-5):
		for x in range(5,W-5):
			var a:=reference.get_pixel(x,y);var b:=actual.get_pixel(x,y);var c:=control.get_pixel(x,y)
			var delta:=maxf(absf(a.r-b.r),maxf(absf(a.g-b.g),absf(a.b-b.b)))*255.
			mean+=delta;peak=maxf(delta,peak);ctrl+=absf(a.g-c.g)*255.;n+=1
			if delta>5.:bad+=1
	mean/=n;ctrl/=n
	print("COASTAL_SWATCH_WRAP pixels=",n," peak=",snappedf(peak,.01)," dark_wrap_pixels=",bad,
		" mean=",snappedf(mean,.0001)," wrong_habitat=",snappedf(ctrl,.01))
	if bad!=0 or peak>5. or ctrl<25.:failures+=1
	quit(1 if failures else 0)
