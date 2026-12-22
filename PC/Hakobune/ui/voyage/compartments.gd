extends Control
## 部屋変更用の断面図。舟内の移動用の座標を変えず、
## 断面の描画とクリック判定だけを同じ変換で縮小する。
signal picked(slot: String)

const Coach = preload("res://scripts/hull/coach.gd")
const Art = preload("res://data/facility_art_presentation.gd")
const Brass = preload("res://ui/voyage/brass.gd")
const L = preload("res://data/large_vehicle_layout.gd")
const LARGE_ORDER := ["u3","u1","u2","l2","l1","l3"]

var game
var selected := ""
var _hover := ""
var _drawn_slot := ""
var _kind := ""
var _fortress := false
var _large := false
var _zoom := 1.0
var _origin := Vector2.ZERO


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	clip_contents = true
	mouse_exited.connect(_leave)


func _leave() -> void:
	if _hover != "":
		_hover = ""
		queue_redraw()


func show_layout(g, slot: String) -> void:
	game = g
	selected = slot
	_large = g.base.is_large_three_deck()
	_fortress = _large and L.moving_interior_available() and L.raster_assets_available()
	var area := Coach.FOOTPRINT
	if _large:
		area = Rect2(8, 86, 880, 478) if _fortress else L.HULL_RECT
	_zoom = minf(size.x / area.size.x, size.y / area.size.y)
	_origin = (size * 0.5 - area.get_center() * _zoom).round()
	queue_redraw()


func show_candidate(g, slot: String, kind: String) -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_kind = kind
	show_layout(g, slot)
	_drawn_slot = slot
	# 倉庫・機関室は1階専用で、2階用の絵はない。
	# 2階を選んでも用途を確認できるよう、見本だけ同じ列の1階を使う。
	if _large and not Rooms.can_place(kind, slot):
		_drawn_slot = order()[order().find(slot) % 3 + 3]


func order() -> Array:
	return LARGE_ORDER if _fortress else Rooms.SLOT_ORDER


func slot_rect(slot: String) -> Rect2:
	var r := L.moving_interior_slot_rect(slot) if _fortress else Rooms.overlay_rect(slot)
	return Rect2((_origin + r.position * _zoom).round(), (r.size * _zoom).round())


func _at(p: Vector2) -> String:
	for slot in order():
		if slot_rect(slot).has_point(p):
			return slot
	return ""


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		var s := _at(event.position)
		if s != _hover:
			_hover = s
			mouse_default_cursor_shape = CURSOR_POINTING_HAND if s != "" else CURSOR_ARROW
			queue_redraw()
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		var s := _at(event.position)
		if s != "":
			picked.emit(s)
			accept_event()


func _draw() -> void:
	if game == null:
		return
	if _drawn_slot != "":
		_sample()
		return
	draw_set_transform(_origin, 0.0, Vector2.ONE * _zoom)
	if _large:
		_draw_large()
	else:
		Coach.vehicle(self, game.base, false, "current")
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	if _hover != "" and _hover != selected:
		draw_rect(slot_rect(_hover), Color(1.0,1.0,1.0,0.18))
		draw_rect(slot_rect(_hover), Brass.IVORY, false, 2.0)
	var focus := slot_rect(selected)
	draw_rect(focus.grow(1), Color("0b1925"), false, 6)
	draw_rect(focus.grow(1), Color("ffda72"), false, 3)
	var p := Vector2(focus.get_center().x, focus.position.y + 4)
	draw_colored_polygon(PackedVector2Array([p+Vector2(0,3), p+Vector2(-14,-13), p+Vector2(14,-13)]), Brass.DARK)
	draw_colored_polygon(PackedVector2Array([p, p+Vector2(-10,-11), p+Vector2(10,-11)]), Color("ffda72"))


## 既存の大型車では下段の前後が通常車と逆。外装表示中も同じ内装図を使う。
func _draw_large() -> void:
	if _fortress:
		if L.moving_parts_available():
			var r := Vector2.ONE * L.MOVING_WHEEL_RADIUS
			for center in L.MOVING_WHEEL_CENTERS:
				draw_texture_rect_region(GameData.tex(L.MOVING_WHEEL), Rect2(center-r,2*r), L.MOVING_WHEEL_REGION)
		draw_texture_rect_region(GameData.tex(L.MOVING_INTERIOR), L.MOVING_INTERIOR_RECT, L.MOVING_INTERIOR_REGION)
	elif L.raster_assets_available():
		draw_texture_rect(GameData.tex(L.RASTER_INTERIOR), L.HULL_RECT, false)
	for slot in order():
		var kind: String = game.room_layout.get(slot, "empty")
		if _fortress:
			_large_room(slot, kind)
		else:
			draw_texture_rect(GameData.tex(Rooms.overlay_path(slot,kind)), Rooms.overlay_rect(slot), false)


func _large_room(slot: String, kind: String) -> void:
	var info := Art.presentation_for(slot, kind)
	if info.is_empty():
		if kind != Rooms.DEFAULT_LAYOUT[slot]:
			var r := L.moving_interior_slot_fit_rect(slot, Rooms.overlay_rect(slot))
			draw_texture_rect(GameData.tex(Rooms.overlay_path(slot,kind)), r, false)
		return
	draw_texture_rect_region(GameData.tex(Art.BACKWALL_PATH), info.background_rect, info.background_source)
	var floor_strip: Rect2 = info.floor_strip
	draw_texture_rect_region(GameData.tex(L.MOVING_INTERIOR), floor_strip,
			L.moving_interior_source_region_for_display(floor_strip))
	if info.furniture_source.has_area():
		draw_texture_rect_region(GameData.tex(Art.furniture_path_for(kind)), info.furniture_rect, info.furniture_source)


func _sample() -> void:
	var r := Rect2(Vector2.ZERO, size)
	# 候補だけを切り出す。選択段階では舟の配置・作業・在庫には触れない。
	if _fortress:
		var bay := L.moving_interior_slot_rect(_drawn_slot)
		var k := minf(size.x / bay.size.x, size.y / bay.size.y)
		draw_set_transform((size * 0.5 - bay.get_center() * k).round(), 0, Vector2.ONE * k)
		draw_texture_rect_region(GameData.tex(L.MOVING_INTERIOR), bay, L.moving_interior_source_region_for_display(bay))
		_large_room(_drawn_slot, _kind)
		return
	if _large:
		draw_texture_rect(GameData.tex(Rooms.overlay_path(_drawn_slot,_kind)), r, false)
		return
	if _kind in ["mess", "workshop"]:
		Coach.Galley.draw_room(self, game.base, "", _kind, r, 0.0)
		return
	Coach.sprite(self, "wall_" + _kind, r, Coach.BAY_SIZE)
	match _kind:
		"infirmary":
			Coach.part(self, "cot", Vector2(69,62))
		"bedroom":
			var places := FacilityDB.spots_in("bed", _drawn_slot)
			for i in game.base.built.get("bed", []):
				if i < places.size():
					var x: float = (places[i].x - Rooms.overlay_rect(_drawn_slot).position.x) * size.x / Rooms.overlay_rect(_drawn_slot).size.x
					Coach.part(self, "bunk", Vector2(roundf(x)-30, 70))
		"storage":
			Coach._stores(self, game.base, r)
		"engine":
			if game.base.room_slot("engine") != "":
				Coach._boiler(self, game.base, r, 0.0, null)
