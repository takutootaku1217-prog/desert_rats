extends Node2D
## Optional, allocated only when opened. No separate geometry or pathfinder.
var floors:Texture2D
var street
var mode:=0
var relief:=ShaderMaterial.new()
var access:=ShaderMaterial.new()
var split:=-1.
var plaster:Texture2D
func prepare(stage):
	street=stage
	z_index=1
	relief.shader=load("res://minamo/terrace/relief.gdshader")
	access.shader=load("res://minamo/terrace/traffic.gdshader")
	access.set_shader_parameter("measure",street.MASK)
func grid():
	var n=street.nav
	var data=PackedByteArray()
	data.resize(n.h*n.w*4)
	var tags=PackedByteArray()
	for floor_ in n.floors:
		var t=floor_.kind
		tags.append(3 if t in ["bridge","pier"] else (2 if t in ["step","ramp"] else 1))
	for k in n.mask.size():
		if not n.mask[k]:continue
		var pixel=k*4
		var u=roundi((6.+n.elevations[k])*1000.)
		data[pixel]=tags[n.ids[k]]
		data[pixel+1]=u>>8
		data[pixel+2]=u&255
		data[pixel+3]=255
	var plate=Image.create_from_data(n.w,n.h,false,Image.FORMAT_RGBA8,data)
	floors=ImageTexture.create_from_image(plate)
	access.set_shader_parameter("court",floors)
	access.set_shader_parameter("origin",Vector3(n.WORLD.x,n.WORLD.y,n.pitch))

func choose(i:int):
	mode=i
	visible=i>0
	if not visible:return
	if mode==1 and floors==null:grid()
	if mode==2 and plaster==null:
		plaster=street.opaque_layer("model")
		relief.set_shader_parameter("plaster",plaster)
	material=relief if mode==2 else access
	queue_redraw()
func sample(lens:Vector3,x:float):
	if not visible:return
	var hero=street.hero
	material.set_shader_parameter("lens",lens)
	material.set_shader_parameter("hero",Vector4(hero.footprint.x,hero.footprint.y,hero.height,street.cover))
	if mode==2:
		var px=x*get_viewport_rect().size.x
		relief.set_shader_parameter("divider",px)
		var stop=street.world_at(Vector2(px+4,0)).x
		if stop!=split:split=stop;queue_redraw()
func _draw():
	var b=street.VOLUME
	if mode==2:b.size.x=clampf(split-b.position.x,0.,b.size.x)
	draw_rect(b,Color.WHITE)
