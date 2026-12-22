extends RefCounted
## Display math only. Frame 14 is reserved for the session's successful harvest.
const BODY := preload("res://scenes/quarry_8dir/art/yellow-mining-8dir.png")
const FX := preload("res://scenes/quarry_8dir/art/yellow-mining-8dir-fx.png")
const NIKO_BODY := preload("res://scenes/quarry_8dir/art/niko-mining-atlas.png")
const NIKO_FX := preload("res://scenes/quarry_8dir/art/niko-impact-atlas.png")
const WALK := preload("res://scenes/quarry_8dir/art/crew-locomotion-atlas.png")
const CARRY := preload("res://scenes/quarry_8dir/art/crew-carry-atlas.png")
const YELLOW := 0
const NIKO := 1
const ANCHOR := Vector2(64, 100)
const SCALE := 0.80
const IMPACT := 14
const FPS := 24.0
const HEADINGS := ["south", "southeast", "east", "northeast", "north", "northwest", "west", "southwest"]
const POSES := [0,0,0,0,1,1,1,2,2,2,2,2,2,3,4,4,4,5,5,6,6,7,7,7]

static func heading(to_face: Vector2, fallback := 2) -> int:
	if to_face.length_squared() < 1.0:
		return clampi(fallback, 0, 7)
	return posmod(roundi((PI / 2.0 - to_face.angle()) / (PI / 4.0)), 8)

static func windup(remaining: float) -> int:
	# The countdown is owned by the session. Slow jobs hold the ready stance.
	return clampi(IMPACT - ceili(maxf(0.0, remaining) * FPS), 0, IMPACT - 1)

static func strike_frame(age: float) -> int:
	var frame := IMPACT + floori(maxf(0.0, age) * FPS + 0.000001)
	return -1 if frame >= POSES.size() else frame

static func body_region(direction: int, frame: int) -> Rect2:
	return Rect2(POSES[frame] * 160, direction * 128, 160, 128)

static func fx_region(direction: int, frame: int) -> Rect2:
	return Rect2((frame % 6) * 160, (direction * 4 + floori(float(frame) / 6.0)) * 144, 160, 144)

## This pilot casts the existing starting crew slots. Art never reassigns roles.
static func appearance(actor_id: String, enabled: bool) -> int:
	if not enabled:
		return -1
	match actor_id:
		"worker:0": return YELLOW
		"worker:1": return NIKO
		_: return -1

static func mining_body(variant: int) -> Texture2D:
	return NIKO_BODY if variant == NIKO else BODY

static func mining_fx(variant: int) -> Texture2D:
	return NIKO_FX if variant == NIKO else FX

static func visual_scale(variant: int) -> float:
	return 0.72 if variant == NIKO else SCALE

static func locomotion_region(variant: int, direction: int, frame: int) -> Rect2:
	return Rect2(frame * 160, (variant * 8 + direction) * 128, 160, 128)
