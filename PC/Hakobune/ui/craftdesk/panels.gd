extends RefCounted
## Controls for the ordinary game's F menu and crew equipment cards.
const Compare := preload("res://ui/craftdesk/comparison.gd")
const Plan := preload("res://ui/craftdesk/plan.gd")
const Faces := preload("res://scripts/crew_side.gd")
const I := GameData.Item
const EDGE := Color("497878")
const DEEP := Color("0e252a")
const Chimes := preload("res://scripts/voyage_watch/chimes.gd")
static var reward_chime: AudioStreamWAV

## Short confirmation, local to the control that changed. A quieter and
## higher-pitched version of the machine bell cannot interrupt an incident.
static func acknowledge(node: Control, chime := true) -> void:
	if not node.is_inside_tree(): return
	var glow := node.create_tween()
	glow.tween_property(node,"modulate",Color.WHITE,0.42).from(Color(1.5,1.38,1.18))
	if not chime or DisplayServer.get_name() == "headless": return
	if not reward_chime: reward_chime = Chimes.render("clear")
	var bell := AudioStreamPlayer.new()
	bell.volume_db = -17.0
	bell.pitch_scale = 1.33
	bell.stream = reward_chime
	node.add_child(bell)
	bell.finished.connect(bell.queue_free)
	bell.play()

## Move the lettering down within the pressed face. Symmetric inset keeps
## the hit area fixed, even when a job row is a tight fit.
static func inset(b: Button) -> void:
	var face := b.get_theme_stylebox("pressed").duplicate() as StyleBoxFlat
	if face == null: return
	face.content_margin_top += 2
	face.content_margin_bottom -= 2
	b.add_theme_stylebox_override("pressed",face)

static func line(parent: Control, text: String, size := 17, color := UIKit.C_TEXT, width := 0) -> Label:
	var l := UIKit.lbl(text,size,color,width)
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	if width: l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	parent.add_child(l)
	return l

static func button(parent: Control, title: String, cb: Callable, primary := false, width := 0) -> Button:
	var b := UIKit.button(title, cb)
	b.alignment = HORIZONTAL_ALIGNMENT_CENTER
	b.add_theme_font_size_override("font_size",17)
	b.custom_minimum_size = Vector2(width,44)
	UIKit.prompt(b,primary)
	inset(b)
	parent.add_child(b)
	return b

static func band(parent: Control, pad := 8) -> VBoxContainer:
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", UIKit.box(DEEP,EDGE,1,pad))
	parent.add_child(panel)
	var col := VBoxContainer.new()
	panel.add_child(col)
	return col

static func horizontal(parent: Control, gap := 6) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation",gap)
	parent.add_child(row)
	return row

static func metrics(parent: Control, report: Dictionary, size := 16, current_only := false) -> void:
	var grid := GridContainer.new()
	grid.columns = 2 if current_only else 5
	grid.add_theme_constant_override("h_separation",7)
	grid.add_theme_constant_override("v_separation",4)
	parent.add_child(grid)
	for row in report.rows:
		line(grid,row.name,size).size_flags_horizontal = Control.SIZE_EXPAND_FILL
		if current_only:
			line(grid,row.to,size,UIKit.MINT).horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			continue
		line(grid,row.from,size,UIKit.C_DIM).horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		line(grid,"→",size,UIKit.C_DIM)
		line(grid,row.to,size,row.color).horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		line(grid,row.delta,size,row.color).horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT

static func locked_station(host, id: String) -> void:
	var g = host.game
	var which := "workbench" if id == "tool_pick" else "furnace"
	var info: Dictionary = g.quarry_upgrades.status(which)
	if info.level > 0: return
	var tile := band(host._detail,6)
	var needed := PackedStringArray()
	for item in info.material_cost:
		needed.append("%s ×%d" % [ItemDB.name_of(item),info.material_cost[item]])
	needed.append("%d Cr" % info.credit_cost)
	line(tile,info.name + "の強化に　" + "　".join(needed),17,UIKit.GOLD,435)
	if g.world.phase == "stopped" and g.world.region == "c_quarry" and g.mine_arrival_gate.field == null:
		button(tile,"舟の加工場で%sを見る" % info.name,host._open_upgrade.bind(which),true).name = "StationUpgrade"
	else:
		line(tile,"遠征先に着いたら「舟の加工場」で強化できます。",16,UIKit.C_TEXT,440)

static func material_row(host, r: Dictionary) -> void:
	var g = host.game
	var item: int = r.item
	var counts := Plan.material(g,item,host._planned)
	var card := band(host._detail,5)
	var row := horizontal(card,8)
	row.add_child(ItemWidgets.icon(item,34))
	var box := VBoxContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_theme_constant_override("separation",0)
	row.add_child(box)
	var main := horizontal(box,8)
	line(main,ItemDB.name_of(item),18)
	line(main,"%d / %d" % [r.have,r.need],18,Compare.UP if r.ok else Compare.DOWN).name = "Available%d" % item
	if r.get("waiting",false):
		line(main,"運搬待ち",17,UIKit.GOLD)
	elif not r.ok:
		var gap := int(r.get("shortfall",r.need - r.have))
		var suffix := "枚" if item==GameData.Item.HIDE else "個"
		line(main,("合計であと%d" if gap > int(r.need) else "あと%d") % gap+suffix,17,Compare.DOWN)
	var info := "倉庫%d　作業場%d　取り置き%d" % [counts.warehouse,counts.bench,counts.reserved]
	if counts.pending: info += "　注文予定分%d" % counts.pending
	line(box,info,15,UIKit.C_DIM,300)
	var shown: bool = host._source_item == item
	var show_source := button(row,"閉じる" if shown else "入手先",host._toggle_source.bind(item),shown,84)
	show_source.name = "Source%d" % item
	show_source.tooltip_text = Plan.source(item)
	if shown:
		if host.material_route(item)=="creature":
			var market := Plan.market_source(item)
			if not market.is_empty(): line(card,market,17,UIKit.MINT,420)
			var shortage := int(r.get("shortfall",r.need-r.have))
			host.add_hunt_card(card,item,maxi(0,shortage-host.game.procurement_transit(item)))
		else:
			line(card,Plan.source(item),17,UIKit.GOLD,420)
		var makers := ItemDB.makers_of(item)
		if not makers.is_empty():
			var route := button(card,"「%s」の作り方を見る" % makers[0].name,host._ingredient.bind(str(makers[0].id)))
			route.name = "SourceProcess%d" % item

static func _member(host, col: Control, w) -> void:
	var list := horizontal(col)
	var prev := button(list,"前",host._step_crew.bind(-1),false,41)
	prev.tooltip_text = "前の仲間と比べる"
	var tag := line(list,w.char_name,18)
	tag.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var head := TextureRect.new()
	head.texture = Faces.portrait(w)
	head.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	head.custom_minimum_size = Vector2(40,40)
	head.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	head.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	list.add_child(head)
	list.move_child(head,1)
	button(list,"次",host._step_crew.bind(1),false,41).tooltip_text = "次の仲間と比べる"

static func _compare(host, col: Control, e: Dictionary) -> void:
	var g = host.game
	var w = host._recipient()
	var report: Dictionary
	var item: int = e.out
	var personal := Compare.personal(item) and w != null
	var worn := personal and Compare.equipped(w,item) == item
	var recent: bool = worn and host._fitted.get("recipient") == w and host._fitted.get("item") == item
	if personal:
		_member(host,col,w)
		report = host._fitted.preview if recent else Compare.preview(g,w,item)
	elif item == I.ARMOR_PLATE_KIT: report = Compare.armor(g)
	else: report = Compare.furnace()
	var heading := "固定性能　いま → 候補" if personal else "固定性能の比較"
	if worn: heading = "交換前 → 装備中　固定性能" if recent else "装備中の性能　固定"
	line(col,heading,16,UIKit.MINT).name = "CompareCaption"
	line(col,report.candidate if worn and not recent else "%s → %s" % [report.current,report.candidate],17,UIKit.C_TEXT,252)
	metrics(col,report,16,worn and not recent)
	line(col,report.tip,16,UIKit.GOLD,252)
	if personal:
		var why := Compare.reason(g,w,item)
		var awaiting: bool = host._progress(e.id) != "" and g.storage.count_of(item) == 0
		var caption := "%sが装備中" % w.char_name if worn else "%sに装備する" % w.char_name
		if not worn and awaiting: caption = "倉庫に届くのを待つ"
		var equip := button(col,caption,host._equip_choice.bind(w,item),not why)
		equip.name = "SmithEquipSpear" if item == I.SIMPLE_SPEAR else ("TrialEquip" if item in [I.HAMMER,I.PICKAXE] else "EquipChoice")
		equip.disabled = not why.is_empty()
		equip.tooltip_text = why
		if why and not worn:
			line(col,"画面を閉じると仕事が進みます。" if awaiting else why,16,UIKit.C_DIM,252)
			if g.storage.count_of(item)>0: button(col,"仲間の装備を見る",host._open_member.bind(w,1,item))
	elif item == I.ARMOR_PLATE_KIT:
		button(col,"改造画面へ",g.vehicle_ui.open)

static func side(host, e: Dictionary, ev: Dictionary, qty: int) -> void:
	var g = host.game
	var root: VBoxContainer = host._side
	UIKit.clear(root)
	var id: String = e.id
	if Compare.personal(e.out) or e.out == I.ARMOR_PLATE_KIT or id == "smelt_batch":
		_compare(host,band(root),e)
	elif id == "smelt" and g.quarry_upgrades != null:
		var compare := band(root)
		line(compare,"鉄をまとめて作るなら",18,UIKit.MINT)
		var report := Compare.furnace()
		line(compare,report.tip,16,UIKit.C_TEXT,250)
		metrics(compare,report)
		var lock: String = g.quarry_upgrades.locked_reason("smelt_batch")
		if lock: line(compare,lock,16,UIKit.GOLD,250)
		button(compare,"まとめ精錬を見る",host.open_entry.bind("smelt_batch"))
	elif e.kind == "build":
		var tile := band(root)
		var spec := FacilityDB.def(id)
		var existing: int = g.base.facility_count(id)
		line(tile,"設置済み　%d / %d" % [existing,spec.max],18,UIKit.MINT)
		line(tile,spec.desc,17,UIKit.C_TEXT,250)
		var bonus := int(spec.get("capacity_bonus",0))
		if bonus > 0 and existing < spec.max:
			var cap: int = g.storage.max_weight()
			metrics(tile,{"rows":[Compare.metric("積める重さ",cap,cap+bonus)]})
		if ev.has("pack_wait"):
			line(tile,"倉庫の完成品を使えるようになると、仲間が設置します。",16,UIKit.GOLD,250)
		elif existing < spec.max and ev.state != "queued":
			var stock := Plan.ready_packs(g,id)
			line(tile,"使える完成品が%d個。材料を使わずに設置できます。" % stock if stock else "設置まで仲間に任せられます。",16,UIKit.GOLD,250)
		if id == "workbench":
			line(tile,"鉄製ピッケルには舟の加工場での強化も必要です。",16,UIKit.GOLD,250)
			button(tile,"鉄製ピッケルを見る",host.open_entry.bind("tool_pick"))
	else:
		var tile := band(root)
		line(tile,"できあがったら",18,UIKit.MINT)
		var use := CraftDB.detail_text(e,g)
		match e.out:
			I.FOOD: use = "食堂で食事ができます。お腹のすいた仲間が自分で運びます。"
			I.FUEL: use = "給油に使えます。燃料を運ぶ仲間に任せよう。"
			I.REPAIR_KIT: use = "1枚で耐久が%.0f回復。\n上限は100です。" % GameData.REPAIR_AMOUNT
		if use: line(tile,use,17,UIKit.C_TEXT,250)
		if e.kind == "recipe":
			line(tile,"倉庫にある数　%d個" % g.storage.count_of(e.out),17,UIKit.GOLD)
	var crew := band(root)
	line(crew,"仕事の担当",18,UIKit.MINT)
	line(crew,"運ぶ　" + Plan.worker_names(g,GameData.Job.HAUL),16,UIKit.C_TEXT,245)
	if id=="thorn_creel" and ev.caption in ["作業場","運搬中"]:
		line(crew,"編み直す必要はありません",16,UIKit.MINT,245)
		button(crew,"仲間の仕事を変える",host._open_member.bind(host._recipient(),2))
		return
	line(crew,"作る　" + Plan.worker_names(g,GameData.Job.PROCESS),16,UIKit.C_TEXT,245)
	var seconds := Plan.eta(g)
	if seconds >= 0 and ev.state != "done":
		var base: float = qty * Plan.seconds(g,e)
		var note := "次の停車まで約%d秒" % ceili(seconds)
		if host._progress(id) and ev.state == "short": note += "　追加分は材料待ち"
		elif ev.state in ["locked","short","blocked"]: note += "　準備が必要"
		elif seconds < base: note += "　基準時間では間に合いません"
		else: note += "　加工時間は足りそう。順番と運搬によります。"
		line(crew,note,16,UIKit.GOLD,248)
	button(crew,"仲間の仕事を変える",host._open_member.bind(host._recipient(),2))

## The affirmative button is deliberately away from the initial click.
## A quick double click on the same control leaves the order alone.
static func confirm_cancel(host, row: Control, id: String, n: int, in_jobs := false) -> void:
	var confirm := button(row,"%d回分を取り消す" % n,host._order_action.bind(id,"cancel"),false,175)
	confirm.name = "Confirm_" + id
	confirm.add_theme_color_override("font_color",Compare.DOWN)
	var keep := button(row,"取り消さない",host._keep_order,true,132)
	keep.name = "Keep_" + id
	if not in_jobs:
		row.move_child(keep,0)
		keep.size_flags_horizontal = Control.SIZE_EXPAND_FILL

static func cancelled(host, parent: Control) -> void:
	if host._cancelled.is_empty(): return
	var row := horizontal(parent,8)
	var id: String = host._cancelled.id
	var n: int = host._cancelled.n
	var info := "%s　%d回分を取り消しました" % [GameData.recipe_by_id(id).name,n]
	line(row,info,17,UIKit.MINT,255).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var review := button(row,"%d回分で見直す" % mini(n,999),host._review_cancelled,false,166)
	review.name = "ReviewCancelled"
	review.tooltip_text = "注文を確定せず、同じ数で材料を見直します。"

static func job_list(host) -> void:
	var g = host.game
	var root: VBoxContainer = host._jobs_list
	UIKit.clear(root)
	if not host._cancelled.is_empty(): cancelled(host,band(root))
	var active := band(root)
	line(active,"進んでいる仕事",19,UIKit.MINT)
	var lines: PackedStringArray = []
	for p in g.processor.lanes():
		var now := Plan.lane_summary(g,p)
		if now: lines.append(now)
		if not p.output.is_empty(): lines.append("%s ×%d　完成、倉庫へ運ぶところ" % [ItemDB.name_of(p.output[0]),p.output.size()])
	for w in g.workers:
		if w.ai.state in [CharacterAI.State.HAUL_TAKE,CharacterAI.State.HAUL_MOVE] and not w.ai.haul_recipe.is_empty():
			lines.append("%s　%sの材料を運ぶところ" % [w.char_name,w.ai.haul_recipe.name])
		elif w.carry_source == Inventory.SOURCE_PROCESSING and w.carrying >= 0:
			lines.append("%s　%sを%d個、倉庫へ運んでいます" % [w.char_name,ItemDB.name_of(w.carrying),w.carry_n])
	for r in g.processor.orders:
		var state := "加工の順番待ち"
		if r.tank_fuel > g.base.fuel: state = "燃料が足りません。給油しよう"
		elif Plan.worker_names(g,GameData.Job.PROCESS) == "担当なし": state = "作る仲間を決めよう"
		lines.append("材料が到着　%s　%s" % [r.name,state])
	if lines.is_empty():
		if ProductionPlan.pending_count(g): lines.append("加工の前です。下の一覧で、待っている理由や順番を確認できます。")
		else: lines.append("いま作業中の品はありません。作りたいものを上から選ぼう。")
	line(active,"\n".join(lines),17,UIKit.C_TEXT,1060)
	var row := horizontal(root,14)
	line(row,"まだ作り始めていない品",20,UIKit.GOLD)
	line(row,"順番と保留は運ぶ前の分だけ変わります。運んでいる荷物と進行中の加工は続きます。",17)
	var ids: Array = []
	for queue in [g.craft_queue,g.production_orders]:
		for q in queue:
			if not ids.has(q.id): ids.append(q.id)
	for w in g.workers:
		var task: Dictionary = w.ai.haul_recipe
		if w.ai.state == CharacterAI.State.HAUL_TAKE and task.get("player_order",false) and task.id not in ids: ids.append(task.id)
	for r in g.processor.orders:
		if r.get("manual",false) and r.id not in ids: ids.append(r.id)
	if ids.is_empty(): line(root,"今、変更できる注文はありません。",18,UIKit.C_DIM)
	for id in ids:
		var r := GameData.recipe_by_id(id)
		var card := band(root,6)
		var group := horizontal(card,10)
		var n := ProductionPlan.pending_count(g,id)
		var cancellable := Plan.cancellable_count(g,id)
		var paused := ProductionPlan.pending_count(g,id,true)
		group.add_child(ItemWidgets.icon(r.out,42))
		var title := button(group,"%s　%d回" % [r.name,cancellable],host.open_entry.bind(id),false,258)
		title.tooltip_text = "材料や作り方を見る"
		var state := Plan.status(g,id)
		if paused > 0 and paused < n: state += "（%d回保留）" % paused
		if n and n < cancellable: state += "　順番変更は%d回分" % n
		line(group,state,17,UIKit.GOLD if paused else UIKit.C_TEXT,260).size_flags_horizontal = Control.SIZE_EXPAND_FILL
		if host._confirm_cancel == id:
			confirm_cancel(host,group,id,cancellable,true)
			continue
		if n:
			button(group,"再開して優先" if paused else "優先する",host._order_action.bind(id,"first"),false,126).name = "First_" + id
			button(group,"再開" if paused else "一時停止",host._order_action.bind(id,"resume" if paused else "pause"),paused > 0,112).name = "Hold_" + id
		button(group,"取り消す",host._order_action.bind(id,"cancel"),false,132).name = "Remove_" + id
	if not ids.is_empty():
		line(root,"優先すると材料のある場所ごとに先頭へ。緊急の補給と建設が先です。取り消すと、届いた材料も戻ります。",16,UIKit.C_DIM,1010)
	if g.processing_handoff != null:
		var delivered := PackedStringArray()
		var keys: Array = g.processing_handoff.records.keys()
		keys.reverse()
		for key in keys:
			var entry: Dictionary = g.processing_handoff.records[key]
			if entry.stored < 0: continue
			delivered.append("%s%s ×%d" % ["作り置き " if entry.get("automatic",false) else "", ItemDB.name_of(GameData.recipe_by_id(entry.recipe).out), entry.received])
			if delivered.size() == 3: break
		if delivered.size(): line(root,"最近、倉庫へ届いたもの　" + "　／　".join(delivered),17,UIKit.MINT,1080)
