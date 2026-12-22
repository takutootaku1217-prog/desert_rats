class_name CrewDetailUI
extends CanvasLayer
## 仲間の管理画面。通常HUDの仲間ボタン（またはCキー）で開閉する。
## 左: 顔つきメンバー一覧と部署フィルター / 右: 固定ヘッダー＋用途別タブ。
## 概要 / 装備・荷物 / 仕事・能力へ整理し、部署の解放情報は別タブに残す。

var game
var _worker
var _filter := -1                # -1 = 全員、それ以外は GameData.Field
var _tab := 0                    # 0 = 概要、1 = 装備・荷物、2 = 仕事・能力、3 = 部署
var _overlay: Control
var _dept_btns := {}             # 旧UI互換の予約。部署の入口はフィルターと「部署」タブへ移した。
var _filter_select: OptionButton
var _tab_btns: Array = []
var _picker: CrewPicker
var _scroll: ScrollContainer
var _body: VBoxContainer
var _live := {}                  # 毎回更新する表示
var _header := {}                # タブ切替でも残る個体ヘッダー
const Brass := preload("res://ui/voyage/brass.gd")
var _group: Button
var _clock: Label
var _hint_line: Label
const FOCUS_HINT := "名前を押すとその人の情報が開きます。"
var _jump: Button
const Comparison := preload("res://ui/craftdesk/comparison.gd")
const DeskPanels := preload("res://ui/craftdesk/panels.gd")
var _timer := 0.0


func _ready() -> void:
	# 開く入口は通常HUDに集約し、管理画面は他の管理画面より上に置く。
	layer = 27

	_overlay = Control.new()
	_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_overlay.visible = false
	add_child(_overlay)
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.6)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.gui_input.connect(func(ev):
		if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
			close())
	_overlay.add_child(dim)
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", Brass.plate(Brass.BOARD, Brass.EDGE, 12))
	panel.position = Vector2(20, 14)
	panel.custom_minimum_size = Vector2(1240, 692)
	_overlay.add_child(panel)
	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 8)
	panel.add_child(root)
	var top := HBoxContainer.new()
	root.add_child(top)
	top.add_theme_constant_override("separation", 14)
	top.add_child(_badge("crew"))
	var title := Brass.text("仲間の管理", 23, Brass.GOLD)
	title.custom_minimum_size.x = 240
	top.add_child(title)
	_hint_line = Brass.text(FOCUS_HINT, 17, Brass.MUTED)
	_hint_line.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_hint_line.clip_text = true
	_hint_line.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	top.add_child(_hint_line)
	_clock = Brass.text("", 16, Brass.MINT)
	top.add_child(_clock)
	top.add_child(Brass.button("戻る (C / Esc)", "back", close, "plain"))
	var cols := HBoxContainer.new()
	cols.add_theme_constant_override("separation", 14)
	cols.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_child(cols)

	# 左: 顔つきメンバー一覧（複数選択）。部署の常設列をなくし、個人カードの幅を確保する。
	var members := VBoxContainer.new()
	members.custom_minimum_size = Vector2(278, 0)
	members.size_flags_vertical = Control.SIZE_EXPAND_FILL
	members.add_theme_constant_override("separation", 5)
	cols.add_child(members)
	var filter_row := HBoxContainer.new()
	filter_row.add_theme_constant_override("separation", 5)
	members.add_child(filter_row)
	filter_row.add_child(Brass.text("部署", 17, Brass.MUTED))
	_filter_select = OptionButton.new()
	_filter_select.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_filter_select.fit_to_longest_item = false
	_style_choice(_filter_select)
	# -1 is an automatic ID in OptionButton. Map index 0 back to 'all'.
	_filter_select.item_selected.connect(func(index): _set_filter(-1 if index == 0 else _filter_select.get_item_id(index)))
	filter_row.add_child(_filter_select)
	_picker = CrewPicker.new()
	_picker.set_compact(true)
	_picker.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_picker.source = func(): return _members(_filter)
	_picker.number_source = func(w): return game.crew_alerts.number_of(w) if game.crew_alerts != null else 0
	_picker.focused.connect(_select)
	_picker.selection_changed.connect(_on_selection_changed)
	members.add_child(_picker)
	var note := _wrapped_label("まとめて配属する人や救助役は、左の四角で選びます。", 16, Brass.MUTED)
	note.size_flags_horizontal = Control.SIZE_FILL
	members.add_child(note)
	_group = Brass.button("まとめて配属", "crew", func(): _set_tab(2))
	_group.name = "BatchTab"
	members.add_child(_group)

	# 右: タブ + タブ切替でも消えない個体ヘッダー + 個体の詳細
	var right := VBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.add_theme_constant_override("separation", 6)
	cols.add_child(right)
	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 4)
	right.add_child(tabs)
	var i := 0
	for name in ["ようす", "装備・荷物", "仕事・能力", "部署一覧"]:
		var idx := i
		var tb := Brass.button(name, ["crew","load","work","guide"][idx], func(): _set_tab(idx), "plain")
		tb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tabs.add_child(tb)
		_tab_btns.append(tb)
		i += 1
	_jump = Brass.button("採取道具へ", "guide", _jump_section, "sea", 17)
	_jump.name = "SectionLink"
	_jump.custom_minimum_size.x = 152
	tabs.add_child(_jump)
	_build_detail_header(right)
	_scroll = ScrollContainer.new()
	_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	right.add_child(_scroll)
	_body = VBoxContainer.new()
	_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_body.add_theme_constant_override("separation", 6)
	_scroll.add_child(_body)
	_scroll.get_v_scroll_bar().value_changed.connect(func(value): _update_jump(value))


func _section_y() -> int:
	# Shorter panels (for example when combat jobs are hidden) end before
	# the anchor could reach the top. Treat that end as the return point.
	var bar := _scroll.get_v_scroll_bar()
	return clampi(roundi(_live.jump.position.y), 0, maxi(0, roundi(bar.max_value - bar.page)))


func _update_jump(value: float) -> void:
	_jump.visible = _tab in [1, 2] and _live.has("jump")
	if _jump.visible:
		_jump.text = "上へ戻る" if value >= _section_y() - 20 else ("採取道具へ" if _tab == 1 else "採取・能力へ")


func _jump_section() -> void:
	if not _live.has("jump"):
		return
	var y := _section_y()
	_scroll.scroll_vertical = 0 if _scroll.scroll_vertical >= y - 20 else y


func _action_hint(b: Button) -> void:
	_hint_line.text = b.tooltip_text if b and not b.tooltip_text.is_empty() else FOCUS_HINT
	_hint_line.add_theme_color_override("font_color", Brass.GOLD if b and b.disabled else Brass.MUTED)


func _badge(key: String) -> TextureRect:
	var stamp := TextureRect.new()
	stamp.texture = Brass.icon(key)
	stamp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	stamp.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	stamp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return stamp


func _style_choice(choices: OptionButton) -> void:
	Brass.dress(choices, "", "plain", 17)
	choices.alignment = HORIZONTAL_ALIGNMENT_LEFT
	choices.custom_minimum_size.y = 44
	choices.add_theme_font_override("font", GameData.font())
	var popup := choices.get_popup()
	popup.add_theme_font_override("font", GameData.font())
	popup.add_theme_font_size_override("font_size", 18)
	popup.add_theme_constant_override("v_separation", 13)
	popup.add_theme_stylebox_override("panel", Brass.plate(Brass.DARK, Brass.EDGE, 9))


func _select_group_hint() -> void:
	var n := _picker.selected_list().size()
	_group.disabled = n == 0
	_group.text = "%d人の部署を選ぶ" % n if n else "まとめて配属"
	_group.tooltip_text = "チェックした人の部署を選ぶ画面を開きます" if n else "名前の左にチェックを付けます"


# ---------------------------------------------------------------- 開閉
func toggle() -> void:
	if _overlay.visible:
		close()
	else:
		if game.workers.is_empty():
			_worker = null
			_picker.focus_worker = null
			_refresh_all()
			return
		# 管理画面内の閲覧対象と、画面側の選択は別。開くときは現在の選択を表示する。
		for w in game.workers:
			if w.selected:
				_worker = w
				break
		if not is_instance_valid(_worker) or not game.workers.has(_worker):
			_worker = game.workers[0]
		open_worker(_worker)


## 方針画面等から個体情報を開く。世界側の選択・追従先・一括チェックは変更しない。
func open_worker(w) -> void:
	if not is_instance_valid(w) or not game.workers.has(w):
		return
	game.close_other_panels(self)
	_overlay.visible = true
	_worker = w
	_tab = 0
	_normalize_filter()
	if _filter >= 0 and w.dept != _filter:
		_filter = -1
	_picker.focus_worker = w
	_refresh_all()


func close() -> void:
	_overlay.visible = false


## Direct route from the road equipment guide. Let the layout containers
## measure all rows before moving to the tool section, and discard a stale
## request if the player has already selected another person or page.
func open_tools(w) -> void:
	open_worker(w)
	if not _overlay.visible or _worker != w:return
	_set_tab(1)
	var wanted = _live.get("jump")
	if wanted == null:return
	await get_tree().process_frame
	if not is_inside_tree():return
	await get_tree().process_frame
	if _overlay.visible and _worker == w and _tab == 1 and is_instance_valid(wanted) and _live.get("jump") == wanted:
		_scroll.scroll_vertical = _section_y()
		_update_jump(_scroll.scroll_vertical)


func show_worker(w) -> void:
	_worker = w
	if _overlay != null and _overlay.visible:
		_tab = 0
		if _filter >= 0 and w.dept != _filter:
			_filter = -1
		_picker.focus_worker = w
		_refresh_all()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_C:
			get_viewport().set_input_as_handled()
			toggle()
		elif event.keycode == KEY_ESCAPE and _overlay.visible:
			get_viewport().set_input_as_handled()
			close()


func _process(delta: float) -> void:
	if _overlay == null or not _overlay.visible:
		return
	_timer -= delta
	if _timer <= 0.0:
		_timer = 0.3
		_update_live()


# ---------------------------------------------------------------- 一覧・部署
func _members(field: int) -> Array:
	if field >= 0 and not GameData.department_visible(field):
		field = -1
	var l: Array = []
	for w in game.workers:
		if field < 0 or w.dept == field:
			l.append(w)
	l.sort_custom(func(a, b):
		if a.best_rank() != b.best_rank():
			return a.best_rank() > b.best_rank()
		return a.level > b.level)
	return l


func _refresh_all() -> void:
	_normalize_filter()
	_refresh_depts()
	_picker.refresh()
	_select_group_hint()
	_refresh_tabs()
	_build_detail()


func _set_filter(f: int) -> void:
	_action_hint(null)
	_clear_assignment()
	_normalize_filter()
	if f >= 0 and not GameData.department_visible(f):
		_refresh_depts()
		_picker.refresh()
		if _tab == 3:
			_build_detail()
		return
	_filter = f
	_refresh_depts()
	_picker.refresh()
	if _tab == 3:
		_build_detail()


func _refresh_depts() -> void:
	_normalize_filter()
	if _filter_select == null:
		return
	_filter_select.clear()
	_filter_select.add_item("全員 %d人" % game.workers.size(), 1000)
	for f in GameData.visible_departments():
		_filter_select.add_item("%s %d人" % [GameData.FIELD_NAMES[f], _members(f).size()], f)
	var selected := _filter_select.get_item_index(_filter) if _filter >= 0 else 0
	_filter_select.select(selected if selected >= 0 else 0)


func _select(w) -> void:
	_worker = w
	_tab = 0
	_refresh_tabs()
	_build_detail()


func _on_selection_changed() -> void:
	_action_hint(null)
	_clear_assignment()
	_select_group_hint()
	_update_live()


func _set_tab(t: int) -> void:
	_tab = t
	_refresh_tabs()
	_build_detail()


func _refresh_tabs() -> void:
	for i in _tab_btns.size():
		Brass.dress(_tab_btns[i], ["crew","load","work","guide"][i], "gold" if i == _tab else "plain")


# ---------------------------------------------------------------- 右: 個体の詳細
func _build_detail() -> void:
	_action_hint(null)
	UIKit.clear(_body)
	_live.clear()
	_scroll.scroll_vertical = 0
	_jump.hide()
	if _tab == 3:
		_build_department()
		_update_live()
		return
	var w = _worker
	if not is_instance_valid(w) or not game.workers.has(w):
		return
	match _tab:
		0: _build_overview(w)
		1: _build_equipment_and_cargo(w)
		2: _build_work_and_ability(w)
	_update_live()
	_update_jump(0)
	_jump.text = "採取道具へ" if _tab == 1 else "採取・能力へ"


## 顔・名前・現在行動・受付中の指示・重要な不調・頻出操作は、どのタブでも見失わない。
func _build_detail_header(right: VBoxContainer) -> void:
	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(0, 108)
	card.add_theme_stylebox_override("panel", Brass.plate(Color("163442"), Color("639493"), 8))
	right.add_child(card)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	card.add_child(row)
	var portrait := TextureRect.new()
	portrait.custom_minimum_size = Vector2(82, 82)
	portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	portrait.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(portrait)
	_header["portrait"] = portrait
	var text := VBoxContainer.new()
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text.add_theme_constant_override("separation", 2)
	row.add_child(text)
	_header["name"] = _wrapped_label("", 24, UIKit.C_ACCENT)
	text.add_child(_header["name"])
	_header["action"] = _wrapped_label("", 18)
	text.add_child(_header["action"])
	_header["instruction"] = _wrapped_label("", 16, UIKit.C_DIM)
	text.add_child(_header["instruction"])
	_header["warning"] = _wrapped_label("", 16, UIKit.C_DIM)
	text.add_child(_header["warning"])
	var actions := GridContainer.new()
	actions.columns = 2
	actions.add_theme_constant_override("h_separation", 6)
	actions.add_theme_constant_override("v_separation", 6)
	row.add_child(actions)
	for spec in [["return","舟に戻す","back",_request_return],
			["repair","修理を任せる","fix",_request_header_repair],
			["rest","休憩を促す","time",_request_header_rest],
			["follow","画面で追う","map",_follow_worker]]:
		var b := Brass.button(spec[1], spec[2], spec[3], "sea", 17)
		b.custom_minimum_size.x = 166
		actions.add_child(b)
		b.mouse_entered.connect(_action_hint.bind(b))
		b.mouse_exited.connect(_action_hint.bind(null))
		_header[spec[0]] = b


func _portrait_of(w) -> Texture2D:
	return preload("res://scripts/crew_side.gd").portrait(w)


func _build_overview(w) -> void:
	var number: int = game.crew_alerts.number_of(w) if game.crew_alerts != null else 0
	_body.add_child(_wrapped_label("No.%02d　Lv%d　ランク %s　　得意な分野　%s" % [number, w.level, w.rank_letter(), w.best_fields_text()], 18, Brass.IVORY))
	var view := CrewStatusView.new().setup(Vector2i(16, 16), 16, true)
	_body.add_child(view)
	_live["view"] = view
	# 休憩は固定ヘッダーの頻出操作。食事だけを短い補助操作として概要に残す。
	_live["life_rest"] = _header["rest"]
	_build_life_controls(w, false)
	_build_rescue_controls(w)
	var cards := HBoxContainer.new()
	cards.add_theme_constant_override("separation", 12)
	_body.add_child(cards)
	var equipment_card := _visual_card(cards, "使用中の装備", Color("bfa774"))
	_live["overview_equipment_slots"] = HBoxContainer.new()
	_live["overview_equipment_slots"].add_theme_constant_override("separation", 5)
	equipment_card.add_child(_live["overview_equipment_slots"])
	var cargo_card := _visual_card(cards, "運搬中", Color("76b7ce"))
	_live["cargo_summary"] = _wrapped_label("", 17, Brass.IVORY)
	cargo_card.add_child(_live["cargo_summary"])
	_live["carried"] = _live["cargo_summary"]       # 既存の診断・連携が読む参照を保持する。
	_live["overview_cargo_items"] = HBoxContainer.new()
	_live["overview_cargo_items"].add_theme_constant_override("separation", 5)
	cargo_card.add_child(_live["overview_cargo_items"])
	_live["cargo_detail"] = _wrapped_label("", 16, Brass.MUTED)
	cargo_card.add_child(_live["cargo_detail"])


## 手動救助は、倒れた本人を表示してから左のチェックで担当を一人選ぶ。
## 自動割当てや戦闘AIの再設計を、この一次循環のUIに混ぜない。
func _build_rescue_controls(w) -> void:
	var row: Dictionary = game.operations.rescue_case_for(w)
	if row.is_empty():
		return
	var card := _visual_card(_body, "撤退救助", Color("d87965"))
	_live["rescue_status"] = _wrapped_label("", 17, Brass.IVORY)
	card.add_child(_live["rescue_status"])
	_live["rescue_hint"] = _wrapped_label("", 16, Brass.MUTED)
	card.add_child(_live["rescue_hint"])
	_live["rescue"] = Brass.button("チェックした人に救助を頼む", "crew", func(): _request_rescue(w))
	card.add_child(_live["rescue"])


func _rescue_selection_reason(w) -> String:
	var selected := _picker.selected_list()
	if selected.size() != 1:
		return "左の一覧で救助担当を1人だけチェックしてください"
	return game.operations.rescue_reason(w, selected[0])


func _request_rescue(w) -> void:
	if not is_instance_valid(w) or w != _worker:
		return
	var selected := _picker.selected_list()
	if selected.size() == 1:
		game.operations.request_rescue(w, selected[0])
	_update_live()


func _build_equipment_and_cargo(w) -> void:
	_build_tools(w)
	_build_cargo_panel(w, true)


func _build_work_and_ability(w) -> void:
	_build_personnel(w)
	_build_gather_focus(w)
	_build_training(w)


## carrying/carry_n は個人バッグではなく、既存AIが届ける途中の物資。
## 狩猟素材、加工材料、倉庫⇄作業場の移し替えなどを、届け先ごとに表示する。
func _build_cargo_panel(w, include_store := true) -> void:
	var cargo_card := _visual_card(_body, "運んでいる荷物", Color("76b7ce"))
	_live["cargo_summary"] = _wrapped_label("", 17, Brass.IVORY)
	cargo_card.add_child(_live["cargo_summary"])
	# 旧来の診断・他画面は carried を読んでいたため、用途を分けた見出しへ同じ参照を残す。
	# 現在の仕事は固定ヘッダーで、運搬容量はこのカードの見出しで常に確認できる。
	_live["carried"] = _live["cargo_summary"]
	_live["overview_cargo_items"] = HBoxContainer.new()
	_live["overview_cargo_items"].add_theme_constant_override("separation", 6)
	cargo_card.add_child(_live["overview_cargo_items"])
	_live["cargo_detail"] = _wrapped_label("", 16, Brass.MUTED)
	cargo_card.add_child(_live["cargo_detail"])
	if include_store:
		_live["store_now"] = Brass.button("今の荷物を倉庫に届ける", "load", func(): w.ai.store_now(); _update_live())
		cargo_card.add_child(_live["store_now"])


## 画像と短い札を中心にしたカード。文章を読まなくても装備／運搬を判別できるようにする。
func _visual_card(parent: Container, title: String, edge: Color) -> VBoxContainer:
	var panel := PanelContainer.new()
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.add_theme_stylebox_override("panel", Brass.plate(Color("152e3b"), edge.darkened(0.25), 8))
	parent.add_child(panel)
	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation", 5)
	panel.add_child(body)
	body.add_child(Brass.text(title, 18, edge.lightened(0.25)))
	return body


func _empty_item_frame(label: String, px: float = 40.0) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", UIKit.box(Color("161a20"), Color("3c4655"), 2, 4))
	var empty := UIKit.lbl("—", 22, UIKit.C_DIM, px)
	empty.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	empty.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	empty.custom_minimum_size = Vector2(px, px)
	panel.add_child(empty)
	panel.tooltip_text = label + "：なし"
	return panel


func _add_item_slot(parent: Container, label: String, item: int, amount: int = 0) -> void:
	var slot := VBoxContainer.new()
	slot.custom_minimum_size = Vector2(82, 0)
	slot.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slot.add_theme_constant_override("separation", 1)
	parent.add_child(slot)
	var frame: Control = ItemWidgets.icon_frame(item, 40.0) if item >= 0 else _empty_item_frame(label)
	frame.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	slot.add_child(frame)
	var short_name := ItemDB.name_of(item) if item >= 0 else "なし"
	var caption := "%s\n%s%s" % [label, short_name, " ×%d" % amount if amount > 0 else ""]
	var name := UIKit.lbl(caption, 15, Brass.IVORY)
	name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	slot.add_child(name)
	slot.tooltip_text = "%s：%s%s" % [label, short_name, " ×%d" % amount if amount > 0 else ""]


func _cargo_items(w) -> Array:
	var items: Dictionary = {}
	if w.carrying == GameData.Item.CARCASS:
		items = w.carcass_cargo.duplicate()
	elif w.ai.state in [CharacterAI.State.HAUL_TAKE, CharacterAI.State.HAUL_MOVE]:
		items = w.ai.haul_recipe.get("in", {}).duplicate()
	elif w.carrying >= 0:
		items[w.carrying] = w.carry_n
		for item in w.carry_bonus:
			items[item] = int(items.get(item, 0)) + int(w.carry_bonus[item])
	elif w.ai.state in [CharacterAI.State.REFUEL_TAKE, CharacterAI.State.REFUEL_MOVE, CharacterAI.State.REFUEL]:
		items[GameData.Item.FUEL] = 0
	elif w.ai.state in [CharacterAI.State.REPAIR_TAKE, CharacterAI.State.REPAIR_MOVE, CharacterAI.State.REPAIR]:
		items[GameData.Item.REPAIR_KIT] = 0
	var list: Array = []
	for item in items:
		if int(items[item]) >= 0:
			list.append({"item": int(item), "amount": int(items[item])})
	list.sort_custom(func(a, b): return ItemDB.order_of(a["item"]) < ItemDB.order_of(b["item"]))
	return list


func _refresh_visual_slots(w) -> void:
	if _live.has("overview_equipment_slots"):
		var equipment: Container = _live["overview_equipment_slots"]
		var new_gear := [w.weapon, w.work_support, int(w.tools.get("mine", -1)), int(w.tools.get("chop", -1))]
		if equipment.get_meta("shown", []) != new_gear:
			equipment.set_meta("shown", new_gear)
			UIKit.clear(equipment)
			for idx in new_gear.size():
				_add_item_slot(equipment, ["武器", "補助", "採掘", "伐採"][idx], new_gear[idx])
	if _live.has("overview_cargo_items"):
		var cargo_box: Container = _live["overview_cargo_items"]
		var cargo_items := _cargo_items(w)
		if cargo_box.has_meta("shown") and cargo_box.get_meta("shown") == cargo_items:
			return
		cargo_box.set_meta("shown", cargo_items)
		UIKit.clear(cargo_box)
		if cargo_items.is_empty():
			_add_item_slot(cargo_box, "荷物", -1)
		else:
			for entry in cargo_items:
				_add_item_slot(cargo_box, "運搬", int(entry["item"]), int(entry["amount"]))


func _items_text(items: Dictionary) -> String:
	var parts: Array[String] = []
	for it in items:
		var n: int = int(items[it])
		if n > 0:
			parts.append("%s ×%d" % [ItemDB.name_of(int(it)), n])
	return "、".join(PackedStringArray(parts)) if not parts.is_empty() else "なし"


func _recipe_destination(recipe: Dictionary) -> String:
	if recipe.has("build"):
		return "%sの建設場所" % FacilityDB.name_of(String(recipe["build"]))
	if recipe.get("id") == "cook" and not game.base.room_slot("mess").is_empty():
		return "厨房"
	var station := String(recipe.get("station", ""))
	return "%s" % FacilityDB.name_of(station) if not station.is_empty() else "加工設備"


func _cargo_status(w) -> Dictionary:
	var a = w.ai
	if game.operations.rescue_carried_by(w):
		return {"main": "戦闘不能の仲間を搬送中", "detail": "救助対象を移動拠点へ搬送中。救助期限だけを停止し、世界は進行します。"}
	if a.state in [CharacterAI.State.MISSION_RECOVERY_MOVE, CharacterAI.State.MISSION_RECOVERY_LOAD]:
		return {"main": "依頼の遺失物を回収中", "detail": "%sの遺失地点 → 移動拠点（専用荷物・通常素材ではありません）" % game.town.recovery_target_text()}
	if a.state == CharacterAI.State.MISSION_RECOVERY_RETURN or game.town.recovery_carried_by(w):
		return {"main": "依頼の遺失物を運搬中", "detail": "遺失地点 → 移動拠点（専用荷物・重量%d）" % TownDB.RECOVERY_PARCEL_WEIGHT}
	if a.state == CharacterAI.State.HAUL_TAKE:
		return {"main": "材料を取りに行っています", "detail": "%s → %s" % [_items_text(a.haul_recipe.get("in", {})), _recipe_destination(a.haul_recipe)]}
	if a.state == CharacterAI.State.HAUL_MOVE:
		return {"main": "加工材料を運搬中", "detail": "%s → %s" % [_items_text(a.haul_recipe.get("in", {})), _recipe_destination(a.haul_recipe)]}
	if a.state == CharacterAI.State.XFER_TAKE or a.state == CharacterAI.State.XFER_MOVE:
		var destination := "作業場" if a.xfer_dir == "to_workshop" else "倉庫"
		var item_name := ItemDB.name_of(a.xfer_item) if a.xfer_item >= 0 else "素材"
		var amount: int = w.carry_n if w.carrying >= 0 else 0
		return {"main": "倉庫・作業場の移し替え", "detail": "%s%s → %s" % [item_name, " ×%d" % amount if amount > 0 else "を取りに行く", destination]}
	if a.state in [CharacterAI.State.REFUEL_TAKE, CharacterAI.State.REFUEL_MOVE, CharacterAI.State.REFUEL]:
		return {"main": "燃料を補給中", "detail": "%s → 機関室" % (ItemDB.name_of(w.carrying) if w.carrying >= 0 else "燃料を取りに行く")}
	if a.state in [CharacterAI.State.REPAIR_TAKE, CharacterAI.State.REPAIR_MOVE, CharacterAI.State.REPAIR]:
		return {"main": "修理資材を運搬中", "detail": "%s → 修理箇所" % (ItemDB.name_of(w.carrying) if w.carrying >= 0 else "応急修理板を取りに行く")}
	if w.carrying == GameData.Item.CARCASS:
		return {"main": "獲物の素材を持ち帰り中", "detail": "%s → 倉庫" % _items_text(w.carcass_cargo)}
	if w.carrying >= 0:
		var extras := _items_text(w.carry_bonus)
		var detail := "%s ×%d → 倉庫" % [ItemDB.name_of(w.carrying), w.carry_n]
		if extras != "なし":
			detail += "（副産物: %s）" % extras
		return {"main": "持ち帰り中", "detail": detail}
	return {"main": "荷物なし", "detail": "いまは何も運んでいません。"}


func _rescue_status_text(w, row: Dictionary) -> String:
	var phase := String(row.get("phase", ""))
	var left := float(row.get("left", 0.0))
	match phase:
		"waiting":
			return "救助待機：残り %.1f 秒" % left
		"assigned":
			return "救助者が向かっています：残り %.1f 秒" % left
		"carried":
			return "搬送中：救助期限を停止中（世界は進行）"
		"recovering":
			return "舟で回復中。体力が75%まで戻ると仕事を再開します。"
		"incapacitated":
			return "動けません。回復まであと %.1f 秒。時間は進みます。" % left
		"expired":
			return "救助の記録を読み込んでいます。"
	return "救助状態を確認中"


func _equipment_summary(w) -> String:
	var parts: Array[String] = []
	if w.weapon >= 0:
		parts.append("武器: " + ItemDB.name_of(w.weapon))
	if w.work_support >= 0:
		parts.append("仕事補助: " + ItemDB.name_of(w.work_support))
	for slot in GatherDB.SLOTS:
		var item: int = int(w.tools.get(slot, -1))
		if item >= 0:
			parts.append("%s: %s" % [GatherDB.SLOTS[slot], ItemDB.name_of(item)])
	return " ／ ".join(PackedStringArray(parts)) if not parts.is_empty() else "使用中の装備はありません"


func _important_warning(w) -> String:
	var parts: Array[String] = []
	if w.down:
		parts.append("戦闘不能")
	if w.hp < CrewStatusDB.WARN_LINE["hp"]:
		parts.append("HP低下")
	if w.hunger < CrewStatusDB.WARN_LINE["hunger"]:
		parts.append("空腹")
	if w.fatigue >= CrewStatusDB.WARN_LINE["fatigue"]:
		parts.append("疲労が高い")
	if w.mental >= CrewStatusDB.Mental.BAD:
		parts.append("精神:" + CrewStatusDB.MENTAL_NAMES[w.mental])
	return "重要な不調：" + (" / ".join(PackedStringArray(parts)) if not parts.is_empty() else "なし")


## 一覧の閲覧では追従を変えず、この操作だけで世界側の選択へ渡す。
func _follow_worker() -> void:
	if not _follow_reason(_worker).is_empty():
		_update_follow_control()
		return
	if _has_deck(): game.travel_hud.deck.start_follow(_worker)
	game._select(_worker)
	close()

func _has_deck() -> bool:
	return game.get_meta("quarry_winch_trial",false) and game.travel_hud!=null and game.travel_hud.deck!=null


func _follow_reason(w) -> String:
	if not is_instance_valid(w) or not game.workers.has(w):
		return "対象の仲間が見つかりません。"
	if w.away:
		return "遠征中は画面で選択・追従できません。"
	if not w.visible and not (_has_deck() and game.travel_hud.deck.allow_cabin_follow(w)):
		return "現在表示されていない仲間は、画面で選択・追従できません。"
	return ""


func _update_follow_control() -> void:
	if not _header.has("follow"):
		return
	var reason := _follow_reason(_worker)
	var button: Button = _header["follow"]
	button.disabled = not reason.is_empty()
	button.tooltip_text = reason if not reason.is_empty() else "管理画面を閉じ、この仲間を画面で選択・追従します。Escキーで追従を解除できます。"


## 生活行動は自動。ここでは個体のAIへ促しを伝え、作業や予約を直接変更しない。
func _build_life_controls(w, include_rest := true) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	_body.add_child(row)
	row.add_child(Brass.text("食事も休憩もおまかせできます", 16, Brass.MUTED))
	for action in (["rest", "eat"] if include_rest else ["eat"]):
		var kind: String = action
		var text := "休憩を促す" if kind == "rest" else "食事を促す"
		var button := Brass.button(text, "", func(): _request_life_action(w, kind), "plain")
		button.custom_minimum_size.x = 150
		row.add_child(button)
		_live["life_%s" % kind] = button
	_live["life_pending"] = _wrapped_label("", 16, Brass.MUTED)
	_body.add_child(_live["life_pending"])


func _request_life_action(w, action: String) -> void:
	if is_instance_valid(w) and w == _worker:
		var meal:Button=_live.get("life_eat")
		if action=="eat" and meal!=null and meal.get_meta("cancel_meal",false):
			w.ai.cancel_meal()
		else:
			w.ai.request_life_action(action)
	_update_live()


func _request_header_rest() -> void:
	_request_life_action(_worker, "rest")


func _request_return() -> void:
	if is_instance_valid(_worker) and game.workers.has(_worker):
		if _worker.ai.return_request:
			_worker.ai.cancel_return()
		else:
			_worker.ai.request_return()
	_update_live()


func _request_header_repair() -> void:
	if is_instance_valid(_worker) and game.workers.has(_worker):
		if _worker.ai.manual_job == GameData.Job.REPAIR:
			_worker.ai.cancel_manual_repair()
		else:
			game.request_repair(_worker)
	_update_live()


## 個体情報内の配属・優先度。まとめて移動する対象は、詳細を見る1人とは別に保つ。
func _build_personnel(w) -> void:
	var single := _section("%s だけの部署を決める" % w.char_name)
	single.tooltip_text = "部署は仕事の得意さに関係します。自動でする仕事は下の星で変えます。"
	var dr := HBoxContainer.new()
	dr.add_theme_constant_override("separation", 6)
	_body.add_child(dr)
	for f in GameData.visible_departments():
		var title := "%s　%s" % [GameData.FIELD_NAMES[f], w.rank_text(f)]
		var b := Brass.button(title, "check" if w.dept == f else "", func(): _ask_assignment([w], f), "on" if w.dept == f else "plain")
		b.name = "AssignOne%d" % f
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.tooltip_text = "%sの%sランクは%s。%s" % [w.char_name, GameData.FIELD_NAMES[f], w.rank_text(f), "いまの部署です。" if w.dept == f else "押すとこの部署へ移ります。"]
		dr.add_child(b)

	_live["batch_title"] = _section("まとめて配属")
	var mr := HBoxContainer.new()
	mr.add_theme_constant_override("separation", 6)
	_body.add_child(mr)
	_live["batch_move"] = []
	for f in GameData.visible_departments():
		var b := Brass.button(GameData.FIELD_NAMES[f] + "へ", "", func(): _ask_assignment(_picker.selected_list(), f))
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.name = "AssignGroup%d" % f
		mr.add_child(b)
		_live["batch_move"].append(b)
	_live["batch_hint"] = _wrapped_label("", 16, Brass.MUTED)
	_body.add_child(_live["batch_hint"])
	var consent := HBoxContainer.new()
	consent.add_theme_constant_override("separation", 8)
	consent.hide()
	_body.add_child(consent)
	_live["consent"] = consent
	_live["confirm_text"] = _wrapped_label("", 17, Brass.ALERT)
	consent.add_child(_live["confirm_text"])
	var back := Brass.button("やめる", "back", _clear_assignment, "plain")
	back.name = "KeepDepartment"
	consent.add_child(back)
	var accept := Brass.button("移す", "crew", _accept_assignment, "danger")
	accept.name = "ChangeDepartment"
	consent.add_child(accept)

	_section("%s の仕事の順番　　星が多い仕事から。星がゼロなら、おまかせでは選びません。" % w.char_name)
	var jobs := GridContainer.new()
	jobs.columns = 2
	jobs.add_theme_constant_override("h_separation", 22)
	jobs.add_theme_constant_override("v_separation", 5)
	_body.add_child(jobs)
	for job in GameData.job_list():
		if job == GameData.Job.REST:
			continue
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 5)
		row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		jobs.add_child(row)
		var l := UIKit.lbl("", 17, Brass.IVORY, 135)
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(l)
		_live["eff_%d" % job] = l
		var minus := Brass.button("−", "", func(): _prio(w, job, -1), "plain", 21)
		minus.custom_minimum_size.x = 46
		minus.name = "PriorityDown%d" % job
		minus.tooltip_text = "%sの優先度を下げます" % GameData.JOB_NAMES[job]
		row.add_child(minus)
		_live["less_%d" % job] = minus
		var stars := UIKit.lbl("", 19, Brass.GOLD, 118)
		stars.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		row.add_child(stars)
		_live["prio_%d" % job] = stars
		var plus := Brass.button("＋", "", func(): _prio(w, job, 1), "plain", 21)
		plus.custom_minimum_size.x = 46
		plus.name = "PriorityUp%d" % job
		plus.tooltip_text = "%sの優先度を上げます" % GameData.JOB_NAMES[job]
		row.add_child(plus)
		_live["more_%d" % job] = plus
	_body.add_child(_wrapped_label("倍率はこの人の仕事の得意さです。体調や部署のレベルでも変わります。", 16, Brass.MUTED))


## 既存の分野ランクとスキル。育成の新しい操作は追加しない。
## A deliberately small per-worker override.  It only changes the ranking of
## already eligible ground resources; capacity, route, tools and global goals
## still use CharacterAI's existing checks.
func _build_gather_focus(w) -> void:
	_live["jump"] = _section("先に集めるもの")
	_body.add_child(_wrapped_label("この人だけ、見つけた中から選んだ素材を先に集めます。みんなの目標は変わりません。", 16, Brass.MUTED))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	_body.add_child(row)
	var choices := OptionButton.new()
	choices.name = "GatherFocusChoice"
	choices.custom_minimum_size = Vector2(170, 44)
	choices.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	choices.fit_to_longest_item = false
	choices.clip_text = true
	_style_choice(choices)
	# OptionButton treats -1 as "allocate an ID".  Keep the clear choice at
	# index 0 and translate that index back to our -1 data sentinel on apply.
	choices.add_item("全体設定に従う")
	for entry in GameData.GROUND_ITEMS:
		var item: int = int(entry)
		choices.add_item(ItemDB.name_of(item), item)
	var choice_index := 0
	if w.gather_focus_item >= 0:
		for index in range(1, choices.item_count):
			if choices.get_item_id(index) == w.gather_focus_item:
				choice_index = index
				break
	choices.select(choice_index)
	row.add_child(choices)
	var apply := Brass.button("この人に設定", "check", func(): game.set_gather_focus(w, -1 if choices.selected == 0 else choices.get_selected_id()); _build_detail())
	apply.name = "ApplyGatherFocus"
	apply.custom_minimum_size = Vector2(172, 44)
	row.add_child(apply)


func _build_training(w) -> void:
	_section("分野ごとのランク　★が得意な分野です")
	for f in GameData.Field.values():
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 6)
		_body.add_child(row)
		var star := "★" if f in w.best_fields() else "  "
		row.add_child(UIKit.lbl("%s %s" % [star, GameData.FIELD_NAMES[f]], 17, UIKit.C_ACCENT if f in w.best_fields() else UIKit.C_TEXT, 130))
		row.add_child(_rank_bar(w.ranks.get(f, 0)))
		row.add_child(UIKit.lbl(w.rank_text(f), 18, Brass.GOLD, 48))
		if GameData.department_visible(f):
			row.add_child(UIKit.lbl("部署 Lv%d" % GameData.field_level(game.workers, f), 17, Brass.MUTED, 142))
	_section("スキル")
	_body.add_child(_wrapped_label("   ".join(PackedStringArray(w.skills)) if not w.skills.is_empty() else "なし", 17,
			UIKit.C_TEXT if not w.skills.is_empty() else UIKit.C_DIM))


## 個人武器1枠と既存の採取道具。全員共通の自動設定と、閲覧中の1人の手動操作を分ける。
func _current_gear(card: Control, key: String) -> void:
	var row := DeskPanels.horizontal(card,10)
	var frame := HBoxContainer.new()
	frame.custom_minimum_size = Vector2(42,42)
	row.add_child(frame)
	_live[key+"_visual"] = frame
	var label := _wrapped_label("",16)
	row.add_child(label)
	_live[key] = label

func _build_tools(w) -> void:
	var top_cards := HBoxContainer.new()
	top_cards.add_theme_constant_override("separation", 10)
	_body.add_child(top_cards)
	var weapon_card := _visual_card(top_cards, "舟を守る武器", UIKit.MINT)
	_current_gear(weapon_card,"weapon")
	var weapon_row := HBoxContainer.new()
	weapon_row.add_theme_constant_override("separation", 5)
	weapon_card.add_child(weapon_row)
	_live["weapon_equip"] = UIKit.button("簡易槍を装備", func():
		if is_instance_valid(w) and w == _worker: game.equip_weapon(w)
		_update_live())
	_live["weapon_off"] = UIKit.button("外して倉庫へ", func():
		if is_instance_valid(w) and w == _worker: game.unequip_weapon(w)
		_update_live())
	weapon_row.add_child(_live["weapon_equip"])
	weapon_row.add_child(_live["weapon_off"])
	_live["weapon_rifle"] = UIKit.button("試作カービンを装備", func():
		if is_instance_valid(w) and w == _worker: game.equip_weapon(w, GameData.Item.RIFLE)
		_update_live())
	weapon_row.add_child(_live["weapon_rifle"])
	_style_equipment(weapon_row, ["槍を装備","武器を外す","カービンを装備"])
	_mount_comparison(weapon_card,"weapon",[GameData.Item.SIMPLE_SPEAR,GameData.Item.RIFLE])
	_live["weapon_reason"] = _wrapped_label("", 16, Brass.MUTED)
	weapon_card.add_child(_live["weapon_reason"])
	_add_details_toggle(weapon_card, ItemDB.effect_text(GameData.Item.SIMPLE_SPEAR) + "\n" + ItemDB.effect_text(GameData.Item.RIFLE))

	var support_card := _visual_card(top_cards, "仕事補助", Color("c9b68b"))
	_current_gear(support_card,"work_support")
	var work_support_row := HBoxContainer.new()
	work_support_row.add_theme_constant_override("separation", 5)
	support_card.add_child(work_support_row)
	_live["work_support_equip"] = UIKit.button("背負いフレームを装備", func():
		if is_instance_valid(w) and w == _worker: game.equip_work_support(w)
		_update_live())
	_live["work_support_off"] = UIKit.button("外して倉庫へ", func():
		if is_instance_valid(w) and w == _worker: game.unequip_work_support(w)
		_update_live())
	work_support_row.add_child(_live["work_support_equip"])
	work_support_row.add_child(_live["work_support_off"])
	_live["handcart"] = UIKit.button("手押し車を装備", func():
		if is_instance_valid(w) and w == _worker: game.equip_work_support(w, GameData.Item.HANDCART)
		_update_live())
	work_support_row.add_child(_live["handcart"])
	_style_equipment(work_support_row, ["フレーム装備","外す","荷車を装備"])
	_mount_comparison(support_card,"work_support",[GameData.Item.HAUL_FRAME,GameData.Item.HANDCART])
	_live["work_support_reason"] = _wrapped_label("", 16, Brass.MUTED)
	support_card.add_child(_live["work_support_reason"])
	_add_details_toggle(support_card, ItemDB.effect_text(GameData.Item.HAUL_FRAME) + "\n" + ItemDB.effect_text(GameData.Item.HANDCART))

	_live["jump"] = _section("採取道具　　予備は取り置きを除いた数です。")
	_live["tool_auto"] = UIKit.button("", _toggle_tool_auto)
	_live["tool_auto"].custom_minimum_size = Vector2(0, 44)
	_body.add_child(_live["tool_auto"])
	var tool_cards := HBoxContainer.new()
	tool_cards.add_theme_constant_override("separation", 10)
	_body.add_child(tool_cards)
	for slot in GatherDB.SLOTS:
		var s: String = slot
		var tool_card := _visual_card(tool_cards, GatherDB.SLOTS[s] + "道具", Color("a8b5d6"))
		_live["tool_%s" % s] = _wrapped_label("", 17)
		tool_card.add_child(_live["tool_%s" % s])
		_live["tool_visual_%s" % s] = HBoxContainer.new()
		_live["tool_visual_%s" % s].add_theme_constant_override("separation", 4)
		tool_card.add_child(_live["tool_visual_%s" % s])
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 6)
		tool_card.add_child(row)
		var choices := OptionButton.new()
		choices.custom_minimum_size = Vector2(174,44)
		choices.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		choices.fit_to_longest_item = false
		choices.clip_text = true
		_style_choice(choices)
		for it in GameData.TOOL_ITEMS:
			var item: int = it
			if GatherDB.slot_of_tool(item) == s:
				choices.add_item(GameData.ITEM_NAMES[item], item)
		var equipped: int = int(w.tools.get(s, -1))
		var index: int = choices.get_item_index(equipped)
		if index >= 0:
			choices.select(index)
		choices.item_selected.connect(func(_index): _update_live())
		row.add_child(choices)
		_live["tool_select_%s" % s] = choices
		var equip := Brass.button("装備", "", func(): _equip_selected_tool(w, s))
		equip.custom_minimum_size = Vector2(64,44)
		row.add_child(equip)
		_live["tool_equip_%s" % s] = equip
		var off := Brass.button("外す", "", func(): _unequip_tool(w, s), "plain")
		off.custom_minimum_size = Vector2(64,44)
		row.add_child(off)
		_live["tool_unequip_%s" % s] = off
		_mount_comparison(tool_card,s,[])
		_live["tool_reason_%s" % s] = _wrapped_label("", 16, Brass.MUTED)
		tool_card.add_child(_live["tool_reason_%s" % s])
		_live["yield_%s" % s] = _wrapped_label("", 16, Brass.MUTED)
		_live["yield_%s" % s].visible = false
		tool_card.add_child(_live["yield_%s" % s])
		var yield_button := Brass.button("採れる量を見る", "guide", func(): _live["yield_%s" % s].visible = not _live["yield_%s" % s].visible, "plain", 17)
		tool_card.add_child(yield_button)
	_body.add_child(_wrapped_label("持ち帰れる数はバッグの大きさでも変わります。", 16, Brass.MUTED))


func _style_equipment(row: HBoxContainer, captions: Array) -> void:
	for i in row.get_child_count():
		var button: Button = row.get_child(i)
		button.text = captions[i]
		button.alignment = HORIZONTAL_ALIGNMENT_CENTER
		Brass.dress(button, "", "plain" if i == 1 else "sea", 17)
		button.custom_minimum_size.y = 44
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL

func _mount_comparison(card: Control, key: String, items: Array) -> void:
	if not game.get_meta("quarry_winch_trial",false): return
	var col := DeskPanels.band(card)
	if not items.is_empty():
		var row := DeskPanels.horizontal(col)
		DeskPanels.line(row,"比べる品",16,UIKit.MINT)
		var choices := OptionButton.new()
		choices.add_theme_font_override("font",GameData.font())
		choices.custom_minimum_size = Vector2(184,44)
		choices.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		for item in items: choices.add_item(ItemDB.name_of(item),item)
		if Comparison.equipped(_worker,items[0]) == items[0]: choices.select(1)
		choices.item_selected.connect(func(_index): _update_live())
		row.add_child(choices)
		_live["candidate_" + key] = choices
	var rows := VBoxContainer.new()
	col.add_child(rows)
	_live["compare_" + key] = rows

func _refresh_comparison(w, key: String, item := -1) -> void:
	if not _live.has("compare_" + key): return
	if _live.has("candidate_" + key): item = _live["candidate_" + key].get_selected_id()
	if item < 0: return
	var report := Comparison.preview(game,w,item)
	var rows: VBoxContainer = _live["compare_" + key]
	if rows.get_meta("snapshot",{}) == report: return
	rows.set_meta("snapshot",report)
	UIKit.clear(rows)
	DeskPanels.line(rows,"固定性能　%s → %s" % [report.current,report.candidate],16,UIKit.MINT,306)
	DeskPanels.metrics(rows,report)
	DeskPanels.line(rows,report.tip,15,UIKit.GOLD,300)


func _add_details_toggle(parent: Container, detail: String) -> void:
	var details := _wrapped_label(detail, 16, Brass.MUTED)
	details.visible = false
	var button := Brass.button("詳しい効果を見る", "guide", func(): details.visible = not details.visible, "plain", 17)
	details.visibility_changed.connect(func(): button.text = "効果の説明を閉じる" if details.visible else "詳しい効果を見る")
	parent.add_child(button)
	parent.add_child(details)


func _toggle_tool_auto() -> void:
	game.tool_auto = not game.tool_auto
	_update_live()


func manual_tool_reason(w) -> String:
	if game.tool_auto:
		return "「採取道具」でおまかせを解除してください。"
	if w.away:
		return "遠征中は道具を変更できません。"
	if w.down:
		return "戦闘不能の間は道具を変更できません。"
	return ""


func _equip_selected_tool(w, slot: String) -> void:
	if is_instance_valid(w) and w == _worker and manual_tool_reason(w).is_empty():
		var choices: OptionButton = _live["tool_select_%s" % slot]
		game.equip_tool(w, choices.get_selected_id())
	_update_live()


func _unequip_tool(w, slot: String) -> void:
	if is_instance_valid(w) and w == _worker and manual_tool_reason(w).is_empty():
		game.unequip_tool(w, slot)
	_update_live()


## 在庫・自動設定・装備の変化は部品の値だけ更新し、選んだ候補やスクロール位置を保つ。
func _update_tool_controls(w, slot: String) -> void:
	var choices: OptionButton = _live["tool_select_%s" % slot]
	var current: int = int(w.tools.get(slot, -1))
	var manual_reason := manual_tool_reason(w)
	for i in choices.item_count:
		var item: int = choices.get_item_id(i)
		var stock: int = AutoCraftGuard.available(game, item)
		var text := "%s　予備%d" % [GameData.ITEM_NAMES[item], stock]
		if choices.get_item_text(i) != text:
			choices.set_item_text(i, text)
		var reason: String = game.tool_equip_reason(w, item)
		if item == current:
			reason = "すでに装備しています。"
		choices.set_item_tooltip(i, reason)
	choices.disabled = not manual_reason.is_empty()
	choices.tooltip_text = manual_reason
	var selected: int = choices.get_selected_id()
	_refresh_comparison(w,slot,selected)
	var equip_reason: String = game.tool_equip_reason(w, selected)
	if selected == current:
		equip_reason = "すでに装備しています。"
	var off_reason: String = game.tool_unequip_reason(w, slot)
	if current < 0:
		off_reason = "外せる道具がありません。"
	if not manual_reason.is_empty():
		equip_reason = manual_reason
		off_reason = manual_reason
	var equip: Button = _live["tool_equip_%s" % slot]
	var off: Button = _live["tool_unequip_%s" % slot]
	equip.disabled = not equip_reason.is_empty()
	off.disabled = not off_reason.is_empty()
	equip.tooltip_text = equip_reason
	off.tooltip_text = off_reason
	var reasons: Array[String] = []
	if not manual_reason.is_empty():
		reasons.append(manual_reason)
	else:
		if not equip_reason.is_empty():
			reasons.append("装備：" + equip_reason)
		if current >= 0 and not off_reason.is_empty():
			reasons.append("外す：" + off_reason)
	var feedback: Label = _live["tool_reason_%s" % slot]
	feedback.text = " ／ ".join(PackedStringArray(reasons))
	feedback.visible = not reasons.is_empty()


## タブ「部署」: 選んだ部署のLvと、解放の一覧（Lvが足りない間も「こういうものがある」と見せる）
func _build_department() -> void:
	_normalize_filter()
	if _filter < 0:
		_section("部署を選ぶと、所属する仲間とレベルを確認できます。")
		_body.add_child(_wrapped_label("得意な人が加わると部署のレベルが上がりやすくなります。配属は「仕事・能力」で変えられます。", 17, Brass.MUTED))
		var other := PackedStringArray()
		for w in game.workers:
			if w.dept in GameData.HIDDEN_DEPARTMENTS: other.append(w.char_name)
		if not other.is_empty():
			_body.add_child(_wrapped_label("別の部署　%s　　元の部署はここから選び直せません。" % "、".join(other), 16, Brass.ALERT))
		var choices := GridContainer.new()
		choices.columns = 2
		choices.add_theme_constant_override("h_separation", 10)
		choices.add_theme_constant_override("v_separation", 10)
		_body.add_child(choices)
		for f in GameData.visible_departments():
			var card := _visual_card(choices, GameData.FIELD_NAMES[f], Brass.GOLD)
			var names := PackedStringArray()
			for member in _members(f):
				names.append(member.char_name)
				if names.size() == 3: break
			var who := "、".join(names) if names.size() else "まだ仲間はいません"
			if _members(f).size() > names.size(): who += " ほか"
			card.add_child(_wrapped_label(who, 17, Brass.IVORY))
			var button := Brass.button("Lv%d　%d人　部署を見る" % [GameData.field_level(game.workers, f), _members(f).size()], "crew", func(): _set_filter(f))
			button.name = "Department%d" % f
			card.add_child(button)
		return
	var f := _filter
	var lv := GameData.field_level(game.workers, f)
	var head := HBoxContainer.new()
	_body.add_child(head)
	head.add_child(UIKit.lbl(GameData.FIELD_NAMES[f], 24, Brass.GOLD, 136))
	var current := Brass.text("部署 Lv%d　　配属 %d人" % [lv, _members(f).size()], 18)
	current.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(current)
	var clear := Brass.button("部署一覧に戻る", "back", func(): _set_filter(-1), "plain")
	clear.name = "LeaveDepartment"
	head.add_child(clear)
	var points := GameData.field_points(game.workers, f)
	_section("この部署の力　%d点　　次のレベルまであと%d点" % [points, lv * lv - points])
	_body.add_child(_wrapped_label("所属する人のランクが高いほど点が増えます。得意な人はさらに3点加わります。", 16, Brass.MUTED))
	for worker in _members(f):
		var member = worker
		var detail := "%s　　ランク %s　　%d点　　仕事を見る" % [member.char_name, member.rank_text(f), GameData.field_points([member], f)]
		var button := Brass.button(detail, "", func(): _picker.set_focus(member); _set_tab(2), "sea", 17)
		button.icon = _portrait_of(member)
		button.expand_icon = true
		button.add_theme_constant_override("icon_max_width", 36)
		_body.add_child(button)
	if _members(f).is_empty():
		_body.add_child(_wrapped_label("まだ誰もいません。部署一覧に戻って、名前の左をチェックしてから「まとめて配属」を押します。", 17, Brass.MUTED))
	var list := GameData.unlocks_of(f)
	if list.is_empty():
		return
	_section("レベルで使えるもの")
	for u in list:
		var st := GameData.unlock_state(game.workers, game.blueprints, u)
		var card := PanelContainer.new()
		var edge := UIKit.C_ACCENT if st == GameData.UNLOCK_OPEN else Color("636b7a")
		card.add_theme_stylebox_override("panel", Brass.plate(Color("163342"), edge, 8))
		_body.add_child(card)
		var v := VBoxContainer.new()
		card.add_child(v)
		match st:
			GameData.UNLOCK_OPEN:
				v.add_child(UIKit.lbl("解放済み   %s" % u["name"], 16, UIKit.C_ACCENT))
				v.add_child(_wrapped_label(u["detail"], 14))
			GameData.UNLOCK_NEED_BLUEPRINT:
				v.add_child(UIKit.lbl("設計図が必要   %s" % u["name"], 16, Color("e0a34d")))
				v.add_child(UIKit.lbl("詳細: ？？？（設計図を入手すると見えます）", 14, UIKit.C_DIM))
			_:
				v.add_child(UIKit.lbl("Lv%d で解放（いまLv%d）   %s" % [u["need_level"], lv, u["name"]], 16, UIKit.C_DIM))
				v.add_child(_wrapped_label(u["teaser"], 14, UIKit.C_DIM))
	_body.add_child(UIKit.lbl("解放後のくわしい効果は調整中です。", 16, Brass.MUTED))


func _gear_reason(w, key: String, first: int, remove: String) -> String:
	var weapon := key == "weapon"
	var worn: int = w.weapon if weapon else w.work_support
	if worn >= 0 and not remove.is_empty(): return remove
	var candidate: int = _live["candidate_" + key].get_selected_id() if _live.has("candidate_" + key) else first
	if worn == candidate: return "装備中。交換するときは先に外してください。"
	if worn >= 0: return "ほかの品を装備するときは先に外してください。"
	if game.storage.count_of(candidate) > AutoCraftGuard.available(game, candidate) and AutoCraftGuard.available(game, candidate) == 0:
		return "%sは取り置き中です。倉庫で確認できます。" % ItemDB.name_of(candidate)
	return game.weapon_change_reason(w, true, candidate) if weapon else game.work_support_change_reason(w, true, candidate)


func _update_live() -> void:
	_clock.text = "一時停止中" if get_tree().paused else "時間は進みます"
	var w = _worker
	_update_follow_control()
	_update_header(w)
	if not is_instance_valid(w) or not game.workers.has(w):
		return
	if _live.has("rescue_status"):
		var rescue_row: Dictionary = game.operations.rescue_case_for(w)
		var rescue_phase := String(rescue_row.get("phase", ""))
		_live["rescue_status"].text = _rescue_status_text(w, rescue_row)
		var rescue_button: Button = _live["rescue"]
		var rescue_reason := _rescue_selection_reason(w) if rescue_phase == "waiting" else ("長期行動不能中は救助を再指定できません" if rescue_phase == "incapacitated" else "救助の割当て済みです")
		rescue_button.disabled = not rescue_reason.is_empty()
		rescue_button.tooltip_text = rescue_reason if not rescue_reason.is_empty() else "選択した仲間に、対象を移動拠点へ搬送するよう指示します。"
		_live["rescue_hint"].text = "左の一覧のチェックで救助担当を1人選びます。救助には指示が必要です。" if rescue_phase == "waiting" else ("今は救助を頼めません。回復までお待ちください。" if rescue_phase == "incapacitated" else "搬送中の帰還命令は、対象を届けた後に実行します。")
	if _live.has("cargo_summary"):
		var cargo := _cargo_status(w)
		_live["cargo_summary"].text = "%s　容量%d" % [String(cargo["main"]), w.carry_limit()]
		_live["cargo_detail"].text = String(cargo["detail"])
		_refresh_visual_slots(w)
		if _live.has("store_now"):
			var store_button: Button = _live["store_now"]
			# store_now は採取中だけ既存の移動処理へ渡す。表示更新では状態を変えず、可否を状態から復元する。
			var store_enabled: bool = w.carrying >= 0 and not w.down and not w.away and not w.ai.retreating and not w.ai.manual_attack and game.operations.stance != "recall" and w.ai.state in [CharacterAI.State.GATHER, CharacterAI.State.MOVE_TO_STORAGE, CharacterAI.State.STORE]
			store_button.disabled = not store_enabled
			store_button.tooltip_text = "採取中の荷物を先に倉庫へ届けます。" if store_enabled else "採取中または倉庫へ向かっている荷物があるときだけ使えます。"
	if _live.has("batch_title"):
		var selected := _picker.selected_list()
		var names := PackedStringArray()
		for k in selected:
			if names.size() < 4: names.append(k.char_name)
		var count := selected.size()
		var summary := "、".join(names)
		if count > names.size(): summary += " ほか%d人" % (count - names.size())
		_live["batch_title"].text = "チェックした %d人 の部署を決める" % count if count else "まとめて配属"
		for button in _live["batch_move"]:
			button.disabled = count == 0
			button.tooltip_text = "左の四角で仲間を選んでください。" if not count else "%sを%s" % [summary, button.text]
		_live["batch_hint"].text = "選んだ人　" + summary if count else "名前の左にチェックを付けると、まとめて部署を変えられます。"
	if _live.has("view"):
		_live["view"].update_from(w)
	for action in ["rest", "eat"]:
		if _live.has("life_%s" % action):
			var reason: String = w.ai.life_action_reason(action)
			var button: Button = _live["life_%s" % action]
			if button.button_pressed: continue
			if action=="eat":
				var cancel:bool = w.ai.can_cancel_meal()
				button.set_meta("cancel_meal",cancel)
				button.text="食事を取り消す" if cancel else "食事を促す"
				if cancel: reason=""
			button.disabled = not reason.is_empty()
			button.tooltip_text = reason
	if _live.has("life_pending"):
		var pending: String = w.ai.life_request
		_live["life_pending"].visible = not pending.is_empty()
		var when := "「仕事を再開」の後" if w.ai.return_request and w.ai.state==CharacterAI.State.RETURN_BASE else "安全な区切り"
		_live["life_pending"].text = "%sのお願い　%sで実行" % ["休憩" if pending=="rest" else "食事",when] if not pending.is_empty() else ""
	if _live.has("weapon"):
		_refresh_comparison(w,"weapon")
		_live["weapon"].text = "いま　%s\n使える数　簡易槍 %d　カービン %d" % [ItemDB.name_of(w.weapon) if w.weapon >= 0 else "なし", AutoCraftGuard.available(game, GameData.Item.SIMPLE_SPEAR),AutoCraftGuard.available(game, GameData.Item.RIFLE)]
		_refresh_item_visual("weapon_visual", "武器", w.weapon)
		var equip_reason: String = game.weapon_change_reason(w, true)
		var off_reason: String = game.weapon_change_reason(w, false)
		_live["weapon_equip"].disabled = not equip_reason.is_empty()
		_live["weapon_equip"].tooltip_text = equip_reason
		_live["weapon_off"].tooltip_text = off_reason
		_live["weapon_off"].disabled = not off_reason.is_empty()
		_live["weapon_rifle"].disabled = not game.weapon_change_reason(w, true, GameData.Item.RIFLE).is_empty()
		_live["weapon_rifle"].tooltip_text = game.weapon_change_reason(w, true, GameData.Item.RIFLE)
		_live["weapon_reason"].text = _gear_reason(w, "weapon", GameData.Item.SIMPLE_SPEAR, off_reason)
		_live["weapon_reason"].visible = not _live["weapon_reason"].text.is_empty()
	if _live.has("work_support"):
		_refresh_comparison(w,"work_support")
		_live["handcart"].disabled = not game.work_support_change_reason(w,true,GameData.Item.HANDCART).is_empty()
		_live["handcart"].tooltip_text = game.work_support_change_reason(w,true,GameData.Item.HANDCART)
		_live["work_support"].text = "いま　%s\n使える数　フレーム %d　荷車 %d" % [ItemDB.name_of(w.work_support) if w.work_support >= 0 else "なし", AutoCraftGuard.available(game, GameData.Item.HAUL_FRAME),AutoCraftGuard.available(game, GameData.Item.HANDCART)]
		_refresh_item_visual("work_support_visual", "補助", w.work_support)
		var equip_reason: String = game.work_support_change_reason(w, true)
		var off_reason: String = game.work_support_change_reason(w, false)
		_live["work_support_equip"].disabled = not equip_reason.is_empty()
		_live["work_support_equip"].tooltip_text = equip_reason
		_live["work_support_off"].tooltip_text = off_reason
		_live["work_support_off"].disabled = not off_reason.is_empty()
		_live["work_support_reason"].text = _gear_reason(w, "work_support", GameData.Item.HAUL_FRAME, off_reason)
		_live["work_support_reason"].visible = not _live["work_support_reason"].text.is_empty()
	if _live.has("tool_auto"):
		var auto: Button = _live["tool_auto"]
		var text := "全員の道具はおまかせ中　　押すと自分で選べます" if game.tool_auto else "全員の道具を自分で選択中　　押すとおまかせに戻ります"
		if auto.text != text:
			auto.text = text
			Brass.dress(auto, "check" if game.tool_auto else "work", "on" if game.tool_auto else "plain")
		auto.tooltip_text = "おまかせにすると、倉庫にある道具を得意な仲間に配ります。"
	for slot in GatherDB.SLOTS:
		if not _live.has("tool_%s" % slot):
			continue
		var cur: int = int(w.tools.get(slot, -1))
		_live["tool_%s" % slot].text = "%s：%s" % [GatherDB.SLOTS[slot], GatherDB.tool_def(cur)["name"]]
		_refresh_item_visual("tool_visual_%s" % slot, GatherDB.SLOTS[slot], cur)
		if _live.has("tool_select_%s" % slot):
			_update_tool_controls(w, slot)
		var parts: Array[String] = []
		for kind in GatherDB.POINTS:
			if GatherDB.POINTS[kind]["slot"] != slot:
				continue
			parts.append(GatherDB.result_text(kind, cur, w.ranks.get(GameData.Field.GATHERER, 0), w.field_mult(GameData.Field.GATHERER)))
		_live["yield_%s" % slot].text = " ／ ".join(PackedStringArray(parts))
	for job in GameData.job_list():
		if job != GameData.Job.REST and _live.has("eff_%d" % job):
			_live["eff_%d" % job].text = "%s ×%.2f" % [GameData.JOB_NAMES[job], w.skill_mult(job)]
		if _live.has("prio_%d" % job):
			var n: int = w.priorities.get(job, 0)
			_live["less_%d" % job].disabled = n <= 0
			_live["more_%d" % job].disabled = n >= GameData.MAX_PRIORITY
			_live["prio_%d" % job].text = ("★".repeat(n) + "☆".repeat(GameData.MAX_PRIORITY - n)) if n > 0 else "しない"


func _refresh_item_visual(key: String, label: String, item: int) -> void:
	if not _live.has(key):
		return
	var box: Container = _live[key]
	if box.get_meta("item",-2) == item: return
	box.set_meta("item",item)
	UIKit.clear(box)
	if key in ["weapon_visual","work_support_visual"]:
		box.add_child(ItemWidgets.icon_frame(item,34.0) if item >= 0 else _empty_item_frame(label,34.0))
	else:
		_add_item_slot(box, label, item)


func _update_header(w) -> void:
	if not is_instance_valid(w) or not game.workers.has(w) or _header.is_empty():
		return
	_header["portrait"].texture = _portrait_of(w)
	var number: int = game.crew_alerts.number_of(w) if game.crew_alerts != null else 0
	var department := "　" + str(GameData.FIELD_NAMES[w.dept]) if GameData.department_visible(w.dept) else ""
	_header["name"].text = ("No.%02d " % number if number > 0 else "") + w.char_name + department
	var doing: String = w.ai.status_text()
	_header["action"].text = "いま　" + ("次の仕事を探しています" if doing == CharacterAI.STATE_TEXT[CharacterAI.State.SEARCH] else doing)
	var directives: Array[String] = []
	if w.ai.return_request:
		directives.append("「仕事を再開」で待機を解除")
	var rescue_case: Dictionary = game.operations.rescue_case_for(w) if game != null and game.operations != null else {}
	if not rescue_case.is_empty():
		directives.append(_rescue_status_text(w, rescue_case))
	elif game != null and game.operations != null and game.operations.rescue_carrier_phase(w) in ["assigned", "carried"]:
		directives.append("救助担当：搬送を優先")
	if w.ai.manual_job == GameData.Job.REPAIR:
		directives.append("\u4fee\u7406\u6307\u793a: \u53d7\u4ed8\u4e2d")
	if not w.ai.life_request.is_empty():
		directives.append(("休憩" if w.ai.life_request == "rest" else "食事") + "：受付中")
	_header["instruction"].text = " / ".join(PackedStringArray(directives)) if not directives.is_empty() else "仕事はおまかせ"
	var warning := _important_warning(w)
	var has_warning := warning != "重要な不調：なし"
	_header["warning"].visible = has_warning
	_header["warning"].text = warning.replace("重要な不調：", "不調：") if has_warning else ""
	_header["warning"].modulate = CrewStatusDB.COLOR_DANGER if has_warning else Color.WHITE
	var return_reason: String = "" if w.ai.return_request else w.ai.return_action_reason()
	var returning: Button = _header["return"]
	returning.disabled = not return_reason.is_empty()
	returning.text = "仕事を再開" if w.ai.return_request else "舟に戻す"
	returning.tooltip_text = return_reason if not return_reason.is_empty() else "この人だけ舟に戻します。ほかの人は仕事を続けます。"
	if w.ai.return_request:
		returning.tooltip_text = "帰還の指示を取り消します。次の安全な区切りから、仕事を再開します。"
	var repair: Button = _header["repair"]
	var info: Dictionary = game.repair_order_info()
	var repair_reason: String = ""
	if w.ai.manual_job != GameData.Job.REPAIR:
		if info["assigned"] != null:
			repair_reason = "\u4ed6\u306e\u4ef2\u9593\u304c\u4fee\u7406\u6307\u793a\u3092\u5f15\u304d\u53d7\u3051\u3066\u3044\u307e\u3059"
		elif int(info["missing"]) > 0:
			repair_reason = game.repair_stock_hint()
		else:
			repair_reason = w.ai.manual_repair_reason()
	repair.text = "修理を取消" if w.ai.manual_job == GameData.Job.REPAIR else "修理を任せる"
	repair.disabled = w.ai.manual_job != GameData.Job.REPAIR and not repair_reason.is_empty()
	var repair_cost := "応急修理板 1枚で修理します（作業 %.1f秒）。修理後は仕事に戻ります。" % CharacterAI.REPAIR_TIME
	repair.tooltip_text = "修理を取り消して元の仕事に戻します。" if w.ai.manual_job == GameData.Job.REPAIR else (repair_reason if not repair_reason.is_empty() else repair_cost)
	var rest_reason: String = w.ai.life_action_reason("rest")
	var rest: Button = _header["rest"]
	rest.disabled = not rest_reason.is_empty()
	rest.tooltip_text = rest_reason if not rest_reason.is_empty() else "この人だけ、仕事が一区切りついたら休みます。"
	var hovered := get_viewport().gui_get_hovered_control() as Button
	if hovered in [returning, repair, rest, _header["follow"]]:
		_action_hint(hovered)


## Starting profiles can belong to a department hidden from manual assignment.
## Ask only if moving would make the original post impossible to select again.
func _ask_assignment(members: Array, f: int) -> void:
	_clear_assignment()
	var names := PackedStringArray()
	for w in members:
		if not is_instance_valid(w) or w not in game.workers: return
		if w.dept in GameData.HIDDEN_DEPARTMENTS:
			names.append(w.char_name)
	if names.is_empty():
		_move(members, f)
		return
	var subject := "%sを" % names[0] if members.size() == 1 else "選んだ%d人を" % members.size()
	_live["confirm_text"].text = "%sは元の部署に戻せません。%s%sへ移しますか？" % ["、".join(names), subject, GameData.FIELD_NAMES[f]]
	_live["pending_move"] = {"workers": members, "target": f}
	_live["consent"].show()


func _clear_assignment() -> void:
	if _live.has("consent"): _live["consent"].hide()
	_live.erase("pending_move")


func _accept_assignment() -> void:
	if not _live.has("pending_move"): return
	var plan: Dictionary = _live.pending_move
	_clear_assignment()
	for w in plan.workers:
		if not is_instance_valid(w) or w not in game.workers: return
	_move(plan.workers, plan.target)


## 仲間（1人でも複数でも）を部署 f へ移す。移動先の部署の一覧に切り替えて追う。
func _move(list: Array, f: int) -> void:
	if list.is_empty() or not GameData.department_visible(f):
		return
	for w in list:
		w.dept = f
	_filter = f
	_refresh_depts()
	_picker.refresh()
	_build_detail()
	var names := PackedStringArray()
	for w in list: names.append(w.char_name)
	_hint_line.text = "%sを%sに配属しました。" % ["、".join(names), GameData.FIELD_NAMES[f]]
	_hint_line.add_theme_color_override("font_color", Brass.MINT)


func _prio(w, job: int, d: int) -> void:
	if not is_instance_valid(w) or w != _worker or job == GameData.Job.REST:
		return
	w.set_priority(job, w.priorities.get(job, 0) + d)
	_update_live()


func _section(text: String) -> Label:
	var sp := Control.new()
	sp.custom_minimum_size = Vector2(0, 4)
	_body.add_child(sp)
	var title := _wrapped_label(text, 17, Brass.GOLD)
	_body.add_child(title)
	return title


## 過去の表示設定に非表示部署が残っていても、配属データを変更せず全員一覧へ戻す。
func _normalize_filter() -> void:
	if _filter >= 0 and not GameData.department_visible(_filter):
		_filter = -1


## 長い名前・得意分野・説明でも、右側の表示幅を押し広げない。
func _wrapped_label(text: String, font_size: int = 15, color: Color = UIKit.C_TEXT) -> Label:
	var l := UIKit.lbl(text, font_size, color)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return l


## ランクを8マスのバーで表す（E=1マス … SSS=8マス）。
func _rank_bar(rank: int) -> Control:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 3)
	h.custom_minimum_size = Vector2(260, 18)
	for i in 8:
		var c := ColorRect.new()
		c.custom_minimum_size = Vector2(28, 14)
		c.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		c.color = Color("f2c14e") if i <= rank else Color("2a2e36")
		h.add_child(c)
	return h
