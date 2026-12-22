extends RefCounted
## The group order only chooses the next trip. Loose items change hands at
## the rock and enter the vehicle through the existing vehicle dock.
const Routes = preload("res://bridge/c_quarry_mine_rescue_routes.gd")
var mode := ""
var collecting := false
var collector := ""
var return_path := []
var reason := ""

func _position(row: Dictionary) -> Vector2:
	return Vector2(row.x, row.y)

func _fitting_count(session) -> int:
	var room: int = maxi(0, session.field_capacity_limit_weight - session._field_payload_weight())
	var count := 0
	for item in session.relay_stock:
		var weight := maxi(1, CargoDB.size_of(int(item)))
		var units := mini(int(session.relay_stock[item]), floori(float(room) / weight))
		count += units
		room -= units * weight
	return count

func _in_rescue(session, actor_id: String) -> bool:
	return session.actors[actor_id].down or session.expired_recovery.owns(actor_id) or session.rescue_approach.owns(actor_id) or not session.rescue_ledger.case_for(actor_id).is_empty()

func _eligible(session, actor_id: String) -> bool:
	var actor: Dictionary = session.actors[actor_id]
	return not _in_rescue(session, actor_id) and actor.hp > FieldOperations.RETREAT_HP and not (session.field_orders != null and session.field_orders.latched(actor_id)) and actor.state not in ["injured_wait","injured_return"]

func _dangerous_leg(position: Vector2, home: Vector2, start: Vector2, end: Vector2) -> bool:
	var nearest := start if start == end else Geometry2D.get_closest_point_to_segment(position, start, end)
	if nearest.distance_to(position) > Enemy.SIGHT: return false
	if nearest.distance_to(home) <= Enemy.TERRITORY: return true
	# Restrict the walkable segment to the enemy's home territory before
	# testing its sight radius at the territory boundary.
	var toward_home := start if start == end else Geometry2D.get_closest_point_to_segment(home, start, end)
	if toward_home.distance_to(home) > Enemy.TERRITORY: return false
	var entry := Geometry2D.segment_intersects_circle(nearest, toward_home, home, Enemy.TERRITORY)
	return entry >= 0.0 and nearest.lerp(toward_home, entry).distance_to(position) <= Enemy.SIGHT

func _path_has_enemy(session, start: Vector2, path: Array, index := 0) -> bool:
	for enemy in session.outpost_enemies.values():
		if enemy.dead or not enemy.get("hostile", true): continue
		var position := _position(enemy)
		var home := Vector2(enemy.get("home_x", position.x), enemy.get("home_y", position.y))
		if position.distance_to(home) > Enemy.TERRITORY: continue
		var last := start
		for i in range(index, path.size()):
			var next := Vector2(path[i][0], path[i][1])
			if _dangerous_leg(position, home, last, next): return true
			last = next
	return false

func _travel(session, actor_id: String, goal: Vector2, state: String) -> void:
	var actor: Dictionary = session.actors[actor_id]
	var plan: Dictionary = Routes.plan(session, actor, goal, actor_id)
	if not plan.ok:
		session._safe_wait(actor, str(plan.reason), state)
		actor.path = []
		actor.path_index = 0
		actor.seen_route_revision = session.route_revision
		return
	actor.state = state
	actor.resume_state = ""
	actor.wait_reason = "足元の荷を回収中" if state == "to_relay" else "ハコ舟へ帰還中"
	session.rescue_approach._apply_mine_path(session, actor, plan)

func home(session, actor_id: String) -> void:
	var actor: Dictionary = session.actors[actor_id]
	if _in_rescue(session, actor_id) or session.dock_queue.has(actor_id) or session.dock_busy.has(actor_id): return
	if session.field_orders != null and session.field_orders.latched(actor_id):
		session.field_orders.repath(session, actor_id)
		return
	if _position(actor) == session.parking_anchor():
		if actor.carry_n > 0:
			session._enqueue_dock(actor_id)
		else:
			actor.state = "injured_wait" if actor.hp <= FieldOperations.RETREAT_HP else "idle"
			actor.wait_reason = "ハコ舟に到着"
			actor.path = []
			actor.path_index = 0
		return
	_travel(session, actor_id, session.parking_anchor(), "to_base" if actor.carry_n > 0 else "to_base_empty")

func stop(session, message: String) -> void:
	var previous := collector
	collector = ""
	collecting = false
	return_path.clear()
	reason = message
	if not previous.is_empty():
		home(session, previous)

func _collection_route(session, actor_id: String) -> Dictionary:
	var actor: Dictionary = session.actors[actor_id]
	var outbound: Dictionary = Routes.plan(session, actor, session.RESOURCE, actor_id)
	if not outbound.ok: return {"ok":false, "reason":"回収経路が通れないため、足元の荷を残して帰還"}
	var proxy := {"x":session.RESOURCE.x, "y":session.RESOURCE.y, "work_support":actor.work_support}
	var inbound: Dictionary = Routes.plan_geometry(session, proxy, session.parking_anchor())
	if not inbound.ok: return {"ok":false, "reason":"帰りの運搬経路が通れないため、足元の荷を残して帰還"}
	if _path_has_enemy(session, _position(actor), outbound.path) or _path_has_enemy(session, session.RESOURCE, inbound.path):
		return {"ok":false, "reason":"回収経路に敵がいるため、足元の荷を残して帰還"}
	return {"ok":true, "outbound":outbound, "inbound":inbound}


## Read-only forecast for the goal display. Do not claim a carrier or start recall.
func collection_reason(session) -> String:
	if mode == "immediate": return "即時撤退中"
	if session.all_routes_closed: return "採石路が閉鎖中"
	if _fitting_count(session) <= 0: return "荷物を積む空きなし"
	var message := "安全に運べる仲間なし"
	for actor_id in session.actors:
		if not _eligible(session, actor_id): continue
		var route := _collection_route(session, actor_id)
		if route.ok: return ""
		message = str(route.reason).get_slice("ため", 0)
	return message


func hand_return_possible(session, actor_id: String) -> bool:
	var actor: Dictionary = session.actors[actor_id]
	if _position(actor).distance_to(session.parking_anchor()) <= 0.1: return true
	if _in_rescue(session, actor_id) or session.all_routes_closed: return false
	return Routes.plan(session, actor, session.parking_anchor(), actor_id).ok


func advance(session) -> void:
	if not collecting: return
	if session.winch_recovery != null and session.winch_recovery.remaining == 0:
		stop(session, "指示分の荷を持ち帰り、残りは現地に保管")
		return
	if session._relay_total() == 0:
		stop(session, "足元に回収待ちの荷はありません")
		return
	if session.all_routes_closed:
		stop(session, "採石路が閉鎖中のため、足元の荷を残して帰還")
		return
	if _fitting_count(session) <= 0:
		stop(session, "積載枠が満杯のため、残りの荷を現地に保管")
		return
	if not collector.is_empty():
		var current: Dictionary = session.actors[collector]
		if _eligible(session, collector):
			if _path_has_enemy(session, _position(current), current.path, current.path_index) or _path_has_enemy(session, session.RESOURCE, return_path):
				stop(session, "回収経路に敵がいるため、足元の荷を残して帰還")
			return
		var previous := collector
		collector = ""
		home(session, previous)
	var candidates: Array = []
	for actor_id in session.actors:
		if not _eligible(session, actor_id): continue
		if session.actors[actor_id].role == "carry": candidates.push_front(actor_id)
		else: candidates.append(actor_id)
	var finishing := false
	var blocked := ""
	for actor_id in candidates:
		var actor: Dictionary = session.actors[actor_id]
		if actor.carry_n > 0 or session.dock_queue.has(actor_id) or session.dock_busy.has(actor_id):
			if actor.state != "safe_wait": finishing = true
			continue
		var route := _collection_route(session, actor_id)
		if not route.ok:
			blocked = route.reason
			continue
		collector = actor_id
		return_path = route.inbound.path
		actor.state = "to_relay"
		actor.resume_state = ""
		actor.wait_reason = "足元の荷を回収中"
		actor.work_left = 0.0
		session.rescue_approach._apply_mine_path(session, actor, route.outbound)
		return
	if not finishing:
		stop(session, blocked if not blocked.is_empty() else "安全に運べる仲間がいないため、足元の荷を残して帰還")

func update_actor(session, actor_id: String, delta: float) -> bool:
	var actor: Dictionary = session.actors[actor_id]
	if actor_id == collector and collecting:
		if _position(actor) != session.RESOURCE:
			if session._advance(actor, delta) and _position(actor) != session.RESOURCE:
				stop(session, "岩までの回収経路が通れないため、足元の荷を残して帰還")
			return true
		actor.state = "wait_relay"
		actor.work_left += delta
		if actor.work_left >= session.WORK_SECONDS:
			session._pickup_from_relay(actor, actor_id)
			actor.work_left = 0.0
			collector = ""
			home(session, actor_id)
		return true
	if actor.state in ["to_base","to_base_empty"]:
		if session._advance(actor,delta):
			home(session,actor_id)
		return true
	if actor.state == "safe_wait":
		# A route revision or rescue command wakes this actor. Never
		# complete an empty path away from the physical entrance.
		return true
	return false

func repath(session, actor_id: String) -> void:
	if actor_id != collector or not collecting:
		home(session, actor_id)
		return
	if session.all_routes_closed:
		stop(session, "採石路が閉鎖中のため、足元の荷を残して帰還")
		return
	var actor: Dictionary = session.actors[actor_id]
	_travel(session, actor_id, session.RESOURCE, "to_relay")
	if actor.state == "safe_wait":
		stop(session, "回収経路が通れないため、足元の荷を残して帰還")

func status(session) -> Dictionary:
	var ground: int = session._relay_total()
	var waiting := _fitting_count(session) if collecting else 0
	if session.winch_recovery != null: waiting = mini(waiting, session.winch_recovery.remaining)
	var away := 0
	var blocked := 0
	var block_reason := ""
	var rescue := 0
	for actor_id in session.actors:
		var actor: Dictionary = session.actors[actor_id]
		if _position(actor).distance_to(session.parking_anchor()) <= 0.1: continue
		away += 1
		if _in_rescue(session, actor_id): rescue += 1
		elif actor.state == "safe_wait":
			blocked += 1
			if block_reason.is_empty(): block_reason = str(actor.wait_reason)
	var messages := PackedStringArray()
	if not reason.is_empty(): messages.append(reason)
	var bot_outside: bool = session.haul_bot != null and session.haul_bot.position().distance_to(session.parking_anchor()) > 0.1
	if bot_outside and session.haul_bot.state == "blocked" and not mode.is_empty():
		messages.append("ボットが帰路で待機。採石路を再開してください" if session.all_routes_closed else session.haul_bot.reason)
	if blocked > 0:
		if session.all_routes_closed:
			messages.append("%d人が帰路で待機。採石路を再開すると帰還します" % blocked)
		else:
			messages.append("%d人が帰路で待機。%s" % [blocked, block_reason])
	if rescue > 0 and not mode.is_empty(): messages.append("%d人が救助・搬送中または救助待ち" % rescue)
	var cargo: int = 0 if session.committed else session._stock_total(session.depot_stock)
	var banked: int = session._stock_total(session.commit_summary.get("deposited", {}))
	return {"mode":mode, "ground":ground, "held":session.carried_total(), "cargo":cargo, "banked":banked,
		"waiting":waiting, "left":ground-waiting, "reason":" ／ ".join(messages), "away":away, "bot_outside":bot_outside}
