extends Node2D

const Trip := preload("journey.gd")
const PHASE := Trip.Phase
const View := preload("landscape.gd")
var trip := Trip.new()
var clock := 0.0
var clean := false
var art := View.new()
var buttons: Array[Rect2] = []

func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(art)
	art.scale = Vector2(2,2)
	move_child(art,0)
	$Interface.draw.connect(_interface)
	_update_frame()

func _process(delta:float) -> void:
	clock += delta
	trip.advance(delta)
	_update_frame()

func _update_frame() -> void:
	art.set_travel(trip.position,trip.velocity,clock)
	$Interface.queue_redraw()

func _input(event:InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_SPACE,KEY_ENTER: trip.action(true)
			KEY_P:
				if trip.phase == PHASE.CHOOSE: trip.action(false)
			KEY_R: trip = Trip.new()
			KEY_H: clean = not clean
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		for i in buttons.size():
			if buttons[i].has_point(event.position):
				if trip.phase == PHASE.ENDPOINT: trip = Trip.new()
				else: trip.action(i == 0)
				break
	if event is InputEventScreenTouch and event.pressed:
		for i in buttons.size():
			if buttons[i].has_point(event.position):
				if trip.phase == PHASE.ENDPOINT: trip = Trip.new()
				else: trip.action(i == 0)
				break
	_update_frame()

const FONT := preload("res://scenes/giant_grassland/Chisel.otf")
const INK := Color("152e36")
const CREAM := Color("fff6da")
const GOLD := Color("ffcc68")
const FOAM := Color("a9e8e3")
@onready var ui := $Interface as Node2D

func label(x:int,y:int,string:String,size:int,tint:Color) -> void:
	ui.draw_string(FONT,Vector2(x,y),string,HORIZONTAL_ALIGNMENT_LEFT,-1,size,tint)

func slab(r:Rect2,shade:Color) -> void:
	for i in [3,0]:
		var box := Rect2(r.position+Vector2(0,i),r.size)
		var colour := Color("17233370") if i else shade
		ui.draw_rect(box.grow_individual(-4,0,-4,0),colour)
		ui.draw_rect(box.grow_individual(0,-4,0,-4),colour)

func button(x:int,w:int,key:String,caption:String,primary:bool=true) -> void:
	var area := Rect2(x,625,w,60)
	buttons.append(area)
	var over := area.has_point(get_viewport().get_mouse_position())
	var tint := GOLD if primary else CREAM
	if over: tint = Color.WHITE
	slab(area, tint if primary else INK)
	slab(Rect2(x+12,638,76 if key.length()>1 else 36,33),INK if primary else tint)
	var dx := 18 if key.length()>1 else 23
	label(x+dx,661,key,17,tint if primary else INK)
	label(x+(102 if key.length()>1 else 64),664,caption,23,INK if primary else tint)

func _interface() -> void:
	buttons.clear()
	if clean: return
	slab(Rect2(28,26,228,72),INK)
	# Compass rose and a narrow distance gauge.
	ui.draw_circle(Vector2(62,58),19,Color("426067"))
	ui.draw_circle(Vector2(62,58),16,INK)
	for i in 4:
		var a := Vector2.UP.rotated(i*PI/2)
		ui.draw_colored_polygon(PackedVector2Array([Vector2(62,58)+a*17,Vector2(62,58)+a.orthogonal()*4,Vector2(62,58)-a.orthogonal()*4]),GOLD if i==1 else CREAM)
	label(96,66,"巨骨の草原",24,CREAM)
	ui.draw_rect(Rect2(43,83,197,4),Color("456168"))
	ui.draw_rect(Rect2(43,83,round(197*trip.position/Trip.END),4),GOLD)
	ui.draw_rect(Rect2(43+round(197*Trip.POST/Trip.END),80,4,10),FOAM)
	match trip.phase:
		PHASE.READY: button(549,182,"SPACE","出発")
		PHASE.CHOOSE,PHASE.STOPPING,PHASE.PARKED:
			var str1 := "青旗の詰所"
			if trip.phase==PHASE.STOPPING: str1 += "　減速中"
			if trip.phase==PHASE.PARKED: str1 += "　停車中"
			var width := 202 if trip.phase==PHASE.CHOOSE else 282
			slab(Rect2(1252-width,26,width,56),INK)
			var left := 1274-width
			ui.draw_rect(Rect2(left,39,3,31),CREAM)
			ui.draw_rect(Rect2(left+3,39,23,15),Color("4abaff"))
			label(left+40,62,str1,23,CREAM)
			if trip.phase==PHASE.CHOOSE:
				button(476,180,"SPACE","停車")
				button(668,136,"P","通過",false)
			elif trip.phase==PHASE.PARKED: button(528,224,"SPACE","再出発")
		PHASE.ENDPOINT: button(540,200,"R","もう一度")
