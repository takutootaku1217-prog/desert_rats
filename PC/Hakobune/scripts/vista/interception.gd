extends RefCounted
## The existing optional B–C enemy. Its WorldTrip row controls identity,
## Enemy controls contact, the attack tick and damage, and VehicleHunt
## controls the independent counterfire. Nothing here changes those clocks.
const STING := preload("res://assets/vista/sting.png")
const DENSITY := 2.25
const CELL := Vector2(64,50)
const FOOT := Vector2(32,49)
const RIM := 40
const RAIL := Color("182039")
const FOAM := Color("fff4ba")

static func applies(a) -> bool:
	if a.kind!="scorpion" or a.ecological or a.game==null:return false
	var g = a.game
	if not g.get_meta("quarry_winch_trial",false):return false
	# A target from the garage isn't a road incident and must not affect
	# that queue. It does share the approaching scorpion's attack clock.
	if a.practice_left>=0:return true
	if g.quarry.state!="road":return false
	if g.world.road!="bc" or g.world.phase!="travel":return false
	return g.world.locations.get("road:bc",{}).get(a.world_id,{}).get("road_interception",false)

static func _shell(a,step:int) -> int:
	if not a.is_attacking():return step
	# Enemy._atk_timer starts at 0.6 and resets to 1.0 exactly on each
	# actual attack. A blocked strike still has its motion but no hull loss.
	var remaining:float=a._atk_timer
	if remaining<=.43:return 8+clampi(floori((.43-remaining)*8.0/.43),0,7)
	if remaining>=.72:return 16+clampi(floori((1.0-remaining)*8.0/.28),0,7)
	return step

static func _layer(a,frame:int,tint:Color) -> void:
	var origin := Vector2(frame%8,floori(frame/8.0))*CELL
	a.draw_texture_rect_region(STING,Rect2(-FOOT,CELL),Rect2(origin,CELL),tint)

static func _dust(a) -> void:
	if a.is_attacking() and a.game.scroll_speed<1.0:return
	# Alternate with the two diagonals of legs. Move dust toward the tail
	# on approach; once alongside, the road pulls it back under the hull.
	var direction:= -1.0 if a.is_attacking() else 1.0
	for i in 3:
		var t:=fposmod(a._t*3.5+i*.37,1.0)
		var p:=Vector2(roundf(8+i*6+direction*t*(12+i*2)),roundf(-3-t*(7+i*2)))
		var alpha:=1.0-t
		var dust:=Color(1.0,.73,.39,.64*alpha)
		a.draw_rect(Rect2(p,Vector2(4+i,3)),dust)
		a.draw_rect(Rect2(p+Vector2(2,-1),Vector2(3,1)),Color(1,.94,.68,.8*alpha))
		a.draw_rect(Rect2(p+Vector2(6,-2),Vector2(1,1)),dust)

static func _strike(a,fade:float) -> void:
	# Contact sparks sit on the forward hook, not in the wheel centre.
	var p:=Vector2(-26,-24)
	var light:=Color(1.0,.91,.44,fade)
	var spark:=Color(1.0,.48,.16,fade)
	for i in 5:
		var out:=Vector2.from_angle(-2.96+i*.66)
		var b:=p+out*(4+(1.0-fade)*8)
		a.draw_line(b,b+out*(6*fade),spark,2.0)
		a.draw_line(b,b+out*(4*fade),light,1.0)
	a.draw_circle(p,2.5*fade,light)

static func present(a) -> void:
	var tf:Transform2D=a.get_global_transform_with_canvas()
	var zoom:=tf.get_scale()
	var snap:=(tf.origin.round()-tf.origin)/zoom
	var tint:=Color(1.62,1.72,1.68) if a._flash>0.0 else Color.WHITE
	var step:=0 if a.is_attacking() and a.game.scroll_speed<1.0 else floori(a._t*14.0)%8
	var shell:=_shell(a,step)
	a.draw_set_transform(snap,0,Vector2(54,6))
	a.draw_circle(Vector2.ZERO,1.0,Color("221c35a0"))
	a.draw_set_transform(snap,0,Vector2.ONE*DENSITY)
	_dust(a)
	_layer(a,RIM+24+step,Color.WHITE)
	_layer(a,RIM+shell,Color.WHITE)
	_layer(a,RIM+32+step,Color.WHITE)
	_layer(a,24+step,tint)
	_layer(a,shell,tint)
	_layer(a,32+step,tint)
	if shell>=16 and shell<20:_strike(a,1.0-(shell-16)*.25)
	# The HUD names the encounter. Keep an unlabelled meter legible
	# over the moving tire treads even at exterior zoom.
	var top:=snap-Vector2(0,FOOT.y*DENSITY+5/zoom.y)
	if not a.game.base_view.is_exterior():
		# Keep the crew's faces clear at the cabin zoom. Put the meter
		# beside the legs and fall back to the other side at the edge.
		var offset:=roundf(FOOT.x*DENSITY*zoom.x+26)
		if tf.origin.x+offset+24>a.get_viewport_rect().end.x:offset=-offset
		top=snap+Vector2(offset/zoom.x,-18)
	a.draw_set_transform(top,0,Vector2.ONE/zoom)
	a.draw_rect(Rect2(-23,-7,46,8),RAIL)
	a.draw_rect(Rect2(-22,-6,44,6),FOAM,false,1.0)
	a.draw_rect(Rect2(-20,-4,roundf(40*clampf(a.hp/a.max_hp,0,1)),3),Color("ff7353"))
	a.draw_set_transform(Vector2.ZERO)
