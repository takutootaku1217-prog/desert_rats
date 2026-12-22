class_name QuarryUI
extends CanvasLayer
const Sign := preload("res://ui/voyage/brass.gd")
var game
var _overlay: PanelContainer
var _legacy: VBoxContainer
var _guide: VBoxContainer
var _hint: Label
var _route: Button
var _guiding := false
var _backdrop: ColorRect
var _info: Label
var _go: Button
var _recall: Button
var _leave: Button
var _cancel: Button
var _range: Button
var _entry: Button
var _discard: Button
var _confirm: ColorRect
var _confirm_text: Label
var _confirm_yes: Button
var _confirm_no: Button
var _discard_snapshot := {}
var _report: ColorRect
var _report_text: Label

func _ready() -> void:
	layer = 27
	var buttons := CanvasLayer.new()
	buttons.layer = 12
	add_child(buttons)
	_entry = UIKit.button("採取地点 (G)", open)
	_entry.position = Vector2(1000, 514)
	_entry.custom_minimum_size = Vector2(272, 36)
	buttons.add_child(_entry)
	_backdrop = ColorRect.new()
	_backdrop.color = Color(0, 0, 0, 0.5)
	_backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_backdrop)
	_overlay = PanelContainer.new()
	_overlay.position = Vector2(230, 95)
	_overlay.custom_minimum_size = Vector2(820, 480)
	_overlay.add_theme_stylebox_override("panel", UIKit.box(Color("202329"), Color("636b7a"), 3, 18))
	add_child(_overlay)
	var box := VBoxContainer.new()
	_legacy = box
	box.add_theme_constant_override("separation", 14)
	_overlay.add_child(box)
	box.add_child(UIKit.lbl(QuarryDB.NAME, 24, UIKit.C_ACCENT))
	_info = UIKit.lbl("", 16)
	_info.custom_minimum_size = Vector2(775, 210)
	_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(_info)
	_range = UIKit.button("", func(): game.quarry.near_only = not game.quarry.near_only)
	box.add_child(_range)
	var row := HBoxContainer.new()
	box.add_child(row)
	_go = UIKit.button("この鉱床へ向かう", func(): game.quarry.select())
	_recall = UIKit.button("採取を切り上げ、全員帰還", func(): game.quarry.request_departure())
	_leave = UIKit.button("街道へ出発", func(): game.quarry.leave())
	for b in [_go, _recall, _leave]: row.add_child(b)
	row.add_child(UIKit.button("採取記録", func(): _report_text.text = game.quarry.report_text(); _report.show()))
	_cancel = UIKit.button("移動／帰還を取り消す", func(): game.quarry.cancel())
	box.add_child(_cancel)
	_discard = UIKit.button("残置品を放棄して出発…", _ask_discard)
	box.add_child(_discard)
	box.add_child(UIKit.button("閉じる (G / Esc)", close))
	_confirm = ColorRect.new()
	_confirm.color = Color(0, 0, 0, 0.8)
	_confirm.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_confirm)
	var panel := PanelContainer.new()
	panel.position = Vector2(250, 200)
	panel.custom_minimum_size = Vector2(780, 260)
	panel.add_theme_stylebox_override("panel", UIKit.box(Color("202329"), Color("bd7c67"), 3, 18))
	_confirm.add_child(panel)
	var confirm_box := VBoxContainer.new()
	confirm_box.add_theme_constant_override("separation", 20)
	panel.add_child(confirm_box)
	_confirm_text = UIKit.lbl("", 18)
	_confirm_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_confirm_text.custom_minimum_size = Vector2(720, 130)
	confirm_box.add_child(_confirm_text)
	_confirm_yes = UIKit.button("表示した品を捨てて出発", _do_discard)
	_confirm_no = UIKit.button("取り消す（捨てない）", func(): _confirm.hide(); _discard_snapshot.clear())
	confirm_box.add_child(_confirm_yes)
	confirm_box.add_child(_confirm_no)
	_report = ColorRect.new()
	_report.color = Color(0,0,0,0.8)
	_report.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_report)
	var report_panel := PanelContainer.new()
	report_panel.position = Vector2(250,145)
	report_panel.custom_minimum_size = Vector2(780,380)
	report_panel.add_theme_stylebox_override("panel", UIKit.box(Color("202329"),Color("636b7a"),3,18))
	_report.add_child(report_panel)
	var report_box := VBoxContainer.new()
	report_box.add_theme_constant_override("separation",18)
	report_panel.add_child(report_box)
	_report_text = UIKit.lbl("",18)
	_report_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_report_text.custom_minimum_size = Vector2(720,280)
	report_box.add_child(_report_text)
	report_box.add_child(UIKit.button("閉じる",func(): _report.hide()))
	close()

func _ask_discard() -> void:
	_discard_snapshot = game.quarry.loose.duplicate()
	if _discard_snapshot.is_empty() or not game.quarry.crew_ready_to_leave(): return
	_confirm_text.text = "次の残置品を捨てて街道へ出発します。取り戻せません。\n\n" + game.quarry.cargo_text() + "\n\n倉庫・作業場・仲間の荷物は捨てません。"
	_confirm_yes.disabled = false
	_confirm.show()

func _do_discard() -> void:
	if not game.quarry.discard_and_leave(_discard_snapshot):
		_confirm_text.text = "数量または帰還状況が変わりました。取り消して内容を確認し直してください。"
		_confirm_yes.disabled = true
		return
	_confirm.hide()
	_discard_snapshot.clear()

## G used to describe a mine belonging to a different world map. Keep that
## exact view for its original saves, including goods left by the ramp.
func has_field_guide() -> bool:
	return game.get_meta("quarry_winch_trial", false) and game.world.active and game.world.first_region() \
		and game.quarry.state == "road" and game.quarry.loose.is_empty() and game.quarry.last_report.is_empty()

func _build_guide() -> void:
	# Use the actual stop's four thumbnails and resource names. This is a
	# directory, not a duplicate picker with its own travel/recall logic.
	var atlas = load("res://bridge/field_atlas.gd")
	_guide = VBoxContainer.new()
	_guide.add_theme_constant_override("separation", 14)
	_overlay.add_child(_guide)
	var heading := HBoxContainer.new()
	_guide.add_child(heading)
	var title := Sign.text("どこで集める？", 26, Sign.GOLD)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	heading.add_child(title)
	heading.add_child(Sign.text("案内を読む間は一時停止", 17, Sign.MUTED))
	_hint = Sign.text("", 19)
	_guide.add_child(_hint)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 18)
	grid.add_theme_constant_override("v_separation", 10)
	_guide.add_child(grid)
	for i in 4:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 12)
		row.custom_minimum_size.x = 344
		grid.add_child(row)
		var thumb := TextureRect.new()
		thumb.texture = atlas.thumbnail(i)
		thumb.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		thumb.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		thumb.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		thumb.custom_minimum_size = Vector2(118, 58)
		row.add_child(thumb)
		var text := VBoxContainer.new()
		row.add_child(text)
		text.add_child(Sign.text(atlas.Titles[i], 20, atlas.Tints[i]))
		text.add_child(Sign.text(atlas.Riches[i], 18))
	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation", 18)
	_guide.add_child(actions)
	var back := Sign.button("戻る  Esc", "back", close, "plain")
	back.custom_minimum_size.x = 185
	actions.add_child(back)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	actions.add_child(spacer)
	_route = Sign.button("地図を見る", "map", _view_route, "gold")
	_route.custom_minimum_size.x = 248
	actions.add_child(_route)

func _at_station() -> bool:
	return game.world.phase == "stopped" and game.world.region == "c_quarry"

func _view_route() -> void:
	if not _guiding: return
	close()
	if _at_station():
		game.mine_arrival_gate.return_to_station()
	else:
		# No select_region, no departure and no replacement of a planned route.
		game.map_ui.open()

func _open_guide() -> void:
	# Leave field controls, other panels and confirmations to their owners.
	if get_tree().paused or game.game_over or not game.visible or game.has_open_management_panel(): return
	var gate = game.mine_arrival_gate
	if gate == null or gate.visible_state() != "idle" or gate.field != null: return
	if not _guide: _build_guide()
	var station := _at_station()
	_hint.text = "地図で「4つの採集地」を選び、駅に着いてから行き先を決めよう。"
	if station:
		_hint.text = "採集地の駅に停車中。駅で行き先を選べます。"
	elif game.world.phase != "stopped":
		_hint.text = "移動中です。採集地の駅に着いたら、行き先を選べます。"
	_route.text = "駅で行き先を見る" if station else "地図を見る"
	_legacy.hide()
	_guide.show()
	_overlay.add_theme_stylebox_override("panel", Sign.plate(Sign.BOARD, Sign.EDGE, 21))
	_overlay.custom_minimum_size = Vector2(760, 320)
	_overlay.reset_size()
	_overlay.position = ((Vector2(1280, 720) - _overlay.size) * 0.5).round()
	_backdrop.show()
	_overlay.show()
	# A brief look at the guide must not cost an encounter or arrival.
	_guiding = true
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().paused = true

func open() -> void:
	if has_field_guide():
		if not _guiding: _open_guide()
		return
	game.close_other_panels(self)
	_backdrop.show()
	_overlay.show()
	_refresh()

func close() -> void:
	_overlay.hide()
	_backdrop.hide()
	if _guiding:
		_guiding = false
		_guide.hide()
		_legacy.show()
		_overlay.position = Vector2(230, 95)
		_overlay.custom_minimum_size = Vector2(820, 480)
		_overlay.add_theme_stylebox_override("panel", UIKit.box(Color("202329"), Color("636b7a"), 3, 18))
		_overlay.reset_size()
		process_mode = Node.PROCESS_MODE_INHERIT
		get_tree().paused = false
	if _confirm != null: _confirm.hide()
	if _report != null: _report.hide()
	_discard_snapshot.clear()

func is_open() -> bool:
	return _overlay.visible

func _process(_delta: float) -> void:
	if _guiding: return
	_entry.text = "採取地点 (G)" if game.quarry.state == "road" else "採取地点 (G) ・ " + {"approach":"移動中", "parked":"停車中", "recall":"帰還待ち", "returning":"復帰中"}.get(game.quarry.state, "")
	if is_open(): _refresh()
	if _report.visible: _report_text.text = game.quarry.report_text()

func _refresh() -> void:
	var q = game.quarry
	_info.text = "%s\n\n鉱床残量：近場 %d ／ 奥の密集群 %d\n近場は短い往復。奥は歩く距離が長く、食料と休憩の準備が必要です。\n残量1から主素材1個。鉄鉱石（鉱床）にはピッケル（石のピッケル以上）が必要。鉱床では木材を採れません。鉄製道具の柄の木材は出発前に確保してください。上位道具ほど同じ時間で多く採れます。\n滞在中も食事・休憩・修理・天候は進みます。食材は自動補充されません。\n搬入口の残置：%s\n採取済みの分は再訪しても復活せず、未採取の残量を保持します（手動セーブに保存）。" % [q.status_text(), q.group_left("近場"), q.group_left("奥"), q.cargo_text()]
	_range.text = "採取範囲：近場のみ（押すと全体）" if q.near_only else "採取範囲：全体（押すと近場のみ）"
	_go.disabled = q.state != "road" or game.game_over or (game.world.active and (game.world.region != "old_mine" or game.world.phase != "stopped"))
	_go.tooltip_text = "地図で大鉱山入口へ到着すると利用できます" if _go.disabled else "鉱床へ向かう"
	_recall.disabled = q.state != "parked" or game.game_over
	_leave.disabled = not q.ready_to_leave() or game.game_over
	_discard.disabled = q.loose.is_empty() or not q.crew_ready_to_leave()
	_cancel.disabled = q.state not in ["approach", "recall"] or game.game_over

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if _guiding and event.keycode in [KEY_G, KEY_X, KEY_ESCAPE]:
			close()
			get_viewport().set_input_as_handled()
			return
		if event.keycode == KEY_G:
			if is_open(): close()
			else: open()
			if _guiding: get_viewport().set_input_as_handled()
		elif event.keycode == KEY_ESCAPE and is_open():
			if _report.visible:
				_report.hide()
			elif _confirm.visible:
				_confirm.hide()
				_discard_snapshot.clear()
			else: close()
