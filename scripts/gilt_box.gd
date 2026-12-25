extends StyleBox
## Frames, plates and ribbons out of assets/ui/kit (tools/interface/make_kit.py). The pictures
## hold several pixels for every unit of the interface; corners keep their size, edges stretch.
const KIT:="res://assets/ui/kit/"
static var pictures:={}
static var falls:={}

var picture:Texture2D
var corner:=12.0                # units kept at each corner
var density:=2.0                # picture pixels for one unit
var size:=1.0                   # the frame drawn larger or smaller than it was carved
var out:=0.0                    # how far the frame stands out of the rectangle
var ground:Texture2D            # tiles beneath, inside the frame
var ground_tint:=Color.WHITE
var ground_in:=0.0
var depth:=0.0                  # the ground darkens towards its foot
var studs:=false                # a small star in the middle of both ends
var tint:=Color.WHITE
var shade:=0.0                  # soft shadow around it
var ribbon:=0.0                 # width of the parchment band across the upper edge
var ribbon_y:=0.0

static func kit(name:String)->Texture2D:
	if not pictures.has(name):pictures[name]=load(KIT+name+".webp")
	return pictures[name]

static func make(name:String,corner_:float,density_:float,pad_x:=12.0,pad_y:=8.0)->StyleBox:
	var box:=new()
	box.picture=kit(name);box.corner=corner_;box.density=density_
	box.content_margin_left=pad_x;box.content_margin_right=pad_x
	box.content_margin_top=pad_y;box.content_margin_bottom=pad_y
	return box

## Light above, shadow below, over the whole ground.
static func fall()->GradientTexture2D:
	if not falls.has("fall"):
		var ramp:=Gradient.new()
		ramp.offsets=PackedFloat32Array([0.,.16,.5,1.])
		ramp.colors=PackedColorArray([Color(.45,.66,.86,.20),Color(.3,.5,.7,.07),Color(0,0,0,.04),Color(0,.01,.03,.48)])
		var made:=GradientTexture2D.new();made.gradient=ramp;made.width=8;made.height=128
		made.fill_from=Vector2.ZERO;made.fill_to=Vector2(0,1)
		falls.fall=made
	return falls.fall

func _draw(item:RID,rect:Rect2)->void:
	if rect.size.x<=0. or rect.size.y<=0.:return
	if shade>0.:nine(item,kit("shadow"),rect.grow(out+20.).grow_individual(0,-4,0,8),44.,2.,1.,Color(1,1,1,shade))
	if ground!=null:
		var inside:=rect.grow(out-ground_in)
		RenderingServer.canvas_item_add_texture_rect(item,inside,ground.get_rid(),true,ground_tint)
		if depth>0.:RenderingServer.canvas_item_add_texture_rect(item,inside,fall().get_rid(),false,Color(1,1,1,depth))
	if picture!=null:nine(item,picture,rect.grow(out),corner,density,size,tint)
	if studs and rect.size.y>=26. and rect.size.x>=44.:
		var star:=kit("stud")
		for x:float in [rect.position.x+2.6,rect.end.x-2.6]:
			RenderingServer.canvas_item_add_texture_rect(item,Rect2(x-6.5,rect.get_center().y-6.5,13,13),star.get_rid(),false,tint)
	if ribbon>0.:band(item,Rect2(rect.get_center().x-ribbon*.5,rect.position.y+ribbon_y,ribbon,0),1.)

func _get_draw_rect(rect:Rect2)->Rect2:
	return rect.grow(out+(28. if shade>0. else 4.)+(50. if ribbon>0. else 0.))

## Parchment for a title: ends of 62 units, the middle stretches.
static func band(item:RID,rect:Rect2,k:float)->void:
	var paper:=kit("title_ribbon");var full:=Vector2(260.,62.)
	var px:=paper.get_width()/full.x
	var end:=62.*k;var h:=full.y*k
	var middle:=maxf(8.,rect.size.x-end*2.)
	var x:=rect.position.x;var y:=rect.position.y
	for part:Array in [[0.,62.,x,end],[62.,136.,x+end,middle],[198.,62.,x+end+middle,end]]:
		RenderingServer.canvas_item_add_texture_rect_region(item,Rect2(part[2],y,part[3],h),paper.get_rid(),Rect2(part[0]*px,0,part[1]*px,paper.get_height()))

static func nine(item:RID,image:Texture2D,rect:Rect2,cut:float,px:float,scale:=1.0,colour:=Color.WHITE)->void:
	if image==null or rect.size.x<=0. or rect.size.y<=0.:return
	var from:=image.get_size()
	var src:=cut*px
	var edge:=cut*scale
	edge*=minf(1.,minf(rect.size.x,rect.size.y)/(edge*2.))
	var sx:=[0.,src,from.x-src,from.x];var sy:=[0.,src,from.y-src,from.y]
	var dx:=[rect.position.x,rect.position.x+edge,rect.end.x-edge,rect.end.x]
	var dy:=[rect.position.y,rect.position.y+edge,rect.end.y-edge,rect.end.y]
	var id:=image.get_rid()
	for j in 3:
		for i in 3:
			var to:=Rect2(dx[i],dy[j],dx[i+1]-dx[i],dy[j+1]-dy[j])
			if to.size.x<=.01 or to.size.y<=.01:continue
			RenderingServer.canvas_item_add_texture_rect_region(item,to,id,Rect2(sx[i],sy[j],sx[i+1]-sx[i],sy[j+1]-sy[j]),colour)
