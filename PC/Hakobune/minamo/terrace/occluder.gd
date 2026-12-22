extends RefCounted
## A wheel and a building can overlap the same pixel. Use the actual frame
## alpha for visibility, but only time-averaged opacity to decide whether
## to reveal the lane to the player (the aperture must never pulse).
var area:Rect2
var density:PackedByteArray
var size:int
var order:int
var curtain:=ShaderMaterial.new()
var partial:=false
var stable_lens:=Vector3.ZERO
func _init(plate:Node2D,wheel:Dictionary,frame:Dictionary):
	var src=JSON.parse_string(FileAccess.get_file_as_string("res://minamo/terrace/assets/shroud.json"))
	var pos=src.region
	size=int(src.n)
	density=Marshalls.base64_to_raw(src.coverage)
	assert(density.size()==size*size and int(src.total)==int(frame.rows*frame.cols))
	area=Rect2(pos[0],pos[1],pos[2],pos[3])
	order=roundi(1600.+wheel.p[1]*30.+wheel.p[2]*10.)
	plate.z_index=order
	curtain.shader=preload("res://minamo/terrace/rotor.gdshader")
	plate.material=curtain

func weight(p:Vector2)->float:
	if not area.has_point(p):return 0.
	var uv=(p-area.position)*size/area.size
	var i=clampi(int(uv.x),0,size-1)
	var j=clampi(int(uv.y),0,size-1)
	return density[i+j*size]*(1./255.)
func crossing(hero)->bool:
	return hero.body.z_index<order and area.grow(3.).has_point(hero.footprint)
func clear_lane(lens:Vector3,hero,shade:float)->Vector3:
	var amount=shade if crossing(hero) else 0.
	var gap=Vector3(hero.footprint.x,hero.footprint.y,amount)
	if amount>.001 or partial:
		if stable_lens!=lens:
			curtain.set_shader_parameter("lens",lens)
			stable_lens=lens
		curtain.set_shader_parameter("opening",gap)
		partial=amount>.001
	return gap
