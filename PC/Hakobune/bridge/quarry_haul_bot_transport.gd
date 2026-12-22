extends RefCounted
## A recruited carrier uses physical piles and the shared vehicle dock. Its hand
## is separate from the crew roster, which remains the authority for human jobs.
const Factory = preload("res://bridge/quarry_factory_bot.gd")
const Routes = preload("res://bridge/c_quarry_mine_rescue_routes.gd")
const Upper = preload("res://bridge/quarry_terrace_routes.gd")
const Wildlife = preload("res://bridge/quarry_wildlife.gd")
const ID := "haul_bot"
const ORE := GameData.Item.IRON_ORE
const SPEED_FACTOR := 1.15
const HAND_WEIGHT_FACTOR := 0.5
const IMPACT_PAUSE := 1.0

var owner: WeakRef
var actor := {"x":0.0, "y":0.0, "carry_item":-1, "carry_n":0, "carry_limit":0, "work_support":GameData.Item.HANDCART, "route":"", "path":[], "path_index":0}
var enabled := false
var state := "idle"
var reason := ""
var source := ""
var item := -1
var reserved := 0
var goal := Vector2.ZERO
var route_revision := -1
var work := 0.0
var started := -1.0
var last_loaded := -1.0
var loaded := 0
var trips := 0
var upper_started := -1.0
var upper_ended := -1.0
var upper_loaded := 0
var upper_trips := 0
var hits := 0
var stun_left := 0.0
var retry_left := 0.0

func enter(s, game) -> void:
	owner = weakref(game)
	enabled = Factory.enabled(game)
	actor.x = s.parking_anchor().x
	actor.y = s.parking_anchor().y
	actor.path_speed = s.MOVE_SPEED * SPEED_FACTOR
	reason = "荷物を探す" if enabled else "待機"

func position() -> Vector2:
	return Vector2(actor.x, actor.y)

func raw_weight() -> int:
	return CargoDB.size_of(int(actor.carry_item)) * int(actor.carry_n)

func _limit(which: int) -> int:
	# A bare porter's three ore units define this prototype's carrying frame.
	var budget := GatherDB.CARRY_MAX * CargoDB.size_of(ORE)
	return floori(float(budget) / (CargoDB.size_of(which) * HAND_WEIGHT_FACTOR))

func status(s) -> Dictionary:
	var clock := 0.0 if started < 0.0 else (last_loaded if last_loaded >= 0.0 else float(s.elapsed)) - started
	return {"enabled":enabled, "state":state, "position":position(), "source":source, "carry_item":actor.carry_item,
		"held":actor.carry_n, "raw_weight":raw_weight(), "held_weight":raw_weight() * HAND_WEIGHT_FACTOR,
		"reserved":reserved, "loaded":loaded, "loaded_upper":upper_loaded, "trips_upper":upper_trips, "trips":trips, "elapsed":clock, "route":actor.route,
		"speed":actor.path_speed, "reason":reason, "hits":hits, "stun_left":stun_left}

func _note(s, event: String) -> void:
	var row := status(s)
	row.erase("position")
	row.merge({"event":event, "x":actor.x, "y":actor.y, "session_elapsed":s.elapsed})
	print("QUARRY_HAUL_BOT ", JSON.stringify(row))

func toggle(s, use: bool) -> Dictionary:
	if s.phase != "local" or s.committed: return {"ok":false,"reason":"帰還中はボットの担当を変更できません"}
	if use and hits > 0: return {"ok":false,"reason":"接触後の退避中です。次の遠征から運搬できます"}
	var result: Dictionary = Factory.set_enabled(owner.get_ref(), use)
	if not result.ok: return result
	enabled = use
	if not use: go_home(s)
	else: retry_left = 0.0
	return {"ok":true, "reason":"運搬を任せました" if use else "新しい荷を拾わずハコ舟で待機します"}

func hit(s, damage: float) -> bool:
	if damage <= 0.0 or s.committed or position().is_equal_approx(s.parking_anchor()): return false
	hits += 1
	stun_left = IMPACT_PAUSE
	enabled = false
	go_home(s)
	reason = "接触で一時停止。手荷を持って退避"
	_note(s, "hit")
	return true

func at_home(s) -> bool:
	return position().is_equal_approx(s.parking_anchor()) and actor.carry_n == 0 and state == "idle"

func _walk(s, point: Vector2, leg: String) -> bool:
	var plan: Dictionary = Routes.plan_geometry(s, actor, point, "", "", enabled and hits == 0 and s.phase == "local")
	goal = point
	route_revision = s.route_revision
	if not plan.ok:
		actor.path = []
		state = "blocked"
		reason = str(plan.reason)
		return false
	actor.path = plan.path
	actor.path_index = 0
	actor.route = plan.route
	state = leg
	return true

func go_home(s) -> void:
	reserved = 0
	if state == "dock": return
	if actor.carry_n == 0:
		item = -1
		source = ""
		if upper_started >= 0.0 and upper_ended < 0.0: upper_ended = s.elapsed
	if position().is_equal_approx(s.parking_anchor()):
		if actor.carry_n > 0:
			s._enqueue_dock(ID)
		else:
			state = "idle"
			reason = "ハコ舟で待機"
		return
	reason = "荷を持って帰還" if actor.carry_n > 0 else "ハコ舟へ戻る"
	_walk(s, s.parking_anchor(), "inbound")

func reserved_for(which_source: String, which_item: int) -> int:
	return reserved if source == which_source and item == which_item else 0

func _choose(s) -> void:
	var candidates: Array = []
	if s.terrace != null:
		if not s.terrace.active and s.terrace.left > 0:
			candidates.append({"source":"upper", "item":ORE, "position":Upper.UPPER, "count":s.terrace.left})
	for which in s.relay_stock:
		var units: int = s.relay_stock[which]
		if s.winch_recovery != null and which == ORE: units -= s.winch_recovery.remaining
		if units > 0: candidates.append({"source":"relay","item":which,"position":s.RESOURCE,"count":units})
	candidates.append_array(Wildlife.bot_candidates(s))
	reason = "採取済みの荷を待っています"
	for pile in candidates:
		var n := mini(pile.count, mini(_limit(pile.item), s._trial_pickup_room(pile.item)))
		if n <= 0:
			reason = "満載のため、残りは地面に保管"
			continue
		if not _walk(s, pile.position, "outbound"): continue
		source = pile.source
		item = pile.item
		reserved = n
		work = 0.0
		reason = "地面の荷を取りに移動"
		if started < 0.0: started = s.elapsed
		if source == "upper":
			if upper_started < 0.0: upper_started = s.elapsed
			upper_ended = -1.0
		_note(s, "dispatch")
		return
	state = "idle"
	retry_left = 0.4

func _pickup(s) -> void:
	if s._trial_pickup_room(item) <= 0:
		go_home(s)
		return
	var n := 0
	actor.carry_limit = _limit(item)
	if source == "upper":
		n = s._take_from_pile(actor, s.terrace.stock, item, reserved)
	elif source == "relay":
		n = s._take_from_pile(actor, s.relay_stock, item, reserved)
		if n > 0: s.trial_picked[item] = int(s.trial_picked.get(item, 0)) + n
	else:
		n = Wildlife.bot_pick(s, source, item, actor)
	reserved = 0
	if n > 0: _note(s, "picked")
	go_home(s)

func docked(s, units: int) -> void:
	loaded += units
	trips += 1
	if source == "upper":
		upper_ended = s.elapsed
		upper_loaded += units
		upper_trips += 1
	last_loaded = s.elapsed
	actor.carry_item = -1
	actor.carry_n = 0
	source = ""
	item = -1
	state = "idle"
	reason = "ハコ舟に荷降ろししました"
	_note(s, "docked")

func tick(s, delta: float) -> void:
	if stun_left > 0.0:
		stun_left = maxf(0.0, stun_left - delta)
		return
	if state == "idle":
		if not enabled or s.phase != "local": return
		retry_left -= delta
		if retry_left <= 0.0: _choose(s)
		return
	if state == "dock": return
	if state == "blocked":
		if route_revision != s.route_revision: go_home(s)
		return
	if route_revision != s.route_revision:
		if state in ["outbound", "pickup"]:
			if not _walk(s, goal, "outbound"):
				go_home(s)
				return
		elif not _walk(s, s.parking_anchor(), "inbound"): return
	if state == "pickup":
		work += delta
		if work >= s.WORK_SECONDS: _pickup(s)
		return
	if s.has_burrower_route() and s.Burrower.holds_carrier(s, ID): return
	if not s._advance(actor, delta) or not position().is_equal_approx(goal): return
	if state == "outbound":
		state = "pickup"
		reason = "地面の荷を拾っています"
	else:
		go_home(s)
