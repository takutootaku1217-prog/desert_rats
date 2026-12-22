extends RefCounted
## Loose material at this trial rock already exists in the horizontal C world.
## The field takes a read-only opening count and settles physical nodes on return.
const WinchRecovery = preload("res://bridge/quarry_winch_recovery.gd")
const SEEDED := "quarry_trial_first_tool_supplied"
const MINED_IDS := "quarry_trial_mined_stone_ids"
var initial := {}
var pebbles := 0
var nodes := {}
var position := Vector2.ZERO

static func has_pick(tool: int) -> bool:
	return GatherDB.slot_of_tool(tool) == "mine" and GatherDB.tier_of(tool) >= 2

func _owns_pick(game) -> bool:
	for worker in game.workers:
		if has_pick(int(worker.tools.get("mine", -1))): return true
	for item in GatherDB.TOOLS:
		if has_pick(item) and game.storage.count_of(item) + game.workshop_count(item) > 0: return true
	return false

func _spawn(game, item: int) -> ResourceNode:
	var node := ResourceNode.new()
	node.game = game
	node.item = item
	node.position = position
	game.resources_root.add_child(node)
	game.world.remember(node)
	return node

func _track(node: ResourceNode, mined: bool) -> void:
	nodes[node.world_id] = {"item":node.item, "mined":mined}
	initial[node.item] = int(initial.get(node.item, 0)) + 1
	if node.item == GameData.Item.STONE and not mined:
		pebbles += 1

func enter(game, rock_position: Vector2, source_item := GameData.Item.STONE) -> void:
	position = rock_position
	var mined_ids: Dictionary = game.get_meta(MINED_IDS, {})
	for node in game.resources_root.get_children():
		if node is GatherPoint or not node is ResourceNode or node.is_queued_for_deletion(): continue
		if node.claimed_by != null: continue
		if source_item == GameData.Item.IRON_ORE:
			if node.item != source_item: continue
		elif node.item not in [GameData.Item.STONE, GameData.Item.WOOD]: continue
		if node.position.is_equal_approx(position):
			_track(node, mined_ids.has(node.world_id))
	if source_item == GameData.Item.IRON_ORE and game.get_meta("quarry_winch_trial", false) and not game.get_meta(WinchRecovery.SEEDED, false):
		game.set_meta(WinchRecovery.SEEDED, true)
		for unit in WinchRecovery.CACHE_COUNT:
			_track(_spawn(game, source_item), false)
	# Only the original outcrop supplies loose starter pebbles and wood.
	if source_item != GameData.Item.STONE or game.has_meta(SEEDED): return
	game.set_meta(SEEDED, true)
	if game.get_meta("quarry_return_checkpoint", false) or _owns_pick(game): return
	var recipe := CraftDB.entry_of("tool_hammer")
	for item in recipe["in"]:
		var shortage := maxi(0, int(recipe["in"][item]) - int(game.procurement_available(item)) - int(game.procurement_transit(item)) - int(initial.get(item, 0)))
		for unit in shortage:
			_track(_spawn(game, item), false)

func current(game) -> bool:
	var remaining := nodes.duplicate()
	for node in game.resources_root.get_children():
		if not node is ResourceNode or not remaining.has(node.world_id): continue
		if node.is_queued_for_deletion() or node.claimed_by != null or node.item != nodes[node.world_id].item or not node.position.is_equal_approx(position):
			return false
		remaining.erase(node.world_id)
	return remaining.is_empty()

func pebbles_left(picked_stone: int) -> int:
	return maxi(0, pebbles - picked_stone)

func settle(game, stock: Dictionary, picked_stone: int) -> void:
	var mined_ids: Dictionary = game.get_meta(MINED_IDS, {})
	var keep_pebbles := pebbles_left(picked_stone)
	var keep_mined := int(stock.get(GameData.Item.STONE, 0)) - keep_pebbles
	var keep_wood := int(stock.get(GameData.Item.WOOD, 0))
	var keep_ore := int(stock.get(GameData.Item.IRON_ORE, 0))
	for node in game.resources_root.get_children():
		if not node is ResourceNode or not nodes.has(node.world_id): continue
		if node.item == GameData.Item.IRON_ORE and keep_ore > 0:
			keep_ore -= 1
			continue
		if node.item == GameData.Item.WOOD and keep_wood > 0:
			keep_wood -= 1
			continue
		if node.item == GameData.Item.STONE:
			if nodes[node.world_id].mined and keep_mined > 0:
				keep_mined -= 1
				continue
			if not nodes[node.world_id].mined and keep_pebbles > 0:
				keep_pebbles -= 1
				continue
		game.world.remember(node, true)
		mined_ids.erase(node.world_id)
		game.resources_root.remove_child(node)
		node.queue_free()
	for unit in keep_ore:
		_spawn(game, GameData.Item.IRON_ORE)
	for unit in keep_mined:
		var node := _spawn(game, GameData.Item.STONE)
		mined_ids[node.world_id] = true
	game.set_meta(MINED_IDS, mined_ids)
