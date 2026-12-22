extends AStarGrid2D
## Feet walk on the meadows, the three crossings and the winding shelf path.
## Heights are baked into the view. Coordinates are in the 1280 x 720 painting.

const STEP := 4
const BANKS := [
	# West bank. The notch in the south-west follows the trees below the camp.
	[12,214, 113,201, 154,169, 201,140, 252,102, 284,97, 304,121, 346,123,
	 365,139, 451,135, 497,153, 551,144, 558,166, 512,207, 489,271, 499,320,
	 550,355, 538,373, 492,407, 466,468, 494,505, 503,559, 462,586, 489,624,
	 460,652, 402,622, 288,658, 208,645, 115,602, 76,537, 14,428],
	# Riverbank path on the far side, with spurs onto the grassy terraces.
	[800,12, 822,12, 746,111, 740,142, 784,180, 901,205, 1028,211, 998,259,
	 926,276, 781,246, 746,264, 764,331, 931,378, 1063,395, 1046,439,
	 921,454, 784,430, 759,459, 795,511, 1004,552, 1140,572, 1157,608,
	 1085,661, 832,639, 808,679, 760,686, 784,588, 740,554, 740,520,
	 719,460, 750,396, 715,358, 733,314, 709,263, 753,194, 738,162,
	 696,163, 696,148, 721,143, 720,99],
	# The trail curves between cliffs, never through their faces.
	[1026,442, 1159,427, 1129,384, 1107,358, 1139,335, 1202,310, 1217,295,
	 1181,271, 1061,230, 1058,209, 1137,171, 1141,156, 1097,127, 1032,108,
	 919,97, 880,63, 943,29, 1066,19, 1154,57, 1126,97, 1178,139, 1183,174,
	 1099,218, 1178,244, 1229,265, 1255,298, 1231,323, 1147,362, 1192,412,
	 1174,451, 1054,465],
	# Shallow stones, the rope footbridge and the timber cart bridge.
	[529,352, 737,352, 737,366, 529,366],
	[538,150, 716,150, 716,162, 538,162],
	[483,533, 763,533, 763,558, 483,558],
]

var fixed_ground: Array[Vector2i] = []

func _init() -> void:
	region = Rect2i(0, 0, 1280 / STEP, 720 / STEP)
	cell_size = Vector2.ONE * STEP
	diagonal_mode = DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	default_compute_heuristic = HEURISTIC_OCTILE
	default_estimate_heuristic = HEURISTIC_OCTILE
	update()
	add_polys(BANKS)


func add_polys(banks:Array) -> void:
	for coords in banks:
		var poly := PackedVector2Array()
		for i in range(0, coords.size(), 2):
			poly.append(Vector2(coords[i], coords[i+1]))
		var bounds := Rect2(poly[0], Vector2.ZERO)
		for p in poly:
			bounds = bounds.expand(p)
		for y in range(int(bounds.position.y) / STEP, int(bounds.end.y) / STEP + 1):
			for x in range(int(bounds.position.x) / STEP, int(bounds.end.x) / STEP + 1):
				if Geometry2D.is_point_in_polygon(Vector2(x, y) * STEP, poly):
					fixed_ground.append(Vector2i(x,y))


func rebuild(resources: Array, base: Vector2) -> void:
	fill_solid_region(region, true)
	for id in fixed_ground:
		set_point_solid(id, false)
	fill_solid_region(Rect2i(cell(base) - Vector2i(21, 11), Vector2i(43, 13)), true)
	for res in resources:
		if res.hp == 0:
			continue
		var feet := Vector2(19, 12) if res.is_tree() else Vector2(27, 16)
		var center: Vector2i = cell(res.pos)
		for y in range(-4, 5):
			for x in range(-7, 8):
				if (Vector2(x,y) * STEP / feet).length_squared() <= 1:
					set_point_solid(center + Vector2i(x,y), true)


func cell(p: Vector2) -> Vector2i:
	return Vector2i((p / STEP).round())


func open(p: Vector2) -> bool:
	var id := cell(p)
	return is_in_boundsv(id) and not is_point_solid(id)


# Same restriction for manual movement and the automatic cart. An open
# footpath is not a transport route when the timber bridge is blocked.
func cart_allowed(p: Vector2) -> bool:
	return not (p.y < 520 and p.x >= 552 and p.x <= 696)


# A courier interrupted in the middle of a foot crossing is still on foot.
# The cart starts at the box. Never allow this exception on the return leg.
func approach_box(from: Vector2, to: Vector2) -> PackedVector2Array:
	if not cart_allowed(from): return route(from,to)
	return cart_route(from,to)


func cart_route(from: Vector2, to: Vector2) -> PackedVector2Array:
	if not cart_allowed(from) or not cart_allowed(to): return PackedVector2Array()
	var path := route(from,to)
	for p in path:
		if cart_allowed(p): continue
		# Reuse the same AStar. Mask only the two pedestrian crossings for
		# this synchronous query; never reopen a cell blocked by terrain.
		var restore: Array[Vector2i] = []
		for y in range(0,520,STEP):
			var id := cell(Vector2(608,y))
			if not is_point_solid(id):
				restore.append(id)
				set_point_solid(id,true)
		var detour := route(from,to)
		for id in restore: set_point_solid(id,false)
		return detour
	return path


func route(from: Vector2, to: Vector2) -> PackedVector2Array:
	if not open(to) or not open(from):
		return PackedVector2Array()
	return get_point_path(cell(from), cell(to))
