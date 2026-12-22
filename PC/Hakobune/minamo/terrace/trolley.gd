extends Node2D
## The two pairs of sun and camera reliefs are only resident in the yard.
const COVER=preload("res://minamo/terrace/rail.gdshader")
const REACH:=15.375
const AXIS=Vector2(-.4067366430758002,.9135454576426009)
var layer=ShaderMaterial.new()
var display=Rect2()
var station:=0.
var previous:=-1
var wall:Texture2D
func sample(stem:String,key:String)->Texture2D:
	var data=load("res://minamo/terrace/rail/"+stem+"-"+key+".webp")
	if data is Image:
		if key=="view":data.generate_mipmaps()
		return ImageTexture.create_from_image(data)
	return data
func load_set(slot:String,stem:String):
	var picture=sample(stem,"view")
	layer.set_shader_parameter(slot,picture)
	layer.set_shader_parameter(slot+"_sun",sample(stem,"sun"))
	layer.set_shader_parameter(slot+"_z",sample(stem,"z"))
	if slot=="hangar":wall=picture
func roof(visible_roof:bool):
	if previous==int(visible_roof):return
	previous=int(visible_roof)
	load_set("hangar","inside" if visible_roof else "open")
	queue_redraw()
func show_in(place:Rect2):
	if layer.shader==null:
		layer.shader=COVER
		material=layer
		load_set("carriage","hull")
		roof(true)
		slide(0.)
	if display!=place:
		display=place
		var effective=max(1.,wall.get_width()/display.size.x*.615)
		layer.set_shader_parameter("detail_level",log(effective)/log(2.))
		queue_redraw()
func slide(phase:float):
	station=clampf(phase,0.,1.)
	layer.set_shader_parameter("travel",AXIS*REACH*(1.-station))
func _draw():
	if wall:draw_texture_rect(wall,display,false)
