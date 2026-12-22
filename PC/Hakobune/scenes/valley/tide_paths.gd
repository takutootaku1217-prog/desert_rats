extends "paths.gd"
## A slipway leads to a long sand bar, plus a dry basalt ridge for pedestrians.
## The pontoon opens a third crossing. It never closes under a moving cart.
const SHORES := [
 [10,356,48,296,185,250,223,149,307,112,398,128,445,182,450,285,505,348,460,412,473,473,419,510,432,608,386,667,268,697,84,641,19,559],
 [699,378,772,326,763,219,812,167,909,127,1007,192,1121,202,1256,318,1267,519,1195,636,1123,677,790,687,711,631,701,533,657,516,702,466,735,422],
 [377,209,484,170,637,150,798,219,792,252,633,183,480,201,397,249],
 [371,559,501,603,604,575,740,527,758,596,615,642,495,661,362,621],
]
const RAD := Rect2i(102,114,82,9)
var bridged:=false
func _init() -> void:
	super()
	fixed_ground.clear()
	add_polys(SHORES)

func rebuild(resources:Array,base:Vector2) -> void:
	super(resources,base)
	if bridged: fill_solid_region(RAD,false)

func cart_allowed(p:Vector2) -> bool:
	return p.y>292 or p.x<450 or p.x>762

func cart_route(origin:Vector2,to:Vector2) -> PackedVector2Array:
	if not cart_allowed(origin) or not cart_allowed(to): return PackedVector2Array()
	var restore: Array[Vector2i] = []
	for y in range(128,292,STEP):
		var id:=cell(Vector2(608,y))
		if not is_point_solid(id):
			restore.append(id)
			set_point_solid(id,true)
	var path:=route(origin,to)
	for id in restore: set_point_solid(id,false)
	return path
