extends RefCounted
## A diner owns a seat exactly while heading there, or eating there, with a
## portion in hand. The existing, saved target is the ticket. No second ledger
## can outlive a cancelled meal, be replayed on load, or lock an empty room.

const SEAT := 0.889
const CUTTING_BOARD := 0.43
const STOVE := 0.166

static func spot(slot: String, fraction: float) -> Vector2:
	return Rooms.floor_pos(slot, roundf(Rooms.slot_size(slot).x * Rooms.UNIT * fraction) / Rooms.UNIT)


static func diner_at(game, slot: String):
	var chair := spot(slot, SEAT)
	for member in game.workers:
		if not member.away and not member.down and member.carrying == GameData.Item.FOOD \
				and member.ai._is_eat_state() and member.target.is_equal_approx(chair):
			return member
	return null


static func take_seat(ch) -> void:
	ch.target = ch.position
	var best := INF
	for slot in Rooms.SLOT_ORDER:
		if ch.game.room_layout.get(slot) != "mess" or diner_at(ch.game, slot) != null:
			continue
		var chair := spot(slot, SEAT)
		var cost: float = ch.position.distance_to(chair)
		if GameData.floor_of_y(chair.y) != ch.floor_i:
			cost += 600.0
		if cost < best:
			best = cost
			ch.target = chair


static func seat_of(ch) -> String:
	for slot in Rooms.SLOT_ORDER:
		if ch.game.room_layout.get(slot) == "mess" and ch.target.is_equal_approx(spot(slot, SEAT)):
			return slot
	return ""


static func ready(ch, delta: float) -> bool:
	if not seat_of(ch).is_empty():
		return ch.move_to_target(delta)
	# If the layout changed in transit, finish any ladder before eating here.
	if ch._climb_dest != null:
		ch.move_to_target(delta)
		return false
	ch.target = ch.position
	return true
