class_name CraftUI
extends CanvasLayer
## F unifies the ship and settlement workshop. K borrows the same controls
## in the field, with a separate local pack and no cross-map inventory moves.
const Board = preload("res://ui/atelier/board.gd")
const Catalog = preload("res://ui/atelier/catalog.gd")
const Ledger = preload("res://ui/atelier/ledger.gd")
const Compare = preload("res://ui/craftdesk/comparison.gd")
const I := GameData.Item
var game
var _overlay
var _was_paused := false
var key := "tool_hammer"
var tab := 0
var actor := 0
var qty := 1
var page := 0
var catalog
var ledger
var cards := []
var detail := {}
var jobs := []
var popup := ""
var job_focus := ""
var packing := {}
var field
var bag
var _return_key := ""
var _local := {}
var _hunt_item := -1
var _until := 0
var _note := ""
var _dirty := false
var _refresh_in := 0.0

func _ready() -> void:
	layer=40
	process_mode=Node.PROCESS_MODE_ALWAYS
	catalog=Catalog.new(self)
	ledger=Ledger.new(self)
	_overlay=Board.new()
	_overlay.desk=self
	add_child(_overlay)
	_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_overlay.hide()
	if game.processing_handoff!=null: game.processing_handoff.delivered.connect(_received)

func _received(id:String,n:int)->void:
	var r:=GameData.recipe_by_id(id)
	if not r.is_empty():game.work_orders.notice("%s ×%d　倉庫に届きました"%[ItemDB.name_of(r.out),n])
	_dirty=true

func _say(text:String)->void:
	_note=text
	_until=Time.get_ticks_msec()+3100
	_dirty=true

func message()->String:
	if not _local.is_empty():return "手作り中　%d / %d"%[_local.done,_local.n]
	if Time.get_ticks_msec()<_until:return _note
	if Time.get_ticks_msec()-game.work_orders.receipt_time<5000:return game.work_orders.last_receipt
	return ""

func member():
	return game.workers[clampi(actor,0,game.workers.size()-1)]

func in_field() -> bool:
	return is_instance_valid(field)

func is_open() -> bool:
	return _overlay != null and _overlay.visible

func toggle() -> void:
	if is_open(): close()
	else: open()

func open() -> void:
	open_entry(key)

func open_jobs() -> void:
	open()
	popup = "jobs"
	page = 0
	_overlay.queue_redraw()

func open_entry(raw: String) -> void:
	if game.game_over: return
	if not is_open():
		game.close_other_panels(self)
		_was_paused = get_tree().paused
		actor = game.work_orders.actor_index()
		field = null
		bag = null
		_until = 0
		_return_key = ""
		_overlay.show()
	_change(raw)

func open_field(active_field, index: int, local_pack) -> void:
	if is_open() or game.game_over: return
	# Both field HUDs draw above the normal workshop layer (70 and 81).
	layer = 82
	field = active_field
	bag = local_pack
	actor = index
	_was_paused = get_tree().paused
	get_tree().paused = true
	_until = 0
	_return_key = ""
	_overlay.show()
	_change("tool_hammer" if bag != null else "tool_pick")

func _change(raw: String) -> void:
	if not packing.is_empty(): game.cancel_facility_pack()
	packing.clear()
	popup = ""
	_hunt_item = -1
	key = catalog.link(raw)
	tab = catalog.category(key)
	if key not in catalog.entries(tab): key = catalog.entries(tab)[0]
	qty = 1
	_refresh()

func close() -> void:
	if not is_open(): return
	_overlay.hide()
	layer = 40
	_overlay.down = ""
	if not packing.is_empty():game.cancel_facility_pack()
	packing.clear()
	popup=""
	_local.clear()
	field=null
	bag=null
	if not game.game_over:get_tree().paused=_was_paused

func back() -> void:
	if not _local.is_empty():
		_local.clear()
		_say("残りの手作りを中止しました")
	elif popup != "":
		popup = ""
		if not packing.is_empty(): game.cancel_facility_pack()
		packing.clear()
	elif _return_key:
		var old := _return_key
		_return_key = ""
		_change(old)
	else: close()
	_dirty = true

func _input(event: InputEvent) -> void:
	if not is_open(): return
	if event is InputEventKey:
		get_viewport().set_input_as_handled()
		if not event.pressed or event.echo: return
		if event.keycode == KEY_ESCAPE: back()
		elif event.keycode in [KEY_F,KEY_K]: close()
		elif not _local.is_empty(): return
		elif event.keycode == KEY_TAB and not in_field():
			close()
			game.inventory_ui.open()
		elif event.keycode == KEY_B: act("tab/2")
		elif event.keycode == KEY_O: act("jobs" if popup == "" else "back")
		elif not popup.is_empty(): return
		elif event.keycode in [KEY_ENTER,KEY_KP_ENTER]: act("submit")
		elif event.keycode in [KEY_EQUAL,KEY_PLUS,KEY_KP_ADD]: act("add")
		elif event.keycode in [KEY_MINUS,KEY_KP_SUBTRACT]: act("sub")
		elif event.keycode in [KEY_1,KEY_2,KEY_3]: act("tab/"+str(event.keycode-KEY_1))
		elif event.keycode in [KEY_LEFT,KEY_RIGHT,KEY_UP,KEY_DOWN]:
			var stride := 4 if tab == 1 else 3
			var step: int = {KEY_LEFT:-1,KEY_RIGHT:1,KEY_UP:-stride,KEY_DOWN:stride}[event.keycode]
			var ids: Array = catalog.entries(tab)
			_change(ids[posmod(ids.find(key)+step,ids.size())])

func _unhandled_input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.echo or is_open(): return
	if game.process_mode == Node.PROCESS_MODE_DISABLED or get_tree().paused or not game.visible: return
	if event.keycode in [KEY_F,KEY_B]:
		get_viewport().set_input_as_handled()
		if event.keycode == KEY_B: open_entry("build:workbench")
		else:open()

func _process(delta: float) -> void:
	if not is_open():return
	if not _local.is_empty():_tick_local(delta)
	_refresh_in-=delta
	if _dirty or _refresh_in<=0:_refresh()

func _refresh() -> void:
	if not is_open():return
	_refresh_in=0.18
	_dirty=false
	key=catalog.link(key)
	jobs=ledger.collect()
	cards.clear()
	for id in catalog.entries(tab):
		var card:Dictionary=catalog.row(id)
		card["busy"]=ledger.rows.has(id) and not (in_field() and tab==0)
		cards.append(card)
	detail=catalog.row(key,qty)
	qty=detail.qty
	page=clampi(page,0,maxi(0,ceili(jobs.size()/4.0)-1))
	_overlay.queue_redraw()

func local_blocked(e:Dictionary)->bool:
	return in_field() and tab==0 and (bag==null or e.status=="short")

func summary(e:Dictionary)->String:
	if e.hint:return e.hint
	if not e.missing.is_empty():
		var gaps:=PackedStringArray()
		for it in e.missing:gaps.append("%s ×%d"%[ItemDB.name_of(it),e.missing[it]])
		return "不足　"+"・".join(gaps)
	if tab==0:return "%s が手作り　約 %.1f 秒"%[member().char_name,e.time*e.qty]
	if in_field():return "舟で作業　完成品は舟の倉庫へ"
	if not e.steps.is_empty():
		var parts:=PackedStringArray()
		for id in e.steps:parts.append("%s ×%d"%[catalog.title(id),e.steps[id]])
		return "自動で準備　"+"・".join(parts)
	if e.status=="incoming":return "材料の到着待ち"
	return "仲間が運搬・作業します"

func wheel(dir:int, pos:Vector2)->void:
	if popup=="jobs":page+=dir
	elif popup=="" and pos.x>635 and _local.is_empty():qty=clampi(qty-dir,1,detail.max)
	_refresh()

func act(id:String) -> void:
	if not is_open():return
	var cmd:=id.get_slice("/",0)
	var arg:=id.get_slice("/",1)
	if not _local.is_empty() and cmd not in ["close","back"]:return
	match cmd:
		"tab":
			_return_key=""
			_change(catalog.entries(int(arg))[0])
		"pick":
			_return_key=""
			_change(arg)
		"close":close()
		"back":back()
		"submit":_submit()
		"add","sub","five":qty=clampi(qty+int({"add":1,"sub":-1,"five":5}[cmd]),1,detail.max)
		"jobs","order":
			popup="jobs"
			job_focus = arg
			page = 0
			for i in jobs.size():
				if jobs[i].key == arg: page = floori(float(i)/4.0)
		"details": popup = "details"
		"actor":
			if not in_field():
				actor = (actor+1)%game.workers.size()
				game._select(member())
		"prev","next": page += -1 if cmd == "prev" else 1
		"first","hold","resume","cancel":
			game.work_orders.manage(arg, "pause" if cmd=="hold" else cmd)
			job_focus = arg
			_say({"first":"待ち分を先頭へ移動","hold":"待ち分を保留","resume":"再開しました","cancel":"未着手分を取り消しました"}[cmd])
		"refill","less","plus": _adjust_refill(int(arg),cmd)
		"rooms":
			if not in_field():
				close()
				game.room_ui.open()
			else: _say("部屋の配置は舟に戻ってから")
		"vehicle":
			close()
			var gate = game.mine_arrival_gate
			if gate and gate.upgrade_panel and gate._at_stopped_mine() and game.get_meta("quarry_armor_trial",false):
				gate.upgrade_panel.open_armor_goal()
			else:
				game.vehicle_ui.open()
				game.vehicle_ui.preview_armor("plate")
		"pack": _pack()
		"equip": _equip()
		"hunt":
			if game.hunt_request_remaining(arg)>0:game.cancel_hunt(arg)
			else:game.request_hunt(arg)
		"waitfor":
			var next:String=catalog.link(arg)
			popup=""
			_change(next)
	if is_open():_refresh()

func _submit() -> void:
	var before := key
	_refresh()
	if key != before: return
	if detail.complete or local_blocked(detail): return
	if detail.wait:
		act("order/"+key)
		return
	if detail.lock and not detail.get("after_upgrade",false):
		_return_key = key
		if detail.jump == "rooms": act("rooms")
		else: _change(detail.jump)
		return
	if in_field() and tab == 0:
		_local = {"id":key,"time":detail.time,"elapsed":0.0,"n":qty,"done":0}
		return
	var accepted := 0
	if key.begins_with("build:"):
		for i in qty:
			if game.request_build(key.trim_prefix("build:")): accepted += 1
	else: accepted = game.request_order(key,qty)
	if accepted <= 0:
		_say("注文できませんでした。材料と設備をご確認ください")
		return
	var note := "予約" if detail.status in ["short","incoming"] else "注文"
	_say("%s ×%d　%sしました%s" % [detail.name,accepted,note,"　帰還後に舟で作業" if in_field() else ""])
	qty = 1
	if _return_key:
		var target := _return_key
		_return_key = ""
		_change(target)

func _tick_local(delta: float) -> void:
	if not in_field() or not bag:
		_local.clear()
		return
	_local.elapsed += delta
	if _local.elapsed < _local.time: return
	var r := GameData.recipe_by_id(_local.id)
	if not bag.make_one(r):
		_local.clear()
		_say("バッグの材料と空きを確認してください")
		return
	_local.elapsed -= _local.time
	_local.done += 1
	game.total_crafted_by_hand += 1
	game.world.record_recipe_completed(r)
	if _local.done == _local.n:
		_say("%s　バッグに %s ×%d" % [member().char_name,r.name,_local.done])
		_local.clear()
		qty = 1
	_dirty = true

func _adjust_refill(it:int,cmd:String)->void:
	var cfg:Dictionary=game.refill_settings.get(it,{"target":1,"enabled":false})
	if cmd=="refill":cfg.enabled=not cfg.enabled
	else:
		cfg.target=clampi(int(cfg.target)+(1 if cmd=="plus" else -1),0,999)
		cfg.enabled=cfg.target>0
	if cfg.enabled and cfg.target==0:cfg.target=1
	game.refill_settings[it]=cfg

func _equip()->void:
	if in_field():
		if bag and bag.swap_tool(member(),detail.icon):_say(member().char_name+" が装備しました")
		else:_say("バッグの空きと道具を確認してください")
	else:_say(Compare.equip(game,member(),detail.icon))

func pack_id()->String:
	if in_field() or tab!=2:return ""
	var id:String=detail.site
	if not FacilityDB.has(id) or game.base.facility_count(id)==0:return ""
	return id

func _pack()->void:
	var id:=pack_id()
	if not id:return
	if not packing.is_empty():
		var ok:bool=game.pack_facility(packing)
		packing.clear()
		_say("完成品を倉庫へ戻しました" if ok else "設備の状態が変わりました")
		back()
		return
	var slot:int=game.base.built[id].back()
	var reason:String=game.facility_pack_reason(id,slot)
	if reason:_say(reason)
	else:packing=game.facility_pack_request(id,slot)

func hunt_choice()->String:
	if in_field():return ""
	for it in ([_hunt_item] if _hunt_item>=0 else detail.missing.keys()):
		var sources:=local_hunt_sources(game,GameData.creature_sources_for(it))
		if not sources.is_empty():return str(sources[0])
	return ""

func open_hunt_source(it:int)->void:
	open()
	popup="details"
	_hunt_item=it
	_dirty=true

static func local_hunt_sources(game, sources: Array) -> Array:
	if game == null or game.world == null:return []
	var local:Array=[]
	var here:Dictionary=game.world.locations.get(game.world.key(),{})
	for row in here.values():
		if row.get("type","")!="creature" or row.get("spent",false):continue
		var id:String=row.get("data",{}).get("species","")
		if id in sources and id not in local:local.append(id)
	return local
