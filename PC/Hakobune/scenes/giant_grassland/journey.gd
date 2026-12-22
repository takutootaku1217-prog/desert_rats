extends RefCounted
## One lane; all positions in the project's standard 1280 × 720 travel units.
## No world or save state. The renderer only reads this model.
const Data := preload("res://scripts/game_data.gd")
const SPEED := Data.FUEL_STANDARD_SPEED * 4.0
const OPEN := 5420.0
const POST := 6160.0
const END := 7580.0
const BRAKE := 180.0
enum Phase { READY, ROAD, CHOOSE, STOPPING, PARKED, PASSING, ENDPOINT }

var phase := Phase.READY
var position := 0.0
var brake_time := 0.0
var brake_from := 0.0
var velocity := 0.0
var fuel:float:
	get: return Data.FUEL_CAP - position * Data.FUEL_PER_PX

func action(stop:bool) -> void:
	match phase:
		Phase.READY:
			phase = Phase.ROAD
			velocity = SPEED
		Phase.CHOOSE:
			phase = Phase.STOPPING if stop else Phase.PASSING
		Phase.PARKED:
			phase = Phase.PASSING
			velocity = SPEED

func advance(delta:float) -> void:
	if phase == Phase.READY or phase == Phase.PARKED or phase == Phase.ENDPOINT:
		return
	var proposed := position + delta * SPEED
	if phase == Phase.ROAD and proposed >= OPEN:
		phase = Phase.CHOOSE
	if phase == Phase.CHOOSE and proposed >= POST:
		phase = Phase.PASSING
	if phase == Phase.STOPPING and proposed >= POST - BRAKE:
		if brake_from == 0.0:
			brake_from = max(position, POST - BRAKE)
			brake_time = (proposed - brake_from) / SPEED
		else:
			brake_time += delta
		var t := minf(1.0, brake_time * SPEED / (2.0 * (POST - brake_from)))
		position = lerpf(brake_from, POST, t * (2.0 - t))
		velocity = SPEED * (1.0 - t)
		if t >= 1.0:
			phase = Phase.PARKED
	else:
		position = minf(proposed, END)
		if position == END:
			phase = Phase.ENDPOINT
			velocity = 0.0
