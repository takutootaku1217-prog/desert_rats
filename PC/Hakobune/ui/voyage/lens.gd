extends RefCounted
## Keep the axles on the road while dollying between the view from afar and
## the cutaway. The world camera must never move a spawning or cleanup plane.
const ROAD := preload("res://scripts/travel_lane_presentation.gd")
const COACH := preload("res://scripts/hull/coach.gd")
const TOW_WIDTH := 1248.0
var _initialized := false
var _pin := Vector2(640,574)
var _world := Vector2(376,548)
var _scale := 1.0

## Eight distinct exterior framings. Leave a small margin around the
## coupled trailer and ramp, and preserve the ordinary unhitched view.
static func tow_factor(factor:float, span:float) -> float:
	var last:=minf(1.875,TOW_WIDTH*2.25/maxf(1.,span))
	return lerpf(1.,last,clampf((factor-1.)/.875,0.,1.))

# A separate zoom for following a character. Leave the previous room
# framing alone so stopping tracking always returns to the same view.
const FOLLOW_DEFAULT:=1.70
const FOLLOW_MIN:=1.10
const FOLLOW_MAX:=2.30

static func tracking(g) -> bool:
	return is_instance_valid(g.follow_target) and g.follow_target.visible and not g.follow_target.away

static func follow_scale(g) -> float:
	return clampf(g.get_meta("follow_zoom",FOLLOW_DEFAULT),FOLLOW_MIN,FOLLOW_MAX)

func update(g,dt:float) -> bool:
	if not g.world.active or not g.base.uses_voyage_art() or (g.mine_arrival_gate != null and is_instance_valid(g.mine_arrival_gate.field)):
		_initialized=false
		return false
	# BaseView switches to the exterior later in this frame (priority 100).
	# Match the coupled rig from the very first draw, not after one tick.
	var towing:bool=g._tow_road_view()
	var ext:bool=(not g.base_view.cabin) if towing else g.base_view.is_exterior()
	var span:=0.
	var z:=4.0/9.0 if ext else 1.0
	var pin:=Vector2(440,562) if ext else Vector2(620,572)
	var world:=Vector2(COACH.FOOTPRINT.get_center().x,ROAD.TRAVEL_GROUND_Y)
	var slot:String=g.get_meta("counter_zoom",g.get_meta("cabin_focus",""))
	if not ext and Rooms.SLOTS.has(slot):
		var member:int=g.get_meta("cabin_member",-1)
		if g.has_meta("counter_zoom"):
			# Hold both ends in frame. Following each new courier caused a
			# whip pan whenever the maker and carrier exchanged a load.
			var room:Rect2=Rooms.overlay_rect(slot)
			var shelf:Vector2=g.storage.access_point()
			var a:=Vector2(minf(shelf.x-50,room.position.x-10),minf(shelf.y-104,room.position.y))
			var b:=Vector2(maxf(shelf.x+50,room.end.x+10),maxf(shelf.y+12,room.end.y))
			world=(a+b)*.5
			pin=Vector2(640,379)
			z=minf(2.5,minf(1180./maxf(1,b.x-a.x),462./maxf(1,b.y-a.y)))
		elif member>=0 and member<g.workers.size() and is_instance_valid(g.workers[member]):
			# A room is a fixed shot. Follow a crew member through its door and
			# across the ladder instead of jumping between nearest-room centres.
			world=g.workers[member].global_position-Vector2(0,32)
			pin=Vector2(410,355)
			z=2.25
		else:
			world=Rooms.overlay_rect(slot).get_center()
			pin=Vector2(416,370)
			z=2.5
	elif not ext and tracking(g):
		world=g.follow_target.global_position-Vector2(0,30)
		pin=Vector2(500,352)
		z=follow_scale(g)
	else:
		if towing:
			var tow:Dictionary=g.base.tow_road_geometry()
			world.x=(float(tow.left)+float(tow.right))*.5
			span=float(tow.right)-float(tow.left)
			z=minf(1184.0/maxf(1,span),z)
			pin.x=528 if ext else 630
		var factor:float=g.get_meta("outer_zoom" if ext else "inner_zoom",1.0)
		if ext and span>0:
			pin.x=lerpf(pin.x,640.,clampf((factor-1.)/.875,0.,1.))
			factor=tow_factor(factor,span)
		elif ext and factor>1.05: pin.x=lerpf(pin.x,620,minf((factor-1.05)*1.45,1))
		z*=factor
		if not ext and span>0:
			# Keep the cabin scale and clear the zoom controls. When enlarged
			# beyond the cab, crop the trailer tail instead of the driver's seat.
			if pin.x+(COACH.FOOTPRINT.end.x-world.x)*z>1264.:
				pin.x=1264.-span*.5*z
		elif not ext and factor>1.12:
			pin.y=minf(620.,pin.y+64*(factor-1))
	var k:=1.0 if not _initialized else 1.0-exp(-10.5*dt)
	_initialized=true
	_pin=_pin.lerp(pin,k)
	_world=_world.lerp(world,k)
	_scale=lerpf(_scale,z,k)
	if absf(_scale-z)<.0008: _scale=z
	if _world.distance_squared_to(world)<.01: _world=world
	if _pin.distance_squared_to(pin)<.01: _pin=pin
	if ext and span>0:
		# A cabin's starting zoom can put a whole axle outside the view.
		# Start the dolly where the full train fits, still easing rearward.
		_scale=minf(_scale,TOW_WIDTH/span)
		_world.x=world.x
		var margin:=(1280.-TOW_WIDTH+span*_scale)*.5
		_pin.x=clampf(_pin.x,margin,1280.-margin)
	var camera:Camera2D=g.camera
	var origin:=((_world*_scale-_pin).round())/_scale
	if camera.position!=origin or camera.zoom.x!=_scale:
		camera.zoom=Vector2.ONE*_scale
		camera.position=origin
		camera.reset_smoothing()
		camera.force_update_scroll()
	return true
