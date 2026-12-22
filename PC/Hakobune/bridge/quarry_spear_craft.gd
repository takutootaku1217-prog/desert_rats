extends RefCounted
## Reuse the worker's single-unit tree job. Only a physical unloading
## advances this order, including when the crew resumes from a save.
const WOOD := GameData.Item.WOOD
const MAX_WOOD := 4
var game
var active := false
var reason := ""
var _worker
var _tree: GatherPoint
var _worker_name := ""
var _saw_load := false
var requested := 1
var delivered := 0

func _init(owner) -> void:
	game = owner

func _at_quarry() -> bool:
	return game.world.region == "c_quarry" and game.world.phase == "stopped" and game.quarry.state == "road" and not game.game_over and not is_instance_valid(game.mine_arrival_gate.field)

func _live_tree() -> GatherPoint:
	for node in game.resources_root.get_children():
		if node is GatherPoint and node.kind == "tree" and node.item == WOOD and not node.is_queued_for_deletion():
			var row: Dictionary = game.world.locations.get("region:c_quarry", {}).get(node.world_id, {})
			if row.get("type") == "gather" and row.data.kind == "tree": return node
	return null

func _eligible(worker, tree: GatherPoint) -> bool:
	return not worker.away and not worker.down and worker.hp > FieldOperations.RETREAT_HP and worker.carrying < 0 and not worker.ai.return_request and not worker.ai.low_hp_retreat and not worker.ai.manual_attack and worker.ai.state in [CharacterAI.State.IDLE, CharacterAI.State.SEARCH] and game.operations.rescue_case_for(worker).is_empty() and game.operations.rescue_carrier_phase(worker).is_empty() and game.operations.can_depart(worker, tree.position)

func request_wood(count := 1) -> Dictionary:
	if active: return {"ok":true,"reason":reason}
	if count < 1 or count > MAX_WOOD: return _decline("枯れ木への依頼は1〜%d個です" % MAX_WOOD)
	if not _at_quarry(): return _decline("採石場の横視点に帰還してから採取できます")
	if game.get("quarry_upgrades") == null and game.procurement_available(WOOD) >= int(GameData.recipe_by_id("simple_spear")["in"][WOOD]):
		return _decline("柄に使える木材をすでに確保しています")
	if game.procurement_transit(WOOD) > 0:
		return _decline("木材を運搬中です。倉庫への搬入をお待ちください")
	var tree := _live_tree()
	if tree == null or not tree.available() or is_instance_valid(tree.claimed_by):
		return _decline("採取できる枯れ木がありません")
	if game.gather_weight(WOOD) <= 0.0 or not game.has_room_for(tree, game.gather_room()):
		return _decline("木材の回収方針と積載の空きを確認してください")
	for i in range(game.workers.size()-1, -1, -1):
		var worker = game.workers[i]
		if not _eligible(worker, tree): continue
		_worker = worker
		_worker_name = worker.char_name
		_tree = tree
		_saw_load = false
		requested = count
		delivered = 0
		active = true
		reason = "%sが枯れ木から木材を最大%d個運びます" % [_worker_name, requested]
		if not game.storage.inventory.item_added.is_connected(_on_receipt):
			game.storage.inventory.item_added.connect(_on_receipt)
		print("SMITH_WOOD_START ", JSON.stringify(wood_status()))
		return {"ok":true,"reason":reason}
	return _decline("安全に採取できる手の空いた仲間がいません")

func _decline(message: String) -> Dictionary:
	reason = message
	return {"ok":false,"reason":message}

func target_for(worker) -> GatherPoint:
	return _tree if active and worker == _worker and is_instance_valid(_tree) else null

func cannot_start() -> void:
	active = false
	reason = "枯れ木を採取できません。木材の回収方針・積載枠・枯れ木の残量を確認してください"

func cancel_wood(message := "木材の採取を中止しました。手荷物は通常どおり運びます") -> Dictionary:
	if not active: return _decline("採取中の木材はありません")
	active = false
	reason = message
	if is_instance_valid(_worker) and is_instance_valid(_tree) and _worker.ai.res == _tree:
		_worker.ai.request_return()
	return {"ok":true,"reason":reason}

func observe() -> void:
	if not active: return
	if not _at_quarry() or not is_instance_valid(_worker) or _worker.down or _worker.away or _worker.ai.return_request or _worker.ai.low_hp_retreat or _worker.hp <= FieldOperations.RETREAT_HP or game.operations.stance == "recall" or not is_instance_valid(_tree):
		cancel_wood("採取を終了しました。帰還と手荷物の搬入を優先します")
	elif _worker.carrying == WOOD:
		_saw_load = true
	elif _worker.ai.manual_attack or _worker.ai.state not in [CharacterAI.State.IDLE, CharacterAI.State.SEARCH, CharacterAI.State.NOTICE, CharacterAI.State.MOVE_TO_RESOURCE, CharacterAI.State.GATHER, CharacterAI.State.MOVE_TO_STORAGE, CharacterAI.State.STORE]:
		cancel_wood("採取を終了しました。担当者は別の行動中です")

func _on_receipt(item: int, amount: int, source: String) -> void:
	if not active or not _saw_load or item != WOOD or amount < 1 or source != Inventory.SOURCE_ENVIRONMENT: return
	# unload_owned clears this worker's hands immediately before crediting stock.
	if _worker.carrying >= 0 or _worker.ai.state != CharacterAI.State.STORE: return
	_saw_load = false
	delivered += amount
	active = delivered < requested
	reason = "%sが枯れ木から採った木材%d個を倉庫に入れました" % [_worker_name, delivered]
	if active:
		if not _tree.available():
			active = false
			reason += "。枯れ木を採りきりました"
		elif game.gather_weight(WOOD) <= 0.0 or not game.has_room_for(_tree, game.gather_room()):
			active = false
			reason += "。回収方針または積載の空きにより終了します"
	print("SMITH_WOOD_RECEIPT ", JSON.stringify(wood_status()))

func wood_status() -> Dictionary:
	var tree := _live_tree() if game.resources_root != null else null
	var held := int(_worker.carry_n) if is_instance_valid(_worker) and _worker.carrying == WOOD else 0
	return {"active":active, "reason":reason, "stock":game.storage.count_of(WOOD) if game.storage != null else 0,
		"held":held, "requested":requested, "delivered":delivered, "worker":_worker_name, "source_id":tree.world_id if tree != null else "",
		"source_remaining":tree.remaining if tree != null else 0}
