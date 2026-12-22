extends RefCounted
## A field order authorizes a finite part of the existing ground pile. Each pickup
## and dock receipt still belongs to the normal carrier and its physical route.
const ORE := GameData.Item.IRON_ORE
const NORMAL_LIMIT := GameData.WINCH_NORMAL_LIMIT
const CACHE_COUNT := 8
const SEEDED := "quarry_winch_cache_seeded"

var equipped := false
var jobs := 0
var target := 0
var remaining := 0
var receipts := 0
var in_transit := {}
var reason := ""

func _init(installed: bool) -> void:
	equipped = installed

func work_limit() -> int:
	return NORMAL_LIMIT

func active() -> bool:
	return remaining > 0 or not in_transit.is_empty()

func _has_carrier(s) -> bool:
	for id in s.actors:
		var a: Dictionary = s.actors[id]
		if a.role == "carry" and s.trial_return._eligible(s, id) and s.field_orders.orders.get(id, {}).get("order", "none") == "none":
			return true
	return false

func preview(s) -> Dictionary:
	if s.phase != "local" or s.committed:
		return {"ok":false, "reason":"帰還中は新しい回収を始められません"}
	if active(): return {"ok":false, "reason":"前の回収作業を運搬中です"}
	var ground := int(s.relay_stock.get(ORE, 0))
	ground -= s.haul_bot_reserved("relay", ORE)
	if ground <= 0 and s.haul_bot_reserved("relay", ORE) > 0: return {"ok":false, "reason":"残りの荷はボットが回収中です"}
	if ground <= 0: return {"ok":false, "reason":"足元に回収できる鉄鉱石がありません"}
	var room: int = s._trial_pickup_room(ORE)
	if room <= 0: return {"ok":false, "reason":"鉄鉱石1個分の積載重量に空きがありません"}
	if s.all_routes_closed: return {"ok":false, "reason":"採石路が閉鎖中です"}
	if not _has_carrier(s): return {"ok":false, "reason":"回収を担当できる運搬係がいません"}
	return {"ok":true, "amount":mini(work_limit(), mini(ground, room))}

func request(s) -> Dictionary:
	var ready := preview(s)
	if not ready.ok: return ready
	target = ready.amount
	remaining = target
	receipts = 0
	jobs += 1
	reason = "鉄鉱石%d個を運搬中" % target
	return {"ok":true, "reason":reason}

func picked(id: String, count: int) -> void:
	remaining -= count
	in_transit[id] = count

func delivered(id: String, count: int) -> void:
	if not in_transit.has(id): return
	var n := mini(count, int(in_transit[id]))
	receipts += n
	in_transit[id] -= n
	if int(in_transit[id]) == 0: in_transit.erase(id)
	if not active(): reason = "この作業で鉄鉱石%d個を車載" % receipts

func cancel_unpicked(message: String) -> void:
	remaining = 0
	reason = message

func check(s) -> void:
	if remaining == 0: return
	if s.phase == "recall" and not s.trial_return.collecting:
		cancel_unpicked("指示を終え、残りは現地に保管")
	elif s.all_routes_closed or (s.phase == "local" and not _has_carrier(s)):
		cancel_unpicked("回収を中止。足元の荷は現地に保管")
	elif s._trial_pickup_room(ORE) == 0:
		cancel_unpicked("積載重量が上限のため、残りは現地に保管")

func status(s) -> Dictionary:
	var held := 0
	for actor in s.actors.values():
		if int(actor.carry_item) == ORE: held += int(actor.carry_n)
	if s.haul_bot != null and s.haul_bot.actor.carry_item == ORE: held += int(s.haul_bot.actor.carry_n)
	return {"equipped":equipped, "towing":s.trailer_coupled(), "limit":work_limit(), "active":active(), "ground":int(s.relay_stock.get(ORE, 0)), "held":held,
		"cargo":0 if s.committed else int(s.depot_stock.get(ORE,0)), "banked":int(s.commit_summary.get("deposited",{}).get(ORE,0)),
		"jobs":jobs, "target":target, "last_loaded":receipts, "remaining":remaining, "room":s._trial_pickup_room(ORE), "reason":reason}
