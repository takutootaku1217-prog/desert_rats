extends CanvasLayer
## Draw only in this scene; map and original crew UI assets are not edited.
const DARK := Color("102d30f5")
const EDGE := Color("708c78")
const MILK := Color("fff2d4")
const GOLD := Color("ffcf75")
const MINT := Color("89edc9")
const LIGHT := Color("cae1d4")
const VERSIONS := ["現行", "焼き直し", "焼き直し＋ドット手直し"]
const POSES := ["立ち", "歩き", "剣の構え", "一振り"]
const FACING := ["斜め前   SE", "斜め後ろ   NE"]

var comparison
var overlay := Node2D.new()
var font := SystemFont.new()
var row := 0
var pose := Vector2i.ZERO
var buttons := {
	KEY_1: Rect2(320,18,160,54),
	KEY_2: Rect2(488,18,210,54),
	KEY_3: Rect2(706,18,334,54),
	KEY_TAB: Rect2(1048,18,212,54),
	KEY_SPACE: Rect2(22,647,212,51),
	KEY_LEFT: Rect2(242,647,124,51),
	KEY_RIGHT: Rect2(374,647,124,51),
	KEY_R: Rect2(506,647,170,51),
	KEY_0: Rect2(684,647,182,51),
}

func install(controller) -> void:
	layer = 100
	comparison = controller
	font.font_names = PackedStringArray(["Noto Sans CJK JP","Yu Gothic UI","Meiryo","Noto Sans JP","Hiragino Sans"])
	font.font_weight = 500
	add_child(overlay)
	overlay.draw.connect(_paint)

func sync(direction: int, frame: Vector2i) -> void:
	row = direction
	pose = frame
	overlay.queue_redraw()

func _panel(r: Rect2, selected := false) -> void:
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color("174a42") if selected else DARK
	bg.border_color = MINT if selected else EDGE
	bg.set_border_width_all(2 if selected else 1)
	bg.set_corner_radius_all(9)
	overlay.draw_style_box(bg, r)

func _text(r: Rect2, text: String, px: int, ink: Color = MILK) -> void:
	var baseline := r.get_center().y + (font.get_ascent(px)-font.get_descent(px))*0.5
	overlay.draw_string(font, Vector2(r.position.x, roundf(baseline)), text, HORIZONTAL_ALIGNMENT_CENTER, r.size.x, px, ink)

func _button(key: int, label: String, selected := false) -> void:
	var r: Rect2 = buttons[key]
	_panel(r, selected)
	_text(r, label, 19, MINT if selected else MILK)

func _paint() -> void:
	var v: int = comparison.variant
	var focus: String = FACING[row] + "    /    " + POSES[pose.x]
	if comparison.movie:
		_panel(Rect2(22,20,370,54))
		_text(Rect2(26,20,52,54), "ABC"[v], 26, GOLD)
		overlay.draw_rect(Rect2(81,32,2,30), EDGE)
		_text(Rect2(86,20,302,54), VERSIONS[v], 21)
		_panel(Rect2(948,20,310,54))
		_text(Rect2(948,20,310,54), focus, 20, MINT)
		return
	_panel(Rect2(22,18,290,54))
	_text(Rect2(22,18,290,54), "翡翠の谷    /    ネズ吉", 22, GOLD)
	for i in 3:
		var key: int = [KEY_1, KEY_2, KEY_3][i]
		_button(key, "%d    %s   %s" % [i+1, "ABC"[i], VERSIONS[i]], i == v)
	_button(KEY_TAB, "自動切替   %s   Tab" % ("ON" if comparison.cycle else "OFF"))
	_button(KEY_SPACE, "一時停止   Space" if comparison.playing else "再生   Space", not comparison.playing)
	_button(KEY_LEFT, "←  戻す")
	_button(KEY_RIGHT, "送る  →")
	_button(KEY_R, "最初から   R")
	_button(KEY_0, "通常の引き   0" if comparison.full else "全景   0")
	_panel(Rect2(874,647,386,51))
	_text(Rect2(876,647,290,51), focus, 18, LIGHT)
	_text(Rect2(1166,647,90,51), "F%02d" % pose.y, 20, GOLD)
	overlay.draw_rect(Rect2(28,705,1224,4), DARK)
	overlay.draw_rect(Rect2(28,705,roundf((comparison.tick+1)*1224.0/comparison.DURATION),4), MINT)
