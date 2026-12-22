extends Node2D
## The shelf, stair treads and wheel tracks share the hauling graph's endpoints.
## Their apparent height is entirely beneath the workers' existing foot positions.
const Routes := preload("res://bridge/quarry_terrace_routes.gd")
const CLIFF := preload("res://assets/canyon_recovery/v2/cliff_module.png")
const GROUND := preload("res://assets/environment/ground.png")
const ORE := preload("res://scenes/quarry_8dir/art/ore.png")
const INK := Color("53383a")
const LIGHT := Color("eab47a")
const TREAD := Color("c48b62")
const TILE_TINT := Color("eac5a3")

func refresh() -> void:
	visible = get_parent().session != null and get_parent().session.get("terrace") != null
	if visible: queue_redraw()

func _mapped(hub, route: Array) -> PackedVector2Array:
	var result := PackedVector2Array()
	for point: Vector2 in route: result.append(hub.map_point(point))
	return result

func _draw() -> void:
	var hub = get_parent()
	if hub.session == null or hub.session.get("terrace") == null: return
	var stairs := _mapped(hub, Routes.STAIRS)
	var ramp := _mapped(hub, Routes.RAMP)
	var shelf := _mapped(hub, Routes.SHELF)
	_draw_ledge(stairs[2], ramp[3], shelf[-1])
	_track(stairs, 23, Color("a67a56"))
	_draw_ramp(ramp)
	_track(shelf, 20, Color("c19569"))
	_draw_stairs(stairs[1], stairs[2])
	var status: Dictionary = hub.session.terrace_status()
	var bot: Dictionary = hub.session.haul_bot_status()
	var active := ramp if status.ramp or status.cart or bot.get("source", "") == "upper" else stairs
	var direction := active[0].direction_to(active[1])
	var mark := active[0].lerp(active[1], 0.36)
	for offset in [0, 9]:
		var tip: Vector2 = mark + direction * offset
		draw_polyline(PackedVector2Array([tip - direction * 5 + direction.orthogonal() * 4,
			tip, tip - direction * 5 - direction.orthogonal() * 4]), Color("ffe39b"), 2)
	_sign(stairs[1] + Vector2(-34, 1), "徒歩階段")
	_sign(ramp[1] + Vector2(32, 8), "広い坂")
	_draw_ore(shelf[-1], hub.session.terrace.left)

func _draw_ledge(stair: Vector2, crest: Vector2, source: Vector2) -> void:
	var lip := PackedVector2Array([
		stair + Vector2(-100, -50), stair + Vector2(-75, -22), stair + Vector2(-52, -19),
		stair + Vector2(-41, -9), stair + Vector2(-19, -7), stair + Vector2(5, 1),
		stair + Vector2(29, -1), stair + Vector2(48, -11), stair + Vector2(72, -13),
		crest + Vector2(-26, 7), crest + Vector2(-8, 1), crest + Vector2(17, 3),
		crest + Vector2(47, -13), crest + Vector2(64, -34)])
	var top := lip.duplicate()
	top.append_array(PackedVector2Array([crest + Vector2(31, -58), crest + Vector2(-17, -62),
		source + Vector2(58, -29), source + Vector2(16, -36), source + Vector2(-37, -27),
		source + Vector2(-67, -7)]))
	var foot := PackedVector2Array()
	for i in lip.size():
		foot.append(lip[i] + Vector2(4, 34 + (i * 3) % 6))
	for i in foot.size() - 1:
		var offset := Vector2(3, 8)
		draw_colored_polygon(PackedVector2Array([foot[i], foot[i + 1], foot[i + 1] + offset, foot[i] + offset]), Color("6741399c"))
	for i in lip.size() - 1:
		var a := lip[i]
		var b := lip[i + 1]
		var c := foot[i + 1]
		var d := foot[i]
		var face := [Color("9b604a"), Color("a4694a"), Color("855347"), Color("b27754")][i % 4] as Color
		var quad := PackedVector2Array([a, b, c, d])
		draw_colored_polygon(quad, face)
		var u := 75.0 + float((i * 24) % 160)
		var end_u := u + a.distance_to(b)
		var uv_a := Vector2(u, 27.0 + u * 0.28)
		var uv_b := Vector2(end_u, 27.0 + end_u * 0.28)
		var uv := PackedVector2Array()
		for sample in [uv_a, uv_b, uv_b + Vector2(0,32), uv_a + Vector2(0,32)]:
			uv.append(sample / CLIFF.get_size())
		draw_polygon(quad, PackedColorArray([TILE_TINT]), uv, CLIFF)
		draw_line(d, c, INK, 3)
		if i % 2 == 1:
			draw_polyline(PackedVector2Array([a + Vector2(3,5), a.lerp(d,0.44) + Vector2(1,0),
				a.lerp(d,0.61) + Vector2(6,0), d + Vector2(3,-2)]), INK.lightened(0.08), 2)
	var top_uv := PackedVector2Array()
	for p in top:
		var x := p.x - source.x + 80
		var y := clampf((p.y - source.y + 90) * 0.24, 3, 42)
		top_uv.append(Vector2(x,y) / GROUND.get_size())
	draw_polygon(top, PackedColorArray([Color("f2d6ab")]), top_uv, GROUND)
	draw_polyline(lip, Color("624438"), 5)
	draw_polyline(lip, Color("f3cb91"), 2)
	for i in 34:
		var p := source + Vector2(-40 + (i * 53) % 244, -18 + (i * 29) % 121)
		if not Geometry2D.is_point_in_polygon(p, top): continue
		var u := 83 + (i * 9) % 142
		var chip := Rect2(u, 14 + u * 0.28, 7 + i % 8, 4)
		draw_texture_rect_region(CLIFF, Rect2(p, chip.size), chip, Color("e3bb8790"))
		draw_line(p + Vector2(1,5), p + Vector2(3 + i % 4,4), Color("ab805c"), 1)

func _track(points: PackedVector2Array, width: float, fill: Color) -> void:
	draw_polyline(points, INK, width + 3)
	draw_polyline(points, fill, width)

func _draw_ramp(points: PackedVector2Array) -> void:
	var shadow := PackedVector2Array()
	for p in points: shadow.append(p + Vector2(2, 4))
	draw_polyline(shadow, Color("885c45"), 40)
	_track(points, 37, Color("c79669"))
	for i in points.size() - 1:
		var a := points[i]
		var b := points[i + 1]
		var forward := a.direction_to(b)
		var side := forward.orthogonal()
		for offset in [-9.0, 9.0]:
			var shift: Vector2 = side * offset
			draw_line(a + shift, b + shift, Color("a57856"), 3)
			for n in range(10, int(a.distance_to(b)) - 8, 20):
				var mark: Vector2 = a + forward * n + shift
				draw_line(mark, mark + forward * 7, Color("835c48"), 2)
		if i > 0:
			for t in [0.22, 0.68]:
				var rail: Vector2 = a.lerp(b, t) + side * 21
				draw_line(rail, rail + Vector2(1,-8), INK, 3)
				draw_line(rail + Vector2(0,-8), rail + Vector2(3,-8), LIGHT, 2)

func _draw_stairs(foot: Vector2, top: Vector2) -> void:
	var side := foot.direction_to(top).orthogonal() * 17
	for i in range(10, 0, -1):
		var low := foot.lerp(top, (i - 1) / 10.0)
		var high := foot.lerp(top, i / 10.0)
		draw_colored_polygon(PackedVector2Array([low - side, low + side, high + side, high - side]), TREAD if i % 2 else Color("d3a174"))
		if i % 3 == 1:
			draw_line(low + side * 0.3, high + side * 0.34, Color("92664e"), 1)
	for i in range(10):
		var lip := foot.lerp(top, i / 10.0)
		draw_line(lip - side + Vector2(0,3), lip + side + Vector2(0,3), INK, 3)
		draw_line(lip - side, lip + side, LIGHT, 2)

func _sign(at: Vector2, caption: String) -> void:
	var font := GameData.font()
	var width := ceilf(font.get_string_size(caption, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x)
	draw_line(at, at + Vector2(0,-10), INK, 3)
	var board := Rect2(at + Vector2(-width / 2 - 5,-28), Vector2(width + 10,20))
	draw_rect(board, INK)
	draw_rect(board.grow(-1), Color("604836"))
	draw_string(font, board.position + Vector2(5,15), caption, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color("ffe5b5"))

func _draw_ore(at: Vector2, count: int) -> void:
	var offsets := [Vector2(-17,-7),Vector2(-6,-12),Vector2(12,-8),Vector2(-11,1),Vector2(5,1),Vector2(-2,-4)]
	for i in mini(count, offsets.size()):
		var p: Vector2 = at + offsets[i]
		draw_texture_rect(ORE, Rect2(p - Vector2(12,15), Vector2(26,26)), false)
	_sign(at + Vector2(70,-7), "上段　鉄鉱石 ×%d" % count)
