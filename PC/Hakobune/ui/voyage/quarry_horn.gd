extends Enemy
## Quarry presentation only. The encounter owns movement, targeting, damage,
## death and loot. The adapter sets the position and HP before calling sync.
const HORN := preload("res://assets/hull/quarry_horn.png")
const CELL := Vector2(172,112)
const SOLE := Vector2(100,112)
const BREATH := [0,0,1,1,2,2,3,3,3,4,4,4,5,5,6,7,7,7]
var _last_health := -1.0
var _last_position := Vector2.ZERO
var _walking := 0.0
var _direction := 0.0
var _right := false
var _moving_until := -1.0
var _recoil_at := -1.0
var _strike_at := -1.0
var _last_attack := 1.0
var _last_target := ""
var _column := 0
var _action := 0
var _lit := false

func sync_horn(record: Dictionary, elapsed: float) -> void:
	var who := str(record.get("target",""))
	var remaining := float(record.get("attack_left",1.0))
	if _last_health >= 0.0:
		# A continuous damage rate should not restart a flinch every frame.
		if hp < _last_health and elapsed - _recoil_at >= .66:
			_recoil_at = elapsed
		# A non-hostile quarry animal never resets the attack clock. No
		# warning or charge may be invented merely because a hunter is near.
		if not who.is_empty() and who == _last_target and remaining > _last_attack:
			_strike_at = elapsed
		var displacement := position - _last_position
		if displacement.length_squared() > 0.01:
			_walking += displacement.length()
			_moving_until = elapsed + .08
			_direction = clampf(_direction + displacement.x,-2.0,2.0)
			if absf(_direction) >= 2.0:
				_right = _direction > 0.0
	_last_health = hp
	_last_position = position
	_last_target = who
	_last_attack = remaining
	_lit = elapsed - _recoil_at < .085
	if elapsed - _recoil_at < .46:
		_action = 3
		_column = clampi(floori((elapsed-_recoil_at)*8.0/.46),0,7)
	elif elapsed - _strike_at < .29:
		_action = 2
		_column = clampi(4+floori((elapsed-_strike_at)*4.0/.29),4,7)
	elif not who.is_empty() and remaining > 0.0 and remaining <= .32 and elapsed > _moving_until:
		_action = 2
		_column = clampi(floori((.32-remaining)*4.0/.32),0,3)
	elif elapsed < _moving_until:
		_action = 1
		_column = floori(_walking/2.5)%8
	else:
		_action = 0
		_column = BREATH[floori(elapsed*7.0)%BREATH.size()]

func _draw_herbivore() -> void:
	# Mirror about the centre of the inherited target rectangle, not the
	# canvas origin. The click area stays identical in either direction.
	draw_set_transform(Vector2(-28,0) if _right else Vector2.ZERO,0,Vector2(-1,1) if _right else Vector2.ONE)
	draw_colored_polygon(_ellipse(Vector2(-2,-3),71,9),Color("37172452"))
	draw_colored_polygon(_ellipse(Vector2(-5,-3),54,5),Color("30101e43"))
	var src := Rect2(Vector2(_column,_action)*CELL,CELL)
	draw_texture_rect_region(HORN,Rect2(-SOLE,CELL),src,Color(1.45,1.28,1.08) if _lit else Color.WHITE)
	draw_set_transform(Vector2.ZERO)
	if hp < max_hp:
		draw_rect(Rect2(-28,-126,56,5),Color("1e1428d0"))
		draw_rect(Rect2(-28,-126,56*clampf(hp/max_hp,0.0,1.0),5),Color("7be07b"))
	# The field HUD supplies the name and nature when hunting or defending.
