class_name ViewSwitchUI
extends CanvasLayer
## 外装 ⇄ 内装の切り替え（右のボタン列の上の [外装 (O)] [内装 (I)]。Oキー・Iキー）。UIは増やさず、いま見ている側が光る。
## 中身は scripts/base_view.gd。ここはボタンとキーだけ（ゲームの状態には触れない）。見た目は検証用で、後で変える前提。

var game
var _b_ext: Button
var _b_int: Button


func _ready() -> void:
	layer = 12                                        # 右のボタンは低い層（ほかの画面を開いたとき、その下に隠れる）
	_b_ext = UIKit.button("外装 (O)", func(): game.base_view.set_mode(BaseView.Mode.EXTERIOR))
	_b_int = UIKit.button("内装 (I)", func(): game.base_view.set_mode(BaseView.Mode.INTERIOR))
	for i in 2:
		var b: Button = [_b_ext, _b_int][i]
		b.position = Vector2(1000 + i * 140, 208)
		b.custom_minimum_size = Vector2(132, 34)
		b.alignment = HORIZONTAL_ALIGNMENT_CENTER
		add_child(b)
	_refresh(BaseView.START_MODE)
	if game != null and game.base_view != null:
		game.base_view.changed.connect(_refresh)


## いま見ている側を光らせる
func _refresh(m: int) -> void:
	UIKit.style(_b_ext, m == BaseView.Mode.EXTERIOR)
	UIKit.style(_b_int, m == BaseView.Mode.INTERIOR)


func _input(event: InputEvent) -> void:
	# Keep these view shortcuts available after a modal button has held keyboard
	# focus.  The customization panel can be closed with Esc/V, then O/I must
	# still immediately return to the exterior/interior without relying on focus.
	if _apply_view_shortcut(event):
		get_viewport().set_input_as_handled()


## Retained for direct regression coverage and old callers.  Real keyboard
## input is claimed in _input above so a focused modal cannot swallow O/I.
func _unhandled_input(event: InputEvent) -> void:
	_apply_view_shortcut(event)


func _apply_view_shortcut(event: InputEvent) -> bool:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode not in [KEY_I, KEY_O]: return false
		# Searching for names or dismissing a shop must not change the view behind it.
		if game.get_meta("quarry_winch_trial",false):
			if game.has_open_management_panel():return false
			if game.mine_arrival_gate!=null and game.mine_arrival_gate.visible_state()!="idle":return false
		if game.get_meta("quarry_winch_trial",false) and preload("res://scripts/travel_lane_presentation.gd").active(game):
			if event.keycode in [KEY_I, KEY_O]:
				if game.travel_hud._modal_open(): return false
				game.base_view.set_travel_cabin(event.keycode == KEY_I)
				return true
		if event.keycode == KEY_O:
			game.base_view.set_mode(BaseView.Mode.EXTERIOR)
			return true
		elif event.keycode == KEY_I:
			game.base_view.set_mode(BaseView.Mode.INTERIOR)
			return true
	return false
