extends RefCounted
## Read-only. The warehouse, order queues, ground, hands, dock and vehicle
## remain the sole owners of their items. Mining and return have separate controls.
const KIT := "armor_plate_kit"
const ORE := GameData.Item.IRON_ORE
const IRON := GameData.Item.IRON
const HIDE := GameData.Item.HIDE


static func _stock(game, item: int, requested: Dictionary) -> Dictionary:
	var owned: int = game.storage.count_of(item)
	var shelf: int = game.warehouse_discard_available(item)
	var room: int = game.workshop_available(item)
	var demand: int = requested.get(item, 0)
	var shelf_free := maxi(0, shelf - maxi(0, demand - room))
	return {"bank":owned, "free":shelf_free, "reserved":owned - shelf_free,
		"workshop":maxi(0, room - demand), "unfunded":maxi(0, demand - room - shelf)}


## For display only. An order may be accepted before its ore exists.
## Reserved materials, the furnace, its output tray and processed cargo have
## separate owners; only the warehouse receipt increases the usable iron stock.
static func _ordered_smelt(game, requested: Dictionary) -> Dictionary:
	var pending := ProductionPlan.future(game, IRON)
	for worker in game.workers:
		if worker.carrying == IRON and worker.carry_source == Inventory.SOURCE_PROCESSING:
			pending += int(worker.carry_n)
	var orders := []
	var ore_requested := 0
	for order in game.production_orders:
		if order.id not in ["smelt", "smelt_batch"]: continue
		var recipe := GameData.recipe_by_id(order.id)
		orders.append({"runs":int(order.n), "ore":int(recipe["in"][ORE]), "iron":int(recipe.n)})
		ore_requested += int(recipe["in"][ORE]) * int(order.n)
	var other_claims := maxi(0, int(requested.get(ORE, 0)) - ore_requested)
	var available: int = maxi(0, game.warehouse_discard_available(ORE) + game.workshop_available(ORE) - other_claims)
	for order in orders:
		var funded := mini(order.runs, floori(float(available) / int(order.ore)))
		pending += funded * int(order.iron)
		available -= funded * int(order.ore)
	return {"pending":pending, "ordered":not orders.is_empty() or pending > 0}


static func _smelt_wait(s: Dictionary) -> String:
	if s.smelt_pending_iron == 0: return "精錬注文の原料待ち（残り鉄材%d個）" % s.iron_missing
	if s.smelt_remaining_iron > 0:
		return "精錬手配%d個分・残り鉄材%d個" % [s.smelt_for_kit, s.smelt_remaining_iron]
	if not s.fuel_ok or not s.fuel_dispatch_ok: return "鉄材%d個分の原料手配・精錬燃料を確認" % s.smelt_for_kit
	return "精錬・入庫待ち（鉄材%d個）" % s.smelt_for_kit


static func snapshot(game, session = null) -> Dictionary:
	var kit := GameData.recipe_by_id(KIT)
	var smelt := GameData.recipe_by_id("smelt")
	var requested := ProductionPlan.requested_inputs(game, true)
	var ordered_smelt := _ordered_smelt(game, requested)
	# A pending kit is this same objective. Reserve its ingredients once.
	for q in game.production_orders:
		if q.id == KIT:
			for item in kit["in"]:
				requested[item] = maxi(0, int(requested.get(item, 0)) - int(kit["in"][item]))
			break
	var iron := _stock(game, IRON, requested)
	var ore := _stock(game, ORE, requested)
	var hide := _stock(game, HIDE, requested)
	var iron_required := int(kit["in"][IRON])
	var hides_required := int(kit["in"][HIDE])
	var iron_missing := maxi(0, iron_required - int(iron.free) - int(iron.workshop))
	var hide_missing := maxi(0, hides_required - int(hide.free) - int(hide.workshop))
	var smelt_for_kit := mini(iron_missing, maxi(0, int(ordered_smelt.pending) - int(iron.unfunded)))
	var recipe_units := ceili(float(iron_missing + int(iron.unfunded)) / int(smelt.n))
	var ore_need := recipe_units * int(smelt["in"][ORE]) + int(ore.unfunded)
	var num_batches := 0
	var singles := recipe_units
	var batch := GameData.recipe_by_id("smelt_batch")
	var fuel_needed: float = recipe_units * float(smelt.tank_fuel)
	if game.quarry_upgrades != null and game.quarry_upgrades.levels.get("furnace", 0) > 0:
		num_batches = floori(float(iron_missing + int(iron.unfunded)) / int(batch.n))
		singles = ceili(float(iron_missing + int(iron.unfunded) - num_batches * int(batch.n)) / int(smelt.n))
		fuel_needed = num_batches * float(batch.tank_fuel) + singles * float(smelt.tank_fuel)
		ore_need = num_batches * int(batch["in"][ORE]) + singles * int(smelt["in"][ORE]) + int(ore.unfunded)
	var ground := 0
	var hands := 0
	var returning_hands := 0
	var recovery_reason := ""
	var dock := 0
	var cart := 0
	var banked_trip := 0
	var undug := 0
	var fits := 0
	if session != null:
		banked_trip = int(session.commit_summary.get("deposited", {}).get(ORE, 0))
		if session.resources.has(session.trial_source_id) and session.resources[session.trial_source_id].item == ORE:
			undug = int(session.resources[session.trial_source_id].remaining)
		if not session.committed:
			ground = int(session.relay_stock.get(ORE, 0))
			cart = int(session.depot_stock.get(ORE, 0))
			for id in session.actors:
				var actor: Dictionary = session.actors[id]
				if actor.carry_item != ORE: continue
				if session.dock_queue.has(id) or session.dock_busy.has(id) or actor.state in ["dock_wait", "capacity_wait"]:
					dock += int(actor.carry_n)
				else:
					hands += int(actor.carry_n)
					if session.trial_return != null and session.trial_return.hand_return_possible(session, id): returning_hands += int(actor.carry_n)
			if session.haul_bot != null and session.haul_bot.actor.carry_item == ORE:
				var bot = session.haul_bot
				if bot.state == "dock":
					dock += int(bot.actor.carry_n)
				else:
					hands += int(bot.actor.carry_n)
					if not session.all_routes_closed and bot.state != "blocked": returning_hands += int(bot.actor.carry_n)
			# Return loading uses the existing loose-stock order and real free weight.
			var room: int = maxi(0, session.field_capacity_limit_weight - session._field_payload_weight())
			for item in session.relay_stock:
				var weight := maxi(1, CargoDB.size_of(int(item)))
				var units := mini(int(session.relay_stock[item]), floori(float(room) / weight))
				if item == ORE: fits = units
				room -= units * weight
	var to_load := maxi(0, ore_need - int(ore.free) - int(ore.workshop) - cart)
	var to_mine := maxi(0, to_load - dock - hands - ground)
	var enough_fuel: bool = game.base.fuel >= fuel_needed
	# Warehouse-fed smelting also has the existing task-dispatch threshold.
	var staged_singles := mini(singles, floori(float(ore.workshop) / int(smelt["in"][ORE])))
	var staged_batches := mini(num_batches, floori(float(int(ore.workshop) - staged_singles * int(smelt["in"][ORE])) / int(batch["in"][ORE])))
	var warehouse_singles := singles - staged_singles
	var warehouse_batches := num_batches - staged_batches
	var dispatch_min := 0.0
	if warehouse_singles + warehouse_batches > 0:
		var dispatch_burn: float = warehouse_singles * float(smelt.tank_fuel) + warehouse_batches * float(batch.tank_fuel)
		var last_burn: float = batch.tank_fuel if warehouse_batches > 0 else smelt.tank_fuel
		dispatch_min = ProductionPlan.FURNACE_DISPATCH_FUEL + dispatch_burn - last_burn
	var fuel_dispatch_ok: bool = game.base.fuel >= dispatch_min
	var furnace_ready: bool = is_instance_valid(game.processor) and game.has_facility(GameData.recipe_station(smelt))
	var capacity_ok: bool = game.storage.transform_limit(kit) > 0 and (not recipe_units or game.storage.transform_limit(smelt) > 0)
	var bench_ready: bool = game.has_facility(GameData.recipe_station(kit))
	var has_kit: int = game.storage.count_of(kit.out)
	var equipped: bool = game.base.vehicle_loadout.armor == "plate"
	var pending_kit: int = game.processor.pending_of(kit.out)
	for order in game.craft_queue:
		if order.id == KIT: pending_kit += int(order.n)
	var receiving_kit := 0
	for worker in game.workers:
		if worker.carrying == kit.out and worker.carry_source == Inventory.SOURCE_PROCESSING:
			receiving_kit += int(worker.carry_n)
	if ground > 0 and to_load > dock + returning_hands and session.trial_return != null:
		recovery_reason = session.trial_return.collection_reason(session)
	if hands > returning_hands and to_load > dock + returning_hands + fits: recovery_reason = "運搬中の仲間の帰路・救助を確認"
	if session != null and session.all_routes_closed:
		for actor in session.actors.values():
			if Vector2(actor.x, actor.y).distance_to(session.parking_anchor()) > 0.1:
				recovery_reason = "採石路が閉鎖中"
				break
	var has_field_supply := to_load <= dock + returning_hands + fits and recovery_reason.is_empty()
	var safe_goal: bool = game.get_meta("quarry_armor_trial", false)
	return {"enabled":safe_goal, "active":safe_goal and game.get_meta("quarry_armor_goal_active", false),
		"smelt_pending_iron":ordered_smelt.pending, "smelt_ordered":ordered_smelt.ordered,
		"smelt_for_kit":smelt_for_kit, "smelt_remaining_iron":iron_missing - smelt_for_kit,
		"iron_need":iron_required, "iron_bank":iron.bank, "iron_free":iron.free, "iron_reserved":iron.reserved, "iron_workshop":iron.workshop, "iron_missing":iron_missing,
		"ore_need":ore_need, "ore_bank":ore.bank, "ore_free":ore.free, "ore_reserved":ore.reserved, "ore_workshop":ore.workshop,
		"ore_ground":ground, "ore_hands":hands, "ore_dock":dock, "ore_cart":cart, "ore_undug":undug, "ore_fits":fits, "ore_banked_trip":banked_trip,
		"ore_missing":to_mine, "ore_to_mine":to_mine, "ore_to_load":to_load, "secured":to_mine == 0, "loaded":to_load == 0,
		"hide_need":hides_required, "hide_bank":hide.bank, "hide_free":hide.free, "hide_reserved":hide.reserved, "hide_workshop":hide.workshop, "hide_missing":hide_missing,
		"fuel_needed":fuel_needed, "fuel_tank":game.base.fuel, "fuel_ok":enough_fuel, "fuel_dispatch_ok":fuel_dispatch_ok, "fuel_dispatch_min":dispatch_min, "furnace_ready":furnace_ready, "capacity_ok":capacity_ok, "batch_count":num_batches,
		"bench_ready":bench_ready, "kit_bank":has_kit, "kit_processing":pending_kit + receiving_kit, "kit_receiving":receiving_kit, "armor_equipped":equipped,
		"needs_materials":not equipped and pending_kit + receiving_kit == 0 and has_kit == 0,
		"needs_field_ore":ore_need > int(ore.free) + int(ore.workshop),
		"craft_ready":iron_missing == 0 and hide_missing == 0 and bench_ready and capacity_ok,
		"recovery_reason":recovery_reason, "will_craft":has_field_supply and enough_fuel and fuel_dispatch_ok and (not recipe_units or furnace_ready) and hide_missing == 0 and bench_ready and capacity_ok}


static func field_text(s: Dictionary) -> String:
	var title := "目標　鉄板装甲キット"
	if s.armor_equipped: return title + "　装着済み"
	if s.kit_bank > 0: return title + "　倉庫に完成品あり"
	if s.kit_processing > 0: return title + "　キットの製作・入庫待ち"
	var verdict: String
	if s.loaded and s.will_craft:
		verdict = "帰還・精錬後に製作可能" if s.iron_missing > 0 else "帰還後に製作可能"
	elif not s.recovery_reason.is_empty():
		verdict = "帰路を確認"
	elif s.iron_missing > 0 and s.smelt_ordered:
		verdict = _smelt_wait(s)
	elif s.ore_to_mine > 0:
		verdict = "あと鉄鉱石%d個を採掘" % s.ore_to_mine
	elif not s.loaded:
		verdict = "車載待ち　あと%d個" % s.ore_to_load
	else:
		verdict = "製作準備中"
	var ore_line := "鉄鉱石　必要 %d・倉庫 %d（使用可 %d）・車載 %d" % [s.ore_need, s.ore_bank, s.ore_free, s.ore_cart]
	if s.iron_missing > 0 and s.smelt_ordered:
		ore_line = "鉄鉱石　倉庫 %d（使用可 %d）・車載 %d" % [s.ore_bank, s.ore_free, s.ore_cart]
	var lines := PackedStringArray([title + "　" + verdict,
		"使用可／必要　鉄材 %d/%d・皮 %d/%d" % [
			int(s.iron_free) + int(s.iron_workshop), s.iron_need, int(s.hide_free) + int(s.hide_workshop), s.hide_need],
		ore_line,
		"鉱脈残 %d ｜ 足元 %d・手持ち %d・積込待ち %d" % [s.ore_undug, s.ore_ground, s.ore_hands, s.ore_dock]])
	if s.ore_workshop > 0:
		lines.append("加工室に搬入済みの鉄鉱石 %d" % s.ore_workshop)
	var gaps := PackedStringArray()
	if s.hide_missing > 0: gaps.append("皮 %d 個不足" % s.hide_missing)
	if not s.bench_ready: gaps.append("作業台未設置")
	if s.iron_missing > 0 and not s.furnace_ready: gaps.append("加工設備を確認")
	if not s.capacity_ok: gaps.append("加工に必要な空き重量が不足")
	if not s.fuel_ok: gaps.append("精錬燃料 %.0f 必要" % s.fuel_needed)
	elif not s.fuel_dispatch_ok: gaps.append("倉庫から順次精錬する目安：燃料%.0f" % s.fuel_dispatch_min)
	if s.ore_fits < s.ore_ground: gaps.append("空き重量に注意")
	if not s.recovery_reason.is_empty(): gaps.append(s.recovery_reason)
	for gap in gaps: lines.append(gap)
	return "\n".join(lines)


static func brief_text(s: Dictionary) -> String:
	if s.armor_equipped: return "目標　鉄板装甲 装着済み"
	if s.kit_bank > 0: return "目標　鉄板装甲キットは倉庫に完成"
	if s.kit_processing > 0: return "目標　鉄板装甲キットの製作・入庫待ち"
	var brief := "装甲目標　鉄 %d/%d・皮 %d/%d" % [
		int(s.iron_free) + int(s.iron_workshop), s.iron_need, int(s.hide_free) + int(s.hide_workshop), s.hide_need]
	if not s.recovery_reason.is_empty(): return brief + "\n帰路を確認"
	if s.loaded and s.will_craft:
		return brief + ("\n帰還・精錬後に製作可能" if s.iron_missing > 0 else "\n帰還後に製作可能")
	if s.iron_missing > 0 and s.smelt_ordered: return brief + "\n" + _smelt_wait(s)
	if s.ore_to_mine > 0:
		return brief + "\n鉄鉱石は鉄鉱脈へ　あと%d個" % s.ore_to_mine
	if s.iron_missing > 0:
		return brief + "\n拠点の鉱石を精錬（必要燃料 %.0f）" % s.fuel_needed
	return brief
