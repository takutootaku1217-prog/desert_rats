extends PanelContainer
## C's workshop reads its levels, equipment, order events, and prices from Main.
const TrialSave := preload("res://bridge/quarry_upgrade_save.gd")
const Panels := preload("res://ui/craftdesk/panels.gd")
const Compare := preload("res://ui/craftdesk/comparison.gd")
const ARMOR_TRIP_START := "res://docs/cloud_handoff/quarry_armor_goal_start.json"
var armor_panel
var guided
var workshop_content: Control
var from_details:=false
var game
var gate
var inventory: Label
var actions := {}
var quotes := {}
var ports := {}
var tools := {}
var handoff: Label
var last_order: Label
var equipped: Label
var feedback: Label
var basket: Button
var resume: Button
var refresh_left := 0.0

func _ready() -> void:
	name = "QuarryUpgradePanel"
	if game.get_meta("quarry_winch_trial",false):
		workshop_content=preload("res://ui/voyage/counter.gd").new()
		add_child(workshop_content)
		workshop_content.setup(self)
		if game.get_meta("quarry_armor_trial",false):
			armor_panel=load("res://ui/quarry_armor_workshop.gd").new()
			armor_panel.game=game
			armor_panel.workshop=self
			add_child(armor_panel)
			armor_panel.hide()
		guided=preload("res://ui/workshop_guide.gd").new()
		add_child(guided)
		guided.setup(self)
		show_guide()
		return
	position = Vector2(78, 24)
	custom_minimum_size = Vector2(1124, 0)
	add_theme_stylebox_override("panel", UIKit.box(Color("202a30"), Color("bda46d"), 2, 12))
	var content := VBoxContainer.new()
	workshop_content = content
	content.add_theme_constant_override("separation", 8)
	add_child(content)
	var header := HBoxContainer.new()
	content.add_child(header)
	var title := UIKit.lbl("ハコ舟の加工場　｜　設備強化・鉄工具", 24, UIKit.C_ACCENT)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title)
	if game.get_meta("quarry_armor_trial", false):
		var armor := UIKit.button("鉄板装甲を見る", open_armor_goal)
		armor.name = "OpenArmorGoal"
		header.add_child(armor)
	if game.get_meta("quarry_winch_trial", false):
		header.add_child(UIKit.button("加工場に戻る", show_guide))
	else:
		header.add_child(UIKit.button("停車地点へ戻る", gate.close_upgrade_panel))
	inventory = UIKit.lbl("", 18)
	content.add_child(inventory)

	var stations := HBoxContainer.new()
	stations.add_theme_constant_override("separation", 14)
	content.add_child(stations)
	for info in [["furnace", "炉を強化"], ["workbench", "作業台を強化"]]:
		var station := _card(stations)
		var desc := _label(station, 17)
		quotes[info[0]] = desc
		actions[info[0]] = UIKit.button(info[1], _purchase.bind(info[0]))
		station.add_child(actions[info[0]])
	content.add_child(UIKit.lbl("谷の立ち木と鉄露頭へ。作業台強化と鉄製ピッケルを合わせて木材3・鉄2・6 Cr。単発精錬2回なら鉄鉱石2・燃料6。", 15, UIKit.C_DIM))

	var production := HBoxContainer.new()
	production.add_theme_constant_override("separation", 12)
	content.add_child(production)
	for option in [["単発精錬の注文へ", "smelt"], ["まとめ精錬の注文へ", "smelt_batch"], ["鉄製ピッケルを作る", "tool_pick"]]:
		var recipe := UIKit.button(option[0], _open_recipe.bind(option[1]))
		recipe.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		production.add_child(recipe)

	var deliveries := _card(content)
	var select := HBoxContainer.new()
	deliveries.add_child(select)
	select.add_child(UIKit.lbl("次の注文の受渡口", 18, UIKit.C_ACCENT, 192))
	for option in [["original", "今の位置"], ["warehouse", "倉庫側"]]:
		var button := UIKit.button(option[1], _select_port.bind(option[0]))
		select.add_child(button)
		ports[option[0]] = button
	select.add_child(UIKit.button("車内の運搬を見る", gate.open_handoff_watch))
	handoff = _label(deliveries, 16)
	last_order = _label(deliveries, 15)
	var outfits := HBoxContainer.new()
	content.add_child(outfits)
	equipped = UIKit.lbl("", 17, UIKit.C_TEXT, 300)
	outfits.add_child(equipped)
	for item in [GameData.Item.HAMMER, GameData.Item.PICKAXE]:
		var button := UIKit.button("%sを装備" % ItemDB.name_of(item), _equip.bind(item))
		tools[item] = button
		outfits.add_child(button)
	var files := HBoxContainer.new()
	content.add_child(files)
	files.add_child(UIKit.button("進行を保存", _save))
	resume = UIKit.button("続きから再開", _load_trial)
	files.add_child(resume)
	if game.get_meta("quarry_winch_trial",false):
		basket=UIKit.button("棘よけ籠　森の蔓2＋木2でうろへ", _open_recipe.bind("thorn_creel"))
		basket.add_theme_font_size_override("font_size",16)
		files.add_child(basket)
	if game.get_meta("quarry_armor_trial", false) and not game.get_meta("quarry_winch_trial", false) and FileAccess.file_exists(ARMOR_TRIP_START):
		var confirm := ConfirmationDialog.new()
		confirm.title = "比較用の出発点"
		confirm.dialog_text = "通常プレイで鉄鉱石2個・皮2枚を持ち帰った時点を読み込みます。\n現在の未保存の進行は置き換わります。試験保存はそのままです。"
		confirm.get_ok_button().text = "読み込む"
		confirm.get_cancel_button().text = "戻る"
		confirm.confirmed.connect(_load_comparison)
		add_child(confirm)
		files.add_child(UIKit.button("帰還判断から試す", func(): confirm.popup_centered()))
	feedback = _label(content, 16)
	feedback.modulate = Color("ffe3a0")
	if game.get_meta("quarry_armor_trial", false):
		armor_panel = load("res://ui/quarry_armor_workshop.gd").new()
		armor_panel.game = game
		armor_panel.workshop = self
		add_child(armor_panel)
		armor_panel.hide()
		minimum_size_changed.connect(reset_size, CONNECT_DEFERRED)


func show_guide() -> void:
	workshop_content.hide()
	position = Vector2(40,28)
	add_theme_stylebox_override("panel", preload("res://ui/voyage/brass.gd").plate(Color("102632"),Color("c5995b"),16))
	guided.show()
	reset_size()

func show_details() -> void:
	guided.hide()
	position = Vector2(40,28)
	feedback.text = ""
	workshop_content.show()
	refresh()
	reset_size()

func _unhandled_input(event: InputEvent) -> void:
	if not is_visible_in_tree() or guided == null: return
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		if is_instance_valid(armor_panel) and armor_panel.visible:
			close_armor_goal()
		elif workshop_content.visible:
			show_guide()
		else:
			gate.close_upgrade_panel()

func open_armor_goal() -> void:
	from_details=workshop_content.visible
	if guided != null: guided.hide()
	workshop_content.hide()
	armor_panel.show()
	armor_panel.refresh()
	reset_size()

func close_armor_goal() -> void:
	armor_panel.hide()
	if guided != null:
		if from_details:show_details()
		else:show_guide()
		return
	workshop_content.show()
	refresh()
	reset_size()

func _label(parent: Container, font_size: int) -> Label:
	var label := UIKit.lbl("", font_size)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(label)
	return label

func _card(parent: Container) -> VBoxContainer:
	var panel := PanelContainer.new()
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.add_theme_stylebox_override("panel", UIKit.box(Panels.DEEP, Panels.EDGE, 1, 7))
	parent.add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 5)
	panel.add_child(box)
	return box

func _process(delta: float) -> void:
	if not is_visible_in_tree(): return
	refresh_left -= delta
	if refresh_left <= 0.0:
		refresh_left = 0.3
		refresh()

func _counts(items: Dictionary) -> String:
	var parts: PackedStringArray = []
	for item in items:
		if int(items[item]) > 0:
			parts.append("%s%d" % [ItemDB.name_of(int(item)), items[item]])
	return "・".join(parts)

func refresh() -> void:
	if guided != null and guided.visible:
		guided.refresh()
		return
	if is_instance_valid(armor_panel) and armor_panel.visible:
		armor_panel.refresh()
		return
	if guided != null:
		workshop_content.refresh()
		return
	var stock: Dictionary = {}
	for item in [GameData.Item.STONE, GameData.Item.WOOD, GameData.Item.IRON_ORE, GameData.Item.IRON]:
		stock[item] = game.storage.count_of(item)
	inventory.text = "倉庫　石%d　木材%d　鉄鉱石%d　鉄%d　　　所持金 %d Cr　タンク燃料 %.1f" % [
		stock[GameData.Item.STONE], stock[GameData.Item.WOOD], stock[GameData.Item.IRON_ORE], stock[GameData.Item.IRON], game.town.credits, game.base.fuel]
	for id in quotes:
		var status: Dictionary = game.quarry_upgrades.status(id)
		var price := "%s・%d Cr" % [_counts(status.material_cost), status.credit_cost]
		var cost := ("支払済み　" if status.level >= status.max_level else "費用　") + price
		if status.level < status.max_level and not status.ok: cost += "　｜　" + str(status.reason)
		quotes[id].text = "%s　Lv%d／%d\n%s\n%s" % [status.name, status.level, status.max_level, _comparison(id), cost]
		quotes[id].tooltip_text = str(status.effect)
		actions[id].disabled = not status.ok
		if guided != null:
			UIKit.prompt(actions[id],status.ok)
			actions[id].text = "%s　強化済み" % status.name if status.level else "%sを強化" % status.name
	var service = game.processing_handoff
	var selected: String = service.selected_port
	for key in ports:
		UIKit.prompt(ports[key], key == selected)
		ports[key].text = ("◆ " if key == selected else "") + _port_name(key)
	handoff.text = "選択中　%s。受付済みの注文は、そのとき選んだ受渡口に材料を運び、同じ口で完成品を引き取ります。" % _port_name(selected)
	last_order.text = _record_text(service.records)
	var miner: Worker = guided._miner() if guided != null else game.workers[0]
	var current: int = miner.tools.get("mine", -1)
	equipped.text = "%s　%s" % [miner.char_name, ItemDB.name_of(current) if current >= 0 else "谷では標準工具"]
	for item in tools:
		var reason: String = game.detail.manual_tool_reason(miner)
		if reason.is_empty(): reason = game.tool_equip_reason(miner, item)
		tools[item].disabled = item == current or not reason.is_empty()
		tools[item].tooltip_text = reason
	resume.disabled = not TrialSave.exists(game)
	if is_instance_valid(basket):
		var stage:=preload("res://ui/craftdesk/plan.gd").basket_status(game)
		if stage=="入庫済み":
			basket.text="棘よけ籠　森のうろへ入れる"
		elif stage=="注文済み":
			basket.text="棘よけ籠　注文済み"
		elif stage in ["保留中","作業場","運搬中"]:
			basket.text="棘よけ籠　"+stage
		else:
			basket.text="棘よけ籠　結び蔓 %d/2・木材 %d/2　うろへ" % [game.storage.count_of(GameData.Item.VINE), game.storage.count_of(GameData.Item.WOOD)]

func _comparison(id: String) -> String:
	if id == "workbench":
		var recipe := GameData.recipe_by_id("tool_pick")
		if game.get_meta("quarry_winch_trial", false):
			var grade := 3 if game.get_meta("jade_valley",{}).get("tip",false) else 2
			return "%sで鉄製ピッケル。谷の鉄 %d回 → %d回。硬い鉄も掘れる" % [_counts(recipe["in"]),Compare.strikes(1),Compare.strikes(grade)]
		return "%sで鉄製ピッケルを製作。露岩の一仕事　石製%d → 鉄製%d個" % [
			_counts(recipe["in"]), int(GatherDB.tool_def(GameData.Item.HAMMER).eff.rock), int(GatherDB.tool_def(GameData.Item.PICKAXE).eff.rock)]
	var single := GameData.recipe_by_id("smelt")
	var batch := GameData.recipe_by_id("smelt_batch")
	var runs := int(batch.n) / int(single.n)
	return "鉱石%d→鉄%d　単発%.1f秒・燃料%.0f → まとめ%.0f秒・燃料%.0f" % [
		batch["in"][GameData.Item.IRON_ORE], batch.n, runs * float(single.time), runs * float(single.tank_fuel), batch.time, batch.tank_fuel]

func _record_text(records: Dictionary) -> String:
	if records.is_empty(): return "注文すると、材料が届いてから完成品を倉庫へ運ぶまでの時間をここで見られます。"
	var id = records.keys().max()
	var rec: Dictionary = records[id]
	var recipe := CraftDB.entry_of(str(rec.recipe), game)
	var title := "最近の注文　%s　%s　倉庫に届いた数 %d / %d" % [recipe.get("name", rec.recipe), _port_name(rec.port), rec.received, rec.quantity]
	if rec.cancelled: return title + "　取消済み"
	return title + "　｜　注文からお届けまで %s\n材料を運ぶ %s　順番待ち %s　作り始めから完成 %s　倉庫へ運ぶ %s\n作業時間 %.2f秒　運んだ距離　材料 %.0f・完成品 %.0f px" % [
		_elapsed(rec,"accepted","stored"), _elapsed(rec,"accepted","materials"), _elapsed(rec,"materials","started"),
		_elapsed(rec,"started","finished"), _elapsed(rec,"finished","stored"), float(rec.active_work), rec.material_walk, rec.product_walk]

func _elapsed(record: Dictionary, start: String, finish: String) -> String:
	if float(record.get(start, -1)) < 0 or float(record.get(finish, -1)) < 0: return "—"
	return "%.2f秒" % (float(record[finish]) - float(record[start]))

func _port_name(id: String) -> String:
	return "倉庫側" if id == "warehouse" else ("作る場所のそば" if guided!=null else "今の位置")

func _purchase(id: String) -> void:
	var result: Dictionary = game.quarry_upgrades.purchase(id)
	feedback.text = str(result.reason)
	if result.ok and guided != null:
		feedback.text += "　" + ("まとめ精錬で燃料を節約できます。" if id == "furnace" else "鉄製ピッケルを作れます。")
		Panels.acknowledge(guided.actions[1] if guided.visible else actions[id])
	refresh()

func _open_recipe(id: String) -> void:
	if guided == null: gate.close_upgrade_panel()
	game.craft_ui.open_entry(id)

func _select_port(id: String) -> void:
	if game.processing_handoff.select_port(id):
		feedback.text = "次に受け付ける注文の受渡口を「%s」にしました。" % _port_name(id)
	refresh()

func _equip(item: int, worker = null) -> void:
	var miner: Worker = worker if worker != null else (guided._miner() if guided != null else game.workers[0])
	var old := Compare.equipped(miner,item)
	feedback.text = Compare.equip(game,miner,item)
	if guided != null and old != item and Compare.equipped(miner,item) == item:
		Panels.acknowledge(guided.holder if guided.visible else tools[item])
	refresh()

func _save() -> void:
	var result: Dictionary = TrialSave.save_trial(game)
	feedback.text = str(result.note)
	refresh()

func _load_trial() -> void:
	var result: Dictionary = TrialSave.load_trial(game)
	if result.ok: gate.refresh_restored_receipt()
	feedback.text = str(result.note)
	refresh()

func _load_comparison() -> void:
	var earned := SaveGame.read(ARMOR_TRIP_START)
	if not earned.is_empty() and SaveGame.apply(game, earned):
		gate.refresh_restored_receipt()
		feedback.text = "比較用の出発点　倉庫に鉄鉱石2個・皮2枚。鉄鉱脈へ向かえます。"
	else:
		feedback.text = SaveGame.last_error
	refresh()
