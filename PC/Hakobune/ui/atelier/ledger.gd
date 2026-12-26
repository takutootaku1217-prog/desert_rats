extends RefCounted
## A pending unit leaves the queue when a worker commits. Only count tickets
## in their current physical stage. Components keep the parent label.
var g
var desk
var rows:Dictionary

func _init(owner):
	g=owner.game
	desk=owner

func touch(key:String) -> Dictionary:
	if not rows.has(key):
		rows[key]={"key":key,"name":desk.catalog.title(key),"n":0,"waiting":0,"stage":0,"p":0.0,
			"label":"順番待ち","paused":false,"who":"","editable":false}
	return rows[key]

func stage(r:Dictionary, n:int, label:String, p:float, who:="", count:=true) -> void:
	if r.is_empty():return
	var parent:String=r.get("component_for","")
	var key:String=g.work_orders.key_of(parent if parent else r.id)
	if parent and not rows.has(key):key=g.work_orders.key_of(r.id)
	var line:=touch(key)
	if count and (not parent or key!=parent):
		line.n+=int(r.n) if r.id=="smelt_batch" else 1
	if n>=line.stage:
		line.label=(desk.catalog.title(r.id)+"　" if parent and key==parent else "")+label
		line.p=clampf(p,0.0,1.0)
		line.stage=n
		line.who=who

func collect() -> Array:
	rows={}
	var pending:Dictionary=g.work_orders.pending()
	for key in g.work_orders.keys():
		var line:=touch(key)
		line.n=pending[key]
		line.waiting=line.n
		line.editable=true
		line.paused=g.work_orders.paused(key)
		if line.paused:line.label="保留中"
		elif not key.begins_with("build:") and g.workshop_levels.locked_reason(key):
			line.label="設備の完成待ち" if g.workshop_levels.awaiting_grade(key) else g.workshop_levels.locked_reason(key)
		else:
			var cost: Dictionary=g.build_cost(key.trim_prefix("build:")) if key.begins_with("build:") else GameData.recipe_by_id(key)["in"]
			var plan=g.work_orders.estimate(cost)
			if not plan.missing.is_empty():line.label="不足　"+plan.raw_shortage()
			elif not plan.steps.is_empty():line.label="材料を準備中"
			elif not plan.incoming.is_empty():line.label="材料の到着待ち"
			elif not key.begins_with("build:"):
				var r:=GameData.recipe_by_id(key)
				if g.base.fuel<g.workshop_levels.fuel(r):line.label="燃料補給待ち"
				elif g.storage.transform_limit(r)<=0:line.label="積載の空き待ち"
	for index in g.work_orders.hand_work:
		var q:Dictionary=g.work_orders.hand_work[index]
		var spec:=GameData.recipe_by_id(q.id)
		stage(spec,3,"手作り中",q.get("hand_time",0.0)/spec.time,g.workers[index].char_name,false)
	for w in g.workers:
		if w.ai.state in [CharacterAI.State.HAUL_TAKE,CharacterAI.State.HAUL_MOVE]:
			var r:Dictionary=w.ai.haul_recipe
			if r.is_empty():continue
			var parts:=PackedStringArray()
			for it in r["in"]:parts.append(ItemDB.name_of(it))
			stage(r,1,"・".join(parts)+"を運搬",0.12,w.char_name)
			if w.ai.state==CharacterAI.State.HAUL_TAKE and not r.has("build") and not r.has("component_for") and r.get("player_order",false):
				touch(g.work_orders.key_of(r.id)).editable=true
	for r in g.processor.orders:
		stage(r,2,"加工待ち",0.28)
		if r.get("manual",false) and not r.has("component_for"):touch(g.work_orders.key_of(r.id)).editable=true
	for lane in g.processor.lanes():
		if lane.current.is_empty():continue
		var op:Dictionary=lane.current
		var task:="強化中" if op.has("upgrade") else ("設置中" if op.has("build") else "加工中")
		stage(op,3,task,0.3+0.6*lane.progress/maxf(0.01,op.time),lane.worker.char_name if is_instance_valid(lane.worker) else "")
	if g.processing_handoff:
		for record in g.processing_handoff.records.values():
			if record.cancelled or record.finished<0 or record.stored>=0:continue
			stage(GameData.recipe_by_id(record.recipe),4,"倉庫へ運搬",0.95)
	return rows.values()
