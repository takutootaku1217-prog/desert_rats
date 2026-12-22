extends RefCounted
## 運営の方針の「積載」「道具」。数値の更新でボタンやページ位置は作り直さない。
const B = preload("res://ui/voyage/brass.gd")
const RIM := Color("47767a")
const STRIPE := Color("193944")
const CARGO_ROWS := 6
const CREW_ROWS := 3

var _game
var _root: Control
var _tools: bool
var _last := []
var _head := {}
var _pagers := {}
var _bays := {}
var _crew := []
var _tool_buttons := {}
var _tool_tabs := {}
var _spec := {}
var _selected := -1


func mount(body: Control, game, tools: bool) -> void:
	_game = game
	_root = body
	_tools = tools
	_last.clear()
	_head.clear()
	_pagers.clear()
	_bays.clear()
	_crew.clear()
	_tool_buttons.clear()
	_tool_tabs.clear()
	_spec.clear()
	if tools:
		_build_tools()
	else:
		_build_cargo()
	refresh()


func refresh() -> void:
	if not is_instance_valid(_root) or _root.is_queued_for_deletion():
		return
	if _tools:
		_update_tools()
	else:
		_update_cargo()


func _label(parent: Control, rect: Rect2, value: String = "", px: int = 18, tint: Color = B.IVORY, align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var l := B.text(value, px, tint)
	l.horizontal_alignment = align
	l.clip_text = true
	l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	B.put(parent, l, rect)
	return l


func _button(parent: Control, rect: Rect2, value: String, cb: Callable, key: String = "") -> Button:
	var b := B.button(value, key, cb, "plain")
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	B.put(parent, b, rect)
	return b


func _stripe(parent: Control, rect: Rect2, tint: Color = STRIPE) -> ColorRect:
	var line := ColorRect.new()
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	line.color = tint
	B.put(parent, line, rect)
	return line


func _pager(parent: Control, x: int, key: int) -> void:
	_pagers[key] = {
		"page": 0, "pages": 1,
		"prev": _button(parent, Rect2(x, 8, 80, 44), "前へ", _turn.bind(key, -1)),
		"read": _label(parent, Rect2(x + 81, 8, 76, 44), "", 18, B.IVORY, HORIZONTAL_ALIGNMENT_CENTER),
		"next": _button(parent, Rect2(x + 158, 8, 80, 44), "次へ", _turn.bind(key, 1)),
	}


func _first(key: int, count: int, per_page: int) -> int:
	var p: Dictionary = _pagers[key]
	p.pages = maxi(1, ceili(float(count) / per_page))
	p.page = mini(p.page, p.pages - 1)
	p.prev.disabled = p.page == 0
	p.next.disabled = p.page == p.pages - 1
	p.read.text = "%d / %d" % [p.page + 1, p.pages]
	return p.page * per_page


func _turn(key: int, delta: int) -> void:
	var p: Dictionary = _pagers[key]
	p.page = clampi(p.page + delta, 0, p.pages - 1)
	_last.clear()
	refresh()


func _build_cargo() -> void:
	var top := B.board(_root, Rect2(0, 0, 1156, 74))
	_head.total = _label(top, Rect2(16, 6, 265, 37), "", 22, B.GOLD)
	_head.free = _label(top, Rect2(285, 7, 227, 34), "", 19, B.MINT, HORIZONTAL_ALIGNMENT_RIGHT)
	_stripe(top, Rect2(18, 49, 494, 11), Color("08171f"))
	_head.used = _stripe(top, Rect2(18, 49, 0, 11), B.MINT)
	_head.reserve = _stripe(top, Rect2(18, 49, 0, 11), B.GOLD)
	_head.details = _label(top, Rect2(543, 6, 600, 30))
	_head.waste = _label(top, Rect2(543, 37, 600, 28), "", 17, B.MUTED)
	for bay in [CargoDB.Bay.RAW, CargoDB.Bay.PRODUCT]:
		var card := B.board(_root, Rect2(586 * bay, 82, 570, 326), RIM)
		var rows := []
		var items := []
		# 開いた時点で持っている物から並べる。運搬の途中でも行を動かさない。
		for in_stock in [true, false]:
			for item in CargoDB.items_of(bay):
				if (_game.storage.count_of(item) > 0) == in_stock:
					items.append(item)
		_bays[bay] = {"title": _label(card, Rect2(16, 8, 294, 44), "", 20, B.GOLD), "items": items, "rows": rows}
		_pager(card, 320, bay)
		_label(card, Rect2(17, 55, 242, 29), "倉庫にある物", 16, B.MUTED)
		_label(card, Rect2(260, 55, 85, 29), "1個の重さ", 16, B.MUTED, HORIZONTAL_ALIGNMENT_RIGHT)
		_label(card, Rect2(352, 55, 55, 29), "個数", 16, B.MUTED, HORIZONTAL_ALIGNMENT_RIGHT)
		_label(card, Rect2(412, 55, 59, 29), "重さ計", 16, B.MUTED, HORIZONTAL_ALIGNMENT_RIGHT)
		_label(card, Rect2(477, 55, 79, 29), "あと何個", 16, B.MUTED, HORIZONTAL_ALIGNMENT_RIGHT)
		for i in CARGO_ROWS:
			var row := _stripe(card, Rect2(8, 86 + i * 38, 554, 38), STRIPE if i % 2 == 0 else Color.TRANSPARENT)
			var icon := ItemWidgets.icon(items[0], 24)
			icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
			B.put(row, icon, Rect2(6, 7, 24, 24))
			_stripe(row, Rect2(42, 32, 205, 3), Color("08171f"))
			rows.append({
				"row": row, "icon": icon,
				"title": _label(row, Rect2(41, 0, 211, 32)),
				"unit": _label(row, Rect2(255, 0, 82, 38), "", 17, B.MUTED, HORIZONTAL_ALIGNMENT_RIGHT),
				"count": _label(row, Rect2(343, 0, 56, 38), "", 18, B.GOLD, HORIZONTAL_ALIGNMENT_RIGHT),
				"weight": _label(row, Rect2(404, 0, 59, 38), "", 18, B.IVORY, HORIZONTAL_ALIGNMENT_RIGHT),
				"free": _label(row, Rect2(466, 0, 82, 38), "", 18, B.MINT, HORIZONTAL_ALIGNMENT_RIGHT),
				"bar": _stripe(row, Rect2(42, 32, 0, 3), B.MINT),
			})
	_label(_root, Rect2(8, 411, 1140, 35), "「あと何個」はその品だけを積むときの数です。どちらの棚も舟の空きを一緒に使います。採取の道具は重さゼロです。", 17, B.MUTED)


func _update_cargo() -> void:
	var st = _game.storage
	var weight: int = st.current_weight()
	var limit: int = st.max_weight()
	var reserve: int = st.processing_reserve()
	var limited: bool = st.limits_active()
	var snapshot := [weight, limit, reserve, limited, _game.total_wasted]
	for group in _bays.values():
		for item in group.items:
			snapshot.append(st.count_of(item))
	if _last == snapshot:
		return
	_last = snapshot
	var free := maxi(0, limit - weight - reserve)
	var ratio := clampf(float(weight) / maxi(1, limit), 0.0, 1.0)
	var width := roundi(494 * ratio)
	var tint := B.MINT
	if limited and (free == 0 or ratio >= 0.95):
		tint = B.ALERT
	elif limited and ratio >= CargoDB.WARN_RATIO:
		tint = B.GOLD
	_head.total.text = "荷物の重さ　%d / %d" % [weight, limit] if limited else "荷物の重さ　%d" % weight
	_head.free.text = ("満杯" if free == 0 else "空きの重さ　%d" % free) if limited else "制限なし"
	_head.free.add_theme_color_override("font_color", tint)
	_head.used.size.x = width if limited else 0
	_head.used.color = tint
	_head.reserve.position.x = 18 + width
	_head.reserve.size.x = mini(494 - width, roundi(494.0 * reserve / maxi(1, limit))) if limited else 0
	var outside := weight
	for bay in _bays:
		var group: Dictionary = _bays[bay]
		var used: int = st.used_in(bay)
		outside -= used
		group.title.text = "%s　重さ %d" % [CargoDB.BAY_NAMES[bay], used]
		var first := _first(bay, group.items.size(), CARGO_ROWS)
		for i in CARGO_ROWS:
			var row: Dictionary = group.rows[i]
			row.row.visible = first + i < group.items.size()
			if not row.row.visible:
				continue
			var item: int = group.items[first + i]
			var count: int = st.count_of(item)
			var unit := CargoDB.size_of(item)
			var room: int = st.free_for(item)
			var fill := float(count) / maxi(1, count + room)
			var full := limited and room == 0
			row.icon.texture = ItemDB.tex(item)
			row.title.text = ItemDB.name_of(item)
			row.unit.text = str(unit)
			row.count.text = str(count)
			row.weight.text = str(count * unit)
			row.free.text = ("満杯" if full else str(room)) if limited else "制限なし"
			row.free.add_theme_color_override("font_color", B.ALERT if full else B.MINT)
			row.bar.size.x = roundi(205 * fill) if limited else 0
			row.bar.color = B.ALERT if full else (B.GOLD if fill >= CargoDB.WARN_RATIO else B.MINT)
	_head.details.text = "倉庫の外（装備・運搬など） %d　　加工で増える分 %d" % [outside, reserve]
	_head.waste.text = "これまでに捨てた数 %d個　　「収納ボックス」を置くと、もっと積めます。" % _game.total_wasted


func _build_tools() -> void:
	var top := B.board(_root, Rect2(0, 0, 1156, 74))
	_head.mode = _label(top, Rect2(18, 4, 317, 65), "", 22, B.GOLD)
	_head.note = _label(top, Rect2(335, 4, 597, 65))
	_head.toggle = _button(top, Rect2(936, 12, 204, 50), "", _toggle_auto)
	B.dress(_head.toggle, "work", "sea")
	var crew_card := B.board(_root, Rect2(0, 82, 610, 366), RIM)
	_label(crew_card, Rect2(16, 5, 288, 29), "仲間の道具", 20, B.GOLD)
	_label(crew_card, Rect2(16, 32, 331, 25), "停車中に集める量の目安（個／秒）", 16, B.MUTED)
	_pager(crew_card, 360, 0)
	for i in CREW_ROWS:
		var line := _stripe(crew_card, Rect2(10, 63 + 99 * i, 590, 94))
		_crew.append({
			"line": line, "person": null,
			"title": _label(line, Rect2(10, 3, 145, 30), "", 19, B.GOLD),
			"skill": _label(line, Rect2(159, 3, 275, 30), "", 17, B.MUTED),
			"pick": _label(line, Rect2(10, 33, 233, 29)),
			"axe": _label(line, Rect2(248, 33, 187, 29)),
			"rates": _label(line, Rect2(10, 62, 425, 29), "", 17, B.MINT),
			"duty": _label(line, Rect2(438, 3, 141, 30), "", 17, B.MINT, HORIZONTAL_ALIGNMENT_CENTER),
			"open": _button(line, Rect2(438, 37, 141, 45), "装備を見る", _show_worker.bind(i), "load"),
		})
	var catalog := B.board(_root, Rect2(624, 82, 532, 366), RIM)
	_tool_tabs.mine = _button(catalog, Rect2(10, 8, 98, 44), "掘る", _change_slot.bind("mine"))
	_tool_tabs.chop = _button(catalog, Rect2(116, 8, 98, 44), "切る", _change_slot.bind("chop"))
	var by_slot := {"mine": 0, "chop": 0}
	for item in GameData.TOOL_ITEMS:
		var slot := GatherDB.slot_of_tool(item)
		var b := _button(catalog, Rect2(10, 62 + 74 * by_slot[slot], 204, 67), "", _choose_tool.bind(item))
		by_slot[slot] += 1
		b.tooltip_text = ItemDB.name_of(item) + "の効果と作り方"
		var icon := ItemWidgets.icon(item, 36)
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		B.put(b, icon, Rect2(9, 15, 36, 36))
		_tool_buttons[item] = {
			"button": b, "slot": slot,
			"title": _label(b, Rect2(50, 6, 150, 28), ItemDB.name_of(item)),
			"stock": _label(b, Rect2(50, 33, 149, 27), "", 16, B.MUTED),
		}
	_stripe(catalog, Rect2(225, 14, 2, 338), RIM)
	_spec.title = _label(catalog, Rect2(240, 9, 280, 35), "", 21, B.GOLD)
	_spec.rank = _label(catalog, Rect2(240, 46, 282, 27), "", 17, B.IVORY)
	_spec.effect = _label(catalog, Rect2(240, 77, 282, 30), "", 18, B.MINT)
	_spec.note = _label(catalog, Rect2(240, 110, 280, 58), "", 16, B.MUTED)
	_stripe(catalog, Rect2(240, 174, 274, 2), RIM)
	_spec.station = _label(catalog, Rect2(240, 182, 280, 32), "", 18, B.GOLD)
	_spec.materials = _label(catalog, Rect2(240, 215, 280, 32))
	_spec.lock = _label(catalog, Rect2(240, 247, 280, 47), "", 16, B.ALERT)
	_spec.lock.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_label(catalog, Rect2(240, 298, 280, 58), "回収ランクが足りないと、\n集める量が少なくなります。", 17, B.MUTED)
	_selected = GameData.Item.WOOD_PICK


func _toggle_auto() -> void:
	_game.tool_auto = not _game.tool_auto
	refresh()


func _show_worker(index: int) -> void:
	var worker = _crew[index].person
	if is_instance_valid(worker) and _game.workers.has(worker) and not worker.is_queued_for_deletion():
		_game.detail.open_tools(worker)


func _change_slot(slot: String) -> void:
	if GatherDB.slot_of_tool(_selected) != slot:
		for item in GameData.TOOL_ITEMS:
			if GatherDB.slot_of_tool(item) == slot:
				_choose_tool(item)
				break


func _choose_tool(item: int) -> void:
	_selected = item
	refresh()


func recipe_key() -> String:
	return _recipe(_selected).get("id","")


func _recipe(item: int) -> Dictionary:
	for r in GameData.RECIPES:
		if r["out"] == item:
			return r
	return {}


func _update_tools() -> void:
	var auto: bool = _game.tool_auto
	var recipe := _recipe(_selected)
	var station := GameData.recipe_station(recipe)
	var reason := CraftDB.recipe_lock(recipe.id, _game)
	if not _game.has_facility(station):
		reason = "先に%sを建てましょう。" % FacilityDB.name_of(station)
	var snapshot := [auto, _selected, reason]
	for item in GameData.TOOL_ITEMS:
		snapshot.append(_game.storage.count_of(item))
	for w in _game.workers:
		snapshot.append([w.get_instance_id(), w.char_name, w.away, w.down, _game._uses_tools(w),
			w.ranks.get(GameData.Field.GATHERER, 0), w.field_mult(GameData.Field.GATHERER),
			w.tools.get("mine", -1), w.tools.get("chop", -1)])
	if _last == snapshot:
		return
	_last = snapshot
	_head.mode.text = "全員の道具　おまかせ中" if auto else "全員の道具　自分で選択中"
	_head.note.text = "倉庫の道具を、回収役の得意な仕事に合わせて配ります。" if auto else "「装備を見る」で、仲間に持たせる道具を選べます。"
	_head.toggle.text = "自分で選ぶ" if auto else "おまかせにする"
	var first := _first(0, _game.workers.size(), CREW_ROWS)
	for i in CREW_ROWS:
		var row: Dictionary = _crew[i]
		row.line.visible = first + i < _game.workers.size()
		if not row.line.visible:
			row.person = null
			continue
		_show_equipped(row, _game.workers[first + i])
	var slot := GatherDB.slot_of_tool(_selected)
	for key in _tool_tabs:
		B.dress(_tool_tabs[key], "check" if key == slot else "", "gold" if key == slot else "plain")
	for item in _tool_buttons:
		var entry: Dictionary = _tool_buttons[item]
		entry.button.visible = slot == entry.slot
		if entry.button.visible:
			var chosen: bool = _selected == item
			B.dress(entry.button, "", "on" if chosen else "plain")
			entry.stock.text = "倉庫 %d本%s" % [_game.storage.count_of(item), "　選択中" if chosen else ""]
			entry.stock.add_theme_color_override("font_color", B.MINT if chosen else B.MUTED)
	_show_spec(recipe, station, reason)


func _show_equipped(row: Dictionary, w) -> void:
	row.person = w
	row.title.text = w.char_name
	var rank: int = w.ranks.get(GameData.Field.GATHERER, 0)
	row.skill.text = "回収ランク %s　能力 %.2f" % [GameData.RANKS[rank], w.field_mult(GameData.Field.GATHERER)]
	row.pick.text = "掘る　%s" % GatherDB.tool_def(w.tools.get("mine", -1)).name
	row.axe.text = "切る　%s" % GatherDB.tool_def(w.tools.get("chop", -1)).name
	var duty := "回収担当" if _game._uses_tools(w) else "回収なし"
	if w.away:
		duty = "遠征中"
	if w.down:
		duty = "動けません"
	row.duty.text = duty
	row.duty.add_theme_color_override("font_color", B.ALERT if w.down else B.MUTED)
	var rates := PackedStringArray()
	for kind in ["tree", "rock", "vein"]:
		var ev: Dictionary = w.gather_eval(kind)
		var rate := "不可" if ev.eff < GatherDB.MIN_EFF else "%.2f" % (float(ev.eff) / float(ev.seconds))
		rates.append("%s %s" % [ItemDB.name_of(GatherDB.POINTS[kind].item), rate])
	row.rates.text = "　".join(rates)


func _show_spec(recipe: Dictionary, station: String, reason: String) -> void:
	var tool: Dictionary = GatherDB.TOOLS[_selected]
	_spec.title.text = tool.name
	_spec.rank.text = "必要ランク %s　速さ ×%.1f" % [GameData.RANKS[tool.need_rank], tool.speed]
	var rates := PackedStringArray()
	var bonus := PackedStringArray()
	for kind in tool.eff:
		var item_name := ItemDB.name_of(GatherDB.POINTS[kind].item)
		var rate: float = tool.eff[kind]
		rates.append(item_name + (" ×%.1f" % rate if rate > 0 else " 不可"))
		for extra in tool.bonus.get(kind, {}):
			bonus.append("%sで%sも %d%%" % [GatherDB.POINTS[kind].name, ItemDB.name_of(extra), roundi(100 * tool.bonus[kind][extra])])
	_spec.effect.text = "　".join(rates)
	if not bonus.is_empty():
		_spec.note.text = "\n".join(bonus)
	elif tool.slot == "mine":
		_spec.note.text = "道ばたの鉄は石のピッケル以上。\n谷の鉄は標準、硬い岩は鉄製。"
	else:
		_spec.note.text = "木材は素手でも集められます。\n斧があれば、もっと速く。"
	_spec.station.text = "%sで作る　基本 %.1f秒" % [FacilityDB.name_of(station), recipe.time]
	var materials := PackedStringArray()
	for item in recipe["in"]:
		materials.append("%s ×%d" % [ItemDB.name_of(item), recipe["in"][item]])
	_spec.materials.text = "　".join(materials)
	_spec.lock.text = reason
