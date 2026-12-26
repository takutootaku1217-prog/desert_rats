class_name CraftDB
extends RefCounted
## Public routes. Saved order IDs are resolved separately from the visible catalog.
const CATEGORIES := ["手作り","設備クラフト","建設・強化"]
## 運搬の依頼（倉庫 ⇄ 作業場）を、同時に引き受ける仲間の数。ほかの仲間は、これまでの仕事（自動の加工の運搬など）を続ける
const TRANSFER_WORKERS := 1
## 運搬の1回に運べる個数（採取の袋と同じ）
const TRANSFER_TRIP := GatherDB.CARRY_MAX
## 手動の制作を、作業場の材料から加工設備の注文にする確認の間隔（秒）
const FEED_SECONDS := 0.5
## 数量の選び方（-1 = 全部）
const QUANTITIES := [1, 5, -1]


static func category_of_recipe(r: Dictionary) -> String:
	if r.id in GameData.HAND_RECIPES: return CATEGORIES[0]
	if r.has("upgrade") or r.out in GameData.PACKED_ITEMS: return CATEGORIES[2]
	return CATEGORIES[1]


## 制作の一覧（加工のレシピ → 建設の順）。{key, kind "recipe"/"build", id, name, cat, in, out, n, time, station, recipe}
static func entries(game = null) -> Array:
	var l: Array = []
	var recipes := GameData.RECIPES.duplicate()
	for key in GameData.UPGRADES: recipes.append(GameData.recipe_by_id(key))
	for r in recipes:
		l.append({"key": r["id"], "kind": "recipe", "id": r["id"], "name": (ItemDB.name_of(int(r["out"])) + "の製作（未設置）") if int(r["out"]) in GameData.PACKED_ITEMS else r["name"], "cat": category_of_recipe(r), "in": r["in"], "out": int(r["out"]),
				"n": int(r["n"]), "time": float(r["time"]), "station": GameData.recipe_station(r), "recipe": r})
	for id in FacilityDB.ids():
		var d: Dictionary = FacilityDB.def(id)
		l.append({"key": "build:" + id, "kind": "build", "id": id, "name": d["name"] + ("の設置" if d.has("packed_item") else ""), "cat": CATEGORIES[2], "in": d["cost"], "out": -1,
				"n": 0, "time": float(d["time"]), "station": String(d["requires"]), "recipe": FacilityDB.recipe_of(id)})
	return l


## 画面に出す分類（エントリのあるものだけ、CATEGORIES の順）
static func categories_in_use() -> Array:
	var used := {}
	for e in entries():
		used[e["cat"]] = true
	var l: Array = []
	for c in CATEGORIES:
		if used.has(c):
			l.append(c)
	return l


static func entries_of(cat: String, game = null) -> Array:
	var l: Array = []
	for e in entries(game):
		if e["cat"] == cat:
			l.append(e)
	return l


static func entry_of(key: String, game = null) -> Dictionary:
	for e in entries(game):
		if e["key"] == key:
			return e
	return {}


## いまの状態の判定。qty = 作る回数（材料の必要数は 回数×1回分）。
## 返す辞書: state（"ok" 作れる／"short" 材料不足／"blocked" 置き場がいっぱい／"locked" 解放待ち／"done" 建設済み／"queued" 建設の依頼中）、
##   rows（材料ごとの {item, need, have, ok, in_storage}）、reason（解放待ち・不可の理由）、hint（何をすれば解放・解決するか）、
##   max_qty（いま作れる最大の回数。建設は 0/1）、max_with_storage（倉庫の材料も作業場へ運べば作れる最大の回数）、source（材料を数えている場所 "作業場"／"倉庫"）、can_transfer（足りない分が倉庫にある）、missing（足りない分 {item: 個数}）。
static func recipe_lock(id: String, game) -> String:
	var upgrades = game.get("workshop_levels")
	return upgrades.locked_reason(id) if upgrades != null else ""


static func evaluate(e: Dictionary, game, qty: int = 1, warehouse := false) -> Dictionary:
	qty = maxi(1, qty)
	var res := {"state": "short", "rows": [], "reason": "", "hint": "", "max_qty": 0, "source": "作業場", "can_transfer": false, "missing": {}}
	if e["kind"] == "build":
		return _evaluate_build(e, game, res)
	if warehouse:
		res["source"]="倉庫＋作業場（仲間が搬入）"
	var st: String = e["station"]
	var maxq := 1000000
	var maxq_all := 1000000                                     # 倉庫の材料も作業場へ運べば、作れる最大の回数
	var missing := {}
	for it in e["in"]:
		var per: int = int(e["in"][it])
		var have: int = game.procurement_available(it) if warehouse else game.workshop_available(it)
		var need: int = per * qty
		var ok: bool = have >= need
		res["rows"].append({"item": it, "need": need, "have": have, "ok": ok, "in_storage": game.storage.count_of(it)})
		maxq = mini(maxq, have / maxi(1, per))
		maxq_all = mini(maxq_all, (have + (0 if warehouse else game.storage.count_of(it))) / maxi(1, per))
		if not ok:
			missing[it] = need - have
	res["material_qty"] = maxi(0,maxq)
	res["material_with_storage"] = maxi(0,maxq_all)
	# 作った物の置き場（倉庫の枠）。いっぱいで入らないなら、作らせない（捨てないため）
	var out: int = int(e["out"])
	var room_ok := true
	if out >= 0:
		var limit: int = game.storage.transform_limit(e["recipe"])
		maxq = mini(maxq, limit)
		maxq_all = mini(maxq_all, limit)
		room_ok = limit >= qty
	res["max_qty"] = maxi(0, maxq)
	res["max_with_storage"] = maxi(0, maxq_all)
	res["missing"] = missing
	if e.kind == "recipe":
		var facility_reason := recipe_lock(e.id, game)
		if not facility_reason.is_empty():
			res["state"] = "locked"
			res["reason"] = facility_reason
			res["hint"] = facility_reason
			res["max_qty"] = 0
			res["max_with_storage"] = 0
			return res
	if st != "" and not game.has_facility(st):
		res["state"] = "locked"
		res["reason"] = "%sが必要" % FacilityDB.name_of(st)
		res["hint"] = "建設で%sを作ると解放される" % FacilityDB.name_of(st)
		return res
	if not missing.is_empty():
		res["state"] = "short"
		var all_in_storage := true
		for it in missing:
			if game.storage.count_of(it) < int(missing[it]):
				all_in_storage = false
		res["can_transfer"] = all_in_storage
		res["hint"] = "倉庫から作業場へ運ぶと作れる" if all_in_storage else "倉庫にも足りない（採取・加工が必要）"
		return res
	if not room_ok:
		res["state"] = "blocked"
		res["reason"] = "選択した全回分の増加重量を予約できません"
		res["hint"] = "1回または少量へ戻すか、保有重量を減らしてください（今は最大%d回）" % maxi(0,maxq)
		return res
	res["state"] = "ok"
	return res


static func _evaluate_build(e: Dictionary, game, res: Dictionary) -> Dictionary:
	var id: String = e["id"]
	res["source"] = "倉庫"
	var missing := {}
	for it in game.build_cost(id):
		var need: int = int(game.build_cost(id)[it])
		var have: int = game.storage.count_of(it)
		res["rows"].append({"item": it, "need": need, "have": have, "ok": have >= need, "in_storage": have})
		if have < need:
			missing[it] = need - have
	res["missing"] = missing
	var reason: String = game.build_blocked_reason(id)
	if reason == "完成":
		res["state"] = "done"
		res["reason"] = "建設済み"
		return res
	if reason == "建設の依頼中":
		res["state"] = "queued"
		res["reason"] = reason
		res["hint"] = "仲間が材料を運んで作る"
		return res
	if reason != "":
		res["state"] = "locked"
		res["reason"] = reason
		res["hint"] = "先に「%s」を用意する" % reason.trim_suffix("が必要")
		return res
	res["max_qty"] = 1
	if not missing.is_empty():
		res["state"] = "short"
		res["hint"] = "材料が集まるまで、依頼して待てる（回収が優先される）"
		return res
	res["state"] = "ok"
	return res

static func is_quarry_trial_pick(e: Dictionary, game) -> bool:
	return e.get("id", "") == "tool_hammer" and game.get_meta("quarry_gather_trial", false)


static func detail_text(e: Dictionary, game) -> String:
	if is_quarry_trial_pick(e, game):
		return "ピッケルを装備すると、岩から一仕事で石%d個を採掘できます。素手で拾えるのは地面の小石と落ち木です。" % GatherDB.QUARRY_TRIAL_PICK_YIELD
	var item: int = int(e["out"])
	var stage := ""
	if e["kind"] == "build":
		var d := FacilityDB.def(e["id"])
		if FacilityDB.packed_item_of(e["id"]) < 0: return String(d["desc"])
		item = FacilityDB.packed_item_of(e["id"])
		stage = "設置段階：倉庫の製作物を1個使用。無ければ材料から製作して設置します。設置済み%d/%d、倉庫の未設置%d個。\n" % [game.base.facility_count(e["id"]),d["max"],game.storage.count_of(item)]
	elif item in GameData.PACKED_ITEMS:
		stage = "製作段階：作業場で未設置品を作り、倉庫へ収納。効果を得るにはBで設置します。\n"
	return stage + ItemDB.effect_text(item)
