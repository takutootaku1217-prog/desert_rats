extends RefCounted
## Immutable warning geometry and swept disc vs disc contact.
const RADIUS := 11.0
const BODY := 9.0
const RANGE := 188.0
const WARNING := 1.5
const SPEED := 460.0
const NUDGE := 0.00001

var origin: Vector2
var axis: Vector2
var distance := 0.0
var progress := 0.0
var wall := false

func _init(paths, start: Vector2, aim: Vector2) -> void:
	origin = start
	axis = start.direction_to(aim)
	if axis == Vector2.ZERO: axis = Vector2.LEFT
	# Sample the entire leading arc more finely than the 4 px field cells.
	for k in range(1, int(RANGE)+1):
		if not clear_at(paths,start+axis*k,RADIUS):
			wall = true
			break
		distance = float(k)


static func clear_at(paths,p: Vector2,r: float) -> bool:
	if not paths.open(p): return false
	for i in 24:
		if not paths.open(p+Vector2.from_angle(TAU*i/24.0)*r):
			return false
	return true


func tip() -> Vector2:
	return origin+axis*distance


func center() -> Vector2:
	return origin+axis*progress


func threatens(p: Vector2) -> bool:
	return Geometry2D.get_closest_point_to_segment(p,origin,tip()).distance_to(p) <= RADIUS+BODY


func step(delta: float, bodies: Dictionary, speed := SPEED) -> String:
	# Solve for the first time of contact over this interval, including the
	# motion of a dodging target. The caller leaves this phase on the first hit.
	var end := minf(distance, progress+speed*delta)
	var motion := axis*(end-progress)
	var first := 1.0
	var hit := ""
	for id in bodies:
		var previous: Vector2 = bodies[id][0]
		var current: Vector2 = bodies[id][1]
		var offset := center()-previous
		var relative := motion-(current-previous)
		var a := relative.length_squared()
		var b := offset.dot(relative)
		var c := offset.length_squared()-pow(RADIUS+BODY,2)
		var disc := b*b-a*c
		if c > NUDGE and (a < NUDGE or b >= 0 or disc < 0): continue
		if c <= NUDGE and b >= 0: continue
		var t := 0.0 if c <= NUDGE else (-b-sqrt(disc))/a
		if t >= 0 and t <= first:
			first = t
			hit = id
	progress = lerpf(progress,end,first)
	return hit


func evade(paths,p: Vector2) -> Vector2:
	for side in [1.0,-1.0]:
		var dest: Vector2 = p + axis.orthogonal()*side*30.0
		if threatens(dest): continue
		var clear := true
		for i in range(1,16):
			if not clear_at(paths,p.lerp(dest,i/15.0),BODY):
				clear = false
				break
		if clear: return dest
	return p
