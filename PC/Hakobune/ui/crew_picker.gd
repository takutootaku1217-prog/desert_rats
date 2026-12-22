class_name CrewPicker
extends VBoxContainer
## 仲間の一覧（チェックで複数選択できる）。管理画面のほか、遠征メンバーの選出などでも使い回す部品。
##  - 名前を押す → focused（詳細を見る対象）
##  - チェックを付ける → 選択（まとめて操作する対象）
##  - 「全選択」「解除」「S以上」でまとめて選べる

signal focused(worker)
signal selection_changed

var source: Callable                 # 一覧に出す仲間の配列を返す関数
var number_source: Callable          # 番号表示が必要な管理画面だけが指定する（Noの保存は通知HUDが担当）
var selected := {}                   # Worker -> true
var focus_worker = null

var _box: VBoxContainer
var _count: Label
var _scroll: ScrollContainer
var _rows := {}                      # Worker -> Button
var _refresh_revision := 0
var compact := false                  # 個体詳細では顔＋名前の細い一覧、遠征などの既存用途は従来幅
const Brass := preload("res://ui/voyage/brass.gd")
var _head: Label
var _tools: HBoxContainer
var _checks := {}
const S_RANK := 5                    # S 以上


func _init() -> void:
	custom_minimum_size = Vector2(290, 0)
	add_theme_constant_override("separation", 6)
	var head := HBoxContainer.new()
	add_child(head)
	var t := UIKit.lbl("メンバー", 15, UIKit.C_DIM)
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(t)
	_head = t
	_count = UIKit.lbl("", 14, UIKit.C_ACCENT)
	head.add_child(_count)
	var bar := HBoxContainer.new()
	bar.add_theme_constant_override("separation", 4)
	add_child(bar)
	_tools = bar
	for spec in [["全選択", select_all], ["解除", clear_selection], ["S以上", select_s_up]]:
		var b := UIKit.button(spec[0], spec[1])
		b.alignment = HORIZONTAL_ALIGNMENT_CENTER
		b.custom_minimum_size = Vector2(88, 30)
		bar.add_child(b)
	_scroll = ScrollContainer.new()
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(_scroll)
	_box = VBoxContainer.new()
	_box.custom_minimum_size = Vector2(282, 0)
	_box.add_theme_constant_override("separation", 4)
	_scroll.add_child(_box)


## 個体詳細では、部署の常設列をなくして右の情報カードを広く取る。
## 複数選択・絞り込みの機能は同じ部品のまま残す。
func set_compact(value: bool) -> void:
	compact = value
	custom_minimum_size = Vector2(278 if compact else 290, 0)
	_box.custom_minimum_size = Vector2(256 if compact else 282, 0)
	if compact:
		_head.text = "まとめて選ぶ"
		_head.add_theme_font_size_override("font_size", 17)
		_count.add_theme_font_size_override("font_size", 17)
		var hints := ["一覧にいる人を全員チェックします", "全員のチェックを外します", "一覧でランクS以上の人にチェックを足します"]
		for i in _tools.get_child_count():
			var b: Button = _tools.get_child(i)
			Brass.dress(b, "", "plain", 17)
			b.custom_minimum_size = Vector2(90, 44)
			b.tooltip_text = hints[i]
	if source.is_valid():
		refresh()


func refresh() -> void:
	for w in selected.keys():
		if not is_instance_valid(w):
			selected.erase(w)
	UIKit.clear(_box)
	_rows.clear()
	_checks.clear()
	var list: Array = source.call() if source.is_valid() else []
	if list.is_empty():
		_box.add_child(UIKit.lbl("この部署に仲間はいません" if compact else "選べる仲間はいません", 16, UIKit.C_DIM))
	for w in list:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 4)
		_box.add_child(row)
		var cb := CheckBox.new()
		cb.button_pressed = selected.has(w)
		cb.focus_mode = Control.FOCUS_NONE
		cb.custom_minimum_size = Vector2(28 if compact else 34, 44 if compact else 40)
		if compact:
			cb.custom_minimum_size = Vector2(44, 58)
			cb.flat = false
			cb.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
			cb.alignment = HORIZONTAL_ALIGNMENT_CENTER
			cb.tooltip_text = "%sをまとめて配属する人や救助役に選びます" % w.char_name
			_checks[w] = cb
			_mark(cb)
		cb.toggled.connect(func(on): _set_selected(w, on))
		row.add_child(cb)
		var number: int = int(number_source.call(w)) if number_source.is_valid() else 0
		var prefix: String = "No.%02d " % number if number > 0 else ""
		var text := "%s%s" % [prefix, w.char_name] if compact else "%s%s  Lv%d  %s" % [prefix, w.char_name, w.level, w.rank_letter()]
		var b := UIKit.button(text, func(): set_focus(w))
		b.custom_minimum_size = Vector2(206 if compact else 236, 58 if compact else 40)
		b.clip_text = true
		b.tooltip_text = "%s Lv%d %s" % [prefix + w.char_name, w.level, w.rank_letter()]
		if compact:
			var dept: String = GameData.FIELD_NAMES[w.dept] if GameData.department_visible(w.dept) else "配属前" if w.dept < 0 else "別の部署"
			b.text += "\n%s  Lv%d・%s" % [dept, w.level, w.rank_letter()]
			b.expand_icon = true
			b.add_theme_constant_override("icon_max_width", 37)
		_highlight(b, w)
		row.add_child(b)
		_rows[w] = b
	_update_count()
	_refresh_revision += 1
	call_deferred("_ensure_focus_after_layout", _refresh_revision)


func set_focus(w) -> void:
	focus_worker = w
	for k in _rows:
		_highlight(_rows[k], k)
	_ensure_focus_visible()
	focused.emit(w)


func _highlight(b: Button, w) -> void:
	if not compact:
		UIKit.style(b, w == focus_worker)
		return
	Brass.dress(b, "", "gold" if w == focus_worker else "sea", 16)
	b.icon = _portrait_of(w)
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT


## Keep checking and opening a card separate, even without color.
func _mark(cb: CheckBox) -> void:
	cb.add_theme_stylebox_override("normal", Brass.plate(Color("b0c5be"), Color("f0debd"), 11))
	cb.add_theme_stylebox_override("pressed", Brass.plate(Color("175249"), Brass.MINT, 9))
	cb.add_theme_stylebox_override("hover", Brass.plate(Color("f0e5c8"), Brass.GOLD, 11))
	cb.add_theme_stylebox_override("hover_pressed", Brass.plate(Color("1d605c"), Brass.GOLD, 9))
	cb.add_theme_icon_override("checked", Brass.icon("check"))
	cb.add_theme_color_override("checkbox_unchecked_color", Brass.IVORY)


func _portrait_of(w) -> Texture2D:
	return preload("res://scripts/crew_side.gd").portrait(w)


## 行の再生成や絞り込みで変わる最小サイズ・スクロール範囲の配置が済んでから合わせる。
func _ensure_focus_after_layout(revision: int, remaining_frames: int = 2) -> void:
	if revision != _refresh_revision or not is_inside_tree():
		return
	if remaining_frames > 0:
		# 名前付きメソッドへの接続は、この一覧が解放されたとき自動で解除される。
		get_tree().process_frame.connect(_ensure_focus_after_layout.bind(revision, remaining_frames - 1), CONNECT_ONE_SHOT)
		return
	_ensure_focus_visible()


## 開き直したときも、閲覧中の仲間の行がスクロール範囲内に見えるようにする。
func _ensure_focus_visible() -> void:
	if not is_instance_valid(focus_worker) or not _rows.has(focus_worker) or not _scroll.is_visible_in_tree():
		return
	_scroll.ensure_control_visible(_rows[focus_worker])


func _visible_workers() -> Array:
	return _rows.keys()


func _set_selected(w, on: bool) -> void:
	if on:
		selected[w] = true
	else:
		selected.erase(w)
	_update_count()
	selection_changed.emit()


func select_all() -> void:
	for w in _visible_workers():
		selected[w] = true
	refresh()
	selection_changed.emit()


func select_s_up() -> void:
	for w in _visible_workers():
		if w.best_rank() >= S_RANK:
			selected[w] = true
	refresh()
	selection_changed.emit()


func clear_selection() -> void:
	selected.clear()
	refresh()
	selection_changed.emit()


func selected_list() -> Array:
	var l: Array = []
	for w in selected.keys():
		if is_instance_valid(w):
			l.append(w)
	return l


func _update_count() -> void:
	if compact:
		var hidden := 0
		for w in selected:
			if not _rows.has(w): hidden += 1
		_count.text = "%d人" % selected.size()
		if hidden:
			_count.text += "（ほかの部署%d）" % hidden
		return
	_count.text = "選択 %d人" % selected.size() if selected.size() > 0 else ""
