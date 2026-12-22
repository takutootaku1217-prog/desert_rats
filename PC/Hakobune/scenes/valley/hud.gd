extends Node2D
## Screen-space controls, deliberately independent of the field camera.

const View := preload("view.gd")
const FONT := preload("art/relay-jp.otf")
const INK := Color("142f32f5")
const CREAM := Color("fff6db")
const GOLD := Color("ffcf75")
const MINT := Color("99e9ca")
const EDGE := Color("6c8b76")
const STOP := Rect2(386,654,94,46)
const TOOLS := {
	"全体": Rect2(984,654,68,46),
	"追う": Rect2(1058,654,76,46),
	"−": Rect2(1140,654,54,46),
	"＋": Rect2(1200,654,54,46),
}
@onready var game = $"../.."

func _can_stop() -> bool:
	return game.controlled.task != game.Task.IDLE and not game.controlled.held


func press(pos: Vector2) -> bool:
	for label in TOOLS:
		if TOOLS[label].has_point(pos):
			match label:
				"全体": game.zoom(0,game.SIZE*0.5)
				"追う": game.zoom(3,game.SIZE*0.5,true)
				"−": game.zoom(game.zoom_index-1,game.SIZE*0.5,game.follow)
				"＋": game.zoom(game.zoom_index+1,game.SIZE*0.5,game.follow)
			return true
	if _can_stop() and STOP.has_point(pos):
		game.stop()
		return true
	return Rect2(22,20,178,54).has_point(pos) or Rect2(964,20,290,54).has_point(pos) or Rect2(22,654,356,46).has_point(pos)


func _panel(r: Rect2, fill := INK, edge := EDGE) -> void:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = edge
	style.set_border_width_all(1)
	style.set_corner_radius_all(9)
	style.shadow_size = 3
	style.shadow_offset = Vector2(0,2)
	style.shadow_color = Color("18212666")
	draw_style_box(style,r)


func _text(p: Vector2, value: String, size: int, color := CREAM) -> void:
	var shown:=value.replace("回収目標","集める").replace("加工室","加工場").replace("鉄露頭","鉄の岩").replace("硬い露頭","硬い岩").replace("入庫すると","届けると").replace("入庫が必要","必要").replace("入庫中","舟に運ぶ途中").replace("回収目標","集める").replace("集荷箱","荷物の箱").replace("入庫完了","舟に届けた").replace("入庫","お届け").replace("加工室","加工場").replace("移動不可","通れません").replace("退避","避難").replace("閉塞","通れない")
	draw_string(FONT,p,shown,HORIZONTAL_ALIGNMENT_LEFT,-1,size,color)


func _button(r: Rect2, label: String, active: bool) -> void:
	var hover := r.has_point(get_global_mouse_position())
	_panel(r, GOLD if active else (Color("275350") if hover else INK), CREAM if hover else Color("8fb4a9"))
	var size := 23 if label.length() == 1 else (20 if r.size.x>=300 else 17)
	while size>13 and FONT.get_string_size(label,HORIZONTAL_ALIGNMENT_LEFT,-1,size).x>r.size.x-9:size-=1
	var width := FONT.get_string_size(label,HORIZONTAL_ALIGNMENT_LEFT,-1,size).x
	_text(r.get_center()+Vector2(-width*0.5,size*0.37),label,size,INK if active else CREAM)


func _header() -> void:
	_panel(Rect2(22,20,178,54))
	# A pair of peaks over the river.
	draw_polyline([Vector2(36,52),Vector2(47,34),Vector2(58,52)],GOLD,3,true)
	draw_polyline([Vector2(53,43),Vector2(59,36),Vector2(69,52)],GOLD,3,true)
	draw_line(Vector2(36,57),Vector2(69,57),MINT,2)
	draw_line(Vector2(44,61),Vector2(59,61),MINT,1)
	if "grove" in game and game.grove: _text(Vector2(79,54),"巨樹の森床",19)
	elif "tidal" in game and game.tidal: _text(Vector2(79,54),"白潮の干潟",19)
	elif "wind" in game and game.wind: _text(Vector2(79,54),"風鳴りの段丘",18)
	else: _text(Vector2(83,55),"翡翠の谷",23)
	_panel(Rect2(964,20,290,54))
	_text(Vector2(980,53),"舟の倉庫",16,MINT)
	for i in range(2):
		var x := 1067 + i * 94
		draw_texture_rect(View.ART["wood" if i == 0 else "stone"],Rect2(x,33,32,27),false)
		_text(Vector2(x+39,55),str(game.warehouse.count(game.WOOD if i == 0 else game.STONE)),22)


func _status() -> String:
	if game.clock < game.message_until:
		return game.message
	var s = game.controlled.target
	match game.controlled.task:
		game.Task.GO:
			return "%sへ移動中" % s.title() if s else "移動中"
		game.Task.WORK:
			return "%s中　耐久 %d / %d" % [s.action(),s.hp,s.maximum]
		game.Task.PICK:
			return "%sを拾っています" % s.title()
		game.Task.HAUL:
			return ("集荷箱へ　%s ×%d" if game.has_method("cart_path") and game.relay.box_bound(game.controlled) else "舟へ運搬中　%s ×%d") % [GameData.ITEM_NAMES[game.controlled.held.item],game.controlled.held.amount]
	return "木・岩・落ちている物を選択"


func _hint(s) -> void:
	var p: Vector2 = game.to_global(s.rect().get_center() - Vector2(0,s.rect().size.y/2))
	var label: String = "%s　%s" % [s.title(),s.action()]
	if s.maximum:
		label += "  %d/%d" % [s.hp,s.maximum]
	else:
		label += "  ×%d" % s.amount
	var width := FONT.get_string_size(label,HORIZONTAL_ALIGNMENT_LEFT,-1,15).x + 26
	var left := clampf(p.x-width*0.5,8,1272-width)
	var top := maxf(8,p.y-46)
	if top < 78 and (left < 210 or left+width > 960):
		top = 78
	_panel(Rect2(left,top,width,34),INK,GOLD)
	_text(Vector2(left+13,top+23),label,15)


func _draw() -> void:
	_header()
	var pos := get_global_mouse_position()
	var spot = game.at(game.to_local(pos))
	if spot and not (has_method("over_ui") and call("over_ui",pos)) and not game.controlled.held and not game.dragged and pos.y < 646:
		_hint(spot)
	_panel(Rect2(22,654,356,46))
	_text(Vector2(32,684),game.controlled.label,16,GOLD)
	draw_line(Vector2(85,665),Vector2(85,689),EDGE,1)
	var status := _status()
	var size:=16
	while size>12 and FONT.get_string_size(status,HORIZONTAL_ALIGNMENT_LEFT,-1,size).x>270:size-=1
	if FONT.get_string_size(status,HORIZONTAL_ALIGNMENT_LEFT,-1,size).x>269:
		if status.length()>22:status=status.substr(0,21)+"…"
	_text(Vector2(96,683),status,size)
	if _can_stop():
		_button(STOP,"止める",false)
	for label in TOOLS:
		_button(TOOLS[label],label, (label == "全体" and game.zoom_index == 0) or
				(label == "追う" and game.follow))
