extends RefCounted
## Finite quarry drops are counted per animal until they enter shared cargo.
const Burrower = preload("res://bridge/quarry_burrower.gd")
const ID := "quarry_wild_horn"
const KIND := "dune_horn"
const SAVE_KEY := "quarry_wild_horn_left"
const ITEMS := [GameData.Item.MEAT, GameData.Item.HIDE]

static func valid_remaining(v) -> bool:
	if not v is Array: return false
	if v.is_empty(): return true
	return v.size() == ITEMS.size() and v.all(func(n): return n is int and n in [0, 1])

static func enter(s, game) -> void:
	var previous: Array = game.get_meta(SAVE_KEY, []).duplicate()
	var pos: Vector2 = s.MINE_PATH_STEP
	var spec: Dictionary = EventDB.ENEMIES[KIND]
	s.outpost_enemies[ID] = {
		"id":ID, "kind":KIND, "name":"砂襟角獣", "lane":"quarry", "hostile":false,
		"home_x":pos.x, "home_y":pos.y, "x":pos.x, "y":pos.y,
		"hp":float(spec.hp) if previous.is_empty() else 0.0, "max_hp":float(spec.hp),
		"attack_left":1.0, "target":"", "engager":"", "dead":not previous.is_empty(),
		"wild_entry":previous, "wild_left":previous.duplicate(),
	}

static func defeated(enemy: Dictionary) -> void:
	enemy["wild_left"] = [1, 1]

static func _human_collecting(s, source: String, item: int) -> bool:
	var order_name := "wild_pickup" if source == ID else "burrower_pickup"
	for order in s.field_orders.orders.values():
		if order.order == order_name and order.target == str(item):
			return true
	return false

static func bot_candidates(s) -> Array:
	var drops := []
	for source in [ID, Burrower.ID]:
		var animal: Dictionary = s.outpost_enemies.get(source, {})
		if not animal.get("dead", false): continue
		var items: Array = ITEMS if source == ID else Burrower.ITEMS
		for slot in items.size():
			var item: int = items[slot]
			if animal.wild_left[slot] > 0 and not _human_collecting(s, source, item):
				drops.append({"source":source, "item":item, "position":Vector2(animal.x, animal.y), "count":animal.wild_left[slot]})
	return drops

static func bot_pick(s, source: String, item: int, actor: Dictionary) -> int:
	if _human_collecting(s, source, item): return 0
	return take_drop(s, source, item, actor)

## The same physical pickup debits the defeated animal and fills empty hands.
static func take_drop(s, source: String, item: int, actor: Dictionary) -> int:
	var animal: Dictionary = s.outpost_enemies.get(source, {})
	if not animal.get("dead", false) or actor.carry_n != 0: return 0
	if s._trial_pickup_room(item) < 1: return 0
	var items: Array = ITEMS if source == ID else Burrower.ITEMS
	var slot := items.find(item)
	if slot < 0 or animal.wild_left[slot] <= 0: return 0
	if not Vector2(actor.x, actor.y).is_equal_approx(Vector2(animal.x, animal.y)): return 0
	animal.wild_left[slot] -= 1
	actor.carry_item = item
	actor.carry_n = 1
	return 1

static func enter_burrower(s, game) -> void:
	Burrower.enter(s, game)
	var enemy: Dictionary = s.outpost_enemies[Burrower.ID]
	var previous: Dictionary = game.get_meta(Burrower.SAVE_KEY, {})
	enemy["burrow_entry"] = previous.duplicate(true)
	if not previous.is_empty():
		enemy["dead"] = true
		enemy["hp"] = 0.0
		enemy["burrow_phase"] = "defeated"
		enemy["wild_left"] = previous.left.duplicate()
		enemy["x"] = previous.x
		enemy["y"] = previous.y

static func valid_burrow_record(record) -> bool:
	if not record is Dictionary: return false
	if record.is_empty(): return true
	if not valid_remaining(record.get("left")) or record.left.is_empty(): return false
	for axis in ["x", "y"]:
		if typeof(record.get(axis)) not in [TYPE_INT, TYPE_FLOAT] or not is_finite(float(record[axis])): return false
	return Burrower.valid_drop_point(Vector2(record.x, record.y))

static func burrow_record(enemy: Dictionary) -> Dictionary:
	if not enemy.dead: return {}
	return {"left":enemy.wild_left.duplicate(), "x":enemy.x, "y":enemy.y}

static func account(s, ledger: Dictionary) -> void:
	for id in [ID, Burrower.ID]:
		var animal: Dictionary = s.outpost_enemies.get(id, {})
		if animal.is_empty() or not animal.dead: continue
		var items: Array = ITEMS if id == ID else Burrower.ITEMS
		var before: Array = animal.wild_entry if id == ID else animal.burrow_entry.get("left", [])
		if before.is_empty(): before = [1, 1]
		for i in items.size():
			s._add_resource_ledger_amount(ledger, items[i], "initial", before[i])
			s._add_resource_ledger_amount(ledger, items[i], "ground", animal.wild_left[i])

static func valid_commit(s, game) -> bool:
	var horn: Dictionary = s.outpost_enemies.get(ID, {})
	if not horn.is_empty() and (horn.wild_entry != game.get_meta(SAVE_KEY, []) or not valid_remaining(horn.wild_left)):
		return false
	var bug: Dictionary = s.outpost_enemies.get(Burrower.ID, {})
	return bug.is_empty() or (bug.burrow_entry == game.get_meta(Burrower.SAVE_KEY, {}) and valid_burrow_record(burrow_record(bug)))

static func commit(s, game) -> void:
	var horn: Dictionary = s.outpost_enemies.get(ID, {})
	if not horn.is_empty() and horn.dead:
		game.set_meta(SAVE_KEY, horn.wild_left.duplicate())
	var bug: Dictionary = s.outpost_enemies.get(Burrower.ID, {})
	if not bug.is_empty() and bug.dead:
		game.set_meta(Burrower.SAVE_KEY, burrow_record(bug))
