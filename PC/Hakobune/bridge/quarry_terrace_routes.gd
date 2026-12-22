extends RefCounted
## Source-space centerlines of the upper shelf. The original dock and lower
## mine gate are the only junctions with the ordinary quarry roads.
const BASE := Vector2(150, 535)
const FORK := Vector2(700, 325)
const STAIR_FOOT := Vector2(733, 303)
const STAIR_TOP := Vector2(796, 231)
const RAMP_FOOT := Vector2(642, 306)
const RAMP_TURN := Vector2(566, 249)
const RAMP_CREST := Vector2(675, 195)
const LANDING := Vector2(838, 220)
const UPPER := Vector2(850, 200)

const LOWER := [BASE, Vector2(410, 560), FORK]
const STAIRS := [FORK, STAIR_FOOT, STAIR_TOP, LANDING]
const RAMP := [FORK, RAMP_FOOT, RAMP_TURN, RAMP_CREST, LANDING]
const SHELF := [LANDING, UPPER]

static func _add_lane(result: Array, points: Array) -> void:
	for i in range(1, points.size()):
		result.append([points[i - 1], points[i]])

static func _on_branch(point: Vector2, lane: Array) -> bool:
	if point == FORK or point == LANDING: return false
	for i in range(1, lane.size()):
		if point.distance_to(Geometry2D.get_closest_point_to_segment(point, lane[i - 1], lane[i])) <= 0.11:
			return true
	return false

## Without a preference this is the full physically legal network for the gear.
## A new order on a branch already being walked may leave by either of its
## ends. We do not draw a joining edge between staircase and ramp mid-slope.
static func edges(s, cart: bool, preferred_only := false, start := Vector2.INF, goal := Vector2.INF) -> Array:
	var result := []
	_add_lane(result, LOWER)
	_add_lane(result, SHELF)
	if not cart and (not preferred_only or not s.terrace_ramp or _on_branch(start, STAIRS) or _on_branch(goal, STAIRS)):
		_add_lane(result, STAIRS)
	if cart or not preferred_only or s.terrace_ramp or _on_branch(start, RAMP) or _on_branch(goal, RAMP):
		_add_lane(result, RAMP)
	for a in s.actors.values():
		var i: int = a.worker_index
		if i > 0:
			result.append([BASE, BASE + Vector2(i * 28.0, (i % 2) * 20.0)])
	return result
