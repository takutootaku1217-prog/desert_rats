extends "paths.gd"
## The ridge trail is for walking only. A second deck changes real pathfinding.
const SHORES := [
 [28,108,186,66,358,84,475,88,513,124,478,229,494,300,522,404,485,475,513,580,458,674,256,678,67,643,29,461],
 [681,44,1194,73,1252,222,1214,648,1040,664,724,665,711,530,740,429,696,324,678,216,720,146],
 [454,80,774,241,762,276,451,119],
 [472,401,760,297,782,311,471,425]
]
var bridged:=false
var foot_only:Array[Vector2i]=[]
func _init() -> void:
	super()
	fixed_ground.clear()
	add_polys(SHORES)
	# The outer edge of the eastern cliff brushes the walking-only ramp.
	# Mask the whole prohibited patch, not just its center line; include
	# its half-cell margin so a diagonal cannot clip a corner.
	for id in fixed_ground:
		if id.x>=130 and id.x<=175 and id.y>=66 and id.y<=115:
			foot_only.append(id)

func rebuild(resources:Array,base:Vector2) -> void:
	super(resources,base)
	if bridged: fill_solid_region(Rect2i(120,132,67,10),false)

func cart_allowed(p:Vector2) -> bool:
	return not (p.y>=267 and p.y<460 and p.x>520 and p.x<699)

func cart_route(origin:Vector2,to:Vector2) -> PackedVector2Array:
	if not cart_allowed(origin) or not cart_allowed(to): return PackedVector2Array()
	var restore:Array[Vector2i]=[]
	for id in foot_only:
		if id==cell(origin) or id==cell(to): continue
		if not is_point_solid(id):
			restore.append(id)
			set_point_solid(id,true)
	var path:=route(origin,to)
	for id in restore: set_point_solid(id,false)
	return path
