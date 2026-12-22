class_name TravelHUD
extends CanvasLayer
const Destination = preload("res://ui/voyage/destination.gd")
const TravelLanePresentation = preload("res://scripts/travel_lane_presentation.gd")

## Travel overlay. Explicit hunting buttons forward requests to existing models;
## route, fuel, hull, cargo and crew remain in their existing models.

var game
var deck
var galley
var _workshop_host: Control
var _road_orders
var _card: PanelContainer
var _summary: Label
var _details: Label
var _toggle: Button
var _details_open := false
var _hunt_open := false
var _hunt_toggle: Button
var _hunt_panel: VBoxContainer
var _hunt_status: Label
var _hunt_note: Label
var _hunt_species: OptionButton
var _hunt_request: Button
var _hunt_cancel: Button
var _food_forecast: Label
var _cooking_reason: Label
var _cook: Button
var encounter_panel: VBoxContainer
var encounter_label: Label
var intercept_button: Button
var pass_encounter: Button


func _ready() -> void:
	layer = 18
	_card = PanelContainer.new()
	_card.add_theme_stylebox_override("panel", UIKit.box(Color("142f32f5"), Color("7bad9e"), 2, 8))
	_card.position = Vector2(16, 14)
	_card.custom_minimum_size = Vector2(396, 0)
	add_child(_card)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 4)
	_card.add_child(column)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 8)
	column.add_child(top)
	_summary = UIKit.lbl("", 18, UIKit.C_TEXT)
	_summary.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(_summary)
	_toggle = UIKit.button("詳細", func(): set_details_open(not _details_open))
	_toggle.custom_minimum_size = Vector2(76, 40)
	top.add_child(_toggle)
	if game.get_meta("quarry_winch_trial",false):
		var map_button:=UIKit.button("地図", func(): game.map_ui.open())
		map_button.custom_minimum_size=Vector2(66,40)
		map_button.alignment=HORIZONTAL_ALIGNMENT_CENTER
		top.add_child(map_button)
	_details = UIKit.lbl("", 16, UIKit.C_DIM)
	_details.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_details.custom_minimum_size = Vector2(370, 0)
	column.add_child(_details)
	if game.get_meta("quarry_winch_trial", false):
		_build_encounter_controls(column)
		# RoadWorkshop also owns the current trip's manifest and priority
		# checks. Keep it active behind the new deck without drawing it twice.
		_workshop_host = Control.new()
		_workshop_host.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(_workshop_host)
		galley=preload("res://ui/road_workshop.gd").new()
		galley.setup(game)
		_workshop_host.add_child(galley)
	_build_hunt_controls(column)
	if game.get_meta("quarry_winch_trial",false):
		deck=preload("res://ui/voyage/deck.gd").new()
		add_child(deck)
		deck.setup(self)
		_road_orders = preload("res://ui/voyage/road_orders.gd").new()
		deck.add_child(_road_orders)
		_road_orders.setup(self)
	_refresh()


func _build_encounter_controls(column: VBoxContainer) -> void:
	encounter_panel = VBoxContainer.new()
	encounter_panel.hide()
	column.add_child(encounter_panel)
	encounter_label = UIKit.lbl("", 18, UIKit.GOLD)
	encounter_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	encounter_label.custom_minimum_size.x = 380
	encounter_panel.add_child(encounter_label)
	var actions := HBoxContainer.new()
	encounter_panel.add_child(actions)
	intercept_button = UIKit.button("戦う", func(): game.vehicle_hunt.road_encounter.choose(true))
	pass_encounter = UIKit.button("戦わず通る", func(): game.vehicle_hunt.road_encounter.choose(false))
	actions.add_child(intercept_button)
	actions.add_child(pass_encounter)
	for b in [intercept_button,pass_encounter]:
		b.custom_minimum_size.y=44
		b.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		b.alignment=HORIZONTAL_ALIGNMENT_CENTER
		b.add_theme_font_size_override("font_size",18)


func _show_encounter() -> void:
	var encounter = game.vehicle_hunt.road_encounter
	if encounter == null:
		return
	var state: String = encounter.status()
	encounter_panel.visible = not state.is_empty()
	intercept_button.visible = state == "offered"
	pass_encounter.visible = state == "offered"
	match state:
		"offered":
			encounter_label.text = "サソリを発見！　そのままなら通過。\n戦うと肉が手に入るけれど、舟が傷つくことも。"
		"fighting":
			encounter_label.text = "サソリと戦っています。舟に近づいてきた！"
		"receipt":
			encounter_label.text = "サソリ撃破　" + encounter.receipt_text()
			if int(encounter.received.get(GameData.Item.MEAT,0)) > 0:
				encounter_label.text += "\n生肉は車内で調理できます。「製作」で調理を選択。"


func _build_hunt_controls(column: VBoxContainer) -> void:
	var row := HBoxContainer.new()
	column.add_child(row)
	_hunt_toggle = UIKit.button("車上狩猟", func(): set_hunt_open(not _hunt_open))
	_hunt_toggle.custom_minimum_size = Vector2(142, 40)
	_hunt_toggle.icon = GameData.item_tex(GameData.Item.MEAT)
	_hunt_toggle.expand_icon = true
	_hunt_toggle.add_theme_constant_override("icon_max_width", 22)
	row.add_child(_hunt_toggle)
	_hunt_status = UIKit.lbl("選んだ生き物だけを狙います", 16, UIKit.C_DIM)
	_hunt_status.custom_minimum_size = Vector2(270, 0)
	_hunt_status.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_hunt_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	row.add_child(_hunt_status)
	_hunt_panel = VBoxContainer.new()
	column.add_child(_hunt_panel)
	_hunt_note = UIKit.lbl("選んだ生き物を1体ずつ狙います。", 12, UIKit.C_DIM)
	_hunt_panel.add_child(_hunt_note)
	var choices := HBoxContainer.new()
	_hunt_panel.add_child(choices)
	_hunt_species = OptionButton.new()
	_hunt_species.custom_minimum_size = Vector2(148, 32)
	for species in GameData.CREATURES:
		var index := _hunt_species.item_count
		_hunt_species.add_item(GameData.CREATURES[species]["name"])
		_hunt_species.set_item_metadata(index, species)
		if species == "dodo": _hunt_species.select(index)
	choices.add_child(_hunt_species)
	_hunt_request = UIKit.button("1体依頼", _request_hunt)
	choices.add_child(_hunt_request)
	_hunt_cancel = UIKit.button("取消", _cancel_hunt)
	choices.add_child(_hunt_cancel)
	_food_forecast = UIKit.lbl("", 12, UIKit.C_TEXT)
	_food_forecast.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_food_forecast.custom_minimum_size = Vector2(370, 0)
	_hunt_panel.add_child(_food_forecast)
	_cooking_reason = UIKit.lbl("", 12, UIKit.C_DIM)
	_cooking_reason.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_cooking_reason.custom_minimum_size = Vector2(370, 0)
	_hunt_panel.add_child(_cooking_reason)
	_cook = UIKit.button("料理へ → 作成", _open_cooking)
	_cook.icon = GameData.item_tex(GameData.Item.FOOD)
	_cook.expand_icon = true
	_cook.add_theme_constant_override("icon_max_width", 22)
	_hunt_panel.add_child(_cook)


func _selected_species() -> String:
	return str(_hunt_species.get_item_metadata(_hunt_species.selected))


func _request_hunt() -> void:
	game.request_hunt(_selected_species(), 1)
	_refresh()


func _cancel_hunt() -> void:
	game.cancel_hunt(_selected_species())
	_refresh()


func _open_cooking() -> void:
	if deck != null and deck._aboard():
		deck.dismiss()
	game.craft_ui.open_entry("cook")
	_refresh()


func set_hunt_open(open: bool) -> void:
	if deck != null:
		if open:
			deck.expanded = "hunt"
		elif deck.expanded == "hunt":
			deck.dismiss()
	_hunt_open = open
	_refresh()


func _modal_open() -> bool:
	for owner in [game.policy, game.expedition_ui, game.build_ui, game.room_ui, game.inventory_ui, game.craft_ui, game.vehicle_ui, game.quarry_ui, game.save_ui, game.map_ui, game.town_ui, game.detail, game.crew_alerts]:
		if owner != null and owner._overlay != null and owner._overlay.visible:
			return true
	return false


func is_compact() -> bool:
	return TravelLanePresentation.active(game) and not _details_open and not _hunt_open


func details_open() -> bool:
	return _details_open


func set_details_open(open: bool) -> void:
	_details_open = open
	_refresh()


func _process(_delta: float) -> void:
	_refresh()


func _refresh() -> void:
	if _card == null:
		return
	var active := TravelLanePresentation.active(game)
	var panorama: bool = deck != null and deck._aboard()
	var orders: bool = panorama and active and deck.expanded == "hunt" and not game.has_open_management_panel()
	_card.visible = active and not panorama and not _modal_open() and not game.game_over
	if galley:
		_workshop_host.visible = not panorama
		if orders and not _road_orders.visible:
			galley.timer = 0.0
		_road_orders.visible = orders
		galley.visible = _card.visible or orders
		galley.refresh(active)
	if not active or (panorama and not orders) or game == null or game.base == null:
		return
	if encounter_panel != null and not panorama:
		_show_encounter()
	var destination := String(game.world.destination)
	if destination.is_empty():
		destination = "次の地点"
	elif game.get_meta("quarry_winch_trial", false):
		var id:=Destination.from_game(game)
		destination=Destination.LABELS.get(id,WorldMapDB.name_of(id,game.world.map_profile))
	var threat := TravelLanePresentation.composition(game) == "danger"
	var prefix := "危険！ " if threat else "→ "
	_summary.text = "%s%s   燃料 %d/%d   耐久 %d" % [prefix, destination, int(game.base.fuel), int(GameData.FUEL_CAP), int(game.base.condition(GameData.Part.HULL))]
	if VehicleLoadout.towing(game.base.vehicle_loadout): _summary.text += "   荷台あり"
	_toggle.text = "閉じる" if _details_open else "詳細"
	_hunt_panel.visible = _hunt_open
	_hunt_toggle.text = "狩猟を閉じる" if _hunt_open else "狩りを頼む"
	var controller = game.get("vehicle_hunt")
	if controller != null:
		var state: Dictionary = controller.status()
		_hunt_status.text = str(state.get("text", "依頼した生物だけを狩猟"))
		if _hunt_status.text=="狩猟依頼なし":_hunt_status.text="狩りはお休み中"
		if state.get("stage", "") == "recovering":
			_hunt_status.text += " %d%%" % int(clampf(float(state.get("progress", 0.0)), 0.0, 1.0) * 100.0)
	_hunt_cancel.disabled = game.hunt_request_remaining(_selected_species()) <= 0
	_hunt_request.disabled = game.hunt_request_remaining(_selected_species()) > 0
	var recipe := GameData.recipe_by_id("cook")
	var station := GameData.recipe_station(recipe)
	var meat: int = game.storage.count_of(GameData.Item.MEAT)
	var food: int = game.storage.count_of(GameData.Item.FOOD)
	var meat_per_batch: int = int(recipe.get("in", {}).get(GameData.Item.MEAT, 0))
	var possible_food := floori(float(meat) / float(meat_per_batch)) * int(recipe.get("n", 0)) if meat_per_batch > 0 and recipe.get("out", -1) == GameData.Item.FOOD else 0
	if orders:
		_road_orders.refresh(meat, food, possible_food, station, threat)
		return
	_food_forecast.text = "倉庫: 生肉%d / 食料%d
肉の調理完了で食料 +%d の見込み（回収中・作業場は含まず）" % [meat, food, possible_food]
	_cooking_reason.text = (FacilityDB.name_of(station) + "が必要 → 作成で必要素材を確認") if not game.has_facility(station) else "生肉 → 食料。作成で材料と調理の依頼を確認"

	_details.visible = _details_open
	if _details_open:
		_details.text = "状態: %s  /  積載: %d/%d  /  仲間: %d/%d\n加工・料理・休憩は車内で継続。一般採取は停車後。車上狩猟は明示依頼のみ。" % [TravelLanePresentation.phase_label(game), int(game.storage.current_weight()), int(game.storage.max_weight()), int(game.workers.size()), int(game.workers.size())]
