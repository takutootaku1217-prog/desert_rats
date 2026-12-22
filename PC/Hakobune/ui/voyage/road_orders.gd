extends Panel
## 走行中の依頼。獲物の選択は共通の選択欄に、加工は既存の舟の加工場に戻す。
const B = preload("res://ui/voyage/brass.gd")
const Levels = preload("res://ui/voyage/levels.gd")
const Workshop = preload("res://ui/road_workshop.gd")
const NORMAL_HEIGHT := 454
const FULL_HEIGHT := 528

var _hud
var _game
var _workshop
var _title: Label
var _details: Button
var _animals: Array[Button] = []
var _badges: Array[Label] = []
var _species: Label
var _drops: Label
var _state: Label
var _request: Button
var _cancel: Button
var _stock: Label
var _forecast: Label
var _materials: Label
var _progress: Label
var _hint: Label
var _smelt: Button
var _repair: Button
var _cabin: Button
var _extra: Control
var _journey: Label
var _conditions: Label


class Portrait extends Control:
	var game
	var species: String

	func _draw() -> void:
		var body: Vector2 = GameData.CREATURES[species]["size"] * GameData.PX
		var fit := minf(size.x / body.x, size.y / body.y)
		GameData.draw_creature(self, species, 8, Vector2(size.x * .5, size.y), 1, false, fit)


func setup(hud) -> void:
	_hud = hud
	_game = hud.game
	_workshop = hud.galley
	name = "RoadOrders"
	position = Vector2(764, 96)
	size = Vector2(499, NORMAL_HEIGHT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	B.card(self)
	_title = _label(16, 10, 130, 44, 21, B.GOLD)
	_title.text = "狩り・精錬"
	_details = B.button("詳細", "guide", _toggle_details, "plain", 17)
	B.put(self, _details, Rect2(151, 10, 98, 44))
	B.put(self, B.button("地図", "map", _map, "plain", 17), Rect2(257, 10, 96, 44))
	var close := B.button("閉じる", "back", hud.set_hunt_open.bind(false), "plain", 17)
	close.tooltip_text = "閉じる（Esc）"
	B.put(self, close, Rect2(361, 10, 122, 44))
	_build_animals()
	_request = B.button("1体を依頼", "request", hud._request_hunt, "gold")
	_cancel = B.button("取り消す", "back", hud._cancel_hunt, "plain")
	var cook := B.button("料理へ", "", hud._open_cooking)
	cook.icon = GameData.item_tex(GameData.Item.FOOD)
	cook.expand_icon = true
	cook.add_theme_constant_override("icon_max_width", 26)
	cook.tooltip_text = "製作で調理の材料を確認し、料理を頼めます"
	B.put(self, _request, Rect2(16, 187, 150, 44))
	B.put(self, _cancel, Rect2(175, 187, 149, 44))
	B.put(self, cook, Rect2(333, 187, 150, 44))
	_stock = _label(16, 238, 467, 28, 18)
	_forecast = _label(16, 265, 467, 27, 17, B.MUTED)
	_build_workshop()
	_build_details()
	hide()


func _label(x: int, y: int, w: int, h: int, px: int, tint := B.IVORY) -> Label:
	var label := B.text("", px, tint)
	label.clip_text = true
	B.put(self, label, Rect2(x, y, w, h))
	return label


func _rule(parent: Control, y: int) -> void:
	var line := ColorRect.new()
	line.color = Color("527475")
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	B.put(parent, line, Rect2(16, y, 467, 1))


func _build_animals() -> void:
	var picker: OptionButton = _hud._hunt_species
	for i in picker.item_count:
		var species := str(picker.get_item_metadata(i))
		var button := B.button("", "", _select.bind(i), "plain")
		button.tooltip_text = picker.get_item_text(i) + "を選ぶ"
		B.put(self, button, Rect2(16 + i * 79, 65, 71, 54))
		var portrait := Portrait.new()
		portrait.game = _game
		portrait.species = species
		portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
		portrait.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		B.put(button, portrait, Rect2(6, 5, 59, 42))
		var badge := B.text("", 16, B.MINT)
		badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		B.put(button, badge, Rect2(24, 0, 41, 23))
		_animals.append(button)
		_badges.append(badge)
	_species = _label(16, 123, 117, 31, 20, B.GOLD)
	_drops = _label(139, 123, 344, 31, 18)
	_drops.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_state = _label(16, 154, 467, 28, 17, B.MINT)


func _build_workshop() -> void:
	_rule(self, 298)
	_materials = _label(16, 303, 467, 29, 17, B.GOLD)
	_progress = _label(16, 332, 467, 27, 17, B.MINT)
	_smelt = B.button("", "work", _prioritize.bind(Workshop.SMELT), "sea", 17)
	_repair = B.button("", "fix", _prioritize.bind(Workshop.PATCH), "sea", 17)
	_workshop.watch_order(_smelt, Workshop.SMELT)
	_workshop.watch_order(_repair, Workshop.PATCH)
	_cabin = B.button("", "inside", _view, "plain", 17)
	B.put(self, _smelt, Rect2(16, 366, 147, 44))
	B.put(self, _repair, Rect2(171, 366, 174, 44))
	B.put(self, _cabin, Rect2(353, 366, 130, 44))
	_hint = _label(16, 417, 467, 28, 17, B.MUTED)


func _build_details() -> void:
	_extra = Control.new()
	B.put(self, _extra, Rect2(0, 447, 499, 80))
	_rule(_extra, 0)
	_journey = B.text("", 16, B.GOLD)
	_conditions = B.text("", 16)
	B.put(_extra, _journey, Rect2(16, 3, 467, 24))
	B.put(_extra, _conditions, Rect2(16, 27, 467, 24))
	B.put(_extra, B.text("加工・料理・休憩は走行中も継続。採取は停車後です。", 16, B.MUTED), Rect2(16, 51, 467, 24))
	_extra.hide()


func _toggle_details() -> void:
	_hud.set_details_open(not _hud.details_open())


func _map() -> void:
	_hud.set_hunt_open(false)
	_game.map_ui.open()


func _view() -> void:
	_workshop.toggle()
	_hud.set_hunt_open(false)


func _select(index: int) -> void:
	_hud._hunt_species.select(index)
	_hud._refresh()


func _prioritize(recipe: String) -> void:
	_workshop.prioritize(recipe, _smelt if recipe == Workshop.SMELT else _repair)
	_hud._refresh()


func _refresh_hunt(threat: bool) -> void:
	var picker: OptionButton = _hud._hunt_species
	for i in _animals.size():
		var count: int = _game.hunt_request_remaining(picker.get_item_metadata(i))
		_badges[i].text = "×%d" % count if count > 0 else ""
		B.dress(_animals[i], "", "gold" if i == picker.selected else "plain")
	var chosen: String = _hud._selected_species()
	var remaining: int = _game.hunt_request_remaining(chosen)
	_species.text = picker.get_item_text(picker.selected)
	_drops.text = GameData.drops_text(chosen, _game)
	_state.text = _hud._hunt_status.text
	if _state.text == "狩りはお休み中":
		_state.text += "　絵を押して獲物を選べます"
	if threat:
		_state.text = "危険！ " + _state.text
	_state.add_theme_color_override("font_color", B.ALERT if threat else B.MINT)
	_request.text = "依頼中 %d体" % remaining if remaining > 0 else "1体を依頼"
	_request.disabled = _hud._hunt_request.disabled
	_cancel.disabled = _hud._hunt_cancel.disabled
	_request.tooltip_text = "%sを1体だけ狙います" % _species.text
	_cancel.tooltip_text = "%sの依頼を取り消します" % _species.text


func _refresh_workshop() -> void:
	# Use the helper's receipt totals, pending state and reservation-aware
	# availability. An item in transit has not yet reached the hold.
	_materials.text = _workshop.header.text
	_progress.text = _workshop.status.text
	_hint.text = _workshop.provision.text if _workshop.provision.visible else ""
	for pair in [[_smelt, _workshop.smelt], [_repair, _workshop.repair]]:
		var button: Button = pair[0]
		var source: Button = pair[1]
		button.text = source.text
		button.tooltip_text = source.tooltip_text
		button.disabled = source.disabled
	B.dress(_smelt, "work", "gold" if _workshop.smelt.get_meta("guide_highlight", false) else "sea", 17)
	_cabin.text = "外を見る" if _game.base_view.cabin else "舟の中"
	B.dress(_cabin, "outside" if _game.base_view.cabin else "inside", "plain", 17)


func refresh(meat: int, food: int, possible_food: int, station: String, threat: bool) -> void:
	_refresh_hunt(threat)
	_stock.text = "倉庫　生肉 %d 個　食料 %d 食" % [meat, food]
	if not _game.has_facility(station):
		_stock.text += "　%sが必要" % FacilityDB.name_of(station)
	_forecast.text = "調理で食料 +%d 食の見込み（回収中・作業場を除く）" % possible_food
	_refresh_workshop()
	_extra.visible = _hud.details_open()
	size.y = FULL_HEIGHT if _extra.visible else NORMAL_HEIGHT
	_details.text = "戻る" if _extra.visible else "詳細"
	if not _extra.visible:
		return
	var crew: int = _game.workers.size()
	var load_now := int(_game.storage.current_weight())
	var capacity := int(_game.storage.max_weight())
	var phase := TravelLanePresentation.phase_label(_game)
	if _game.world.phase == "travel" and _game.target_speed <= 0:
		phase = "停車中"
	_journey.text = "%s　仲間 %d/%d　積載 %d/%d" % [phase, crew, crew, load_now, capacity]
	if VehicleLoadout.towing(_game.base.vehicle_loadout):
		_journey.text += "　荷台あり"
	var hull := Levels.short(_game.base.condition(GameData.Part.HULL))
	var fuel := Levels.short(_game.base.fuel)
	_conditions.text = "燃料 %s/%d　耐久 %s/100　狩りは依頼した種類だけ" % [fuel, int(GameData.FUEL_CAP), hull]
