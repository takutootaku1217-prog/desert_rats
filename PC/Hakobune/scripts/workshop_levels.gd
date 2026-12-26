extends RefCounted
## Shared by the home workshop and the travelling workshop. The save keeps the
## number of upgrades (0..2). The base installation is always grade 1.
const NAMES := {"workbench":"作業台", "furnace":"精錬炉"}
const REQUIRED := {
	"tool_pick":2, "tool_iron_axe":2, "armor_plate_kit":2, "rifle":2,
	"tool_adv_pick":3, "assemble_parts":3, "smelt_batch":2, "cast_parts":3,
}
var game
var levels := {"workbench":0, "furnace":0}

func _init(owner) -> void:
	game = owner

func level(station: String) -> int:
	if station == "workbench" and not game.has_facility(station): return 0
	return int(levels.get(station, 0)) + 1

static func station_for(id: String) -> String:
	if id in ["smelt", "smelt_batch", "cast_parts"]: return "furnace"
	if GameData.UPGRADES.has(id): return GameData.UPGRADES[id].upgrade
	return GameData.recipe_station(GameData.recipe_by_id(id))

static func need(id: String) -> int:
	if GameData.UPGRADES.has(id): return int(GameData.UPGRADES[id].to_level) - 1
	return int(REQUIRED.get(id, 1))

func locked_reason(id: String) -> String:
	var key := station_for(id)
	if key.is_empty(): return ""
	if level(key) < need(id): return "%s Lv.%d が必要" % [NAMES[key], need(id)]
	if GameData.UPGRADES.has(id) and level(key) > need(id): return "強化済み"
	return ""

func fuel(r: Dictionary) -> float:
	if r.get("id", "") in ["smelt","smelt_batch"]:
		return float(r.n) * float(4 - level("furnace"))
	return float(r.get("tank_fuel", 0.0))

func rate(r: Dictionary) -> float:
	if r.get("id", "") not in ["smelt","smelt_batch"]: return 1.0
	return [1.0, 1.0, 1.1, 1.35][level("furnace")]

func next_key(id: String) -> String:
	if id == "workbench" and level(id) == 0: return "build:workbench"
	return "upgrade:%s:%d" % [id, mini(3, level(id) + 1)]

func pending(id: String) -> bool:
	for q in game.production_orders:
		if q.id == id: return true
	var p = game.processor
	for r in p.orders + p.incoming + p.active_recipes():
		if r.id == id: return true
	return false

## A job may wait behind an upgrade already explicitly ordered by the player.
## Readiness still requires the real installation, even if the upgrade is cancelled.
func awaiting_grade(id: String) -> bool:
	if GameData.UPGRADES.has(id): return false
	var station := station_for(id)
	if station.is_empty(): return false
	var current := level(station)
	if current + 1 != need(id): return false
	if current == 0: return game.build_pending(station) > 0
	return pending(next_key(station))

func status(id: String) -> Dictionary:
	if not NAMES.has(id): return {"ok":false,"reason":"設備を選んでください"}
	var lv := level(id)
	var key := next_key(id)
	var spec := GameData.recipe_by_id(key)
	var cost: Dictionary = spec.get("in", FacilityDB.def("workbench").cost) if lv < 3 else {}
	var missing := {}
	for it in cost:
		var shortage := int(cost[it]) - int(game.procurement_available(it))
		if shortage > 0: missing[it] = shortage
	var reason := ""
	if lv == 0: reason = "先に作業台を建設"
	elif lv >= 3: reason = "最高レベル"
	elif pending(key): reason = "強化を注文済み"
	return {"id":id, "key":key, "name":NAMES[id], "level":lv, "max_level":3,
		"material_cost":cost.duplicate(), "missing":missing, "effect":spec.get("effect","基本の製作を解放"),
		"ok":reason.is_empty(), "reason":reason}

func request(id: String) -> Dictionary:
	var state := status(id)
	if not state.ok: return state
	var ok: bool = game.request_order(state.key,1)==1
	return {"ok":ok,"reason":"強化を予約しました" if ok else "注文できませんでした"}

func finish(r: Dictionary) -> void:
	if r.to_level != level(r.upgrade)+1: return
	levels[r.upgrade] = r.to_level-1
	game.work_orders.notice("%s が完成しました" % r.name)
	game.director.note("%s が完成しました" % r.name)
