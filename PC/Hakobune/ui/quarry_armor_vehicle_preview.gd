extends Control
## Fixed-camera exterior view. Only this renderer gets the hypothetical armor slot.
var game
var after := true
var shell := BaseExterior.new()
var _stamp := -1
var _refresh := 0.0

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	clip_contents = true
	shell.name = "VehicleExterior"
	add_child(shell)
	resized.connect(queue_redraw)
	visibility_changed.connect(_update_visibility)
	_update_visibility()
	set_after(after)

# Coach.vehicle freezes the odometer, flags and wheels when preview_armor is
# set. Rebuild its canvas commands only when an exterior input changes.
# The legacy large vehicle still owns animated roof and glass passes.
func _update_visibility() -> void:
	set_process(is_visible_in_tree())
	if is_visible_in_tree():
		_refresh = 0.0
		queue_redraw()

func _process(delta: float) -> void:
	_refresh -= delta
	if _refresh > 0 or not is_instance_valid(game) or not is_instance_valid(game.base): return
	_refresh = 0.25
	var base = game.base
	var distance: float = game.director.distance if game.director != null else 0.0
	var stamp := hash([base.get_instance_id(), base.vehicle_loadout.armor, base.vehicle_loadout.chassis,
		game.room_layout, base.built, base.has_fuel(), base.processor != null and base.processor.is_active(),
		distance >= ExteriorDB.STAGE_SMALL, distance >= ExteriorDB.STAGE_RACK, distance >= ExteriorDB.STAGE_MID,
		distance >= ExteriorDB.STAGE_TANK, distance >= ExteriorDB.STAGE_LATE])
	if _stamp != stamp:
		_stamp = stamp
		queue_redraw()

func set_after(value: bool) -> void:
	after = value
	shell.preview_armor = "plate" if after else "current"
	shell.queue_redraw()
	queue_redraw()

func _draw() -> void:
	if not is_instance_valid(game) or not is_instance_valid(game.base): return
	shell.base = game.base
	shell.set_process(not game.base.uses_voyage_art())
	var large: bool = game.base.is_large_three_deck() and LargeVehicleLayout.raster_assets_available()
	# Include roof fittings, wheels and the ramp, in the same world coordinates
	# as BaseExterior. The medium chassis matches the quarry's starting vehicle.
	var area := Rect2(-88, -12, 1096, 584) if large else Rect2(-180,104,1112,462)
	var factor := minf(size.x / area.size.x, size.y / area.size.y)
	if factor <= 0.0: return
	var origin := (size - area.size * factor) * 0.5 - area.position * factor
	shell.position = origin
	shell.scale = Vector2.ONE * factor
	shell.queue_redraw()
	draw_set_transform(origin, 0, Vector2.ONE * factor)
	if large:
		_draw_large_wheels()
	draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)

func _draw_large_wheels() -> void:
	var path := LargeVehicleLayout.RASTER_WHEEL
	var radius := LargeVehicleLayout.WHEEL_RADIUS
	var centers := LargeVehicleLayout.WHEEL_CENTERS
	var frame := Rect2()
	if LargeVehicleLayout.moving_parts_available():
		path = LargeVehicleLayout.MOVING_WHEEL
		radius = LargeVehicleLayout.MOVING_WHEEL_RADIUS
		centers = LargeVehicleLayout.MOVING_WHEEL_CENTERS
		frame = LargeVehicleLayout.MOVING_WHEEL_REGION
	elif LargeVehicleLayout.pixel_exterior_available():
		path = LargeVehicleLayout.PIXEL_WHEEL
		radius = LargeVehicleLayout.PIXEL_WHEEL_RADIUS
		centers = LargeVehicleLayout.PIXEL_WHEEL_CENTERS
		frame = LargeVehicleLayout.PIXEL_WHEEL_REGION
	var texture := GameData.tex(path)
	if not frame.has_area(): frame = Rect2(Vector2.ZERO, texture.get_size())
	var dims := Vector2.ONE * radius * 2
	for center: Vector2 in centers:
		draw_texture_rect_region(texture, Rect2(center - dims * 0.5, dims), frame)
