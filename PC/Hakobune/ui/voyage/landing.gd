extends CanvasLayer
## A non-blocking receipt, based on the recorded start and end counters.
const B=preload("res://ui/voyage/brass.gd")
var game
var strip:Panel
var title:Label
var brief:Label
var sheet:ColorRect
var summary:Label
var list:Label
var _scroll:ScrollContainer
var _label:Label
var _body:Panel
var _more:Button
var _watch
var _shown:Dictionary={}
var _read_left:=0.0
var _pressing:=false

func setup(g) -> void:
	game=g
	layer=78
	process_mode=Node.PROCESS_MODE_ALWAYS
	strip=Panel.new()
	B.card(strip)
	add_child(strip)
	strip.position=Vector2(30,638)
	strip.size=Vector2(1220,72)
	var seal:=TextureRect.new()
	seal.texture=B.icon("check")
	B.put(strip,seal,Rect2(20,17,38,38))
	title=B.text("",19,B.GOLD)
	brief=B.text("",19)
	brief.clip_text=true
	B.put(strip,title,Rect2(76,6,847,28))
	B.put(strip,brief,Rect2(76,34,847,30))
	_more=B.button("詳しく","request",_open_strip)
	var dismiss:=B.button("閉じる","back",close,"plain")
	B.put(strip,_more,Rect2(932,13,131,46))
	B.put(strip,dismiss,Rect2(1074,13,130,46))
	for button in [_more,dismiss]:
		button.button_down.connect(func():_pressing=true)
		button.button_up.connect(func():_pressing=false)
	strip.hide()
	sheet=ColorRect.new()
	sheet.color=Color("06121bc9")
	add_child(sheet)
	sheet.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	sheet.gui_input.connect(_outside)
	_body=B.board(sheet,Rect2(244,96,792,518))
	_label=B.text("",25,B.GOLD)
	B.put(_body,_label,Rect2(32,23,575,44))
	B.put(_body,B.button("閉じる","back",close,"plain"),Rect2(606,26,152,44))
	var clock:=TextureRect.new()
	clock.texture=B.icon("time")
	B.put(_body,clock,Rect2(32,89,30,30))
	summary=B.text("",20,B.MINT)
	B.put(_body,summary,Rect2(76,82,684,44))
	var scroll:=ScrollContainer.new()
	_scroll=scroll
	scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	B.put(_body,scroll,Rect2(32,141,730,350))
	list=B.text("",21)
	list.add_theme_constant_override("line_spacing",13)
	list.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	list.custom_minimum_size.x=697
	scroll.add_child(list)
	sheet.hide()

func full()->bool:
	return sheet!=null and sheet.visible

func _outside(event:InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_LEFT:
		sheet.accept_event()
		close()

func _input(event:InputEvent) -> void:
	if not full():return
	if event is InputEventKey:
		if event.pressed and event.keycode==KEY_ESCAPE:close()
	elif event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_RIGHT:
		if event.pressed:close()
	else:return
	get_viewport().set_input_as_handled()

func _hide() -> void:
	sheet.hide()
	strip.hide()
	_read_left=0.0
	_pressing=false

func close() -> void:
	# An arrival may have replaced the previous report in this very frame.
	if _watch!=null and is_same(_shown,_watch.report):_watch.arrival_left=0.0
	_hide()

func _blocked()->bool:
	var gate=game.mine_arrival_gate
	if gate!=null:
		if is_instance_valid(gate.field):return true
		if gate.atlas!=null and gate.atlas.slip!=null and gate.atlas.slip.is_visible_in_tree():return true
	return game.game_over or game.has_open_management_panel()

func _open_strip() -> void:
	if strip.visible and _more.visible and is_same(_shown,_watch.report):show_full()

func _duration(r:Dictionary) -> String:
	return "経過 %.0f秒　使った燃料 %.1f" % [r.seconds,r.fuel]

func show_full() -> void:
	if _watch==null or _watch.report.is_empty() or _blocked(): return
	var r:Dictionary=_watch.report
	_shown=r
	_label.text=r.title
	# Keep historical/custom lines intact. A one-line time and fuel record
	# says nothing about whether the crew worked or rested during the leg.
	var rows:Array=r.lines.duplicate()
	summary.text=_duration(r)
	if rows.back()==summary.text:rows.pop_back()
	if not r.made.is_empty() or not r.stored.is_empty():
		summary.text+="　　完成と倉庫へのお届けは別々に記録"
	list.text="\n".join(rows)
	_scroll.visible=not rows.is_empty()
	_scroll.size.y=clampf(maxf(list.get_minimum_size().y,42.0*rows.size()),46,350)
	_body.size.y=168+_scroll.size.y if _scroll.visible else 152.0
	_body.position.y=roundf(360.0-_body.size.y*0.5)
	_scroll.scroll_vertical=0
	_hide()
	sheet.show()

func _process(dt:float) -> void:
	if game==null or game.game_over or not game.has_meta("voyage_watch"):
		if strip:_hide()
		return
	_watch=game.get_meta("voyage_watch")
	var r:Dictionary=_watch.report
	# The field suspends the trip clock, even if the player spends minutes
	# away. Leave their report in More but retire the temporary banner.
	var away=game.mine_arrival_gate
	if away!=null and is_instance_valid(away.field) and _watch.arrival_left>0.0:
		_watch.arrival_left=0.0
	if r.is_empty() or _blocked():
		_hide()
		return
	if full():
		if not is_same(_shown,r):
			if _watch.arrival_left>0.0:show_full()
			else:_hide()
		return
	# The saved timer keeps counting down. Only the visible strip can earn
	# extra reading time. A new trip, menu or field cancels that extension.
	if _watch._active or (_watch.arrival_left<=0.0 and _read_left<=0.0):
		_hide()
		return
	# Replace just the station tip for a few seconds. The boarding button and
	# all four destinations remain usable, including the first frame of arrival.
	var gate=game.mine_arrival_gate
	var station:bool=gate!=null and gate.atlas!=null and gate.atlas.is_visible_in_tree()
	if gate!=null and gate.visible_state()!="idle" and not station:
		_hide()
		return
	if station:
		strip.position.y=74
	else:
		var deck=game.travel_hud.deck
		if game.town_ui._waiting or (_watch.phase!="" and _watch.phase!="clear") or (deck!=null and (deck.focus!="" or deck.expanded!="")):
			_hide()
			return
		strip.position.y=178 if _watch.phase=="clear" else 96
	if strip.visible and is_same(_shown,r):
		if not _pressing and not Rect2(Vector2.ZERO,strip.size).has_point(strip.get_local_mouse_position()):
			_read_left=maxf(0.0,_read_left-dt)
	else:
		_read_left=0.0
		_pressing=false
	_read_left=maxf(_read_left,_watch.arrival_left)
	if _read_left<=0.0:
		_hide()
		return
	_shown=r
	_more.visible=r.lines.size()!=1 or r.lines.front()!=_duration(r)
	title.text=r.title
	brief.text=r.brief
	brief.tooltip_text=brief.text
	strip.show()
