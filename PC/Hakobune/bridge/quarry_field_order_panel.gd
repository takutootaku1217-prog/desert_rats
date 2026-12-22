extends Control
const Wildlife = preload("res://bridge/quarry_wildlife.gd")
const WINCH_GOAL := preload("res://bridge/quarry_winch_goal.gd")
## The session owns orders, health, cargo, and movement. This panel selects and displays them.
var session
var hub: CanyonRecoveryHub
var advancing := false
var selected := ""
var storage
var combat := false
var vein := false
var tool_label: Label
var model: Dictionary
var crew_buttons := {}
var attack_buttons := {}
var crew_lines := {}
var feedback: Label
var clock_button: Button
var cargo_line: Label
var comparison_line: Label
var sell_ore_button: Button
var haul_route_button: Button
var recovery_button: Button
var couple_button: Button
var wild_buttons := {}
var show_upper := false
var lower_controls: Control
var roster_card: Control
var terrace_card: Control
var terrace_equipment: Label
var terrace_counts: Label
var terrace_message: Label
var terrace_start: Button
var terrace_stairs: Button
var terrace_ramp: Button
var wild_status: Label
var bug_buttons := {}
var bot_duty: Button
var bot_activity: Label
var bot_receipts: Label
var quay
const Burrower = Wildlife.Burrower

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	z_index = 17
	model = _current_model()
	combat = not model.enemies.is_empty()
	vein = session.quarry_trial_snapshot().get("source_item", GameData.Item.STONE) == GameData.Item.IRON_ORE
	# The recovery quarry shares this class with standalone trial scenes.
	if session.winch_recovery != null and vein and session.guard_comparison == null and not session.trial_terrace and session.armor_goal_owner == null and model.actors.size() == 3 and model.enemies.has(Wildlife.ID) and model.enemies.size() <= 2 and storage.game().get_meta("quarry_winch_trial",false):
		quay = preload("res://ui/voyage/quarry_desk.gd").new()
		quay.setup(self)
		_select(str(model.actors.keys()[0]))
		if bot_duty != null and session.haul_bot_status().enabled and session.phase == "local":
			_toggle_clock()
		refresh()
		return
	if not session.haul_bot_status().is_empty():
		_build_bot_controls()
	var roster := _card(Vector2(360, 10))
	for id in model.actors:
		var line := UIKit.lbl("", 18)
		roster.add_child(line)
		crew_lines[id] = line
	cargo_line = UIKit.lbl("", 16, Color("c4d1cf"))
	roster.add_child(cargo_line)
	var controls_y := 425 if combat else 488
	if session.winch_recovery != null: controls_y -= 40
	if model.enemies.has(Wildlife.ID): controls_y -= 28
	var controls := _card(Vector2(12, controls_y))
	if session.guard_comparison != null:
		selected = "worker:2"
		comparison_line = UIKit.lbl("", 18, Color("ffe3a4"))
		controls.add_child(comparison_line)
		feedback = UIKit.lbl("ネズ吉は露岩を採掘、モモはネズ吉を護衛。", 16)
		controls.add_child(feedback)
		clock_button = _button(_row(controls, ""), "採掘と護衛を同時に開始", _start_comparison)
		refresh()
		return
	var crew := _row(controls, "指示する仲間")
	for id in model.actors:
		crew_buttons[id] = _button(crew, str(model.actors[id].name), _select.bind(id))
	if session.trial_terrace:
		lower_controls = controls.get_parent()
		roster_card = roster.get_parent()
		_button(crew, "上段の運搬", _show_terrace.bind(true))
		_build_terrace_controls()
	var rock := _row(controls, "採掘")
	_button(rock, "鉄鉱脈を採掘" if vein else "露岩を採掘", _mine_rock)
	tool_label = UIKit.lbl("", 17)
	rock.add_child(tool_label)
	if combat:
		var attack := _row(controls, "攻撃")
		for id in model.enemies:
			attack_buttons[id] = _button(attack, "", _issue.bind("attack", id))
		_add_guard_choices(controls)
	if model.enemies.has(Wildlife.ID):
		var gathering := _row(controls, "獲物の素材")
		for item in Wildlife.ITEMS:
			wild_buttons[item] = _button(gathering, "%sを拾う" % ItemDB.name_of(item), _issue.bind("wild_pickup", str(item)))
		if model.enemies.has(Burrower.ID):
			for item in Burrower.ITEMS:
				var caption := "虫の生肉を拾う" if item == GameData.Item.MEAT else "甲殻を拾う"
				bug_buttons[item] = _button(gathering, caption, _issue.bind("burrower_pickup", str(item)))
		wild_status = UIKit.lbl("", 15, Color("f7dcad"))
		controls.add_child(wild_status)
	if session.winch_recovery != null:
		var recovery_row := _row(controls, "回収荷")
		recovery_button = _button(recovery_row, "鉄鉱石を1作業分回収", _recover_ore)
		couple_button = _button(recovery_row, "荷台をウインチで連結", _couple_trailer)
		couple_button.name = "CoupleTrailer"
		if session.has_burrower_route():
			haul_route_button = _button(recovery_row, "", _toggle_haul_route)
			haul_route_button.name = "QuarryHaulRoute"
			haul_route_button.tooltip_text = "近道は鉱石を運ぶと巣が反応します。砂が動いたら迂回路に切り替えられます。"
	var actions := _row(controls, "")
	if vein and session.armor_goal_owner != null:
		sell_ore_button = _button(actions, "売却分も採掘", _mine_for_sale)
	if combat: _button(actions, "この仲間だけ撤退", _issue.bind("retreat", ""))
	clock_button = _button(actions, "戦闘開始" if combat else "拾得・運搬を開始", _toggle_clock)
	if session.winch_recovery != null: clock_button.text = "現地時間を進める"
	if not combat:
		_button(actions, "この仲間だけ撤退", _issue.bind("retreat", ""))
		_add_guard_choices(controls)
	feedback = UIKit.lbl("作戦待機中　仲間と対象を選んでから開始。", 17)
	if session.winch_recovery != null: feedback.text = "回収指示で運搬を開始。ツルハシなしでも拾えます。"
	feedback.custom_minimum_size.x = 525
	feedback.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	controls.add_child(feedback)
	_select(str(model.actors.keys()[0]))
	if is_instance_valid(terrace_card): _show_terrace(show_upper)
	if bot_duty != null and session.haul_bot_status().enabled and session.phase == "local":
		_toggle_clock()
	refresh()

func _build_bot_controls() -> void:
	var box := _card(Vector2(12, 52))
	var header := _row(box, "")
	header.add_child(UIKit.lbl("キャリーボット", 17, Color("ffe3ab")))
	bot_duty = _button(header, "運搬に回す", _toggle_bot_duty)
	bot_duty.name = "HaulBotDuty"
	bot_duty.tooltip_text = "採取済みの荷を探してハコ舟まで往復します。運搬を終えると、手にある荷だけを届けます。"
	bot_activity = UIKit.lbl("", 15)
	bot_activity.custom_minimum_size.x = 300
	bot_activity.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(bot_activity)
	bot_receipts = UIKit.lbl("", 15, Color("d9d3b5"))
	box.add_child(bot_receipts)

func _toggle_bot_duty() -> void:
	var turn_on := not bool(session.haul_bot_status().enabled)
	var result: Dictionary = session.set_haul_bot_enabled(turn_on)
	if result.ok and turn_on and not advancing: _toggle_clock()
	feedback.text = result.reason
	refresh()

func _refresh_bot_controls() -> void:
	var bot: Dictionary = session.haul_bot_status()
	bot_duty.disabled = session.phase != "local"
	bot_duty.text = "運搬を終える" if bot.enabled else "運搬に回す"
	bot_activity.text = bot.reason
	if bot.held > 0:
		bot_activity.text += "　%s ×%d" % [ItemDB.name_of(bot.carry_item), bot.held]
	bot_receipts.text = "ボット車載 %d個　%d往復" % [bot.loaded, bot.trips]
	if bot.trips > 0:
		bot_receipts.text += "　最終車載 %.1f秒" % bot.elapsed

func _build_terrace_controls() -> void:
	var box := _card(Vector2(12, 544))
	terrace_card = box.get_parent()
	var title := _row(box, "")
	title.add_child(UIKit.lbl("上段の鉄鉱石", 21, Color("ffe3ab")))
	_button(title, "下段の指示", _show_terrace.bind(false))
	terrace_equipment = UIKit.lbl("", 16)
	box.add_child(terrace_equipment)
	var routes := _row(box, "上り下り")
	terrace_stairs = _button(routes, "短い階段", _set_terrace_route.bind(false))
	terrace_ramp = _button(routes, "広い坂", _set_terrace_route.bind(true))
	terrace_start = _button(routes, "上段の運搬を開始", _haul_terrace)
	terrace_start.name = "StartUpperHaul"
	terrace_counts = UIKit.lbl("", 17, Color("e3edda"))
	box.add_child(terrace_counts)
	terrace_message = UIKit.lbl("", 15, Color("ffd394"))
	box.add_child(terrace_message)

func _show_terrace(upper: bool) -> void:
	show_upper = upper
	terrace_card.visible = upper
	lower_controls.visible = not upper
	roster_card.visible = not upper
	queue_redraw()

func _set_terrace_route(ramp: bool) -> void:
	var result: Dictionary = session.set_terrace_ramp(ramp)
	terrace_message.text = result.reason
	refresh()

func _haul_terrace() -> void:
	var result: Dictionary = session.request_terrace_haul()
	terrace_message.text = result.reason
	if result.ok and not advancing: _toggle_clock()
	refresh()

func _refresh_terrace() -> void:
	var haul: Dictionary = session.terrace_status()
	var actor: Dictionary = session.actors.get(haul.carrier, {})
	var gear: String = ItemDB.name_of(actor.work_support) if actor.get("work_support", -1) >= 0 else "背負い"
	terrace_equipment.text = "%s　%s／1便最大%d個　%s" % [
		actor.get("name", "運搬係"), gear, haul.carry_limit, "手押し車は坂のみ" if haul.cart else "階段・坂を選択可"]
	var locked: bool = session.phase != "local" or haul.active
	terrace_stairs.disabled = locked or haul.cart
	terrace_stairs.tooltip_text = "階段は徒歩専用です" if haul.cart else ""
	terrace_ramp.disabled = locked
	var via_ramp: bool = haul.ramp or haul.cart
	terrace_stairs.modulate = Color.WHITE if via_ramp else Color("ffe09a")
	terrace_ramp.modulate = Color("ffe09a") if via_ramp else Color.WHITE
	terrace_start.disabled = locked or haul.ground == 0
	var bot: Dictionary = session.haul_bot_status()
	terrace_counts.text = "上段 %d　運搬中 %d　車載 %d　倉庫の鉄鉱石 %d" % [
		haul.ground, haul.held, haul.cargo, storage.count_of(GameData.Item.IRON_ORE)]
	if bot.get("source", "") == "upper":
		terrace_message.text = "キャリーボットが広い坂で上段の荷を運んでいます"
	elif int(bot.get("loaded_upper", 0)) > 0 and haul.ground == 0:
		terrace_message.text = "上段の鉄鉱石をハコ舟に積み終えました"
	elif haul.trips > 0 or haul.active:
		terrace_message.text = "%s　%d往復　%.1f秒" % [haul.reason, haul.trips, haul.elapsed]
	elif haul.ground == 0:
		terrace_message.text = "この上段の鉱石は回収済みです"

func _add_guard_choices(controls: VBoxContainer) -> void:
	if model.actors.size() < 2: return
	var guard_row := _row(controls, "守る（護衛）")
	for id in model.actors:
		_button(guard_row, str(model.actors[id].name), _issue.bind("guard", id))

func _current_model() -> Dictionary:
	var orders: Dictionary = session.field_order_snapshot()
	if not orders.is_empty(): return orders
	return {"actors":session.actors, "enemies":{}, "elapsed":session.elapsed}

func _mine_rock() -> void:
	var outcome: Dictionary = session.request_trial_mine(selected)
	var who: String = model.actors[selected].name
	feedback.modulate = Color.WHITE if outcome.ok else Color("ff9c89")
	if outcome.ok:
		if not advancing: _toggle_clock()
		feedback.text = "%s　%sの採掘を開始" % [who, "鉄鉱脈" if vein else "露岩"]
	else:
		feedback.text = "%s　%s" % [who, outcome.reason]
	print("QUARRY_MINE_UI ", JSON.stringify({"actor":selected, "ok":outcome.ok, "reason":outcome.get("reason",""), "rock":session.quarry_trial_snapshot().get("source_id", session.trial_rock_id), "elapsed":session.elapsed}))
	refresh()

func _couple_trailer() -> void:
	var result: Dictionary = session.couple_recovery_trailer()
	feedback.modulate = Color.WHITE if result.ok else Color("ff9c89")
	feedback.text = result.reason
	refresh()

func _toggle_haul_route() -> void:
	var result: Dictionary = session.set_burrower_shortcut(not session.burrower_shortcut)
	feedback.text = result.reason
	refresh()

func _recover_ore() -> void:
	var response: Dictionary = session.request_winch_recovery()
	if response.ok and not advancing: _toggle_clock()
	feedback.modulate = Color.WHITE if response.ok else Color("ff9c89")
	feedback.text = response.reason
	refresh()

func _mine_for_sale() -> void:
	var result: Dictionary = session.continue_armor_mining()
	if result.ok and not advancing: _toggle_clock()
	feedback.text = "同じ鉱脈で売却分の採掘を続けます" if result.ok else str(result.reason)
	feedback.modulate = Color.WHITE if result.ok else Color("ff9c89")
	refresh()


func _material_counts(items: Dictionary) -> String:
	return "石 %d・木材 %d" % [int(items.get(GameData.Item.STONE, 0)), int(items.get(GameData.Item.WOOD, 0))]

func _card(at: Vector2) -> VBoxContainer:
	var card := PanelContainer.new()
	card.position = at
	card.add_theme_stylebox_override("panel", UIKit.box(Color("232a31f5"), Color("80745c"), 2, 9))
	add_child(card)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 3)
	card.add_child(box)
	return box

func _row(parent: VBoxContainer, title: String) -> HBoxContainer:
	var row := HBoxContainer.new()
	parent.add_child(row)
	if not title.is_empty(): row.add_child(UIKit.lbl(title, 17, Color("ddd0b4"), 92))
	return row

func _button(row: HBoxContainer, caption: String, callback: Callable) -> Button:
	var b := UIKit.button(caption, callback)
	b.add_theme_font_size_override("font_size", 17)
	row.add_child(b)
	return b

func _select(id: String) -> void:
	selected = id
	if quay != null:
		quay.selected()
		refresh()
		return
	for actor_id in crew_buttons:
		UIKit.style(crew_buttons[actor_id], actor_id == selected)
	var tool: int = session.actors[id].tools.get("mine", -1)
	tool_label.text = "%s・%s" % [model.actors[id].name, ItemDB.name_of(tool) if tool >= 0 else "素手"]
	queue_redraw()

func _start_comparison() -> void:
	if not session.guard_comparison.started:
		var result: Dictionary = session.start_guard_comparison()
		if not result.ok:
			feedback.text = result.reason
			return
	_toggle_clock()

func _toggle_clock() -> void:
	advancing = not advancing
	clock_button.text = "作戦を一時停止" if advancing else ("戦闘を再開" if combat else "作業を再開")
	feedback.text = "作戦進行中" if advancing else "作戦待機中　指示を変更できます。"
	feedback.modulate = Color.WHITE
	print("FIELD_ORDER_UI ", "run" if advancing else "pause", " t=", session.elapsed)

func report_return(mode: String, outcome: Dictionary) -> void:
	feedback.modulate = Color.WHITE if outcome.ok else Color("ff9c89")
	if not outcome.ok:
		feedback.text = str(outcome.reason)
		return
	advancing = true
	clock_button.text = "帰還中"
	clock_button.disabled = true
	feedback.text = "拾える荷を回収して帰還中" if mode == "collect" else "新たな荷は拾わず帰還中"

func _issue(order: String, target: String) -> void:
	var result: Dictionary = session.issue_field_order(selected, order, target)
	model = _current_model()
	var who: String = model.actors[selected].name
	feedback.modulate = Color.WHITE if result.ok else Color("ff9c89")
	if not result.ok:
		feedback.text = "%s　指示不可：%s" % [who, result.reason]
	else:
		if (target in [Wildlife.ID, Burrower.ID] or order in ["wild_pickup", "burrower_pickup"]) and not advancing: _toggle_clock()
		feedback.text = "%s　%s" % [who, describe_actor(model.actors[selected], model)]
	print("FIELD_ORDER_UI ", JSON.stringify({"worker":selected, "order":order, "target":target, "ok":result.ok, "reason":result.reason, "elapsed":session.elapsed}))
	refresh()

func refresh() -> void:
	if bot_duty != null: _refresh_bot_controls()
	if is_instance_valid(terrace_card): _refresh_terrace()
	model = _current_model()
	for id in model.actors:
		var actor: Dictionary = model.actors[id]
		crew_lines[id].text = "%s　HP %.1f　%s" % [actor.name, float(actor.hp), describe_actor(actor, model)]
		crew_lines[id].modulate = Color("ffa58e") if actor.get("retreat_latched", false) else Color.WHITE
	for id in model.enemies:
		var creature: Dictionary = model.enemies[id]
		if not attack_buttons.has(id): continue
		if id == Burrower.ID:
			var bug: Dictionary = session.outpost_enemies[id]
			attack_buttons[id].disabled = session.phase != "local" or bug.burrow_phase != "chase"
			var stage: String = {"hidden":"潜伏", "warning":"砂が動いた", "chase":"HP %.0f" % ceilf(creature.hp), "returning":"巣へ戻る", "defeated":"撃退済み"}.get(bug.burrow_phase, "")
			attack_buttons[id].text = "撃退：砂掘りトゲムシ　" + stage
			continue
		attack_buttons[id].text = "%s%s　%s" % ["狩る：" if id == Wildlife.ID else "", creature.name, "回収済み" if creature.dead and id == Wildlife.ID and session.outpost_enemies[id].wild_left == [0, 0] else ("撃破" if creature.dead else "HP %.0f" % ceilf(creature.hp))]
	if wild_status != null:
		var animal: Dictionary = session.outpost_enemies[Wildlife.ID]
		attack_buttons[Wildlife.ID].disabled = animal.dead or session.phase != "local"
		if not animal.dead:
			wild_status.text = "襲ってこない。鉱石だけ集めて帰ってもいい。"
		else:
			wild_status.text = "地面：生肉 %d・皮 %d　　車載：生肉 %d・皮 %d" % [
				animal.wild_left[0], animal.wild_left[1],
				session.depot_stock.get(GameData.Item.MEAT,0), session.depot_stock.get(GameData.Item.HIDE,0)]
		for i in Wildlife.ITEMS.size():
			var item: int = Wildlife.ITEMS[i]
			var b: Button = wild_buttons[item]
			b.disabled = not animal.dead or animal.wild_left[i] <= 0 or session.phase != "local" or session._trial_pickup_room(item) < 1
	if not bug_buttons.is_empty():
		var bug: Dictionary = session.outpost_enemies[Burrower.ID]
		for i in Burrower.ITEMS.size():
			var item: int = Burrower.ITEMS[i]
			var button: Button = bug_buttons[item]
			button.visible = bug.dead
			button.disabled = not bug.dead or bug.wild_left[i] <= 0 or session.phase != "local" or session._trial_pickup_room(item) < 1
		if bug.dead:
			wild_status.text = "地面　角獣：肉%d・皮%d　虫：肉%d・甲殻%d　｜　車載　肉%d・皮%d・甲殻%d" % [
				session.outpost_enemies[Wildlife.ID].wild_left[0] if session.outpost_enemies[Wildlife.ID].dead else 0,
				session.outpost_enemies[Wildlife.ID].wild_left[1] if session.outpost_enemies[Wildlife.ID].dead else 0,
				bug.wild_left[0], bug.wild_left[1], session.depot_stock.get(GameData.Item.MEAT,0),
				session.depot_stock.get(GameData.Item.HIDE,0), session.depot_stock.get(GameData.Item.CARAPACE,0)]
		elif bug.burrow_phase == "warning":
			wild_status.text = "砂が盛り上がった！　今なら迂回して荷を運べます。"
		elif bug.burrow_phase == "chase":
			wild_status.text = "トゲムシが飛び出した！　護衛で迎撃するか、巣から離れてください。"
	var cargo: Dictionary = session.quarry_trial_snapshot()
	var picked: Dictionary = cargo.get("picked_by_item", {})
	var stock := {GameData.Item.STONE:storage.count_of(GameData.Item.STONE), GameData.Item.WOOD:storage.count_of(GameData.Item.WOOD)}
	var ground: Dictionary = cargo.get("ground_by_item", {})
	cargo_line.text = "露岩 残量 %d・採掘 %d　拾得 小石 %d・木材 %d\n足元 小石 %d・木材 %d・採掘石 %d\n運搬中 %s　車載 %s\n倉庫 %s" % [
		int(cargo.get("rock_remaining", 0)), cargo.generated, int(cargo.get("pebbles_picked", 0)), int(picked.get(GameData.Item.WOOD, 0)),
		int(cargo.get("ground_pebbles", 0)), int(ground.get(GameData.Item.WOOD, 0)), int(cargo.get("ground_mined_stone", 0)),
		_material_counts(cargo.get("carried_by_item", {})), _material_counts(cargo.get("cargo_by_item", {})), _material_counts(stock)]
	if vein:
		var ore := GameData.Item.IRON_ORE
		cargo_line.text = "鉄鉱脈 残量 %d　採掘した鉄鉱石 %d\n足元 %d　運搬中 %d　車載 %d\n倉庫の鉄鉱石 %d" % [
			cargo.source_remaining, cargo.generated_by_item.get(ore, 0), ground.get(ore, 0),
			cargo.carried_by_item.get(ore, 0), cargo.cargo_by_item.get(ore, 0), storage.count_of(ore)]
	if haul_route_button != null:
		haul_route_button.text = "運搬路：近道（巣）" if session.burrower_shortcut else "運搬路：迂回（安全）"
		haul_route_button.disabled = session.phase != "local"
	if recovery_button != null:
		var work: Dictionary = session.winch_recovery_status()
		recovery_button.disabled = work.active or session.phase != "local"
		couple_button.disabled = not work.equipped or work.towing or session.phase != "local"
		preload("res://ui/voyage/brass.gd").dress(couple_button,"","gold" if not couple_button.disabled else "plain",17)
		couple_button.tooltip_text = ("積める重さが%d増えました。" if work.towing else "荷台を引き寄せます。積める重さが%d増えます。") % VehicleLoadout.TOW_GAIN if work.equipped else "街の市場でウインチを買って装備しましょう。"
		couple_button.text = "荷台連結済み" if work.towing else ("荷台をウインチで連結" if work.equipped else "荷台（ウインチが必要）")
		var whose_job := "仲間の1作業" if bot_duty != null else "1作業"
		cargo_line.text = "%s ｜ 積載 %d／%d ｜ %s 最大%d個\n足元 %d　運搬中 %d　車載 %d　倉庫 %d\n今回の作業　車載 %d／%d個" % [
			"荷台連結中" if work.towing else ("ウインチ装備" if work.equipped else "ウインチ未装備"), storage.current_weight() + session._depot_weight(), storage.max_weight(), whose_job, work.limit, work.ground, cargo.carried_by_item.get(GameData.Item.IRON_ORE, 0), work.cargo, storage.count_of(GameData.Item.IRON_ORE),
			work.last_loaded, work.target]
		if work.jobs > 0 and not work.active and session.phase == "local" and not str(work.reason).is_empty():
			if feedback.modulate == Color.WHITE and (quay == null or quay.offer_advice()):
				var town: TownEconomy = storage.game().town
				feedback.text = WINCH_GOAL.field_text(work,town.winch_location(),town.available(GameData.Item.IRON_ORE),town.credits)
		if quay != null: quay.sync(work,cargo)
	if sell_ore_button != null:
		var state := preload("res://bridge/quarry_armor_goal.gd").snapshot(storage.game(), session)
		if storage.game().get_meta("quarry_armor_hud_visible", true):
			cargo_line.text = preload("res://bridge/quarry_armor_goal.gd").field_text(state)
		sell_ore_button.visible = state.needs_materials and state.secured and session.phase == "local" and not session.armor_sale_mining
		sell_ore_button.disabled = state.ore_undug <= 0 or session.normal_collection_room_for(GameData.Item.IRON_ORE) < 1
		if sell_ore_button.visible and sell_ore_button.disabled:
			sell_ore_button.text = "売却分：鉱脈枯渇" if state.ore_undug <= 0 else "売却分：積載枠なし"
	if comparison_line != null:
		var enemy: Dictionary = model.enemies[session.guard_comparison.ENEMY]
		comparison_line.text = session.guard_comparison.result_text(session) + "\n%s　HP %.1f／%.0f" % [enemy.name, enemy.hp, session.outpost_enemies[session.guard_comparison.ENEMY].max_hp]
	queue_redraw()

func describe_actor(a: Dictionary, snapshot: Dictionary) -> String:
	match str(a.state):
		"rescue_move": return "救助へ移動"
		"rescue_hold": return "負傷者を保持"
		"rescue_return": return "負傷者を搬送"
		"rescue_treatment": return "入口で治療待ち"
	if a.state == "down" or a.get("down", false) or float(a.hp) <= 0.0:
		return {"carried":"救助者が保持・搬送中", "assigned":"救助者が接近中", "incapacitated":"行動不能", "recovery_due":"自力回復待ち"}.get(str(a.get("rescue_phase", "")), "救助待ち")
	if a.get("retreat_latched", false):
		var source := "自動" if a.reason == "auto_hp" else "手動"
		var travel := "ハコ舟到着" if a.state in ["idle", "injured_wait"] else ("経路待ち" if a.state == "safe_wait" else "ハコ舟へ")
		return "%s撤退・%s" % [source, travel]
	match a.get("order", "none"):
		"wild_pickup", "burrower_pickup":
			return "%sを拾いに移動" % ItemDB.name_of(str(a.target).to_int())
		"attack":
			return "攻撃 → " + str(snapshot.enemies.get(a.target, {}).get("name", "対象なし"))
		"guard":
			var state_text := "護衛 → " + str(snapshot.actors.get(a.target, {}).get("name", "対象なし"))
			if snapshot.enemies.has(a.combat_target):
				state_text += "・迎撃 " + str(snapshot.enemies[a.combat_target].name)
			return state_text
	return {"to_resource":"鉱脈へ移動" if vein else "岩へ移動", "harvesting":"鉄鉱石を採掘" if vein else "石を採取", "to_relay":"拾得地点へ移動", "to_base":"荷を運搬", "dock_wait":"荷降ろし待ち", "to_base_empty":"入口へ移動", "safe_wait":"経路待ち", "wait_relay":"現地で荷待ち", "escort":"周囲を警戒", "down":"救助待ち"}.get(str(a.state), "待機")

func _draw() -> void:
	if show_upper: return
	if not model.has("actors") or not model.actors.has(selected): return
	var actor: Dictionary = model.actors[selected]
	var point: Vector2 = hub.presentation_point_for_actor(actor)
	draw_arc(point, 16, 0.0, TAU, 28, Color("7ae9dd"), 3.0, true)
	var rock := hub.map_point(RecoveryRouteConnectionSession.RESOURCE)
	draw_rect(Rect2(rock + Vector2(-34, -82), Vector2(68, 20)), Color("28303ae6"))
	draw_string(GameData.font(), rock + Vector2(-34, -66), "鉄鉱脈" if vein else "露岩", HORIZONTAL_ALIGNMENT_CENTER, 68, 16, Color("ffe3a4"))
	var wood: int = session.quarry_trial_snapshot().get("ground_by_item", {}).get(GameData.Item.WOOD, 0)
	if wood > 0:
		draw_texture_rect(ItemDB.tex(GameData.Item.WOOD), Rect2(rock + Vector2(-37, 12), Vector2(35, 35)), false)
		draw_string(GameData.font(), rock + Vector2(-35, 55), "木材 ×%d" % wood, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color("ffe9aa"))
	if recovery_button != null:
		var loose := int(session.relay_stock.get(GameData.Item.IRON_ORE, 0))
		if loose > 0:
			draw_texture_rect(ItemDB.tex(GameData.Item.IRON_ORE), Rect2(rock + Vector2(-40, 10), Vector2(32, 32)), false)
			draw_string(GameData.font(), rock + Vector2(-12, 34), "×%d" % loose, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color("ffe9aa"))
	var target := str(actor.get("target", ""))
	if model.actors.has(target):
		var ally: Vector2 = hub.presentation_point_for_actor(model.actors[target])
		draw_arc(ally, 14, 0.0, TAU, 28, Color("d8df88"), 2.0, true)
	for enemy_id in model.enemies:
		var enemy: Dictionary = model.enemies[enemy_id]
		var location := hub.map_point(Vector2(enemy.x, enemy.y))
		if enemy.dead:
			if enemy_id in [Wildlife.ID, Burrower.ID]:
				var remaining: Array = session.outpost_enemies[enemy_id].wild_left
				var items: Array = Wildlife.ITEMS if enemy_id == Wildlife.ID else Burrower.ITEMS
				for i in items.size():
					if remaining[i] <= 0: continue
					var box := Rect2(location + Vector2(-36 + 40 * i, -23), Vector2(34, 34))
					draw_style_box(UIKit.box(Color("2e2723ed"), Color("f7d387"), 2, 5), box)
					draw_texture_rect(ItemDB.tex(items[i]), box.grow(-3), false)
			continue
		if enemy_id == Burrower.ID: continue # The nest view draws the current phase.
		var tint := Color("ffa286") if enemy.hostile else Color("f7d387")
		if quay != null and enemy_id == Wildlife.ID:
			if quay.guarding or enemy_id == target:
				var label := location + Vector2(-95,-157)
				draw_rect(Rect2(label,Vector2(178,24)),Color("102632ec"))
				draw_string(GameData.font(), label+Vector2(0,18), "砂襟角獣　中立", HORIZONTAL_ALIGNMENT_CENTER, 178, 16, tint)
			if enemy_id == target: draw_arc(location, 18, 0.0, TAU, 28, tint, 3.0, true)
			continue
		var tag := "敵" if enemy.hostile else "獲物"
		draw_rect(Rect2(location + Vector2(-24, -56), Vector2(48, 19)), Color("28303ae6"))
		draw_string(GameData.font(), location + Vector2(-24, -41), tag, HORIZONTAL_ALIGNMENT_CENTER, 48, 15, tint)
		if enemy_id == target: draw_arc(location, 18, 0.0, TAU, 28, tint, 3.0, true)
