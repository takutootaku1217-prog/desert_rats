extends "paths.gd"
## A single walkable outline follows the tree buttresses. The hollow is
## isolated until the shared creel has actually reached the warehouse.
const FLOOR := [
 [36,268,112,158,315,66,400,92,354,163,273,267,344,284,314,359,
  411,307,536,291,694,293,839,315,924,360,890,278,937,266,860,171,826,98,
  1082,89,1200,169,1251,319,1220,530,1146,666,922,660,727,681,405,673,228,625,65,638,19,472],
]
const INSIDE := [[550,265,572,215,646,215,674,265,674,317,550,317]]
func _init(creel:=false):
	super()
	fixed_ground.clear()
	add_polys(FLOOR)
	if creel: add_polys(INSIDE)

func cart_allowed(p:Vector2) -> bool:
	# Between the buttresses only packs pass. The wagon follows the south verge.
	return p.y>=500 or p.x<324 or p.x>735

func cart_route(a:Vector2,b:Vector2) -> PackedVector2Array:
	if not cart_allowed(a) or not cart_allowed(b): return PackedVector2Array()
	var restore:Array[Vector2i]=[]
	for y in range(288,500,STEP):
		for x in range(324,736,STEP):
			var id:=cell(Vector2(x,y))
			if not is_point_solid(id):
				restore.append(id)
				set_point_solid(id,true)
	var result:=route(a,b)
	for id in restore: set_point_solid(id,false)
	return result
