extends Node2D
## Side-on landscape. A signed sample of WorldTrip locates the unique landmarks.
## The odometer drives the nearer, repeating shoulder and the independently
## moving flower bank. Neither draw nor animation owns travel, fuel or clocks.
const HORIZON := preload("res://assets/vista/horizon.webp")
const IVORY := preload("res://assets/vista/ivory.webp")
const TOWNS := preload("res://assets/vista/landmarks.webp")
const MEADOW := preload("res://assets/vista/flats.png")
const ROAD := preload("res://assets/vista/cutting.png")
const VERGE := preload("res://assets/vista/verge.png")
const PENNANT := preload("res://assets/vista/stag.png")
const LIFE := preload("res://assets/vista/passers.png")
const WATER := preload("res://assets/vista/oxbow.png")
const GROVE := preload("res://assets/vista/copsegrove.png")
const SHOULDER := preload("res://scripts/vista/shoulder.gd")
const WHEEL := preload("res://assets/canal/mill.png")
const CRANE := preload("res://assets/vista/greenway.png")
const COACH := preload("res://scripts/hull/coach.gd")

# One dot at the normal outer camera. World coordinates follow the suspension,
# not the screen: a room zoom magnifies the same stretch of countryside.
const UNIT := 2.25
const TRACK_RATE := 3.0 / UNIT
const CONTACT := 562.0
const EYE := 440.0
const SKY_WIDTH := 2072.0
const SKY_TOP := -52.0
const SKY_HEIGHT := 590.0
# Opposite edges of the atlas match across a 5-texel bleed. Repeat in
# the same orientation to keep the skyline asymmetric after several trips.
const SKY_BLEED := 5.0/1902.0
const BLEND_WIDTH := 5.0
# Source snippets of open sky to cover the five baked-in gulls. Actual
# birds flap and travel independently of the clouds, including when parked.
const CLEAR_SKY := [
	Rect2(622,101,27,14),Rect2(576,108,35,17),Rect2(1779,86,39,21),
	Rect2(1789,103,28,14),Rect2(1730,116,35,16)]
const STILL_WINGS := [
	Vector2(649,95),Vector2(680,107),Vector2(1737,85),
	Vector2(1709,103),Vector2(1670,116)]
const MILL := Rect2(0,144,512,336)
const MILL_MASK := [Rect2(151,81,122,16),Rect2(151,97,87,8),Rect2(151,105,71,9),
	Rect2(151,114,65,12),Rect2(151,126,57,23),Rect2(151,149,53,59),
	Rect2(151,208,57,18),Rect2(151,226,62,14),Rect2(151,240,67,36),
	Rect2(266,204,68,77),Rect2(275,180,52,24),Rect2(311,134,33,46)]
const RIVULETS := 21
const OAK := Rect2(513,26,510,454)
const WORKS := Rect2(1024,61,512,411)
const POST := Rect2(0,658,512,310)
const ARCHES := Rect2(512,609,512,360)
const FUEL := Rect2(1024,571,512,396)
const BLUE_OAK := Rect2(0,309,286,270)
const COPPER := Rect2(493,309,273,270)
const ELM := Rect2(292,309,199,270)
const STONES := Rect2(790,410,201,94)
const GNEISS := Rect2(804,519,134,56)
const CROOKED := Rect2(17,613,293,244)
const POPLARS := Rect2(367,632,177,220)
const BLOSSOM := Rect2(589,616,248,237)
const EDGES := WorldMapDB.FIRST_REGION_A_ROADS
const LOOP := ["ab","bc","cd","da"]
const STOP := {"a_start":"ab","b_forest":"bc","c_quarry":"bc","d_yard":"da","next_greenway":"dn"}
var view := Rect2(0,0,1280,720)
var wind := 0.0
var wheel := 0.0
var edge := ""
var forward := 1
var graded := false
var here := 0.0
var route_at := 0.0
var ab := 1600.0
var bc := 1600.0
var cd := 1600.0
var da := 1600.0
var ring := 6400.0
var span := 1600.0
var foe := Vector2.INF
var _streams := PackedVector2Array()
var _glints := PackedVector2Array()

func _init() -> void:
	_streams.resize(RIVULETS*2)
	_glints.resize(RIVULETS*2)
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	scale = Vector2.ONE * UNIT
	position = Vector2(COACH.FOOTPRINT.get_center().x - EYE * UNIT,
			TravelLanePresentation.TRAVEL_GROUND_Y - CONTACT * UNIT)

func refresh(game,seconds:float,odometer:float) -> void:
	wind = seconds
	wheel = odometer * TRACK_RATE
	var w = game.world
	# During recall the order can still be cancelled. Do not turn the
	# scenery around until start_leg() commits to the new direction.
	var on_edge:bool = EDGES.has(w.road) and w.phase not in ["stopped","departing"]
	if on_edge:
		edge = w.road
	elif not EDGES.has(edge) or w.region not in EDGES[edge]:
		edge = STOP.get(w.region,"ab")
	ab = WorldMapDB.road_length("ab", w.map_profile, w.region_state) * TRACK_RATE
	bc = WorldMapDB.road_length("bc", w.map_profile, w.region_state) * TRACK_RATE
	cd = WorldMapDB.road_length("cd", w.map_profile, w.region_state) * TRACK_RATE
	da = WorldMapDB.road_length("da", w.map_profile, w.region_state) * TRACK_RATE
	span = WorldMapDB.road_length(edge, w.map_profile, w.region_state) * TRACK_RATE
	graded = WorldMapDB.road_is_graded("ab", w.map_profile, w.region_state)
	forward = w.direction
	if on_edge:
		here = clampf(w.progress * TRACK_RATE, 0.0, span)
	else:
		# 'departing' still holds the previous leg's progress until the crew
		# finishes its return. Project the origin, not that stale coordinate.
		here = 0.0 if w.region == EDGES[edge][0] else span
	# One continuous ring avoids changing scenery at a junction. It also
	# reconstructs the view of a stopped save whose old 'road' is empty.
	ring = ab+bc+cd+da
	route_at = here
	match edge:
		"bc": here += ab
		"cd": here += ab+bc
		"da": here += ab+bc+cd
		"bd":
			# The short diagonal bypasses the blue flag. Compress only the
			# distant arc, with unit velocity where each approach rejoins it.
			here += ab + (bc+cd-span)*smoothstep(0,span,route_at)
		"dn": here += ab+bc+cd
	queue_redraw()

func _gap(mile:float) -> float:
	return fposmod(mile-here+ring*.5,ring)-ring*.5

func _x(mile:float,rate:float) -> float:
	return roundf(EYE + forward * _gap(mile) * rate)

func _ground(mile:float) -> float:
	# The lay-bys and road surface keep physical distance on the shortcut.
	if edge!="bd":return _x(mile,1)
	var gap := mile-ab-route_at if mile < ab+bc else mile-ab-bc-cd+span-route_at
	return roundf(EYE + forward*gap)

func _on(x:float,r:float) -> bool:
	return x+r > view.position.x and x-r < view.end.x

func _strip(sheet:Texture2D,rate:float,y:float,tint:=Color.WHITE) -> void:
	if y>view.end.y or y+sheet.get_height()<view.position.y:return
	var width:float = sheet.get_width()
	var x := floorf(view.position.x) - fposmod(roundf(wheel*rate) + floorf(view.position.x),width)
	while x < view.end.x:
		draw_texture(sheet,Vector2(x,y),tint)
		x += width

# The three sky strips have different speeds. Cross-fade only across two
# narrow atmospheric bands without resizing or recreating textures per frame.
func _band(x:float,a:float,b:float,top:float) -> void:
	var y1 := roundf(SKY_TOP + a * SKY_HEIGHT)
	var y2 := roundf(SKY_TOP + b * SKY_HEIGHT)
	var clear := Color(1,1,1,top)
	draw_primitive(PackedVector2Array([Vector2(x,y1),Vector2(x+SKY_WIDTH,y1),Vector2(x+SKY_WIDTH,y2),Vector2(x,y2)]),
		PackedColorArray([clear,clear,Color.WHITE,Color.WHITE]),
		PackedVector2Array([Vector2(SKY_BLEED,a),Vector2(1,a),Vector2(1,b),Vector2(SKY_BLEED,b)]),HORIZON)
	if a>=.55 and x>view.position.x and x<view.end.x+BLEND_WIDTH:
		# The sunlit hill band has a larger contrast step than the clouds.
		# Use its five bleed texels for a narrow feather at the visible join.
		var p:=x-BLEND_WIDTH
		var alpha:=Color(1,1,1,0)
		draw_primitive(PackedVector2Array([Vector2(p,y1),Vector2(x,y1),Vector2(x,y2),Vector2(p,y2)]),
			PackedColorArray([alpha,clear,Color.WHITE,alpha]),
			PackedVector2Array([Vector2(0,a),Vector2(SKY_BLEED,a),Vector2(SKY_BLEED,b),Vector2(0,b)]),HORIZON)

func _clear_sky(x:float) -> void:
	var size:=Vector2(SKY_WIDTH/1897.,SKY_HEIGHT/827.)
	for j in CLEAR_SKY.size():
		var corner:Vector2=Vector2(x,SKY_TOP)+(STILL_WINGS[j]-Vector2(5,0))*size
		if not _on(corner.x,46):continue
		var dst:=Rect2(corner.round(),(CLEAR_SKY[j].size*size).round())
		draw_texture_rect_region(HORIZON,dst,CLEAR_SKY[j])

func _sky_layer(offset:float,a:float,b:float,c:float) -> void:
	if SKY_TOP + a*SKY_HEIGHT>view.end.y+1 or SKY_TOP + c*SKY_HEIGHT<view.position.y-1:return
	var start := floori((view.position.x+offset) / SKY_WIDTH)
	for i in range(start,ceili((view.end.x+offset+BLEND_WIDTH)/SKY_WIDTH)):
		var x := i * SKY_WIDTH-offset
		if b > a:_band(x,a,b,0.0)
		_band(x,b,c,1.0)
		if a==0 and view.position.y<52:_clear_sky(x)

func _sky() -> void:
	# Opaque horizon from SKY_TOP down through the grass. Only expose
	# the overscan colour above the sky at the widest zoom levels.
	if view.position.y<SKY_TOP+2:
		draw_rect(Rect2(view.position,Vector2(view.size.x,SKY_TOP+2-view.position.y)),Color("078ef8"))
	_sky_layer(roundf(22 + wheel*.036 + wind*2.3),0,0,.365)
	_sky_layer(roundf(1 + wheel*.093),.309,.358,.643)
	_sky_layer(roundf(98 + wheel*.18),.559,.634,1.0)

func _birds() -> void:
	if view.position.y>164:return
	# Camera motion must never move the flock. Wrap well outside either edge.
	var first := 1470.0 - fposmod(wind * 23.0 + wheel*.09,2480.0)
	for i in 5:
		var x := roundf(first + i*45 + sin(i)*8.0)
		var y := roundf(112 + absf(2-i)*12 + sin(wind*1.1+i*.54)*4)
		if not _on(x,16): continue
		var fr := posmod(floori(wind*7.0)+i*3,8)
		var size := 0.8 if i==2 else 0.58
		draw_texture_rect_region(LIFE,Rect2(x,y,32*size,22*size),Rect2(fr*64+14,62,32,22))

func _landmark(area:Rect2,x:float,y:float,width:float,tint:=Color.WHITE) -> void:
	if not _on(x,width*.5) or y<view.position.y:return
	var high := roundf(area.size.y * width/area.size.x)
	if y-high>view.end.y:return
	draw_texture_rect_region(TOWNS,Rect2(roundf(x-width*.5),roundf(y-high),width,high),area,tint)

func _tree(x:float,y:float,w:float,tint:=Color.WHITE) -> void:
	_landmark(OAK,x,y,w,tint)

func _shrub(area:Rect2,mile:float,ground:float,width:float,rate:float) -> void:
	var x := _x(mile,rate)
	if not _on(x,width*.5):return
	var high := roundf(area.size.y * width/area.size.x)
	draw_texture_rect_region(GROVE,Rect2(roundf(x-width*.5),ground-high,width,high),area)

func _river(x:float,y:float,size:float) -> void:
	if not _on(x,710*size) or y-54*size>view.end.y or y+38*size<view.position.y:return
	draw_texture_rect(WATER,Rect2(x-696*size,y-54*size,1392*size,92*size),false)
	for i in 24:
		var offset := posmod(i*137,930) - 465
		var f := sin(wind*3.1+i*2.17)
		if f<0.1: continue
		var y1 := y + (posmod(i*13,14)-10)*size
		draw_rect(Rect2(roundf(x+offset*size+f*7),roundf(y1),floorf(4+f*8),1), Color(1,1,.92,f*.82))

func _town(mile:float,far:float) -> void:
	# The old greenway climbs above the river instead of heading home.
	var mill := _x(mile,.51)+roundf(forward*111*far)
	var size := 1.0-far*.79
	var bed := roundf(438-87*far)
	var width := roundf(535*size)
	_landmark(MILL,mill,bed,width)
	if _on(mill,114*size) and view.position.y<bed-47*size:
		_mill_race(mill,bed,width)
	_river(mill,bed-12*size,.90*size)

func _mill_race(x:float,y:float,width:float) -> void:
	# Match the quay axle, in the oblique perspective of the roadside mill.
	# The dark wheel well removes static spokes. Return the actual foreground
	# pier after the rotor, so the blades run behind the stonework.
	var high := roundf(width*MILL.size.y/MILL.size.x)
	var corner := Vector2(roundf(x-width*.5),y-high)
	var zoom := Vector2(width,high)/MILL.size
	draw_set_transform(corner+Vector2(261,181)*zoom,0,zoom*Vector2(.66,1))
	draw_circle(Vector2.ZERO,82,Color("291e21"))
	draw_set_transform(corner,0,zoom)
	var frame := floori(wind*16.0)%24
	var source := Rect2((frame%6)*244,floori(frame/6.0)*276,244,276)
	draw_texture_rect_region(WHEEL,Rect2(154,81,174,194),source,Color(1.2,1.12,1.0))
	# The water from the sluice spills in front of the paddles. Restore the
	# lip, upper channel and bank using small clips from the same facade.
	for patch in MILL_MASK:
		draw_texture_rect_region(TOWNS,patch,Rect2(patch.position+MILL.position,patch.size))
	# Batch the two different widths. Alternating wide and thin strokes
	# made the compatibility renderer flush for every single line.
	for i in RIVULETS:
		var flow := fposmod(wind*.86+i*.127,1.0)
		var fall := Vector2(roundf(218.0-46.0*sin(flow*2.62)+(i%6)*4),roundf(96+184*flow))
		var step := Vector2(roundf(3*flow-2),5+floorf(7*flow))
		_streams[i*2] = fall
		_streams[i*2+1] = fall+step
		_glints[i*2] = fall
		_glints[i*2+1] = fall+step*.7
	draw_multiline(_streams,Color(.55,.88,.98,.76),3.0)
	draw_multiline(_glints,Color(.85,.99,1,.9),1.0)
	draw_set_transform(Vector2.ZERO)

func _chimney(mile:float,wide:bool) -> void:
	var x := _x(mile,.58)
	var width := 375.0 if wide else 270.0
	var y := 444.0 if wide else 426.0
	_landmark(WORKS,x,y,width)
	if not _on(x,width*.55): return
	# Sunlight through the empty foundry; a few rooks in the broken window.
	var p := Vector2(x-width*.026,y-width*.44)
	var cycle := fposmod(wind,17.0)
	if cycle<2.7:
		for i in 3:
			var f := maxf(0,cycle-i*.29)
			var at := p + Vector2(37*f+i*3,-34*f-f*f*6-i*2)
			var frame := posmod(floori(wind*11)+i*3,8)
			draw_texture_rect_region(LIFE,Rect2(at.x,at.y,14,10),Rect2(frame*64+14,62,32,22),Color("1d3a54"))

func _flag(x:float,y:float,pump:=false) -> void:
	if not _on(x,84):return
	draw_rect(Rect2(x-2,y-196,5,196),Color("282030"))
	draw_rect(Rect2(x-1,y-196,2,195),Color("b5753c"))
	draw_rect(Rect2(x-1,y-196,1,192),Color("ffda8e"))
	for d in [4,44,91,170]:
		draw_rect(Rect2(x-3,y-196+d,7,3),Color("3c302d"))
		draw_rect(Rect2(x-3,y-196+d,5,1),Color("efb353"))
	draw_circle(Vector2(x,y-198),4,Color("463034"))
	draw_circle(Vector2(x-1,y-199),2,Color("f7bf4f"))
	var frame := posmod(floori(wind*6.7)+3,8) if pump else posmod(floori(wind*7.5),8)
	draw_texture_rect_region(PENNANT,Rect2(x-79,y-195,80,52),Rect2(80*frame,52 if pump else 0,80,52))

func _camp(mile:float) -> void:
	var x := _x(mile,.94)
	_landmark(POST,x,545,250)
	_flag(x+94,535)
	if _on(x,140):
		var glow := .085+.03*sin(wind*3)
		draw_circle(Vector2(x-2,469),12,Color(1,.75,.20,glow))

func _pump(mile:float) -> void:
	var x := _x(mile,.8)
	_landmark(FUEL,x,533,382)
	_flag(x-145,524,true)

func _bones() -> void:
	# Looking across a bend in the road: a single fossil approaches, rises
	# overhead, and recedes into sky haze. The skull shares the feet's plane.
	var gap := _gap(ab+bc*.205)
	if absf(gap)>ring*.43:return
	var near := 1.0/sqrt(1.0+pow(gap/770.0,2.0))
	var center := EYE + float(forward)*gap*(.16+.67*near)
	var width := roundf(1234.0*near)
	var tall := roundf(width*IVORY.get_height()/IVORY.get_width())
	var foot := roundf(321+near*161)
	var tint := Color.WHITE.lerp(Color("beecff"),(1.0-near)*.61)
	tint.a = 1.0-smoothstep(ring*.36,ring*.43,absf(gap))
	if not _on(center,width*.55):return
	draw_set_transform(Vector2(roundf(center),foot),0,Vector2(forward,1))
	draw_texture_rect(IVORY,Rect2(-width*.5,-tall,width,tall),false,tint)
	draw_set_transform(Vector2.ZERO)

func _herd(mile:float,river_pair:=false) -> void:
	var base := _x(mile,.57)
	if not _on(base,155):return
	if river_pair:
		# Across the low bank a pair of smaller silhouettes stay together.
		# One watches while the other grazes and they swap at intervals.
		for j in 2:
			var phase := fposmod(wind*.078+j*.50,1.0)
			var fr:=3+floori(phase*10) if phase<.5 else posmod(floori(phase*14)-1,3)
			var size:=Vector2(56,51) if j==0 else Vector2(48,44)
			draw_set_transform(Vector2(base+93*j,505-j*17),0,Vector2(-1 if j==0 else 1,1))
			draw_texture_rect_region(LIFE,Rect2(Vector2(-size.x*.5,2-size.y),size),Rect2(fr*64,0,64,58))
			draw_set_transform(Vector2.ZERO)
		return
	for i in 3:
		var x:float = base + [0,49,114][i]
		var y:int = [508,485,501][i]
		var f := posmod(floori(wind*(1.56+i*.31))+i*3,8)
		draw_set_transform(Vector2(x,y),0,Vector2(1 if i!=1 else -1,1))
		draw_texture_rect_region(LIFE,Rect2(-30,-55,64,58),Rect2(f*64,0,64,58))
		draw_set_transform(Vector2.ZERO)

func _wisps() -> void:
	# Seed heads are fixed to the shoulder even while the wind changes.
	for i in 13:
		var x := -300 + posmod(i*179+i*i*8-roundi(wheel),2110)
		var fr := posmod(floori(wind*7)+i,8)
		if _on(x,64):
			draw_texture_rect_region(LIFE,Rect2(x,524,64,28),Rect2(fr*64,84,64,28))

func _canopy(mile:float) -> void:
	var x := _x(mile,1.18)
	if not _on(x,431) or view.position.y>200:return
	# A single oak arcs above the road where the crew crosses the ridge.
	var y := minf(-15.0,floorf(view.position.y)-8.0)
	draw_texture_rect_region(GROVE,Rect2(x-430,y,860,198),Rect2(0,0,1000,230))
	var sun := Vector2(x-83,y+68)
	var flare := sin(wind*.83)*.5+.5
	for i in 3:
		var p := sun + Vector2(i*19,i*3)
		var end := p + Vector2(57+i*36,143-i*24)
		var size := 14+6*i
		var high := Color(1,.93,.56,.135+.035*flare)
		var low := Color(1,.97,.71,0)
		draw_primitive(PackedVector2Array([p,p+Vector2(4,0),end+Vector2(size,0),end]),
			PackedColorArray([high,high,low,low]),PackedVector2Array())
	draw_circle(sun,14.0+flare*4,Color(1,.82,.15,.19))
	draw_circle(sun,6.0+flare*2,Color(1,.92,.33,.44))
	draw_circle(sun,3.0,Color("fffacf"))
	for i in 7:
		var y1 := fposmod(i*23+wind*10,140)
		var sx := sun + Vector2(roundf(y1*.6+sin(i*4+wind)*15),roundf(y1))
		draw_rect(Rect2(sx,Vector2(2,2)),Color(1,.99,.56,.71-y1*.005))

func _road() -> void:
	_strip(ROAD,1,CONTACT-50)
	if not graded or edge=="dn" or view.end.y<CONTACT-18:return
	var x := _ground(ab*.5)-ab*.5
	if not _on(x+ab*.5,ab*.5):return
	var left := ab
	while left>0:
		var w := minf(1000.0,left)
		draw_texture_rect_region(GROVE,Rect2(x,CONTACT-18,w,36),Rect2(0,247,w,36))
		x += w
		left -= w

func _layby(mile:float) -> void:
	# First-region resources are at x=960..1200, y=630..670, with the
	# old greenway's salvage at (1160,710). This apron cuts into the verge.
	var x := _ground(mile) + roundf((1080.0 - COACH.FOOTPRINT.get_center().x) / UNIT)
	if not _on(x,168) or view.end.y<568:return
	draw_texture_rect_region(SHOULDER.KIT,Rect2(x-168,568,336,124),Rect2(0,300,336,124))

func _ring_landscape() -> void:
	var c := ab+bc
	var d := c+cd
	_town(-156,smoothstep(0,span,route_at) if edge=="dn" else 0.0)
	_landmark(ARCHES,_x(c+910,.44),406,476)
	# A sliver of the far bank can reach the other edge of the panorama
	# before the nearest ring sample changes sign, especially after grading.
	var river := _x(c+873,.48)
	_river(river,426,1.12)
	_river(river+(.48*ring if river<EYE else -.48*ring),426,1.12)
	_bones()
	_chimney(ab-441,false)
	_tree(_x(390,.50),438,171)
	_shrub(ELM,ab+137,453,95,.49)
	_shrub(BLUE_OAK,c-367,447,126,.52)
	_shrub(POPLARS,d+391,451,115,.50)
	_tree(_x(c+1070,.58),461,130)
	_strip(MEADOW,.57,399)
	_herd(ab-681)
	_herd(d+652,true)
	if edge!="bd":_camp(c+391)
	_pump(d+266)
	if edge=="dn":
		# A surviving gantry marks the old freight line. It does not add an
		# interaction or unlock the route before WorldMapDB allows it.
		var x := _x(d+span+470,.79)
		if _on(x,263):draw_texture(CRANE,Vector2(x-263,252))
	_shrub(STONES,523,527,99,.71)
	_shrub(GNEISS,954,531,112,.80)
	_shrub(STONES,c-664,531,125,.73)
	_shrub(GNEISS,c+636,526,84,.81)
	_shrub(BLOSSOM,240,537,144,.75)
	_shrub(CROOKED,ab+188,537,186,.78)
	_shrub(COPPER,c+1337,538,176,.78)
	_shrub(BLUE_OAK,d+764,533,225,.78)

func _draw() -> void:
	if not is_visible_in_tree():return
	var tf := get_global_transform_with_canvas().affine_inverse()
	view = Rect2(tf * Vector2.ZERO, get_viewport_rect().size * tf.get_scale()).grow(3.0)
	_sky()
	_birds()
	_ring_landscape()
	_road()
	_wisps()
	_strip(VERGE,1.13,572)
	var d := ab+bc+cd
	if edge=="dn":
		_layby(d+span)
	else:
		_layby(0)
		_layby(ab)
		if edge!="bd":_layby(ab+bc)
	_layby(d)
	_canopy(d+span*.76 if edge=="dn" else ab-147)
	if view.end.y>752:
		draw_rect(Rect2(view.position.x,752,view.size.x,view.end.y-752),Color("122b38"))
	if foe!=Vector2.INF:
		var target := to_local(foe)
		var mount := to_local(Vector2(GameData.RAMP_FOOT.x,TravelLanePresentation.TRAVEL_GROUND_Y))
		draw_dashed_line(mount,target,Color("ff925c"),2.0,6.0)
		draw_arc(target,14.0,0,TAU,16,Color("fc693a"),3.0)
