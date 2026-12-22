extends ColorRect
## This layer only grades interiors. 2D masks put the cool sky behind the
## painted window jamb and characters and keep their faces lit by local lamps.
const PLACES=["market","inn","garage","mill","glass","cabin"]
var shades={}
func _ready():
	size=Vector2(1280,720)
	mouse_filter=Control.MOUSE_FILTER_IGNORE
	var shade=ShaderMaterial.new()
	shade.shader=preload("res://minamo/map/windows.gdshader")
	material=shade
	for k in PLACES:shades[k]=load("res://minamo/ambient/"+k+".png")
	visible=false
func hour(place,amount,late):
	visible=amount>.001 and place in PLACES
	if visible:
		material.set_shader_parameter("openings",shades[place])
		material.set_shader_parameter("fields",place in ["cabin","glass"])
		material.set_shader_parameter("hour_mix",amount)
		material.set_shader_parameter("night_mix",late)
