extends Node
## Isolated presentation replay. The field generates no orders, hits, loot or saves.
const PILOT := preload("res://scenes/quarry_winch_trial.tscn")
const Fight := preload("res://scenes/valley/taming.gd")
const PanelHUD := preload("res://nezu_compare/panel.gd")
const HEADINGS := [1, 3]
const ROWS := ["SE", "NE"]
const ANIMATIONS := ["idle", "walk", "ready", "attack"]
const ORIGIN := Vector2(289, 483)
const RATE := 60
const SECTION := 270
const DURATION := SECTION * 2
const VARIANTS := 3

var field
var hero: AnimatedSprite2D
var books: Array[SpriteFrames] = []
var strides: Array[Vector2] = []
var hud
var tick := 0
var variant := 0
var active := -1
var playing := true
var cycle := true
var full := false
var movie := false
var movie_tick := 0
var remainder := 0.0

func _ready() -> void:
	movie = "--movie" in OS.get_cmdline_user_args()
	# Use the regular stage's entry and paint pass in a private process. Disable all
	# underlying input and simulation before frame zero; only this clock advances.
	var pilot := PILOT.instantiate()
	add_child(pilot)
	var gate = pilot.get_child(0).mine_arrival_gate
	gate._open_valley()
	field = gate.field
	field.get_node("Overlay").hide()
	field.controlled = field.encounter.job
	field.dragged = true # no hover outline in a comparison
	for child in pilot.find_children("*", "Node", true, false):
		child.process_mode = Node.PROCESS_MODE_DISABLED
	pilot.process_mode = Node.PROCESS_MODE_DISABLED
	hero = field.cast.hunter
	books.append(preload("res://scenes/crew_motion/art/yellow_ink.tres")) # Historical A.
	for direction in ROWS:
		var xy: Array = field.cast.hunter.spec.stride_vectors[direction]
		strides.append(Vector2(xy[0], xy[1]))
	for key in ["b", "c"]:
		var replacement := _book(key)
		if replacement == null:
			get_tree().quit(2)
			return
		books.append(replacement)
	hud = PanelHUD.new()
	add_child(hud)
	hud.install(self)
	_camera()
	_show_frame()

func _book(prefix: String) -> SpriteFrames:
	var book := SpriteFrames.new()
	book.remove_animation(&"default")
	for action in ANIMATIONS:
		var source := "res://nezu_compare/sheets/%s_%s.png" % [prefix, action]
		var image := load(source) as Texture2D
		var count := books[0].get_frame_count(action + "_SE")
		if not image or image.get_size() != Vector2(96 * count, 192):
			push_error("Missing or wrong atlas size: " + source)
			return null
		for row in ROWS.size():
			var clip := StringName(action + "_" + ROWS[row])
			book.add_animation(clip)
			book.set_animation_speed(clip, books[0].get_animation_speed(clip))
			book.set_animation_loop(clip, books[0].get_animation_loop(clip))
			for i in count:
				var cell := AtlasTexture.new()
				cell.atlas = image
				cell.region = Rect2(96 * i, 96 * row, 96, 96)
				cell.filter_clip = true
				book.add_frame(clip, cell)
	return book

func _camera() -> void:
	field.zoom_index = 0 if full else 1
	field.scale = Vector2.ONE * field.ZOOMS[field.zoom_index]
	field._pan(Vector2.ZERO if full else Vector2(0, -252))

# Sample the same source clips as valley_cast.gd. The blade's contact is
# timed by the actual field clock, not the 24 fps authoring rate.
func _sample(i: int) -> Vector2i:
	var t := i % SECTION
	if t < 60:
		return Vector2i(0, floori(t * 24.0 / RATE))
	if t < 180:
		return Vector2i(1, floori((t - 60) * 24.0 / 30.0) % 24)
	if t < 225:
		return Vector2i(2, floori((t - 180) * 24.0 / RATE))
	var swing := float(t - 225) / RATE
	if swing < Fight.CONTACT:
		return Vector2i(3, floori(8.0 * swing / Fight.CONTACT))
	if swing < Fight.SWING:
		return Vector2i(3, 8 + floori(10.0 * (swing - Fight.CONTACT) / (Fight.SWING - Fight.CONTACT)))
	return Vector2i(2, (18 + floori((t - 245) * 24.0 / RATE)) % 24)

func _show_frame() -> void:
	var row := 0 if tick < SECTION else 1
	var sample := _sample(tick)
	var heading: int = HEADINGS[row]
	var action: String = ANIMATIONS[sample.x]
	if active != variant:
		active = variant
		hero.sprite_frames = books[variant]
		# The original 2x detail shader replaces the base texture completely.
		# Only the actor's body changes. Keep its child shadow and effects.
		hero.material = field.cast.finish.inks[hero] if variant == 0 else null
		field.cast.hunter.start(action, heading, true)
	var p := ORIGIN if row == 0 else ORIGIN + 4.0 * strides[0]
	# Advance only when the foot pose changes. This avoids creeping on held frames.
	var steps := floori(clampi(tick % SECTION - 60, 0, 120) * 24.0 / 30.0)
	p += strides[row] * (steps / 24.0)
	field.clock = float(tick) / RATE
	field.wildlife.time = field.clock
	field.encounter.hunter = p
	hero.position = field.to_local(field.to_global(p).round())
	field.cast._pose(hero, action, heading, sample.y)
	field.cast.refresh()
	field.queue_redraw()
	hud.sync(row, sample)

func _process(delta: float) -> void:
	if not hud: return
	if movie:
		if movie_tick >= VARIANTS * DURATION:
			get_tree().quit()
			return
		tick = movie_tick % DURATION
		variant = floori(float(movie_tick) / DURATION)
		movie_tick += 1
		_show_frame()
		if (tick % SECTION) in [12, 98, 193, 234] and OS.has_environment("NEZU_STILLS"):
			RenderingServer.frame_post_draw.connect(_proof.bind(movie_tick-1), CONNECT_ONE_SHOT)
	elif playing:
		remainder += delta * RATE
		var steps := floori(remainder + 0.000001)
		if steps < 1: return
		remainder -= steps
		tick += steps
		while tick >= DURATION:
			tick -= DURATION
			if cycle: variant = (variant + 1) % VARIANTS
		_show_frame()

func command(key: int) -> void:
	if movie or not hud: return
	match key:
		KEY_1, KEY_A, KEY_2, KEY_B, KEY_3, KEY_C:
			variant = [KEY_1, KEY_A, KEY_2, KEY_B, KEY_3, KEY_C].find(key) >> 1
			cycle = false
		KEY_SPACE:
			playing = not playing
		KEY_TAB:
			cycle = not cycle
		KEY_R:
			tick = 0
			remainder = 0.0
			playing = true
		KEY_0:
			full = not full
			_camera()
		KEY_LEFT, KEY_RIGHT:
			playing = false
			remainder = 0.0
			var previous := _sample(tick)
			while _sample(tick) == previous:
				tick = posmod(tick + (1 if key == KEY_RIGHT else -1), DURATION)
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
				break
		get_viewport().set_input_as_handled()

func _proof(index: int) -> void:
	var file := OS.get_environment("NEZU_STILLS").path_join("%04d.png" % index)
	var err := get_viewport().get_texture().get_image().save_png(file)
	if err != OK: push_error("Frame dump failed for " + file)
