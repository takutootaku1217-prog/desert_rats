extends RefCounted
## Read-only visual state. No RNG consumption, clocks, jobs or cargo in the save.
var clock := 0.0
var rolling := 0.0
var _odometer := 0.0
var tach := 0.0
var joins := 0.0
var plumes := 0.0
var exhaust := 0.0
var lift := 0.0
var stop := 1.0
var velocity := 0.0
var idle_flag := 0.0
var active := false
var throttle := 0.0
var grains: Array[Dictionary] = []
var serial := 0
var stack := 0
var track := 0

## Reconstruct visible phases from the route and the clock already stored by
## the game. Reversing through the same country still moves the road left.
## Suspension transients and old smoke should not leak across saved journeys.
func resume_motion(odometer: float, seconds: float, speed: float, outside: bool) -> void:
	clock = seconds
	_odometer = maxf(odometer, 0.0)
	rolling = _odometer * 3.0
	velocity = clampf(speed / 60.0, 0.0, 1.7)
	active = speed >= 0.05
	stop = 1.0
	throttle = 0.0
	# This is the running phase of a powered engine. Old saves do not record
	# how long it has been out of fuel. It remains still until refuelled.
	tach = clock * 4.6 + rolling / 18.0
	plumes = 0.0
	exhaust = 0.0
	grains.clear()
	serial = 0
	stack = 0
	track = 0
	_align(outside)

func update(delta: float, speed: float, power: bool, outside: bool) -> void:
	# Vista's ground plane is three screen-world pixels per route unit. Brake
	# lag is visual only. The contact patch itself never slides to a stop.
	clock += delta
	# Accumulate route units before multiplying, like WorldScroll. This
	# avoids a sub-frame mismatch on exact link boundaries after reloading.
	var distance := maxf(speed, 0.0) * delta
	_odometer += distance
	rolling = 3.0 * _odometer
	var target := clampf(speed / 60.0, 0.0, 1.7)
	var brake := speed < 0.05 and active
	if brake: stop = 0.0
	stop = minf(stop + delta, 1.0)
	active = speed >= 0.05
	velocity = move_toward(velocity, target, delta * (4.2 if active else 2.6))
	throttle = lerpf(throttle, maxf(target - velocity, 0.0), 1.0 - exp(-5 * delta))
	if power:
		tach += delta * 4.6 + distance / 6.0
	_align(outside)
	for i in range(grains.size() - 1, -1, -1):
		var grain: Dictionary = grains[i]
		grain.elapsed += delta
		grain.at += grain.drift * delta
		if grain.elapsed >= grain.life:
			grains.remove_at(i)
	if power:
		exhaust -= delta
		if exhaust <= 0.0:
			exhaust = maxf(0.125, 0.52 - velocity * 0.26 - throttle * 0.17)
			var rear_stack := Vector2(53,83) if stack == 0 else Vector2(79,78)
			stack = 1 - stack
			_spawn(rear_stack, Vector2(-23.0 - speed * 1.7,-37.0 - throttle * 11.0), true)
	if active and velocity > 0.12:
		plumes -= delta
		if plumes <= 0.0:
			plumes = maxf(0.065, 0.135 - speed * 0.0008)
			var front := track == 2
			track = (track + 1) % 4
			# Two rear treads per cycle seed the light trailing tyre wake.
			# Reuse their age and drift, never add a second particle clock.
			_spawn(Vector2(746 if front else 153, 426), Vector2(-52.0 - speed * 1.9, -12.0 - 16.0 * sin(serial * 2.46)), false, track % 2 == 0)

func _align(outside: bool) -> void:
	idle_flag = clock * 8.5 + rolling * 0.05
	joins = sin(rolling * 0.048) + 0.57 * sin(rolling * 0.092 + 1.7) + 0.27 * sin(tach * 1.65)
	var settle := sin(stop * 14.0) * 4.0 * exp(-stop * 5.0)
	lift = roundf(velocity * joins + settle) if outside else 0.0

func _spawn(at: Vector2, drift: Vector2, smoke: bool, tail := false) -> void:
	if grains.size() >= 28:
		return
	serial += 1
	var phase := fposmod(serial * 0.618, 1.0)
	var size := (0.34 + phase * 0.19 + throttle * 0.50) if smoke else (0.5 + phase * 0.42)
	grains.append({"at": at, "drift": drift, "smoke": smoke, "elapsed": 0.0,
			"life": 1.8 if smoke else 0.86, "size": size, "tail": tail})
