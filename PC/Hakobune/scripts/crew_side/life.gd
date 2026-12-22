extends RefCounted
## 横姿の経過時間だけを所有。生産・入庫・消費・修理・回復は本編のまま。
const Side = preload("res://scripts/crew_side.gd")
const Stage = preload("res://scripts/galley/stage.gd")
const H := 64.0
# Matches the cutaway in art/hull/coachwork.py. Its first rung is on
# row 142, 114px below the canvas origin. Two rungs make one full stride.
const RUNG_ZERO := 256.0
const RUNG_SPACING := 13.0
const HAUL_STRIDE := 38.4
const WALK_STRIDE := 44.8
# Centres in the original 256px room plates. Empty bays and the engine /
# storage walls have no usable glass. Recalculate only once at each stop.
const WINDOWS := {"bedroom":[47,121], "infirmary":[209], "workshop":[42], "mess":[32]}
const DURATION := {"settle":0.46, "habit":1.50, "window":2.15, "yawn":1.68, "alert":1.04}

var stride := 0.0
var reaction := ""
var age := 1.0
var _last_face := 0
var _held := false
var _prior_hunger := INF
var _creation := false
var _asleep := false
var _bed_recovered := false
var _cot_time := 0.0
var _job := ""
var _phase := ""
var _next_wave := 0.0
var _shift := 0.0
var _recess := 0.0
var _lane_frame := -1
var _porter := 0
var _from := 1
var _front := false
var _on_foot := 0.0
var _stopped := 0.0
var _night := 0.0
var _walked_to_bed := false
var _drawing_cover := false
var _rise_frame := -1
var _last_fatigue := 0.0
var _last_hp := 0.0
const TUCK := 0.48
const UNFOLD := 0.56
var _glance := 0
var _checked := false
var _next_habit := 0.0
var _next_pause := 0.0
var _own_time := -1.0
const OWN_SECONDS := 2.12
var _next_window := 0.0
var _next_yawn := 0.0
var _last_notice := -12.0
var _rail_frame := -1
var _rail_slide := 0.0
var _rail_snap := 0.0
var _passing := false
var _haul_distance := 0.0
var _taking_weight := false
var _first_stride := ""
var _spacing := 0.0
var _deep := 0.0
var _walk_frame := -1
var _walk_origin := 0.0


func _react(action: String, gaze := 0) -> void:
	_first_stride = ""
	_glance = gaze
	reaction = action
	age = 0.0


func _watch(w):
	if w.game != null and w.game.has_meta("voyage_watch"):
		return w.game.get_meta("voyage_watch")
	return null


func _nearby(w, offset: float) -> int:
	if w.game == null or w.floor_i == 0 or w._t < _next_wave:
		return 0
	_next_wave = w._t + 0.18 + offset * 0.1
	for other in w.game.workers:
		if other == w or other.away or other.down or other.sleeping or other.resting or other.floor_i != w.floor_i:
			continue
		var dx: float = other.position.x - w.position.x
		if absf(dx) > 89.0 or absf(dx) < 22.0 or absf(other.position.y - w.position.y) > 12.0:
			continue
		# Greet someone coming towards us, never a passer already behind us.
		if w.moving:
			if w.facing * dx <= 0.0 or (other.moving and other.facing == w.facing): continue
		elif not other.moving or other.facing * dx >= 0.0:
			continue
		_next_wave = w._t + 12.0 + offset * 7.0
		return 1 if dx > 0.0 else -1
	return 0


func _window_direction(w) -> int:
	if w.game == null or w.game.base == null or not w.game.base.uses_voyage_art():
		return 0
	var closest := 61.0
	var direction := 0
	for slot in Rooms.SLOT_ORDER:
		if w.floor_i != Rooms.SLOTS[slot].floor: continue
		var room: String = w.game.room_layout.get(slot,"empty")
		if not WINDOWS.has(room): continue
		var rect := Rooms.overlay_rect(slot)
		if w.position.x < rect.position.x or w.position.x > rect.end.x: continue
		for glass in WINDOWS[room]:
			var dx: float = rect.position.x + float(glass) * rect.size.x / 256.0 - w.position.x
			if absf(dx) < closest:
				closest = absf(dx)
				direction = 1 if dx >= 0.0 else -1
	return direction


func _idle_moment(w, stopped_now: bool) -> void:
	# No gameplay RNG. Caps and hair pins get different beats and pauses.
	var lag := clampf((w.slot_offset.x + 36.0) / 100.0, 0.0, 1.25)
	if stopped_now and age > 0.32:
		_react("settle")
		return
	if age < float(DURATION.get(reaction,0.75)) or w.hp < 50.0 or w.hunger < 30.0:
		return
	if w.moving or _stopped >= 0.5:
		var friend := _nearby(w, lag)
		if friend != 0:
			_react("salute" if w.moving else "wave", friend)
			return
	if _stopped < 1.0: return
	if w.fatigue >= 45.0 and w._t >= _next_yawn:
		_react("yawn")
		_next_yawn = w._t + 20.0 + 8.0 * lag
		return
	if not _checked and _stopped > 1.0 + 1.2 * lag:
		_checked = true
		if w._t >= _next_window:
			var glass := _window_direction(w)
			if glass != 0:
				_react("window",glass)
				_next_window = w._t + 15.0
				_next_habit = maxf(_next_habit, w._t + 5.0)
				return
	if w._t >= _next_habit and w.fatigue < 65.0:
		_react("habit")
		_next_habit = w._t + 12.0 + 6.0 * lag


# Between jobs, a route check, a glove adjustment or a leaf through a
# pocket book. No item, timer or task is created on the worker. A real
# expression (wave, yawn, alert, etc.) always preempts this small gesture.
func _off_duty_art(w, free: bool, dt: float) -> void:
	if not free or _stopped < 0.4 or w.fatigue >= 65.0 or w.mental >= CrewStatusDB.Mental.ANXIOUS or age < float(DURATION.get(reaction,0.56)):
		_own_time = -1.0
		return
	if _own_time >= 0.0:
		_own_time += dt
		if _own_time >= OWN_SECONDS: _own_time = -1.0
		return
	if w._t < _next_pause or _stopped < 1.15 or not Side.Freight.aboard(w): return
	for other in w.game.workers:
		if other != w and not other.away and other._life._own_time >= 0.0:
			_next_pause = w._t + 0.55
			return
	_own_time = 0.0
	_next_pause = w._t + 14.8 + clampf((w.slot_offset.x+36.0)*0.04,0.0,3.6)
	_next_habit = maxf(_next_habit,w._t+5.5)


func _alarm(w, watch, phase: String) -> bool:
	if watch == null or phase not in ["warning","fault"] or phase == _phase or _last_face == 0:
		return false
	var source: Vector2 = watch.point()
	var distance: Vector2 = source - w.position
	var nearby := absf(distance.x) < 151.0 and absf(distance.y) < 20.0
	if not watch.assigned(w) and not nearby: return false
	if w._t < _last_notice + 4.0: return false
	_last_notice = w._t
	# The worker heading to the panel still plants each boot. A neighbour
	# at the incident looks back and flinches without interrupting a task.
	var action := "surprise" if nearby and absf(distance.x) < 63.0 and not w.moving else "alert"
	_react(action,1 if distance.x > 0.0 else -1)
	return true


func _climb_pose(w, dt: float) -> void:
	_rail_frame = -1
	_rail_snap = 0.0
	if (w._climb_dest == null or w._climb_kind != "ladder" or w.game == null
			or w.game.base == null or not w.game.base.uses_voyage_art()):
		_rail_slide = move_toward(_rail_slide,0.0,104.0 * dt) if w.moving and w.floor_i > 0 else 0.0
		_passing = false
		return
	# Read the feet, not elapsed time. Reversing direction or loading in
	# the middle of the ladder therefore uses exactly the same footholds.
	var index := roundi((w.position.y - RUNG_ZERO) * 4.0 / RUNG_SPACING)
	_rail_frame = posmod(index,8)
	_rail_snap = roundf(RUNG_ZERO + index * RUNG_SPACING / 4.0) - roundf(w.position.y)
	var left := 0.0
	var right := 0.0
	for other in w.game.workers:
		if w == other or other.away or other._climb_dest == null or other._climb_kind != "ladder": continue
		if absf(w.position.x - other.position.x) > 5.0: continue
		var gap := absf(w.position.y - other.position.y)
		if gap >= 76.0: continue
		# Hold one side throughout a pass. Slot is the stable tie-breaker
		# for two people going the same way. Never change either route.
		var lean_left: bool = w._climb_floor > other._climb_floor
		if w._climb_floor == other._climb_floor:
			lean_left = w.slot_offset.x < other.slot_offset.x
		var room := 15.0 * smoothstep(0.0,48.0,76.0 - gap)
		if lean_left: left = maxf(left,room)
		else: right = maxf(right,room)
	_rail_slide = move_toward(_rail_slide,right-left,144.0*dt)
	# Different entry and exit thresholds keep two climbers moving in the
	# same direction from flickering between their side and rear poses.
	_passing = absf(_rail_slide) > (4.0 if _passing else 7.0)


# Read the porter's actual progress rather than timing a second movement.
# A passing load is in the foreground. Give it room on the same deck,
# but never displace someone who is already using a work point.
func _make_way(w, free_to_step: bool, dt: float) -> bool:
	_lane_frame = -1
	_recess = 0.0
	if free_to_step and Side.Freight.aboard(w):
		for owner in w.game.workers:
			if owner == w or not owner.moving or owner.carrying < 0: continue
			if owner.floor_i != w.floor_i or owner.away or owner.down or owner._climb_dest != null: continue
			if absf(owner.position.y - w.position.y) > 8.0: continue
			var gap: float = (w.position.x - owner.position.x) * owner.facing
			var distance := absf(gap)
			if distance >= 56.0: continue
			# A meal may be upstairs. The horizontal path ends at the
			# ladder rather than the dining table's horizontal position.
			var stop: Vector2 = owner.target
			var floor_target := GameData.floor_of_y(stop.y)
			if floor_target != owner.floor_i:
				stop = GameData.route_leg(owner.floor_i,floor_target).approach
			if (stop.x - w.position.x) * owner.facing < 24.0: continue
			if _porter != owner.get_instance_id():
				if _porter != 0 or gap < 10.0: continue
				_porter = owner.get_instance_id()
				_from = -int(owner.facing)
			if _from != -int(owner.facing): break
			var arc := 1.0 - smoothstep(20.0,56.0,distance)
			var step := -_from * signf(gap) * 13.0 * arc * smoothstep(0.0,10.0,distance)
			_shift = move_toward(_shift,step,165.0*dt)
			_recess = -roundf(4.0 * arc)
			_lane_frame = clampi(floori((56.0-gap)/14.0),0,7)
			return true
	_porter = 0
	return false


# Same-deck traffic. The feet move along a second, *painted* track only.
# At each normal destination (including the ladder entrance) it converges
# on the real anchor. No reservations, AI delays or changes of direction.
func _in_passage(w) -> bool:
	return (w.moving and not w.away and not w.down and not w.sleeping and not w.resting
			and not w.attacking and w.pose == "" and w.ai != null and w._climb_dest == null
			and w.floor_i > 0 and absf(w.position.y - GameData.deck_y(w.floor_i)) < 1.0
			and w.ai.state not in [CharacterAI.State.RESCUE_RETURN,CharacterAI.State.MISSION_RECOVERY_RETURN])


func _clearance(w) -> float:
	var point:Vector2 = w.target
	var floor_target := GameData.floor_of_y(point.y)
	if floor_target != w.floor_i:
		point = GameData.route_leg(w.floor_i,floor_target).approach
	return smoothstep(3.0,62.0,(point.x-w.position.x)*w.facing)


func _walkers(w, dt: float, prior: Vector2, phase: String) -> void:
	_walk_frame = Engine.get_process_frames()
	_walk_origin = prior.x
	if not w.moving or not Side.Freight.aboard(w) or not _in_passage(w) or absf(_rail_slide) > 0.1:
		_spacing = 0.0
		_deep = 0.0
		return
	var space := 0.0
	var depth := 0.0
	var greet := false
	for other in w.game.workers:
		if other == w or other.floor_i != w.floor_i or not _in_passage(other):continue
		# Worker nodes move in sequence. Compare their positions at the
		# beginning of this frame so both agree on who walks in front.
		var x: float = other._life._walk_origin if other._life._walk_frame == _walk_frame else other.position.x
		var dx := prior.x - x
		var gap := absf(dx)
		if gap > 82.0: continue
		var earlier:bool = w.slot_offset.x < other.slot_offset.x if w.slot_offset.x != other.slot_offset.x else w.get_instance_id() < other.get_instance_id()
		var behind:bool = earlier if (w.carrying < 0) == (other.carrying < 0) else w.carrying < 0
		if w.facing == other.facing:
			# At a dead tie let the back layer lead. The foreground tray
			# then stays visible instead of disappearing into the other coat.
			var side:float = signf(dx) if gap > 0.1 else (w.facing if behind else -w.facing)
			var spacing := 44.0 if w.carrying >= 0 or other.carrying >= 0 else 36.0
			space += side * maxf(0.0,spacing-gap)*0.5
			if behind:depth = maxf(depth,3.0*(1.0-smoothstep(12.0,spacing,gap)))
		else:
			var yield_way := 1.0-smoothstep(14.0,50.0,gap)
			space += signf(dx)*smoothstep(0.0,14.0,gap)*yield_way*5.0
			if behind:
				depth = maxf(depth,6.0*yield_way)
				if gap > 44.0 and dx*w.facing < 0: greet = true
	if space == 0.0 and depth == 0.0 and not greet and _spacing == 0.0 and _deep == 0.0:return
	var approach := _clearance(w)
	# The slower member never moves backwards to make room. Both shift
	# within a step, with the loaded porter nearer the viewer.
	var speed := minf(absf(w.position.x-prior.x)*0.72,dt*100.0)
	_spacing = move_toward(_spacing,clampf(space,-26.0,26.0)*approach,speed)
	_deep = move_toward(_deep,depth*approach,dt*56.0)
	if (greet and approach > 0.8 and w._t >= _next_wave and age >= 0.75 and _first_stride == ""
			and w.carrying < 0 and w.hp >= 50.0 and w.hunger >= 30.0 and w.fatigue < 65.0
			and phase not in ["warning","fault"] and not w.ai.retreating and w.ai.state in [
			CharacterAI.State.MOVE_TO_MACHINE,CharacterAI.State.HAUL_TAKE,CharacterAI.State.EAT_TAKE,
			CharacterAI.State.XFER_TAKE,CharacterAI.State.REFUEL_TAKE]):
		_react("salute")
		_next_wave = w._t + 15.0


# Read recovery *after* CrewStatus.tick. Deriving the short sit-up from the
# latest deltas keeps medical upgrades and a damaged hull in sync. No extra
# room lookup, no change to the actor's job, bed claim or rest duration.
func _bunk_pose(w, dt: float) -> void:
	if _night <= 0.0:
		_drawing_cover = false
		_rise_frame = -1
		if w.ai == null or w.ai.state not in [CharacterAI.State.REST_MOVE,CharacterAI.State.REST]:
			_walked_to_bed = false
		elif w.moving and w.ai.state == CharacterAI.State.REST_MOVE:
			_walked_to_bed = true
		return
	if not _asleep:
		# Don't tuck in again after a reload, or on a very short rest.
		var long_rest: bool = w.fatigue > CrewStatusDB.REST_END_FATIGUE + 2.0 or w.hp < CrewStatusDB.REST_END_HP - 1.0
		_drawing_cover = _walked_to_bed and long_rest
		_walked_to_bed = false
	elif _night > TUCK + 0.35 and dt > 0.0001:
		var tired := maxf(0.0,w.fatigue - CrewStatusDB.REST_END_FATIGUE)
		var hurt := maxf(0.0,CrewStatusDB.REST_END_HP - w.hp)
		# Ignore duplicate samples and tiny leftover fractions of a step.
		var wear_rate := maxf(0.000001,(_last_fatigue - w.fatigue) / dt)
		var hp_rate := maxf(0.000001,(w.hp - _last_hp) / dt)
		var remaining := maxf(tired / wear_rate,hurt / hp_rate)
		if remaining < UNFOLD:
			_rise_frame = maxi(_rise_frame,clampi(floori(8.0 * (1.0 - remaining / UNFOLD)),0,7))
		elif remaining > UNFOLD * 1.5:
			_rise_frame = -1
	_last_fatigue = w.fatigue
	_last_hp = w.hp


func _roll_time(w) -> float:
	var drift := clampf(w.slot_offset.x * 0.04, -1.4, 1.4)
	var elapsed := _night - (3.8 + drift * 0.21)
	return elapsed if elapsed < 0.0 else fposmod(elapsed,9.5 + drift)


func _breath(w) -> float:
	# Fit whole breaths between turns. Avoid jumping partway through one
	# when the period wraps or the hands let go of the quilt.
	var phase := _roll_time(w)
	if phase < 0.0:
		return maxf(0.0,_night - TUCK) / (_night - phase - TUCK)
	if phase < 2.0: return -1.0
	var quiet := 7.5 + clampf(w.slot_offset.x * 0.04,-1.4,1.4)
	return fposmod((phase - 2.0) * roundf(quiet * 0.36) / quiet,1.0)


func draw_breath(c: CanvasItem, w, feet: Vector2) -> void:
	if _night < TUCK or _rise_frame >= 0: return
	var beat := _breath(w)
	if beat < 0.0: return
	# A single hand-lettered exhalation, including its own fading outline.
	var opacity := smoothstep(0.1,0.35,beat) * (1.0 - smoothstep(0.72,1.0,beat))
	if opacity < 0.02: return
	var pos := (feet + Vector2(8.0+beat*4.0,-57.0-beat*7.0)).round()
	var word := PackedVector2Array([pos,pos+Vector2(5,0),pos+Vector2(0,6),pos+Vector2(5,6)])
	c.draw_polyline(word,Color(0.09,0.13,0.18,opacity*0.86),4.0)
	c.draw_polyline(word,Color(0.80,0.92,1.0,opacity),1.8)


func tick(w, dt: float, prior_position: Vector2) -> void:
	_climb_pose(w,dt)
	var watch = _watch(w)
	var phase: String = watch.phase if watch != null else ""
	# The boots track the distance painted on deck, including the short
	# catch-up stride while taking a parcel and forming a file.
	var previous_spacing := _spacing
	_walkers(w,dt,prior_position,phase)
	var painted_step: Vector2 = w.position - prior_position
	painted_step.x += _spacing - previous_spacing
	if _last_face == 0:
		_next_pause = w._t + 4.36 + clampf((w.slot_offset.x+36.0)*0.065,0.0,5.0)
		_next_habit = w._t + 1.43 + clampf((w.slot_offset.x + 36.0) * 0.049,0.0,4.0)
	var stopped_now: bool = not w.moving and _on_foot > 45.0
	if w.moving:
		var distance := minf(100.0,painted_step.length())
		stride = fposmod(stride + distance, 4096.0)
		_on_foot += distance
		_checked = false
	else:
		_on_foot = 0.0
	age += dt
	var healing: bool = w.game != null and w.game.has_meta("sickbay") and w.game.get_meta("sickbay").on_cot(w)
	var leaving_cot: bool = _cot_time > 0.0 and not healing
	_cot_time = _cot_time + dt if healing else 0.0
	var fixed: bool = watch != null and watch.assigned(w) and w.pose == "work"
	var held: bool = w.carrying >= 0
	var job: String = "fix" if fixed else w.pose
	if w.ai != null:
		if w.ai.state == CharacterAI.State.EAT: job = "dine"
		elif w.ai.state == CharacterAI.State.REPAIR: job = "fix"
	var quiet: bool = w.floor_i > 0 and not (held or w.down or w.away or w.sleeping or w.resting or w.attacking) and job == "" and w._climb_dest == null and w.ai != null and w.ai.state in [CharacterAI.State.IDLE, CharacterAI.State.SEARCH]
	_stopped = _stopped + dt if quiet and not w.moving else 0.0
	var getting_up: bool = _night > 0.0 and not w.sleeping and not healing
	_night = _night + dt if w.sleeping and not healing else 0.0
	_bunk_pose(w,dt)
	if held and not _held:
		_creation = w.carry_source == Inventory.SOURCE_PROCESSING and job != "dine"
		# Already carrying on the first loaded frame is not a new pickup.
		_taking_weight = _last_face != 0 and w._climb_dest == null
		_haul_distance = 0.0
		if _taking_weight: _react("lift")
	elif not held and _held:
		if _job == "dine":
			if w.hunger > _prior_hunger:
				_react("calm")
				_first_stride = "savour"
				stride = 0.0
		elif _job == "fix":
			_react("wipe")
		else:
			_react("wipe")
	elif leaving_cot:
		# Do not celebrate a withdrawal, station move or emergency interruption.
		_react("calm" if not w.down and w.hp >= CrewStatusDB.REST_END_HP else "settle")
	elif _asleep and not w.sleeping:
		# A new job may already be adding fatigue on this frame. Use the
		# actual result from the last moment spent on the mattress.
		_react("settle" if getting_up and not _bed_recovered else "stretch")
		if getting_up and _bed_recovered:
			_first_stride = "wake_step"
			stride = 0.0
	elif _job == "fix" and phase == "clear" and _phase != "clear":
		_react("calm")
	elif _job == "work" and job == "" and not held and age >= 1.0:
		_react("wipe")
	elif not (quiet and _alarm(w, watch, phase)):
		if _last_face != 0 and _last_face != int(w.facing) and age > 0.7:
			_react("turn")
		elif quiet and phase not in ["warning","fault"]:
			_idle_moment(w, stopped_now)
	# A busy worker can start walking as soon as the next job is found.
	# Keep that first step expressive, without delaying the next real task.
	if _first_stride != "":
		var paused: bool = not w.moving and (age > 0.26 or stride > 0.0)
		if (stride >= WALK_STRIDE or paused or held or job != "" or w._climb_dest != null
				or phase in ["warning","fault"] or w.down or w.away or w.attacking):
			_first_stride = ""
	if held and _held:
		if w._climb_dest != null:
			_taking_weight = false
		elif w.moving:
			_haul_distance += absf(painted_step.x)
			if _haul_distance >= HAUL_STRIDE:
				_taking_weight = false
				_haul_distance = fposmod(_haul_distance,HAUL_STRIDE)
		elif age >= 0.30 or _haul_distance > 0.0:
			_taking_weight = false
	elif not held:
		_taking_weight = false
	_prior_hunger = w.hunger
	_held = held
	_asleep = w.sleeping
	_bed_recovered = _night > 0.0 and CrewStatus.rest_done(w)
	_job = job
	_phase = phase
	_last_face = int(w.facing)
	# Equal Y places the last crew member over everyone else. Keep the
	# moving delivery visible whichever worker was added to the scene first.
	var front: bool = held and w.moving and not w.down and w._climb_dest == null and Side.Freight.aboard(w)
	if front != _front:
		w.z_index += 1 if front else -1
		_front = front
	var free_to_step: bool = quiet and not w.moving and not healing and w.hp >= 50.0 and w.hunger >= 30.0 and phase not in ["warning","fault"]
	var passing := _make_way(w,free_to_step,dt)
	_off_duty_art(w,free_to_step and not passing,dt)
	if passing: return
	# Two bodies can share an access point while waiting. Move only the idle figure's
	# painting. Do not shift at ladders, counters or interaction anchors.
	var shift := 0.0
	if _cot_time == 0.0 and w.game != null and w.floor_i > 0 and not held and not w.sleeping and not w.resting and not w.down and not w.moving and job == "" and w._climb_dest == null:
		for other in w.game.workers:
			if w == other or other.away or other.floor_i != w.floor_i: continue
			var dx: float = w.position.x - other.position.x
			if absf(dx) >= 30.0 or absf(w.position.y - other.position.y) > 8.0: continue
			var side := signf(dx) if absf(dx) > 1.0 else signf(w.slot_offset.x - other.slot_offset.x)
			shift += side * (30.0 - absf(dx)) * (0.9 if other.moving or other.pose != "" else 0.55)
	_shift = move_toward(_shift, clampf(shift, -25.0, 25.0), 130.0 * dt) if shift != 0.0 or _stopped > 0.0 else 0.0


func offset() -> Vector2:
	return Vector2(roundf(_shift + _rail_slide + _spacing), _rail_snap + _recess - roundf(_deep))


# Small opaque areas shared by the three crew palettes and all 8 poses.
# Resolve overlapping hits only. A visible neighbour remains selectable
# through the transparent margins of the foreground delivery.
func delivery_hit(local: Vector2, facing: float) -> bool:
	if not _front: return false
	var point := Vector2(local.x*facing,local.y) * (Side.STATURE/H)
	if _taking_weight:
		return Rect2(-6,-33,12,10).has_point(point) or Rect2(-5,-21,11,9).has_point(point)
	return (Rect2(-8,-36,16,11).has_point(point) or Rect2(-7,-24,13,12).has_point(point)
			or Rect2(-8,-15,23,4).has_point(point))


func _valve(c: CanvasItem, w, feet: Vector2, pivot: Vector2, sign_x: int, progress: float) -> void:
	# The equipment layer already paints a 38px handwheel with six spokes and
	# two full turns. Never put a second, smaller wheel over its hub.
	if w.game == null or not w.game.base.uses_voyage_art():
		var frame := floori(progress * 48.0) % 24
		preload("res://scripts/hull/coach.gd").part(c, "valve_%02d" % frame, pivot - Vector2(19,19))
	# One stroke per pair of spokes. Trade grips on the side closest to the
	# operator, one hand pulling while the other releases to find a new spoke.
	var u := fposmod(progress * 6.0 + (0.5 if sign_x > 0 else 0.0), 1.0)
	var stroke := 2.0 * minf(u, 1.0 - u)
	var pull := PI / 12.0 + stroke * PI / 3.0
	var release := sin(stroke * PI)
	# The wheel keeps turning clockwise when approached from its other side.
	# Only the hand travelling with the rim stays in contact.
	var pulling_front := (u < 0.5) == (sign_x < 0)
	var near_r := 15.0 if pulling_front else 15.0 + release * 3.0
	var far_r := 15.0 + release * 3.0 if pulling_front else 15.0
	var grip := (pivot + Vector2(-sign_x * cos(pull), sin(pull)) * near_r).round()
	var brace := (pivot + Vector2(-sign_x * cos(pull), -sin(pull)) * far_r).round()
	Side.draw(c,w,feet,H,sign_x,"work",progress * 8.0,Vector2.INF,brace)
	# Mount this shoulder low so the forearm never cuts across the face.
	var root := feet + Vector2(sign_x * 3.2, -26.5)
	Side._arm(c,root,grip,H / Side.STATURE,Side.LOOKS[Side._id(w)],sign_x)


func _fix(c: CanvasItem, w, feet: Vector2, watch) -> void:
	# Repair starts only when the actual assignee reaches the engine or workshop.
	var service: bool = watch != null and watch.assigned(w)
	var sign_x: int = int(w.facing)
	var pivot := feet + Vector2(26.0 * sign_x, -32.0)
	var progress: float = watch.progress if service else fposmod(w._t / 2.4, 1.0)
	if service:
		pivot = feet + watch.point() - w.position + Vector2(0, -32)
		sign_x = 1 if pivot.x > feet.x else -1
		if watch.kind == "engine":
			_valve(c, w, feet, pivot, sign_x, progress)
			return
	var angle := TAU * progress * 2.0
	var dir := Vector2(-sign_x * (0.62 + sin(angle) * 0.37), 0.64 - sin(angle) * 0.38).normalized()
	var grip := pivot + dir * 15.0
	var brace := pivot + Vector2(-sign_x * 4.0, 6.0)
	Side.draw(c, w, feet, H, sign_x, "work", w._t, grip, brace)
	c.draw_line(pivot, grip + dir * 4.0, Side.INK, 6.0)
	c.draw_line(pivot, grip + dir * 4.0, Color("acced1"), 3.0)
	c.draw_circle(pivot, 6.0, Side.INK)
	c.draw_circle(pivot, 4.5, Color("d0dfcd"))
	c.draw_circle(pivot, 2.5, Color("68493c"))
	c.draw_line(pivot, pivot - dir * 5.0, Color("68493c"), 3.0)
	c.draw_circle(grip, 4.3, Side.INK)
	c.draw_circle(grip, 3.0, Side.skin(w))


func on_cot(w) -> bool:
	return _cot_time > 0.0 and w.game != null and w.game.has_meta("sickbay") and w.game.get_meta("sickbay").on_cot(w)


func _sip_weight() -> float:
	# One sip shortly after lying down. Do not make a long rest appear to
	# spend another bottle every few seconds. No inventory changes here.
	return smoothstep(0.30, 1.05, _cot_time) * (1.0 - smoothstep(1.60, 2.45, _cot_time))


func _treat(c: CanvasItem, w, feet: Vector2) -> void:
	var bed := feet + Vector2(-14.0, -23.0)
	var variant := Side.COLUMNS.find(Side._id(w))
	var breath := roundf(0.5 - 0.5*cos(_cot_time*(1.43+variant*0.12)))
	Side.draw(c, w, bed, H, 1, "down", _cot_time * (0.48+variant*0.04))
	var waist := bed + Vector2(9, -16-breath)
	for i in 3:
		var start := waist + Vector2(-4 + 4*i, -6)
		c.draw_line(start, start + Vector2(-3,12), Color("8b725c"), 6.0)
		c.draw_line(start, start + Vector2(-3,11), Color("f8eac4"), 4.0)
	# Bring the neck to the lips, then put the same vial into the linen loop.
	var sip := _sip_weight()
	var stow := smoothstep(2.45,3.18,_cot_time)
	var mouth := bed + Vector2(-5,-14 if w.palette == "pink" else -7)
	var cap := (waist + Vector2(4,-7)).lerp(mouth,sip).lerp(bed+Vector2(12,-3),stow).round()
	var axis := Vector2.from_angle(lerpf(PI*0.5, -0.38, sip))
	var vial := (cap + 7.0*axis).round()
	var fist := vial + Vector2(2,1)
	# Once the medicine is put away, give the dressing an occasional check.
	var release := smoothstep(3.18,3.82,_cot_time)
	var cycle := fposmod(maxf(0.0,_cot_time-5.5),7.6+variant*0.72)
	var press := smoothstep(0.0,0.95,cycle)*(1.0-smoothstep(1.35,2.20,cycle))
	fist = fist.lerp(waist+Vector2(-2+5*press,8-10*press),release).round()
	var shoulder := bed + Vector2(-3,-9)
	var elbow := bed + Vector2(3+3*stow-4*release,-4-2*sip+6*stow-6*release)
	# A folded sleeve is two capped segments. One mitered polyline produces
	# a sharp point at the elbow right when the bottle reaches the mouth.
	var coat: Color = Side.LOOKS[Side._id(w)][2]
	for width in [8.0,5.0]:
		var dye := Side.INK if width==8.0 else coat
		c.draw_line(shoulder,elbow,dye,width)
		c.draw_line(elbow,fist,dye,width)
		c.draw_circle(elbow,width*0.5,dye)
	c.draw_line(cap,vial,Side.INK,6.0)
	c.draw_line(cap,vial,Color("cdf8dd"),3.0)
	c.draw_circle(vial,6.0,Side.INK)
	c.draw_circle(vial,4.5,Color("4eb791"))
	c.draw_line(vial-Vector2(2,2),vial+Vector2(2,1),Color("d0f5cb"),2.0)
	if stow>=0.98:
		c.draw_rect(Rect2(bed+Vector2(5,5),Vector2(14,6)),Color("8b725c"))
		c.draw_rect(Rect2(bed+Vector2(6,5),Vector2(12,5)),Color("f8eac4"))
		c.draw_rect(Rect2(bed+Vector2(6,8),Vector2(12,1)),Color("cf6251"))
	c.draw_circle(fist,3.8,Side.INK)
	c.draw_circle(fist,2.6,Side.skin(w))


func draw(c: CanvasItem, w, feet: Vector2, parcel: bool) -> void:
	var t: float = w._t + (w.slot_offset.x + 36.0) * 0.037
	var direction := int(w.facing)
	if on_cot(w):
		_treat(c, w, feet)
		return
	if w.down:
		Side.draw(c, w, feet, H, 1, "down", t)
		return
	if w.sleeping:
		var bed := feet + Vector2.UP * 23.0
		if (_drawing_cover and _night < TUCK or _rise_frame >= 0) and Side.Freight.aboard(w):
			var frame := _rise_frame if _rise_frame >= 0 else clampi(floori(_night * 8.0 / TUCK),0,7)
			Side.at_bunk(c,w,feet,H,_rise_frame >= 0,frame)
			return
		var breath := _breath(w)
		if breath < 0.0:
			Side.draw(c, w, bed, H, 1, "roll", _roll_time(w) * 0.5)
		else:
			Side.draw(c, w, bed, H, 1, "sleep", breath)
		return
	if w.resting:
		Side.draw(c, w, feet, H, direction, "rest", t)
		return
	if _lane_frame >= 0 and not parcel and not w.moving:
		Side.step_aside(c,w,feet,H,_from,_lane_frame)
		return
	var servings: int = w.carry_n if w.ai != null and w.carrying == GameData.Item.FOOD and (w.ai.state == CharacterAI.State.EAT or w.carry_source == Inventory.SOURCE_PROCESSING) else 0
	var load_type := clampi(servings,0,2) + 1 if parcel else 0
	var freight := Side.Freight.content(w) if load_type == 1 else -1
	if w._climb_dest != null and w._climb_kind == "ladder":
		if _rail_frame >= 0:
			var forward := -1 if _passing and _rail_slide > 0.0 else 1
			Side.transit(c,w,feet,H,forward,"pass" if _passing else "rung",_rail_frame,load_type,freight)
			return
		Side.draw(c, w, feet, H, 1, "carry_climb" if parcel else "climb", stride / 34.0, Vector2.INF, Vector2.INF, servings)
		return
	var watch = _watch(w)
	if w.pose == "work" and ((watch != null and watch.assigned(w)) or w.ai.state == CharacterAI.State.REPAIR):
		_fix(c, w, feet, watch)
		return
	if Stage.draw_worker(c, w, feet, H):
		return
	var action := "idle"
	if w.pose != "" or w.attacking:
		action = "attack" if w.attacking else w.pose
		if w.ai.state == CharacterAI.State.REFUEL: action = "refuel"
	elif parcel:
		if w.ai.state == CharacterAI.State.STORE:
			# Only show the box until actual handover. The STORE timer is owned by AI.
			action = "lower"
			t = clampf(1.0 - w.ai.timer / 0.35, 0.0, 1.0) * 0.54
		elif _taking_weight and w.moving:
			# The first stride raises the real bundle; the feet still walk
			# while the shoulders take the weight, even on a short trip.
			var frame := clampi(floori(_haul_distance * 8.0 / HAUL_STRIDE),0,7)
			Side.transit(c,w,feet,H,direction,"raise" if _creation else "heave",frame,load_type,freight)
			return
		elif _taking_weight and reaction == "lift" and age < 0.30:
			action = "proud" if _creation else "lift"
			t = age * 1.8
		else:
			action = "carry" if w.moving else "hold"
			if w.moving: t = (_haul_distance if _held else stride) / HAUL_STRIDE
	elif w.moving:
		if reaction == "turn" and age < 0.09:
			action = "turn"
			t = age * 5.5
		elif w.ai.retreating or w.current_speed() >= 150.0:
			action = "run"
			t = stride / (57.6 * 1.5)
		else:
			action = "walk"
			t = stride / WALK_STRIDE
			if reaction == "alert" and age < 0.92:
				action = "brace"
				t = fposmod(t,1.0)
			elif reaction == "salute" and age < 0.56:
				action = "salute"
				t = fposmod(t,1.0)
			elif _first_stride != "":
				action = _first_stride
	elif DURATION.has(reaction) and age < DURATION[reaction]:
		if _glance != 0: direction = _glance
		action = reaction
		t = age / float(DURATION[reaction])
	elif age < 0.56 and reaction not in ["","lift","salute"] and not DURATION.has(reaction):
		if _glance != 0: direction = _glance
		action = reaction
		t = age
	elif w.hp < 50.0:
		action = "hurt"
	elif w.hunger < 30.0:
		action = "hungry"
	elif w.fatigue >= 65.0:
		action = "tired"
	elif _stopped >= 0.2 and _phase not in ["warning","fault"] and Side.Freight.aboard(w):
		Side.at_ease(c,w,feet,H,direction,_own_time / OWN_SECONDS)
		return
	Side.draw(c, w, feet, H, direction, action, t, Vector2.INF, Vector2.INF, servings, false, freight)
