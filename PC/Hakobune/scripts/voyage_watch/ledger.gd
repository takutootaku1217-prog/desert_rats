extends RefCounted
## 集計は出発・到着時だけ。製作済みと実際に倉庫が受領した数量は別にする。
## 確保した原料、キャンセル品、倉庫から出し入れしただけの荷は成果にならない。

static func snapshot(game) -> Dictionary:
	var made := {}
	var stored := {}
	for row in game.processing_handoff.records.values():
		if row.cancelled or row.finished < 0:
			continue
		var recipe := GameData.recipe_by_id(row.recipe)
		if recipe.is_empty() or recipe.has("build"):
			continue
		var item: int = recipe.out
		made[item] = int(made.get(item, 0)) + int(row.quantity)
		stored[item] = int(stored.get(item, 0)) + int(row.received)
	var crew := []
	for w in game.workers:
		crew.append({"hp":roundi(w.hp), "fatigue":roundi(w.fatigue)})
	return {
		"made":made, "stored":stored, "crew":crew, "eaten":game.total_eaten,
		"fuel":game.operations.fuel_spent, "repairs":game.base.total_repair,
		"clock":game.processing_handoff.clock,
	}


static func _difference(before: Dictionary, after: Dictionary) -> Dictionary:
	var result := {}
	for item in after:
		var count: int = after[item] - before.get(item, 0)
		if count > 0:
			result[item] = count
	return result


static func _append_goods(lines: Array, brief: Array, counts: Dictionary, label: String) -> void:
	for item in counts:
		var line := "%s　%s ×%d" % [label, ItemDB.name_of(item), counts[item]]
		lines.append(line)
		if brief.is_empty():
			brief.append(line)


## Freeze the in-flight stage here. The crew can deliver while the player
## reads the atlas. Neither that delivery nor an unstarted request belongs
## in the totals for this leg.
static func _in_progress(game) -> Array:
	var out := []
	# incoming は受け取り前と搬送中の両方を含む。担当者ごとに集計すれば、
	# 同じレシピを二人で運ぶときも、それぞれの段階を区別できる。
	var hauling := []
	var fetching := []
	for w in game.workers:
		match w.ai.state:
			CharacterAI.State.HAUL_MOVE: hauling.append(w.ai.haul_recipe)
			CharacterAI.State.HAUL_TAKE: fetching.append(w.ai.haul_recipe)
	var stages := ["加工中","加工待ち","材料を運ぶ途中","材料を取りに行く途中"]
	var groups := [game.processor.active_recipes(),game.processor.orders,hauling,fetching]
	for i in groups.size():
		var names := {}
		for r in groups[i]:
			var build: String = r.get("build","")
			var product: String = FacilityDB.name_of(build) if not build.is_empty() else ItemDB.name_of(r.out)
			names[product] = int(names.get(product,0))+1
		for product in names:
			var jobs: String = "（%d件）" % names[product] if names[product]>1 else ""
			out.append("着いた時は"+product+jobs+"の"+stages[i])
	var deliveries := {}
	for row in game.processing_handoff.records.values():
		if row.cancelled or row.finished<0 or row.received>=row.quantity: continue
		var r := GameData.recipe_by_id(row.recipe)
		if r.is_empty() or r.out<0: continue
		deliveries[r.out] = int(deliveries.get(r.out,0)) + row.quantity - row.received
	# 建設依頼で作った寝床・収納箱や古いセーブには受け渡し番号がない。
	# 受領済みの履歴は推定せず、今この時点で未着の現物だけを補う。
	for lane in game.processor.lanes():
		for j in lane.output.size():
			if j < lane.output_handoffs.size() and lane.output_handoffs[j] > 0: continue
			var product: int = lane.output[j]
			deliveries[product] = int(deliveries.get(product,0)) + 1
	for w in game.workers:
		if w.carrying < 0 or w.carry_source != Inventory.SOURCE_PROCESSING: continue
		# take_output_stack は番号あり・なしを同じ束に混ぜない。
		if not w.carry_handoffs.is_empty(): continue
		deliveries[w.carrying] = int(deliveries.get(w.carrying,0)) + w.carry_n
	for item in deliveries:
		out.append("着いた時は倉庫に未着　%s ×%d" % [ItemDB.name_of(item),deliveries[item]])
	return out


static func finish(game, start: Dictionary, event: String, turned: bool, resumed: bool) -> Dictionary:
	var end := snapshot(game)
	var made := _difference(start.made, end.made)
	var stored := _difference(start.stored, end.stored)
	var eaten: int = end.eaten - start.eaten
	var repairs: int = end.repairs - start.repairs
	var fuel := maxf(0.0, end.fuel - start.fuel)
	var seconds := maxf(0.0, end.clock - start.clock)
	var title := "引き返して停車" if turned else "到着　舟の中の成果"
	if resumed:
		title += "（再開後）"
	var lines := []
	var brief := []
	_append_goods(lines, brief, made, "完成")
	_append_goods(lines, brief, stored, "倉庫へ")
	if eaten > 0:
		lines.append("食事　%d食" % eaten)
		brief.append("食事 %d食" % eaten)
	if repairs > 0:
		lines.append("車体の修理　%d回" % repairs)
	if not event.is_empty():
		lines.append(event)
		brief.append(event)
	for i in game.workers.size():
		var name_: String = game.workers[i].char_name
		var before: Dictionary = start.crew[i]
		var now: Dictionary = end.crew[i]
		if now.hp > before.hp:
			lines.append("%s　体力 %d → %d" % [name_, before.hp, now.hp])
		if now.fatigue < before.fatigue:
			lines.append("%s　疲れ %d → %d" % [name_, before.fatigue, now.fatigue])
	var unfinished := _in_progress(game)
	if not unfinished.is_empty():
		lines.append_array(unfinished)
		if brief.size()<2: brief.append(unfinished.front())
	lines.append("経過 %.0f秒　使った燃料 %.1f" % [seconds, fuel])
	return {
		"title":title, "brief":lines[0] if brief.is_empty() else "　".join(brief.slice(0, 2)),
		"lines":lines, "made":made, "stored":stored, "eaten":eaten, "repairs":repairs,
		"fuel":fuel, "seconds":seconds,
	}


static func _counters(d: Dictionary) -> bool:
	if not d.get("eaten") is int or d.eaten < 0 or not d.get("repairs") is int or d.repairs < 0:
		return false
	if not d.get("fuel") is float or not is_finite(d.fuel) or d.fuel < 0:
		return false
	for key in ["made", "stored"]:
		if not d.get(key) is Dictionary:
			return false
		for item in d[key]:
			if not item is int or item not in GameData.Item.values():
				return false
			if not d[key][item] is int or d[key][item] < 0:
				return false
	return true


static func valid_start(d, crew_count: int) -> bool:
	if not d is Dictionary:
		return false
	if d.is_empty():
		return true
	if not _counters(d) or not d.get("clock") is float or not is_finite(d.clock) or d.clock < 0:
		return false
	if not d.get("crew") is Array or d.crew.size() != crew_count:
		return false
	for row in d.crew:
		if not row is Dictionary:
			return false
		for key in ["hp", "fatigue"]:
			if not row.get(key) is int or row[key] < 0 or row[key] > 100:
				return false
	return true


static func valid_report(d) -> bool:
	if not d is Dictionary:
		return false
	if d.is_empty():
		return true
	if not _counters(d) or not d.get("seconds") is float or not is_finite(d.seconds) or d.seconds < 0:
		return false
	if not d.get("title") is String or not d.get("brief") is String or not d.get("lines") is Array:
		return false
	return not d.lines.is_empty() and d.lines.all(func(line): return line is String)
