extends RefCounted
## The artwork is charted in source pixels. All public positions are in world
## coordinates. The same raster of the footpaths serves clicks, WASD and jobs.
const SCENERY := preload("orchard_scenery.gd")
const SCALE := Vector2(2560.0/1672.0, 1440.0/941.0)
const CELL := 8.0
const GATES := {
	6:{5:Vector2(812,881),7:Vector2(241,226),8:Vector2(1308,175)},
	7:{6:Vector2(298,883),8:Vector2(1542,127)},
	8:{6:Vector2(788,887),7:Vector2(322,231)}
}

# Each trail is a radius followed by the bends along its centreline. The
# walkable ribbon is intentionally wider on a bank than on a root or a log.
const TRAILS := {
	6:[
		[36,814,883,817,846,860,781],
		[33,102,651,211,594,326,585,487,643],
		[24,410,605,272,580,260,544,184,515,190,493,155,465,286,432,344,390,374,339],
		[21,241,204,241,241,296,260,346,294,454,276,515,268],
		[27,412,297,515,283,609,186,717,187],
		[23,677,182,854,196,1058,211,1154,226,1277,278,1222,310,1143,338,1045,357],
		[23,1184,250,1267,238,1390,221,1309,173],
		[21,1390,219,1497,231],
		[21,1030,356,874,377,725,398,530,425,392,404,363,377],
		[24,531,414,671,379,846,356,946,350,1000,359],
		[25,1495,615,1547,598,1463,549,1474,511,1412,482,1526,422,1462,373,1406,343],
		[20,1407,341,1387,267,1411,225],
		[26,1120,550,1127,482,1047,439,1034,359],
	],
	7:[
		[32,302,881,366,851,512,862,704,815],
		[22,294,881,144,814,131,771,214,727,143,666,178,606,308,571,342,524,222,453,111,404,105,353,302,261,278,220,406,159,416,120],
		[19,125,379,245,411,274,407],
		[20,167,621,158,576,136,565],
		[22,197,667,351,642,431,565,645,511,859,439,1027,383,1206,318,1318,301],
		[22,1610,315,1525,392,1555,420,1605,480,1631,521,1592,595,1501,617,1468,657,1351,676,1302,724,1223,749,1104,764,961,811,856,849,686,838,608,853],
		[27,1092,776,1091,735,1033,691,918,675,834,619,770,610],
		[20,1601,322,1631,268,1629,203,1545,154,1594,106,1504,56,1439,50],
		[21,1588,106,1538,132,1495,174],
		[26,1256,173,1195,114,1284,78,1439,54],
		[24,1133,265,1033,249,865,228,788,181,825,145],
	],
	8:[
		[34,784,890,781,851,698,808],
		[25,779,848,845,820,997,753,1101,750,1185,714,1153,652,1251,652],
		[25,101,699,163,647,185,595,273,561,329,520],
		[25,244,573,149,487,90,456,142,405,199,360],
		[29,421,302,326,227,402,192,362,156],
		[24,373,184,502,190,577,171,509,134],
		[25,615,590,677,570,739,546,762,548,804,590,903,570],
		[24,615,602,708,680,711,735,806,782,921,772],
		[25,1167,644,1264,579,1376,576,1473,561,1564,533],
		[20,1157,693,1269,701,1355,655,1452,677,1561,635],
		[22,357,580,483,478,571,419,662,402,825,288,913,290,994,315,1134,252,1190,270,1313,354,1331,415],
		[22,707,560,774,527,906,506,1030,478,1104,449,1218,439,1315,428,1428,393,1536,373],
		[18,901,507,973,564,1050,585,1101,622,1143,662],
		[22,1128,455,1064,413,985,407],
		[23,1574,531,1614,448,1532,389],
	],
}
const CLEARINGS := {
	6:[
		[179,681,310,620,379,580,556,579,647,535,779,570,990,579,1064,522,1385,522,1534,591,1557,652,1471,715,1246,808,975,831,827,868,558,817,298,782],
		[248,310,315,271,407,253,505,271,473,345,355,369],
		[656,188,802,167,958,143,1024,155,1059,207,836,223],
		[384,387,684,356,969,331,1013,377,658,414,565,437],
	],
	7:[
		[143,637,326,603,464,637,599,649,655,742,692,829,560,872,273,877,136,790,200,717],
		[1103,240,1205,146,1288,117,1470,125,1565,191,1623,283,1456,388,1330,388,1250,315,1047,292],
		[791,796,956,653,1084,699,1196,658,1346,681,1307,744,1102,762,907,854],
	],
	8:[
		[114,706,208,606,377,553,546,531,660,622,729,679,687,740,819,803,639,842,314,790,286,748,166,725],
		[158,286,283,243,408,237,505,309,500,409,428,500,254,542,119,453],
		[187,269,282,168,371,149,402,222,479,273,423,297],
		[425,703,635,546,740,550,811,602,948,549,1207,561,1289,490,1431,486,1448,590,1276,643,1102,693,973,629,776,680,631,629],
	],
}
# A boulder's footprint is smaller than its sprite. Its crown belongs to
# the foreground pass when the hikers are beyond it.
const BLOCKERS := {
	6:[[902,666,57,22],[1300,702,41,16],[517,795,47,18],[296,676,48,15],[1440,718,24,18],[727,363,30,13],[538,393,26,11],[1086,199,30,11],[1023,268,33,23]],
	7:[[282,771,32,14],[468,708,41,14],[1400,398,28,11],[786,789,31,23],[974,602,27,13],[1404,95,47,22]],
	8:[[556,662,32,16],[804,712,54,33],[229,242,33,15],[161,432,33,13],[565,343,42,19],[1065,530,72,21],[1026,716,49,15],[918,647,65,21],[156,555,44,15],[1281,766,45,17]],
}
const STREAM := [
	665,579,697,552,822,526,868,481,975,497,1102,454,1222,437,1362,425,
	1457,376,1544,354,1503,421,1335,511,1575,514,1564,608,1401,602,1342,702,
	1308,680,1283,635,1167,611,1094,656,1048,686,939,724,877,715,757,655,702,635,655,608
]
const ISLANDS := [
	[809,648,879,597,1030,643,979,679,872,671],
	[1002,492,1104,430,1224,478,1174,526,1055,536],
	[1041,655,1103,624,1256,620,1314,676,1268,716,1101,746],
	[1202,449,1264,388,1373,410,1396,436,1303,475],
	[1455,422,1518,369,1613,390,1619,531,1535,535],
]
const STEPS := [
	[880,511,971,566,1055,585,1107,633],
	[702,554,789,542,859,520,966,492,1119,450,1232,436],
	[854,813,938,771,988,750],
]
const FOG := [741,780,867,666,1136,645,1388,654,1354,805,866,910,743,882]

var _grids := {}
var _brook := _points(STREAM)
var _fog := _points(FOG)
var _dry: Array[PackedVector2Array] = []
var _stones: Array[PackedVector2Array] = []
var _wet_cells: Array[Vector2i] = []
var _ford_cells: Array[Vector2i] = []
var high_water := false
var shore_boots := false
var _wet_cost := 0.0
var _scenery := SCENERY.new()

func _init() -> void:
	for shape in ISLANDS:
		_dry.append(_points(shape))
	for line in STEPS:
		_stones.append(_points(line))

func _points(values:Array, first:=0) -> PackedVector2Array:
	var poly := PackedVector2Array()
	for i in range(first,values.size(),2):
		poly.append(Vector2(values[i],values[i+1]) * SCALE)
	return poly

func gates(area:int) -> Dictionary:
	var result := {}
	for id in GATES.get(area,{}):
		result[id] = GATES[area][id] * SCALE
	return result

func spores(p:Vector2) -> bool:
	return Geometry2D.is_point_in_polygon(p,_fog)

func swim(p:Vector2) -> bool:
	if not Geometry2D.is_point_in_polygon(p,_brook): return false
	for island in _dry:
		if Geometry2D.is_point_in_polygon(p,island): return false
	return true

func wet(p:Vector2) -> bool:
	if not swim(p): return false
	if high_water and not shore_boots and ford(p): return true
	for line in _stones:
		for i in range(1,line.size()):
			if Geometry2D.get_closest_point_to_segment(p,line[i-1],line[i]).distance_squared_to(p)<550.0:
				return false
	return true

# Only the stepping stones from the centre island to the south-east bank
# disappear under the surge. The rooted northern walk remains a dry detour.
func ford(p:Vector2) -> bool:
	var line:PackedVector2Array=_stones[0]
	for i in range(1,line.size()):
		if Geometry2D.get_closest_point_to_segment(p,line[i-1],line[i]).distance_squared_to(p)<550.0:
			return true
	return false

func set_surge(raised:bool,boots:bool) -> bool:
	if raised==high_water and boots==shore_boots: return false
	high_water=raised
	shore_boots=boots
	_wet_cost=0.0
	return true

func _carve(grid:AStarGrid2D, poly:PackedVector2Array, solid:=false) -> void:
	var bounds := Rect2(poly[0],Vector2.ZERO)
	for v in poly: bounds = bounds.expand(v)
	for y in range(floori(bounds.position.y/CELL), ceili(bounds.end.y/CELL)+1):
		for x in range(floori(bounds.position.x/CELL), ceili(bounds.end.x/CELL)+1):
			var id := Vector2i(x,y)
			if grid.is_in_boundsv(id) and Geometry2D.is_point_in_polygon(Vector2(id)*CELL,poly):
				grid.set_point_solid(id,solid)

func _terrain(area:int) -> AStarGrid2D:
	if _grids.has(area): return _grids[area]
	var grid := AStarGrid2D.new()
	grid.region = Rect2i(0,0,320,180)
	grid.cell_size = Vector2.ONE * CELL
	grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	grid.default_compute_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	grid.default_estimate_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	grid.update()
	grid.fill_solid_region(grid.region,true)
	for shape in CLEARINGS[area]:
		_carve(grid,_points(shape))
	for lane in TRAILS[area]:
		for contour in Geometry2D.offset_polyline(_points(lane,1),lane[0]*SCALE.x,Geometry2D.JOIN_SQUARE,Geometry2D.END_SQUARE):
			_carve(grid,contour)
	for rock in BLOCKERS[area]:
		var oval := PackedVector2Array()
		for i in 14:
			oval.append((Vector2(rock[0],rock[1])+Vector2(rock[2],rock[3])*Vector2.from_angle(i*TAU/14))*SCALE)
		_carve(grid,oval,true)
	if area == 8:
		var bounds := Rect2(_brook[0],Vector2.ZERO)
		for p in _brook: bounds = bounds.expand(p)
		for y in range(floori(bounds.position.y/CELL),ceili(bounds.end.y/CELL)+1):
			for x in range(floori(bounds.position.x/CELL),ceili(bounds.end.x/CELL)+1):
				var id := Vector2i(x,y)
				if grid.is_point_solid(id): continue
				var p:=Vector2(id)*CELL
				if not swim(p): continue
				if ford(p): _ford_cells.append(id)
				elif wet(p): _wet_cells.append(id)
	_grids[area] = grid
	return grid

func _cell(p:Vector2) -> Vector2i:
	return Vector2i((p/CELL).round())

func open(area:int, p:Vector2) -> bool:
	if not TRAILS.has(area): return false
	var id := _cell(p)
	var grid := _terrain(area)
	return grid.is_in_boundsv(id) and not grid.is_point_solid(id)

func nearest(area:int, p:Vector2, limit:=96.0) -> Vector2:
	if open(area,p) or not TRAILS.has(area): return p
	var grid := _terrain(area)
	var cell := _cell(p)
	var r := ceili(limit/CELL)
	var winner := p
	var best := limit*limit
	for y in range(-r,r+1):
		for x in range(-r,r+1):
			var id := cell+Vector2i(x,y)
			if not grid.is_in_boundsv(id) or grid.is_point_solid(id): continue
			var v := Vector2(id)*CELL
			if p.distance_squared_to(v)<best:
				winner=v
				best=p.distance_squared_to(v)
	return winner

func route(area:int, a:Vector2, b:Vector2, otter:=false) -> PackedVector2Array:
	if not open(area,a) or not open(area,b): return PackedVector2Array()
	var grid := _terrain(area)
	# The dry stepping stones are faster until a young otter guides the party.
	# Normalize both traversal costs to at least one for the octile heuristic.
	if area == 8:
		var cost := 1.0 if otter else 1.0/.59
		if _wet_cost != cost:
			_wet_cost = cost
			grid.fill_weight_scale_region(grid.region,1.12 if otter else 1.0)
			for id in _wet_cells:
				grid.set_point_weight_scale(id,cost)
			if high_water and not shore_boots:
				for id in _ford_cells:
					grid.set_point_weight_scale(id,cost)
	return grid.get_point_path(_cell(a),_cell(b))

func draw(g, area:int, clock:float, view:Rect2) -> void:
	_scenery.draw(g,area,clock,view)

func front(g, area:int, clock:float, view:Rect2, actor:Vector2, escort:=Vector2.INF) -> void:
	_scenery.front(g,area,clock,view,actor,escort)

func cluster(g, p:Vector2, remaining:int, clock:float) -> void:
	_scenery.cluster(g,p,remaining,clock)

# Existing trail ends on dry ground, not gates. Directions are local to the
# mushroom clearing, independent of the camera zoom and the current weather.
enum Spur { NONE, LEAVE, EAST, WEST }
const DRY_BANKS := [Vector2(686,838),Vector2(770,610),Vector2(1468,657)]
const LOG_WEST := Vector2(351,642)
const LOG_EAST := Vector2(1318,301)

func spur_at(p:Vector2)->int:
	if spores(p):return Spur.LEAVE
	var local:=p/SCALE
	if local.x<745.:return Spur.EAST
	if local.x>1070. and local.y<500.:return Spur.WEST
	return Spur.NONE

func dry_walk(p:Vector2,choice:int)->PackedVector2Array:
	if choice==Spur.LEAVE:
		# Follow the same walkable cells as a ground click. Geometrically
		# nearest ground can be on the far side of a ravine.
		var best:=PackedVector2Array()
		var least:=INF
		for bank:Vector2 in DRY_BANKS:
			var candidate:=route(7,p,nearest(7,bank*SCALE))
			if candidate.is_empty():continue
			var length:=p.distance_to(candidate[0])
			for i in range(1,candidate.size()):
				length+=candidate[i-1].distance_to(candidate[i])
			if length<least:
				best=candidate
				least=length
		return best
	if choice!=Spur.EAST and choice!=Spur.WEST:return PackedVector2Array()
	var end:Vector2=LOG_EAST if choice==Spur.EAST else LOG_WEST
	var path:=route(7,p,nearest(7,end*SCALE))
	# Never promise a detour if the grid would take a shortcut in the haze.
	for point in path:
		if spores(point):return PackedVector2Array()
	return path
