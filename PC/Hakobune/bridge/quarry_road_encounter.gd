extends RefCounted
## One optional B–C interception. The enemy's normal WorldTrip row is its identity
## across direction changes, town visits and save/load. There is no reward ticket.
const ROAD := "bc"
const KIND := "scorpion"
var game
var skipped_from := ""
var received := {}
var left := {}

func _init(owner) -> void:
	game = owner

func _road_row() -> Dictionary:
	for row in game.world.locations.get("road:" + ROAD, {}).values():
		if row.get("road_interception", false):
			return row
	return {}

func resolved() -> bool:
	return bool(_road_row().get("spent", false))

func _on_road() -> bool:
	return game.world.phase == "travel" and game.world.road == ROAD and not game.game_over

func _offer_open() -> bool:
	if not _on_road() or skipped_from == game.world.origin or game.scroll_speed <= 0.0:
		return false
	if game.operations.stance in ["recall", "shelter"]:
		return false
	var length: float = game.world.road_length()
	var distance: float = game.world.progress if game.world.direction == 1 else length - game.world.progress
	return distance >= length * 0.06 and distance < length * 0.50

func status() -> String:
	if not _on_road():
		return ""
	var row := _road_row()
	if row.is_empty():
		return "offered" if _offer_open() else ""
	if not row.spent:
		return "fighting"
	if row.data.dead and (not received.is_empty() or not left.is_empty()):
		return "receipt"
	return ""

func choose(fight: bool) -> bool:
	if status() != "offered":
		return false
	if not fight:
		skipped_from = game.world.origin
		return true
	var enemy := Enemy.new()
	enemy.setup_kind(game, KIND)
	enemy.position = Vector2(enemy.hold_x + 130.0, TravelLanePresentation.travel_ground_y())
	game.enemies_root.add_child(enemy)
	game.world.remember(enemy)
	game.world.locations[game.world.key()][enemy.world_id]["road_interception"] = true
	return true

func reset_view() -> void:
	skipped_from = ""
	received.clear()
	left.clear()

func withdraw() -> void:
	var row := _road_row()
	if row.is_empty() or row.spent:
		return
	for enemy in game.enemies_root.get_children():
		if enemy.world_id == row.data.world_id:
			enemy.queue_free()
	row.spent = true

func tick(rig) -> bool:
	if not _on_road():
		reset_view()
		withdraw()
		return false
	var row := _road_row()
	if row.is_empty() or row.spent:
		return false
	for enemy in game.enemies_root.get_children():
		if enemy.dead or enemy.is_queued_for_deletion() or enemy.world_id != row.data.world_id:
			continue
		if game.operations.stance in ["recall", "shelter"]:
			withdraw()
			return false
		if enemy.position.distance_to(rig.mount()) <= rig.RANGE and rig.cooldown <= 0.0:
			rig.fire_at(enemy)
		return true
	return false

func recover_drops(enemy, drops: Array) -> void:
	var row := _road_row()
	if not _on_road() or row.is_empty() or row.data.world_id != enemy.world_id:
		return
	for drop in drops:
		drop.ready.connect(_collect.bind(drop), CONNECT_ONE_SHOT)

func _collect(drop: ResourceNode) -> void:
	if not _on_road() or drop.is_queued_for_deletion():
		return
	if drop.position.distance_to(game.vehicle_hunt.mount()) > game.vehicle_hunt.RANGE or game.storage.free_for(drop.item) == 0:
		left[drop.item] = int(left.get(drop.item, 0)) + 1
		return
	game.world.consume(drop)
	drop.queue_free()
	game.storage.add_item(drop.item, 1, Inventory.SOURCE_ENEMY_DROP)
	received[drop.item] = int(received.get(drop.item, 0)) + 1

func receipt_text() -> String:
	var sections: PackedStringArray = []
	for pair in [["倉庫", received], ["街道に残置", left]]:
		var items: PackedStringArray = []
		for item in pair[1]:
			items.append("%s%d" % [GameData.ITEM_NAMES[item], pair[1][item]])
		if not items.is_empty():
			sections.append("%s　%s" % [pair[0], "・".join(items)])
	return "　".join(sections)
