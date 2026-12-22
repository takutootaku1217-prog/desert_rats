extends RefCounted
## 横視点の作画だけを扱う。セーブ上の名前や所属、移動先、作業・生産の時刻は変えない。
## 座標は呼出元の描画座標、height は立位時の身長、t は進行中の秒数。
const Freight = preload("res://scripts/crew_side/freight.gd")
const DIR := "res://assets/crew_side/"
const CELL := Vector2(64, 48)
const ANCHOR := Vector2(32, 44)
const STATURE := 40.0
const INK := Color("201b29")
const LOOKS := {
	"grey": [Color("ffa169"), Color("164e53"), Color("2c7474")],
	"tan": [Color("ae6444"), Color("376190"), Color("689dd1")],
	"pink": [Color("f6c7a6"), Color("c39d87"), Color("fff6d9")],
}
const ROWS := [
	"idle","blink","look","walk","run","carry","hold","lift","lower","climb",
	"work","cook","eat_back","sit_back","eat","sleep","down","tired","hurt","hungry",
	"cheer","surprise","wave","stretch","repair","valve","pick","turn","wipe","rest",
	"attack","refuel","calm","carry_climb","sit","rise","proud",
]
const MOMENTS := ["settle","habit","window","yawn","salute","brace","roll","alert","savour","wake_step"]
const TRAY := ["carry","hold","lift","lower","carry_climb","proud"]
const COLUMNS := ["grey","tan","pink"]
# 0 = empty, 1 = a bundle, 2 / 3 = one / two bowls on a tray.
const TRANSIT := ["rung_0","rung_1","rung_2","rung_3","pass_0","pass_1","pass_2","pass_3","heave_1","heave_2","heave_3","raise_1","raise_2","raise_3"]
static var portraits := {}

static func _id(worker) -> String:
	return worker.palette if LOOKS.has(worker.palette) else "grey"

static func skin(worker) -> Color:
	return LOOKS[_id(worker)][0]

static func portrait(worker, mood := -1) -> Texture2D:
	var who := _id(worker)
	var index := clampi(mood + 1, 0, 5)
	var key := who + str(index)
	if not portraits.has(key):
		var tile := AtlasTexture.new()
		tile.atlas = GameData.tex(DIR + who + "_faces.png")
		tile.region = Rect2(index * 28, 0, 28, 28)
		tile.filter_clip = true
		portraits[key] = tile
	return portraits[key]


static func _arm(c: CanvasItem, start: Vector2, end: Vector2, px: float, palette: Array, side: int) -> void:
	# Two-segment sleeves bend toward the waist. Hands stay at the grip supplied by the tool.
	var d := end - start
	var radius := sqrt(maxf(0.0, 34.0 * px * px - d.length_squared() * 0.25))
	var bend := d.normalized().orthogonal()
	# Keep a raised elbow on the outside of the hood/goggles. When the hands
	# come closer to the body the elbow should drop, not swing over the eyes.
	var outside := Vector2(-side * (0.9 if d.y < -px else 0.17), 1.0)
	if bend.dot(outside) < 0.0:
		bend = -bend
	# When a grip crosses a shoulder, the perpendicular flips. Let the sleeve
	# settle towards the waist through the short part of the stroke instead.
	var relaxed := start + Vector2(-side * 1.5, 4.2) * px
	var reach := smoothstep(px * 1.5, px * 4.5, d.length())
	var elbow := relaxed.lerp((start + end) * 0.5 + bend * radius, reach).round()
	# Capped segments avoid the long, pointed miter of a tightly folded sleeve.
	c.draw_line(start, elbow, INK, px * 5.5)
	c.draw_line(elbow, end, INK, px * 5.5)
	c.draw_circle(elbow, px * 2.75, INK)
	c.draw_line(start, elbow, palette[1], px * 3.8)
	c.draw_line(elbow, end, palette[1], px * 3.8)
	c.draw_circle(elbow, px * 1.90, palette[1])
	c.draw_line(start, elbow, palette[2], px * 1.8)
	c.draw_rect(Rect2(end - Vector2.ONE * px * 2.6, Vector2.ONE * px * 5.2), INK)
	c.draw_rect(Rect2(end - Vector2.ONE * px * 1.7, Vector2.ONE * px * 3.4), palette[0])


# Each worker has their own pace. Rows: calm, bright, uneasy, personal beat,
# then calm and bright glances. Head turns leave the boots on the deck.
const BREATH_SECONDS := [3.05,2.68,3.46]
static func at_ease(c: CanvasItem, worker, feet: Vector2, height: float, facing: int, beat: float) -> void:
	var who := COLUMNS.find(_id(worker))
	var row := 0
	var breaths: float = worker._t / float(BREATH_SECONDS[who]) + who * 0.31
	var cycle := fposmod(breaths,1.0)
	if beat >= 0.0:
		row = 3
		cycle = beat
	elif worker.mental >= CrewStatusDB.Mental.ANXIOUS:
		row = 2
	elif worker.mental == CrewStatusDB.Mental.GOOD:
		row = 1
	if row <= 1 and posmod(floori(breaths) + who,3) == 1: row += 4
	var frame := clampi(floori(cycle * 12.0),0,11)
	var px := height / STATURE
	var dst := Rect2((feet - ANCHOR * px).round(), CELL * px)
	if facing < 0: dst.size.x *= -1
	c.draw_texture_rect_region(GameData.tex(DIR + "pause.png"), dst, Rect2(Vector2(frame, who*6+row)*CELL,CELL))


static func at_bunk(c: CanvasItem, worker, feet: Vector2, height: float, waking: bool, frame: int) -> void:
	# The pillow always stays at the left of the bunk, regardless of facing.
	var row := 2 * COLUMNS.find(_id(worker)) + int(waking)
	var px := height / STATURE
	var dst := Rect2((feet - ANCHOR * px).round(), CELL * px)
	c.draw_texture_rect_region(GameData.tex(DIR + "rest.png"), dst, Rect2(Vector2(frame,row) * CELL,CELL))


static func step_aside(c: CanvasItem, worker, feet: Vector2, height: float, from_side: int, frame: int) -> void:
	var row := COLUMNS.find(_id(worker))
	var px := height / STATURE
	var dst := Rect2((feet - ANCHOR * px).round(), CELL * px)
	if from_side < 0: dst.size.x *= -1
	c.draw_texture_rect_region(GameData.tex(DIR + "aisle.png"), dst, Rect2(Vector2(frame,row) * CELL,CELL))


static func transit(c: CanvasItem, worker, feet: Vector2, height: float, facing: int, mode: String, frame: int, cargo: int, freight := -1) -> void:
	var pose := TRANSIT.find(mode + "_" + str(cargo))
	assert(pose >= 0)
	var row := COLUMNS.find(_id(worker)) * TRANSIT.size() + pose
	var px := height / STATURE
	var dst := Rect2((feet - ANCHOR * px).round(), CELL * px)
	if facing < 0: dst.size.x *= -1
	c.draw_texture_rect_region(GameData.tex(DIR + "transit.png"), dst, Rect2(Vector2(frame,row) * CELL,CELL))
	if cargo == 1 and freight >= 0: Freight.draw(c,dst,mode,frame,freight)


static func draw(c: CanvasItem, worker, feet: Vector2, height: float, facing: int, action: String, t: float, near_hand := Vector2.INF, far_hand := Vector2.INF, servings := 0, body_only: bool = false, freight := -1) -> void:
	var who := _id(worker)
	var px := height / STATURE
	var mirrored := facing < 0
	var sign_x := -1 if mirrored else 1
	var mode := action
	var speed := 4.0
	match action:
		"walk","carry","climb","carry_climb","wave","eat","sleep","tired": speed = 8.0
		"run","pick","attack","repair","valve","refuel","wipe": speed = 12.0
		"work","cook","eat_back": speed = 6.0
		"proud","lift","lower","surprise","turn","cheer","sit","rise","stretch","calm": speed = 14.0
		"idle":
			var phase := fposmod(t, 7.25)
			if phase > 6.15:
				# Start each glance at frame zero, regardless of the breathing clock.
				mode = "look"
				t = (phase - 6.15) * 1.81
			elif phase > 2.5 and phase < 2.68: mode = "blink"
	var row := maxi(0, ROWS.find(mode))
	var frame := posmod(floori(t * speed), 8)
	if mode in ["proud","lift","lower","surprise","turn","cheer","sit","rise","stretch","calm"]:
		frame = clampi(floori(t * speed), 0, 7)
	# The galley can put the counter between torso and hands.
	var custom := body_only or near_hand.is_finite() or far_hand.is_finite()
	if custom:
		row = ROWS.size() + maxi(0, ["work","cook","eat_back","sit_back"].find(mode))
	var sheet := who + ".png"
	if not custom and servings > 0 and TRAY.has(mode):
		# Separate posture rows for a single bowl and for two portions on one tray.
		row = (2 * COLUMNS.find(who) + mini(servings, 2) - 1) * TRAY.size() + TRAY.find(mode)
		sheet = "trays.png"
	elif not custom and MOMENTS.has(mode):
		# A moment uses a normalized turn. Walking variants share the gait frame.
		row = COLUMNS.find(who) * MOMENTS.size() + MOMENTS.find(mode)
		frame = clampi(floori(t * 8.0), 0, 7)
		sheet = "moments.png"
	var src := Rect2(Vector2(frame, row) * CELL, CELL)
	var dst := Rect2((feet - ANCHOR * px).round(), CELL * px)
	if mirrored: dst.size.x *= -1
	var coat: Array = LOOKS[who]
	var seated := mode in ["eat_back","sit_back"]
	var shoulders := feet + Vector2(0, -16 if seated else -19) * px
	var breadth := 6.0 if mode == "cook" or seated else 3.0
	if custom and not body_only and far_hand.is_finite() and mode != "cook":
		_arm(c, shoulders + Vector2(sign_x * breadth, 0) * px, far_hand, px, coat, sign_x)
	c.draw_texture_rect_region(GameData.tex(DIR + sheet), dst, src)
	if freight >= 0 and servings == 0 and not custom: Freight.draw(c,dst,mode,frame,freight)
	if custom and not body_only and far_hand.is_finite() and mode == "cook":
		# Both forearms project in front of an apron at the chopping board.
		_arm(c, shoulders + Vector2(sign_x * breadth, 0) * px, far_hand, px, coat, -sign_x)
	if custom and not body_only and near_hand.is_finite():
		_arm(c, shoulders - Vector2(sign_x * breadth, 0) * px, near_hand, px, coat, sign_x)
