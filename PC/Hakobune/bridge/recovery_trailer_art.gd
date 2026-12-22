extends RefCounted
## Draw-only vehicle prop. The existing depot and cargo ledger remain authoritative.

const WHEELS := preload("res://assets/voyage_trailer/wheel.png")
const AXLES := [98,185,359,446]
const RADIUS := 30.0
const CELLS := 48

const QUARRY := preload("res://assets/voyage_trailer/quarry.png")
const LOCAL_SIZE := Vector2(142,94)
const LOCAL_RADIUS := 15.0
const LOCAL_SCALE := 1.35

## Quarry only. Body, cargo and safety pawl share one anchor. Keep the
## two local wheels on the original ground line and the cable eye visible.
static func paint(canvas: CanvasItem, axle: Vector2, scale_factor: float, roll: float, loaded: bool, coupled := false) -> void:
	var s := scale_factor
	canvas.draw_rect(Rect2(axle+Vector2(-50,12)*s,Vector2(100,6)*s),Color("1b202d90"))
	var first := posmod(roundi(roll*CELLS/TAU), CELLS)
	var tyre := Vector2.ONE*LOCAL_RADIUS*s
	for i in 2:
		var hub := axle+Vector2(-34 if i == 0 else 34, 0)*s
		var frame := (first+i*13) % CELLS
		var source := Rect2((frame%8)*60,floori(frame/8.0)*60,60,60)
		canvas.draw_texture_rect_region(WHEELS,Rect2(hub-tyre,tyre*2.0),source)
	var box := Rect2(axle-Vector2(70,73)*(s/LOCAL_SCALE), LOCAL_SIZE*(s/LOCAL_SCALE))
	canvas.draw_texture_rect_region(QUARRY,box,Rect2(Vector2.ZERO,LOCAL_SIZE))
	if loaded:
		canvas.draw_texture_rect_region(QUARRY,box,Rect2(Vector2(142,0),LOCAL_SIZE))
	if coupled:
		canvas.draw_texture_rect_region(QUARRY,box,Rect2(Vector2(284,0),LOCAL_SIZE))

static func cable(canvas: CanvasItem, from: Vector2, to: Vector2, sag: float) -> void:
	var mid := (from+to)*0.5+Vector2(0,sag)
	var pts := PackedVector2Array([from,mid,to])
	canvas.draw_polyline(pts,Color("202632"),5.0)
	canvas.draw_polyline(pts,Color("c8a969"),2.0)
	canvas.draw_circle(to,4,Color("dfad63"))


## Oversized recovery drum with separate mount, flanges, windings and fairlead.
## The anchor is the cable outlet, not the centre of the machine.
static func winch(canvas: CanvasItem, outlet: Vector2, s: float, turning := 0.0) -> void:
	var ink := Color("242027")
	var shell := Color("494451")
	var gold := Color("e3a04e")
	canvas.draw_rect(Rect2(outlet+Vector2(53,-17)*s,Vector2(18,29)*s),ink)
	canvas.draw_rect(Rect2(outlet+Vector2(10,6)*s,Vector2(55,13)*s),ink)
	canvas.draw_rect(Rect2(outlet+Vector2(14,7)*s,Vector2(48,7)*s),Color("70665b"))
	canvas.draw_rect(Rect2(outlet+Vector2(8,-34)*s,Vector2(54,43)*s),ink)
	canvas.draw_colored_polygon(PackedVector2Array([outlet+Vector2(8,-34)*s,outlet+Vector2(19,-43)*s,outlet+Vector2(62,-43)*s,outlet+Vector2(62,-34)*s]),Color("a58059"))
	canvas.draw_rect(Rect2(outlet+Vector2(12,-31)*s,Vector2(47,7)*s),gold)
	canvas.draw_rect(Rect2(outlet+Vector2(13,-23)*s,Vector2(45,23)*s),shell)
	canvas.draw_rect(Rect2(outlet+Vector2(20,-21)*s,Vector2(33,18)*s),Color("917b63"))
	for x in range(22,51,5):
		var glint := int(turning*4.0+x)%3 == 0
		canvas.draw_line(outlet+Vector2(x,-20)*s,outlet+Vector2(x-3,-4)*s,Color("edd29b") if glint else Color("c4a876"),maxf(1.0,2.0*s))
	for x in [13,52]:
		canvas.draw_rect(Rect2(outlet+Vector2(x,-25)*s,Vector2(6,27)*s),ink)
		canvas.draw_rect(Rect2(outlet+Vector2(x,-23)*s,Vector2(3,23)*s),Color("9a9d8b"))
		canvas.draw_circle(outlet+Vector2(x+1,9)*s,2.4*s,Color("edc58c"))
	canvas.draw_rect(Rect2(outlet+Vector2(-5,-8)*s,Vector2(19,16)*s),ink)
	canvas.draw_rect(Rect2(outlet+Vector2(-4,-6)*s,Vector2(15,4)*s),gold)
	canvas.draw_rect(Rect2(outlet+Vector2(-4,2)*s,Vector2(15,4)*s),Color("a66b3c"))


## The quarry and road share the wheel sheet. The road deck can narrow on
## the three-deck prototype, but tyre size and hitch stay in world space.
const PANEL := preload("res://assets/voyage_trailer/panel.png")
const LOAD := preload("res://assets/voyage_trailer/load.png")

static func road_frame(road_px: float) -> int:
	return posmod(floori(road_px * CELLS / (TAU * RADIUS)), CELLS)

static func paint_road(canvas: CanvasItem, axle: Vector2, width: float, road_px: float, loaded: bool) -> void:
	var ratio := width / 544.0
	var left := axle.x - width*.5
	var box := Rect2(left, axle.y - 125, width, 155)
	canvas.draw_rect(Rect2(left+12,axle.y+27,width-24,5),Color("29192551"))
	for x in AXLES:
		canvas.draw_rect(Rect2(left+x*ratio-29,axle.y+28,58,4),Color("29192588"))
	var first := road_frame(road_px)
	for i in AXLES.size():
		# The balance marks are indexed independently, never rerolled.
		var frame := (first+i*13) % CELLS
		var source := Rect2((frame%8)*60,floori(frame/8.0)*60,60,60)
		var hub := Vector2(left+AXLES[i]*ratio,axle.y)
		canvas.draw_texture_rect_region(WHEELS,Rect2(hub-Vector2(30,30),Vector2(60,60)),source)
	canvas.draw_texture_rect(PANEL,box,false)
	if loaded:
		canvas.draw_texture_rect(LOAD,box,false)
