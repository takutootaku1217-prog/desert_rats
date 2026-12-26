extends RefCounted
const Plan:=preload("res://ui/craftdesk/plan.gd")
## Receipt text still used by the vehicle comparison.
static func state(g, recipe: String) -> String:
	if g.processing_handoff == null: return ""
	var stage := 0
	for row in g.processing_handoff.records.values():
		if row.recipe != recipe or row.cancelled or row.stored >= 0: continue
		if row.finished >= 0: return "完成！ 倉庫へ運ぶところ"
		if row.started >= 0: stage = 3
		elif row.materials >= 0: stage = maxi(stage, 2)
		else: stage = maxi(stage, 1)
	if stage == 3:
		for lane in g.processor.lanes():
			if lane.current.get("id") != recipe: continue
			if not is_instance_valid(lane.worker): return "加工の担当を待っています"
			var pct := floori(100.0 * float(lane.progress) / maxf(0.01,lane.current.time))
			return "%sが製作中　%d%%" % [lane.worker.char_name,pct]
		return "仲間が作っています"
	if stage == 2:
		if Plan.worker_names(g,GameData.Job.PROCESS) == "担当なし": return "作る仲間を決めよう"
		if g.base.fuel < g.workshop_levels.fuel(GameData.recipe_by_id(recipe)): return "給油しよう"
		return "材料が届きました。順番待ち"
	if stage == 1:
		if g.processor.manual_status(recipe).incoming > 0: return "材料を運んでいます"
		return Plan.status(g,recipe)
	return ""
