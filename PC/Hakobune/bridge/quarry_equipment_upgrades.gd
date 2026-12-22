extends RefCounted
## Two independent, one-time upgrades on the trial vehicle.
const DEFINITIONS := {
	"furnace": {"name":"炉", "materials":{GameData.Item.STONE:2, GameData.Item.IRON:1}, "credits":6,
		"effect":"まとめ精錬を解放。鉱石3個を鉄3個に加工。基準7秒、燃料6。"},
	"workbench": {"name":"作業台", "materials":{GameData.Item.WOOD:1, GameData.Item.IRON:1}, "credits":6,
		"effect":"鉄製ピッケルを解放。鉄1個と木材2個で製作。"},
}
var game
var levels := {"furnace":0, "workbench":0}
var _purchasing := false

func _init(owner) -> void:
	game = owner

func locked_reason(recipe_id: String) -> String:
	if recipe_id == "smelt_batch" and levels.furnace == 0: return "炉をLv1に強化すると解放されます"
	if recipe_id == "tool_pick" and levels.workbench == 0: return "作業台をLv1に強化すると解放されます"
	return ""

func status(id: String) -> Dictionary:
	if not DEFINITIONS.has(id): return {"ok":false, "reason":"設備を選択してください"}
	var spec: Dictionary = DEFINITIONS[id]
	var held := ProductionPlan.held_for_orders(game, true)
	var missing := {}
	for item in spec.materials:
		var free := maxi(0, AutoCraftGuard.available(game, item) - int(held.get(item, 0)))
		var shortfall := maxi(0, int(spec.materials[item]) - free)
		if shortfall: missing[item] = shortfall
	var short_credits := maxi(0, int(spec.credits) - int(game.town.credits))
	var reason := ""
	if levels[id] > 0:
		reason = "強化済み"
	elif game.game_over or game.world.phase != "stopped" or game.world.region != "c_quarry" or game.quarry.state != "road" or is_instance_valid(game.mine_arrival_gate.field):
		reason = "Cで舟へ帰ってから強化できます"
	elif not missing.is_empty() or short_credits > 0:
		var gaps := PackedStringArray()
		for item in missing:
			gaps.append("%s%d個" % [GameData.ITEM_NAMES[item], missing[item]])
		if short_credits: gaps.append("%d Cr" % short_credits)
		reason = "不足　" + "・".join(gaps)
	return {"id":id, "name":spec.name, "level":levels[id], "max_level":1,
		"material_cost":spec.materials.duplicate(), "credit_cost":spec.credits,
		"missing":missing, "missing_credits":short_credits, "effect":spec.effect,
		"ok":reason.is_empty(), "reason":reason}

func purchase(id: String) -> Dictionary:
	if _purchasing: return {"ok":false, "reason":"設備強化の決済中です"}
	var state := status(id)
	if not state.ok: return state
	# Inventory.take_set publishes changed synchronously. All three balances
	# must already agree when the UI or another caller observes that signal.
	_purchasing = true
	levels[id] = 1
	game.town.credits -= int(state.credit_cost)
	if not game.storage.take_set(state.material_cost):
		levels[id] = 0
		game.town.credits += int(state.credit_cost)
		_purchasing = false
		return {"ok":false, "reason":"倉庫の未予約材料が不足しています"}
	_purchasing = false
	print("QUARRY_UPGRADE ", JSON.stringify({"id":id,"level":1,"cost":state.material_cost,"credits_paid":state.credit_cost,"credits":game.town.credits}))
	return {"ok":true, "reason":"%sをLv1に強化しました" % state.name,"level":1}
