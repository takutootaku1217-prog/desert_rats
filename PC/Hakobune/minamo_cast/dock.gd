extends CanvasLayer
## Lives only on the street of the isolated PC copy. No save or crew hooks.
const Sign=preload("res://ui/voyage/brass.gd")
const Viewer=preload("res://minamo_cast/book/viewer.gd")
var owner_ui
var quay
var listing:Button
var swap:Button
var page
var open_button_rect:=Rect2(329,13,153,43)

func connect_port(backdrop,city):
	owner_ui=city
	quay=backdrop
	process_mode=Node.PROCESS_MODE_ALWAYS
	layer=121
	listing=Sign.button("港の仲間帳   K","crew",open_book,"sea",17)
	Sign.put(city._facilities,listing,Rect2(18,82,195,47))
	listing.focus_mode=Control.FOCUS_NONE
	listing.tooltip_text="黄色目とロボット4体を見る。石畳の仲間を直接選ぶこともできます。"
	swap=Sign.button("黄色目の原画   Y","",switch_ink,"plain",17)
	Sign.put(city._facilities,swap,Rect2(225,82,186,47))
	swap.focus_mode=Control.FOCUS_NONE
	swap.tooltip_text="黄色目だけ原画のドットと立体版を切り替えます。F7で以前の人通りに戻ります。"
	city._facilities.visibility_changed.connect(_closed)
	quay.visibility_changed.connect(_closed)

func switch_ink():
	if not allowed() or not quay._show_minamo:return
	var cast=quay._minamo_cast
	cast.use_ink=not cast.use_ink
	swap.text="立体版に戻す   Y" if cast.use_ink else "黄色目の原画   Y"
	quay.queue_redraw()

func _closed():
	if page and not allowed():close_book()

func allowed()->bool:
	if not is_instance_valid(listing) or not owner_ui._facilities.is_visible_in_tree():return false
	if not is_instance_valid(quay) or not quay.is_visible_in_tree():return false
	if owner_ui._panel.visible or (owner_ui.quay and owner_ui.quay.paper.visible):return false
	if owner_ui.game.save_ui and owner_ui.game.save_ui.is_open():return false
	return true

func open_book(who:int=-1):
	if page or not allowed():return
	page=Viewer.new()
	page.docked=true
	add_child(page)
	page.set_process_unhandled_input(false)
	if who>=0:page._choose(who)
	page.queue_redraw()
	var focus:=get_viewport().gui_get_focus_owner()
	if focus:focus.release_focus()

func close_book():
	if not page:return
	page.hide()
	page.queue_free()
	page=null
	Input.set_default_cursor_shape(Input.CURSOR_ARROW)

func _input(e:InputEvent):
	if page:
		get_viewport().set_input_as_handled()
		if e is InputEventKey and e.pressed and not e.echo and e.keycode in [KEY_ESCAPE,KEY_K]:
			close_book()
		elif e is InputEventMouseButton and e.button_index==MOUSE_BUTTON_LEFT and e.pressed and page.overlay and open_button_rect.has_point(e.position):
			close_book()
		else:page._unhandled_input(e)
		return
	if not allowed():return
	if e is InputEventKey and e.pressed and not e.echo and not e.is_command_or_control_pressed() and not e.alt_pressed:
		if e.keycode==KEY_K:
			get_viewport().set_input_as_handled()
			open_book()
		elif e.keycode==KEY_Y and quay._show_minamo:
			switch_ink()
			get_viewport().set_input_as_handled()
		elif e.keycode==KEY_F7:
			quay._show_minamo=not quay._show_minamo
			listing.visible=quay._show_minamo
			swap.visible=quay._show_minamo
			quay.queue_redraw()
			get_viewport().set_input_as_handled()
	elif e is InputEventMouseButton and e.button_index==MOUSE_BUTTON_LEFT and e.pressed and quay._show_minamo:
		var marks:Array=quay._minamo_cast.marks
		for i in range(marks.size()-1,-1,-1):
			var m:Array=marks[i]
			var area:=Rect2(m[1]-Vector2(39.,78.)*m[5],Vector2(78.,96.)*m[5])
			if area.has_point(e.position):
				get_viewport().set_input_as_handled()
				open_book(m[0])
				return
