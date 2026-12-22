class_name CraftUI
extends CanvasLayer
## 制作の画面（F キーまたは右の「制作 (F)」ボタン。インベントリの［制作］からも開く）。ARK のエングラムのように、
## 「いま作れる物」だけでなく「まだ作れない物」も一覧で見られる。作れる／作れないは、文字ではなく、色・印（✓ × 鍵）・アイコンの明暗で一瞬で分かる。
##  - 上: 分類の切り替え（道具・建設・料理・加工…。エントリのある分類だけ。data/crafting.gd）。
##  - 左: その分類の制作の一覧（作る物のアイコン・名前・状態の札）。
##  - 右: 選んだ物の詳細。必要な材料を「いまある数 / 必要な数」と印で見せる（足りない材料は赤く、アイコンが暗くなる）。
##       数量（1回・5回・全部）を選んで［制作］。足りないときは、倉庫にあるか（［素材を運ぶ］で作業場へ）・倉庫にも足りないかを示す。
##       まだ作れない物は、何をすれば解放されるか（必要な設備の建設）を示す。
## 加工の材料は「作業場」にある分だけを使う（倉庫から運ぶまで使えない）。建設は、これまでの建設の依頼（材料は仲間が倉庫から自動で運ぶ）。
## 表の中身は data/crafting.gd（CraftDB）。レシピそのものは GameData.RECIPES と FacilityDB のまま。見た目は仮で、素材（絵）を差し替えられる。

const Workshop = preload("res://ui/workshop_guide.gd")
const Panels := preload("res://ui/craftdesk/panels.gd")
const Plan := preload("res://ui/craftdesk/plan.gd")
const Compare := preload("res://ui/craftdesk/comparison.gd")
var _was_paused := false
var _columns: HBoxContainer
var _side: VBoxContainer
var _jobs_scroll: ScrollContainer
var _jobs_list: VBoxContainer
var _jobs_button: Button
var _jobs := false
var _member_index := 0
var _source_item := -1
var _confirm_cancel := ""
var _planned := {}
var _progress_by_recipe := {}
var _fitted := {}
var _cancelled := {}
var _return_recipe := ""
var _footer: Label
var _receipt: PanelContainer
var _receipt_timer := 0.0
var _modern := false
var _more := false
var _reveal_selection := false
var _back: Button
var game
var _overlay: Control
var _cat := ""                                  # 選んでいる分類
var _key := ""                                  # 選んでいる制作（CraftDB のエントリの key）
var _cat_row: HBoxContainer
var _list: VBoxContainer
var _detail: VBoxContainer
var _sig := ""
var _t := 0.0
var _qty: QtyPicker
var _qty_val := 1
var _craft_btn: Button
var _carry_btn: Button
var _msg: Label
var _msg_text := ""

const C_SEL := Color("f2c14e")

# The left column shares space with the selection diamond and live status.
# Keep the full title in the detail pane and tooltip, including the recipe.
const LIST_NAMES := {
	"build:bed":"寝床の設置", "bed_pack":"寝床を作る",
	"build:cargo_rack":"収納箱の設置", "storage_box":"収納箱を作る",
	"build:storage_upgrade":"収納を補強", "build:parallel_bench":"加工台を増設",
	"repair_stone":"修理板・石＋木材", "repair_iron":"修理板・鉄＋木材",
	"repair_hide":"修理板・皮＋骨",
}


func _ready() -> void:
	_modern = game.get_meta("quarry_winch_trial", false)
	layer = 26
	if _modern:
		process_mode = Node.PROCESS_MODE_ALWAYS
		if game.processing_handoff != null:
			game.processing_handoff.delivered.connect(_show_receipt)
	var btn_layer := CanvasLayer.new()
	btn_layer.layer = 12
	add_child(btn_layer)
	var btn := UIKit.button("制作 (F)", toggle)
	btn.position = Vector2(1000, 470)
	btn.custom_minimum_size = Vector2(272, 32)
	btn_layer.add_child(btn)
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
	panel.add_theme_stylebox_override("panel", UIKit.box(Color("1b1e24", 0.98), Color("636b7a"), 4, 12))
	if _modern:
		panel.add_theme_stylebox_override("panel", UIKit.box(Workshop.INK, Workshop.EDGE, 2, 12))
	panel.position = Vector2(22, 14) if _modern else Vector2(40, 18)
	panel.custom_minimum_size = Vector2(1236, 692) if _modern else Vector2(1200, 660)
	_overlay.add_child(panel)
	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 8)
	panel.add_child(root)
	var top := HBoxContainer.new()
	root.add_child(top)
	var title := UIKit.lbl("制作", 22, UIKit.C_ACCENT)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(title)
	if _modern:
		title.text = "舟の仕事場"
		title.add_theme_font_size_override("font_size", 25)
		top.add_child(UIKit.lbl("一時停止中　閉じると進みます",16,UIKit.C_DIM))
		for pair in [["鉄を作る", "smelt"], ["鉄製ピッケル", "tool_pick"], ["棘よけ籠", "thorn_creel"], ["調理", "cook"]]:
			top.add_child(UIKit.button(pair[0], open_entry.bind(pair[1])))
	top.add_child(UIKit.button("持ち物 (Tab)" if _modern else "インベントリへ (Tab)", func(): game.inventory_ui.open()))
	_back = UIKit.button("閉じる (F / Esc)", close)
	top.add_child(_back)
	if _modern:
		top.add_theme_constant_override("separation", 10)
		for button in top.get_children():
			if button is Button:
				Workshop.style(button)
				Panels.inset(button)
	_cat_row = HBoxContainer.new()
	_cat_row.add_theme_constant_override("separation", 6)
	root.add_child(_cat_row)
	var cols := HBoxContainer.new()
	_columns = cols
	cols.add_theme_constant_override("separation", 12 if _modern else 18)
	cols.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_child(cols)
	var sc := ScrollContainer.new()
	sc.custom_minimum_size = Vector2(326, 478) if _modern else Vector2(500, 540)
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	cols.add_child(sc)
	_list = VBoxContainer.new()
	_list.add_theme_constant_override("separation", 4)
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.add_child(_list)
	_detail = VBoxContainer.new()
	_detail.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_detail.add_theme_constant_override("separation", 8)
	var detail_scroll := ScrollContainer.new()
	detail_scroll.custom_minimum_size = Vector2(552, 478) if _modern else Vector2(620, 540)
	detail_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	detail_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cols.add_child(detail_scroll)
	detail_scroll.add_child(_detail)
	if _modern:
		_detail.add_theme_constant_override("separation",6)
		_side = VBoxContainer.new()
		_side.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_side.add_theme_constant_override("separation",8)
		var side_scroll := ScrollContainer.new()
		side_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		side_scroll.custom_minimum_size = Vector2(304,478)
		cols.add_child(side_scroll)
		side_scroll.add_child(_side)
		_jobs_scroll = ScrollContainer.new()
		_jobs_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		_jobs_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
		_jobs_list = VBoxContainer.new()
		_jobs_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_jobs_list.add_theme_constant_override("separation",8)
		_jobs_scroll.add_child(_jobs_list)
		root.add_child(_jobs_scroll)
		_jobs_scroll.hide()
		_footer = Panels.line(Panels.band(root,5),"",17,UIKit.GOLD)
		_footer.clip_text = true
		_footer.custom_minimum_size.y = 26


# ---------------------------------------------------------------- 開閉
func toggle() -> void:
	if _overlay.visible:
		close()
	else:
		open()


func open() -> void:
	game.close_other_panels(self)
	if _modern and not _overlay.visible:
		_was_paused = get_tree().paused
		get_tree().paused = true
		_hide_receipt()
		_return_recipe = ""
		_cancelled.clear()
		_member_index = 2 if _key in ["simple_spear","rifle"] and game.workers.size() >= 3 else 0
	_jobs = false
	_overlay.visible = true
	if _modern:
		var gate = game.mine_arrival_gate
		_back.text = "加工場に戻る" if gate != null and gate.upgrade_panel != null and gate.upgrade_panel.visible else "戻る (Esc)"
		_reset_detail()
		_list.get_parent().scroll_vertical = 0
		_reveal_selection = true
	if _cat == "":
		var cats := CraftDB.categories_in_use()
		_cat = cats[0] if not cats.is_empty() else ""
	_refresh(true)


## 特定の制作を選んで開く（インベントリの「使い道」などから）
func open_entry(key: String) -> void:
	if game.get_meta("quarry_upgrade_trial", false): _qty_val = 1
	var e := CraftDB.entry_of(key, game)
	if not e.is_empty():
		_cat = e["cat"]
		_key = key
	open()


func close() -> void:
	if not is_open(): return
	_overlay.visible = false
	if _modern and not game.game_over: get_tree().paused = _was_paused


func is_open() -> bool:
	return _overlay != null and _overlay.visible


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_F:
			if _modern and get_tree().paused and not is_open(): return
			get_viewport().set_input_as_handled()
			toggle()
		elif event.keycode == KEY_TAB and _modern and is_open():
			get_viewport().set_input_as_handled()
			game.inventory_ui.open()
		elif event.keycode == KEY_ESCAPE and _overlay.visible:
			get_viewport().set_input_as_handled()
			if _modern and _confirm_cancel:
				_keep_order()
				return
			close()


func _process(delta: float) -> void:
	if _receipt_timer > 0.0:
		_receipt_timer -= delta
		if _receipt_timer <= 0 or not _receipt_allowed():
			_hide_receipt()
		elif is_instance_valid(_receipt):
			_receipt.modulate.a = minf(1.0, _receipt_timer * 3.2)
	if _modern: return # The desk freezes the simulation. Actions explicitly refresh it.
	if not _overlay.visible:
		return
	_t += delta
	if _t >= 0.25:
		_t = 0.0
		_refresh()


# ---------------------------------------------------------------- 状態
func _entries() -> Array:
	return CraftDB.entries_of(_cat, game)


func selected_entry() -> Dictionary:
	if _key == "":
		return {}
	return CraftDB.entry_of(_key, game)


func _reset_detail() -> void:
	_confirm_cancel = ""
	_fitted.clear()
	_source_item = -1
	_jobs = false
	if _side != null: _side.get_parent().scroll_vertical = 0
	_msg_text = ""
	_more = false
	_detail.get_parent().scroll_vertical = 0

func _select_cat(c: String) -> void:
	if _modern:
		_reset_detail()
		_list.get_parent().scroll_vertical = 0
		_qty_val = 1
	_cat = c
	_key = ""
	_msg_text = ""
	_refresh(true)


func _select_entry(k: String) -> void:
	if _modern: _reset_detail()
	if k != _key:
		_qty_val = 1
	_key = k
	_msg_text = ""
	_refresh(true)


func _say(text: String) -> void:
	_msg_text = text
	if _modern:
		_footer.text = text
		_footer.tooltip_text = text
	if is_instance_valid(_msg):
		_msg.text = text


func _has_held_button(node: Node) -> bool:
	# Toggle state is persistent, not a held gesture. Ordinary action buttons
	# must survive until release so rebuilding cannot swallow their click.
	if node is BaseButton and not node.toggle_mode and node.is_pressed():
		return true
	for child in node.get_children():
		if _has_held_button(child):
			return true
	return false


func _refresh(force := false) -> void:
	if not force and _has_held_button(_overlay):
		return
	var focus:=get_viewport().gui_get_focus_owner()
	if not force and focus is LineEdit and _detail.is_ancestor_of(focus):return
	if game == null or game.storage == null:
		return
	if _cat == "" or not CraftDB.categories_in_use().has(_cat):
		var cats := CraftDB.categories_in_use()
		_cat = cats[0] if not cats.is_empty() else ""
	var es := _entries()
	if selected_entry().is_empty() or selected_entry()["cat"] != _cat:
		_key = es[0]["key"] if not es.is_empty() else ""
	if _modern:
		# The modal freezes work. Repaint only the visible view after user
		# actions. Do not stringify the live orders or scan the whole field.
		_progress_by_recipe.clear()
		_planned = ProductionPlan.requested_inputs(game,true)
		_rebuild_cats()
		_columns.visible = not _jobs
		_jobs_scroll.visible = _jobs
		if _jobs:
			Panels.job_list(self)
			_footer.text = _msg_text if _msg_text else "品名を押すと作り方を確認できます。保留を再開するには「再開」を押そう。"
			_footer.tooltip_text = _footer.text
		else:
			_rebuild_list()
			_rebuild_detail()
		return
	# 目印: 分類・選択・各エントリの状態・選んだ物の材料の数・待ち行列
	var parts: Array = [_cat, _key, str(_qty_val),str(game.production_orders),str(game.refill_settings),str(game.procurement_goals),str(game.gather_room()),str(game.workers.map(func(w):return [w.carrying,w.carry_n]))]
	if not selected_entry().is_empty():
		var report: Dictionary = game.processor.manual_status(selected_entry()["id"])
		parts.append(str(report))
	for e in es:
		var ev: Dictionary = _recipe_display(e,1)
		parts.append("%s:%s" % [e["key"], ev["state"]])
	var sel := selected_entry()
	if not sel.is_empty():
		parts.append(CraftDB.detail_text(sel, game))
		if _is_smith_recipe(sel):
			parts.append(_smith_recipe_text())
			parts.append(str([game.storage.count_of(GameData.Item.SIMPLE_SPEAR), game.workers[2].weapon, game.weapon_change_reason(game.workers[2], true)]))
		if game.processing_handoff != null:
			parts.append(game.processing_handoff.selected_port)
		if _is_trial_equip(sel) and not game.workers.is_empty():
			var miner: Worker = game.workers[0]
			parts.append(str([game.storage.count_of(int(sel.out)), miner.tools.get("mine", -1), game.detail.manual_tool_reason(miner)]))
		var evs: Dictionary = CraftDB.evaluate(sel, game, _qty_val, true)
		for r in evs["rows"]:
			parts.append("%d/%d/%d" % [r["item"], r["have"], r["in_storage"]])
		parts.append("%d:%d" % [evs["max_qty"], int(evs["state"] == "ok")])
	for q in game.craft_queue:
		parts.append("q%s:%d" % [q["id"], q["n"]])
	for t in game.transfer_queue:
		parts.append("t%d:%d" % [t["item"], t["n"]])
	var sig := ",".join(PackedStringArray(parts))
	if force or sig != _sig:
		_sig = sig
		_rebuild_cats()
		_rebuild_list()
		_rebuild_detail()


func _rebuild_cats() -> void:
	UIKit.clear(_cat_row)
	for c in CraftDB.categories_in_use():
		var cc: String = c
		var b := UIKit.button(cc, func(): _select_cat(cc))
		b.alignment = HORIZONTAL_ALIGNMENT_CENTER
		b.custom_minimum_size = Vector2(120, 34)
		if _modern:
			b.text = ("◆ " if cc == _cat and not _jobs else "") + cc
			Workshop.style(b, cc == _cat and not _jobs)
			Panels.inset(b)
		else:
			UIKit.style(b, cc == _cat)
		_cat_row.add_child(b)
	if _modern:
		var pad := Control.new()
		pad.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_cat_row.add_child(pad)
		if _return_recipe and _return_recipe != _key:
			Panels.button(_cat_row,"前の品に戻る",_previous_recipe)
		var count := ProductionPlan.pending_count(game)
		var caption := "注文の進み具合と変更" if count == 0 else "注文の変更　待ち %d回" % count
		_jobs_button = Panels.button(_cat_row, "◆ 注文から戻る" if _jobs else caption,_toggle_jobs,_jobs,223)
		_jobs_button.name = "ProductionOrders"


# ---------------------------------------------------------------- 一覧（左）
## 設置する設備とその完成品で同じ絵を使う。
func _entry_item(e: Dictionary) -> int:
	if e["kind"] == "build":
		return FacilityDB.packed_item_of(e["id"])
	return int(e["out"])


# Hold progress only for this modal repaint, never across changes of stock.
func _progress(id: String) -> String:
	if not _progress_by_recipe.has(id):
		_progress_by_recipe[id] = Workshop.state(game,id)
	return _progress_by_recipe[id]

# A second recipe would show a shortage once the first parcel leaves
# storage. This upgrade is unique, so display that parcel's real status.
func _recipe_display(e:Dictionary, qty:int) -> Dictionary:
	var busy: bool = _modern and e.kind=="recipe" and e.id!="thorn_creel" and not _progress(e.id).is_empty()
	return Plan.display(game,e,qty,_planned,busy,_modern)

func _rebuild_list() -> void:
	UIKit.clear(_list)
	for e in _entries():
		var ev: Dictionary = _recipe_display(e,1)
		var selected: bool = e["key"] == _key
		var row := PanelContainer.new()
		row.add_theme_stylebox_override("panel", UIKit.box(Color("2a3140") if selected else Color("23272f"), C_SEL if selected else Color("3a3f4a"), 3 if selected else 2, 4))
		row.tooltip_text = "%s（%s）" % [e["name"], ev.caption]
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 10)
		row.add_child(h)
		var ic := ItemWidgets.icon(_entry_item(e), 38.0 if _modern else 48.0)
		if ev["state"] == "locked":
			ic.modulate = Color(1, 1, 1, 0.4)                            # 解放待ちは暗く
		h.add_child(ic)
		var nm := UIKit.lbl(e["name"], 18, UIKit.C_DIM if ev["state"] == "locked" else UIKit.C_TEXT)
		nm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		nm.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		h.add_child(nm)
		var plate := ItemWidgets.state_plate(ev["state"], 20.0)
		plate.tooltip_text=ev.caption
		plate.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		h.add_child(plate)
		if _modern:
			var pending := _progress(e.id)
			var badge: String = "注文中" if pending else {"ok":"作れる","short":"材料不足","locked":"準備が必要","done":"完成","queued":"注文中","blocked":"満杯"}.get(ev.state,"")
			plate.hide()
			if e.id == "thorn_creel" and ev.caption in ["作業場","運搬中","保留中"]: badge = ev.caption
			elif ev.has("pack_wait"): badge = ev.caption
			elif pending.begins_with("保留"): badge = "保留中"
			elif pending.contains("製作中"): badge = "製作中"
			elif pending.begins_with("完成"): badge = "運搬待ち"
			elif Compare.personal(e.out) and game.workers.any(func(w): return Compare.equipped(w,e.out) == e.out) and not pending: badge = "装備中"
			elif Compare.personal(e.out) and game.storage.count_of(e.out) > 0 and not pending: badge = "倉庫にあり"
			elif ev.state == "ok" and not pending and e.recipe.get("tank_fuel",0.0) > 0.0 and game.base.fuel < ProductionPlan.FURNACE_DISPATCH_FUEL:
				badge = "要給油"
			var color := Workshop.MINT if badge in ["作れる","装備中","倉庫にあり","完成"] else (Compare.DOWN if badge in ["材料不足","満杯"] else Workshop.GOLD)
			row.tooltip_text = "%s　%s" % [e.name,pending if pending else badge]
			h.add_child(UIKit.lbl(badge, 16, color))
			var base := UIKit.box(Workshop.WATER if selected else Workshop.INK, Workshop.GOLD if selected else Workshop.EDGE, 3 if selected else 1, 6)
			row.add_theme_stylebox_override("panel", base)
			row.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
			row.mouse_entered.connect(func(): row.add_theme_stylebox_override("panel", UIKit.box(Color("2d5d60"),Workshop.MINT,2,6)))
			row.mouse_exited.connect(func(): row.add_theme_stylebox_override("panel", base))
			nm.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			nm.text = LIST_NAMES.get(e.key,e.name)
			if selected: nm.text = "◆ " + nm.text
			for label in h.find_children("*", "Control", true, false): label.mouse_filter = Control.MOUSE_FILTER_IGNORE
			h.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var k: String = e["key"]
		row.gui_input.connect(func(evt):
			if evt is InputEventMouseButton and evt.pressed and evt.button_index == MOUSE_BUTTON_LEFT:
				_select_entry(k))
		_list.add_child(row)
		if _modern and selected and _reveal_selection:
			_reveal_selection = false
			call_deferred("_reveal_row", row)


func _reveal_row(row: Control) -> void:
	if is_instance_valid(row) and row.get_parent() == _list:
		_list.get_parent().ensure_control_visible(row)


# ---------------------------------------------------------------- 詳細（右）
func _rebuild_detail() -> void:
	UIKit.clear(_detail)
	_qty = null
	_craft_btn = null
	_carry_btn = null
	_msg = null
	var e := selected_entry()
	if e.is_empty():
		_detail.add_child(UIKit.lbl("制作できる物がありません", 16, UIKit.C_DIM))
		return
	var is_build: bool = e["kind"] == "build"
	if e.id=="thorn_creel": _qty_val=1
	var qty: int = 1 if is_build else _qty_val
	# The picker keeps the amount requested, while the quote covers only
	# what the order can add. At the cap, show the outstanding batch.
	var accepted := Plan.order_room(game,e,qty) if _modern and not is_build and e.id!="thorn_creel" else qty
	var quoted := accepted if accepted > 0 else qty
	var ev: Dictionary = _recipe_display(e,quoted)
	var state: String = ev["state"]
	var spare := Plan.spare_batches(game,e,ev.max_qty,_planned) if _modern else 0
	# A red shortage for the *next* order must never look like a failed
	# build, especially after a delivery or a successful equipment swap.
	var live_order := _progress(e.id) if _modern and not is_build else ""
	var marker: String = state
	var caption: String = ev.caption
	if ev.has("pack_wait"): marker = "queued"
	var return_basket := bool(_modern and e.id == "thorn_creel" and caption == "作業場")
	var resume_basket := bool(_modern and e.id == "thorn_creel" and caption == "保留中")
	var gear := _modern and Compare.personal(e.out)
	var wearer = _recipient() if gear else null
	var wearing: bool = wearer != null and Compare.equipped(wearer,e.out) == e.out
	var stocked: bool = gear and game.storage.count_of(e.out) > 0
	var supply_view := _modern and _source_item>=0 and material_route(_source_item)=="creature" and not _more
	var pending_source := (supply_view or accepted == 0) and not live_order.is_empty() and ProductionPlan.pending_count(game,e.id)>0
	var shown_runs := ProductionPlan.pending_count(game,e.id) if pending_source else quoted
	var additional: bool = _modern and not is_build and e.id != "thorn_creel" and (not live_order.is_empty() or wearing or stocked)
	if additional:
		if live_order:
			marker = "queued"
			caption = "注文中"
			if live_order.contains("製作中"): caption = "製作中"
			elif live_order.begins_with("完成"): caption = "運搬待ち"
			elif live_order.begins_with("保留"): caption = "保留中"
		else:
			marker = "ok"
			caption = "装備中" if wearing else "倉庫にあり"
	# 見出し: 作る物の大きな絵・名前・状態の札
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 14)
	_detail.add_child(head)
	var big := ItemWidgets.icon_frame(_entry_item(e), 50.0 if _modern else 96.0)
	if state == "locked":
		big.modulate = Color(1, 1, 1, 0.5)
	head.add_child(big)
	var hv := VBoxContainer.new()
	hv.add_theme_constant_override("separation", 6)
	head.add_child(hv)
	hv.add_child(UIKit.lbl(e["name"], 22 if _modern else 26, UIKit.C_ACCENT))
	var hs := HBoxContainer.new()
	hs.add_theme_constant_override("separation", 8)
	hv.add_child(hs)
	var plate:=ItemWidgets.state_plate(marker,24.0)
	if marker == "queued" and _modern:
		plate.get_child(0).texture = preload("res://ui/voyage/brass.gd").icon("hold" if caption.begins_with("保留") else ("load" if caption in ["作業場","運搬中"] else "time"))
	plate.tooltip_text=caption
	hs.add_child(plate)
	var sc: Color = ItemWidgets.STATE_COLORS.get(marker, Color.WHITE)
	var status_label := UIKit.lbl(caption, 17 if _modern else 16, sc)
	status_label.name = "OrderStage"
	hs.add_child(status_label)
	# 作るもの（数）と、作業をする場所
	if _modern:
		var count := "" if is_build else "　%d個" % (int(e.n) * shown_runs)
		if additional: count = "　追加%d個" % (int(e.n) * shown_runs)
		if pending_source:count = "　依頼済み %d回"%shown_runs
		var seconds := shown_runs * Plan.seconds(game,e)
		var timing := "基準%.1f秒" % seconds if seconds else "運ぶだけ"
		if is_build and (ev.has("pack_wait") or state=="queued"): timing = ""
		if e.id=="thorn_creel" and caption in ["作業場","運搬中"]: timing = "完成品"
		hs.add_child(UIKit.lbl("%s%s　%s" % [Plan.station(game,e),count,"" if state=="done" else timing],17,Workshop.TEXT))
	elif not is_build:
		var out := HBoxContainer.new()
		out.add_theme_constant_override("separation", 6)
		hv.add_child(out)
		out.add_child(UIKit.lbl("→", 16, UIKit.C_DIM))
		out.add_child(ItemWidgets.icon_frame(int(e["out"]), 24.0))
		out.add_child(UIKit.lbl("×%d" % (int(e["n"]) * qty), 18, UIKit.C_TEXT))
		out.add_child(ItemWidgets.chip(FacilityDB.name_of(String(e["station"])) if e["station"] != "" else "手作業", Color("6f7a8c"), 12))
	if _modern:
		if not supply_view or state in ["locked","blocked"]:
			_quick_info(e, ev, shown_runs)
		if state == "locked" and game.quarry_upgrades != null and e.id in ["tool_pick","smelt_batch"]:
			Panels.locked_station(self,e.id)
		Panels.side(self,e,ev,shown_runs)
		var stock_msg := Plan.stock_hint(e,ev,spare)
		if additional and not live_order:
			stock_msg = "装備中です。もう1つほしいときだけ追加で頼もう。" if wearing else "倉庫にある装備は、作り直さずに右の欄で持たせられます。"
		elif additional and live_order.contains("製作中"):
			stock_msg = "画面を閉じると仕事が進みます。倉庫に届いたら装備できます。" if gear else "画面を閉じると仕事が進みます。完成品は仲間が倉庫へ運びます。"
		_footer.text = _msg_text if _msg_text else stock_msg
		_footer.tooltip_text = _footer.text
	elif e.id=="thorn_creel":
		_detail.add_child(UIKit.lbl("巨樹の森床の手前で結び蔓2、谷か森で木材2。\n作業台で編み、舟に入庫したら森床のうろへ。",16,Color("ffe5b0")))
	elif game.processing_handoff != null and e.id in ["smelt", "smelt_batch", "tool_pick"]:
		var result := GameData.recipe_text(e.recipe)
		var how := "基準 %.1f 秒／回　タンク燃料 %.0f／回" % [e.time, e.recipe.get("tank_fuel", 0.0)]
		if e.id == "tool_pick":
			if game.get_meta("quarry_winch_trial", false):
				how += "　谷の大岩・鉄露頭　4打→3打（3個）"
			else:
				how += "　同じ露岩で一仕事 %d 個" % int(GatherDB.tool_def(GameData.Item.PICKAXE).eff.rock)
		var terms := UIKit.lbl(result + "\n" + how, 17, Color("ffe5b0"))
		terms.name = "UpgradeRecipeGuide"
		terms.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		terms.custom_minimum_size.x = 540
		_detail.add_child(terms)
	elif _is_smith_recipe(e):
		var steps := UIKit.lbl(_smith_recipe_text(), 16, Color("ffe5b0"))
		steps.name = "SmithRecipeGuide"
		steps.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		steps.custom_minimum_size.x = 540
		_detail.add_child(steps)
	elif not is_build:
		var summary := UIKit.lbl("%d回の注文 / 成果%d個 / 基準加工時間 %.1f秒（1回%.1f秒×%d、能力補正前）\n複数回だけまとめ回収：通常3個／フレーム5個。単発・自動は1個ずつ。割引なし。" % [qty,int(e["n"])*qty,float(e["time"])*qty,float(e["time"]),qty],13,UIKit.C_DIM)
		summary.name = "BatchSummary"
		summary.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		summary.custom_minimum_size = Vector2(540,0)
		_detail.add_child(summary)
	var trial_pick := CraftDB.is_quarry_trial_pick(e, game)
	var explanation := CraftDB.detail_text(e, game)
	if explanation != "" and (not _modern or _more):
		var effect := UIKit.lbl(explanation, 17 if trial_pick else 13, UIKit.C_TEXT)
		effect.name = "EffectDetail"
		effect.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		effect.custom_minimum_size = Vector2(540, 0)
		_detail.add_child(effect)
	# 解放待ち・不可の理由と、何をすれば解放されるか
	if ev["reason"] != "" and state != "done" and not _modern:
		var rr := HBoxContainer.new()
		rr.add_theme_constant_override("separation", 6)
		_detail.add_child(rr)
		rr.add_child(ItemWidgets.mark("lock" if state == "locked" else "ng", 20.0))
		rr.add_child(UIKit.lbl(String(ev["reason"]), 16, sc))
	if ev["hint"] != "" and state != "ok" and not _modern:
		var hl := UIKit.lbl(String(ev["hint"]), 13, UIKit.C_DIM)
		hl.autowrap_mode = TextServer.AUTOWRAP_ARBITRARY
		hl.custom_minimum_size = Vector2(500, 0)
		_detail.add_child(hl)
	# 必要な材料: いまある数 / 必要な数 と印
	if _modern and is_build and state in ["done","queued"]:
		Panels.line(_detail,"使える設備です。" if state=="done" else "建設を頼みました。材料は仲間が運びます。",18,Workshop.MINT,440)
	elif e.id=="thorn_creel" and state in ["done","queued"]:
		var receipt:=Plan.basket_hint(Plan.basket_status(game))
		if return_basket: receipt = "下の「倉庫へ戻す」で仲間に運んでもらおう"
		if resume_basket: receipt = "画面を閉じる前に「籠の仕事を再開」を押そう"
		_detail.add_child(UIKit.lbl(receipt,16,sc))
		for row in ev.rows:
			var cost:=HBoxContainer.new()
			cost.add_theme_constant_override("separation",12)
			cost.add_child(ItemWidgets.icon_frame(int(row.item),52.0))
			cost.add_child(UIKit.lbl("%s ×%d　%s" % [ItemDB.name_of(int(row.item)),int(row.need),"使った材料" if caption in ["作業場","運搬中","入庫済み"] else "注文1件分"],16,UIKit.C_TEXT))
			_detail.add_child(cost)
	else:
		if _modern:
			var materials := Panels.horizontal(_detail)
			var extra: bool = additional or ev.get("extra",false)
			var label := "材料　倉庫で使える数" if is_build else ("材料　追加に使える数" if extra else "材料　使える数")
			if pending_source:label="この注文の材料　使える数"
			Panels.line(materials,label + " / 必要な数",18,Workshop.MINT).size_flags_horizontal = Control.SIZE_EXPAND_FILL
			if extra and not pending_source and state not in ["locked","blocked"]:
				Panels.line(materials,Plan.spare_caption(spare),17,Workshop.GOLD if spare > 0 else Compare.DOWN).name = "ExtraBatches"
		else:
			_detail.add_child(UIKit.lbl("必要な材料（%s にある分）" % ev["source"], 13, UIKit.C_DIM))
		for r in ev["rows"]:
			if pending_source:
				# Show accepted requests only. Adding a second kit remains opt-in.
				Panels.material_row(self,Plan.order_material(game,e,r.item,shown_runs))
			elif _modern: Panels.material_row(self,r)
			else: _detail.add_child(_make_req_row(r, state == "locked", trial_pick))
	if not is_build and game.processing_handoff != null and (not _modern or _more):
		var ports := HBoxContainer.new()
		_detail.add_child(ports)
		ports.add_child(UIKit.lbl("次の注文の受渡口", 16, UIKit.C_DIM))
		for option in [["original", "今の位置"], ["warehouse", "倉庫側"]]:
			var button := UIKit.button(option[1], _change_handoff.bind(option[0]))
			UIKit.style(button, option[0] == game.processing_handoff.selected_port)
			ports.add_child(button)
		if game.world.region == "c_quarry" and game.world.phase == "stopped":
			ports.add_child(UIKit.button("車内の運搬を見る", game.mine_arrival_gate.open_handoff_watch.bind(str(e.id))))
	# 数量（加工・道具・料理）と操作
	if not is_build and state != "locked" and e.id!="thorn_creel":
		if not _modern: _detail.add_child(UIKit.lbl("回数", 13, UIKit.C_DIM))
		_qty = QtyPicker.new().setup([1,2,3,5,-1] if _modern else ([1, 3, 5, -1] if game.processing_handoff != null and e.id == "smelt" else [1, 5, -1]))
		if _modern:
			_qty.add_child(UIKit.lbl("追加の回数" if pending_source else "作る回数", 18, Workshop.MINT, 100))
			_qty.move_child(_qty.get_child(-1), 0)
			_qty.add_theme_constant_override("separation", 8)
			for btn in _qty.get_children():
				if btn is Button:
					Workshop.style(btn, btn.text == str(qty))
					Panels.inset(btn)
					btn.custom_minimum_size.x = 42
					if btn.text == "全部":
						btn.disabled = spare <= 0
						btn.tooltip_text = "ほかの注文の分を残して%d回" % spare if spare else "注文に使う材料を残すと、今は追加で作れません"
		var top_n: int = maxi(99, maxi(int(ev["material_qty"]), int(ev["material_with_storage"])))                          # 材料が足りなくても、必要な数を見るために、倉庫の分まで選べる
		if _modern: top_n = 999
		_qty.set_max(top_n, spare if _modern else (int(ev["max_qty"]) if int(ev["max_qty"]) > 0 else int(ev["max_with_storage"])))
		_qty.set_value(_qty_val, false)
		_qty_val = _qty.value
		_qty.changed.connect(func(v):
			_qty_val = v
			_confirm_cancel = ""
			_msg_text = ""
			_refresh(true))
		_detail.add_child(_qty)
	var acts := HBoxContainer.new()
	acts.add_theme_constant_override("separation", 8)
	_detail.add_child(acts)
	if is_build:
		var label := "建設を依頼する"
		var packed := FacilityDB.packed_item_of(e.id)
		if packed >= 0:
			var ready: int = Plan.ready_packs(game,e.id) if _modern else game.storage.count_of(packed)
			label = "完成品を設置する" if ready > 0 else "作って設置する"
			if ev.has("pack_wait"): label = "設置を予約する"
		_craft_btn = UIKit.button(label, _do_build)
		_craft_btn.disabled = not (state in ["ok", "short"])
	elif return_basket:
		_craft_btn = UIKit.button("倉庫へ戻す", _bring_basket_home)
		_craft_btn.tooltip_text = "作業場の籠を１つ、仲間が倉庫へ運びます。材料は使いません。"
	elif resume_basket:
		_craft_btn = UIKit.button("籠の仕事を再開", _order_action.bind(e.id,"resume"))
	else:
		_craft_btn = UIKit.button("1回制作" if qty == 1 else "%d回まとめて制作" % qty, _do_craft)
		_craft_btn.disabled = state == "locked"
		if e.id=="thorn_creel":
			var status:String=game.creel_status()
			_craft_btn.disabled=not status.is_empty() or state!="ok"
			_craft_btn.text=status if status else ("籠を1つ編む" if state=="ok" else "素材を集める")
	_craft_btn.alignment = HORIZONTAL_ALIGNMENT_CENTER
	_craft_btn.custom_minimum_size = Vector2(190, 38)
	if _modern:
		Workshop.style(_craft_btn, not additional)
		Panels.inset(_craft_btn)
		if is_build and state in ["done","queued"]:
			_craft_btn.text = "設置済み" if state=="done" else "建設を依頼済み"
		if not is_build:
			if state == "locked":
				_craft_btn.text = "まだ作れません"
			elif return_basket or resume_basket:
				pass # A recovery action, never a second order.
			elif e.id == "thorn_creel":
				_craft_btn.text = {"done":"倉庫にあります","queued":ev.caption,"ok":"籠を編む"}.get(state,"まだ作れません")
			else:
				if additional:
					_craft_btn.text = ("%d回分を追加する" if state == "ok" else "%d回分を追加予約") % qty
				else:
					_craft_btn.text = "%d回分を予約する" % qty if state != "ok" else "%d回分を頼む" % qty
				if accepted < qty:
					_craft_btn.disabled = accepted == 0
					_craft_btn.text = "予約は999回まで" if not accepted else "%d回分だけ追加予約" % accepted
					var advice := "倉庫から運ぶ予約は、同じ品で999回まで。"
					advice += "「注文の変更」で先の予約を確認しよう。" if not accepted else "選んだ%d回分のうち、今は%d回分まで追加できます。" % [qty,accepted]
					_craft_btn.tooltip_text = advice
					if _msg_text.is_empty():
						_footer.text = advice
						_footer.tooltip_text = advice
	acts.add_child(_craft_btn)
	if not is_build and state != "locked" and e.id!="thorn_creel" and (not _modern or _more):
		_carry_btn = UIKit.button("素材を運ぶ", _do_carry)
		_carry_btn.alignment = HORIZONTAL_ALIGNMENT_CENTER
		_carry_btn.custom_minimum_size = Vector2(150, 38)
		_carry_btn.disabled = not CraftDB.evaluate(e,game,qty).can_transfer
		_carry_btn.tooltip_text = "足りない材料を、倉庫から作業場へ運ぶ（仲間が運ぶ）"
		acts.add_child(_carry_btn)
	if state == "locked" and String(e["station"]) != "" and (game.quarry_upgrades == null or game.quarry_upgrades.locked_reason(e.id).is_empty()):
		var to_build := UIKit.button("建設の画面へ (B)", func(): game.build_ui.open())
		to_build.alignment = HORIZONTAL_ALIGNMENT_CENTER
		to_build.custom_minimum_size = Vector2(160, 38)
		acts.add_child(to_build)
	if not _modern and _is_trial_equip(e) and not game.workers.is_empty():
		var miner: Worker = game.workers[0]
		var item := int(e.out)
		var equipped: bool = miner.tools.get("mine", -1) == item
		if equipped or game.storage.count_of(item) > 0:
			var equip := UIKit.button("%sに装備済み" % miner.char_name if equipped else "採取係の%sに装備" % miner.char_name, func():
				if game.detail.manual_tool_reason(miner).is_empty() and game.equip_tool(miner, item):
					_say("%sが%sを装備しました。" % [miner.char_name, ItemDB.name_of(item)])
				_refresh(true))
			equip.name = "TrialEquip"
			equip.tooltip_text = game.detail.manual_tool_reason(miner)
			equip.disabled = equipped or not equip.tooltip_text.is_empty() or not game.tool_equip_reason(miner, item).is_empty()
			if _modern: Workshop.style(equip, not equipped)
			acts.add_child(equip)
	if not _modern and game.get_meta("quarry_smith_trial", false) and e.id == "simple_spear":
		var guard: Worker = game.workers[2]
		var equipped := guard.weapon == GameData.Item.SIMPLE_SPEAR
		var equip := UIKit.button("%sに装備済み" % guard.char_name if equipped else "護衛の%sに装備" % guard.char_name, func():
			if game.equip_weapon(guard, GameData.Item.SIMPLE_SPEAR):
				_say("%sが倉庫の簡易槍を装備しました。" % guard.char_name)
			_refresh(true))
		equip.name = "SmithEquipSpear"
		equip.tooltip_text = game.weapon_change_reason(guard, true)
		equip.disabled = equipped or not equip.tooltip_text.is_empty()
		acts.add_child(equip)
	_msg = UIKit.lbl(_msg_text, 17 if _modern else 14, UIKit.C_ACCENT)
	_msg.autowrap_mode = TextServer.AUTOWRAP_ARBITRARY
	_msg.custom_minimum_size = Vector2(500, 0)
	_detail.add_child(_msg)
	if _modern: _msg.hide()
	if not is_build:
		var s: Dictionary = game.processor.manual_status(e["id"])
		var status_text := "加工枠 %d（作業者一人につき1枠）\n" % (2 if game.has_facility("parallel_bench") else 1) + "未投入 %d回 / 材料確保・搬入中 %d回 / 投入済・未着手 %d回 / 加工中 %d回（%.1f / %.1f秒）\n完成品未回収 %d個（同じ品目の共有トレイ）。加工中の各枠は取消せず完了させます。" % [s.queued,s.incoming,s.loaded,s.active,s.progress,s.time,s.output]
		var batch_status := UIKit.lbl(status_text,13,UIKit.C_DIM)
		batch_status.name = "BatchStatus"
		batch_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		batch_status.custom_minimum_size = Vector2(540,0)
		if _modern and not _more: batch_status.free()
		else: _detail.add_child(batch_status)
		var rid: String = e["id"]
		var cancel := UIKit.button("この品目の未着手分を取消",func():
			if _modern:
				_order_action(rid,"cancel")
				return
			var count: int = game.cancel_manual_craft(rid)
			_say("始める前の注文を%d回分取り消しました。作り始めた分は続けます。" % count)
			_refresh(true))
		cancel.name = "CancelUnstarted"
		cancel.disabled = s.queued+s.loaded == 0 and not game.production_orders.any(func(q):return q.id==rid) and not game.processor.incoming.any(func(r):return r.id==rid and r.get("player_order",false))
		if _modern:
			var left := Plan.cancellable_count(game,rid)
			if left > 0 and _confirm_cancel == rid:
				cancel.free()
				Panels.confirm_cancel(self,Panels.horizontal(_detail,12),rid,left)
			elif left > 0:
				cancel.text = "未着手の%d回を取り消す" % left
				cancel.disabled = false
				Workshop.style(cancel)
				Panels.inset(cancel)
				Panels.horizontal(_detail).add_child(cancel)
			else: cancel.free()
			if _cancelled.get("id") == rid: Panels.cancelled(self,_detail)
		else: _detail.add_child(cancel)
	if _modern:
		var extra := UIKit.button("詳しい設定を閉じる" if _more else "詳しい設定と注文", func():
			_more = not _more
			_confirm_cancel = ""
			_msg_text = ""
			_refresh(true)
			if _more: _detail.get_parent().set_deferred("scroll_vertical",250)
			else: _detail.get_parent().scroll_vertical = 0)
		Workshop.style(extra)
		Panels.inset(extra)
		if _more: _detail.add_child(extra)
		else: acts.add_child(extra)
		if not _more: return
	_add_production(e,qty)
	_add_queue()


func _quick_info(e: Dictionary, ev: Dictionary, qty: int) -> void:
	var description := ""
	match e.id:
		"tool_pick": description = "硬い鉄の岩が掘れる。木材は谷の木、鉄は鉄鉱石から。"
		"smelt", "smelt_batch":
			description = "谷で採れた鉄鉱石を溶かす。燃料を%.0f使います。" % (qty * float(e.recipe.tank_fuel))
			if game.base.fuel < ProductionPlan.FURNACE_DISPATCH_FUEL:
				description = "先に給油しよう。鉄を作り始めるには燃料が%.0f必要。" % ProductionPlan.FURNACE_DISPATCH_FUEL
		"thorn_creel": description = "森で結び蔓と木を集めて編むと、巨樹のうろに入れる。"
		_: description = CraftDB.detail_text(e, game).get_slice("\n", 0)
	if Compare.personal(e.out):
		description = {
			"tool_pick":"谷で硬い鉄や晶柱を掘るなら鉄製。右で装備する仲間を選ぼう。",
			"handcart":"フレームを倉庫へ戻してから材料として使おう。",
			"haul_frame":"次の運搬から、一度にたくさんの荷物を運べます。",
			"tool_adv_pick":"岩場の採取が速くなります。谷の硬い鉄には鉄製ピッケルが必要です。",
			"simple_spear":"近づく敵から舟を守ります。迎撃の威力が上がります。",
			"rifle":"近づかずに舟を守れます。威力は槍より低めです。"
		}.get(e.id,"装備する仲間を右で選ぶと、持ち替えたときの変化がわかります。")
	elif e.id == "cook": description = "肉からみんなの食料を作ります。倉庫へは仲間が運びます。"
	elif e.kind == "build":
		description = "材料を運んで、使えるところまで仲間が準備します。"
		if ev.state=="done": description = "この設備はもう使えます。"
		elif ev.has("pack_wait"): description = ev.pack_wait
		elif game.build_queue.has(e.id): description = "すでに%d件を設置待ち。下は次に足す1件の分です。" % game.build_queue.count(e.id)
		elif Plan.seconds(game,e) == 0: description = "倉庫の完成品を運んで設置します。"
	elif e.id not in ["smelt","smelt_batch","thorn_creel"]: description = "右で性能や使い道を確認できます。"
	var progress := _progress(e.id)
	var member = _recipient()
	if progress:
		description = "いま　" + progress
	elif Compare.personal(e.out) and member != null and Compare.equipped(member,e.out) == e.out:
		description = "%sが装備中です。下の材料はもう1つ作る分です。" % member.char_name
	elif Compare.personal(e.out) and game.storage.count_of(e.out) > 0:
		description = "倉庫に%d個あります。右で装備する仲間を選ぼう。" % game.storage.count_of(e.out)
	elif ev.state == "locked":
		description = str(ev.reason)
		if e.id in ["smelt_batch","tool_pick"]: description += "。"
	elif ev.state == "blocked":
		description = "倉庫に入りません。回数を減らすか、街で荷物を売ろう。"
	var line := UIKit.lbl(description, 18, Workshop.TEXT)
	line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	line.custom_minimum_size.x = 460
	_detail.add_child(line)

func _change_handoff(port: String) -> void:
	if game.processing_handoff.select_port(port): _refresh(true)

func _is_trial_equip(e: Dictionary) -> bool:
	return CraftDB.is_quarry_trial_pick(e, game) or (game.quarry_upgrades != null and e.id == "tool_pick")

func _is_smith_recipe(e: Dictionary) -> bool:
	return game.get_meta("quarry_smith_trial", false) and e.id in ["simple_spear", "smelt", "tool_hammer"]

func _smith_recipe_text() -> String:
	var smelt := GameData.recipe_by_id("smelt")
	var spear := GameData.recipe_by_id("simple_spear")
	var pick := GameData.recipe_by_id("tool_hammer")
	var bench := FacilityDB.name_of(spear.station) + ("（設置済み）" if game.has_facility(spear.station) else "（建設が必要）")
	return "露岩の小石・落ち木 → %s。装備して鉄鉱脈へ。\n%s（%.1f秒）。タンク燃料 %.0f 消費（現在 %.1f）\n%sを使用。炉の建設は不要。\n%s（%.1f秒）。%sで加工。柄木はCの枯れ木から。" % [
		GameData.recipe_text(pick), GameData.recipe_text(smelt), smelt.time, smelt.tank_fuel, game.base.fuel, FacilityDB.BASE_STATION_NAME,
		GameData.recipe_text(spear), spear.time, bench]

## 材料の1行: アイコン（足りないと暗く）・名前・いまある数 / 必要な数・印（✓ ×）。足りない行は赤く染まる
func _make_req_row(r: Dictionary, locked: bool, show_shortfall := false) -> PanelContainer:
	var ok: bool = r["ok"]
	var row := PanelContainer.new()
	var bg := Color("1f2a22") if ok else Color("32201e")
	var edge := Color("3f6a45") if ok else Color("7a3a34")
	if locked:
		bg = Color("1f2229")
		edge = Color("3a3f4a")
	row.add_theme_stylebox_override("panel", UIKit.box(bg, edge, 2, 4))
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 10)
	row.add_child(h)
	var ic := ItemWidgets.icon(int(r["item"]), 48.0)
	if not ok:
		ic.modulate = Color(0.55, 0.55, 0.6, 1.0)                           # 足りない材料のアイコンは暗い
	h.add_child(ic)
	var nm := UIKit.lbl(ItemDB.name_of(int(r["item"])), 18, UIKit.C_TEXT if ok else UIKit.C_DIM)
	nm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	nm.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(nm)
	var have_l := UIKit.lbl("%d / %d" % [r["have"], r["need"]], 20, ItemWidgets.C_OK if ok else ItemWidgets.C_NG, 90)
	have_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	have_l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(have_l)
	if show_shortfall and not ok:
		h.add_child(UIKit.lbl("あと%d個" % (int(r["need"]) - int(r["have"])), 17, Workshop.GOLD))
	var mk := ItemWidgets.mark("ok" if ok else "ng", 24.0)
	mk.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(mk)
	if not _modern and not ok and int(r["in_storage"]) > 0 and not locked:
		var st := UIKit.lbl("倉庫 %d" % int(r["in_storage"]), 12, UIKit.C_DIM)
		st.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		h.add_child(st)
	return row


## 制作の待ちと、運搬の依頼（アイコンと数）
func _add_queue() -> void:
	if not game.craft_queue.is_empty():
		_detail.add_child(UIKit.lbl("未投入の制作予約（材料は作業場）", 13, UIKit.C_DIM))
		var qb := HFlowContainer.new()
		qb.add_theme_constant_override("h_separation", 10)
		_detail.add_child(qb)
		for i in game.craft_queue.size():
			var q: Dictionary = game.craft_queue[i]
			var r: Dictionary = GameData.recipe_by_id(q["id"])
			var h := HBoxContainer.new()
			h.add_theme_constant_override("separation", 4)
			qb.add_child(h)
			h.add_child(ItemWidgets.icon_frame(int(r["out"]), 24.0))
			h.add_child(UIKit.lbl("×%d回" % int(q["n"]), 14, UIKit.C_TEXT))
			var x := UIKit.button("×", func():
				# Production may advance while a held control stays alive.
				# Cancel only this exact order, never its former array slot.
				for index in game.craft_queue.size():
					if is_same(game.craft_queue[index], q):
						game.cancel_craft(index)
						break
				_refresh(true))
			x.alignment = HORIZONTAL_ALIGNMENT_CENTER
			x.custom_minimum_size = Vector2(28, 26)
			x.tooltip_text = "この制作の待ちを取り消す（材料は作業場に残る）"
			h.add_child(x)
	if not game.transfer_queue.is_empty():
		_detail.add_child(UIKit.lbl("運搬の依頼（仲間が運ぶ）", 13, UIKit.C_DIM))
		var tb := HFlowContainer.new()
		tb.add_theme_constant_override("h_separation", 10)
		_detail.add_child(tb)
		for t in game.transfer_queue:
			var th := HBoxContainer.new()
			th.add_theme_constant_override("separation", 4)
			tb.add_child(th)
			th.add_child(ItemWidgets.icon_frame(int(t["item"]), 24.0))
			th.add_child(UIKit.lbl("×%d" % int(t["n"]), 14, UIKit.C_TEXT))


# ---------------------------------------------------------------- 操作
func _bring_basket_home() -> void:
	if not is_open() or selected_entry().get("id","") != "thorn_creel": return
	if Plan.basket_status(game) == "作業場" and game.request_transfer(GameData.Item.THORN_CREEL,1,"to_storage")==1:
		_say("籠を倉庫へ運ぶよう頼みました。画面を閉じると仲間が運びます。")
	else:
		_say("籠の場所が変わりました。持ち物を確かめよう。")
	_refresh(true)

func _do_craft() -> void:
	_confirm_cancel = ""
	_cancelled.clear()
	var e := selected_entry()
	if e.is_empty():
		return
	var got: int = game.request_order(e["id"], _qty_val)
	_refresh(true)
	if _modern and got > 0 and got < _qty_val:
		Panels.acknowledge(_footer,false)
		_say("倉庫からの予約は999回まで。%sを%d回分のうち%d回分だけ追加しました。" % [e.name,_qty_val,got])
	elif got > 0:
		if _modern: Panels.acknowledge(_footer,false)
		_say("%sを%d回分予約しました。画面を閉じると材料がそろい次第、仲間が作って運びます。" % [e["name"], got] if _modern else "%sを%d回分頼みました。材料がそろい次第、仲間が作って運びます。" % [e["name"], got])
	else:
		_say("頼めない（材料・置き場・必要設備を確認）")


func _do_build() -> void:
	var e := selected_entry()
	if e.is_empty():
		return
	var ok: bool = game.request_build(e["id"])
	_refresh(true)
	_say("建設を依頼した（仲間が材料を運んで作る）" if ok else "いまは依頼できない")


## 足りない材料を、倉庫から作業場へ運ぶ依頼にする
func _do_carry() -> void:
	var e := selected_entry()
	if e.is_empty():
		return
	var ev: Dictionary = CraftDB.evaluate(e, game, _qty_val)
	var total := 0
	for it in ev["missing"]:
		total += game.request_transfer(int(it), maxi(0,int(ev["missing"][it])-game.workshop_incoming(int(it))), "to_workshop")
	_refresh(true)
	if total > 0:
		_say("足りない材料 %d 個の運搬を頼んだ（仲間が運ぶ）" % total)
	else:
		_say("運べる材料がない（倉庫にない・すでに頼んだ）")


func _selected_gather_worker():
	for worker in game.workers:
		if worker.selected:
			return worker
	return null


func _open_source_map(item: int) -> void:
	game.set_source_focus(item)
	game.map_ui.open()


## This is presentation routing only. It deliberately reuses the existing
## data tables so a product is never shown as a fictional ground resource.
func material_route(item: int) -> String:
	if item in GameData.GROUND_ITEMS:
		return "ground"
	if item in GameData.CREATURE_ITEMS:
		return "creature"
	if not ItemDB.makers_of(item).is_empty():
		return "process"
	return "unavailable"


func _open_processing_route(item: int, recipe_id: String) -> void:
	open_entry(recipe_id)
	_say("加工の手順を開いた。材料・燃料・設備を確認してから制作を依頼する。")


func _add_processing_directive(item: int) -> void:
	var makers: Array = ItemDB.makers_of(item)
	if makers.is_empty():
		_detail.add_child(UIKit.lbl("この素材の加工手順は未接続", 13, UIKit.C_DIM))
		return
	var maker: Dictionary = makers[0]
	var inputs: Array[String] = []
	for source in maker.get("in", {}):
		inputs.append("%s×%d" % [ItemDB.name_of(int(source)), int(maker["in"][source])])
	if float(maker.get("tank_fuel", 0.0)) > 0.0:
		inputs.append("燃料×%d" % int(maker["tank_fuel"]))
	_detail.add_child(UIKit.lbl("加工が必要: %s → %s" % [" + ".join(inputs), ItemDB.name_of(item)], 13, UIKit.C_DIM))
	var recipe_id: String = String(maker["id"])
	var process_item: int = item
	var open_process := UIKit.button("加工手順を開く", func(): _open_processing_route(process_item, recipe_id))
	open_process.name = "OpenProcess%d_%s" % [item, recipe_id]
	_detail.add_child(open_process)


## Creature drops intentionally use a separate player-visible hunt request.
## They never fall through to Main.set_procurement(), which only ranks ground
## resources and must not silently initiate an attack.
## A recipe can know several animals that drop a material, but a hunt request
## is only actionable for fauna at the current stop or current road.  This
## prevents an old global data entry from producing a request that cannot be
## fulfilled at the player's present location.
static func local_hunt_sources(game, sources: Array) -> Array:
	if game == null or game.world == null:
		return []
	# WorldTrip's live ledger is the source used to spawn fauna.  It covers
	# stopped regions, roads, and legacy profile fallbacks consistently.
	var here := {}
	var ledger: Dictionary = game.world.locations.get(game.world.key(), {})
	for row in ledger.values():
		if String(row.get("type", "")) != "creature" or bool(row.get("spent", false)):
			continue
		var species := String(row.get("data", {}).get("species", ""))
		if not species.is_empty():
			here[species] = true
	var local: Array = []
	for candidate in sources:
		if here.has(String(candidate)):
			local.append(candidate)
	return local


## Opening the source is read-only. Even when one creature would cover the
## shortfall, the player decides whether to request a hunt or go elsewhere.
func open_hunt_source(item:int)->void:
	if not _modern or not is_open() or material_route(item)!="creature":return
	_jobs=false
	_more=false
	_source_item=item
	_confirm_cancel=""
	_refresh(true)
	_say(_hunt_advice(item))
	_show_hunt_actions(item)

func _hunt_advice(item:int)->String:
	var hunters:=Plan.worker_names(game,GameData.Job.HUNT)
	if local_hunt_sources(game,GameData.creature_sources_for(item)).is_empty():
		return "ここには獲物がいません。「地図」でほかの場所を見よう。"
	if hunters=="担当なし":return "狩りの担当がいません。「仲間」で狩猟の星を1つ以上にしよう。依頼は先にできます。"
	return "狩りの担当　%s　　頼んだら画面を閉じよう。"%hunters

func _show_hunt_actions(item:int)->void:
	await get_tree().process_frame
	await get_tree().process_frame
	if not is_open() or _jobs:return
	var where:=_detail.find_child("OpenHuntSourceMap%d"%item,true,false) as Control
	if is_instance_valid(where) and where.is_visible_in_tree():
		var scroll:=_detail.get_parent() as ScrollContainer
		scroll.ensure_control_visible(where)

func _hunt_change(species:String,n:int,item:int)->void:
	var label:String=GameData.CREATURES[species].name
	if n>0:
		var local:=local_hunt_sources(game,GameData.creature_sources_for(item))
		if species not in local or not game.request_hunt(species,n):
			_say("ここにはもういません。地図でほかの場所を見よう。")
			return
	else:game.cancel_hunt(species)
	_refresh(true)
	_say(("%sを%d体、頼みました。　"%[label,n])+_hunt_advice(item) if n>0 else label+"の狩りを取り消しました。")
	_show_hunt_actions(item)

func add_hunt_card(parent:Control,item:int,missing:int)->void:
	var sources:=GameData.creature_sources_for(item)
	var local:=local_hunt_sources(game,sources)
	var hunters:=Plan.worker_names(game,GameData.Job.HUNT)
	Panels.line(parent,"狩りの担当　"+hunters,17,UIKit.GOLD if hunters=="担当なし" else UIKit.MINT)
	if local.is_empty():Panels.line(parent,"今いる場所に獲物はいません。",17,UIKit.C_DIM)
	for type in sources:
		var species:=str(type)
		var remaining:int=game.hunt_request_remaining(species)
		if species not in local and remaining<=0:continue
		var drops:int=GameData.hunting_drops(species,game).get(item,0)
		if drops<1:continue
		var n:=maxi(1,ceili(float(missing)/drops))
		var buttons:=Panels.horizontal(parent,7)
		var report:="%s → %s×%d"%[GameData.CREATURES[species].name,ItemDB.name_of(item),drops]
		var cap:=Panels.line(buttons,report,17)
		cap.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		var go:=Panels.button(buttons,"残り%d体"%remaining if remaining else "%d体を頼む"%n,_hunt_change.bind(species,n,item),remaining==0,130)
		go.name="RequestHunt_"+species
		go.disabled=remaining>0
		var cancel:=Panels.button(buttons,"取り消す",_hunt_change.bind(species,0,item),false,106)
		cancel.name="CancelHunt_"+species
		cancel.disabled=remaining==0
		if remaining>0 and not game.hunt_has_room(species):
			Panels.line(parent,"荷物がいっぱい。倉庫に空きを作ろう。",17,Compare.DOWN)
	var links:=Panels.horizontal(parent,9)
	Panels.button(links,"地図で場所を見る",_open_source_map.bind(item),false,202).name="OpenHuntSourceMap%d"%item
	Panels.button(links,"仲間の仕事を変える",_open_member.bind(_recipient(),2),false,219)

func _add_hunt_directive(item: int, missing: int) -> void:
	if _modern:
		if _source_item!=item:add_hunt_card(_detail,item,missing)
		return
	var sources: Array = GameData.creature_sources_for(item)
	if sources.is_empty():
		_detail.add_child(UIKit.lbl("この素材の狩猟元は未設定", 13, UIKit.C_DIM))
		return
	_detail.add_child(UIKit.lbl("生物素材：狩猟を明示してから回収します", 13, UIKit.C_ACCENT))
	var local_sources: Array = local_hunt_sources(game, sources)
	if local_sources.is_empty():
		_detail.add_child(UIKit.lbl("この地点には対象の生物がいません。地図で採れる場所を確認してください。", 13, UIKit.C_DIM))
	for source in local_sources:
		var species: String = String(source)
		var per_kill: int = int(GameData.hunting_drops(species, game).get(item, 0))
		if per_kill <= 0:
			continue
		var kills: int = maxi(1, ceili(float(maxi(1, missing)) / float(per_kill)))
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 6)
		_detail.add_child(row)
		row.add_child(UIKit.lbl("%s → %s×%d" % [GameData.CREATURES[species]["name"], ItemDB.name_of(item), per_kill], 13, UIKit.C_TEXT))
		var hunt_species: String = species
		var hunt_count: int = kills
		var request := UIKit.button("%d体を狩猟依頼" % kills, func(): game.request_hunt(hunt_species, hunt_count); _refresh(true))
		request.name = "RequestHunt_%s" % species
		row.add_child(request)
		var cancel := UIKit.button("狩猟取消", func(): game.cancel_hunt(hunt_species); _refresh(true))
		cancel.name = "CancelHunt_%s" % species
		cancel.disabled = game.hunt_request_remaining(species) <= 0
		row.add_child(cancel)
		if game.hunt_request_remaining(species) > 0:
			_detail.add_child(UIKit.lbl("%s：残り%d体" % [GameData.CREATURES[species]["name"], game.hunt_request_remaining(species)], 12, UIKit.C_DIM))
	var map_button := UIKit.button("採れる場所を地図で見る", func(): _open_source_map(item))
	map_button.name = "OpenHuntSourceMap%d" % item
	_detail.add_child(map_button)


func _add_production(e:Dictionary,qty:int) -> void:
	_detail.add_child(UIKit.lbl("注文・調達（倉庫在庫と個体の所持品は別）",16,UIKit.C_ACCENT))
	var costs:Dictionary=game.build_cost(e.id) if e.kind=="build" else e["in"]
	for it in costs:
		var need:int=int(costs[it])*(1 if e.kind=="build" else qty)
		var have:int=game.storage.count_of(it)
		var transit:int=game.procurement_transit(it)
		var available:int=game.procurement_available(it)
		var missing:int=maxi(0,need-available-transit)
		_detail.add_child(UIKit.lbl("%s 必要%d / 箱%d＋作業場%d（利用可%d）/ 運搬予定%d / 不足%d"%[ItemDB.name_of(it),need,have,game.workshop_count(it),available,transit,missing],13))
		var item:int=it
		var route: String = material_route(item)
		if route == "creature":
			_add_hunt_directive(item, missing)
			continue
		if route == "process":
			_add_processing_directive(item)
			continue
		if route != "ground":
			_detail.add_child(UIKit.lbl("この素材の回収導線は未接続", 13, UIKit.C_DIM))
			continue
		var goal:=SpinBox.new();goal.name="GoalQuantity%d"%item;goal.min_value=0;goal.max_value=999;goal.value=game.procurement_goals.get(it,need)
		var row:=HBoxContainer.new();_detail.add_child(row);row.add_child(UIKit.lbl("利用可能数の目標",12));row.add_child(goal)
		var collect:=UIKit.button("不足分を集める / 目標更新",func():game.set_procurement(item,int(goal.value));_refresh(true));collect.name="CollectGoal%d"%item;row.add_child(collect)
		var cancel:=UIKit.button("取消",func():game.set_procurement(item,0);_refresh(true));cancel.name="CancelGoal%d"%item;row.add_child(cancel)
		if item in GameData.GROUND_ITEMS:
			var source_item: int = item
			var guide_row := HBoxContainer.new()
			guide_row.add_theme_constant_override("separation", 6)
			_detail.add_child(guide_row)
			var map_button := UIKit.button("採れる場所", func(): _open_source_map(source_item))
			map_button.name = "OpenSourceMap%d" % item
			guide_row.add_child(map_button)
			var selected_worker = _selected_gather_worker()
			if selected_worker != null:
				var focus_worker = selected_worker
				var focus_button := UIKit.button("選択仲間に優先", func(): game.set_gather_focus(focus_worker, source_item); _refresh(true))
				focus_button.name = "FocusGather%d" % item
				guide_row.add_child(focus_button)
				var clear_focus := UIKit.button("個別解除", func(): game.set_gather_focus(focus_worker, -1); _refresh(true))
				clear_focus.name = "ClearGatherFocus%d" % item
				clear_focus.disabled = focus_worker.gather_focus_item < 0
				guide_row.add_child(clear_focus)
		if game.procurement_goals.has(it):
			var reason:="採取目標 %d"%game.procurement_goals[it]
			if not game.resources_root.get_children().any(func(r):return r.item==item and (not r is GatherPoint or r.available())): reason+=" / ここに採取対象なし（加工品は製作注文が必要）"
			elif game.storage.free_for(item)<=0:reason+=" / 積載満杯"
			elif not game.resources_root.get_children().any(func(r):return r.item==item and (not r is GatherPoint or game.workers.any(func(w):return float(w.gather_eval(r.kind).eff)>=GatherDB.MIN_EFF))):reason+=" / 今の道具では採取できない"
			_detail.add_child(UIKit.lbl(reason,13,UIKit.C_DIM))
	if e.kind=="recipe" and game.refill_settings.has(e.out):
		var setting:Dictionary=game.refill_settings[e.out]
		var row:=HBoxContainer.new();_detail.add_child(row)
		var enabled:=CheckBox.new();enabled.name="RefillEnabled";enabled.text="自動補充";enabled.button_pressed=setting.enabled;row.add_child(enabled)
		enabled.toggled.connect(func(v):setting.enabled=v;_refresh(true))
		var target:=SpinBox.new();target.name="RefillTarget";target.min_value=0;target.max_value=999;target.value=setting.target;row.add_child(target)
		target.value_changed.connect(func(v):setting.target=int(v))
		var pending:int=ProductionPlan.future(game,e.out)
		var status:=ProductionPlan.refill_reason(game,e.out)
		var info:=UIKit.lbl("%s / 完成%d＋加工・予約%d / 目標%d"%[status,ProductionPlan.finished(game,e.out),pending,setting.target],13,UIKit.C_DIM)
		info.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
		info.custom_minimum_size=Vector2(540,0)
		_detail.add_child(info)
		if e.out==GameData.Item.REPAIR_KIT:
			var tools_button:=UIKit.button("採掘具の注文を見る",func():
				var tool:=CraftDB.entry_of("tool_wood_pick")
				_cat=tool.cat;_key=tool.key;_refresh(true))
			tools_button.name="OpenMiningOrder"
			_detail.add_child(tools_button)

	for q in game.production_orders:
		var r:=GameData.recipe_by_id(q.id)
		var reason:=ProductionPlan.order_reason(game,r)
		_detail.add_child(UIKit.lbl("%s ×%d / %s"%[r.name,q.n,reason],13))


## Public route used by the travel HUD. The queue is a view of the existing
## accepted orders, never a second scheduler.
func open_jobs() -> void:
	open()
	if _modern: _toggle_jobs()

func _toggle_jobs() -> void:
	_jobs = not _jobs
	_confirm_cancel = ""
	_msg_text = ""
	_jobs_scroll.scroll_vertical = 0
	_refresh(true)

func _order_action(id: String, action: String) -> void:
	var title: String = GameData.recipe_by_id(id).name
	if action == "cancel":
		var count_now := Plan.cancellable_count(game,id)
		if count_now == 0: return
		if _confirm_cancel != id:
			_confirm_cancel = id
			_say("「%s」%d回分を取り消しますか？　作業中の分は続きます。Escで注文を残せます。" % [title,count_now])
			_refresh(true)
			return
		var cancelled: int = game.cancel_manual_craft(id)
		_cancelled = {"id":id,"n":cancelled}
		_jobs_scroll.scroll_vertical = 0
		_say("未着手分を取り消しました。もう一度頼むときは「見直す」で同じ数を選べます。")
	else:
		var count := ProductionPlan.manage_pending(game,id,action)
		var what: String = {"first":"最優先にしました","pause":"保留しました","resume":"再開の予約をしました"}[action]
		_say("%s　%d回分を%s。画面を閉じると時間が進みます。" % [title,count,what])
	_confirm_cancel = ""
	_refresh(true)
	Panels.acknowledge(_footer,false)

func _keep_order() -> void:
	_confirm_cancel = ""
	_say("注文を残しました。")
	_refresh(true)

## Reopen a draft instead of reviving a released reservation. Re-ordering
## uses today's stocks, chosen handoff port and normal request_order checks.
func _review_cancelled() -> void:
	if _cancelled.is_empty(): return
	var id: String = _cancelled.id
	var units: int = _cancelled.n
	_cancelled.clear()
	open_entry(id)
	_qty_val = clampi(units,1,999)
	_refresh(true)
	_say("%d回分の材料を表示中。まだ注文していません。" % _qty_val if units <= 999 else "一度に頼めるのは999回分までです。まだ注文していません。")

func _toggle_source(item: int) -> void:
	_confirm_cancel = ""
	_msg_text = ""
	_source_item = -1 if _source_item == item else item
	_refresh(true)
	if _source_item==item and material_route(item)=="creature":
		_say(_hunt_advice(item))
		_show_hunt_actions(item)

func _ingredient(id: String) -> void:
	_return_recipe = _key
	open_entry(id)

func _previous_recipe() -> void:
	var previous := _return_recipe
	_return_recipe = ""
	open_entry(previous)

func _open_upgrade(which: String) -> void:
	var gate = game.mine_arrival_gate
	if not is_instance_valid(gate.upgrade_panel): return
	close()
	gate.open_upgrade_panel()
	if which == "furnace": gate.upgrade_panel.show_details()
	else: gate.upgrade_panel.show_guide()

func _step_crew(step: int) -> void:
	if game.workers.is_empty(): return
	_confirm_cancel = ""
	_fitted.clear()
	_member_index = posmod(_member_index + step, game.workers.size())
	_msg_text = ""
	_refresh(true)

func _recipient():
	if game.workers.is_empty(): return null
	return game.workers[clampi(_member_index,0,game.workers.size()-1)]

func _open_member(w, tab: int, item: int = -1) -> void:
	if not is_instance_valid(w) or w not in game.workers: return
	if item in GameData.TOOL_ITEMS:
		game.detail.open_tools(w)
		return
	game.detail.open_worker(w)
	game.detail._set_tab(tab)

func _equip_choice(w, item: int) -> void:
	if not is_instance_valid(w) or w != _recipient(): return
	if Compare.equipped(w,item) == item: return
	_confirm_cancel = ""
	var report := Compare.preview(game,w,item)
	var result := Compare.equip(game,w,item)
	if Compare.equipped(w,item) == item and not report.rows.is_empty():
		_fitted = {"recipient":w, "item":item, "preview":report}
		var first: Dictionary = report.rows[0]
		result += "　%s　%s → %s　%s" % [first.name,first.from,first.to,first.delta]
		Panels.acknowledge(_footer)
	_say(result)
	_refresh(true)

func _receipt_allowed() -> bool:
	return is_inside_tree() and not get_tree().paused and not game.game_over and TravelLanePresentation.active(game) and not game.has_open_management_panel()

func _hide_receipt() -> void:
	_receipt_timer = 0.0
	if is_instance_valid(_receipt): _receipt.queue_free()
	_receipt = null

func _show_receipt(id: String, count: int) -> void:
	if not _receipt_allowed(): return
	var recipe := GameData.recipe_by_id(id)
	if recipe.is_empty(): return
	_hide_receipt()
	_receipt = PanelContainer.new()
	_receipt.add_theme_stylebox_override("panel",UIKit.box(UIKit.INK,UIKit.GOLD,2,6))
	add_child(_receipt)
	var row := Panels.horizontal(_receipt,10)
	row.add_child(ItemWidgets.icon(recipe.out,38))
	Panels.line(row,"倉庫に届いた！",18,UIKit.GOLD)
	Panels.line(row,"%s ×%d" % [ItemDB.name_of(recipe.out),count],19)
	for node in _receipt.find_children("*","Control",true,false): node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_receipt.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_receipt.reset_size()
	_receipt.position = Vector2(roundf((1280.0 - _receipt.size.x)*0.5),578)
	_receipt_timer = 2.3
	var tw := _receipt.create_tween()
	tw.tween_property(_receipt,"position:y",573.0,0.15).from(582.0).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
