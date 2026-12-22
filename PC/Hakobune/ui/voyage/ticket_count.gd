extends SpinBox
## Integer editor for quotes. SpinBox normally accepts expressions and may
## turn "1+" into "1" between keystrokes. A bad edit cancels the live ticket
## until replaced by digits or a deliberate quantity button.
signal recount
signal needs_number
var invalid:=false
var _syncing:=false
var _raw:=""

func _init()->void:
	min_value=0
	max_value=99
	value=1
	rounded=true
	update_on_text_changed=false
	alignment=HORIZONTAL_ALIGNMENT_CENTER
	get_line_edit().select_all_on_focus=true
	value_changed.connect(_change)
	get_line_edit().text_changed.connect(_typed)
	get_line_edit().focus_exited.connect(_restore.call_deferred)

static func valid_number(s:String)->bool:
	return s.length()<=2 and s.is_valid_int() and not s.begins_with("+") and s.to_int()>=1

func matches(n:int)->bool:
	var text:=get_line_edit().text
	return not invalid and valid_number(text) and text.to_int()==n and int(value)==n

func set_count(n:int)->void:
	_syncing=true
	invalid=false
	set_value_no_signal(n)
	get_line_edit().text=str(n)
	_syncing=false

func _typed(text:String)->void:
	if _syncing or not editable:return
	_raw=text
	invalid=not valid_number(text)
	if invalid:
		needs_number.emit()
		return
	_syncing=true
	set_value_no_signal(text.to_int())
	_syncing=false
	recount.emit()

func _change(_v:float)->void:
	if not _syncing and editable and not invalid:recount.emit()

func _restore()->void:
	if is_inside_tree() and invalid and not get_line_edit().has_focus():
		get_line_edit().text=_raw

func _input(event:InputEvent)->void:
	if event is InputEventKey and event.pressed and invalid and event.keycode in [KEY_ENTER,KEY_KP_ENTER]:
		if is_visible_in_tree() and get_line_edit().has_focus():get_viewport().set_input_as_handled()
