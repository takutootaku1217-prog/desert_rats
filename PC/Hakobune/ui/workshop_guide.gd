extends Control
## F5 workshop. This is a view of the existing order, delivery and equipment
## services. An order is not a tool until it reaches the ship's warehouse.
const INK := UIKit.INK
const TEXT := UIKit.C_TEXT
const MINT := UIKit.MINT
const GOLD := UIKit.GOLD
const EDGE := Color("568688")
const WATER := Color("1e4246")
const I := GameData.Item
const Sign := preload("res://ui/voyage/brass.gd")
const Plan := preload("res://ui/craftdesk/plan.gd")
const Compare := preload("res://ui/craftdesk/comparison.gd")
var game
var host
var guide: Button
var goal: Button
var back: Button
var stock: Label
var action: Label
var hint: Label
var status: Label
var worn: Label
var note: Label
var holder: Button
var basket: Button
var lead_icon: TextureRect
const FieldCycle := preload("res://scenes/valley/field_cycle.gd")
const Trip := preload("res://scenes/valley/expedition.gd")
const Growth := preload("res://scenes/valley/regrowth.gd")
var panels := []
var costs := []
var details := []
var actions := []
var highlighted := -2
var smelt_count := 0
var timer := 0.0

static func style(button: Button, primary := false) -> void:
	Sign.dress(button,"","gold" if primary else "sea",18)
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.alignment = HORIZONTAL_ALIGNMENT_CENTER
	button.custom_minimum_size.y = 44
	button.add_theme_font_size_override("font_size", 18)
	button.add_theme_color_override("font_disabled_color", Color("afc5c3"))

func _put(node: Control, x: int, y: int, w: int, h: int):
	add_child(node)
	node.position = Vector2(x, y)
	node.size = Vector2(w, h)
	return node

func _label(text: String, x: int, y: int, w: int, h := 32, font := 18, color := TEXT) -> Label:
	var label := UIKit.lbl(text, font, color)
	label.add_theme_constant_override("outline_size", 0)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.clip_text = true
	return _put(label, x, y, w, h)

func _button(title: String, cb: Callable, x: int, y: int, w: int) -> Button:
	var b := UIKit.button(title, cb)
	style(b)
	return _put(b, x, y, w, 44)

func _band(x: int, y: int, w: int, h: int) -> Panel:
	var panel := Panel.new()
	panel.add_theme_stylebox_override("panel", UIKit.box(WATER, EDGE, 1))
	return _put(panel, x, y, w, h)

func setup(workshop) -> void:
	host = workshop
	game = host.game
	custom_minimum_size = Vector2(1168, 632)
	_label("舟の加工場", 4, 0, 185, 44, 29)
	_button("炉と運び方", host.show_details, 392, 0, 158)
	if game.get_meta("quarry_armor_trial", false):
		_button("鉄板のよろい", host.open_armor_goal, 562, 0, 176)
	guide = _button("", _toggle_guide, 750, 0, 178)
	back = _button("採集地に戻る", host.gate.close_upgrade_panel, 940, 0, 228)
	stock = _label("", 5, 54, 1150, 34, 19)
	_band(0, 100, 1168, 86)
	lead_icon = ItemWidgets.icon(I.PICKAXE, 60)
	_put(lead_icon, 16, 113, 60, 60)
	action = _label("", 96, 107, 834, 37, 22, GOLD)
	hint = _label("", 96, 143, 834, 34, 18)
	goal = _button("", _goal, 936, 121, 215)
	for i in 3:
		var x := 394 * i
		panels.append(_band(x, 201, 380, 216))
		_put(ItemWidgets.icon([I.IRON, I.WOOD, I.PICKAXE][i], 36), x + 16, 216, 36, 36)
		_label(["1　鉄を作る", "2　作業台を強化", "3　鉄製ピッケル"][i], x + 66, 213, 300, 42, 22)
		costs.append(_label("", x + 18, 260, 346, 62, 18))
		details.append(_label("", x + 18, 321, 346, 32, 18, GOLD))
		actions.append(_button("", [_smelt, _upgrade, _pick][i], x + 16, 358, 348))
	_band(0, 431, 1168, 68)
	_label("4　装備", 18, 445, 140, 40, 21, MINT)
	worn = _label("", 157, 445, 638, 40, 18)
	holder = _button("", _equip, 804, 443, 348)
	basket = _button("", host._open_recipe.bind("thorn_creel"), 0, 516, 367)
	_button("ほかの注文・取り消し", _orders, 381, 516, 258)
	_button("仲間の仕事を見る", host.gate.open_handoff_watch, 653, 516, 230)
	_button("ここまで保存", _save, 897, 516, 271)
	status = _label("", 4, 568, 1164, 31, 18, MINT)
	note = _label("", 4, 600, 1164, 31, 18, GOLD)

func _tell(text: String) -> void:
	note.text = text
	timer = 4.5
	refresh()

func _process(delta: float) -> void:
	if timer > 0:
		timer -= delta
		if timer <= 0: note.text = ""

func _toggle_guide() -> void:
	game.set_meta("guide_on", not game.get_meta("guide_on", true))
	refresh()

func _goal() -> void:
	var on := not bool(game.get_meta("pick_goal", false))
	game.set_meta("pick_goal", on)
	if not on:
		_tell("目標を外しました。今の仕事はそのまま進みます。")
	elif game.get_meta("guide_on", true):
		_tell("次の遠征で鉄製ピッケルの材料を案内します。")
	else:
		_tell("鉄製ピッケルを目標にしました。案内は右上から再開できます。")

func _orders() -> void:
	# Point at the last unfinished order so cancellation is easy to find.
	var latest := -1
	var id := "smelt"
	for key in game.processing_handoff.records:
		var row: Dictionary = game.processing_handoff.records[key]
		if key > latest and not row.cancelled and row.stored < 0:
			latest = key
			id = row.recipe
	host._open_recipe(id)

func _save() -> void:
	host._save()
	_tell(host.feedback.text)

func _upgrade() -> void:
	host._purchase("workbench")
	_tell(host.feedback.text)

func _equip() -> void:
	host._equip(I.PICKAXE,_miner())
	_tell(host.feedback.text)

func _smelt() -> void:
	refresh()
	if not actions[0].disabled: _order("smelt", smelt_count)

func _pick() -> void:
	refresh()
	if not actions[2].disabled: _order("tool_pick", 1)

func _order(id: String, count: int) -> void:
	var got: int = game.request_order(id, count)
	_tell("仲間に頼みました。材料と完成品は仲間が運びます。" if got else "注文できませんでした。材料や設備を確かめてください。")

static func state(g, recipe: String) -> String:
	if g.processing_handoff == null: return ""
	var stage := 0
	for row in g.processing_handoff.records.values():
		if row.recipe != recipe or row.cancelled or row.stored >= 0: continue
		if row.finished >= 0: return "完成！ 倉庫へ運ぶところ"
		if row.started >= 0: stage = 3
		elif row.materials >= 0: stage = maxi(stage, 2)
		else: stage = maxi(stage, 1)
	if stage == 3:
		for lane in g.processor.lanes():
			if lane.current.get("id") != recipe: continue
			if not is_instance_valid(lane.worker): return "加工の担当を待っています"
			var pct := floori(100.0 * float(lane.progress) / maxf(0.01,lane.current.time))
			return "%sが製作中　%d%%" % [lane.worker.char_name,pct]
		return "仲間が作っています"
	if stage == 2:
		if Plan.worker_names(g,GameData.Job.PROCESS) == "担当なし": return "作る仲間を決めよう"
		if g.base.fuel < GameData.recipe_by_id(recipe).tank_fuel: return "給油しよう"
		return "材料が届きました。順番待ち"
	if stage == 1:
		if g.processor.manual_status(recipe).incoming > 0: return "材料を運んでいます"
		return Plan.status(g,recipe)
	return ""

func _cost(item: int, have: int, need: int) -> String:
	return "%s　%d / %d%s" % [ItemDB.name_of(item), have, need, "　あと%d個" % (need - have) if need > have else "　そろった"]

func _miner() -> Worker:
	var miner: Worker = game.workers[0]
	# A returning save may put the field pick on Nico instead.
	if miner.tools.get("mine",-1) != I.PICKAXE and game.workers.size() > 1 and game.workers[1].tools.get("mine",-1) == I.PICKAXE:
		miner = game.workers[1]
	return miner

func _other_pick() -> String:
	# Only the first pair may join a valley expedition.
	for i in range(2, game.workers.size()):
		if game.workers[i].tools.get("mine", -1) == I.PICKAXE:
			return "%sの鉄製ピッケルは「仲間」で外せます" % game.workers[i].char_name
	return ""

func _bench_stock(bench: Dictionary) -> String:
	for item in bench.missing:
		var count := mini(bench.missing[item], game.workshop_available(item))
		if count > 0:
			return "強化用の%s%d個を、持ち物の「作業場」から倉庫に戻そう" % [ItemDB.name_of(item), count]
	return ""

func _boots_trip(visit: Dictionary) -> String:
	var goal: int = 3 - int(visit.get("wind",{}).get("receipts",0))
	if goal > 0: return "磯靴を作るなら、段丘の鉄鉱石をあと%d個届けよう" % goal
	for k in Trip.TIDE_GEAR[0]:
		if game.warehouse_discard_limit(k) < Trip.TIDE_GEAR[0][k]:
			if game.workshop_available(k)>0: return "磯靴用の%sを作業場から倉庫へ戻そう" % ItemDB.name_of(k)
			if k == I.IRON: return "磯靴に使う鉄が必要。鉄鉱石を溶かそう"
			return "磯靴に使う石を舟の倉庫へ届けよう"
	return "段丘で磯靴を作ろう。白潮の干潟の奥へ行けます"

## After the first tool, the workshop and the station refer to the same
## unreserved stock. Finished, in transit, and ready to order are different.
func _next_trip(visit: Dictionary) -> Dictionary:
	var route := {"text": "翡翠の谷で硬い鉄の岩を掘ろう", "weave": false, "footer": "", "creel": false, "growing": ""}
	var state_: String = game.creel_status()
	var recipe: Dictionary = GameData.recipe_by_id("thorn_creel")["in"]
	var vines: int = game.procurement_available(I.VINE)
	var wood: int = game.procurement_available(I.WOOD)
	var gem: int = game.warehouse_discard_limit(I.PRISM)
	var mask: Dictionary = FieldCycle.VEIL
	var edge: Dictionary = Trip.TIDE_GEAR[2]
	var boots: bool = visit.get("boots", false)
	var weave: bool = state_.is_empty() and vines >= recipe[I.VINE] and wood >= recipe[I.WOOD]
	var sew: bool = state_ == "入庫済み" and not visit.get("veil", false) and gem >= mask[I.PRISM] and game.warehouse_discard_limit(I.FOOD) >= mask[I.FOOD]
	var hone: bool = boots and not visit.get("tip", false) and gem >= edge[I.PRISM] and game.warehouse_discard_limit(I.TIDE_FLAX) >= edge[I.TIDE_FLAX]
	route.creel = weave or state_ != ""
	if state_ == "入庫済み":
		var left := 0
		var timers: Dictionary = visit.get("grove", {}).get("growth", {})
		for key in timers:
			if key.begins_with("bower/"): left = maxi(left, Growth.LONG - int(timers[key]))
		if left > 0:
			route.growing = "うろの実がそろうまで、森以外であと%d秒働こう。舟に届けると育ちます" % left
	if weave:
		route.text = "左下の「棘よけ籠」で作り方を見よう"
		route.weave = true
		route.footer = "籠に使える材料　　木材 %d / %d　　結び蔓 %d / %d" % [wood, recipe[I.WOOD], vines, recipe[I.VINE]]
	elif state_ == "注文済み":
		route.text = "棘よけ籠を準備中。舟に届いたら森のうろへ"
	elif sew and hone:
		route.text = "澄晶は森で胞子を防ぐ面布にする？　干潟で澄晶刃を作る？"
	elif sew:
		route.text = "森で面布を作ろう。うろの先で胞子を防げる"
	elif hone:
		route.text = "干潟で澄晶刃を作ろう。深い岩まで掘れる"
	elif state_ == "入庫済み":
		if not boots:
			route.text = _boots_trip(visit)
		elif not visit.get("veil", false):
			route.text = "面布の澄晶は干潟で。食料は森の外周でも集まります" if route.growing else "籠を持って森のうろへ。１人で食料６個を運べます"
		elif not visit.get("tip", false):
			route.text = "干潟の潮麻と澄晶を合わせて、深い岩を掘れる刃を作ろう"
		else:
			route.text = "面布で光茸の谷へ。澄晶刃は谷の採掘にも使えます"
	elif vines > 0 or gem >= mask[I.PRISM]:
		route.creel = true
		if vines < recipe[I.VINE]:
			if vines + game.procurement_transit(I.VINE) >= recipe[I.VINE]:
				route.text = "結び蔓を運んでいます。届いたら棘よけ籠の材料を見よう"
			else:
				route.text = "棘よけ籠の材料に、森で結び蔓をあと%d個集めよう" % (recipe[I.VINE] - vines)
		else:
			route.text = "棘よけ籠には木材があと%d個。森の手前で集めよう" % (recipe[I.WOOD] - wood)
	elif visit.get("tip", false):
		route.text = "澄晶刃を試そう。干潟の深い岩も掘れる"
	elif boots:
		route.text = "磯靴をはいて干潟へ。晶柱を掘って澄晶を集めよう"
	elif visit.has("relay") and visit.has("spots") and not visit.spots.any(func(row): return row[2]=="rich"):
		route.text = _boots_trip(visit)
	return route

func refresh() -> void:
	var miner := _miner()
	var wearing: bool = miner.tools.get("mine",-1) == I.PICKAXE
	var ready: bool = AutoCraftGuard.available(game,I.PICKAXE) > 0
	var help: bool = game.get_meta("guide_on", true)
	guide.text = "案内を休む" if help else "案内を再開"
	goal.text = "◆ 目標を外す" if game.get_meta("pick_goal", false) else "目標にする"
	stock.text = "舟の倉庫　　木材 %d　　石 %d　　鉄鉱石 %d　　鉄 %d　　鉄製ピッケル %d　　　お金 %d Cr　　燃料 %.1f" % [
		game.storage.count_of(I.WOOD), game.storage.count_of(I.STONE), game.storage.count_of(I.IRON_ORE),
		game.storage.count_of(I.IRON), game.storage.count_of(I.PICKAXE), game.town.credits, game.base.fuel]
	var bench: Dictionary = game.quarry_upgrades.status("workbench")
	var built: bool = bench.level >= bench.max_level
	var installed: bool = game.has_facility("workbench")
	var pick := CraftDB.entry_of("tool_pick", game)
	var ev := CraftDB.evaluate(pick, game, 1, true)
	var iron := GameData.recipe_by_id("smelt")
	var ore: int = game.procurement_available(I.IRON_ORE)
	var total_wood: int = pick["in"][I.WOOD] + (0 if built else int(bench.material_cost[I.WOOD]))
	var total_iron: int = pick["in"][I.IRON] + (0 if built else int(bench.material_cost[I.IRON]))
	var wood_gap: int = total_wood - game.procurement_available(I.WOOD)
	var left: int = total_iron - game.procurement_available(I.IRON)
	smelt_count = maxi(1, ceili(float(left) / int(iron.n)))
	var required: int = iron["in"][I.IRON_ORE] * smelt_count
	var smelting := state(game, "smelt")
	if smelting.is_empty(): smelting = state(game, "smelt_batch")
	var making := state(game, "tool_pick")
	var fuel: float = iron.tank_fuel * smelt_count
	var start: float = ProductionPlan.FURNACE_DISPATCH_FUEL + fuel - iron.tank_fuel
	var enough: bool = game.base.fuel >= start
	var convert := CraftDB.evaluate(CraftDB.entry_of("smelt",game),game,smelt_count,true)
	costs[0].text = _cost(I.IRON_ORE, ore, required) + "\n燃料を %.0f 使う　開始に %.0f 必要" % [fuel, start]
	details[0].text = "鉄鉱石を溶かして鉄にする"
	if smelting:
		details[0].text = smelting
		costs[0].text = "仲間が鉄を作って運びます。\n倉庫に届くまでお待ちください。"
	elif left <= 0 or wearing or ready or making:
		var done := "道具の分は完了です。" if wearing or ready or making else "必要な鉄はそろいました。"
		costs[0].text = done + "\n追加なら鉄鉱石%d個と燃料%.0f" % [required, fuel]
		details[0].text = "追加で作るときに使えます"
		if ore < required: details[0].text = "谷で鉄鉱石を採ると追加できます"
		elif not enough: details[0].text = "追加には燃料%.0f以上が必要" % start
		elif convert.state != "ok": details[0].text = "倉庫に空きを作ろう"
	elif ore < required:
		details[0].text = "鉄鉱石は谷の岩場で採れる"
	elif not enough:
		details[0].text = "燃料が少ない・給油しよう"
	elif convert.state != "ok":
		details[0].text = "倉庫に空きを作ろう"
	actions[0].text = "鉄を%d個作る" % (smelt_count * int(iron.n)) if not smelting else "注文済み"
	if (left <= 0 or wearing or ready or making) and not smelting:
		actions[0].text = "追加で鉄を%d個作る" % (smelt_count * int(iron.n))
	actions[0].disabled = not smelting.is_empty() or not enough or convert.state != "ok"
	var bench_lines := PackedStringArray()
	var reserved := ProductionPlan.held_for_orders(game, true)
	for item in bench.material_cost:
		var need: int = bench.material_cost[item]
		var available := maxi(0, AutoCraftGuard.available(game, item) - int(reserved.get(item, 0)))
		bench_lines.append(_cost(item, available, need))
	costs[1].text = "作業台で鉄製ピッケルを\n作れるようになりました。" if built else "\n".join(bench_lines)
	details[1].text = "強化が終わりました" if built else ("お金があと%d Cr 必要" % bench.missing_credits if bench.missing_credits else "費用　%d Cr" % bench.credit_cost)
	actions[1].text = "強化済み　Lv 1" if built else "作業台を強化する"
	actions[1].disabled = not bench.ok
	if not installed:
		details[1].text = "舟の設備でワークベンチを置こう"
		if built: costs[1].text = "強化は済んでいます。\n作業台が置かれていません。"
	var lines := PackedStringArray()
	for row in ev.rows: lines.append(_cost(row.item, row.have, row.need))
	costs[2].text = "\n".join(lines)
	details[2].text = "硬い鉄の岩も掘れる"
	if making:
		costs[2].text = "仲間に頼みました。\n完成したら倉庫へ運びます。"
		details[2].text = making
	elif wearing or ready:
		costs[2].text = "完成！　鉄製ピッケル\n谷の岩場で使おう。"
		details[2].text = "装備しています" if wearing else "倉庫に届きました"
	elif not installed: details[2].text = "作業台を置くと製作できます"
	elif not built: details[2].text = "先に作業台を強化しよう"
	elif ev.state == "blocked": details[2].text = "倉庫に空きを作ろう"
	actions[2].text = "完成" if ready or wearing else ("注文済み" if making else "鉄製ピッケルを作る")
	actions[2].disabled = wearing or ready or not making.is_empty() or ev.state != "ok"
	var reason: String = game.detail.manual_tool_reason(miner)
	if not reason: reason = game.tool_equip_reason(miner, I.PICKAXE)
	holder.text = "%sが装備中" % miner.char_name if wearing else "%sに装備する" % miner.char_name
	holder.disabled = wearing or not reason.is_empty()
	worn.text = "%s　%s" % [miner.char_name, "鉄製ピッケルで出発できる" if wearing else (reason if ready and reason else ("倉庫の道具を持たせよう" if ready else "鉄製ピッケルが倉庫に届いたら装備できます"))]
	var shipping := Plan.basket_status(game)
	var issue := Plan.basket_issue(game,shipping)
	basket.text = "棘よけ籠　" + str({"入庫済み":"森のうろへ行ける", "注文済み":"仲間にお願い中", "保留中":"注文を再開するには", "運搬中":"運んでいます", "作業場":"倉庫へ戻すには"}.get(shipping, "作り方を見る"))
	var ripening := ""
	var pick_location := _other_pick()
	var shift_stock := _bench_stock(bench)
	var recover := ""
	var travel_tip := ""
	var creel_tip := false
	var step := 0
	var advice := "鉄鉱石を溶かして鉄にしよう"
	if wearing:
		step = 4
		var route := _next_trip(game.get_meta("jade_valley", {}))
		advice = route.text
		if route.weave: step = 5
		if help:
			ripening = route.growing
			travel_tip = route.footer
			creel_tip = route.creel
	elif ready:
		step = 3
		advice = reason if reason else "できた道具を仲間に持たせよう"
	elif making:
		step = 2
		advice = "鉄製ピッケル　" + making
	elif game.workshop_count(I.PICKAXE) or game.procurement_transit(I.PICKAXE) > 0:
		step = 4
		advice = "持ち物の「作業場」から鉄製ピッケルを倉庫に戻そう" if game.workshop_available(I.PICKAXE) else "鉄製ピッケルを運んでいます。届いたら持ち物を見よう"
		recover = "倉庫に戻せば装備できます。もう１本作る必要はありません"
	elif pick_location:
		step = 4
		advice = pick_location
		recover = "谷に行く%sか%sに、倉庫から持たせよう" % [game.workers[0].char_name, game.workers[1].char_name]
	elif not installed:
		step = 4
		advice = "作業台を置こう。舟の「その他」→「舟の設備」へ"
		recover = "完成品は材料を使わずに設置できます。先に鉄を作ることもできます"
	elif not built and not shift_stock.is_empty():
		step = 4
		advice = shift_stock
		recover = "道具の製作には作業場の材料も使えます。強化の材料は倉庫で用意しよう"
	elif smelting and left > 0:
		advice = "鉄　" + smelting
	elif left > 0 and ore < required:
		step = 4
		advice = "谷の「旅支度」で鉄鉱石をあと%d個集めよう" % (required - ore)
		if wood_gap > 0: advice += "。木材もあと%d個必要" % wood_gap
	elif wood_gap > 0:
		step = 4
		advice = "谷の「旅支度」で木材をあと%d個集めよう" % wood_gap
	elif not built and bench.missing_credits > 0:
		step = 4
		advice = "街で荷物を売るか、依頼を終えよう。あと%d Cr必要" % bench.missing_credits
	elif left > 0 and not enough:
		step = 4
		advice = "給油してから作ろう。燃料は%.0f以上用意しよう" % start
	elif left > 0 and convert.state == "blocked":
		step = 4
		advice = "倉庫がいっぱい。街でいらない荷物を売ろう"
	elif left <= 0 and not built:
		step = 1
		advice = "作業台を強化しよう" if bench.ok else "ほかの注文を確認しよう。作業台には倉庫の空いた材料が必要"
	elif left <= 0:
		step = 2
		advice = "鉄製ピッケルを作ろう" if ev.state == "ok" else "倉庫に空きを作ろう"
	if issue and (wearing or issue in ["保留中","作業場","運搬中"]):
		step = 5 if issue == "保留中" else 4
		creel_tip = help
		advice = Plan.basket_hint(issue)
	var prefix := "注文中　" if (step == 2 and making) or (step == 0 and smelting) else "次は　"
	if creel_tip: prefix = "森の準備　"
	action.text = prefix + advice if help else "鉄製ピッケル"
	var grade := 3 if game.get_meta("jade_valley",{}).get("tip",false) else 2
	hint.text = "硬い鉄の岩も掘れる。谷の鉄を掘る回数　標準%d回 → 鉄製%d回" % [Compare.strikes(1),Compare.strikes(grade)]
	status.text = "材料の場所　　翡翠の谷の木から木材、川の向こうの岩場で鉄鉱石。鉄はここで作れます。"
	if not (ready or wearing or making):
		status.text += "　　必要な合計　木材%d・鉄%d" % [total_wood, total_iron]
		if not built: status.text += "・%d Cr" % bench.credit_cost
	if not travel_tip.is_empty(): status.text = travel_tip
	goal.disabled = wearing or ready
	if goal.disabled: goal.text = "ピッケル装備中" if wearing else "ピッケル完成！"
	if help and recover: hint.text = recover
	if creel_tip:
		goal.disabled = true
		match issue if issue else shipping:
			"保留中":
				goal.text = "籠の仕事を保留"
				hint.text = "左下の「棘よけ籠」で「籠の仕事を再開」を押そう"
				status.text = "保留中は時間が進んでも作り始めません。材料を取り直す必要はありません"
			"作業場","運搬中":
				goal.text = "籠は作業場に" if issue == "作業場" else "籠を運んでいる"
				hint.text = "左下の「棘よけ籠」から「倉庫へ戻す」を押そう" if issue == "作業場" else "駅の「倉庫」で運搬の状況を見られます"
				status.text = "すでに籠が１つあります。森へは舟の倉庫から自動で持ち出します"
			"作業台なし","満載":
				goal.text = issue
				hint.text = "左下で材料と、まだ作れない理由を確認できます"
				status.text = "舟の中で「その他」→「舟の設備」からワークベンチを置けます"
			"注文済み":
				goal.text = "籠を注文済み"
				hint.text = "下の「仲間の仕事を見る」で、材料を運ぶところから見られます"
				status.text = "舟の倉庫に届いたら、装備の操作は不要です。巨樹の森床に向かおう"
			"入庫済み":
				goal.text = "籠は倉庫に到着"
				hint.text = ripening if ripening else "棘よけ籠はみんなで使えます。巨樹の森床でうろの奥に進めます"
				status.text = "澄晶を探すなら白潮の干潟。森で使える面布には食料も必要です"
			_:
				goal.text = "籠の材料あり" if step == 5 else "籠の材料集め"
				hint.text = "籠があれば巨樹の森床でうろに入り、１人で食料６個を運べます"
				if travel_tip.is_empty(): status.text = "結び蔓と木材は巨樹の森床の手前で集められます。左下で材料を見よう"
	# Advice can switch to the creel while the Back button stays highlighted.
	var target := I.THORN_CREEL if creel_tip else I.PICKAXE
	if lead_icon.get_meta("item", -1) != target:
		lead_icon.texture = ItemDB.tex(target)
		lead_icon.set_meta("item", target)
	var mark := step if help else -1
	if highlighted == mark: return
	highlighted = mark
	for i in 3:
		var here: bool = i == mark
		panels[i].add_theme_stylebox_override("panel", UIKit.box(WATER, GOLD if here else EDGE, 3 if here else 1))
		style(actions[i], here)
	style(holder, mark == 3)
	style(back, mark == 4)
	style(basket, mark == 5)
