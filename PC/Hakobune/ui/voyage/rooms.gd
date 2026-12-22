extends Control
## 舟内で拡大した部屋・人物の詳細。移動、カメラ復帰、HUDの開閉は親の担当。
## ここは実在する作業・予約を読み、ボタンは既存の画面やAIに渡す。
signal done
signal roster
signal focus(slot: String, worker_index: int)

const B = preload("res://ui/voyage/brass.gd")
const Side = preload("res://scripts/crew_side.gd")
const Galley = preload("res://scripts/galley/service.gd")
const Plan = preload("res://ui/craftdesk/plan.gd")
const I = GameData.Item
const SLOT_ICONS := {"mess":"request","infirmary":"plus","bedroom":"time","workshop":"work","engine":"fuel","storage":"load"}
const NAMES := {"bedroom":"寝室","mess":"厨房と食堂","infirmary":"医務室","engine":"機関室","storage":"倉庫","workshop":"加工室","empty":"空き部屋","training":"訓練室"}
const DECK := ["u3","u1","u2","l3","l1","l2"]

var _g
var _slot := ""
var _index := -1
var _seconds := 0.0
var _toast := ""
var _toast_left := 0.0
var _rest_index := -1
var _observed
var _seen_value := 0
var _released := ""
var _card: Panel
var _title: Label
var _where: Label
var _picture: TextureRect
var _lines: Array[Label] = []
var _fill: ColorRect
var _hint: Label
var _actions: Array[Button] = []
var _targets: Array[Callable] = []
var _notes: Array[String] = []
var _left: Button
var _right: Button
var _middle: Button
var _dining:Button
var _table=preload("res://ui/voyage/table_calls.gd").new()

func setup(game) -> void:
	_g = game
	if _card != null: return
	position = Vector2(818, 102)
	custom_minimum_size = Vector2(440,506)
	size = custom_minimum_size
	mouse_filter = Control.MOUSE_FILTER_STOP
	process_mode = Node.PROCESS_MODE_ALWAYS
	_card = Panel.new()
	B.card(_card)
	_card.mouse_filter = Control.MOUSE_FILTER_STOP
	B.put(self, _card, Rect2(Vector2.ZERO,size))
	_picture = TextureRect.new()
	_picture.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	B.put(_card,_picture,Rect2(18,17,54,54))
	_where = _text(84,11,201,26,16,B.MUTED)
	_title = _text(83,35,209,38,25,B.IVORY)
	B.put(_card,B.button("閉じる","back",_close,"plain",17),Rect2(298,21,124,44))
	_rule(81)
	for i in 4:
		var line := _text(21,91+i*32,398,30,20 if i==0 else 18, B.GOLD if i==0 else B.IVORY)
		_lines.append(line)
	var track := ColorRect.new()
	track.color = Color("324f58")
	B.put(_card,track,Rect2(21,227,398,6))
	_fill = ColorRect.new()
	B.put(_card,_fill,Rect2(21,227,0,6))
	_hint = _text(21,239,398,54,17,B.MUTED)
	_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_hint.max_lines_visible = 2
	for j in 4:
		var b := B.button("","",_press.bind(j))
		b.clip_text = true
		b.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		b.mouse_entered.connect(_explain.bind(j))
		b.focus_entered.connect(_explain.bind(j))
		B.put(_card,b,Rect2(18+206*(j%2),301+55*floori(j/2.0),198,46))
		_actions.append(b)
		_notes.append("")
		_targets.append(Callable())
	_rule(419)
	_left = B.button("前の部屋","",_step.bind(-1),"plain",17)
	_middle = B.button("階を移る","inside",_across,"sea",17)
	_right = B.button("次の部屋","",_step.bind(1),"plain",17)
	B.put(_card,_left,Rect2(18,439,125,46))
	B.put(_card,_middle,Rect2(151,439,138,46))
	B.put(_card,_right,Rect2(297,439,125,46))
	_dining=B.button("食事に呼ぶ","crew",_table.open,"on",17)
	B.put(_card,_dining,Rect2(275,177,146,44))
	_dining.tooltip_text="このまま食事を頼む人を選びます。食べ終わる前なら取り消せます。"
	_table.setup(self)
	B.put(_card,_table,Rect2(10,88,420,326))
	dismiss()


func _text(x:float,y:float,w:float,h:float,px:int,tint:Color) -> Label:
	var l := B.text("",px,tint)
	l.clip_text = true
	l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	B.put(_card,l,Rect2(x,y,w,h))
	return l


func _rule(y:float) -> void:
	var rule := ColorRect.new()
	rule.color = Color("527079")
	B.put(_card,rule,Rect2(18,y,404,1))


func dismiss() -> void:
	_table.hide()
	hide()
	set_process(false)
	_toast_left = 0.0


func _close() -> void:
	dismiss()
	done.emit()


func back_to_room()->bool:
	if not is_visible_in_tree() or not _table.visible:return false
	_table.hide()
	return true


func show_room(slot:String, worker_index:int=-1) -> void:
	_table.hide()
	_slot = slot if slot in DECK else "l1"
	_index = worker_index if worker_index >= 0 and worker_index < _g.workers.size() else -1
	_seconds = 0.0
	_toast_left = 0.0
	_observed = null
	_released = ""
	_left.text = "前の仲間" if _index >= 0 else "前の部屋"
	_right.text = "次の仲間" if _index >= 0 else "次の部屋"
	_middle.text = "部屋へ" if _index >= 0 else ("下の階へ" if _slot.begins_with("u") else "上の階へ")
	show()
	set_process(true)
	_refresh()


func _process(delta:float) -> void:
	if not is_visible_in_tree(): return
	_seconds -= delta
	_toast_left -= delta
	if _seconds <= 0.0:
		_seconds = 0.25
		_refresh()


func _step(delta:int) -> void:
	if _index >= 0:
		var n: int = _g.workers.size()
		for k in range(1,n+1):
			var i := posmod(_index + k*delta, n)
			if not _g.workers[i].away and _g.workers[i].visible:
				focus.emit(_slot,i)
				return
		_say("今は舟にいる仲間がいません。")
	else:
		focus.emit(DECK[posmod(DECK.find(_slot)+delta,DECK.size())],-1)


func _across() -> void:
	focus.emit(_slot if _index >= 0 else DECK[(DECK.find(_slot)+3)%6],-1)


func _say(note:String, rest_index:int=-1) -> void:
	_toast = note
	_toast_left = 2.8
	_rest_index = rest_index
	_refresh()


func _explain(i:int) -> void:
	if _notes[i] != "":
		_hint.text = _notes[i]


func _action(i:int, label:String, glyph:String, cb:Callable, reason:String="", tone:String="sea") -> void:
	var b := _actions[i]
	# Never retarget a button between mouse-down and mouse-up.
	if b.button_pressed: return
	b.text = label
	b.tooltip_text = reason
	b.disabled = not reason.is_empty()
	B.dress(b,glyph,tone,17)
	_targets[i] = cb
	_notes[i] = reason


func _press(i:int) -> void:
	if _targets[i].is_valid() and not _actions[i].disabled:
		_targets[i].call()


func _show(panel:String, who:int=-1) -> void:
	if panel == "crew" and (who < 0 or who >= _g.workers.size()):
		_say("この仲間は今は見つかりません。")
		return
	var origin := _slot
	if panel not in ["cook","fuel","craft","jobs","stock","store"]: _close()
	match panel:
		"craft": _g.craft_ui.open()
		"cook": _g.craft_ui.open_entry("cook")
		"fuel": _g.craft_ui.open_entry("firewood")
		"jobs": _g.craft_ui.open_jobs()
		"crew": _g.detail.open_worker(_g.workers[who])
		"store": _g.inventory_ui.open()
		"stock": _g.policy.open_stock()
		"layout":
			_g.room_ui.open()
			_g.room_ui.select_slot(origin)


func _inspect(i:int) -> void:
	if i < 0 or i >= _g.workers.size() or _g.workers[i].away:
		_say("今は舟にいません。")
		return
	focus.emit(_slot,i)


# The same order can be withdrawn while waiting, carrying, or seated.
# The AI owns the claim and the portion. A late click must never create food.
func _cancel_meal(w,from_kitchen:=false) -> void:
	if (_g.workers.find(w) != _index and not from_kitchen) or w.away: return
	var served:bool = w.ai.state == CharacterAI.State.EAT and w.carrying == I.FOOD
	if w.ai.cancel_meal():
		var result := "1食を倉庫に戻しました。" if served else "食料は使っていません。"
		_say("%sの食事を取り消しました。%s" % [w.char_name,result])
	else:
		_say("食事が終わったので、取り消せません。")


func _resume_worker(w) -> void:
	if _g.workers.find(w) != _index or w.away: return
	if not w.ai.cancel_return(): return
	if _g.operations.stance=="recall":
		_say("個人の待機を解除しました。全員の退避は続きます。")
	else:
		_say("%sの待機を解除しました。安全を確かめて行動します。"%w.char_name)


func _life(i:int, choice:String) -> void:
	if i < 0 or i >= _g.workers.size(): return
	var w = _g.workers[i]
	if w.ai.request_life_action(choice):
		if w.ai.return_request and w.ai.state == CharacterAI.State.RETURN_BASE:
			_say("%sは待機中です。「仕事を再開」の後で%sをします。" % [w.char_name,"休憩" if choice=="rest" else "食事"])
		elif choice == "rest":
			_say("%sに休憩を頼みました。" % w.char_name,i)
		else:
			_say("%sに食事を頼みました。安全なところで仕事を切り上げます。" % w.char_name)
	else:
		_say(w.ai.life_action_reason(choice))


func _boost() -> void:
	if _g.has_meta("voyage_watch") and _g.get_meta("voyage_watch").boost():
		var who: int = _g.get_meta("voyage_watch").worker_index
		_say("%sに修理を急いでもらいます。" % _g.workers[who].char_name if who >= 0 and who < _g.workers.size() else "修理を優先します。手の空いた仲間が向かいます。")
	else:
		_say("今は優先できる修理がありません。")


func _assign(i:int) -> void:
	var watch = _g.get_meta("voyage_watch")
	if watch.assign(i):
		_say("%sに修理を頼みました。" % _g.workers[i].char_name)
	else:
		_say(watch.assign_reason(i))


func _worker_button(i:int, worker=null) -> void:
	var who: int = _g.workers.find(worker)
	if who < 0 or worker.away:
		_action(i,"仲間を選ぶ","crew",_roster)
		return
	_action(i,"%sを見る" % worker.char_name,"crew",_inspect.bind(who))


func _roster() -> void:
	roster.emit()


func _meter(ratio:float, tint:Color=B.MINT) -> void:
	_fill.size.x = roundf(398*clampf(ratio,0,1))
	_fill.color = tint


func _info(one:String, two:String, three:String, four:String, note:String) -> void:
	var values := [one,two,three,four]
	for i in 4:
		_lines[i].text = values[i]
		_lines[i].tooltip_text = values[i]
	_hint.text = note


func _member(w) -> void:
	_title.text = w.char_name
	_where.text = "仲間　　Lv.%d" % w.level
	_picture.texture = Side.portrait(w,w.mental)
	var load_text := "手は空いています"
	if w.carrying >= 0: load_text = Plan.bag_label(w)+"　を運搬中"
	if w.ai.state == CharacterAI.State.EAT and w.carrying == I.FOOD and w.position.is_equal_approx(w.target):
		load_text = "1食　食べ終わるまで取り消せます"
	var tool := ItemDB.name_of(w.weapon) if w.weapon >= 0 else "なし"
	var hp: float = w.hp / CrewStatusDB.MAX_HP
	_info(w.ai.status_text(),load_text,"武器　" + tool,
		"体力 %d　 満腹 %d　 疲れ %d" % [roundi(w.hp),roundi(w.hunger),roundi(w.fatigue)],
		"帯は体力です。食事や休憩のお願いは、運んでいる荷物を届けてから実行します。")
	_meter(hp, B.MINT if hp > 0.3 else B.ALERT)
	if w.ai.can_cancel_meal():
		_action(0,"食事を取り消す","back",_cancel_meal.bind(w),"","plain")
	else:
		_action(0,"食事を促す","request",_life.bind(_index,"eat"),w.ai.life_action_reason("eat"))
	_action(1,"休憩を促す","time",_life.bind(_index,"rest"),w.ai.life_action_reason("rest"))
	_action(2,"仕事・装備を見る","crew",_show.bind("crew",_index),"","gold")
	var watch = _g.get_meta("voyage_watch") if _g.has_meta("voyage_watch") else null
	if w.ai.return_request:
		_hint.text="「仕事を再開」でこの人の待機をやめます。"
		if w.ai.state == CharacterAI.State.RETURN_BASE and w.ai.life_request!="":
			_hint.text="待機中です。%sは「仕事を再開」の後で行います。" % ("休憩" if w.ai.life_request=="rest" else "食事")
		_action(3,"仕事を再開","go",_resume_worker.bind(w),"","gold")
	elif watch != null and watch.phase in ["warning","fault"]:
		_action(3,"修理を頼む","fix",_assign.bind(_index),watch.assign_reason(_index))
	else:
		_action(3,"予約を見る","request",_show.bind("jobs"))


func _waiting(kitchen:bool) -> Dictionary:
	# Loaded inputs, items on the way, and orders yet to be collected are distinct.
	# This is a candidate in the room. Urgent replenishment can supersede it.
	var groups:=[_g.processor.orders,_g.processor.incoming,_g.craft_queue,_g.production_orders]
	for i in groups.size():
		for q in groups[i]:
			var key: String = q.get("id","")
			if key.is_empty() or q.get("paused",false): continue
			if (key=="cook" and _g.base.room_slot("mess")!="") != kitchen: continue
			var r:Dictionary=q if i<2 else GameData.recipe_by_id(key)
			if r.is_empty():continue
			var display:={"id":key,"name":r.name,"line":""}
			if i==0:
				display.line="材料が届きました。加工待ちです"
				if _g.base.fuel<r.tank_fuel:display.line="材料が届きました。燃料待ちです"
				elif Plan.worker_names(_g,GameData.Job.PROCESS)=="担当なし":display.line="材料が届きました。加工する人を決めよう"
			elif i==1:
				display.line="材料を用意しています"
				for carrier in _g.workers:
					if carrier.ai.haul_recipe!=q:continue
					if carrier.ai.state not in [CharacterAI.State.HAUL_TAKE,CharacterAI.State.HAUL_MOVE]:continue
					display.worker=carrier
					display.line=carrier.char_name+("が材料を取りに行っています" if carrier.ai.state==CharacterAI.State.HAUL_TAKE else "が材料を運んでいます")
					if is_same(carrier.ai.haul_recipe,q):break
			return display
	return {}


func _production(kitchen:bool) -> void:
	var active := 0
	var lane = null
	for p in _g.processor.lanes():
		if p.current.is_empty(): continue
		if (p.current.get("id","")=="cook" and _g.base.room_slot("mess")!="") != kitchen: continue
		if lane == null: lane=p
		active += 1
	var pending := _waiting(kitchen)
	var first := "調理はお休み中" if kitchen else "今は作っていません"
	var second := "料理や道具を予約しよう"
	var third := "次の予約　なし" if pending.is_empty() else "次の候補　%s" % pending.name
	var waiting := 0
	for item in _g.processor.all_output():
		if (item == I.FOOD and _g.base.room_slot("mess") != "") == kitchen:
			waiting += 1
	var carrying = null
	for w in _g.workers:
		if w.away or w.carrying < 0 or w.carry_source != Inventory.SOURCE_PROCESSING: continue
		if (w.carrying == I.FOOD and _g.base.room_slot("mess") != "") == kitchen:
			carrying = w
			break
	var fourth: String = "完成品　運搬待ち　%d個" % waiting
	var after := "予約一覧で順番の変更や保留ができます。"
	var subject
	if kitchen:
		var diner = Galley.diner_at(_g,_slot)
		fourth = "食料 %d食　空席あり" % _g.storage.count_of(I.FOOD) if diner == null else "食料 %d食　%sが食事中" % [_g.storage.count_of(I.FOOD),diner.char_name]
		if diner != null and not diner.position.is_equal_approx(diner.target):
			fourth = "食料 %d食　%sの予約席" % [_g.storage.count_of(I.FOOD),diner.char_name]
		subject = diner
		after = "今すぐ使えるのは%d食。「食事に呼ぶ」で仲間を選びます。" % _g.food_for_eating()
		if _g.base.room_slot("mess") != _slot:
			# A second dining room has a seat but only the first kitchen is the cook's station.
			lane = null
			pending = {}
			first = "食堂の予備席"
			second = "料理はもう一つの厨房で作ります"
			third = "生肉　倉庫に%d個" % _g.storage.count_of(I.MEAT)
	if lane != null:
		var r: Dictionary = lane.current
		subject = lane.worker
		first = "%s　%d%%" % [r.name,floori(100 * lane.progress / maxf(0.01,float(r.time)))]
		second = "作業できる仲間を待っています"
		if is_instance_valid(subject):
			var rate: float = subject.field_mult(r.field)
			if _g.base.condition(GameData.Part.MACHINE) < GameData.PART_BAD: rate *= 0.5
			if _g.has_meta("voyage_watch"): rate *= _g.get_meta("voyage_watch").process_mult(r)
			if subject.moving or not subject.position.is_equal_approx(lane.worker_point(subject)):
				second = "%s　%sへ移動中" % [subject.char_name,"厨房" if kitchen else "作業台"]
			elif rate > 0.0:
				second = "%s　作業あと約%.1f秒" % [subject.char_name, maxf(0.0,(r.time-lane.progress)/rate)]
		_meter(lane.progress / maxf(0.01,float(r.time)))
		if active > 1: after = "%d件を同時に作っています。詳しくは予約一覧へ。" % active
	elif not pending.is_empty():
		first = "%s　準備中" % pending.name
		third = "生肉　倉庫に%d個" % _g.storage.count_of(I.MEAT) if kitchen else "予約一覧で順番を変えられます"
		second = pending.line if not pending.line.is_empty() else Plan.status(_g,pending.id)
		if pending.has("worker"):subject=pending.worker
		if second.is_empty(): second = "材料を運んでいます"
	elif kitchen and _g.base.room_slot("mess") == _slot:
		second = "生肉　倉庫に%d個" % _g.storage.count_of(I.MEAT)
	elif not kitchen:
		second = "加工できる仲間　" + Plan.worker_names(_g,GameData.Job.PROCESS)
	if not kitchen or _g.base.room_slot("mess") == _slot:
		if pending.is_empty():
			var cooking_paused := ProductionPlan.pending_count(_g,"cook",true) if _g.base.room_slot("mess") != "" else 0
			var paused := cooking_paused if kitchen else ProductionPlan.pending_count(_g,"",true) - cooking_paused
			if paused > 0:
				third = "保留中　%d回" % paused
				if lane == null:
					first = "調理を保留中" if kitchen else "加工を保留中"
					second = "予約一覧で再開できます"
		if carrying != null:
			var delivery := "%sが%s%d個を倉庫へ" % [carrying.char_name,ItemDB.name_of(carrying.carrying),carrying.carry_n]
			if lane == null and pending.is_empty():
				first = "料理が完成！" if kitchen else "加工が完成！"
				second = delivery
				subject = carrying
			else:
				after = delivery
		elif waiting > 0 and lane == null and pending.is_empty():
			first = "完成　倉庫への運搬待ち"
			second = "料理が%d食できています" % waiting if kitchen else "完成品が%d個あります" % waiting
	_info(first,second,third,fourth,after)
	_action(0,"料理を予約" if kitchen else "作る物を選ぶ","work",_show.bind("cook" if kitchen else "craft"),"","gold")
	_action(1,"予約一覧","request",_show.bind("jobs"))
	_worker_button(2,subject)
	if kitchen:
		_action(3,"作り置き・在庫","load",_show.bind("stock"),"","on")
	else:
		_action(3,"在庫を見る","load",_show.bind("store"))


## 空き状況は依頼から移動開始までに変わる。診察台の選択だけ借り、
## 予約や荷物に触れず、休み始めたら本人の実際の行き先を読む。
func _rest_slot(w) -> String:
	var bay = _g.get_meta("sickbay") if _g.has_meta("sickbay") else null
	if bay != null and bay.assigned(w):
		return bay._claimed_slot(w)
	if _g.base.bed_index_of(w) >= 0:
		return _g.base.room_slot("bedroom")
	if w.ai.state == CharacterAI.State.REST_HERE:
		return ""
	if bay != null and w.hp < CrewStatusDB.REST_END_HP:
		var cot: String = bay._nearest_free(w)
		if not cot.is_empty(): return cot
	return _g.base.room_slot("bedroom") if _g.base.has_free_bed() else ""


func _rest_place(slot:String) -> String:
	if slot.is_empty(): return "その場"
	var room: String = _g.room_layout[slot]
	if room == "infirmary" and _g.room_layout.values().count(room) > 1:
		return "医務室（%s）" % Rooms.SLOTS[slot].name
	return NAMES[room]


func _rest_reply(w) -> String:
	if w.ai.life_request == "rest":
		var when := "荷物を届けてから" if w.carrying >= 0 else "仕事がひと区切りしたら"
		return "%sは%s休みます。今の空きなら%sです。" % [w.char_name,when,_rest_place(_rest_slot(w))]
	if w.ai.state in [CharacterAI.State.REST,CharacterAI.State.REST_MOVE,CharacterAI.State.REST_HERE]:
		var slot := _rest_slot(w)
		if slot.is_empty(): return "%s　%s" % [w.char_name,w.ai.status_text()]
		var suffix := "へ移動中"
		if w.sleeping:
			suffix = "で手当て中" if _g.room_layout[slot] == "infirmary" else "で休憩中"
		return "%s　%s%s" % [w.char_name,_rest_place(slot),suffix]
	return "%s　今は%s" % [w.char_name,w.ai.status_text()]


# Keep the subject through the end of a rest. This is an observation made
# while looking into this room, never a second patient list or a saved reward.
func _after_rest(who,medical:bool):
	if who != null:
		if who != _observed or not _released.is_empty():
			_observed = null
			_released = ""
		var treating:bool = _g.get_meta("sickbay").on_cot(who) if medical else who.sleeping
		if treating and _observed == null:
			_observed = who
			_seen_value = floori(who.hp) if medical else ceili(who.fatigue)
		return null
	if not is_instance_valid(_observed) or _observed.away or not _g.workers.has(_observed):
		_observed = null
		return null
	if _released.is_empty():
		if _observed.down or (_observed.hp < CrewStatusDB.REST_END_HP if medical else not CrewStatus.rest_done(_observed)):
			_observed = null
			return null
		var end_value := floori(_observed.hp) if medical else ceili(_observed.fatigue)
		var label := "体力" if medical else "疲れ"
		_released = "%s　%d → %d" % [label,_seen_value,end_value] if _seen_value != end_value else "%s　%d" % [label,end_value]
	return _observed


func _rest(medical:bool) -> void:
	var occupants: PackedStringArray = []
	var who
	var requested
	var score := -1.0
	var matched := false
	var slots: Array = _g.base.built.get("bed",[])
	if medical and _g.has_meta("sickbay"):
		who = _g.get_meta("sickbay").patient(_slot)
		if who != null: occupants.append(who.char_name)
	elif not medical:
		for i in slots:
			if i < 0 or i >= _g.base.beds.size(): continue
			var sleeper = _g.base.beds[i]
			if is_instance_valid(sleeper):
				if who == null: who = sleeper
				occupants.append(sleeper.char_name)
	for w in _g.workers:
		if not w.ai.life_action_reason("rest").is_empty(): continue
		if medical and w.hp >= CrewStatusDB.REST_END_HP: continue
		# 寝室では診察台に向かう人より、ここで眠れる人を先に案内する。
		# 医務室からは今まで通り体力の低い人を先に案内する。
		var here := medical or _rest_slot(w) == _slot
		var need: float = (CrewStatusDB.MAX_HP - w.hp) if medical else w.fatigue
		if (here and not matched) or (here == matched and need > score):
			score = need
			requested = w
			matched = here
	var total := 1 if medical else slots.size()
	var heading := "診察台" if medical else "ベッド"
	var help := "体力%d未満なら近くの空いた診察台へ。満室でも寝室で回復できます。" % int(CrewStatusDB.REST_END_HP) if medical else "休むと疲れがとれ、体力も回復します。ベッドが足りなければその場でひと休み。"
	var status: String = "今はだれも使っていません" if who == null else who.ai.status_text()
	var detail := "体力と疲れの回復　＋%d%%" % roundi(_g.room_effect("rest_rate")*100) if medical else "疲れた仲間が自動で使います"
	if who != null:
		detail = "%s　体力 %d　疲れ %d" % [who.char_name,roundi(who.hp),roundi(who.fatigue)]
		if medical and _g.get_meta("sickbay").on_cot(who):
			detail = "%s　体力 %d → %dまで" % [who.char_name,floori(who.hp),int(CrewStatusDB.REST_END_HP)]
		elif not medical and who.sleeping and who.hp >= CrewStatusDB.REST_END_HP:
			detail = "%s　疲れ %d → %dまで" % [who.char_name,ceili(who.fatigue),int(CrewStatusDB.REST_END_FATIGUE)]
		_meter(who.hp / CrewStatusDB.MAX_HP if medical else 1.0 - who.fatigue / CrewStatusDB.MAX_FATIGUE)
	if requested != null:
		var slot := _rest_slot(requested)
		if slot.is_empty():
			help = "寝床が空くまで、%sはその場でひと休みします。" % requested.char_name
		else:
			var why := "体力が%d未満です。" % int(CrewStatusDB.REST_END_HP) if requested.hp < CrewStatusDB.REST_END_HP else "疲れがたまっています。"
			if medical and _g.room_layout[slot] == "bedroom": why = "診察台は満室です。"
			help = "%s　今の空きなら%sへ。%s" % [requested.char_name,_rest_place(slot),why]
	var prior = _after_rest(who,medical)
	if prior != null:
		status = "%sの%sが終わりました" % [prior.char_name,"手当て" if medical else "休憩"]
		detail = _released + "　見ていた間"
		_meter(1.0)
	_info("%s　空き %d / %d" % [heading, maxi(0,total-occupants.size()), total],
		"利用・予約　" + ("なし" if occupants.is_empty() else "・".join(occupants)),status,detail,help)
	_worker_button(1,who if who != null else (prior if prior != null else requested))
	if requested != null:
		_action(0,"%sに休憩" % requested.char_name,"time",_life.bind(_g.workers.find(requested),"rest"),"","gold")
	else:
		var why := "今、手当てを頼める仲間はいません。" if medical else "今、休憩を頼める仲間はいません。"
		_action(0,"休憩を促す","time",Callable(),why)
	_action(2,"部屋の配置","inside",_show.bind("layout"))
	_action(3,"予約一覧","request",_show.bind("jobs"))


func _storage() -> void:
	var s = _g.storage
	var total: int = s.max_weight()
	var used: int = s.current_weight()
	var ratio := float(used) / maxi(1,total)
	_info("舟全体の積み荷　%d / %d" % [used,total],
		"倉庫　木材 %d　石 %d" % [s.count_of(I.WOOD),s.count_of(I.STONE)],
		"鉄鉱石 %d　鉄 %d　食料 %d" % [s.count_of(I.IRON_ORE),s.count_of(I.IRON),s.count_of(I.FOOD)],
		"運んでいる重さ　%d" % s.carried_weight(),
		"舟の重さには加工中の材料や装備も含みます。荷物がいっぱいなら街で売ろう。")
	_meter(ratio,B.ALERT if ratio > 0.9 else B.MINT)
	_action(0,"在庫を見る","load",_show.bind("store"),"","gold")
	_action(1,"作る物を選ぶ","work",_show.bind("craft"))
	var carrier
	for w in _g.workers:
		if w.carrying >= 0:
			carrier = w
			break
	_worker_button(2,carrier)
	_action(3,"部屋の配置","inside",_show.bind("layout"))


func _engine() -> void:
	var f: float = _g.base.fuel
	_meter(f / GameData.FUEL_CAP,B.ALERT if f < 25 else B.MINT)
	_info("燃料　%.1f / %d" % [f, GameData.FUEL_CAP],
		"走行装置の耐久　%d / 100" % roundi(_g.base.condition(GameData.Part.DRIVE)),
		"倉庫の燃料　%d個" % _g.storage.count_of(I.FUEL),
		"補給中" if _g.base.refuel_reserved else "必要なときに仲間が給油します",
		"燃料が減ったら、仲間が倉庫から運びます。街の整備ヤードでも給油できます。")
	_action(0,"薪の燃料を作る","fuel",_show.bind("fuel"),"","gold")
	_action(1,"在庫を見る","load",_show.bind("store"))
	_worker_button(2)
	_action(3,"部屋の配置","inside",_show.bind("layout"))


func _alert() -> void:
	if not _g.has_meta("voyage_watch"): return
	var watch = _g.get_meta("voyage_watch")
	if watch.phase not in ["warning","fault","clear"] or watch.room_slot() != _slot: return
	_lines[0].text = watch.headline()
	_lines[1].text = watch.detail()
	_meter(watch.progress,B.MINT if watch.phase == "clear" else B.ALERT)
	if watch.phase != "clear":
		_hint.text = "仲間が対処します。「修理を優先」で早めに直せます。"
		_action(0,"修理を優先","fix",_boost,"" if watch.can_boost() else "すでに修理を優先しています。","danger")
		if watch.worker_index >= 0: _worker_button(2,_g.workers[watch.worker_index])


func _refresh() -> void:
	_meter(0)
	var at_table:bool=_index<0 and _g.room_layout.get(_slot,"")=="mess"
	_dining.visible=at_table
	_lines[3].size.x=246 if at_table else 398
	if at_table:_table.refresh()
	else:_table.hide()
	if _index >= 0 and _index < _g.workers.size():
		_member(_g.workers[_index])
	else:
		var kind: String = _g.room_layout.get(_slot,"empty")
		_picture.texture = B.icon(SLOT_ICONS.get(kind,"inside"))
		_title.text = NAMES.get(kind,"空き部屋")
		_where.text = Rooms.SLOTS[_slot].name
		match kind:
			"mess","workshop": _production(kind == "mess")
			"bedroom","infirmary": _rest(kind == "infirmary")
			"storage": _storage()
			"engine": _engine()
			_:
				_info("ここは空いています" if kind=="empty" else "訓練室",
					"部屋の配置を見直せます", "倉庫に材料を用意しよう","",
					"部屋の配置では建て替える前に必要な材料と条件を確認できます。")
				_action(0,"部屋の配置","inside",_show.bind("layout"),"","gold")
				_action(1,"在庫を見る","load",_show.bind("store"))
				_worker_button(2)
				_action(3,"予約一覧","request",_show.bind("jobs"))
		_alert()
	if _toast_left > 0:
		_hint.text = _rest_reply(_g.workers[_rest_index]) if _rest_index >= 0 and _rest_index < _g.workers.size() else _toast
	else:
		for i in 4:
			if _actions[i].is_hovered() and not _notes[i].is_empty():
				_hint.text = _notes[i]
				break
