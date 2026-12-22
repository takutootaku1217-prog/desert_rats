extends RefCounted
## Action layer. A worker remains the owner of its coordinates and draw order.
const Side = preload("res://scripts/crew_side.gd")
const Service = preload("res://scripts/galley/service.gd")

const Decor = preload("res://scripts/galley/rooms.gd")
const Kitchen = preload("res://scripts/galley/kitchen.gd")
const Workshop = preload("res://scripts/galley/workshop.gd")


static func _room(w, feet: Vector2, slot: String) -> Rect2:
	if slot.is_empty(): return Rect2()
	var r := Rooms.overlay_rect(slot)
	r.position += feet - w.position
	return r


static func draw_worker(c: CanvasItem, w, feet: Vector2, h: float) -> bool:
	if w.ai == null or w.game == null or w.away or w.down or w.moving or w._climb_dest != null:
		return false
	if w.ai._is_eat_state() and w.carrying == GameData.Item.FOOD and w.position.is_equal_approx(w.target):
		var progress := clampf(1.0 - w.ai.timer / CrewStatusDB.EAT_SECONDS, 0.0, 1.0)
		var seat := Service.seat_of(w)
		if seat.is_empty() or not w.game.base.uses_voyage_art():
			Side.draw(c, w, feet, h, int(w.facing), "eat", progress)
		else:
			var booth := _room(w,feet,seat)
			_dine(c,w,feet,h,progress,booth)
			Decor.front(c,booth,"chair",feet.x,22)
		return true
	if w.game.processor == null or not w.game.base.uses_voyage_art():
		return false
	if w.pose != "work": return false
	var lane = w.game.processor.lane(w.ai.process_slot)
	if lane.worker != w:
		return false
	if lane.current.is_empty():
		# No product at all for a cancelled or paused job. Only a successful
		# BaseProcessor.work can set this short-lived presentation key.
		if w.has_meta("galley_result"):
			var receipt: Dictionary = w.get_meta("galley_result")
			var age: float = w._t - receipt.time
			if age >= 0.0 and age < 0.38 and w.position.is_equal_approx(receipt.position) and lane.output.has(receipt.item):
				if receipt.item == GameData.Item.FOOD:
					var counter := _room(w,feet,w.game.base.room_slot("mess"))
					var portions: int = mini(2,lane.output.count(GameData.Item.FOOD))
					Kitchen.serve(c,w,feet,h,counter,age,portions)
				else:
					var lifted := feet - Vector2(0,32 + smoothstep(0.0,0.2,age)*8)
					Side.draw(c,w,feet,h,1,"work",w._t,lifted-Vector2(9,0),lifted+Vector2(9,0))
					GameData.draw_item(c,receipt.item,lifted,0.43)
				return true
		return false
	var fraction := clampf(lane.progress / float(lane.current["time"]),0.0,1.0)
	if lane.current.get("id") == "cook":
		Kitchen.cook(c,w,feet,h,_room(w,feet,w.game.base.room_slot("mess")),fraction)
	else:
		Workshop.work(c,w,feet,h,_room(w,feet,w.game.base.room_slot("workshop")),lane,fraction)
	return true


static func _dine(c: CanvasItem, w, feet: Vector2, h: float, p: float, booth: Rect2) -> void:
	# The diner is framed by the opening at x=189..248. The bowl stays on
	# the table (art y=79), even while the chair settles and the diner nods.
	var lift := smoothstep(0.19,0.43,p) * (1.0-smoothstep(0.60,0.82,p))
	var sit := smoothstep(0.0,0.13,p) * (1.0-smoothstep(0.84,1.0,p))
	var nod := smoothstep(0.53,0.67,p) * (1.0-smoothstep(0.72,0.84,p))
	# Seat top lies on row 91, the seated hip nine sprite pixels above the
	# feet. Keep the hip there when a player moves the room to a taller deck.
	var seat_y := h*9.0/Side.STATURE - booth.size.y*21.0/112.0
	var actor := feet + Vector2(-1,seat_y-4.0*(1.0-sit)+1.5*nod).round()
	var bowl := Decor._at(booth,205,79) - Vector2(0,4)
	var mouth := actor + Vector2(-0.21,-0.56)*h
	# A shallow scoop from the left edge, then rotate by the wrist. Keep
	# the spoon shaft full length while it swings through vertical.
	var scoop := sin(smoothstep(0.00,0.23,p)*PI)
	var spoon := (bowl+Vector2(-3+3*scoop,-3+scoop)).lerp(mouth,lift).round()
	var fist := (spoon + Vector2.from_angle(lerpf(0.4,2.50,lift))*8.0).round()
	var hold := bowl + Vector2(6,1)
	Side.draw(c,w,actor,h,-1,"eat_back",p*CrewStatusDB.EAT_SECONDS,Vector2.INF,hold)
	var shade := Color("472426")
	c.draw_rect(Rect2(bowl+Vector2(-7,4),Vector2(15,2)),Color("30131d"))
	c.draw_circle(bowl,h*0.105,shade)
	c.draw_circle(bowl,h*0.082,Color("dda058"))
	c.draw_rect(Rect2(bowl-Vector2(7,4),Vector2(14,4)),Color("fff0c6"))
	c.draw_rect(Rect2(bowl-Vector2(5,4),Vector2(10,2)),Color("c15d28"))
	if p < 0.23:
		Decor._steam(c,bowl+Vector2.UP*4.0,w._t,2)
	# Keep the working arm on the visible left edge of the back pose. A full
	# right-to-left cross-body reach would hide the spoon behind the chair.
	var px := h / Side.STATURE
	var sleeve := actor + Vector2(-6,-16)*px
	Side._arm(c,sleeve,fist,px,Side.LOOKS[Side._id(w)],-1)
	c.draw_line(fist,spoon,shade,3.0)
	c.draw_line(fist,spoon,Color("f7dba0"),1.5)
	c.draw_rect(Rect2(spoon-Vector2(2,1),Vector2(4,3)),Color("ffe6ac"))
	c.draw_rect(Rect2(fist-Vector2(2,2),Vector2(4,4)),Side.skin(w))
	if p > 0.19 and p < 0.50:
		c.draw_rect(Rect2(spoon-Vector2(2,2),Vector2(4,2)),Color("ffc24b"))
