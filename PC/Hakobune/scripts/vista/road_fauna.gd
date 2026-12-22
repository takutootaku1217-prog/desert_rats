extends RefCounted
## Side view only. No field or species data is created here. Frames 0–7 are
## the stride, 8–10 rest/breathe/blink, 11 is the already recovered carcass.
const ATLAS := preload("res://assets/vista/road_fauna.png")
const PAIR := preload("res://assets/vista/road_pair.png")
const FRAME := {
	"lizard":Rect2(1,19,54,27),
	"hump":Rect2(1,55,54,39),
	"dodo":Rect2(3,2,52,44),
	"sand_paca":Rect2(1,59,54,35),
	"mossback":Rect2(0,102,56,40),
	"hare":Rect2(1,145,53,45),
}

static func applies(canvas:CanvasItem,species:String) -> bool:
	if not FRAME.has(species):return false
	var game=canvas.get("game")
	return game!=null and game.get_meta("quarry_winch_trial",false) and game.quarry.state=="road"

static func pose(actor) -> int:
	if absf(actor._road_velocity)<=1:
		if fposmod(actor._t,3.75)<.13:return 10
		return 8+(floori(actor._t*2.35)%2)
	return floori(actor._road_phase*8)

static func sprite(canvas:CanvasItem,species:String,frame:int,feet:Vector2,facing:float,dead:bool,size:Vector2,tint:Color) -> void:
	var source:Rect2=FRAME[species]
	source.position.x+=56*(11 if dead else frame)
	canvas.draw_set_transform(feet,0,Vector2(facing,1.0))
	canvas.draw_texture_rect_region(PAIR if species in ["lizard","hump"] else ATLAS,Rect2(-size.x*.5,-size.y,size.x,size.y),source,tint)
	canvas.draw_set_transform(Vector2.ZERO)

static func living(actor,size:Vector2,name:String,font:Font) -> void:
	var tf:Transform2D=actor.get_global_transform_with_canvas()
	var scale:=tf.get_scale()
	var snap:=(tf.origin.round()-tf.origin)/scale
	var c:=Color(1.84,1.62,1.34) if actor._flash>0 else Color.WHITE
	actor.draw_set_transform(snap,0,Vector2(size.x*.4,4))
	actor.draw_circle(Vector2.ZERO,1.0,Color("26233270"))
	actor.draw_set_transform(Vector2.ZERO)
	var facing:float=actor._facing if absf(actor._road_velocity)<=1 else signf(actor._road_velocity)
	sprite(actor,actor.species,pose(actor),snap,facing,false,size,c)
	var top:=snap+Vector2(0,-size.y-6/scale.y)
	var mouse:Vector2=actor.get_local_mouse_position()
	var hover:=Rect2(-size.x*.5,-size.y,size.x,size.y).has_point(mouse)
	if not hover and actor.hp>=actor.max_hp:return
	actor.draw_set_transform(top,0,Vector2.ONE/scale)
	if actor.hp<actor.max_hp:
		actor.draw_rect(Rect2(-21,-5,42,5),Color("171c27"))
		actor.draw_rect(Rect2(-20,-4,40*clampf(actor.hp/actor.max_hp,0,1),3),Color("ff9c44"))
	if hover:
		var label:=name+"・逃走中" if actor._fleeing else name
		var w:=font.get_string_size(label,HORIZONTAL_ALIGNMENT_LEFT,-1,16).x+18
		actor.draw_rect(Rect2(-w*.5,-34,w,26),Color("09242bf5"))
		actor.draw_string(font,Vector2(-w*.5,-15),label,HORIZONTAL_ALIGNMENT_CENTER,w,16,Color("fffce5"))
	actor.draw_set_transform(Vector2.ZERO)
