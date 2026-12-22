extends Node2D
## Logical canvas 640 x 360. A one-way projection of distance; never moves the vehicle.
const BASE := "res://scenes/giant_grassland/art/"
const RIBS := [
	[1540,64,0.78], [1700,62,0.94], [1850,84,1.0], [2000,70,0.96], [2175,68,0.81],
]
const AXLES := [128,144,160,174,202,217]
const RADIUS := 8.0
const HALF_POST := 3080.0
var show_hull := true
var d := 0.0
var wind := 0.0
var textures := {}
var rolling := false

func set_travel(distance:float,velocity:float,seconds:float) -> void:
	d = distance * 0.5
	wind = seconds
	rolling = velocity>0.0
	queue_redraw()

func tex(id:String) -> Texture2D:
	if not textures.has(id): textures[id] = load(BASE+id+".png")
	return textures[id]

func strip(id:String, offset:float, y:int=0) -> void:
	var sheet := tex(id)
	var x := -0.5*posmod(roundi(2.0*offset),sheet.get_width()*2)
	draw_texture(sheet, Vector2(x,y))
	if x+sheet.get_width()<640:
		draw_texture(sheet, Vector2(x+sheet.get_width(),y))

func prop(id:String,x:float,y:float,px:int,py:int,s:float=1.0,light:Color=Color.WHITE) -> void:
	var sheet := tex(id)
	var rect := Rect2((Vector2(x,y)*2-Vector2(px,py)*s*2).round()*.5,(Vector2(sheet.get_size())*s*2).round()*.5)
	if rect.end.x > 0 and rect.position.x < 640:
		draw_texture_rect(sheet,rect,false,light)

func streamer(id:String,x:float,y:float,w:int,h:int) -> void:
	var img := tex(id)
	var unit := img.get_width()/float(w)
	for i in w:
		var fall := roundi(sin(wind*5.2+i*.21)*h*.105*(w-i)/w)
		draw_texture_rect_region(img,Rect2(x+i,y+fall,1,h),Rect2(i*unit,0,unit,img.get_height()))

func fossils() -> void:
	# A single row beside the road, not a repeating panorama.
	# Each root passes x=170 at its assigned odometer position.
	var gap := 2390.0-d
	var scale1 := 1.0/sqrt(1+pow(maxf(0.0,gap)/510.0,2))
	prop("09_skull",170+gap*.89,193+scale1*50,150,158,scale1)
	for i in range(RIBS.size()-1,-1,-1):
		var a:Array = RIBS[i]
		var q:float = a[0]-d
		var far := maxf(0.0,q)
		var x := 170.0+.88*q/(1.0+far/1000.0)
		var s := 1.0/sqrt(1.0+pow(far/390.0,2))
		prop("08_rib_%s" % (i+1),x,186+s*54,a[1],246,s*a[2],Color.WHITE.lerp(Color("b9e5ff"),(1-s)*.61))

func ark() -> void:
	var lift := roundi(sin(d*.08)*.57+sin(d*.14)*.31) if rolling else 0
	prop("17_shadow",170,274,76,7)
	# Hull suspension is never applied to the axle or its shadow.
	for x in AXLES:
		prop("18_tyre",x,266,16,16,.5)
		draw_set_transform(Vector2(x,266),fmod(d/RADIUS,TAU))
		draw_texture_rect(tex("18_wheel"),Rect2(-8,-8,16,16),false)
		draw_set_transform(Vector2.ZERO)
	prop("19_body",107,194+lift,0,0,.5)
	prop("19_door",124,246+lift,0,0,.5)
	prop("19_crane",112,201+lift,0,0,.5)
	draw_line(Vector2(211,192+lift),Vector2(211,210+lift),Color("252534"),1.5)
	streamer("20_pennant",195,192+lift,16,11)

func _draw() -> void:
	draw_texture(tex("01_sky"),Vector2.ZERO)
	strip("02_clouds",wind*2.5)
	strip("03_sunken_city",d*.025)
	strip("04_haze_hills",d*.052)
	strip("05_copse",d*.13)
	strip("06_meadow",d*.13)
	for tree in [[83,.39],[516,.60],[567,.32],[1122,.56],[1740,.38]]:
		prop("07_elm",tree[0]-d*.35,211,81,114,tree[1],Color("dcecc9"))
	prop("10_viaduct",302+.63*(HALF_POST-d),221,284,174,.92)
	strip("12_bank",d*.65,200)
	fossils()
	var stop_x := roundi(414+.94*(HALF_POST-d))
	prop("11_outpost",stop_x,244,121,132)
	if stop_x<752 and stop_x>60:
		streamer("11_blue_flag",stop_x-122,129,51,32)
	for part in ["13_road","14_tracks","15_pebbles","16_shoulders"]:
		strip(part,d,239)
	if show_hull: ark()
	strip("21_near_grass",d*1.13,280)
	strip("22_tall_grass",d*1.31,282)
	strip("23_bloom",d*1.46,284)
