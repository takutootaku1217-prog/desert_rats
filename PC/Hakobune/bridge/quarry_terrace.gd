extends RefCounted
## The upper landing holds a finite, already-loose pile. The lower quarry and
## the winch cache keep their own stock. Only the normal return commits this pile.
const Routes = preload("res://bridge/c_quarry_mine_rescue_routes.gd")
const TerraceRoutes = preload("res://bridge/quarry_terrace_routes.gd")
const SAVE_KEY := "quarry_terrace"
const ORE := GameData.Item.IRON_ORE
const INITIAL := 6
const DEFAULT := {"left": INITIAL, "ramp": false}

var entry: Dictionary
var stock: Dictionary
var left: int:
	get: return int(stock.get(ORE, 0))
var active := false
var carrier := ""
var in_hand := 0
var loaded := 0
var trips := 0
var started := -1.0
var ended := -1.0
var reason := ""

static func valid(record) -> bool:
	return record is Dictionary and record.get("left") is int and record.left >= 0 and record.left <= INITIAL and record.get("ramp") is bool

func enter(s, game) -> void:
	entry = game.get_meta(SAVE_KEY, DEFAULT).duplicate()
	stock = {ORE:entry.left}
	s.terrace_ramp = entry.ramp

func settle(s, game) -> void:
	game.set_meta(SAVE_KEY, {"left":left, "ramp":s.terrace_ramp})

func _log(s, event: String, units := 0) -> void:
	var record := status(s)
	record.merge({"event":event, "units":units, "session_elapsed":s.elapsed})
	print("TERRACE_HAUL ", JSON.stringify(record))

func status(s) -> Dictionary:
	var id := carrier if not carrier.is_empty() else str(s._first_actor_with_role("carry"))
	var actor: Dictionary = s.actors.get(id, {})
	var cart := int(actor.get("work_support", -1)) == GameData.Item.HANDCART
	var held := in_hand
	var cargo := loaded
	var round_trips := trips
	var first := started
	var last := float(s.elapsed) if ended < 0 and started >= 0 else ended
	if s.haul_bot != null:
		var bot = s.haul_bot
		if bot.source == "upper": held += int(bot.actor.carry_n)
		cargo += int(bot.upper_loaded)
		round_trips += int(bot.upper_trips)
		if bot.upper_started >= 0.0:
			first = minf(first, bot.upper_started) if first >= 0.0 else bot.upper_started
			last = maxf(last, s.elapsed if bot.upper_ended < 0.0 else bot.upper_ended)
	var elapsed := last - first if first >= 0 else 0.0
	return {"ground":left, "held":held, "cargo":0 if s.committed else cargo,
		"banked":mini(cargo, int(s.commit_summary.get("deposited", {}).get(ORE,0))),
		"trips":round_trips, "elapsed":elapsed, "active":active, "carrier":id, "carry_limit":int(actor.get("carry_limit",0)),
		"cart":cart, "ramp":s.terrace_ramp, "route":actor.get("route",""), "reason":reason}

func request(s) -> Dictionary:
	if s.phase != "local" or s.committed: return {"ok":false, "reason":"帰還中は新しい回収を始められません"}
	if s.haul_bot_reserved("upper", ORE) > 0: return {"ok":false, "reason":"上段の荷はボットが回収中です"}
	if active or in_hand > 0: return {"ok":false, "reason":"上段の回収を進めています"}
	if left == 0: return {"ok":false, "reason":"上段の鉄鉱石は回収済みです"}
	if s._trial_pickup_room(ORE) < 1: return {"ok":false, "reason":"鉄鉱石1個分の積載余力がありません"}
	var id := str(s._first_actor_with_role("carry"))
	if id.is_empty() or not s._trial_worker_free(id): return {"ok":false, "reason":"運搬係が別の作業・撤退・荷降ろし中です"}
	var actor: Dictionary = s.actors[id]
	var plan: Dictionary = Routes.plan(s, actor, TerraceRoutes.UPPER, id)
	if not plan.ok: return {"ok":false, "reason":plan.reason}
	carrier = id
	active = true
	started = s.elapsed
	ended = -1.0
	reason = "上段の鉄鉱石へ移動"
	_walk(s, actor, "to_relay", plan)
	_log(s, "start")
	return {"ok":true, "reason":reason}

func _walk(s, actor: Dictionary, state: String, plan: Dictionary) -> void:
	actor.state = state
	actor.resume_state = ""
	actor.work_left = 0.0
	actor.wait_reason = reason
	s.rescue_approach._apply_mine_path(s, actor, plan)

func _travel(s, actor: Dictionary, goal: Vector2, state: String) -> void:
	var plan: Dictionary = Routes.plan(s, actor, goal, carrier)
	if plan.ok:
		_walk(s, actor, state, plan)
	else:
		s._safe_wait(actor, str(plan.reason), state)
		actor.path = []
		actor.seen_route_revision = s.route_revision
		reason = plan.reason

func repath(s, id: String) -> bool:
	if id != carrier or not active or s.phase != "local": return false
	var actor: Dictionary = s.actors[id]
	if actor.state == "dock_wait": return true
	var inbound: bool = in_hand > 0 or actor.state == "to_base_empty" or actor.resume_state == "to_base_empty"
	_travel(s, actor, s.parking_anchor() if inbound else TerraceRoutes.UPPER,
		("to_base" if in_hand > 0 else "to_base_empty") if inbound else "to_relay")
	return true

func interrupt(s) -> void:
	if not active: return
	active = false
	reason = "帰還を優先し、上段の未回収分は現地に保管"
	if in_hand == 0: ended = s.elapsed
	_log(s, "stop")

## Resume the original carrier loop when the player orders lower work after
## hauling the upper pile. A completed upper order by itself ends at parking.
func resume_lower(s) -> void:
	if active or carrier.is_empty() or s.phase != "local": return
	var actor: Dictionary = s.actors[carrier]
	if actor.role != "carry" or actor.state != "idle" or actor.wait_reason != reason or not s._trial_worker_free(carrier): return
	actor.state = "to_relay"
	actor.wait_reason = ""
	s._refresh_actor_path(carrier)

func _finish(s, actor: Dictionary, message: String) -> void:
	active = false
	ended = s.elapsed
	reason = message
	actor.state = "idle"
	actor.wait_reason = reason
	actor.path = []
	actor.path_index = 0
	_log(s, "finish")
	if s.trial_mining_order and s._relay_total() > 0: resume_lower(s)

func update_actor(s, id: String, delta: float) -> bool:
	if id != carrier or not active or s.phase != "local": return false
	var actor: Dictionary = s.actors[id]
	match actor.state:
		"to_relay":
			if s._advance(actor, delta) and Vector2(actor.x, actor.y).is_equal_approx(TerraceRoutes.UPPER):
				actor.state = "wait_relay"
				actor.work_left = 0.0
				actor.wait_reason = "上段で鉄鉱石を拾う"
		"wait_relay":
			actor.work_left += delta
			if actor.work_left < s.WORK_SECONDS: return true
			in_hand = s._take_from_pile(actor, stock, ORE, left)
			reason = "上段の鉄鉱石を運搬" if in_hand > 0 else "積載余力がないため入口へ戻ります"
			_log(s, "picked", in_hand)
			_travel(s, actor, s.parking_anchor(), "to_base" if in_hand > 0 else "to_base_empty")
		"to_base", "to_base_empty":
			if s._advance(actor, delta) and Vector2(actor.x, actor.y).is_equal_approx(s.parking_anchor()):
				if in_hand > 0: s._enqueue_dock(id)
				else: _finish(s, actor, reason)
		"safe_wait":
			if actor.seen_route_revision != s.route_revision: repath(s, id)
	return true

## Called after the dock cleared the actual worker's hands and credited depot_stock.
func unloaded(s, id: String, item: int, count: int) -> bool:
	if id != carrier or item != ORE or in_hand == 0: return false
	var received := mini(count, in_hand)
	in_hand -= received
	loaded += received
	trips += 1
	_log(s, "loaded", received)
	if not active or s.phase != "local":
		ended = s.elapsed
		return false
	var actor: Dictionary = s.actors[id]
	if left == 0 or s._trial_pickup_room(ORE) == 0:
		_finish(s, actor, "上段の鉄鉱石を車載しました" if left == 0 else "満載のため、残りの鉄鉱石は上段に保管")
	else:
		reason = "残りの鉄鉱石を回収"
		_travel(s, actor, TerraceRoutes.UPPER, "to_relay")
	return true
