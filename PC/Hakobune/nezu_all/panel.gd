extends CanvasLayer
## Controller and magnified cel backdrop. The hero in the field stays at 1.35.
const Sheets := preload("res://scenes/crew_motion/sheets.gd")
const DARK := Color("102d30fa")
const EDGE := Color("708c78")
const MILK := Color("fff2d4")
const GOLD := Color("ffcf75")
const MINT := Color("89edc9")
const LIGHT := Color("cae1d4")
const POSES := ["採掘","手採取","回避","被弾","待機","歩き","剣の構え","一振り"]
const EVENTS := ["F14  岩に当たる","F13  枝を拾う","F03  蹴り出し     F09  着地","F02  反動     F06  踏ん張り","呼吸","ひと足分の歩幅","剣を構える","F08  命中"]
const POSE_KEYS := [KEY_M,KEY_G,KEY_D,KEY_H,KEY_I,KEY_W,KEY_K,KEY_F]
const LABELS := ["正面","右斜め前","右向き","右斜め後ろ","後ろ","左斜め後ろ","左向き","左斜め前"]
var tour
var overlay := Node2D.new()
var font := SystemFont.new()
var pose := 0
var buttons := {
	KEY_TAB: Rect2(1060,18,198,54),
	KEY_SPACE: Rect2(22,647,148,51),
	KEY_LEFT: Rect2(176,647,66,51),
	KEY_RIGHT: Rect2(248,647,66,51),
	KEY_R: Rect2(320,647,103,51),
	KEY_0: Rect2(429,647,98,51),
}

func install(controller) -> void:
	layer = 100
	tour = controller
	font.font_names = PackedStringArray(["Noto Sans CJK JP","Yu Gothic UI","Meiryo","Noto Sans JP","Hiragino Sans"])
	font.font_weight = 500
	for i in Sheets.DIRECTIONS.size():
		buttons[KEY_1+i] = Rect2(246+102*i,18,96,54)
	for i in POSE_KEYS.size():
		buttons[POSE_KEYS[i]] = Rect2(536+91*i,647,85,51)
	add_child(overlay)
	overlay.draw.connect(_paint)

func sync(f: int) -> void:
	pose = f
	overlay.queue_redraw()

func _panel(r: Rect2, selected := false) -> void:
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color("174a42") if selected else DARK
	bg.border_color = MINT if selected else EDGE
	bg.set_border_width_all(2 if selected else 1)
	bg.set_corner_radius_all(9)
	overlay.draw_style_box(bg,r)

func _text(r: Rect2, text: String, px: int, ink: Color = MILK) -> void:
	var baseline := r.get_center().y + (font.get_ascent(px)-font.get_descent(px))*0.5
	overlay.draw_string(font,Vector2(r.position.x,roundf(baseline)),text,HORIZONTAL_ALIGNMENT_CENTER,r.size.x,px,ink)

func _button(key: int, label: String, selected := false) -> void:
	var r: Rect2 = buttons[key]
	_panel(r,selected)
	_text(r,label,18,MINT if selected else MILK)

func _paint() -> void:
	var h: int = tour.heading
	var a: int = tour.clip
	_panel(Rect2(798,111,458,442))
	_text(Rect2(803,113,170,62),POSES[a],27,GOLD)
	_text(Rect2(973,113,96,62),Sheets.DIRECTIONS[h],25,MINT)
	_text(Rect2(1069,113,178,62),LABELS[h],21)
	overlay.draw_rect(Rect2(802,175,450,312),Color("a2b6a1"))
	_text(Rect2(802,486,91,66),"F%02d" % pose,22,GOLD)
	_text(Rect2(893,486,352,66),EVENTS[a],20,LIGHT)
	if tour.movie:
		_panel(Rect2(22,20,330,54))
		_text(Rect2(26,20,144,54),"ネズ吉   D",22,GOLD)
		overlay.draw_rect(Rect2(170,32,2,30),EDGE)
		_text(Rect2(176,20,170,54),"翡翠の谷",21)
		return
	_panel(Rect2(22,18,218,54))
	_text(Rect2(22,18,218,54),"ネズ吉   D    /    8方向",20,GOLD)
	for i in Sheets.DIRECTIONS.size():
		_button(KEY_1+i,"%d    %s" % [i+1,Sheets.DIRECTIONS[i]],i == h)
	_button(KEY_TAB,"自動   %s    Tab" % ("ON" if tour.cycle else "OFF"),tour.cycle)
	_button(KEY_SPACE,"停止   Space" if tour.playing else "再生   Space",not tour.playing)
	_button(KEY_LEFT,"←")
	_button(KEY_RIGHT,"→")
	_button(KEY_R,"冒頭 R")
	_button(KEY_0,"通常 0" if tour.full else "全景 0")
	for i in POSE_KEYS.size():
		_button(POSE_KEYS[i],POSES[i],i == a)
	overlay.draw_rect(Rect2(28,705,1224,4),DARK)
	overlay.draw_rect(Rect2(28,705,roundf((tour.tick+1)*1224.0/tour.SECTION),4),MINT)
