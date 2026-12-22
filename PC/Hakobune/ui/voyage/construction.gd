extends RefCounted
## The installation plan is live. A removal quote is *not* live, so the
## player always accepts exactly the slot and free space they inspected.
const B = preload("res://ui/voyage/brass.gd")
const Layout = preload("res://ui/voyage/compartments.gd")
const Plan = preload("res://ui/craftdesk/plan.gd")
const ORDER := ["parallel_bench","workbench","supply_cache","bed","cargo_rack","storage_upgrade"]
const NAMES := ["加工台の増設","ワークベンチ","物資庫","寝床","収納ボックス","収納の補強"]
const SLATE := Color("193440")
const LINE := Color("42606b")
const ROWS := 7
var host
var g
var body: Panel
var catalog: Panel
var curtain: ColorRect
var rows := {}
var detail := {}
var cost := []
var plan
var chosen := "parallel_bench"
var built := ""
var entry: Dictionary
var recipes := []
var links := []
var page := 0
var info: Label
var prev: Button
var more: Button
var ticket := {}
var slot_keys: Array[Button] = []
var pack := {}
var flash_until := 0

static func caption(p: Control, s: String, x: int, y: int, w: int, h: int = 32, px: int = 18, tint := B.IVORY) -> Label:
	var t := B.text(s,px,tint)
	t.clip_text = true
	B.put(p,t,Rect2(x,y,w,h))
	return t

static func flow_text(t: Label) -> Label:
	t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	t.add_theme_constant_override("line_spacing",0)
	return t

static func button(p: Control, s: String, key: String, cb: Callable, x: int, y: int, w: int, tone := "sea", px: int = 18) -> Button:
	return B.put(p,B.button(s,key,cb,tone,px),Rect2(x,y,w,46))

static func icon(p: Control, x: int, y: int, size: int) -> TextureRect:
	var a := TextureRect.new()
	a.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	a.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	a.mouse_filter = Control.MOUSE_FILTER_IGNORE
	a.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	return B.put(p,a,Rect2(x,y,size,size))

static func ink(t: Label, tint: Color) -> void:
	t.add_theme_color_override("font_color",tint)

func setup(h, parent: Control) -> void:
	host=h
	g=h.game
	var shell := B.board(parent,Rect2(17,14,1246,692))
	caption(shell,"舟の設備",26,13,185,50,26,B.GOLD)
	button(shell,"部屋の配置","inside",_layout,600,16,178,"plain")
	button(shell,"持ち物","load",_bag,790,16,134,"plain")
	button(shell,"作れる物","work",_catalog,936,16,139)
	button(shell,"戻る  Esc","back",_back,1087,16,140,"plain")
	body = B.board(shell,Rect2(18,76,1210,596),LINE,Color("132a34"))
	var left := B.board(body,Rect2(0,0,320,596),LINE,SLATE)
	caption(left,"設備を選ぶ",18,9,180,38,21,B.GOLD)
	caption(left,"設置 / 上限",206,12,108,35,17,B.MUTED)
	for i in ORDER.size():
		var id: String = ORDER[i]
		var b: Button = B.put(left,B.button("","",_select.bind(id)),Rect2(12,60+87*i,296,78))
		icon(b,10,13,50).texture = GameData.item_tex(FacilityDB.packed_item_of(id))
		caption(b,NAMES[i],70,6,173,32,19)
		var n := caption(b,"",239,6,49,32,18,B.GOLD)
		var state := caption(b,"",70,38,220,31,17)
		rows[id] = {"b":b,"n":n,"state":state}
	var center := B.board(body,Rect2(332,0,448,596),LINE,SLATE)
	detail.title = caption(center,"",18,15,416,40,23,B.GOLD)
	detail.effect = flow_text(caption(center,"",18,61,412,64,19))
	detail.method = caption(center,"",18,140,412,34,17,B.MUTED)
	var needs := B.board(center,Rect2(14,186,420,158),LINE,B.DARK)
	detail.note = caption(needs,"",14,6,190,30,17,B.GOLD)
	caption(needs,"倉庫",221,6,56,30,16,B.MUTED)
	detail.amount = caption(needs,"使える数 / 必要",281,6,132,30,16,B.MUTED)
	for i in 2:
		var y := 41+54*i
		var row := B.put(needs,Control.new(),Rect2(8,y,404,49)) as Control
		cost.append({"row":row,"icon":icon(row,2,5,40),"title":caption(row,"",49,0,160,48,17),
				"total":caption(row,"",216,0,52,48),"have":caption(row,"",277,0,127,48,19)})
	detail.help = flow_text(caption(center,"",19,352,410,75,17,B.MUTED))
	detail.ask = button(center,"設置を頼む","plus",_ask,16,441,232,"gold")
	detail.to_f = button(center,"材料と入手先","work",_craft,258,441,174)
	detail.cancel = button(center,"依頼を取り消す","minus",_cancel,16,501,185,"plain",17)
	detail.status = flow_text(caption(center,"",213,496,223,62,16,B.IVORY))
	detail.flash = caption(center,"",17,554,418,33,16,B.MINT)
	var side := B.board(body,Rect2(792,0,418,596),LINE,SLATE)
	detail.location = caption(side,"",17,12,391,38,20,B.GOLD)
	plan = B.put(side,Layout.new(),Rect2(7,58,404,208))
	plan.mouse_filter = Control.MOUSE_FILTER_IGNORE
	detail.space = caption(side,"",17,277,388,35,19)
	detail.spares = caption(side,"",17,319,388,35,18,B.MINT)
	detail.advice = flow_text(caption(side,"",17,360,383,86,18,B.MUTED))
	detail.send_back = button(side,"完成品を倉庫へ1個運ぶ","load",_send_back,18,398,381,"gold",17)
	detail.send_back.hide()
	detail.uninstall = button(side,"取り外しを確認","small",_review,18,459,380,"plain")
	flow_text(caption(side,"外した設備は完成品で倉庫に戻ります。もう一度置く時は材料がいりません。",18,512,383,72,17,B.MUTED))
	_build_catalog(shell)
	_build_confirmation(parent)
	_select(chosen)

func _layout() -> void:
	host.close()
	g.room_ui.open()

func _bag() -> void:
	host.close()
	g.inventory_ui.open()

func _craft() -> void:
	_open_recipe("build:"+chosen)

func _open_recipe(id: String) -> void:
	host.close()
	g.craft_ui.open_entry(id)

func _select(id: String) -> void:
	chosen = id
	built = ""
	entry = CraftDB.entry_of("build:"+id,g)
	detail.flash.text = ""
	refresh()

func _flash(s: String, tint := B.MINT) -> void:
	detail.flash.text = s
	ink(detail.flash,tint)
	flash_until = Time.get_ticks_msec()+4100

func _ask() -> void:
	if g.request_build(chosen):
		_flash("設置を1件頼みました。仲間におまかせ！")
	else: _flash(g.build_blocked_reason(chosen),B.ALERT)
	refresh()

func _send_back() -> void:
	var item := FacilityDB.packed_item_of(chosen)
	if g.workshop_available(item)>0 and g.request_transfer(item,1,"to_storage")==1:
		_flash("完成品を1個、倉庫に運ぶよう頼みました。")
	else: _flash("倉庫へ運べる完成品がありません。",B.ALERT)
	refresh()

func _cancel() -> void:
	if g.cancel_build(chosen):
		var kit: bool = FacilityDB.def(chosen).has("pack_recipe") and g.packed_in_transit(FacilityDB.packed_item_of(chosen))>0
		_flash("設置を中止。作りかけの品は完成後に倉庫へ。" if kit else "待っていた依頼を1件取り消しました。")
	else: _flash("すでに仲間が引き受けています。",B.ALERT)
	refresh()

func _back() -> void:
	if not step_back(): host.close()

func dismiss() -> void:
	_end_review()
	catalog.hide()
	body.show()
	detail.flash.text = ""

func step_back() -> bool:
	if curtain.visible:
		_end_review()
		return true
	if catalog.visible:
		catalog.hide()
		body.show()
		refresh()
		return true
	return false

func refresh() -> void:
	if curtain.visible: return
	if catalog.visible:
		_draw_catalog()
		return
	if g.base == null or g.processor == null: return
	for id in ORDER:
		var r: Dictionary = rows[id]
		var n: int = g.base.facility_count(id)
		var q: int = g.build_pending(id)
		r.n.text = "%d / %d" % [n,FacilityDB.max_of(id)]
		B.dress(r.b,"","on" if chosen==id else "plain")
		var state: String = g.build_blocked_reason(id)
		var tint := B.ALERT
		if q:
			state = "設置の依頼 %d件" % q
			tint = B.GOLD
		elif n >= FacilityDB.max_of(id):
			state = "設置済み"
			tint = B.MINT
		elif state == "":
			state = "完成品あり" if Plan.ready_packs(g,id) else ("追加できます" if n else "新しく置けます")
			tint = B.IVORY
		r.state.text = ("▶ " if id == chosen else "") + state
		ink(r.state,tint)
	var d := FacilityDB.def(chosen)
	var room: String = g.base.room_slot(d.room)
	var sig := str([chosen,room,g.room_layout,g.base.built,g.storage.capacity_bonus])
	if sig != built:
		built = sig
		plan.visible = not room.is_empty()
		if plan.visible: plan.show_layout(g,room)
	detail.title.text = d.name
	detail.location.text = "設置する部屋　"+Plan.station(g,entry)+("が必要" if room.is_empty() else "")
	var count: int = g.base.facility_count(chosen)
	var pending: int = g.build_pending(chosen)
	var waiting: int = g.build_queue.count(chosen)
	var full: bool = count>=d.max
	var pack_id := FacilityDB.packed_item_of(chosen)
	var spare := Plan.ready_packs(g,chosen)
	var cap: int = g.storage.max_weight()
	detail.space.text = "積載　%d / %d" % [g.storage.current_weight(),cap]
	detail.effect.text = d.desc
	if d.has("capacity_bonus"):
		if not full:
			detail.effect.text = "荷物をもっと積めます。\n積載の上限　%d → %d （＋%d）" % [cap,cap+d.capacity_bonus,d.capacity_bonus]
		else:
			detail.effect.text = "今の積載のうち、%d台で＋%dを支えています。" % [count,count*d.capacity_bonus]
	elif chosen=="parallel_bench":
		detail.effect.text = "加工台　1台 → 2台　　同時に2人で作業\n注文を分けられます。材料は同じです。"
	detail.spares.text = "倉庫の完成品 %d　追加に使える数 %d" % [g.storage.count_of(pack_id),spare]
	detail.uninstall.disabled = not count
	detail.uninstall.text = "取り外しを確認" if count else "まだ置いていません"
	detail.cancel.disabled = not waiting
	detail.status.text = "頼んだ仕事はありません"
	if pending:
		detail.status.text = "待ち %d件　作業中 %d件" % [waiting,pending-waiting]
		if not waiting: detail.status.text += "\n引き受け後は中止できません"
		elif d.has("pack_recipe") and g.packed_in_transit(pack_id)>0: detail.status.text += "\n完成品を用意しています"
	if Time.get_ticks_msec()>flash_until: detail.flash.text = ""
	detail.send_back.hide()
	detail.advice.size.y = 86
	if pending<=0 or not _underway(d,pack_id,waiting):
		var needs_kit := _draw_cost(d,spare,full,pack_id,waiting)
		if not full and spare==0: _check_bench(pack_id,waiting,d,needs_kit)
		if pending>0 and not detail.ask.disabled:
			detail.ask.text = "もう1台頼む"

# The workshop stock belongs to the player but cannot be used for an
# installation until the crew actually carry it back to the hold.
func _check_bench(item: int, waiting: int, d: Dictionary, needs_kit: bool) -> void:
	var at_bench: int = g.workshop_count(item)
	var on_way: int = g._queued_transfer(item,"to_storage")
	for w in g.workers:
		if w.ai.state==CharacterAI.State.XFER_MOVE and w.carrying==item and w.ai.xfer_dir=="to_storage":
			on_way += w.carry_n
	if not at_bench and not on_way: return
	var free: int = g.workshop_available(item)
	var locked: bool = not g.facility_unlocked(chosen)
	if g.base.room_slot(d.room).is_empty(): return
	# The only kit may already be committed to the waiting installation.
	# Keep the cost of an additional request separate from that kit.
	if waiting>0 and g.build_blocked_reason(chosen).is_empty() and not needs_kit:
		detail.spares.text = "作業場に %d個　倉庫に戻す予定 %d個" % [at_bench,on_way]
		detail.advice.text = "先の依頼には完成品を使います。仲間が倉庫に戻し、設置します。"
		detail.note.text = "追加する場合の材料"
		detail.help.text = "すでに頼んだ分の材料はいりません。上の材料はもう1台頼む時だけ必要です。"
		detail.status.text = "設置待ち %d件\n完成品を戻します" % waiting
		return
	detail.amount.text = "使える数 / 必要"
	detail.method.text = "完成品を倉庫に戻せば、材料はいりません"
	detail.note.text = "設置する完成品"
	cost[1].row.hide()
	var row: Dictionary = cost[0]
	row.row.show()
	row.title.text = ItemDB.name_of(item)
	row.icon.texture = GameData.item_tex(item)
	row.total.text = str(g.storage.count_of(item))
	row.have.text = "0 / 1"
	ink(row.have,B.ALERT)
	detail.spares.text = "作業場に %d個　倉庫に戻す予定 %d個" % [at_bench,on_way]
	if free>0 and not on_way and not locked:
		detail.advice.text = "材料は使いません。仲間が完成品を取りに行きます。"
		detail.help.text = "設置を頼むと、仲間が倉庫に戻してから使います。"
		if not detail.ask.disabled: detail.ask.text = "戻して設置"
	elif free>0 and not on_way and locked:
		detail.advice.size.y = 34
		detail.advice.text = "作業場から倉庫へ運ぼう"
		detail.send_back.show()
		detail.help.text = "作業場の完成品はそのまま設置できません。右から倉庫に運ぶよう頼めます。"
	elif on_way:
		detail.advice.text = "仲間が運んでくれます。進み具合は「持ち物」から確認できます。"
		detail.help.text = "倉庫へ運ぶ予定です。届くまで待ちましょう。"
	else:
		detail.advice.text = "「持ち物」で作業場の完成品を確認できます。"
		detail.help.text = "完成品は作業場で取り置き中です。"
	if locked:
		detail.help.text += "　届けばそのまま置けます。"

# Show the committed kit or materials, not a hypothetical second bill.
# Keep the normal projection while an additional unit can be requested.
func _underway(d: Dictionary, pack_id: int, waiting: int) -> bool:
	var recipe := {}
	var phase := ""
	var making := false
	for w in g.workers:
		var job: Dictionary = w.ai.haul_recipe
		if job.get("build","")!=chosen and not (job.get("build_request",false) and job.get("out",-1)==pack_id): continue
		if w.ai.state not in [CharacterAI.State.HAUL_TAKE,CharacterAI.State.HAUL_MOVE]: continue
		recipe = job
		phase = w.char_name+("が取りに行っています" if w.ai.state==CharacterAI.State.HAUL_TAKE else "が運んでいます")
		break
	for queue in [g.processor.orders,g.processor.active_recipes()]:
		for job in queue:
			if job.get("build","")!=chosen and not (job.get("build_request",false) and job.get("out",-1)==pack_id): continue
			recipe = job
			phase = "材料が届きました。加工を待っています"
			for lane in g.processor.lanes():
				if lane.current==job:
					making = true
					phase = "設置中" if job.time<=0 else "加工中　%d％" % int(100*lane.progress/job.time)
					if is_instance_valid(lane.worker): phase = lane.worker.char_name+"　"+phase
	var on_shelf: bool = phase.is_empty() and waiting>0 and AutoCraftGuard.available(g,pack_id)>0
	if on_shelf:
		recipe = FacilityDB.installation_recipe(chosen)
		phase = "完成品を運ぶ人を待っています"
	if phase.is_empty(): return false
	detail.status.text = phase
	if g.build_blocked_reason(chosen).is_empty(): return false
	var kit: bool = recipe["in"].has(pack_id)
	detail.method.text = phase
	detail.note.text = "設置する完成品" if kit else "この仕事の材料"
	detail.amount.text = "使える数 / 必要" if on_shelf else "確保 / 必要"
	var items: Array = recipe["in"].keys()
	for i in cost.size():
		var r: Dictionary = cost[i]
		r.row.visible = i<items.size()
		if not r.row.visible: continue
		var item: int = items[i]
		var n: int = recipe["in"][item]
		r.title.text = ItemDB.name_of(item)
		r.icon.texture = GameData.item_tex(item)
		r.total.text = str(g.storage.count_of(item))
		r.have.text = "%d / %d" % [n,n]
		ink(r.have,B.MINT)
	detail.help.text = "倉庫から完成品を運び、材料を使わずに置きます。" if kit else "材料を確保しました。追加の材料は必要ありません。"
	detail.advice.text = "設置を取り消しても、作り始めた品は倉庫に残ります。" if waiting>0 and d.has("pack_recipe") else "仲間が引き受けました。別の画面を開いても依頼は残ります。"
	if on_shelf:
		detail.advice.text = "運び始めるまでは、下のボタンで依頼を取り消せます。"
		detail.status.text = "設置待ち　%d件" % waiting
	elif making: detail.status.text = "仲間が作業中です"
	elif not waiting: detail.status.text = "引き受け後は中止できません"
	detail.ask.disabled = true
	detail.ask.text = "依頼済み"
	return true

func _draw_cost(d: Dictionary, spare: int, full: bool, pack_id: int, waiting: int) -> bool:
	detail.amount.text = "使える数 / 必要"
	var ev := CraftDB.evaluate(entry,g,1,true)
	Plan.project_build(g,entry,ev)
	var ready: bool = spare>0
	var locked: bool = ev.state in ["locked","done","queued"]
	var hint := "使える数は、倉庫から仲間の取り置きと同じ設備の先の注文を引いた数です。"
	var action := "完成品を置く" if ready else "作って設置"
	var made: bool = ready or ev.has("pack_wait")
	var pre: String = FacilityDB.name_of(d.requires) if d.requires else "手作業"
	var secs := Plan.seconds(g,entry)
	if locked:
		ev.rows.clear()
		for item in d.cost:
			var available := AutoCraftGuard.available(g,item)
			ev.rows.append({"item":item,"need":d.cost[item],"have":available,"ok":available>=d.cost[item]})
		made = false
		secs = GameData.recipe_by_id(d.pack_recipe).time if d.has("pack_recipe") else d.time
	detail.note.text = "完成品を使います" if made else ("1台分の材料" if locked else "次の1台の材料")
	detail.method.text = "完成品を運ぶだけで置けます" if made else "%s　基本の加工 %.1f秒 ＋ 運搬" % [pre,secs]
	for i in cost.size():
		var row: Dictionary = cost[i]
		row.row.visible = i<ev.rows.size()
		if not row.row.visible: continue
		var r: Dictionary = ev.rows[i]
		row.title.text = ItemDB.name_of(r.item)
		row.icon.texture = GameData.item_tex(r.item)
		row.total.text = str(g.storage.count_of(r.item))
		row.have.text = "%d / %d" % [r.have,r.need]
		ink(row.have,B.MUTED if locked else (B.MINT if r.ok else B.ALERT))
		row.title.tooltip_text = row.title.text
	var lead := "頼んだ後は仲間が運んで設置します。ほかの仕事が先に材料を使うこともあります。"
	if locked:
		hint = "上の数は倉庫の残りから取り置きを引いた数です。運び出した材料を含みません。"
		action = ev.reason
		if full:
			action = "設置済み"
			lead = "設置できる数に達しました。新たに材料を使う必要はありません。"
		elif ev.state=="queued":
			action = "依頼済み"
			lead = "材料がそろい、運ぶ人の手が空くと作業が進みます。"
			if waiting and g.packed_in_transit(pack_id)>0:
				lead = "設置を取り消しても、仲間が作り始めた完成品は倉庫に残ります。"
		else:
			lead = ev.hint+"か、倉庫に完成品を用意してください。"
			if g.base.room_slot(d.room)=="": lead = "「部屋の配置」で先に"+Plan.station(g,entry)+"を用意してください。"
			elif g.workshop_available(pack_id)>0: lead = "作業場の完成品を「持ち物」で倉庫に戻そう。"
	elif ev.state=="short" or (not ready and not g.has_facility(d.requires)):
		action = "先に頼む"
		lead = "足りない分は届くまで待ちます。材料は仕事を引き受けた時に取り置きます。"
		if ev.has("pack_wait"): lead = ev.pack_wait
		elif not g.has_facility(d.requires): lead = "完成品は先の注文分です。追加には"+pre+"か、もう1台分の完成品が必要です。"
		else:
			for item in ev.missing:
				if g.workshop_available(item)>0:
					lead = ItemDB.name_of(item)+"は作業場にもあります。「持ち物」で倉庫に戻そう。"
					break
	detail.help.text = lead
	detail.advice.text = hint
	detail.ask.disabled = locked
	detail.ask.text = action
	return made

func _build_catalog(p: Control) -> void:
	catalog = B.board(p,body.get_rect(),LINE,SLATE)
	catalog.hide()
	for e in CraftDB.entries(g):
		if e.kind=="recipe": recipes.append(e)
	caption(catalog,"作れる物と必要な設備",22,11,382,48,21,B.GOLD)
	caption(catalog,"選ぶと仕事場で詳しく見られます",376,11,455,48,17,B.MUTED)
	button(catalog,"設備の一覧へ","back",_back,979,12,212,"plain")
	for i in ROWS:
		var k: Button = B.put(catalog,B.button("","",_link.bind(i),"plain"),Rect2(18,68+i*66,1174,60))
		links.append({"key":k,"tex":icon(k,10,6,48),"title":caption(k,"",72,5,226,50,18,B.GOLD),
				"cost":caption(k,"",302,5,391,50,17),"station":caption(k,"",703,5,166,50,17,B.MUTED),
				"state":caption(k,"",874,5,286,50,17)})
	prev = button(catalog,"前へ","back",_flip.bind(-1),18,537,153,"plain")
	info = caption(catalog,"",572,536,120,46)
	more = button(catalog,"次へ","go",_flip.bind(1),1037,537,154,"plain")

func _catalog() -> void:
	body.hide()
	catalog.show()
	_draw_catalog()

func _flip(n: int) -> void:
	page = clampi(page+n,0,floori((recipes.size()-1.0)/ROWS))
	_draw_catalog()

func _link(i: int) -> void:
	if page*ROWS+i < recipes.size(): _open_recipe(recipes[page*ROWS+i].key)

func _draw_catalog() -> void:
	prev.disabled = page==0
	more.disabled = (page+1)*ROWS >= recipes.size()
	info.text = "%d / %d" % [page+1,ceili(float(recipes.size())/ROWS)]
	var pending := ProductionPlan.requested_inputs(g,true)
	var busy := {}
	if g.processing_handoff!=null:
		for job in g.processing_handoff.records.values():
			if job.stored<0 and not job.cancelled: busy[job.recipe]=true
	for i in ROWS:
		var r: Dictionary = links[i]
		var j := page*ROWS+i
		r.key.visible = j<recipes.size()
		if not r.key.visible: continue
		var e: Dictionary = recipes[j]
		var ev := Plan.display(g,e,1,pending,busy.has(e.id))
		var needs := PackedStringArray()
		for item in e["in"]: needs.append(ItemDB.name_of(item)+" ×"+str(e["in"][item]))
		r.title.text = ItemDB.name_of(e.out)+" ×"+str(e.n)
		r.tex.texture = GameData.item_tex(e.out)
		r.cost.text = "　".join(needs)
		r.station.text = Plan.station(g,e)
		var mode := ""
		if g.refill_settings.has(e.out):
			mode = "　補充あり" if g.refill_settings[e.out].enabled else "　補充なし"
		r.state.text = {"locked":"準備が必要","blocked":"空きが必要","done":"舟にあります"}.get(ev.state,ev.caption)+mode+"　▶"
		ink(r.state,B.MINT if ev.state in ["done","ok"] else B.GOLD if ev.state=="queued" else B.ALERT)
		r.key.tooltip_text = GameData.recipe_text(e.recipe)+"　"+str(ev.reason)

func _build_confirmation(p: Control) -> void:
	curtain = ColorRect.new()
	curtain.color = Color("07131fcb")
	B.put(p,curtain,Rect2(0,0,1280,720))
	curtain.hide()
	var dialog := B.board(curtain,Rect2(278,107,724,506))
	pack.title = caption(dialog,"",26,17,679,47,24,B.GOLD)
	caption(dialog,"取り外す場所を選ぶ",26,70,240,46,18)
	for i in 3:
		slot_keys.append(button(dialog,"", "",_quote.bind(i),252+i*147,70,136,"plain"))
	flow_text(caption(dialog,"この1台の効果がなくなり、完成品が1個倉庫に戻ります。材料には戻りません。もう一度置く時はこの完成品を使えます。",26,126,672,78,18))
	var meter := B.board(dialog,Rect2(23,209,678,124),LINE,SLATE)
	pack.total = caption(meter,"",16,12,644,42,19)
	pack.cap = caption(meter,"",16,65,644,42,21,B.MINT)
	pack.help = flow_text(caption(dialog,"",25,342,675,78,18))
	button(dialog,"やめる   Esc","back",_end_review,24,435,174,"plain")
	button(dialog,"今の状態で再確認","request",_again,212,435,202)
	pack.apply = button(dialog,"1台を倉庫へ戻す","minus",_apply,428,435,272,"danger")

func _review() -> void:
	if g.base.facility_count(chosen)<=0: return
	curtain.show()
	pack.title.text = FacilityDB.name_of(chosen)+"の取り外し"
	_quote(int(g.base.built[chosen][0]))

func _again() -> void:
	_quote(pack.slot)

func _quote(pos: int) -> void:
	pack.slot = pos
	for i in slot_keys.size():
		var key := slot_keys[i]
		key.visible = i<FacilityDB.max_of(chosen)
		key.disabled = i not in g.base.built.get(chosen,[])
		B.dress(key,"check" if i==pos else "","on" if i==pos else "plain")
		key.text = "場所 %d" % [i+1] if not key.disabled else "空き"
	ticket = g.facility_pack_request(chosen,pos)
	var m: Dictionary = ticket if not ticket.is_empty() else FacilityPacking.measure(g,chosen,pos)
	var weight: int = g.storage.item_weight(m.item)
	var after: int = m.owned+m.reserved+weight
	pack.total.text = "今の荷物 %d　＋　予約 %d　＋　戻す品 %d" % [m.owned,m.reserved,weight]
	pack.cap.text = "取り外した後　%d / %d　（今の上限 %d）" % [after,m.after,m.before]
	ink(pack.cap,B.MINT if after<=m.after else B.ALERT)
	pack.apply.disabled = ticket.is_empty()
	ink(pack.help,B.ALERT if ticket.is_empty() else B.IVORY)
	pack.help.text = g.facility_pack_reason(chosen,pos) if ticket.is_empty() else "場所 %d の1台だけを取り外しますか？" % [pos+1]

func _apply() -> void:
	pack.apply.disabled = true
	if ticket.is_empty() or not g.pack_facility(ticket):
		pack.help.text = "荷物や使い方が変わったため、取り外しませんでした。「今の状態で再確認」を押してください。"
		ink(pack.help,B.ALERT)
		ticket.clear()
		return
	_end_review()
	_flash("完成品を1個、倉庫に戻しました。")
	refresh()

func _end_review() -> void:
	curtain.hide()
	g.cancel_facility_pack()
	ticket.clear()
