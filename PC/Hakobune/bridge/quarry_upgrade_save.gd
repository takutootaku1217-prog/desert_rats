extends RefCounted
## Explicit trial slot; the original player saves and departure checkpoints keep their own paths.
const RangeSave := preload("res://scenes/roam/record.gd")
const Valley := preload("res://scenes/valley/visit.gd")
const FactoryBot = preload("res://bridge/quarry_factory_bot.gd")
const Terrace = preload("res://bridge/quarry_terrace.gd")
const Wildlife = preload("res://bridge/quarry_wildlife.gd")
const PATH := "user://quarry-workshop-trial-v1.json"
const LooseStock := preload("res://bridge/quarry_trial_loose_stock.gd")

const WINCH_PATH := "user://quarry-winch-trial-v1.json"

static func slot_for(game) -> String:
	return WINCH_PATH if game != null and game.get_meta("quarry_winch_trial", false) else PATH

static func exists(game = null) -> bool:
	return SaveGame.exists(slot_for(game))

static func save_trial(game) -> Dictionary:
	if not game.get_meta("quarry_upgrade_trial", false) or game.game_over:
		return {"ok":false, "note":"設備強化試験のプレイ中に保存できます。"}
	if is_instance_valid(game.mine_arrival_gate.field) or game.mine_arrival_gate.visible_state() == "entry_wait":
		return {"ok":false, "note":"現地から帰還を確定するか、入場準備を取り消してから保存してください。"}
	var snapshot := SaveGame.capture(game)
	if not SaveGame.validate(snapshot, game):
		return {"ok":false, "note":"保存内容を検証できません。前回の保存が使えます。"}
	var ok := SaveGame._write_validated(game, snapshot, slot_for(game), true)
	return {"ok":ok, "note":"専用スロットに保存しました。" if ok else SaveGame.last_error}

static func load_trial(game) -> Dictionary:
	if not game.get_meta("quarry_upgrade_trial", false):
		return {"ok":false, "note":"設備強化試験で再開できます。"}
	var payload := SaveGame.read(slot_for(game))
	var ok := not payload.is_empty() and SaveGame.apply(game, payload)
	return {"ok":ok, "note":"専用スロットから再開しました。" if ok else SaveGame.last_error}

static func capture_trial(game) -> Dictionary:
	var outbound := []
	for slot in [game.processor, game.processor.second]:
		outbound.append(slot.output_handoffs.duplicate())
	var carried := []
	for worker in game.workers:
		carried.append(worker.carry_handoffs.duplicate())
	var town = game.quarry_town_loop
	var wood = game.quarry_spear_craft
	var workshop := {
		"version":1, "levels":game.quarry_upgrades.levels.duplicate(),
		"handoff":game.processing_handoff.save_data(), "output":outbound, "carried":carried,
		"starter_collected":game.has_meta(LooseStock.SEEDED),
		"mined_ids":game.get_meta(LooseStock.MINED_IDS, {}).duplicate(),
		"town_destination":town.destination, "town_totals":town._totals.duplicate(),
		"wood":{"active":wood.active, "worker":game.workers.find(wood._worker) if is_instance_valid(wood._worker) else -1,
			"source":wood._tree.world_id if is_instance_valid(wood._tree) else "", "saw_load":wood._saw_load,
			"reason":wood.reason, "requested":wood.requested, "delivered":wood.delivered},
		"visit":game.mine_arrival_gate._session_serial,
	}

	if game.get_meta("quarry_armor_trial", false):
		workshop["armor_goal_active"] = game.get_meta("quarry_armor_goal_active", false)
	if game.get_meta("quarry_winch_trial", false):
		if game.has_meta("voyage_watch"):
			workshop["voyage_watch"] = game.get_meta("voyage_watch").save_data()
		if game.has_meta(RangeSave.KEY):
			workshop[RangeSave.KEY] = game.get_meta(RangeSave.KEY).duplicate(true)
		else:
			workshop[RangeSave.ORIGIN] = RangeSave.origin(game)
		if game.has_meta(Valley.KEY):
			workshop[Valley.KEY] = game.get_meta(Valley.KEY).duplicate(true)
		workshop["winch_cache_seeded"] = game.get_meta("quarry_winch_cache_seeded", false)
		if game.has_meta(FactoryBot.SAVE_KEY):
			workshop[FactoryBot.SAVE_KEY] = game.get_meta(FactoryBot.SAVE_KEY)
		if game.has_meta(Terrace.SAVE_KEY):
			workshop[Terrace.SAVE_KEY] = game.get_meta(Terrace.SAVE_KEY).duplicate()
		workshop[Wildlife.SAVE_KEY] = game.get_meta(Wildlife.SAVE_KEY, []).duplicate()
		workshop[Wildlife.Burrower.SAVE_KEY] = game.get_meta(Wildlife.Burrower.SAVE_KEY, {}).duplicate(true)
	return workshop

static func valid_trial(d: Dictionary, game) -> bool:
	var w = d.get("quarry_workshop")
	# An original v3 save may omit these legacy keys. A workshop slot is always
	# created with both, including the empty second output tray.
	if not d.get("production") is Dictionary or not d.production.get("orders") is Array or not d.production.get("refill") is Dictionary: return false
	if not d.get("processor_extra") is Dictionary: return false
	if not w is Dictionary or w.get("version") != 1 or not w.get("levels") is Dictionary: return false
	if w.has("winch_cache_seeded") != bool(game.get_meta("quarry_winch_trial", false)): return false
	if w.has("winch_cache_seeded") and not w.winch_cache_seeded is bool: return false
	if w.has("voyage_watch"):
		if not game.has_meta("voyage_watch") or not game.get_meta("voyage_watch").valid_data(w.voyage_watch):
			return false
	if w.has(RangeSave.ORIGIN):
		if not w.has("winch_cache_seeded") or w.has(RangeSave.KEY): return false
		var origin = w[RangeSave.ORIGIN]
		if not origin is int or origin<20 or origin>9999999: return false
	if w.has(RangeSave.KEY) and (not w.has(Valley.KEY) or not RangeSave.valid(w[RangeSave.KEY])): return false
	if w.has(Valley.KEY) and (not w.has("winch_cache_seeded") or not Valley.valid(w[Valley.KEY])): return false
	if w.has(FactoryBot.SAVE_KEY) and (not w.has("winch_cache_seeded") or not FactoryBot.valid(w[FactoryBot.SAVE_KEY])): return false
	if w.has(Terrace.SAVE_KEY) and (not w.has("winch_cache_seeded") or not Terrace.valid(w[Terrace.SAVE_KEY])): return false
	if w.has(Wildlife.SAVE_KEY) and (not w.has("winch_cache_seeded") or not Wildlife.valid_remaining(w[Wildlife.SAVE_KEY])): return false
	if w.has(Wildlife.Burrower.SAVE_KEY) and (not w.has("winch_cache_seeded") or not Wildlife.valid_burrow_record(w[Wildlife.Burrower.SAVE_KEY])): return false
	if w.has("armor_goal_active") and not w.armor_goal_active is bool: return false
	if w.levels.size() != 2: return false
	for key in ["furnace", "workbench"]:
		if not w.levels.get(key) is int or w.levels[key] not in [0,1]: return false
	if not w.get("handoff") is Dictionary or not game.processing_handoff.valid_data(w.handoff): return false
	if not w.get("output") is Array or w.output.size() != 2 or not w.get("carried") is Array or w.carried.size() != game.workers.size(): return false
	for ids in w.output + w.carried:
		if not ids is Array: return false
		for id in ids:
			if not id is int: return false
	if not w.get("starter_collected") is bool or not w.get("mined_ids") is Dictionary: return false
	for id in w.mined_ids:
		if not id is String or w.mined_ids[id] != true: return false
	var target = w.get("town_destination")
	if target not in ["", "c_quarry", "a_start"] and not (game.get_meta("quarry_winch_trial", false) and target in [NpcFuelFacility.SITE, FactoryBot.SITE]): return false
	if not w.get("town_totals") is Dictionary: return false
	for key in game.quarry_town_loop._totals:
		if typeof(w.town_totals.get(key)) != typeof(game.quarry_town_loop._totals[key]) or w.town_totals[key] < 0: return false
	if w.levels.workbench == 0:
		# The iron pick is an ordinary recipe in the base game. Only this trial gates its orders.
		var pending = d.get("production", {}).get("orders", []) + d.get("main", {}).get("craft_queue", [])
		var main_slot: Dictionary = d.get("processor", {})
		var second: Dictionary = d.get("processor_extra", {})
		pending += main_slot.get("orders", []) + [main_slot.get("current", {}), second.get("current", {})]
		for worker in d.get("crew", []):
			if not worker is Dictionary or not worker.get("ai") is Dictionary: return false
			pending.append(worker.ai.get("haul_recipe", {}))
		for order in pending:
			if order is Dictionary and order.get("id") == "tool_pick": return false
	var wood = w.get("wood")
	if not wood is Dictionary or not wood.get("active") is bool or not wood.get("saw_load") is bool: return false
	var requested = wood.get("requested", 1)
	var delivered = wood.get("delivered", 0)
	if not requested is int or requested < 1 or requested > game.quarry_spear_craft.MAX_WOOD: return false
	if not delivered is int or delivered < 0 or delivered > requested or (wood.active and delivered == requested): return false
	if not wood.get("worker") is int or wood.worker < -1 or wood.worker >= game.workers.size() or not wood.get("source") is String or not wood.get("reason") is String: return false
	if wood.active and (wood.worker < 0 or not d.get("resources", []).any(func(row): return row is Dictionary and row.get("resource",{}).get("world_id") == wood.source)): return false
	return w.get("visit") is int and w.visit >= 0 and game.processing_handoff.valid_bindings(d, w)

static func restore_trial(d: Dictionary, game) -> void:
	var w: Dictionary = d.quarry_workshop
	if game.get_meta("quarry_winch_trial", false):
		game.set_meta("quarry_winch_cache_seeded", w.winch_cache_seeded)
		RangeSave.restore_origin(game,w)
		if w.has(RangeSave.KEY):
			game.set_meta(RangeSave.KEY,w[RangeSave.KEY].duplicate(true))
		elif game.has_meta(RangeSave.KEY):
			game.remove_meta(RangeSave.KEY)
		if w.has(Valley.KEY):
			game.set_meta(Valley.KEY, w[Valley.KEY].duplicate(true))
		elif game.has_meta(Valley.KEY):
			game.remove_meta(Valley.KEY)
		if w.has(FactoryBot.SAVE_KEY):
			game.set_meta(FactoryBot.SAVE_KEY, w[FactoryBot.SAVE_KEY])
		elif game.has_meta(FactoryBot.SAVE_KEY):
			game.remove_meta(FactoryBot.SAVE_KEY)
		if w.has(Terrace.SAVE_KEY):
			game.set_meta(Terrace.SAVE_KEY, w[Terrace.SAVE_KEY].duplicate())
		elif game.has_meta(Terrace.SAVE_KEY):
			game.remove_meta(Terrace.SAVE_KEY)
		game.set_meta(Wildlife.SAVE_KEY, w.get(Wildlife.SAVE_KEY, []).duplicate())
		game.set_meta(Wildlife.Burrower.SAVE_KEY, w.get(Wildlife.Burrower.SAVE_KEY, {}).duplicate(true))
	if game.get_meta("quarry_armor_trial", false):
		game.set_meta("quarry_armor_goal_active", w.get("armor_goal_active", false))
	game.quarry_upgrades.levels = w.levels.duplicate()
	game.processing_handoff.restore_data(w.handoff)
	for i in 2:
		game.processor.lane(i).output_handoffs.assign(w.output[i])
	for i in game.workers.size():
		game.workers[i].carry_handoffs.assign(w.carried[i])
	if w.starter_collected:
		game.set_meta(LooseStock.SEEDED, true)
	elif game.has_meta(LooseStock.SEEDED):
		game.remove_meta(LooseStock.SEEDED)
	game.set_meta(LooseStock.MINED_IDS, w.mined_ids.duplicate())
	game.refill_settings = d.production.refill.duplicate(true)
	game.quarry_town_loop._totals = w.town_totals.duplicate()
	game.quarry_town_loop.destination = w.town_destination
	if game.has_meta("voyage_watch"):
		game.get_meta("voyage_watch").restore_data(w.get("voyage_watch", {}))
	game.quarry_town_loop.ledger.clear()
	game.quarry_town_loop.winch_demonstrated = false
	var wood = game.quarry_spear_craft
	wood.active = w.wood.active
	wood._worker = game.workers[w.wood.worker] if w.wood.worker >= 0 else null
	wood._worker_name = wood._worker.char_name if wood._worker != null else ""
	wood._tree = null
	for tree in game.resources_root.get_children():
		if tree is GatherPoint and tree.world_id == w.wood.source: wood._tree = tree
	wood._saw_load = w.wood.saw_load
	wood.requested = w.wood.get("requested", 1)
	wood.delivered = w.wood.get("delivered", 0)
	wood.reason = w.wood.reason
	if wood.active and not game.storage.inventory.item_added.is_connected(wood._on_receipt):
		game.storage.inventory.item_added.connect(wood._on_receipt)
	game.mine_arrival_gate._session_serial = w.visit
