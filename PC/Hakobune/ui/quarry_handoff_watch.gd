extends Control
## At the station the player can watch a real order all the way from
## collection through assembly to storage. A finished item is not a delivery.
const B = preload("res://ui/voyage/brass.gd")
const Plan = preload("res://ui/craftdesk/plan.gd")
var game
var gate
var recipe_id := ""
var info: Label
var marker: Label
var title: Label
var panel: Panel
var zoom: Button
var bars: Array[ColorRect] = []
var captions: Array[Label] = []
var _old_exterior := false
var _watching := false
var _zoomed := false
var _interval := 0.0
var _slot := ""
var _point := Vector2.ZERO
var _row_id := -1

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	panel = B.board(self,Rect2(18,14,801,115))
	title = B.text("",20,B.GOLD)
	title.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	title.clip_text=true
	B.put(panel,title,Rect2(18,8,438,32))
	info = B.text("",18)
	info.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	info.clip_text=true
	B.put(panel,info,Rect2(18,41,438,32))
	for label in ["材料を運ぶ","作る","倉庫に届ける"]:
		var i:=bars.size()
		var x:=18+i*152
		var bar:=ColorRect.new()
		bar.mouse_filter=Control.MOUSE_FILTER_IGNORE
		B.put(panel,bar,Rect2(x,80,6,22))
		bars.append(bar)
		var step:=B.text(label,17)
		B.put(panel,step,Rect2(x+14,74,138,32))
		captions.append(step)
	zoom = B.button("近くで見る","plus",_toggle)
	B.put(panel,zoom,Rect2(465,14,154,45))
	B.put(panel,B.button("加工場に戻る","back",gate.open_upgrade_panel,"plain"),Rect2(629,14,156,45))
	marker = B.text("",17,B.MUTED)
	marker.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
	B.put(panel,marker,Rect2(472,71,311,34))
	visibility_changed.connect(_on_visibility)

func _on_visibility() -> void:
	if not visible and _watching:
		_watching=false
		_zoomed=false
		if game.has_meta("counter_zoom"):game.remove_meta("counter_zoom")
		if _old_exterior and is_instance_valid(game.base_view) and gate._at_stopped_mine():
			game.base_view.set_mode(BaseView.Mode.EXTERIOR,true)

func _toggle() -> void:
	_zoomed=not _zoomed
	_frame()

func _frame() -> void:
	if _zoomed and _slot!="":
		game.set_meta("counter_zoom",_slot)
	elif game.has_meta("counter_zoom"):
		game.remove_meta("counter_zoom")
	zoom.text="全体を見る" if _zoomed else "近くで見る"
	zoom.disabled=_slot==""
	B.dress(zoom,"minus" if _zoomed else "plus")

func watch(id: String) -> void:
	recipe_id=id
	_row_id=-1
	if not _watching:
		_old_exterior=game.base_view.is_exterior()
		_watching=true
	game.base_view.set_mode(BaseView.Mode.INTERIOR,true)
	show()
	_update()

func _unhandled_input(event:InputEvent) -> void:
	if not is_visible_in_tree() or not event.is_action_pressed("ui_cancel"):return
	get_viewport().set_input_as_handled()
	gate.open_upgrade_panel()

func _process(delta:float) -> void:
	if not is_visible_in_tree():return
	_interval-=delta
	if _interval<=0:
		_interval=.14
		_update()
	queue_redraw()

func _draw() -> void:
	# A short inlaid stripe on the floor leaves both faces and tools visible.
	if not _watching:return
	var screen:=get_viewport().get_canvas_transform()*_point
	if screen.y>606 or screen.y<153 or screen.x<16 or screen.x>1264:return
	screen=screen.round()+Vector2(0,6)
	draw_line(screen-Vector2(21,0),screen+Vector2(21,0),B.DARK,6)
	for x in [-14,0,14]:
		draw_line(screen+Vector2(x-5,0),screen+Vector2(x+5,0),B.GOLD,3)

func _find(service) -> Dictionary:
	# Skip cancelled rows. Prefer a running unit over one which was merely
	# requested more recently. Search actual records only.
	var found:Dictionary={}
	var best:=-1
	for id in service.records:
		var r:Dictionary=service.records[id]
		if r.cancelled or (not recipe_id.is_empty() and recipe_id!=r.recipe):continue
		var score:=4 if r.finished>=0 else 3 if r.started>=0 else 2 if r.materials>=0 or r.material_walk>0 else 1
		if r.stored>=0:score=0
		if score>best or (score==best and ((score==0 and id>_row_id) or (score>0 and id<_row_id))):
			found=r
			_row_id=id
			best=score
	return found

func _phase(row:Dictionary)->String:
	if row.stored>=0:
		var group:Dictionary=game.processing_handoff.receipt_summary(_row_id)
		if group.pending==0:return "倉庫に%d個 届きました　注文から%.1f秒"%[group.received,group.duration]
		return "倉庫に%d個 届きました　続きが届くまで待とう"%group.received
	if row.finished>=0:
		for w in game.workers:
			if _row_id in w.carry_handoffs:return "完成！　%sが倉庫に運んでいます"%w.char_name
		return "完成！　倉庫へ運ぶ仲間を待っています"
	if row.started>=0:
		for lane in game.processor.lanes():
			if lane.current.get("handoff_id",0)!=_row_id:continue
			if not is_instance_valid(lane.worker):return "続きの作業をする仲間を待っています"
			var pct:=clampi(floori(100*lane.progress/maxf(.01,lane.current.time)),0,99)
			return "%sが作っています　%d%%"%[lane.worker.char_name,pct]
		return "作業中です"
	if row.materials>=0:
		if Plan.worker_names(game,GameData.Job.PROCESS)=="担当なし":return "作る仲間がいません。「仲間」で仕事を決めよう"
		return "材料が届きました。作る順番を待っています"
	for w in game.workers:
		if w.ai.haul_recipe.get("handoff_id",0)==_row_id:
			return w.char_name+("が材料を運んでいます" if w.carrying>=0 else "が材料を取りに向かっています")
	return Plan.status(game,row.recipe)

func _update() -> void:
	var service=game.processing_handoff
	var row:=_find(service)
	var recipe:=GameData.recipe_by_id(str(row.get("recipe",recipe_id if not recipe_id.is_empty() else "smelt"))).duplicate()
	if recipe.is_empty():return
	recipe.handoff_port=str(row.get("port",service.selected_port))
	_slot=game.base.room_slot("mess" if recipe.id=="cook" else "workshop")
	_frame()
	_point=game.processor.handoff_point(recipe)
	var room:="厨房" if recipe.id=="cook" else "加工室"
	marker.text="床の金色の印　受渡口は"+("倉庫側" if recipe.handoff_port=="warehouse" else room+"側")
	title.text="仲間の仕事　｜　"+str(recipe.name) if not row.is_empty() else "仲間の仕事"
	if not row.is_empty():
		var group:Dictionary=service.receipt_summary(_row_id)
		if group.units>1:
			title.text+="　届いた数 %d/%d"%[group.received,group.quantity]
	info.text=_phase(row) if not row.is_empty() else "加工場で作りたいものを選んでみよう"
	info.tooltip_text=info.text
	title.tooltip_text=title.text
	var at:=-1
	if not row.is_empty():
		at=3 if row.stored>=0 else 2 if row.finished>=0 else 1 if row.materials>=0 else 0
	for i in 3:
		var tint:=B.MINT if i<at else B.GOLD if i==at else B.MUTED
		bars[i].color=tint if i<=at else Color("4f6568")
		captions[i].text=("✓ " if i<at else "› " if i==at else "")+["材料を運ぶ","作る","倉庫に届ける"][i]
		captions[i].add_theme_color_override("font_color",tint)
