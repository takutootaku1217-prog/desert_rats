extends RefCounted
## Dry run, never mutates the game. Use available stock once, then deliveries
## already in motion, then only as many intermediate batches as still needed.
## Steps are in dependency order. A dispatch always rechecks physical stock.
const I := GameData.Item
var game
var pool := {}
var held := {}       # owned inputs actually allocated (includes workshop stock)
var missing := {}    # raw shortages only
var steps := {}      # recipe -> operations, not output count
var incoming := {}   # already in production or in transit
var _seen := {}
var _promised := {}
var _hard := {}

func _init(owner, earlier := {}) -> void:
	game = owner
	_hard = earlier

func available(it: int) -> int:
	if not pool.has(it):
		var now := maxi(0, int(game.procurement_available(it)) - int(_hard.get(it, 0)))
		pool[it] = now
	return int(pool[it])

func _take(it: int, count: int) -> int:
	var used := mini(count, available(it))
	pool[it] -= used
	if used > 0: held[it] = int(held.get(it,0)) + used
	var left := count - used
	if left <= 0: return 0
	if not _promised.has(it):
		_promised[it] = game.procurement_transit(it) + ProductionPlan.future(game, it)
	var expected := mini(left, int(_promised[it]))
	if expected > 0:
		incoming[it] = int(incoming.get(it,0)) + expected
		_promised[it] -= expected
	return left - expected

func add(cost: Dictionary, times := 1) -> void:
	# Allocate the parent's direct inputs first. A side recipe must never
	# spend the last piece of wood or iron promised to its own parent.
	var deficits := {}
	for it in cost:
		var left := _take(it, int(cost[it]) * times)
		if left > 0: deficits[it] = left
	for it in deficits:
		var n := int(deficits[it])
		if not _seen.has(it):
			_seen[it] = true
			match it:
				I.IRON:
					_step("smelt", n)
					n = 0
				I.HAUL_FRAME:
					_step("haul_frame", n)
					n = 0
				I.REPAIR_KIT:
					n = _repairs(n)
			_seen.erase(it)
		if n > 0: missing[it] = int(missing.get(it,0)) + n

func _step(id: String, times: int) -> void:
	if times < 1: return
	var recipe := GameData.recipe_by_id(id)
	add(recipe["in"], times)
	steps[id] = int(steps.get(id,0)) + times

func _repairs(n: int) -> int:
	# Prefer exact yields. For three boards with two wood, one repair_iron
	# and one repair_stone both fit. Do not spend both wood on single boards.
	var hide := mini(n, mini(available(I.HIDE), available(I.BONE)))
	_step("repair_hide", hide)
	n -= hide
	if n <= 0: return 0
	var iron := 0
	if CraftDB.recipe_lock("repair_iron", game).is_empty():
		iron = available(I.IRON) + available(I.IRON_ORE)
	var wood := available(I.WOOD)
	var stone := available(I.STONE)
	var doubles := clampi(maxi(n - wood, ceili(float(n - stone) / 2.0)), 0, mini(ceili(n/2.0),mini(wood,iron)))
	# Use one-board recipes when they can finish without surplus.
	if doubles * 2 > n and stone > 0 and wood > doubles - 1: doubles -= 1
	_step("repair_iron", doubles)
	n -= 2 * doubles
	if n > 0: _step("repair_stone", n)
	return 0

func raw_shortage() -> String:
	var gaps := PackedStringArray()
	for it in missing: gaps.append("%s ×%d" % [ItemDB.name_of(it), missing[it]])
	return "・".join(gaps)
