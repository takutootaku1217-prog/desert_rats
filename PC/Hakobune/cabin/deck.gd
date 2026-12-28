extends Node
## One running PC project. Loading a second destination never replaces the
## first destination's game data, auto-saves, or awards items to another mode.
const Menu = preload("res://cabin/tickets.gd")
const SCENES = [
	"res://scenes/quarry_winch_trial.tscn",
	"res://minamo/Town.tscn",
	"res://cabin/Friends.tscn",
	"res://dunes/Room.tscn",
	"res://dunes/aogami/Room.tscn",
	"res://scenes/roam/Practice.tscn"
]
const NAMES = ["はじまりの街と旅路", "水輪市ミナモ", "港の仲間帳", "砂原の三種", "アオガミオオカミ", "戦闘演習"]
const DIMS = Vector2i(1280, 720)
var menu
var current := -1
var last := -1
var switching := false
var rooms := {}
var saved_input := true
const BOARD_ACTION := &"pc_travel_board"

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	saved_input = Input.use_accumulated_input
	# The exploration and save overlays deliberately consume ALL events.
	# Read the single shared shortcut before any one room can swallow it.
	if not InputMap.has_action(BOARD_ACTION):
		var key := InputEventKey.new()
		key.keycode = KEY_F1
		var mouse := InputEventMouseButton.new()
		mouse.button_index = MOUSE_BUTTON_XBUTTON1
		InputMap.add_action(BOARD_ACTION)
		InputMap.action_add_event(BOARD_ACTION, key)
		InputMap.action_add_event(BOARD_ACTION, mouse)
	menu = Menu.new()
	add_child(menu)
	menu.chosen.connect(choose)
	menu.back.connect(resume)
	_open_menu()
	# SaveUI's explicit new-game flow reloads the current scene.
	if SaveUI.skip_start_once:
		choose(0)

func _open_menu() -> void:
	get_tree().paused = false
	Input.use_accumulated_input = saved_input
	Input.set_default_cursor_shape(Input.CURSOR_ARROW)
	DisplayServer.window_set_title("ハコ舟　｜　旅の入口")
	current = -1
	menu.refresh(last, rooms.keys())
	menu.show()
	menu.process_mode = Node.PROCESS_MODE_ALWAYS

func _process(_delta: float) -> void:
	if not switching and Input.is_action_just_pressed(BOARD_ACTION):
		if current >= 0: leave()
		else: resume()

func resume() -> void:
	if last >= 0: choose(last)

func choose(index: int) -> void:
	if switching or current >= 0 or index < 0 or index >= SCENES.size(): return
	switching = true
	menu.waiting = index
	menu.queue_redraw()
	# Finish this input event before the new room starts accepting input.
	await RenderingServer.frame_post_draw
	call_deferred("_enter", index)

func _mount(index: int, scene: PackedScene) -> Dictionary:
	var host := SubViewportContainer.new()
	host.name = "Station%d" % index
	host.size = DIMS
	host.stretch = true
	host.process_mode = Node.PROCESS_MODE_ALWAYS
	host.mouse_filter = Control.MOUSE_FILTER_STOP
	host.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var view := SubViewport.new()
	view.name = "Native"
	view.size = DIMS
	view.disable_3d = true
	view.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_LINEAR if index == 1 else Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
	host.add_child(view)
	add_child(host)
	move_child(host, 0)
	var actor := scene.instantiate()
	actor.process_mode = Node.PROCESS_MODE_PAUSABLE
	view.add_child(actor)
	return {"host":host, "view":view, "actor":actor, "paused":false, "modes":[], "streams":[]}

func _enter(index: int) -> void:
	if not rooms.has(index):
		var scene := load(SCENES[index]) as PackedScene
		if not scene or not scene.can_instantiate():
			menu.waiting = -1
			menu.warning = "開けませんでした。ZIPをすべて展開してから、もう一度お試しください。"
			menu.queue_redraw()
			switching = false
			return
		rooms[index] = _mount(index, scene)
	else:
		var r: Dictionary = rooms[index]
		get_tree().paused = r.paused
		Input.use_accumulated_input = r.accumulate
		r.host.visible = true
		r.host.process_mode = Node.PROCESS_MODE_ALWAYS
		for item in r.modes:
			if is_instance_valid(item[0]): item[0].process_mode = item[1]
		r.modes.clear()
		r.view.gui_disable_input = false
		r.view.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
		for player in r.streams:
			if is_instance_valid(player): player.stream_paused = false
		r.streams.clear()
	# Both routes use the same live voyage. Never start a fresh game when
	# returning from the walkable district, even after an F1 detour.
	if index == 1 and rooms.has(0):
		var town = rooms[1].actor
		if not town.voyage_requested.is_connected(leave.bind(0)):
			town.voyage_requested.connect(leave.bind(0))
		town.queue_redraw()
	current = index
	last = index
	menu.hide()
	menu.process_mode = Node.PROCESS_MODE_DISABLED
	menu.waiting = -1
	Input.set_default_cursor_shape(Input.CURSOR_ARROW)
	DisplayServer.window_set_title("ハコ舟　｜　" + NAMES[index] + "　　F1 旅の入口")
	switching = false

# The main game has always-on HUDs even while its economy is paused. Stop
# all such subtrees too, without resuming a worker or clearing a modal.
func _suspend(n: Node, room: Dictionary) -> void:
	if n is AudioStreamPlayer and n.playing and not n.stream_paused:
		n.stream_paused = true
		room.streams.append(n)
	if n.process_mode != Node.PROCESS_MODE_INHERIT and n.process_mode != Node.PROCESS_MODE_DISABLED:
		room.modes.append([n, n.process_mode])
	for child in n.get_children():
		_suspend(child, room)

func visit_minamo() -> void:
	if current == 0: leave(1)

func leave(destination := -1) -> void:
	if switching or current == -1: return
	switching = true
	call_deferred("_pause_room", destination)

func _pause_room(destination: int) -> void:
	var r: Dictionary = rooms[current]
	if current == 1:
		r.actor.clear_keys()
		r.actor.cancel_pointer()
	if current == 2: r.actor.drag = false
	if current == 4: r.actor.cancel_pointer()
	r.paused = get_tree().paused
	r.accumulate = Input.use_accumulated_input
	r.view.gui_release_focus()
	r.view.gui_disable_input = true
	_suspend(r.actor, r)
	for item in r.modes:
		item[0].process_mode = Node.PROCESS_MODE_DISABLED
	r.host.process_mode = Node.PROCESS_MODE_DISABLED
	r.host.hide()
	r.view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	if rooms.has(destination):
		_enter(destination)
		return
	_open_menu()
	switching = false
	if destination >= 0: choose(destination)

func _exit_tree() -> void:
	Input.use_accumulated_input = saved_input
