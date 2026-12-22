extends RefCounted
## One animal in the short ore-hauling lane. This owns movement only between
## its nest and the two ends of that lane; combat and receipts stay with C.
const Routes = preload("res://bridge/c_quarry_mine_rescue_routes.gd")
const ID := "quarry_burrower"
const BOT_ID := "haul_bot"
const KIND := "sand_burrower"
const SAVE_KEY := "quarry_burrower_left"
const ITEMS := [GameData.Item.MEAT, GameData.Item.CARAPACE]
const NEST := Routes.BURROW_NEST
const SENSE_RADIUS := 34.0
const LEASH := 106.0
const WARNING_SECONDS := 3.0
const EMERGE_SECONDS := 1.75
const CHASE_SECONDS := 3.25
const RUN_SPEED := 86.0
const HIT_DISTANCE := 34.0
const HP := 16.0

static func enter(s, _game) -> void:
	s.outpost_enemies[ID] = {
		"id": ID, "kind": KIND, "name": "砂掘りトゲムシ", "lane": "quarry", "hostile": false,
		"home_x": NEST.x, "home_y": NEST.y, "x": NEST.x, "y": NEST.y,
		"hp": HP, "max_hp": HP, "dead": false, "target": "", "engager": "", "attack_left": 1.0,
		"burrow_phase": "hidden", "phase_time": 0.0, "burrow_carrier": "", "last_carrier": "",
		"lane_offset": 0.0, "facing": 1, "wild_left": [],
	}

static func _point(row: Dictionary) -> Vector2:
	return Vector2(row.x, row.y)

## Signed distance along the two connected edges. Keeping movement on the
## actual edges lets an unequipped porter walk to the exact drop position.
static func _lane_offset(point: Vector2) -> float:
	var baseward := Geometry2D.get_closest_point_to_segment(point, NEST, RecoveryRouteConnectionSession.BASE)
	var gateward := Geometry2D.get_closest_point_to_segment(point, NEST, RecoveryRouteConnectionSession.GATE)
	if point.distance_squared_to(baseward) < point.distance_squared_to(gateward):
		return -NEST.distance_to(baseward)
	return NEST.distance_to(gateward)

static func _lane_point(offset: float) -> Vector2:
	var end := RecoveryRouteConnectionSession.BASE if offset < 0.0 else RecoveryRouteConnectionSession.GATE
	return NEST.move_toward(end, absf(offset))

static func valid_drop_point(point: Vector2) -> bool:
	if not point.is_finite() or point.distance_to(NEST) > LEASH + Routes.MEMBERSHIP_TOLERANCE: return false
	return point.distance_to(_lane_point(_lane_offset(point))) <= Routes.MEMBERSHIP_TOLERANCE

static func _available(s, id: String) -> bool:
	return s.phase == "local" and s.burrower_shortcut and not s.all_routes_closed and s._outpost_actor_exposed(id) and not s.field_orders.latched(id) and not s.rescue_approach.owns(id)

static func _carrier_position(s, id: String) -> Vector2:
	if id == BOT_ID: return s.haul_bot_status().position
	return _point(s.actors[id])

static func _laden(s, id: String) -> bool:
	if id == BOT_ID:
		var bot: Dictionary = s.haul_bot_status()
		return not bot.is_empty() and bot.held > 0 and bot.carry_item == GameData.Item.IRON_ORE
	if not _available(s, id): return false
	var actor: Dictionary = s.actors[id]
	return actor.carry_item == GameData.Item.IRON_ORE and actor.carry_n > 0

static func _at_nest(s, id: String) -> bool:
	if not _laden(s, id): return false
	if id == BOT_ID and (s.phase != "local" or not s.burrower_shortcut or s.all_routes_closed):
		return false
	var point := _carrier_position(s, id)
	return point.distance_to(NEST) <= SENSE_RADIUS and point.distance_to(_lane_point(_lane_offset(point))) <= Routes.MEMBERSHIP_TOLERANCE

static func holds_carrier(s, id: String) -> bool:
	var enemy: Dictionary = s.outpost_enemies.get(ID, {})
	if enemy.get("burrow_carrier", "") != id or not _laden(s, id): return false
	# Switching the bot off releases its movement lock. Range and carried ore,
	# not the switch, still decide whether a surfaced animal can hit it.
	if id == BOT_ID and not s.haul_bot_status().enabled: return false
	# Time to withdraw while the sand rises, then a short emergence before
	# the carrier proceeds. A retreat or a route change always releases it.
	return enemy.burrow_phase == "warning" or (enemy.burrow_phase == "chase" and enemy.phase_time < EMERGE_SECONDS)

static func _phase(s, enemy: Dictionary, next_phase: String) -> void:
	enemy.burrow_phase = next_phase
	enemy.phase_time = 0.0
	enemy.hostile = next_phase == "chase"
	if not enemy.hostile: enemy.target = ""
	print("C_BURROWER ", JSON.stringify({"phase":next_phase, "actor":enemy.burrow_carrier,
		"elapsed":s.elapsed, "x":enemy.x, "y":enemy.y}))

static func _move(enemy: Dictionary, goal: float, speed: float, delta: float) -> void:
	var old: float = enemy.lane_offset
	var offset := move_toward(old, clampf(goal, -LEASH, LEASH), speed * delta)
	if not is_equal_approx(old, offset): enemy.facing = 1 if offset > old else -1
	enemy.lane_offset = offset
	var point := _lane_point(offset)
	enemy.x = point.x
	enemy.y = point.y

static func tick(s, enemy: Dictionary, delta: float) -> void:
	if enemy.dead: return
	enemy.phase_time += delta
	var carrier := str(enemy.burrow_carrier)
	match enemy.burrow_phase:
		"hidden":
			if not _at_nest(s, enemy.last_carrier): enemy.last_carrier = ""
			for id in s.actors.keys() + [BOT_ID]:
				if enemy.last_carrier == id or not _at_nest(s, id): continue
				enemy.burrow_carrier = id
				enemy.last_carrier = id
				_phase(s, enemy, "warning")
				s._log("近道の砂が盛り上がった。迂回すれば離脱できます")
				break
		"warning":
			if not _at_nest(s, carrier):
				_phase(s, enemy, "hidden")
				enemy.burrow_carrier = ""
			elif enemy.phase_time >= WARNING_SECONDS:
				enemy.target = carrier
				enemy.attack_left = 0.85
				_phase(s, enemy, "chase")
				s._log("砂掘りトゲムシが出現。護衛または攻撃で迎撃できます")
		"chase":
			if not _laden(s, carrier) or enemy.phase_time >= CHASE_SECONDS:
				_phase(s, enemy, "returning")
				return
			var target := str(s.field_orders.guard_intercept(s, enemy))
			if target.is_empty() or not _available(s, target): target = carrier
			enemy.target = target
			var actor_pos := _carrier_position(s, target)
			var goal := _lane_offset(actor_pos)
			# Stay on the haul corridor even when a guard intercepts from its side.
			if _point(enemy).distance_to(actor_pos) > HIT_DISTANCE:
				_move(enemy, goal, RUN_SPEED, delta)
			enemy.attack_left -= delta
			if _point(enemy).distance_to(actor_pos) <= HIT_DISTANCE and enemy.attack_left <= 0.0:
				enemy.attack_left = 1.0
				if target == BOT_ID:
					s.haul_bot_hit(CrewStatusDB.RAID_HIT_HP)
				else:
					s._apply_outpost_hit(target, ID)
			if absf(goal) > LEASH and absf(enemy.lane_offset) >= LEASH:
				_phase(s, enemy, "returning")
		"returning":
			_move(enemy, 0.0, RUN_SPEED, delta)
			if enemy.lane_offset == 0.0:
				enemy.burrow_carrier = ""
				_phase(s, enemy, "hidden")

static func defeated(enemy: Dictionary) -> void:
	enemy.burrow_phase = "defeated"
	enemy.hostile = false
	enemy.burrow_carrier = ""
	enemy.wild_left = [1, 1]
