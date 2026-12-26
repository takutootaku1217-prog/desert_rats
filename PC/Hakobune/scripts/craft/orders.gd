extends RefCounted
## The work list holds intentions. Only the existing worker / processor pipeline
## may move or transform ship goods. Replan components on each claim, never on
## display or by enqueueing an unbounded list of dependent recipes.
const Materials = preload("res://scripts/craft/material_plan.gd")
const I := GameData.Item
var game
var sequence: Array = []
var paused_builds := {}
var demand := {}
var hand_work := {} # worker index -> the actual unclaimed row. Materials stay on shelf.
var last_receipt := ""
var receipt_time := -1

func _init(owner) -> void:
	game = owner

static func key_of(id: String) -> String:
	return "smelt" if id == "smelt_batch" else id

static func units(q: Dictionary) -> int:
	return int(q.n) * (3 if q.id == "smelt_batch" else 1)

static func title(key: String) -> String:
	if key.begins_with("build:"): return FacilityDB.name_of(key.trim_prefix("build:"))
	if key == "smelt_batch" or key == "smelt": return "鉄の精錬"
	return str(GameData.recipe_by_id(key).get("name", key))

func notice(message: String) -> void:
	last_receipt = message
	receipt_time = Time.get_ticks_msec()

func actor_index() -> int:
	for i in game.workers.size():
		if game.workers[i].selected: return i
	return 0

func pending() -> Dictionary:
	var table := {}
	for q in game.craft_queue + game.production_orders:
		var k := key_of(q.id)
		table[k] = int(table.get(k, 0)) + units(q)
	for id in game.build_queue:
		var k: String = "build:" + id
		table[k] = int(table.get(k, 0)) + 1
	return table

func keys() -> Array:
	var table := pending()
	var result := []
	for k in sequence:
		if table.has(k) and k not in result: result.append(k)
	for k in table:
		if k not in result: result.append(k)
	return result

func track(key: String) -> void:
	sequence = keys()
	if key not in sequence: sequence.append(key)

func enqueue(id: String, n: int) -> int:
	if game.game_over or n < 1 or n > 999: return 0
	if id == "smelt_batch":
		# Compatibility with legacy shortcuts. New UI always requests ingots.
		id = "smelt"
		n *= 3
	var recipe := GameData.recipe_by_id(id)
	if recipe.is_empty(): return 0
	if not CraftDB.recipe_lock(id,game).is_empty() and not game.workshop_levels.awaiting_grade(id): return 0
	if id == "thorn_creel" and (n != 1 or not game.creel_status().is_empty() or pending().has(id)): return 0
	if recipe.has("upgrade") and (n != 1 or game.workshop_levels.pending(id)): return 0
	n = mini(n, 999 - int(pending().get(id, 0)))
	if n < 1: return 0
	track(id)
	var hand := id in GameData.HAND_RECIPES
	# Iron is counted in ingots. The worker picks a group of one or three at
	# dispatch based on the *current* furnace, available ore and tank.
	if game.processing_handoff != null and id != "smelt" and not recipe.has("upgrade"):
		var start: int = game.production_orders.size()
		game.processing_handoff.enqueue(game.production_orders, recipe, n, "warehouse")
		if hand:
			for i in range(start, game.production_orders.size()):
				game.production_orders[i]["artisan"] = actor_index()
	else:
		var row := {"id":id, "n":n, "batch":n > 1}
		if hand: row["artisan"] = actor_index()
		game.production_orders.append(row)
	return n

func paused(key: String) -> bool:
	if key.begins_with("build:"): return paused_builds.has(key)
	for q in game.production_orders + game.craft_queue:
		if key_of(q.id) == key and not q.get("paused",false): return false
	return true

func manage(key: String, action: String) -> void:
	if action == "first":
		sequence = keys()
		sequence.erase(key)
		sequence.push_front(key)
		# Inputs on the bench still belong to their orders. Reorder the waiting
		# operations together with their materials, never interrupt active work.
		var front := []
		var rest := []
		for r in game.processor.orders:
			if key_of(r.get("component_for",r.id)) == key: front.append(r)
			else: rest.append(r)
		game.processor.orders.assign(front+rest)
	if key.begins_with("build:"):
		if action == "pause": paused_builds[key] = true
		else: paused_builds.erase(key)
		if action == "cancel":
			var id := key.trim_prefix("build:")
			while game.cancel_build(id): pass
	else:
		for id in (["smelt","smelt_batch"] if key == "smelt" else [key]):
			if action == "cancel": game.cancel_manual_craft(id)
			else: ProductionPlan.manage_pending(game, id, action)
	if action in ["cancel","pause"]:
		for index in hand_work.keys():
			if hand_work[index].id == key: hand_work.erase(index)
	if action == "cancel":
		# Children not yet picked up own no materials. Work already underway
		# becomes ordinary stock and remains subject to weight / carriage.
		for w in game.workers:
			if w.ai.state == CharacterAI.State.HAUL_TAKE and w.ai.haul_recipe.get("component_for","") == key:
				w.ai._release_task()
				w.ai._set_state(CharacterAI.State.SEARCH)
		sequence.erase(key)
	refresh_demand()

func _building(id: String) -> Dictionary:
	var d: Dictionary = FacilityDB.def(id)
	var packed := FacilityDB.packed_item_of(id)
	if packed >= 0:
		if AutoCraftGuard.available(game, packed) > 0: return FacilityDB.installation_recipe(id)
		if game.packed_in_transit(packed) > 0 or game.procurement_transit(packed) > 0: return {}
	if not game.has_facility(d.requires): return {}
	if d.has("pack_recipe"):
		var r := GameData.recipe_by_id(d.pack_recipe).duplicate(true)
		r["build_request"] = true
		r["component_for"] = "build:" + id
		return r
	return FacilityDB.recipe_of(id)

func estimate(cost: Dictionary, n := 1, previous := {}) -> RefCounted:
	var plan := Materials.new(game, previous)
	plan.add(cost, n)
	return plan

func shopping_list(all_units: bool) -> Dictionary:
	# One combined dry run also protects raw ingredients of dependent jobs
	# against disposal, automatic refills and sale. In-flight outputs count once.
	var needs := {}
	var seen := {}
	for q in game.production_orders:
		if q.get("paused",false) or q in hand_work.values(): continue
		if seen.has(q.id) and not all_units: continue
		seen[q.id] = true
		var r := GameData.recipe_by_id(q.id)
		for it in r["in"]:
			needs[it] = int(needs.get(it,0)) + int(r["in"][it]) * (int(q.n) if all_units else 1)
	for id in game.build_queue:
		if paused_builds.has("build:" + id): continue
		if seen.has(id) and not all_units: continue
		var count := int(seen.get(id,0)) + 1
		seen[id] = count
		var item := FacilityDB.packed_item_of(id)
		var cost: Dictionary = FacilityDB.def(id).cost
		if item >= 0 and count <= AutoCraftGuard.available(game, item) + game.packed_in_transit(item):
			cost = {item:1}
		for it in cost: needs[it] = int(needs.get(it,0)) + int(cost[it])
	return needs

func reserved(all_units: bool) -> Dictionary:
	var need := shopping_list(all_units)
	if need.is_empty(): return {}
	var plan := estimate(need)
	var held: Dictionary = plan.held.duplicate()
	for it in plan.missing: held[it] = int(held.get(it,0)) + int(plan.missing[it])
	# For a future ingot the ore is protected, not an extra copy of the ingot.
	for it in held: held[it] = maxi(0,int(held[it]) - game.workshop_available(it))
	return held

func refresh_demand() -> void:
	var needs := shopping_list(true)
	if needs.is_empty():
		demand.clear()
		return
	var plan := estimate(needs)
	demand = plan.missing
	# Legacy stock on the workshop shelf travels back via real XFER jobs.
	for it in plan.held:
		var shortfall: int = int(plan.held[it]) - AutoCraftGuard.available(game,it) - game.procurement_transit(it)
		if shortfall > 0: game.request_transfer(it, shortfall, "to_storage")
	# A packed construction item is already an installation order.
	for id in game.build_queue:
		var pack := FacilityDB.packed_item_of(id)
		if pack >= 0 and game.workshop_available(pack) > 0 and AutoCraftGuard.available(game, pack) == 0:
			game.request_transfer(pack, 1, "to_storage")

func _smelt(n: int) -> Dictionary:
	if n >= 3 and game.workshop_levels.level("furnace") >= 2:
		var triple := GameData.recipe_by_id("smelt_batch")
		if ProductionPlan.ready(game,triple): return triple
	return GameData.recipe_by_id("smelt")

func _available_row(key: String) -> Dictionary:
	for q in game.production_orders:
		if key_of(q.id) == key and not q.get("paused",false): return q
	return {}

func _smelt_group(plan, parent: String, protected: Dictionary) -> int:
	var n := int(plan.steps.get("smelt",0))
	if n >= 3 or game.workshop_levels.level("furnace") < 2: return n
	# The receipt book stores one ticket per tool. Look ahead over matching
	# orders only, and never round up or count ore for missing tool handles.
	var r := GameData.recipe_by_id(parent)
	if r.is_empty() or not r["in"].has(I.IRON): return n
	var count := 0
	for row in game.production_orders:
		if row.id == parent and not row.get("paused",false): count += int(row.n)
	if count < 2: return n
	var together := estimate(r["in"],count,protected)
	return n if not together.missing.is_empty() else int(together.steps.get("smelt",n))

func _component(plan, parent: String, protected: Dictionary) -> Dictionary:
	for id in plan.steps:
		var r: Dictionary = _smelt(_smelt_group(plan,parent,protected)) if id == "smelt" else GameData.recipe_by_id(id)
		if not ProductionPlan.ready(game,r): continue
		# An explicitly ordered intermediate can satisfy the parent. Consume
		# that request first rather than making a second copy.
		var q := _available_row(id)
		if not q.is_empty() and not q.has("artisan"):
			return _unit(q)
		var op := r.duplicate(true)
		op.merge({"component_for":parent,"batch":op.n > 1,"manual":true})
		return op
	return {}

func _unit(q: Dictionary) -> Dictionary:
	var r := GameData.recipe_by_id(q.id)
	if q.id == "smelt" and not q.has("handoff_id"):
		r = _smelt(int(q.n))
	if not ProductionPlan.ready(game, r): return {}
	var op := r.duplicate(true)
	op.merge({"manual":true,"player_order":true, "batch":q.batch})
	if q.id == "smelt" and r.id == "smelt_batch": op["grouped_ore"] = true
	if game.processing_handoff != null: game.processing_handoff.copy_binding(q,op)
	return op

func next_work() -> Dictionary:
	# Older saves can contain materials explicitly staged on a workshop shelf.
	for q in game.craft_queue:
		if q.get("paused",false) or q.get("handoff_port","") != "warehouse": continue
		var r := GameData.recipe_by_id(q.id)
		if not game.processor.stock.has_set(r["in"]) or not game.has_facility(GameData.recipe_station(r)): continue
		if game.storage.transform_limit(r,1) <= 0: continue
		var unit := r.duplicate(true)
		unit.merge({"manual":true,"player_order":true,"batch":q.batch,"handoff_workshop":true})
		game.processing_handoff.copy_binding(q,unit)
		return unit
	var protected := {}
	for key in keys():
		if paused(key): continue
		var building: bool = key.begins_with("build:")
		var q := {} if building else _available_row(key)
		if not building and (q.is_empty() or q.has("artisan")): continue
		var r := _building(key.trim_prefix("build:")) if building else GameData.recipe_by_id(q.id)
		if r.is_empty() or not CraftDB.recipe_lock(r.id, game).is_empty(): continue
		var plan := estimate(r["in"], 1, protected)
		# An order missing a raw ingredient does not seize shared inputs from
		# other jobs or start unneeded intermediate work.
		if not plan.missing.is_empty(): continue
		if not plan.steps.is_empty():
			var sub := _component(plan,key,protected)
			if not sub.is_empty(): return sub
		elif plan.incoming.is_empty():
			if building and ProductionPlan.ready(game,r): return r
			if not building:
				var unit := _unit(q)
				if not unit.is_empty(): return unit
		if not plan.incoming.is_empty() or not plan.steps.is_empty():
			for it in plan.held: protected[it] = int(protected.get(it,0)) + int(plan.held[it])
	return {}


func hand_hold(it: int, claimant = null) -> int:
	var count := 0
	for index in hand_work:
		var worker = game.workers[index]
		if worker == claimant or (claimant is Array and worker in claimant): continue
		var row: Dictionary = hand_work[index]
		count += int(GameData.recipe_by_id(row.id)["in"].get(it,0))
	return count

func hand_tick(worker, delta: float) -> bool:
	if game.production_orders.is_empty(): return false
	var index: int = game.workers.find(worker)
	if index < 0 or worker.carrying >= 0 or worker.down: return false
	var row: Dictionary = hand_work.get(index,{})
	if not row.is_empty() and (row not in game.production_orders or row.get("paused",false)):
		hand_work.erase(index)
		row = {}
	if row.is_empty():
		var hired := false
		for pending_row in game.production_orders:
			if pending_row.get("artisan",-1) == index and not pending_row.get("paused",false):
				hired = true
				break
		if not hired: return false
		for key in keys():
			if key not in GameData.HAND_RECIPES: continue
			var r := GameData.recipe_by_id(key)
			if not AutoCraftGuard.allows(game, r) or game.storage.transform_limit(r) <= 0: continue
			for q in game.production_orders:
				if q.id == key and q.get("artisan",-1) == index and not q.get("paused",false):
					row = q
					hand_work[index] = row
					break
			if not row.is_empty(): break
	if row.is_empty(): return false
	var recipe := GameData.recipe_by_id(row.id)
	if not AutoCraftGuard.allows(game, recipe, worker) or game.storage.transform_limit(recipe) <= 0:
		hand_work.erase(index)
		return false
	worker.target = game.storage.access_point() + worker.slot_offset
	if not worker.move_to_target(delta): return true
	worker.pose = "work"
	row["hand_time"] = float(row.get("hand_time", 0.0)) + delta * worker.field_mult(recipe.field)
	if row.hand_time < float(recipe.time): return true
	hand_work.erase(index)
	if not game.storage.take_set(recipe["in"]): return false
	row.erase("hand_time")
	game.claim_order(row.id, row.get("handoff_id",0),false,1,index)
	var book = game.processing_handoff
	if book != null and row.has("handoff_id"):
		book.materials(row, worker.position)
		book.work(row, recipe.time)
		book.finish(row)
		book.pickup([row.handoff_id],worker.position)
	game.storage.store_owned(recipe.out, recipe.n, Inventory.SOURCE_PROCESSING)
	if book != null and row.has("handoff_id"): book.receipt([row.handoff_id])
	game.total_crafted_by_hand += 1
	game.world.record_recipe_completed(recipe)
	notice("%s　%sを手作りしました" % [worker.char_name, recipe.name])
	return true

func snapshot() -> Dictionary:
	return {"sequence":keys(), "paused_builds":paused_builds.duplicate(),
		"grades":game.workshop_levels.levels.duplicate()}

func restore(data: Dictionary) -> void:
	hand_work.clear()
	demand.clear()
	last_receipt = ""
	sequence = data.get("sequence",[]).duplicate()
	paused_builds = data.get("paused_builds",{}).duplicate()
	game.workshop_levels.levels = data.get("grades",{"workbench":0,"furnace":0}).duplicate()

static func valid(data) -> bool:
	if not data is Dictionary: return false
	if data.is_empty(): return true # legacy save
	if not data.get("grades") is Dictionary or data.grades.size() != 2: return false
	for id in ["workbench","furnace"]:
		if not data.grades.get(id) is int or data.grades[id] not in [0,1,2]: return false
	if not data.get("sequence") is Array or not data.get("paused_builds") is Dictionary: return false
	for k in data.sequence:
		if not k is String or (GameData.recipe_by_id(k).is_empty() and not (k.begins_with("build:") and FacilityDB.has(k.trim_prefix("build:")))): return false
	for k in data.paused_builds:
		if not k is String or not k.begins_with("build:") or not FacilityDB.has(k.trim_prefix("build:")) or data.paused_builds[k] != true: return false
	return true
