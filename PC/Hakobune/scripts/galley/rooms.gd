extends RefCounted
## The empty kitchen and workshop contain no baked-in workers. The foreground
## counters are drawn again in front of the worker only during the matching job.
const DIR := "res://assets/galley/"
const SIZE := Vector2(256, 112)

static func layer(c: CanvasItem, r: Rect2, name: String) -> void:
	c.draw_texture_rect(GameData.tex(DIR + name + ".png"), r, false)


static func _at(r: Rect2, x: float, y: float) -> Vector2:
	return (r.position + r.size * Vector2(x, y) / SIZE).round()


static func _steam(c: CanvasItem, point: Vector2, t: float, count: int) -> void:
	for i in count:
		var p := fposmod(t * 0.85 + i * 0.618, 1.0)
		var at := point + Vector2(sin(p * 7.0 + i) * (3.0 + p * 3.0) + (i % 4 - 1.5) * 3, -p * 31.0)
		var size := Vector2(2, 2) + Vector2.ONE * floorf(p * 4.0)
		var tint := Color(1.0, 0.93, 0.77, (1.0 - p) * 0.62)
		c.draw_rect(Rect2(at.round(), size), tint)
		c.draw_rect(Rect2(at.round() + Vector2(2, -2), size), tint * Color(1,1,1,0.5))


static func _fill(c: CanvasItem, at: Vector2, ratio: float, light: Color) -> void:
	c.draw_rect(Rect2(at - Vector2(22, 2), Vector2(44, 5)), Color("241512"))
	c.draw_rect(Rect2(at - Vector2(21, 1), Vector2(roundf(ratio * 42), 2)), light)


static func draw_room(c: CanvasItem, base, slot: String, kind: String, rect: Rect2, t: float) -> void:
	var kitchen := kind == "mess"
	if kitchen:
		layer(c, rect, "galley")
		layer(c, rect, "counter")
		layer(c, rect, "chair")
	else:
		layer(c, rect, "forge")
		if base.has_facility("workbench"): layer(c, rect, "bench")
		if base.has_facility("parallel_bench"): layer(c, rect, "parallel")
		if base.has_facility("supply_cache"): layer(c, rect, "cache")
		if base.game and base.game.workshop_levels:
			var levels = base.game.workshop_levels
			preload("res://scripts/galley/tooling.gd").paint(c,rect,levels.level("workbench"),levels.level("furnace"))
	if base.processor == null:
		return
	var working := false
	for lane in base.processor.lanes():
		if lane.current.is_empty(): continue
		var room: String = base.room_slot("mess") if lane.current.get("id") == "cook" else ""
		if room.is_empty(): room = base.room_slot("workshop")
		if room != slot: continue
		var busy: bool = is_instance_valid(lane.worker) and lane.worker.pose == "work"
		var x: float = lane.worker.position.x if busy else lane.station_point(lane.current).x
		var inset := clampf(x - Rooms.floor_pos(slot, 0).x, 24, rect.size.x - 24)
		var ratio := clampf(lane.progress / lane.current["time"], 0.0, 1.0)
		_fill(c, rect.position + Vector2(inset, rect.size.y - 3), ratio, Color("7ff8b4") if busy else Color("e49531"))
		working = working or busy
	if kitchen:
		if working:
			_steam(c, _at(rect, 28, 64), t, 7)
			for i in 3:
				var h := 2.0 + sin(i * 2.6 + t * 19.0)
				c.draw_rect(Rect2(_at(rect, 20 + i * 7, 63 - h), Vector2(3, 2)), Color("fff08c"))
		var lamp := 0.7 + 0.17 * sin(6.2 * t)
		c.draw_rect(Rect2(_at(rect, 206, 34), Vector2(4, 4)), Color(1.0, 0.96, 0.7, lamp))
	else:
		_fire(c, rect, t, working)
		if not base.processor.orders.is_empty() and base.processor.only_blocked():
			c.draw_texture_rect(GameData.item_tex(GameData.Item.FUEL), Rect2(_at(rect, 216, 19), Vector2(19,19)), false)


static func _fire(c: CanvasItem, r: Rect2, t: float, hot: bool) -> void:
	for i in 7:
		var p := 0.5 + 0.5 * sin(i * 2.62 + floorf(t * 10.0))
		var h := 2 + roundi(p * (14 if hot else 4))
		var at := _at(r, 211 + 4 * i, 80)
		c.draw_rect(Rect2(at + Vector2(0, -h), Vector2(4, h)), Color("fb6c16"))
		c.draw_rect(Rect2(at + Vector2(0, -h * 0.67), Vector2(2, h * 0.67)), Color("ffed83"))
		if hot and p < 0.5:
			c.draw_rect(Rect2(at + Vector2(1,-10.0 - p * 22.0), Vector2(1,2)), Color("ffcd53"))


## Draw only the part occluding this actor. Do not mask a parallel worker.
static func front(c: CanvasItem, room: Rect2, name: String, x: float, radius: float) -> void:
	var texture := GameData.tex(DIR + name + ".png")
	var dst := room.intersection(Rect2(x - radius,room.position.y,radius*2.0,room.size.y))
	if not dst.has_area(): return
	var src := Rect2((dst.position - room.position) / room.size * SIZE, dst.size / room.size * SIZE)
	c.draw_texture_rect_region(texture,dst,src)
