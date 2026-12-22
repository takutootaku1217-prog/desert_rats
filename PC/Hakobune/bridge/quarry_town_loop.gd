extends RefCounted
## Economy trial. JourneyPlan, TownEconomy and the quarry remain the owners
## of travel, transactions and cargo. This ledger only observes successful actions.
const QUARRY := "c_quarry"
const TOWN := "a_start"
const VIA := "b_forest"
var game
var ledger: Array[Dictionary] = []
var destination := ""
## A recap for this play session, not a new progression currency or save key.
var winch_demonstrated := false
var _recipe_reserve: Dictionary
var _totals := {"sold_stone":0, "delivered_stone":0, "market_income":0, "mission_income":0,
	"food_bought":0, "food_cost":0, "fuel_added":0.0, "fuel_cost":0}

func _init(owner) -> void:
	game = owner
	_recipe_reserve = CraftDB.entry_of("tool_hammer")["in"].duplicate()

func reserve_for(item: int) -> int:
	# These two projects are paid on site. Keep their materials in the hold
	# until the player actually builds them. No extra stock or reservations.
	if item in TownDB.TIDE_SURPLUS and game.get_meta("quarry_winch_trial",false):
		var valley:Dictionary = game.get_meta("jade_valley",{})
		var blade:bool = valley.get("tip",false)
		if item == GameData.Item.PRISM:
			return 0 if blade else 2
		return (0 if blade else 1) + (0 if valley.get("tide",{}).get("board",false) else 3)
	return int(_recipe_reserve.get(item, 0))

# Additional receipts needed to deliver one town order without spending
# the existing tool reserve. Counts no loose, outstanding or carried loads.
func supply_gap(item: int, count: int) -> int:
	var stock:=stock_for_recipe(item)
	return maxi(0,count-int(stock.after_orders))

func stock_for_recipe(item: int, claimant = null) -> Dictionary:
	var goal := reserve_for(item)
	var warehouse_free := AutoCraftGuard.available(game, item, claimant)
	# Selling is permanent. Keep every confirmed batch, even when paused or
	# unrelated to a spare tool. Regular voyage refill uses this same protection.
	# This value already excludes uncommitted ingredients in the workshop.
	var queued := int(ProductionPlan.held_for_orders(game, true).get(item, 0))
	var unallocated := maxi(0, warehouse_free - queued)
	var overlap := 0
	var promised_pick := 0
	if goal > 0 and _recipe_reserve.has(item):
		# Actual warehouse claims have priority. Only an order for the same
		# pick can share this trial's buffer with a pending or collecting order.
		for worker in game.workers:
			var ai = worker.ai
			if ai.state == CharacterAI.State.HAUL_TAKE and ai.haul_recipe.get("id", "") == "tool_hammer" and not ai.haul_recipe.get("handoff_workshop", false):
				overlap += int(ai.haul_recipe.get("in", {}).get(item, 0))
		overlap = mini(overlap, game.storage.count_of(item) - warehouse_free)
		promised_pick = mini(goal, overlap)
		if game.production_orders.any(func(order): return order.id == "tool_hammer"):
			promised_pick = mini(goal, promised_pick + queued)
			# Share at most one pick batch. Other orders and extra batches are
			# covered first, after deducting available workshop inputs.
			var other_queued := maxi(0, queued - goal)
			var queued_for_pick := mini(queued, maxi(0, warehouse_free - other_queued))
			overlap += mini(goal, queued_for_pick)
	var needed := maxi(0, goal - overlap)
	var held := mini(goal, overlap + unallocated)
	# A request can be planned before there is any stock. Keep its signed
	# balance for the trip hint. Unlike 'held', this may include future
	# receipts. A queued or collecting pick covers at most one tool reserve.
	var after_orders := warehouse_free - queued - (goal - promised_pick)
	var sellable := maxi(0, unallocated-needed)
	# 'held' is the tool/site buffer alone. The total protected quantity
	# includes it once, plus other orders and real claims in this warehouse.
	return {"goal":goal, "held":held, "missing":goal-held,
		"sellable":sellable, "protected":game.storage.count_of(item)-sellable, "after_orders":after_orders}

func route_to(target: String) -> Array:
	if game.world.phase != "stopped":
		return []
	return _path_from(game.world.region, target)

func _path_from(origin: String, target: String) -> Array:
	if origin == target:
		return []
	if game.get_meta("quarry_winch_trial", false):
		if target == VIA:
			if origin == NpcFuelFacility.SITE: return [TOWN, VIA]
			return [VIA] if origin in [TOWN, QUARRY] else []
		if target == NpcFuelFacility.SITE:
			# B is a possible turnaround stop. Its direct D shortcut stays closed.
			if origin == VIA: return [TOWN, target]
			return [target] if origin in [TOWN, QUARRY] else []
		if origin == NpcFuelFacility.SITE and target in [TOWN, QUARRY]:
			return [target]
	if target not in [TOWN, QUARRY]:
		return []
	if origin == VIA: return [target]
	return [VIA, target] if origin in [TOWN, QUARRY] else []

func route_cost(target: String) -> Dictionary:
	var world = game.world
	var start: String = world.region
	var distance := 0.0
	for stop in route_to(target):
		var road := WorldMapDB.road_between(start, stop, world.map_profile)
		distance += WorldMapDB.road_length(road, world.map_profile, world.region_state)
		start = stop
	return {"distance":distance, "fuel":distance * GameData.FUEL_PER_PX * game.director.burn_mult() * game.base.vehicle_fuel_mult()}

func departure_fuel_reason(target: String) -> String:
	if not game.get_meta("quarry_winch_trial", false) or target == TOWN:
		return ""
	var origin: String = game.world.region
	if origin != TOWN and origin != NpcFuelFacility.SITE and target != NpcFuelFacility.SITE:
		return ""
	var required: float = route_cost(target).fuel
	var shortage: float = required - game.base.fuel
	if shortage <= 0.000001:
		return ""
	var advice := "街の整備ヤードで給油してください。"
	if origin == NpcFuelFacility.SITE:
		advice = "復旧済みなら当地で給油できます。Aの街にも戻れます。"
	elif origin != TOWN:
		advice = "Aの街に戻って給油できます。"
	return "出発燃料が %.2f 不足（片道 %.2f ／ タンク %.2f）。%s予備燃料 %d個。" % [maxf(0.01, shortage), required, game.base.fuel, advice, game.storage.count_of(GameData.Item.FUEL)]

func depart(to := "") -> Dictionary:
	var world = game.world
	var allowed_stop: bool = world.region in [QUARRY, TOWN] or (game.get_meta("quarry_winch_trial", false) and world.region in [VIA, NpcFuelFacility.SITE])
	if game.game_over or not allowed_stop or is_instance_valid(game.mine_arrival_gate.field):
		return {"ok":false, "reason":"仲間と荷物の帰還を確定し、停車中に地図で行き先を選んでください"}
	if game.target_speed <= 0.0:
		return {"ok":false, "reason":"手動停車中です。走行速度を戻してください"}
	var target: String = to if not to.is_empty() else (QUARRY if world.region == TOWN else TOWN)
	var path := route_to(target)
	if path.is_empty():
		return {"ok":false, "reason":"停車してから地図で現在地と異なる行き先を選んでください"}
	var fuel_reason := departure_fuel_reason(target)
	if not fuel_reason.is_empty():
		return {"ok":false, "reason":fuel_reason}
	destination = target
	game.journey.confirm_each = false
	if not game.journey.plan(path):
		destination = ""
		return {"ok":false, "reason":world.departure_error if not world.departure_error.is_empty() else "街道へ出発できません"}
	if game.has_meta("voyage_watch"):
		game.get_meta("voyage_watch").depart()
	record("depart", {"destination":destination})
	return {"ok":true, "reason":""}

func permits_leg(origin: String, next: String) -> bool:
	var path := _path_from(origin, destination)
	return not path.is_empty() and path.front() == next

func observe_arrival() -> void:
	if destination.is_empty() or game.world.phase != "stopped": return
	if game.world.region == destination:
		destination = ""
		if game.has_meta("voyage_watch"):
			game.get_meta("voyage_watch").arrive()
		record("arrive")
	elif game.get_meta("quarry_winch_trial", false) and game.journey.remaining.is_empty():
		# A manual turnaround ends at the current road's origin. Future map
		# choices must not inherit the canceled expedition's destination.
		destination = ""
		if game.has_meta("voyage_watch"):
			game.get_meta("voyage_watch").arrive(true)
	elif not game.journey.remaining.is_empty() and permits_leg(game.world.region, game.journey.remaining[0]):
		# A normal obstacle may pause a through journey at its intermediate
		# node. Resume on the same public road once the existing hold clears.
		game.journey.resume()

func observe_winch_return(work: Dictionary) -> void:
	if work.is_empty() or not work.get("towing",false): return
	if int(work.banked) > 0:
		winch_demonstrated = true

func observe_trade(quote: Dictionary) -> void:
	var item := int(quote.item)
	var units := int(quote.n)
	match str(quote.action):
		"sell":
			_totals.market_income -= int(quote.cost)
			if quote.item == GameData.Item.STONE: _totals.sold_stone += int(quote.n)
		"accept_supply", "claim_supply":
			item = game.town.supply_item
			units = game.town.supply_count
			if quote.action == "claim_supply":
				_totals.mission_income -= int(quote.cost)
				if item == GameData.Item.STONE: _totals.delivered_stone += units
		"buy":
			if quote.item == GameData.Item.FOOD:
				_totals.food_bought += int(quote.n)
				_totals.food_cost += int(quote.cost)
		"fuel_cash", "fuel_item":
			_totals.fuel_added += float(quote.amount)
			_totals.fuel_cost += int(quote.cost)
	record(str(quote.action), {"item":item, "units":units, "cost":int(quote.cost), "service_amount":float(quote.amount)})

func snapshot() -> Dictionary:
	var stock = game.storage
	var row := _totals.duplicate()
	var pickaxes: int = stock.count_of(GameData.Item.HAMMER)
	for worker in game.workers:
		if worker.tools.get("mine", -1) == GameData.Item.HAMMER: pickaxes += 1
	row.merge({"site":game.world.region, "phase":game.world.phase, "seconds":game.director.elapsed,
		"credits":game.town.credits, "fuel":game.base.fuel, "food":stock.count_of(GameData.Item.FOOD),
		"fuel_items":stock.count_of(GameData.Item.FUEL), "stone":stock.count_of(GameData.Item.STONE),
		"wood":stock.count_of(GameData.Item.WOOD), "pickaxes":pickaxes, "eaten":game.total_eaten,
		"fuel_spent":game.operations.fuel_spent, "claims":game.town.claimed.supply})
	return row

func record(event: String, detail: Dictionary = {}) -> void:
	var row := snapshot()
	row["event"] = event
	row.merge(detail)
	ledger.append(row)
	print("QUARRY_TOWN ", JSON.stringify(row))
