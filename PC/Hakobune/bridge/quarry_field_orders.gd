extends RefCounted
## In-memory orders for the ordinary quarry trial. Actors, damage, loose stock,
## docking and rescue continue to belong to the live route session.
const Wildlife = preload("res://bridge/quarry_wildlife.gd")
const Routes = preload("res://bridge/c_quarry_mine_rescue_routes.gd")
const GUARD_RADIUS := 105.0
const FOLLOW_OFFSET := Vector2(-24.0, 12.0)
var orders := {} # actor ID -> {order, target, reason}

func _pos(row: Dictionary) -> Vector2:
	return Vector2(row.x, row.y)

func latched(id: String) -> bool:
	return orders.get(id, {}).get("order") == "retreat"

func _record(s, id: String, order: String, target: String, reason: String) -> void:
	orders[id] = {"order":order, "target":target, "reason":reason}
	print("FIELD_ORDER ", JSON.stringify({"actor":id, "order":order, "target":target, "reason":reason,
		"hp":s.actors[id].hp, "elapsed":s.elapsed, "carried":s.actors[id].carry_n}))

func _free_work(s, id: String) -> void:
	var a: Dictionary = s.actors[id]
	s._release_actor_reservation(a)
	s._release_enemy_claim(id, str(a.combat_target))
	a.combat_target = ""
	if id == s.maintenance_actor_id:
		s._cancel_mine_path_clearance(false)
	a.path = []
	a.path_index = 0
	a.resume_state = ""

func issue(s, id: String, order: String, target: String) -> Dictionary:
	if s.phase != "local" or s.committed or not s.actors.has(id):
		return {"ok":false,"reason":"現地で行動できる仲間を選んでください"}
	var a: Dictionary = s.actors[id]
	if a.down or a.hp <= 0.0 or s.expired_recovery.owns(id) or s.rescue_approach.owns(id):
		return {"ok":false,"reason":"救助・治療中の仲間です"}
	if a.hp <= FieldOperations.RETREAT_HP:
		retreat(s, id, "auto_hp")
	if latched(id):
		return {"ok":order == "retreat", "reason":"この仲間はハコ舟に撤退します"}
	if order == "retreat":
		retreat(s, id, "manual")
		return {"ok":true, "reason":""}
	if a.work_support == GameData.Item.HANDCART:
		return {"ok":false, "reason":"手押し車は採石路専用です。攻撃・護衛は徒歩の仲間に指示してください"}
	if s.dock_queue.has(id) or s.dock_busy.has(id):
		return {"ok":false, "reason":"搬入口で荷降ろし中です"}
	if order in ["wild_pickup", "burrower_pickup"]:
		var source: String = Wildlife.ID if order == "wild_pickup" else Wildlife.Burrower.ID
		var items: Array = Wildlife.ITEMS if order == "wild_pickup" else Wildlife.Burrower.ITEMS
		var animal: Dictionary = s.outpost_enemies.get(source, {})
		var slot := items.find(target.to_int())
		if not target.is_valid_int() or slot < 0 or animal.is_empty() or not animal.dead or animal.wild_left[slot] <= 0:
			return {"ok":false,"reason":"この個体の足元に残っている素材を選んでください"}
		if s.haul_bot_reserved(source, items[slot]) > 0:
			return {"ok":false, "reason":"キャリーボットがこの荷を回収中です"}
		if a.carry_n > 0:
			return {"ok":false,"reason":"手持ちの荷を先に降ろしてください"}
		if s._trial_pickup_room(items[slot]) < 1:
			return {"ok":false,"reason":"積載重量に空きがありません"}
		if s.all_routes_closed or not Routes.plan(s, a, _pos(animal), id).ok:
			return {"ok":false,"reason":"回収地点への経路が通れません"}
		for existing in orders.values():
			if existing.order == order and existing.target == target:
				return {"ok":false,"reason":"すでに仲間が向かっています"}
		_free_work(s, id)
		a.state = "escort"
		a.wait_reason = "獲物の落とし物へ移動"
		travel(s, id, _pos(animal))
		_record(s, id, order, target, "")
		return {"ok":true,"reason":""}
	if order == "attack":
		if target == Wildlife.Burrower.ID and not s._outpost_enemy_alive(target):
			return {"ok":false, "reason":"巣から飛び出している間に撃退できます"}
		if not s._outpost_enemy_alive(target):
			return {"ok":false, "reason":"生存している対象を選んでください"}
		if target == Wildlife.ID and (s.all_routes_closed or not Routes.plan(s, a, _pos(s.outpost_enemies[target]), id).ok):
			return {"ok":false,"reason":"獲物までの経路が通れません"}
	elif order == "guard":
		if target == id or not s.actors.has(target) or s.actors[target].down:
			return {"ok":false, "reason":"守る仲間を選んでください"}
	else:
		return {"ok":false, "reason":"未知の指示です"}
	_free_work(s, id)
	# Escort movement is already witnessed for an off-corridor foot rescue.
	a.state = "escort"
	a.wait_reason = "指定対象へ接近" if order == "attack" else "指定した仲間に同行"
	if not s.mine_rescue_traces.needs_anchor(id) and s.mine_rescue_traces._canonical(s, a, _pos(a)) and not s.mine_rescue_traces.has_trail(id, a):
		s.mine_rescue_traces.anchor_actor(s,id)
	if target == Wildlife.ID and order == "attack":
		travel(s,id,_pos(s.outpost_enemies[target]))
	_record(s, id, order, target, "")
	return {"ok":true, "reason":""}

func retreat(s, id: String, reason: String) -> void:
	if latched(id): return
	var a: Dictionary = s.actors[id]
	_record(s, id, "retreat", "", reason)
	if a.down or s.expired_recovery.owns(id) or s.rescue_approach.owns(id):
		return
	_free_work(s, id)
	if s.dock_busy.has(id) or s.dock_queue.has(id): return
	repath(s, id)

func repath(s, id: String) -> void:
	var a: Dictionary = s.actors[id]
	if _pos(a) == s.parking_anchor():
		at_parking(s,id)
		return
	a.state = "to_base" if int(a.carry_n) > 0 else "to_base_empty"
	a.wait_reason = "ハコ舟へ個別撤退"
	travel(s, id, s.parking_anchor())

func travel(s, id: String, destination: Vector2) -> void:
	var a: Dictionary = s.actors[id]
	var state: String = a.state
	if s.all_routes_closed:
		s._safe_wait(a, "採石路が閉鎖中。入口への撤退待ち", state)
		a.path = []
		return
	var plan: Dictionary = Routes.plan(s, a, destination, id)
	if not plan.ok:
		s._safe_wait(a, str(plan.reason), state)
		a.path = []
		return
	a.state = state
	a.resume_state = ""
	s.rescue_approach._apply_mine_path(s,a,plan)

func at_parking(s, id: String) -> void:
	var a: Dictionary = s.actors[id]
	if a.carry_n > 0:
		s._enqueue_dock(id)
		return
	a.state = "injured_wait" if a.hp <= FieldOperations.RETREAT_HP else "idle"
	a.path = []
	a.path_index = 0
	a.wait_reason = "撤退完了。ハコ舟で待機"

func _end_order(s, id: String) -> void:
	_record(s, id, "none", "", "target_gone")
	var a: Dictionary = s.actors[id]
	a.wait_reason = "対象への指示が終了"
	if a.carry_n > 0:
		a.state = "to_base"
	elif a.role == "harvest":
		a.state = "to_resource" if s.trial_mining_order and s.trial_can_mine(id) and s.trial_jobs < s.TRIAL_JOB_LIMIT else "idle"
	else:
		a.state = "to_relay" if a.role == "carry" else "escort"
	s._refresh_actor_path(id)

func _approach(s, a: Dictionary, goal: Vector2, delta: float) -> void:
	if s.all_routes_closed: return
	var next := _pos(a).move_toward(goal, float(s.MOVE_SPEED) * float(a.get("life_move_mult",1.0)) * delta)
	a.x = next.x
	a.y = next.y

## Follow the last reachable position along the same quarry graph as the
## carrier. A visual formation offset can lie in the cliff, so never use it
## as an off-graph movement destination on the terraced floor.
func follow_on_corridor(s, id: String, target_id: String, delta: float) -> void:
	if s.all_routes_closed: return
	var actor: Dictionary = s.actors[id]
	var goal: Vector2 = _pos(s.actors[target_id]) if s.actors.has(target_id) else s.parking_anchor()
	if _pos(actor).distance_to(goal) <= 18.0: return
	if actor.path_index >= actor.path.size() or actor.seen_route_revision != s.route_revision:
		var plan: Dictionary = Routes.plan(s, actor, goal, id, target_id)
		if not plan.ok:
			actor.wait_reason = plan.reason
			return
		s.rescue_approach._apply_mine_path(s, actor, plan)
	s._advance(actor, delta)

func _near_threat(s, ally: Dictionary) -> String:
	var selected := ""
	var distance := GUARD_RADIUS
	for enemy_id in s.outpost_enemies:
		var e: Dictionary = s.outpost_enemies[enemy_id]
		if e.dead or not e.get("hostile", true): continue
		var gap := _pos(e).distance_to(_pos(ally))
		if gap <= distance:
			selected = enemy_id
			distance = gap
	return selected

func update(s, id: String, delta: float) -> bool:
	var a: Dictionary = s.actors[id]
	if latched(id):
		if _pos(a) == s.parking_anchor():
			at_parking(s,id)
		elif a.state == "safe_wait":
			if not s.all_routes_closed and a.seen_route_revision != s.route_revision:
				repath(s,id)
		elif a.state not in ["to_base","to_base_empty"]:
			repath(s,id)
		elif s._advance(a,delta):
			if _pos(a) == s.parking_anchor():
				at_parking(s,id)
			else:
				repath(s,id)
		return true
	if Wildlife.Burrower.holds_carrier(s, id): return true
	if a.role == "escort" and a.state == "escort" and a.work_support == GameData.Item.HANDCART:
		a.state = "to_base_empty"
		travel(s,id,s.parking_anchor())
		return true
	var order: Dictionary = orders.get(id,{})
	if s.phase != "local" or order.get("order","none") == "none": return false
	if order.order in ["wild_pickup", "burrower_pickup"]:
		var source: String = Wildlife.ID if order.order == "wild_pickup" else Wildlife.Burrower.ID
		var items: Array = Wildlife.ITEMS if order.order == "wild_pickup" else Wildlife.Burrower.ITEMS
		var animal: Dictionary = s.outpost_enemies[source]
		var slot := items.find(str(order.target).to_int())
		if s.all_routes_closed or s._trial_pickup_room(items[slot]) < 1 or animal.wild_left[slot] <= 0:
			_end_order(s,id)
			return true
		if a.seen_route_revision != s.route_revision:
			travel(s, id, _pos(animal))
		if a.state == "safe_wait":
			_end_order(s,id)
			return true
		if _pos(a) != _pos(animal) and not a.path.is_empty():
			s._advance(a,delta)
		if _pos(a) == _pos(animal):
			# Reach the actual canonical endpoint before changing to a return path.
			s.mine_rescue_traces.anchor_actor(s,id)
			Wildlife.take_drop(s, source, items[slot], a)
			_end_order(s,id)
		return true
	var selected: String = order.target
	if order.order == "guard":
		if not s.actors.has(selected) or s.actors[selected].down:
			_end_order(s,id)
			return true
		var ally: Dictionary = s.actors[selected]
		var threat := _near_threat(s, ally)
		if threat.is_empty() or _pos(a).distance_to(_pos(ally)) > GUARD_RADIUS:
			a.combat_target = ""
			if s.trial_terrace:
				follow_on_corridor(s, id, selected, delta)
			else:
				_approach(s, a, _pos(ally) + FOLLOW_OFFSET, delta)
			return true
		selected = threat
	if not s._outpost_enemy_alive(selected):
		a.combat_target = ""
		_end_order(s,id)
		return true
	var enemy: Dictionary = s.outpost_enemies[selected]
	a.combat_target = selected
	if selected == Wildlife.ID and s.all_routes_closed:
		_end_order(s,id)
		return true
	if _pos(a).distance_to(_pos(enemy)) > float(a.weapon_range):
		if selected == Wildlife.ID:
			if a.seen_route_revision != s.route_revision: travel(s,id,_pos(enemy))
			if a.state == "safe_wait":
				_end_order(s,id)
				return true
			s._advance(a,delta)
		else:
			_approach(s, a, _pos(enemy), delta)
	elif s._strike_field_enemy(id,a,selected,enemy,delta):
		a.combat_target = ""
		if order.order == "attack": _end_order(s,id)
	return true

func guard_intercept(s, enemy: Dictionary) -> String:
	for id in orders:
		var o: Dictionary = orders[id]
		if o.order != "guard" or not s.actors.has(o.target): continue
		var a: Dictionary = s.actors[id]
		if s._outpost_actor_can_be_targeted(id,enemy) and _pos(s.actors[o.target]).distance_to(_pos(enemy)) <= GUARD_RADIUS and _pos(a).distance_to(_pos(enemy)) <= Enemy.HIT_REACH:
			return id
	return ""

func recall(s) -> void:
	for id in orders:
		if orders[id].order in ["attack", "guard", "wild_pickup", "burrower_pickup"]:
			s.actors[id].combat_target = ""
			_record(s,id,"none","","group_recall")

func striking(s, id: String) -> bool:
	if not orders.get(id, {}).get("order", "none") in ["attack", "guard"]:
		return false
	var a: Dictionary = s.actors[id]
	var target: String = a.combat_target
	return not a.down and s._outpost_enemy_alive(target) and _pos(a).distance_to(_pos(s.outpost_enemies[target])) <= float(a.weapon_range)

func snapshot(s) -> Dictionary:
	var crew := {}
	var targets := {}
	for id in s.actors:
		var a: Dictionary = s.actors[id]
		var row: Dictionary = orders.get(id, {"order":"none", "target":"", "reason":""}).duplicate()
		for key in ["state","hp","carry_n","x","y","name","combat_target","down","wait_reason","worker_index"]:
			row[key] = a[key]
		row["striking"] = striking(s,id)
		row["rescue_phase"] = s.rescue_ledger.case_for(id).get("phase", "")
		row["retreat_latched"] = latched(id)
		crew[id] = row
	for id in s.outpost_enemies:
		var e: Dictionary = s.outpost_enemies[id]
		targets[id] = {"name":str(e.get("name",EventDB.ENEMIES.get(e.kind,{}).get("name",e.kind))),
			"hp":e.hp, "dead":e.dead, "x":e.x, "y":e.y, "kind":e.kind, "hostile":e.get("hostile",true)}
	return {"actors":crew, "enemies":targets, "elapsed":s.elapsed}
