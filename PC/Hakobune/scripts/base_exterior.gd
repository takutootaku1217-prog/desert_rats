class_name BaseExterior
extends Node2D
const VoyageHull = preload("res://scripts/hull/coach.gd")
const TowArt := preload("res://bridge/recovery_trailer_art.gd")
## 外装の描画。中型は断面と共有の scripts/hull/coach.gd。3層大型試験車は従来の専用処理。
##
## 外装と内装は同じ拠点（MobileBase）を、外から見るか中から見るかの違いだけ。ここは状態を持たず、拠点のデータを読んで描くだけ:
##   窓の色 ← 区画の部屋の種類（Main.room_layout） / 燃料の口 ← 機関室の位置 / 工具かけ・物干し・屋根の布 ← 建てた設備
##   荷物・アンテナ・タンク・装甲 ← 走行距離（ゲームの進み具合）
## 描く順番: 窓のガラス → 車体（窓の穴が透けてガラスが見える）→ 壁の物 → 装甲 → 屋根の上の物 → 斜路。
## 内装の断面図を見ているときは、屋根の上の物（layer "roof"）だけを、断面図の上に重ねて描く（同じ車両の屋根）。
## 車輪・排気の煙・砂ぼこりは、どちらの画面でも MobileBase が描く。
##
## 座標は論理ユニット（data/art_spec.gd）で持ち、画面の大きさ = ユニット × UNIT_PX。絵の細かさ（1ユニットのドット数）には依存しない
## （絵の切り出しだけが、絵ごとの細かさを使う）。絵を高精細にしても、ここは変えなくてよい。

const U := ArtSpec.UNIT_PX

var base                 # MobileBase
var _t := 0.0
## Used only by the read-only quarry armor preview, which shares the exterior renderer.
var preview_armor := ""


func _init() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST


func _process(delta: float) -> void:
	_t += delta
	if is_visible_in_tree() and (base == null or not base.uses_voyage_art() or base.view_exterior or not preview_armor.is_empty()):
		queue_redraw()


## Testable statement of the interior composition contract.  It does not add
## game state; it describes when the cutaway receives the existing roof art.
func moving_roof_attachments_visible_in_interior() -> bool:
	return base != null and not base.view_exterior and base.is_large_three_deck() and LargeVehicleLayout.moving_parts_available()


func _draw() -> void:
	if base == null or base.game == null:
		return
	var outside: bool = base.view_exterior or not preview_armor.is_empty()
	if base.uses_voyage_art():
		if outside:
			VoyageHull.vehicle(self, base, true, preview_armor)
			if preview_armor.is_empty() and VehicleLoadout.towing(base.vehicle_loadout) and TravelLanePresentation.active(base.game):
				TowArt.winch(self,base.tow_road_geometry().outlet,0.57)
		return
	var off: Vector2 = Vector2.ZERO if not preview_armor.is_empty() else base.body_offset()
	var large := str(base.vehicle_loadout.get("chassis", "medium")) != "medium"
	var raster := large and LargeVehicleLayout.raster_assets_available()
	if outside:
		if not raster:
			_draw_glass(off)
			draw_texture_rect(ExteriorDB.body_tex(), Rect2(GameData.HULL_POS + off, ArtSpec.px_size(ArtSpec.HULL)), false)
		if large:
			_draw_large_vehicle_layers(off)
		if not raster:
			_draw_parts(["wall", "armor"], off)
		elif base.game.get_meta("quarry_armor_trial", false):
			# Map the original side/front fittings to the full-size chassis.
			var body := LargeVehicleLayout.MOVING_BODY_RECT if LargeVehicleLayout.moving_parts_available() else (LargeVehicleLayout.PIXEL_HULL_RECT if LargeVehicleLayout.pixel_exterior_available() else LargeVehicleLayout.EXTERIOR_HULL_RECT)
			var part_scale := body.size / ArtSpec.px_size(ArtSpec.HULL)
			draw_set_transform(body.position + off - GameData.HULL_POS * part_scale, 0.0, part_scale)
			_draw_parts(["armor"], Vector2.ZERO)
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	elif raster and large and LargeVehicleLayout.moving_parts_available():
		# The approved cutaway already carries the shell and room frame.  Reuse
		# only the independent roof equipment so interior/exterior remain the
		# same vehicle without repainting the closed body over the rooms.
		_draw_moving_roof_attachments(off, base.vehicle_loadout)
	if not raster:
		_draw_parts(["roof"], off)
	if outside and preview_armor.is_empty() and VehicleLoadout.towing(base.vehicle_loadout) and preload("res://scripts/travel_lane_presentation.gd").active(base.game):
		TowArt.winch(self,base.tow_road_geometry().outlet,0.57)
	if outside:
		draw_texture_rect(GameData.tex(ExteriorDB.RAMP_SHEET), Rect2(ExteriorDB.RAMP_POS, ArtSpec.px_size(ArtSpec.RAMP)), false)   # 斜路は車体に付いているので揺れない


## 論理ユニット座標（車体の絵の左上から）→ ワールド座標
func _world(unit: Vector2, off: Vector2) -> Vector2:
	return GameData.HULL_POS + off + unit * float(U)


## 窓のガラス。車体の絵は窓の部分が透明で、その後ろに、部屋の種類の色を塗る（外から見て、どんな部屋か分かる）。
## 加工室は作業中に明るさが揺れ、機関室の炉の色はゆらめく。運転席の窓は空の映り込み。
func _draw_glass(off: Vector2) -> void:
	var win_tex := ExteriorDB.windows_tex()
	for slot in Rooms.SLOT_ORDER:
		var rtype: String = base.game.room_layout.get(slot, "empty")
		var col: Color = ExteriorDB.glass_color(rtype)
		if rtype == "workshop" and base.processor.is_active():
			col = col.lerp(Color.WHITE, 0.16 + 0.12 * sin(_t * 9.0))
		elif rtype == "engine":
			col = col.lerp(Color("ffd060"), 0.08 + 0.08 * sin(_t * 3.0))
		var r := ExteriorDB.window_rect(slot)
		var rect := Rect2(_world(Vector2(r.position), off), Vector2(r.size) * float(U))
		draw_rect(rect, col)
		draw_texture_rect_region(win_tex, rect, ExteriorDB.window_frame("win" if r.size.y >= 10 else "win_low"))
	var c := ExteriorDB.cab_rect()
	var crect := Rect2(_world(Vector2(c.position), off), Vector2(c.size) * float(U))
	draw_rect(Rect2(crect.position, Vector2(crect.size.x, crect.size.y * 0.5)), ExteriorDB.GLASS_COCKPIT.lightened(0.12))
	draw_rect(Rect2(crect.position + Vector2(0, crect.size.y * 0.5), Vector2(crect.size.x, crect.size.y * 0.5)), ExteriorDB.GLASS_COCKPIT)
	draw_texture_rect_region(win_tex, crect, ExteriorDB.window_frame("cab_side"))


## いま見える外装パーツ（layers の層だけ）を描く。何が見えるかは ExteriorDB.visible_parts（走行距離・建てた設備・部屋の配置）。
func _draw_parts(layers: Array, off: Vector2) -> void:
	var engine_unit := -1.0
	if base.room_slot("engine") != "":
		engine_unit = (base.engine_point().x - GameData.HULL_POS.x) / float(U)
	for e in ExteriorDB.visible_parts(base.game, layers, preview_armor):
		var part: Dictionary = e["part"]
		var at := ExteriorDB.at_of(part, e["slot"], engine_unit)
		draw_texture_rect_region(ExteriorDB.sheet_tex(part["sheet"]),
				Rect2(_world(Vector2(at), off), Vector2(ExteriorDB.frame_units(part)) * float(U)), Rect2(ExteriorDB.frame_of(part)))


func _draw_large_vehicle_layers(off: Vector2) -> void:
	## Large chassis remains composed from independently readable exterior parts.
	## The interior stays authoritative for rooms/workers; this layer only supplies
	## the exterior shell, running gear, garage, and roof weapons.
	var state: Dictionary = base.vehicle_loadout
	if preview_armor == "plate":
		state = state.duplicate()
		state.armor = preview_armor
	if LargeVehicleLayout.raster_assets_available():
		_draw_large_vehicle_rasters(off, state)
		return
	var frame_col := Color("e4dccb") if state.chassis == "large" else Color("c7c2b8")
	var armor_col := Color("30343c") if state.armor == "plate" else (Color("424750") if state.armor == "composite" else Color("252a32"))
	var outline := Color("101217")
	var shadow := Color("1b2028")
	var glow := Color("35d8ff")
	var stripe := Color("c93d35")
	var origin := GameData.HULL_POS + off
	# One shared world-space contract: hull x=-80..912, lower edge y=506,
	# wheel centers y=506, and three actual deck lines y=246/354/462.
	var upper := Rect2(LargeVehicleLayout.HULL_RECT.position + off, LargeVehicleLayout.HULL_RECT.size)
	# stepped roofline and riveted main shell
	var hull := PackedVector2Array([upper.position + Vector2(0, 400), upper.position + Vector2(0, 142), upper.position + Vector2(76, 142), upper.position + Vector2(172, 54), upper.position + Vector2(540, 54), upper.position + Vector2(540, 18), upper.position + Vector2(762, 18), upper.position + Vector2(992, 132), upper.position + Vector2(992, 400)])
	draw_colored_polygon(hull, outline)
	var inner := PackedVector2Array([upper.position + Vector2(8, 392), upper.position + Vector2(8, 148), upper.position + Vector2(84, 148), upper.position + Vector2(180, 62), upper.position + Vector2(532, 62), upper.position + Vector2(532, 26), upper.position + Vector2(756, 26), upper.position + Vector2(984, 138), upper.position + Vector2(984, 392)])
	draw_colored_polygon(inner, frame_col)
	for floor in [0, 1, 2]:
		var deck_y := LargeVehicleLayout.deck_y(3 - floor) + off.y
		var y: float = deck_y - 76
		draw_line(Vector2(upper.position.x + 10, deck_y), Vector2(upper.end.x - 10, deck_y), shadow, 6.0)
		draw_line(Vector2(upper.position.x + 12, deck_y - 4), Vector2(upper.end.x - 12, deck_y - 4), Color("8d98a4"), 1.0)
		for column in 6:
			var panel := Rect2(Vector2(upper.position.x + 36 + column * 150, y + 12), Vector2(106, 50))
			draw_rect(panel.grow(2), outline)
			draw_rect(panel, frame_col if (column + floor) % 2 == 0 else armor_col)
			draw_line(panel.position + Vector2(14, 4), panel.position + Vector2(48, 44), stripe, 7.0)
			# Small, recessed armored slits only: exterior must not read as a lit interior.
			if (floor == 0 and column == 1) or (floor == 1 and column == 4) or (floor == 2 and column == 2):
				var slit := Rect2(panel.position + Vector2(18, 18), Vector2(42, 8))
				draw_rect(slit.grow(2), Color("1c1716"))
				draw_rect(slit, glow.darkened(0.35))
				for bolt_y in [panel.position.y + 5.0, panel.end.y - 5.0]:
					draw_circle(Vector2(panel.position.x + 6, bolt_y), 2.0, Color("edb15d"))
					draw_circle(Vector2(panel.end.x - 6, bolt_y), 2.0, Color("edb15d"))
	# structural ribs, pipes and hanging lower garage frame
	for x in [upper.position.x + 104.0, upper.position.x + 220.0, upper.position.x + 448.0, upper.position.x + 578.0, upper.position.x + 696.0]:
		draw_line(Vector2(x, upper.position.y + 88), Vector2(x, upper.end.y - 12), shadow, 6.0)
		draw_line(Vector2(x + 2, upper.position.y + 92), Vector2(x + 2, upper.end.y - 16), Color("9ba6af"), 1.0)
	var garage := Rect2(upper.position + Vector2(744, 312), Vector2(166, 58))
	draw_rect(garage.grow(4), outline)
	draw_rect(garage, Color("402821"))
	draw_rect(Rect2(garage.position + Vector2(12, 12), Vector2(102, 24)), Color("ab6030"))
	draw_circle(garage.position + Vector2(34, 39), 10, outline)
	draw_circle(garage.position + Vector2(34, 39), 6, Color("8c8574"))
	draw_circle(garage.position + Vector2(96, 39), 10, outline)
	draw_circle(garage.position + Vector2(96, 39), 6, Color("8c8574"))
	draw_line(upper.position + Vector2(32, 312), upper.position + Vector2(32, 390), Color("1b2028"), 10.0)
	draw_line(upper.position + Vector2(32, 312), upper.position + Vector2(118, 222), Color("1b2028"), 10.0)
	if state.armor != "none":
		for floor in 3:
			var left_plate := Rect2(Vector2(upper.position.x - 10, LargeVehicleLayout.deck_y(3 - floor) - 66 + off.y), Vector2(22, 52))
			var right_plate := Rect2(Vector2(upper.end.x - 8, LargeVehicleLayout.deck_y(3 - floor) - 66 + off.y), Vector2(22, 52))
			draw_rect(left_plate, outline)
			draw_rect(left_plate.grow(-3), armor_col)
			draw_rect(right_plate, outline)
			draw_rect(right_plate.grow(-3), armor_col)
	if state.primary != "none":
		var mount := LargeVehicleLayout.ROOF_TURRET_MOUNT + off
		draw_circle(mount + Vector2(28, 18), 27, outline)
		draw_circle(mount + Vector2(28, 18), 21, Color("7c4a2c"))
		var recoil: float = base.vehicle_weapon_recoil("primary")
		draw_rect(Rect2(mount + Vector2(40 - recoil, 11), Vector2(142, 14)), outline)
		draw_rect(Rect2(mount + Vector2(44 - recoil, 14), Vector2(138, 8)), Color("d7a64d"))
		draw_circle(mount + Vector2(20, 17), 5, Color("f6c263"))
	if state.secondary != "none":
		for x in [126.0, 420.0, 716.0]:
			var mount2 := Vector2(upper.position.x + x, upper.position.y + 22)
			draw_circle(mount2 + Vector2(15, 14), 17, outline)
			draw_circle(mount2 + Vector2(15, 14), 12, Color("71432a"))
			draw_rect(Rect2(mount2 + Vector2(22, 4), Vector2(60, 5)), Color("e1af55"))
			draw_rect(Rect2(mount2 + Vector2(22, 13), Vector2(60, 5)), Color("e1af55"))


func _draw_large_vehicle_rasters(off: Vector2, state: Dictionary) -> void:
	if LargeVehicleLayout.moving_parts_available():
		_draw_moving_parts_vehicle(off, state)
		return
	if LargeVehicleLayout.pixel_exterior_available():
		_draw_pixel_vehicle(off, state)
		return
	# Keep the supplied RGBA assets intact. Alignment uses Godot display rects and
	# pivots only; this code does not crop, flatten, or edit their pixels.
	draw_texture_rect(GameData.tex(LargeVehicleLayout.RASTER_HULL), Rect2(LargeVehicleLayout.EXTERIOR_HULL_RECT.position + off, LargeVehicleLayout.EXTERIOR_HULL_RECT.size), false)
	if state.primary != "none":
		# The generated main gun has a right-biased mount and a long left-facing barrel.
		var main_size := LargeVehicleLayout.MAIN_GUN_SIZE
		var main_pivot := LargeVehicleLayout.MAIN_GUN_PIVOT
		var recoil := Vector2(base.vehicle_weapon_recoil("primary"), 0.0)
		var mount := LargeVehicleLayout.ROOF_TURRET_MOUNT + off
		draw_texture_rect(GameData.tex(LargeVehicleLayout.RASTER_MAIN_GUN), Rect2(mount - main_pivot + recoil, main_size), false)
		if base.vehicle_weapon_flash("primary") > 0.0:
			_draw_main_muzzle_flash(mount - main_pivot + LargeVehicleLayout.MAIN_GUN_MUZZLE + recoil, base.vehicle_weapon_flash("primary"))
	if state.secondary != "none":
		var sub_size := LargeVehicleLayout.SUB_TURRET_SIZE
		var sub_pivot := LargeVehicleLayout.SUB_TURRET_PIVOT
		for mount in LargeVehicleLayout.SUB_TURRET_MOUNTS:
			draw_texture_rect(GameData.tex(LargeVehicleLayout.RASTER_SUB_TURRET), Rect2(mount + off - sub_pivot, sub_size), false)


func _draw_main_muzzle_flash(muzzle: Vector2, timer: float) -> void:
	# Source-pixel inspection places the left-facing barrel muzzle at this world
	# position under the existing raster pivot.  A tiny two-tone flash keeps the
	# source art intact and is visible only for a resolved primary shot.
	var k := clampf(timer / 0.18, 0.0, 1.0)
	var outer := PackedVector2Array([
		muzzle + Vector2(-30.0 - 10.0 * k, 0),
		muzzle + Vector2(-6.0, -12.0),
		muzzle + Vector2(8.0, 0),
		muzzle + Vector2(-6.0, 12.0),
	])
	draw_colored_polygon(outer, Color(1.0, 0.46, 0.10, 0.82 * k))
	draw_circle(muzzle + Vector2(-8, 0), 7.0, Color(1.0, 0.92, 0.62, k))


func _draw_pixel_vehicle(off: Vector2, state: Dictionary) -> void:
	draw_texture_rect_region(GameData.tex(LargeVehicleLayout.PIXEL_HULL), Rect2(LargeVehicleLayout.PIXEL_HULL_RECT.position + off, LargeVehicleLayout.PIXEL_HULL_RECT.size), LargeVehicleLayout.PIXEL_HULL_REGION)
	# Swappable, compact guns use the adopted palette. Damage/ammo are unchanged.
	for slot in ["primary", "secondary"]:
		if str(state.get(slot, "none")) == "none":
			continue
		var scale_ := 1.0 if slot == "primary" else 0.535
		var mount: Vector2 = LargeVehicleLayout.PIXEL_GUN_MOUNT if slot == "primary" else LargeVehicleLayout.PIXEL_SECONDARY_MOUNT
		var recoil := Vector2(-base.vehicle_weapon_recoil(slot) * 0.25, 0)
		var size_: Vector2 = LargeVehicleLayout.PIXEL_GUN_SIZE * scale_
		var at: Vector2 = mount + off - LargeVehicleLayout.PIXEL_GUN_PIVOT * scale_ + recoil
		draw_texture_rect_region(GameData.tex(LargeVehicleLayout.PIXEL_GUN), Rect2(at, size_), LargeVehicleLayout.PIXEL_GUN_REGION)
		var flash: float = base.vehicle_weapon_flash(slot)
		if flash > 0.0:
			var muzzle := at + Vector2(size_.x - 1.0, 17.0 * scale_)
			var k := clampf(flash / (0.18 if slot == "primary" else 0.10), 0.0, 1.0)
			draw_colored_polygon(PackedVector2Array([muzzle + Vector2(20.0 * k, 0), muzzle + Vector2(3, -5), muzzle + Vector2(-1, 0), muzzle + Vector2(3, 5)]), Color(1.0, 0.65, 0.2, k))


func _draw_moving_parts_vehicle(off: Vector2, state: Dictionary) -> void:
	# Keep each supplied RGBA source intact.  Regions, pivots, and mounts are the
	# manifest contract; animation only changes draw transforms.
	draw_texture_rect_region(GameData.tex(LargeVehicleLayout.MOVING_BODY), Rect2(LargeVehicleLayout.MOVING_BODY_RECT.position + off, LargeVehicleLayout.MOVING_BODY_RECT.size), LargeVehicleLayout.MOVING_BODY_REGION)

	# There is no garage interaction in the game state.  Preserve the supplied
	# closed shutter as a visual sample instead of inventing an operation.
	draw_texture_rect_region(GameData.tex(LargeVehicleLayout.MOVING_SHUTTER), Rect2(LargeVehicleLayout.MOVING_SHUTTER_RECT.position + off, LargeVehicleLayout.MOVING_SHUTTER_RECT.size), LargeVehicleLayout.MOVING_SHUTTER_REGION)
	_draw_moving_roof_attachments(off, state)


## Draw only the movable roof silhouette shared by exterior and cutaway modes.
## The underlying body is intentionally omitted in interior mode.
func _draw_moving_roof_attachments(off: Vector2, state: Dictionary) -> void:

	# Crane is one whole sprite; no joint-by-joint motion is implied by the asset.
	var crane_rect := Rect2(-LargeVehicleLayout.MOVING_CRANE_PIVOT + LargeVehicleLayout.MOVING_CRANE_MOUNT + off, LargeVehicleLayout.MOVING_CRANE_SIZE)
	draw_texture_rect_region(GameData.tex(LargeVehicleLayout.MOVING_CRANE), crane_rect, LargeVehicleLayout.MOVING_CRANE_REGION)

	# The fixed body keeps the pole.  Wave only the fabric strips as in the
	# supplied sample, anchoring its right edge at the pole.
	var flag_tex := GameData.tex(LargeVehicleLayout.MOVING_FLAG)
	for i in 24:
		var u := float(i) / 24.0
		var source := LargeVehicleLayout.MOVING_FLAG_REGION
		var strip := Rect2(source.position + Vector2(source.size.x * u, 0), Vector2(source.size.x / 24.0, source.size.y))
		var wave := sin(_t * 5.0 + u * 7.0) * 2.2 * (1.0 - u)
		var rect := Rect2(Vector2(LargeVehicleLayout.MOVING_FLAG_RECT.position.x + LargeVehicleLayout.MOVING_FLAG_RECT.size.x * u, LargeVehicleLayout.MOVING_FLAG_RECT.position.y + wave) + off, Vector2(LargeVehicleLayout.MOVING_FLAG_RECT.size.x / 24.0 + 0.08, LargeVehicleLayout.MOVING_FLAG_RECT.size.y))
		draw_texture_rect_region(flag_tex, rect, strip)

	# Existing weapon fire drives whole-sprite recoil.  No new aiming or combat
	# behavior is introduced because the game has no independent turret aim state.
	for slot in ["primary", "secondary"]:
		if str(state.get(slot, "none")) == "none":
			continue
		var scale_ := 1.0 if slot == "primary" else 0.535
		var mount: Vector2 = LargeVehicleLayout.MOVING_GUN_MOUNT if slot == "primary" else LargeVehicleLayout.MOVING_SECONDARY_MOUNT
		var recoil := Vector2(-base.vehicle_weapon_recoil(slot) * 0.25, 0)
		var size_: Vector2 = LargeVehicleLayout.MOVING_GUN_SIZE * scale_
		var at: Vector2 = mount + off - LargeVehicleLayout.MOVING_GUN_PIVOT * scale_ + recoil
		draw_texture_rect_region(GameData.tex(LargeVehicleLayout.MOVING_GUN), Rect2(at, size_), LargeVehicleLayout.MOVING_GUN_REGION)
		var flash: float = base.vehicle_weapon_flash(slot)
		if flash > 0.0:
			var muzzle := at + Vector2(size_.x - 1.0, 17.0 * scale_)
			var k := clampf(flash / (0.18 if slot == "primary" else 0.10), 0.0, 1.0)
			draw_colored_polygon(PackedVector2Array([muzzle + Vector2(20.0 * k, 0), muzzle + Vector2(3, -5), muzzle + Vector2(-1, 0), muzzle + Vector2(3, 5)]), Color(1.0, 0.65, 0.2, k))
