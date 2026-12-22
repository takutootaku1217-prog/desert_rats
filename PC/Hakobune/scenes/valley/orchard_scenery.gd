extends RefCounted
## Source-space layers for the three forest floors. The UVs come from the
## expedition's own concept sheets. Terrain is stationary; mobile creatures,
## hanging fruit, foreground silhouettes and particle fields are independent.
const PAPER := Vector2(1672,941)
const SCALE := Vector2(2560,1440) / PAPER
const CENTER := Vector2(1280,720)
const FOG_WHITE := [Color.WHITE]
const FRUIT := [851,274,855,274,857,279,863,285,864,293,861,300,856,304,850,304,845,301,842,296,842,288,849,280]
const LEAF := [452,260,461,256,482,254,501,258,518,261,536,271,545,282,533,278,537,288,527,282,526,294,518,287,516,301,511,295,505,281,501,288,498,280,490,284,492,275,484,282,483,271,476,285,471,278,463,294,461,283,451,291,454,280,442,289,449,274,434,279,441,266]
const CAP := [1084,544,1098,523,1127,506,1164,487,1202,478,1239,476,1267,480,1312,499,1330,514,1334,530,1310,541,1261,557,1229,568,1191,560,1153,567,1110,560]
const TOADSTOOL := [1134,649,1137,635,1151,616,1167,604,1192,598,1208,598,1221,604,1229,614,1220,625,1206,633,1204,650,1211,667,1199,677,1189,662,1189,643,1178,640,1156,646,1147,650]
const CHERRY := [210,105,222,88,236,91,229,79,248,74,261,54,266,60,274,45,289,50,294,41,314,43,320,48,330,45,333,58,346,65,353,59,365,75,357,79,380,90,375,96,367,95,369,104,351,111,339,102,332,113,313,110,308,121,293,110,285,128,264,124,257,114,245,121,233,114,222,118]
const PETAL := [1477,431,1482,428,1494,432,1508,449,1508,461,1490,459,1480,446]
const STONE := [881,508,895,503,911,504,918,509,918,517,913,523,902,527,883,524,875,518]

# Each record borrows an unoccupied swatch of the same clearing to fill a
# floor tile. An opaque centre and a ring of alpha vertices soften its joins.
# Destination and UV rectangles both use centre, width, height.
const INLAYS := {
	6:[
		[328,303,66,50,1151,704,80,56],
		[879,187,68,51,730,717,91,55],
		[863,341,59,54,756,732,89,62,"c2d890"],
		[928,338,67,56,1087,692,86,66,"c4d792"],
		[691,607,161,78,766,732,191,101],
		[1315,571,80,65,1155,670,98,80],
		[827,851,115,65,763,714,135,75],
		[826,869,108,32,815,900,84,24],
		[831,848,67,31,820,908,54,23],
	],
	7:[
		[1294,195,88,95,405,771,95,84],
		[1164,266,91,61,442,751,98,61],
		[1452,279,142,96,401,775,130,92],
		[318,862,79,60,385,776,89,66],
		[320,876,76,31,308,911,49,34],
	],
	8:[
		[267,336,99,75,439,726,126,76],
		[318,345,46,46,407,629,59,48],
		[355,411,114,80,463,731,125,76],
		[309,430,55,45,373,629,68,56],
		[646,235,78,38,1160,567,66,29,"a4ebd5"],
		[660,563,105,62,462,728,104,73],
		# Restore shallows along the edge of the grass under the mobile
		# wader, using a clear strip of water from the same inlet.
		[700,590,83,36,726,601,67,17],
		[795,582,86,48,1165,562,82,43],
		[822,591,70,32,874,567,68,34],
		[1238,560,111,40,865,577,65,47,"c4eed8"],
		[1180,566,25,14,1144,576,33,15],
		[1280,564,36,32,1171,563,34,28],
		[1222,641,89,41,423,627,86,41],
		[792,876,80,58,456,725,85,65],
		[785,885,54,43,792,919,49,24],
	],
}
# Region boundaries follow the contour of the shelf, fallen timber or pool.
const BANKS := {
	6:[[0,166,224,234,388,246,578,173,810,126,1035,129,1306,167,1582,200,1672,162],
		[0,442,209,456,368,401,493,425,782,462,1011,491,1193,491,1550,401,1672,444],
		[0,678,205,760,614,818,825,867,1316,786,1607,651,1672,640]],
	7:[[0,168,244,215,408,141,784,110,1012,185,1226,92,1548,45,1672,68],
		[0,462,296,556,477,527,719,456,1066,341,1225,292,1496,386,1672,301],
		[0,595,316,671,574,698,765,779,999,808,1240,751,1568,634,1672,504]],
	8:[[0,164,388,166,677,238,942,153,1270,187,1561,294,1672,220],
		[0,456,344,523,567,385,801,248,933,271,1005,283,1164,220,1452,382,1672,341],
		[0,569,328,599,604,588,864,678,1133,687,1384,702,1672,544]],
}
const MIST_LIGHTS := [
	Vector2(260,385),Vector2(415,466),Vector2(526,252),Vector2(593,337),Vector2(665,383),
	Vector2(815,149),Vector2(981,571),Vector2(1217,546),Vector2(1326,592),
	Vector2(799,768),Vector2(1156,850),Vector2(1110,62),
]
const FALLS := {
	7:[[486,394,21,10],[575,434,29,12],[1418,513,78,24],[903,811,27,12]],
	8:[[1239,143,74,34],[875,174,73,21],[1452,237,54,21],[1431,320,42,30],[994,321,59,14]],
}

var _textures := {}
var _strips := {}
var _floor := {}
var _halo := GradientTexture2D.new()

func _init() -> void:
	var light := Gradient.new()
	light.offsets = PackedFloat32Array([0,0.23,0.61,1.0])
	light.colors = PackedColorArray([Color.WHITE,Color(1,1,1,.67),Color(1,1,1,.17),Color(1,1,1,0)])
	_halo.gradient = light
	_halo.width = 96
	_halo.height = 96
	_halo.fill = GradientTexture2D.FILL_RADIAL
	_halo.fill_from = Vector2(.5,.5)
	_halo.fill_to = Vector2(1,.5)

func _atlas(area:int) -> Texture2D:
	if not _textures.has(area):
		_textures[area] = load("res://scenes/valley/art/forest/0%d.png"%area)
	return _textures[area]

func _points(data:Array) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in range(0,data.size(),2):
		out.append(Vector2(data[i],data[i+1]))
	return out

func _prepare(area:int) -> void:
	if _floor.has(area): return
	var top := PackedVector2Array([Vector2.ZERO,Vector2(PAPER.x,0)])
	var bands := []
	for seam in BANKS[area]+[[0,941,1672,941]]:
		var edge := _points(seam)
		var reverse := edge.duplicate()
		reverse.reverse()
		var contour := top+reverse
		var uv := PackedVector2Array()
		for point in contour: uv.append(point/PAPER)
		bands.append([contour,uv])
		top = edge
	_strips[area] = bands
	var vertices := PackedVector2Array()
	var uvs := PackedVector2Array()
	var colors := PackedColorArray()
	var indices := PackedInt32Array()
	for tile in INLAYS[area]:
		var color := Color(tile[8]) if tile.size()>8 else Color.WHITE
		var origin := Vector2(tile[0],tile[1])
		var src := Vector2(tile[4],tile[5])
		var kind := Vector2(tile[2],tile[3])
		var size_uv := Vector2(tile[6],tile[7])
		for y in 4:
			for x in 4:
				var pos := Vector2(x-1.5,y-1.5).clamp(Vector2(-.5,-.5),Vector2(.5,.5))
				var edge := Vector2(-1 if x==0 else (1 if x==3 else 0),-1 if y==0 else (1 if y==3 else 0))
				var pad := edge * 11
				var idx := vertices.size()
				vertices.append(origin+pos*kind+pad)
				uvs.append((src+pos*size_uv+pad)/PAPER)
				colors.append(color if edge==Vector2.ZERO else Color(color,0))
				if x>0 and y>0:
					indices.append_array(PackedInt32Array([idx-5,idx-4,idx,idx,idx-1,idx-5]))
	var mesh := ArrayMesh.new()
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_INDEX] = indices
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	_floor[area] = mesh

func _stamp(g,area:int,shape:Array,source:Vector2,at:Vector2,size:Vector2,angle:=0.0,tint:=Color.WHITE) -> void:
	var points := PackedVector2Array()
	var tex := PackedVector2Array()
	for i in range(0,shape.size(),2):
		var p := Vector2(shape[i],shape[i+1])
		tex.append(p/PAPER)
		points.append(at+((p-source)*size).rotated(angle))
	g.draw_polygon(points,PackedColorArray([tint]),tex,_atlas(area))

func _glow(g,p:Vector2,radius:float,color:Color) -> void:
	var span := Vector2.ONE*radius
	g.draw_texture_rect(_halo,Rect2(p-span,2*span),false,color)

func _spark(g,p:Vector2,size:float,color:Color) -> void:
	g.draw_line(p-Vector2(size,0),p+Vector2(size,0),color,1.3)
	g.draw_line(p-Vector2(0,size*1.4),p+Vector2(0,size*1.4),color,1.3)
	g.draw_rect(Rect2(p-Vector2.ONE*1.5,Vector2(3,3)),Color.WHITE)

func cluster(g, p:Vector2, remaining:int, clock:float) -> void:
	g.draw_set_transform(p,0,Vector2(1,.33))
	g.draw_circle(Vector2.ZERO,34,Color("24332580"))
	g.draw_set_transform(p,0)
	var sway:=sin(1.6*clock+p.x*.09)*1.5
	var stem:=Vector2(sway,-50)
	for side in [-1,1]:
		var branch:=PackedVector2Array([Vector2(-7*side,1),Vector2(5*side,-10),Vector2(-3*side,-31),stem+Vector2(14*side,0)])
		g.draw_polyline(branch,Color("40272a"),8.0)
		g.draw_polyline(branch,Color("956031"),5.0)
		g.draw_polyline(branch,Color("eec462"),1.4)
		_stamp(g,6,LEAF,Vector2(485,269),Vector2(11*side,-4),Vector2(.46*side,.43),-.31*side)
	for i in 3:
		var fruit := Vector2([-25,25,0][i]+sway,-28 if i<2 else -18)
		g.draw_line(stem+Vector2(fruit.x*.64,0),fruit-Vector2(0,7),Color("5a3c18"),3)
		if i>=remaining: continue
		_glow(g,fruit,28,Color(1,.81,.11,.54))
		_stamp(g,6,FRUIT,Vector2(853,289),fruit,Vector2(1.22,1.08),.13*(i-1))
		var shine := sin(clock*2.4+p.x+i*2.09)
		if shine>.15: _spark(g,fruit-Vector2(4,3),2+shine*4,Color(1,.99,.85,shine))
	_stamp(g,6,LEAF,Vector2(488,279),stem,Vector2(1.08,1.08),sway*.026)
	_stamp(g,6,LEAF,Vector2(488,279),stem-Vector2(0,8),Vector2(-.71,.81),sway*.046,Color("d5ffb7"))
	if remaining>0:
		for i in 3:
			var t:=fposmod(clock*.54+p.x+i/3.0,1.0)
			var star:=Vector2(38*sin(clock*.93+i*2+p.y),-17-58*t)
			if t>.17 and t<.83:
				_spark(g,star,2.2+3.7*sin(PI*t),Color(1,.98,.6,sin(PI*t)))
	g.draw_set_transform(Vector2.ZERO)

# Independently occluding foreground silhouettes. The feet behind an arch
# can still be followed through the semi-transparent overhanging branches.
const CUTS := {
	6:[
		[686,369,706,347,719,330,747,324,764,335,772,354,764,366,740,373,715,374],
		[830,677,858,649,879,641,888,621,910,612,939,619,953,631,963,651,982,664,961,680,922,688,871,682],
		[453,800,469,779,483,765,515,756,537,760,553,773,563,799,535,811,504,817,467,811],
		[1242,709,1262,684,1287,676,1319,671,1334,684,1337,701,1321,715,1289,725],
		[1361,687,1365,655,1392,634,1389,626,1415,611,1426,600,1451,603,1467,599,1486,610,1493,620,1512,618,1523,635,1511,645,1532,666,1515,670,1509,679,1487,679,1476,699,1451,684,1430,682,1414,699,1397,692,1384,700],
		[952,430,976,387,1013,360,1063,335,1117,325,1187,353,1256,386,1303,448,1355,500,1275,502,1242,439,1204,416,1172,411,1169,421,1139,409,1117,398,1093,401,1080,390,1046,411,1020,455,1023,495,969,478],
	],
	7:[
		[417,708,429,683,452,667,479,661,493,668,509,702,499,715,479,718,446,720],
		[251,769,259,755,274,744,297,747,310,767,310,778,276,785],
		[726,749,747,729,773,717,806,721,835,739,838,749,812,760,795,763,752,758],
		[1077,828,1097,809,1120,802,1163,804,1198,830,1207,853,1198,858,1150,849,1109,847],
		[1357,680,1374,637,1404,628,1436,637,1451,661,1437,680],
		CAP,
	],
	8:[
		[440,374,465,336,513,328,526,307,573,308,601,344,599,367,554,365,533,376,465,391],
		[531,668,536,639,549,630,569,628,590,648,583,668,565,678],
		[734,722,746,692,775,678,824,674,842,661,863,674,882,707,862,729,816,731,783,740],
		[991,727,992,701,1041,682,1070,696,1084,716,1076,726],
		[1266,517,1282,493,1297,472,1312,478,1322,455,1335,473,1349,462,1353,487,1369,489,1367,512,1331,525,1306,528],
		[1314,654,1370,626,1405,613,1406,587,1423,596,1444,577,1458,596,1475,591,1470,615,1483,624,1491,622,1502,635,1523,642,1511,657,1452,668,1410,650,1388,645,1363,661],
	],
}
const BLOOMS := [1006,604,1018,599,1022,591,1031,598,1040,585,1045,591,1051,596,1056,587,1069,586,1073,592,1087,593,1095,605,1084,605,1082,610,1061,608,1052,612,1038,608,1028,610,1016,610]
const REED := [643,631,644,622,640,613,637,615,636,611,640,608,645,611,648,621,650,612,645,606,647,600,651,598,650,604,655,615,656,602,659,598,663,602,660,603,660,620,666,615,670,607,673,608,666,617,667,625,670,619,674,617,677,621,672,623,671,629,673,635,668,638,654,634]
const LILY := [1438,629,1413,623,1407,610,1420,610,1418,593,1433,599,1443,580,1455,599,1470,594,1468,610,1483,611,1469,629,1454,634]
const VINE := [452,258,474,256,496,256,512,267,509,273,505,283,503,276,495,284,492,276,484,282,483,273,478,280,474,276,464,289,459,277,449,290,454,278,444,282]

func _edge_alpha(bounds:Rect2,foot:Vector2) -> float:
	# Paper coordinates, independent of the view scale. Blend before a
	# sprite reaches the cutout, including the top of the hood and a tool.
	var center:=foot-Vector2(0,18)
	var nearest:=center.clamp(bounds.position,bounds.end)
	return lerpf(.095,1.0,smoothstep(23.0,39.0,center.distance_to(nearest)))

func _overhangs(g,area:int,window:Rect2,feet:Vector2,escort:Vector2) -> void:
	for shape in CUTS[area]:
		var path:=_points(shape)
		var bounds:=Rect2(path[0],Vector2.ZERO)
		for p in path: bounds=bounds.expand(p)
		if not bounds.intersects(window): continue
		# If the traveller stands south of the foreground edge, leave the
		# original surface under their feet.
		if feet.y>=bounds.end.y-5: continue
		# These stamps repeat the underlying backdrop. Feather only the
		# foreground pass, so flowers, roots and lotus leaves stay on the
		# ground while a face, feet or an escort remain legible behind them.
		var fade:=_edge_alpha(bounds,feet)
		if escort.is_finite():
			fade=minf(fade,_edge_alpha(bounds,escort))
		_stamp(g,area,shape,Vector2.ZERO,Vector2.ZERO,Vector2.ONE,0,Color(1,1,1,fade))

func _rungs(g,start:Vector2,finish:Vector2,count:int) -> void:
	var offset := (finish-start).normalized()
	var width := Vector2(-offset.y,offset.x*.67)
	for side in [-1,1]:
		g.draw_line(start+13*side*width,finish+13*side*width,Color("39231b"),3.2)
		g.draw_line(start+13*side*width,finish+13*side*width,Color("e8bd65"),1.8)
	for i in count:
		var rung := start.lerp(finish,float(i)/(count-1))
		var a:=rung-width*(16+i%3)
		var b:=rung+width*(16+(i+2)%3)
		g.draw_line(a+Vector2.DOWN,b+Vector2.DOWN,Color("372023"),7)
		g.draw_line(a,b,Color("ae6334"),5)
		g.draw_line(a-Vector2.DOWN,b-Vector2.DOWN,Color("ffd079"),2)
		for side in [-1,1]:
			var knot:Vector2=rung+13*side*width
			g.draw_circle(knot,2.3,Color("684a2a"))
			g.draw_circle(knot-Vector2.DOWN,1.3,Color("ffea98"))

func _terraces(g,clock:float,window:Rect2) -> void:
	# Woven holds mark the two routes where the path crosses a vertical root.
	if window.has_point(Vector2(569,227)): _rungs(g,Vector2(526,272),Vector2(609,180),11)
	if window.has_point(Vector2(1393,282)): _rungs(g,Vector2(1408,337),Vector2(1386,239),10)
	for d in [[777,849,.84],[879,856,.95],[878,189,.9],[907,352,.69],[942,367,.82],[323,315,.74]]:
		var p:=Vector2(d[0],d[1])
		if window.has_point(p):
			_stamp(g,6,BLOOMS,Vector2(1051,602),p,Vector2.ONE*d[2],sin(clock*1.65+p.x)*.04)
	# Put shaded shrubs, not exposed cut squares, behind the harvest.
	for i in 4:
		var p:=Vector2(848+i*30,315+sin(2.5*i)*5.0)
		if window.has_point(p):
			_stamp(g,6,VINE,Vector2(479,275),p,Vector2(.89,.77),sin(clock+i)*.07,Color("7bc076"))
	for loc in [Vector2(594,32),Vector2(1247,36),Vector2(262,77)]:
		if not window.has_point(loc): continue
		for i in 4:
			var anchor:Vector2=loc+Vector2(28*i,0)
			var tail:Vector2=anchor+Vector2(84+10*sin(clock*.3+loc.x+i),201+40*sin(clock*.5+i))
			var c:=Color(1,.91,.51,.12+.07*sin(clock*.63+i*2+loc.x))
			g.draw_polygon([anchor,anchor+Vector2(10+i*4,0),tail+Vector2(42,0),tail-Vector2(27,0)],[c,c,Color(c,0),Color(c,0)])
func _mycelium(g,clock:float,window:Rect2) -> void:
	for p in MIST_LIGHTS:
		if not window.has_point(p): continue
		var wave:=.5+.5*sin(clock*1.78+p.x)
		var r:=120.0 if p.x==593 or p.x==1217 else 55.0
		_glow(g,p,r*.99,Color(.19,.97,.99,.13+.19*wave))
		_glow(g,p-Vector2(0,r*.42),r*.73,Color(.61,.28,1,.13+.15*wave))
		for i in 7:
			var t:=fposmod(clock*(.21+.02*(i%3))+p.x*.1+i*.41,1.0)
			var pos:Vector2=p+Vector2(sin(i*6.83+p.x)*r*.45+sin(clock+i*2)*9,-t*r*1.4)
			var hue:=Color(.5,.99,1,sin(PI*t)) if i%3 else Color(1,.97,.63,sin(PI*t))
			g.draw_rect(Rect2(pos.round(),Vector2.ONE*(1.4+i%2)),hue)
			if i==3: _glow(g,pos,8,Color(hue,hue.a*.55))
	for d in [[489,495,.12],[683,529,.17],[909,455,.11],[1117,390,.14],[991,649,.25],[1391,648,.24]]:
		var p:=Vector2(d[0],d[1])
		if not window.has_point(p): continue
		var lean:=sin(clock*1.3+d[0])*.09
		_stamp(g,7,TOADSTOOL,Vector2(1199,668),p,Vector2.ONE*d[2]*2.3,lean)
		_glow(g,p-Vector2(0,d[2]*91),d[2]*128,Color(.28,.92,1,.34))

func _springs(g,clock:float,window:Rect2) -> void:
	for pos in [Vector2(766,852),Vector2(818,856),Vector2(751,884),Vector2(836,881),Vector2(328,367),Vector2(1177,646),Vector2(1244,661)]:
		if window.has_point(pos):
			_stamp(g,6,BLOOMS,Vector2(1051,602),pos,Vector2(.66,.77),.16*sin(clock*.5+pos.x))
	for v in [[716,608,.86],[679,543,.71],[1265,636,.58],[1371,657,.8],[568,219,.74]]:
		var p:=Vector2(v[0],v[1])
		if window.has_point(p):
			_stamp(g,8,REED,Vector2(653,635),p,Vector2.ONE*v[2],.09*sin(clock*1.65+p.x))
	for p in [Vector2(623,249),Vector2(827,567),Vector2(1302,587)]:
		if not window.has_point(p): continue
		_stamp(g,8,LILY,Vector2(1444,629),p+Vector2(0,1.5*sin(clock*1.4+p.x)),Vector2(.39,.39),-.03)
	# A string of rocks marks the start of the crossing under the root.
	for i in 5:
		var p:=Vector2(705+38*i,554-i*7+5*sin(i*.95))
		if window.has_point(p):
			g.draw_circle(p+Vector2(0,5),10,Color("0b493e69"))
			_stamp(g,8,STONE,Vector2(894,514),p,Vector2(.83,.84),sin(i*1.3)*.12)
	for v in [[653,226,52,22],[1179,224,90,20],[818,571,78,26],[1202,576,128,24],[1100,480,160,18],[1297,744,91,46],[1322,401,191,12]]:
		var p:=Vector2(v[0],v[1])
		if not window.has_point(p): continue
		for i in 20:
			var t:=fposmod(clock*.54+i*.27+p.x,1.)
			var x:float=p.x+sin(p.y+i*11)*v[2]+t*7
			var y:float=p.y+cos(i*4.39)*v[3]+t*3
			var alpha:=sin(t*PI)*.8
			g.draw_line(Vector2(x-3,y),Vector2(x+alpha*(7+i%4),y),Color(.87,1,1,alpha),1.4)
			if i%9==0 and alpha>.43:
				_spark(g,Vector2(x,y),3*alpha,Color(.86,1,1,alpha))
	for i in 27:
		var t:=fposmod(clock*.05+i*.1351,1.0)
		var p:=Vector2(395+1069*sin(2.13*i)+58*sin(clock*.72+i),25+t*770)
		if not window.has_point(p): continue
		var ratio:=.16+.1*absf(sin(clock*.9+i))
		_stamp(g,8,PETAL,Vector2(1495,445),p,Vector2(ratio,.15),clock*.83+i*.6,Color(1,1,1,sin(PI*t)))

func _cascades(g,area:int,clock:float,window:Rect2) -> void:
	for fall in FALLS[area]:
		var source:=Vector2(fall[0],fall[1])
		if not window.has_point(source): continue
		var span:float=fall[3]
		var height:float=fall[2]
		for i in 14:
			var t:=fposmod(clock*(1.7+.12*(i%4))+i*.137,1.0)
			var x:=sin(2.42*i)*span*.45
			var p:=source+Vector2(x,t*height)
			var alpha:=sin(t*PI)*(.54+.3*cos(i*3.61))
			g.draw_line(p,p+Vector2(.7,t*7.6),Color(.86,1,.99,alpha),1.3+i%2)
			var foam:=source+Vector2(x*(1.0+t),height+4.0*cos(i*4.79+t*2.7)-7*sin(t*PI))
			g.draw_circle(foam,1.1+i%3,Color(.8,1,1,alpha))
		_glow(g,source+Vector2(0,height),span*1.9,Color(.65,.95,1,.26+.13*sin(clock*4.2)))
		for i in 3:
			var t:=fposmod(clock*.69+i/3.,1.0)
			var wave:=PackedVector2Array()
			for k in 15:
				var v:=Vector2.from_angle(k*.21)
				wave.append(source+Vector2(0,height)+Vector2(1,.24)*v*span*(.33+t))
			g.draw_polyline(wave,Color(.82,1,1,.78*(1.0-t)),1.4)

func _canopy(g,area:int,clock:float,view:Rect2) -> void:
	var drift:=(CENTER-view.get_center())*Vector2(.033,.046)
	var window:=Rect2(view.position/SCALE,view.size/SCALE).grow(165.0)
	for v in [[109,12,1.66],[270,4,1.05],[489,2,1.02],[1363,8,1.25],[1513,3,1.73],[1633,29,1.31]]:
		var anchor:=Vector2(v[0],v[1])+drift
		if not window.has_point(anchor): continue
		var lean:=sin(clock*.9+v[0])*.048
		var tint:=Color("7dba70") if area!=7 else Color("567d93")
		_stamp(g,6,LEAF,Vector2(485,268),anchor+Vector2(3,5),Vector2(v[2],1.92),lean,Color(.06,.15,.15,.39))
		_stamp(g,6,LEAF,Vector2(485,268),anchor,Vector2(v[2],1.92),lean,tint)
	for v in [[22,838,1.49],[321,927,.95],[693,944,.88],[1130,942,.8],[1562,920,1.47],[1661,859,1.65]]:
		var anchor:=Vector2(v[0],v[1])+drift*1.5
		if not window.has_point(anchor): continue
		var sway:=.09*sin(.84*clock+v[0])
		if area==8 and v[0] in [22,1562]:
			_stamp(g,8,CHERRY,Vector2(300,89),anchor,Vector2.ONE*v[2],sway,Color("d5bdc3"))
		else:
			_stamp(g,6,LEAF,Vector2(485,268),anchor,Vector2(v[2],-1.37*v[2]),sway,Color("84af89"))

func draw(g, area:int, clock:float, view:Rect2) -> void:
	_prepare(area)
	var texture := _atlas(area)
	var window:=Rect2(view.position/SCALE,view.size/SCALE).grow(105)
	g.draw_set_transform(Vector2.ZERO,0,SCALE)
	for band in _strips[area]:
		g.draw_polygon(band[0],FOG_WHITE,band[1],texture)
	g.draw_mesh(_floor[area],texture)
	match area:
		6: _terraces(g,clock,window)
		7: _mycelium(g,clock,window)
		8: _springs(g,clock,window)
	if area!=6: _cascades(g,area,clock,window)
	g.draw_set_transform(Vector2.ZERO)

func front(g, area:int, clock:float, view:Rect2, actor:Vector2, escort:=Vector2.INF) -> void:
	var window:=Rect2(view.position/SCALE,view.size/SCALE)
	g.draw_set_transform(Vector2.ZERO,0,SCALE)
	_overhangs(g,area,window,actor/SCALE,escort/SCALE)
	_canopy(g,area,clock,view)
	for i in 72:
		var p:=Vector2(49+(i*173)%1580,70+(i*131)%782)
		if not window.grow(25).has_point(p): continue
		var glow:=sin(clock*(1.4+.17*(i%4))+p.y)
		if glow<.16: continue
		p+=Vector2(15*sin(clock*.44+i),18*cos(clock*.68+i))
		var tint:=Color(1,.96,.56,glow) if area!=7 else Color(.52,.98,1,glow)
		g.draw_rect(Rect2(p.round(),Vector2.ONE*(1.4+i%2)),tint)
		if i%3==0: _glow(g,p,9,Color(tint,glow*.5))
	g.draw_set_transform(Vector2.ZERO)
