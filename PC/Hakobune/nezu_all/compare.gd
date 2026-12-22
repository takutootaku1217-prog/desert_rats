extends Node
## Rendering-only tour. No field AI, interaction, inventory or combat simulation.
const PILOT := preload("res://scenes/quarry_winch_trial.tscn")
const Fight := preload("res://scenes/valley/taming.gd")
const Sheets := preload("res://scenes/crew_motion/sheets.gd")
const Actor := preload("res://scenes/crew_motion/crew_sprite.gd")
const PanelHUD := preload("res://nezu_all/panel.gd")
const STONE := preload("res://scenes/valley/art/granite.png")
const TWIG := preload("res://scenes/valley/art/twig.png")
const ACTIONS := ["mine","gather","dodge","hurt","idle","walk","ready","attack"]
const ANGLES := [1,3,1,7,0,3,1,2]
const ORIGIN := Vector2(319,501)
const RATE := 60
const SECTION := 90
const LEAD := 15
const STILLS := [
	[7,40,50,78], [7,45,48,55,78], [7,23,32,38,78], [7,20,30,78]
]
# The posed outside boot advances ~10 px by F9. From touchdown to F15
# compensate its local return, so its world-space contact stays planted.
# Presentation offset in projected scene units, never passed to movement AI.
const SIDE_ORIGIN := [0.0,0.0,0.0,0.0,0.0,0.0,1.25,4.0,6.75,8.0,8.0,8.0,10.55,13.14,15.58,18.0]

var field
var hero: Actor
var detail := Actor.new()
var props: Array[Sprite2D] = []
var hud
var heading := 1
var clip := 0
var segment := 0
var tick := 0
var playing := true
var cycle := true
var full := false
var movie := false
var movie_tick := 0
var remainder := 0.0

func _ready() -> void:
	movie = "--movie" in OS.get_cmdline_user_args()
	var pilot := PILOT.instantiate()
	add_child(pilot)
	var gate = pilot.get_child(0).mine_arrival_gate
	gate._open_valley()
	field = gate.field
	field.get_node("Overlay").hide()
	# In the reduced ABC pack a missing animal sheet produces a floating
	# debug label. Omit only such labels in this visual comparison.
	var visible_herd := []
	for animal in field.wildlife.herd:
		if field.wildlife.sheets.has(animal.id): visible_herd.append(animal)
	field.wildlife.herd = visible_herd
	field.controlled = field.encounter.job
	field.dragged = true
	for child in pilot.find_children("*", "Node", true, false):
		child.process_mode = Node.PROCESS_MODE_DISABLED
	pilot.process_mode = Node.PROCESS_MODE_DISABLED
	hero = field.cast.hunter
	# The copy retains the artist's event positions, shadow and FX.
	var spec: Dictionary = hero.spec.duplicate(true)
	for action in spec.actions.keys():
		if action not in ACTIONS:
			spec.actions.erase(action)
			continue
		spec.actions[action].texture = "res://nezu_all/sheets/d_%s.png" % action
	var frames := Sheets.build(spec)
	if not frames:
		push_error("Could not load D sprite sheets for all eight directions.")
		get_tree().quit(2)
		return
	hero.sprite_frames = frames
	hero.material = null
	hero.start("mine",heading,true)
	hud = PanelHUD.new()
	add_child(hud)
	hud.install(self)
	detail.setup(spec,frames)
	hud.overlay.add_child(detail)
	# 4 native pixels equals roughly 3x the ordinary 1.35 valley view.
	detail.scale = Vector2.ONE * 4.0
	for unit in [hero,detail]:
		var prop := Sprite2D.new()
		prop.show_behind_parent = true
		prop.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		unit.add_child(prop)
		props.append(prop)
	_camera()
	_show_frame()

func _camera() -> void:
	field.zoom_index = 0 if full else 1
	field.scale = Vector2.ONE * field.ZOOMS[field.zoom_index]
	field._pan(Vector2.ZERO if full else Vector2(0,-252))

func _segment(i: int) -> void:
	segment = i % ANGLES.size()
	clip = floori(float(segment) / 2.0)
	heading = ANGLES[segment]

func _sample(t: int) -> int:
	var age := float(maxi(0,t-LEAD)) / RATE
	if clip == 7:
		# Match the actual valley's sword playback clock and frame of impact.
		if age < Fight.CONTACT:
			return mini(7,floori(8.0*age/Fight.CONTACT))
		if age < Fight.SWING:
			return 8+floori(10.0*(age-Fight.CONTACT)/(Fight.SWING-Fight.CONTACT))
		return 17
	var info: Dictionary = hero.spec.actions[ACTIONS[clip]]
	return mini(info.timeline.size()-1,floori(age * float(info.fps)))

func _stride(direction: int) -> Vector2:
	var xy: Array = hero.spec.stride_vectors[Sheets.DIRECTIONS[direction]]
	return Vector2(xy[0],xy[1])

func _offset(f: int) -> Vector2:
	if clip == 2:
		return _stride((heading+2)%8) * (SIDE_ORIGIN[f] / float(hero.spec.stride_px))
	if clip == 5:
		return _stride(heading) * (f / 24.0)
	return Vector2.ZERO

func _props(f: int) -> void:
	if clip > 1:
		for sprite in props: sprite.hide()
		return
	var info: Dictionary = hero.spec.actions[ACTIONS[clip]]
	var direction: String = Sheets.DIRECTIONS[heading]
	var cue: Array = info.event_position_px[direction]
	var at := Vector2(cue[0],cue[1]) + hero.offset
	var size := Vector2(20,17)
	var texture: Texture2D = STONE
	if clip == 0:
		at += Vector2(signf(at.x)*3,6)
	else:
		size = Vector2(18,15)
		texture = TWIG
		# Only the visual twig attaches to the hand. No pick-up is dispatched.
		if f >= int(info.events.take):
			var xy: Array = info.track_px[direction][f]
			at = Vector2(xy[0],xy[1]) + hero.offset
		at += Vector2(signf(at.x)*2,1)
	for sprite in props:
		sprite.texture = texture
		sprite.scale = size / texture.get_size()
		sprite.position = at.round()
		sprite.visible = clip == 0 or f < 21

func _show_frame() -> void:
	var f := _sample(tick)
	var offset := _offset(f)
	var p := ORIGIN+offset
	field.clock = float(tick) / RATE
	field.wildlife.time = field.clock
	field.encounter.hunter = p
	hero.position = field.to_local(field.to_global(p).round())
	# Centre the entire travel range in the inset, without tracking the actor.
	var origin := Vector2(1027,406)
	if clip == 0:
		origin.y = 426 if heading in [3,4,5] else (380 if heading == 0 else 390)
	elif clip == 1:
		origin.y = 398
	if clip in [2,5]:
		origin -= _offset(23 if clip == 5 else 15) * detail.scale * 0.5
	detail.position = (origin+offset*detail.scale).round()
	for unit in [hero,detail]:
		field.cast._pose(unit,ACTIONS[clip],heading,f)
	_props(f)
	field.cast.refresh()
	field.queue_redraw()
	hud.sync(f)

func _process(delta: float) -> void:
	if not hud: return
	if movie:
		if movie_tick >= SECTION * ANGLES.size():
			get_tree().quit()
			return
		_segment(floori(float(movie_tick) / SECTION))
		tick = movie_tick % SECTION
		_show_frame()
		if tick in STILLS[clip] and OS.has_environment("NEZU_STILLS"):
			RenderingServer.frame_post_draw.connect(_proof.bind(movie_tick),CONNECT_ONE_SHOT)
		movie_tick += 1
	elif playing:
		remainder += delta*RATE
		var elapsed := floori(remainder+0.000001)
		if elapsed < 1: return
		remainder -= elapsed
		tick += elapsed
		while tick >= SECTION:
			tick -= SECTION
			if cycle: _segment(segment+1)
		_show_frame()

func command(key: int) -> void:
	if movie or not hud: return
	if key >= KEY_1 and key <= KEY_8:
		heading = key-KEY_1
		cycle = false
	elif key in PanelHUD.POSE_KEYS:
		clip = PanelHUD.POSE_KEYS.find(key)
		cycle = false
		tick = 0
		remainder = 0.0
	else:
		match key:
			KEY_SPACE:
				playing = not playing
			KEY_TAB:
				cycle = not cycle
				if cycle:
					_segment(0)
					tick = 0
					playing = true
			KEY_R:
				tick = 0
				remainder = 0.0
				playing = true
			KEY_0:
				full = not full
				_camera()
			KEY_LEFT,KEY_RIGHT:
				playing = false
				remainder = 0.0
				var previous := _sample(tick)
				while _sample(tick) == previous:
					tick = posmod(tick + (1 if key == KEY_RIGHT else -1),SECTION)
			_:
				return
	_show_frame()

func _input(event: InputEvent) -> void:
	if movie or not hud: return
	if event is InputEventKey and event.pressed and not event.echo:
		command(event.keycode)
		get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		for key in hud.buttons:
			if hud.buttons[key].has_point(event.position):
				command(key)
				get_viewport().set_input_as_handled()
				break

func _proof(index: int) -> void:
	var file := OS.get_environment("NEZU_STILLS").path_join("%04d.png" % index)
	if get_viewport().get_texture().get_image().save_png(file) != OK:
		push_error("Frame export failed for " + file)
