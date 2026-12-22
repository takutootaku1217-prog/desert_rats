extends Node2D
## A second ray starts on the water surface. Only draw for actors close
## to a shore, with the very same texture page/frame used to draw the body.
const Water=preload("res://minamo/terrace/waterline.gdshader")
var actor
var ink:=ShaderMaterial.new()
var depth:=0.
var options:=0
var plane:=0.

func setup(who,measure,lake,level):
	actor=who
	plane=level
	ink.shader=Water
	ink.set_shader_parameter("measure",measure)
	ink.set_shader_parameter("reach",lake)
	texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	material=ink
	z_index=1

func sync(lens:Vector3,hour:Vector2,now:float,waves:bool,which:int):
	options=which
	var p=actor.footprint
	visible=options!=0 and actor.fade>.001 and p.x>=-19. and p.x<13.4 and p.y>-16. and p.y<22. and (p.y<6.3 or absf(p.x)<7.45)
	if not visible:return
	depth=(actor.pos.y*actor.routes.K-p.y)/actor.routes.H-plane
	ink.set_shader_parameter("foot",Vector3(p.x,p.y,depth))
	ink.set_shader_parameter("lens",lens)
	ink.set_shader_parameter("hour",hour)
	ink.set_shader_parameter("ticks",now)
	ink.set_shader_parameter("waves",waves)
	ink.set_shader_parameter("intensity",Vector3(lerpf(actor.lit.x,actor.lit.w,hour.x),actor.lit.z,actor.fade))
	ink.set_shader_parameter("silhouette",actor.kind>=5)
	queue_redraw()

func paint(actor_texture:Texture2D,cast:bool,cell:Vector2,span:Vector2,pivot:Vector2):
	var unit=actor.size
	if cast and actor.kind<5:unit*=actor.R.DIMS[actor.kind]*1472./(192.*896.)
	var slot=Vector4(span.x,span.y,pivot.x,pivot.y)
	ink.set_shader_parameter("cell",cell)
	if cast:
		ink.set_shader_parameter("imprint",slot)
		ink.set_shader_parameter("cast_step",unit)
		var origin=actor.footprint+Vector2(.61,1.06338493)*depth
		draw_texture_rect(actor_texture,Rect2(origin-Vector2(1.18,1.),Vector2(3.67,2.61)),false,Color.RED)
	else:
		ink.set_shader_parameter("visible_tile",slot)
		ink.set_shader_parameter("scale_texel",unit)
		var origin=actor.footprint+Vector2(0.,2.*actor.routes.H*depth)
		draw_texture_rect(actor_texture,Rect2(origin-Vector2(1.8,.56),Vector2(3.60,3.18)),false,Color.BLUE)

func _draw():
	if not visible:return
	if options&2:actor.render(true,self)
	if options&1:actor.render(false,self)
