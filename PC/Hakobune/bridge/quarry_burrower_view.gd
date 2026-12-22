extends Node2D
## All geometry here is presentation-only; the session positions both nest and creature.
const Burrower = preload("res://bridge/quarry_burrower.gd")
const BODY := preload("res://assets/creatures/sand_burrower.png")
const OUTLINE := Color("#51362b")
const SAND := Color("#c39059")
const LIT := Color("#f0c887")
var enemy: Dictionary
var nest_offset := Vector2.ZERO

func sync(row: Dictionary, at: Vector2, nest: Vector2) -> void:
	enemy = row
	position = at
	nest_offset = nest - at
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	queue_redraw()

func _mound(p: Vector2, lift: float) -> void:
	var ridge := PackedVector2Array([
		p + Vector2(-24, 1), p + Vector2(-17, -3), p + Vector2(-11, -4 - lift),
		p + Vector2(-6, -5 - lift * 1.5), p + Vector2(-2, -3 - lift),
		p + Vector2(5, -5 - lift * 1.1), p + Vector2(12, -3 - lift * 0.7),
		p + Vector2(19, -2), p + Vector2(25, 2), p + Vector2(12, 5), p + Vector2(-10, 5)])
	draw_colored_polygon(ridge, SAND)
	draw_polyline(ridge, OUTLINE, 2.0)
	draw_line(ridge[1] + Vector2(1, 1), ridge[3] + Vector2(0, 1), LIT, 2.0)
	draw_line(ridge[4], ridge[6], LIT, 2.0)
	draw_line(p + Vector2(-5, 1), p + Vector2(-1, -2 - lift * 0.4), OUTLINE, 2)
	draw_line(p + Vector2(-1, -2 - lift * 0.4), p + Vector2(5, 0), OUTLINE, 2)
	draw_rect(Rect2(p + Vector2(24, 3), Vector2(4, 2)), SAND)
	draw_rect(Rect2(p + Vector2(-29, 3), Vector2(3, 2)), SAND)

func _ripples(t: float) -> void:
	for i in 2:
		var phase := fmod(t * 1.3 + i * 0.5, 1.0)
		var radius := 17.0 + phase * 21.0
		draw_set_transform(nest_offset, 0, Vector2(1, 0.36))
		draw_arc(Vector2.ZERO, radius, 0.1, 2.9, 16, Color(LIT, 0.85 * (1.0 - phase)), 3.0)
		draw_arc(Vector2.ZERO, radius, 3.25, 6.0, 16, Color(LIT, 0.85 * (1.0 - phase)), 3.0)
	draw_set_transform(Vector2.ZERO)

func _label(p: Vector2, text: String, color: Color) -> void:
	var font := GameData.font()
	var width := ceilf(font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x)
	var text_at := p + Vector2(-width * 0.5, -1)
	draw_rect(Rect2(text_at + Vector2(-5, -16), Vector2(width + 10, 21)), Color("30241be8"))
	draw_string(font, text_at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, color)

func _draw() -> void:
	if enemy.is_empty(): return
	var phase := str(enemy.burrow_phase)
	var t := float(enemy.phase_time)
	var lift := 0.0
	if phase == "warning":
		lift = 3.0 + minf(t / Burrower.WARNING_SECONDS, 1.0) * 5.0 + sin(t * 19.0) * 1.5
		_ripples(t)
	_mound(nest_offset, lift)
	if phase == "warning":
		_label(nest_offset + Vector2(0, -28), "砂が動く！", LIT)
		return
	if phase not in ["chase", "returning"]: return
	var reveal := clampf(t / 0.22, 0.0, 1.0) if phase == "chase" else clampf(nest_offset.length() / 20.0, 0.0, 1.0)
	var height := roundf(BODY.get_height() * reveal)
	if height > 0.0:
		var stride := floorf(absf(sin(t * 13.0)) * 2.0)
		draw_set_transform(Vector2(0, -stride), 0, Vector2(float(enemy.facing), 1))
		var frame := Rect2(0, 0, BODY.get_width(), height)
		draw_texture_rect_region(BODY, Rect2(-BODY.get_width() / 2.0, -height + 2.0, frame.size.x, frame.size.y), frame)
		draw_set_transform(Vector2.ZERO)
	if phase == "returning":
		_label(Vector2(0, -57), "巣へ戻る", LIT)
	else:
		_label(Vector2(0, -57), "砂掘りトゲムシ", Color("ffbb94"))
