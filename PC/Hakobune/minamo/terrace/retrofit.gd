extends Node2D
## The gear pair is driven from the same angular samples as the mill wheel.
## Installed refits are projections of new meshes, including their local shadows.
## The quotation viewer reuses these identical parts but never the live flags.
const ORDER=["plate","turbo","winch","wheels"]
const STAGGER=["wheels","plate","turbo","winch"]
const MATERIAL=preload("res://minamo/terrace/retrofit.gdshader")
const CLIP="res://minamo/terrace/assets/service.json"
var train:Texture2D
var parts:Texture2D
var hull:Texture2D
var settings:Dictionary
var street
var sample:=-1
var inventory:=-1
var active:=false
var stage:=ShaderMaterial.new()
var last_lens=Vector3.ZERO
var last_tone=Vector2(-1.,-1.)
var partial=false
func bind_layer(s0):
	street=s0
	texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	settings=JSON.parse_string(FileAccess.get_file_as_string(CLIP))
	train=load(street.baked("transmission"))
	parts=load(street.baked("fittings"))
	stage.shader=MATERIAL
	stage.set_shader_parameter("measure",street.MASK)
	stage.set_shader_parameter("lamps",street.BULB)
	material=stage
func sync(turn:int,lens:Vector3,hour:Vector2):
	var flags=0
	for i in 4:
		if street.mods.get(ORDER[i],false):flags|=1<<i
	var at=posmod(turn,int(settings.gear.count))
	if at!=sample or flags!=inventory or active!=street.fixed:
		active=street.fixed
		inventory=flags
		sample=at
		queue_redraw()
	if last_lens!=lens:
		stage.set_shader_parameter("lens",lens)
		if last_lens.z!=lens.z:
			stage.set_shader_parameter("scale_level",maxf(0.,log(float(settings.ppm)*lens.z)/log(2.)))
		last_lens=lens
	if last_tone!=hour:
		stage.set_shader_parameter("clock_light",hour);last_tone=hour
	if partial or street.cover>.001:
		var u=street.hero
		stage.set_shader_parameter("hero",Vector4(u.footprint.x,u.footprint.y,u.height,street.cover))
		partial=street.cover>.001

func region(panel:Dictionary)->Rect2:
	var v=panel.region
	return Rect2(v[0],v[1],v[2],v[3])
func origin(panel:Dictionary)->Vector2:
	return Vector2(panel.origin[0],panel.origin[1])
func install(item:String):
	var panel=settings.panels[item]
	var rec=region(panel)
	draw_texture_rect_region(parts,Rect2(origin(panel),rec.size/settings.ppm),rec)
func _draw():
	if sample<0:return
	install("ready" if active else "locked")
	for item in STAGGER:
		if inventory&(1<<ORDER.find(item)):install(item)
	var u=settings.gear
	var w=int(u.cell)
	var c=int(u.cols)
	var crop=Rect2(w*(sample%c),w*floori(float(sample)/c),w,w)
	draw_texture_rect_region(train,Rect2(origin(u),crop.size/settings.ppm),crop)

func card(canvas:CanvasItem,area:Rect2,preview:Dictionary):
	if hull==null:hull=load(street.baked("undressed"))
	var scale_=area.size/hull.get_size()
	canvas.draw_texture_rect(hull,area,false)
	for id in STAGGER:
		if not preview.get(id,false):continue
		var panel=settings.panels[id]
		var offset=Vector2(panel.offset[0],panel.offset[1])
		var src=region(panel)
		var plot=Rect2(area.position+offset*scale_,src.size*scale_)
		canvas.draw_texture_rect_region(parts,plot,src)
