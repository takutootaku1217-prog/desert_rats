extends RefCounted

const Rush := preload("rush.gd")
const HOME := Vector2(1004,592)
const STANCE := Vector2(852,592)
const HARD := Vector2(1096,608)
const CAMP := Vector2(164,548)
# Tuning only. No change to the main weapon, shield or food tables.
const MAX_HP := 100
# The hunter runs a separate melee clock. Only the contact frame does damage.
const STRIKE := 6
const INTERVAL := 0.55
const CONTACT := 0.15
const SWING := 0.33
const REACH := 32.0
const AUTO_AT := 0.88
enum Response { AUTO, EVADE, GUARD }
enum Attack { STRAIGHT, STAMPEDE, LEAP }
# Sorted by descending HP. Neither successful dodges nor meals advance these.
const ATTACKS := [
	{"above":70,"label":"直進","power":9,"guarded":2,"speed":Rush.SPEED},
	{"above":40,"label":"踏み込み","power":12,"guarded":3,"speed":575.0},
	{"above":0,"label":"跳びかかり","power":16,"guarded":4,"speed":500.0}]
# Feeding changes the follow-up, independently of the current HP-based rush.
# A pulse is one timed ground hit. Radii measure distance to a crew member’s feet.
enum Combo { NONE, SWEEP, DOUBLE, QUAKE }
const COMBOS := [
	{"name":"突進のみ","pulses":[]},
	{"name":"砂払い","pulses":[
		{"radius":52.0,"delay":0.60,"damage":3,"guarded":1}]},
	{"name":"二連震","pulses":[
		{"radius":54.0,"delay":0.50,"damage":2,"guarded":1},
		{"radius":60.0,"delay":0.40,"damage":3,"guarded":1}]},
	{"name":"跳躍大地震","pulses":[
		{"radius":60.0,"delay":0.64,"damage":3,"guarded":1},
		{"radius":70.0,"delay":0.58,"damage":4,"guarded":1}]}]
const PULSE_SHOW := 0.34
const CALM_TIME := 5.0
const REACTION_TIME := 1.0
const TRAINING_POINTS := 50
const DIG_TIME := 1.4
const TRAINED_DIG_TIME := 0.7
const STUN_TIME := 0.46
const SHOW_FOOD := 0.50
const FLIGHT := 0.42
const FAVORITE := GameData.Item.FOOD
const AVOID := GameData.Item.MEAT
# Trial gains per unit. FOOD is ordinary cooked food, not a premium variant.
const FOOD := {
	FAVORITE: {"label":"食料","base":16,"bonus":66},
	AVOID: {"label":"生肉","base":12,"bonus":45},
}
const KIT := [
	{"title":"槍＋軽装","windup":0.06,"push":12.0},
	{"title":"槍＋盾","windup":0.28,"push":3.0}]
enum Phase { WILD, APPROACH, WARN, RUN, STUN, WINDUP, PULSE, PRESSURE, FEED, REACT, RESET, FRIEND, DIG, DONE, DEFEATED }

var field
var phase := Phase.WILD
var pos := HOME
var job := preload("valley.gd").Job.new(CAMP,"ネズ吉")
var hunter: Vector2:
	get: return job.actor
	set(value): job.actor = value
var facing := 2
var direction := 6
var hunter_hp := 100.0
var hp := MAX_HP
var bond := 0
var prior_bond := 0
var shield := false
var selected := false
var menu := false
var food := -1
# One uncharged order per encounter. It never replaces a telegraphed move.
var queued_food := -1
var rest_after_meal := CALM_TIME
var skilled_points := 0
var pending_attack := false
var exit_after_meal := false
var fight_at := 0.0
var timer := 0.0
var elapsed := 0.0
var warning_start := 0.0
var hits := 0
var feeds := 0
var pulse_index := 0
var pulse_damage := 0
var pulse_worker_damage := 0
var lane: Rush
var route := PackedVector2Array()
var target_id := "hunter"
var step_left := -1.0
var dodge_to := Vector2.ZERO
var dodged := false
var knocked := ""
var outcome := ""
var pause_worker := false
var displaced := false
var ordinary := false
var cooldown := 0.0
var step_aside := false
var last_worker: Vector2
var response := Response.AUTO
var announced := -1
var recovery := 0.0
var swing := -1.0
var next_swing := 0.0
var last_hit := -1.0
var last_damage := 0
var closing_in := false

func _init(world) -> void:
	field = world
	last_worker = field.actor
	hunter_hp = field.main.workers[0].hp
	if field.defeated:
		hp = 0
		phase = Phase.DEFEATED
	elif field.joined:
		bond = 100
		phase = Phase.DONE if field.loosened else Phase.FRIEND
		pos = HARD-Vector2(36,0) if field.loosened else HOME


func attack_kind() -> int:
	# Never change a telegraphed move or its power under the player.
	if phase in [Phase.WARN,Phase.RUN] and announced>=0: return announced
	for i in ATTACKS.size():
		if hp*100 > MAX_HP*int(ATTACKS[i].above): return i
	return -1


func attack() -> Dictionary:
	var i := attack_kind()
	return ATTACKS[i] if i >= 0 else {}


func combo_level() -> int:
	if ordinary or field.joined: return Combo.NONE
	return mini(feeds,COMBOS.size()-1)


func combo() -> Dictionary:
	return COMBOS[combo_level()]


func pulse() -> Dictionary:
	return combo().pulses[pulse_index]


func kit() -> Dictionary:
	return KIT[int(shield)]


func change(next: Phase) -> void:
	phase = next
	timer = 0.0


func available(item: int) -> int:
	var n: int = field.main.warehouse_discard_available(item)
	return mini(n, field.main.food_for_eating()) if item == GameData.Item.FOOD else n


func disengage() -> void:
	pending_attack=false
	queued_food=-1
	if ordinary or phase in [Phase.WILD,Phase.FRIEND,Phase.DEFEATED,Phase.DONE,Phase.DIG]: return
	if phase in [Phase.FEED,Phase.REACT]:
		exit_after_meal=true
		return
	# Committed attacks keep their telegraph, travel and collision.
	if phase==Phase.APPROACH: route.clear()
	ordinary=true
	target_id="hunter"
	swing=-1
	if phase in [Phase.APPROACH,Phase.PRESSURE]:
		_resume_worker()
		change(Phase.RESET)

func start() -> void:
	if field.goat and field.goat.invited:
		field.notice("ネズ吉はイワヤギに対応中")
		return
	if field.team.leaving(job):
		field.notice("ネズ吉は退避中　仕事で復帰")
		return
	if field.returning or field.joined or field.defeated or menu: return
	if phase != Phase.WILD:
		# A click during a worker's encounter may not cancel its dash.
		if ordinary:
			pending_attack = true
			field.notice("突進後にネズ吉が向かいます")
		return
	if job.held:
		field.notice("ネズ吉は運搬中です　入庫後に攻撃できます")
		return
	if hunter_hp <= FieldOperations.RETREAT_HP:
		field.notice("ネズ吉は回復が必要です")
		return
	route = field._travel(job,STANCE)
	if route.is_empty():
		field.notice("岩棚へ向かう道がありません")
		return
	# Explicit attacks take priority and do not receive free damage time.
	if field.relay.remaining()>0:
		field.relay.hold_until = -1.0
		field.notice("攻撃の指示で足止めを解除")
	if field.relay.armed:
		field.relay.armed = false
		field.notice("攻撃を優先　罠は解除されました")
	if job.target and not field.relay.owns(job): field.team.pending[0]=job.target
	field.relay.detach(job)
	field.cancel_pack_trip(job)
	job.idle()
	selected = true
	ordinary = false
	change(Phase.APPROACH)
	print("VALLEY start attack at=",elapsed," hunter_hp=",hunter_hp," food=",available(FAVORITE))


func begin_warning(id: String) -> void:
	if hp <= 0: return
	pulse_index = 0
	response = Response.AUTO
	announced = attack_kind()
	target_id = id
	var to: Vector2 = hunter if id == "hunter" else field.actor
	lane = Rush.new(field.paths,pos,to)
	# Keep alternating runs on the open strip even after blocking pushes
	# the combatants a few pixels. The red band uses this same endpoint.
	if id=="hunter" and absf(lane.axis.y)<0.001:
		var edge := HOME.x if lane.axis.x>0 else HOME.x-Rush.RANGE
		lane.distance = minf(lane.distance,absf(edge-pos.x))
	direction = field.Motion.heading(lane.axis)
	if id == "hunter": facing = field.Motion.heading(-lane.axis)
	dodge_to = Vector2.ZERO
	step_left = -1
	knocked = ""
	dodged = false
	pause_worker = lane.threatens(field.actor)
	change(Phase.WARN)
	warning_start = elapsed
	print("VALLEY warn ",elapsed," hp=",hp," move=",attack().label," power=",attack().power," end=",lane.tip()," feeds=",feeds," combo=",combo_level())


func can_intervene() -> bool:
	return not ordinary and response==Response.AUTO and phase in [Phase.WARN,Phase.WINDUP]


func guarding() -> bool:
	if ordinary or phase not in [Phase.WARN,Phase.RUN,Phase.STUN,Phase.WINDUP,Phase.PULSE]: return false
	return response==Response.GUARD or (shield and response==Response.AUTO and (phase!=Phase.WARN or timer>=AUTO_AT))


func defend() -> void:
	if not can_intervene(): return
	response = Response.GUARD
	swing = -1
	step_left = -1
	outcome = "防御中"
	print("VALLEY guard at=",elapsed," phase=",Phase.keys()[phase])


func evade() -> void:
	if ordinary:
		_auto_step()
		return
	if not can_intervene(): return
	if phase==Phase.WARN:
		if step_left<0 and not dodged: _auto_step()
		if step_left<0 and not dodged:
			defend()
			return
	response = Response.EVADE
	swing = -1
	print("VALLEY evade at=",elapsed," phase=",Phase.keys()[phase])


func _auto_step() -> void:
	if phase != Phase.WARN or step_left >= 0 or dodged: return
	var p: Vector2 = hunter if target_id == "hunter" else field.actor
	if not lane.threatens(p): return
	dodge_to = lane.evade(field.paths,p)
	if dodge_to == p:
		outcome = "足場なし・構え"
		return
	step_left = float(kit().windup) if target_id == "hunter" else 0.08
	outcome = "横へ回避"


func _step_side(dt: float) -> void:
	if step_left < 0 or dodged: return
	step_left = maxf(0,step_left-dt)
	if step_left > 0: return
	if target_id == "hunter":
		hunter = hunter.move_toward(dodge_to,dt*178)
		dodged = hunter == dodge_to
	else:
		field.actor = field.actor.move_toward(dodge_to,dt*178)
		displaced = true
		dodged = field.actor == dodge_to


func _move_hunter(dt: float) -> bool:
	var budget := dt*156
	while not route.is_empty() and budget>0:
		var dest := route[0]
		var distance := dest.distance_to(hunter)
		facing = field.Motion.heading(dest-hunter,facing)
		hunter = hunter.move_toward(dest,budget)
		budget -= distance
		if hunter.is_equal_approx(dest): route.remove_at(0)
	return route.is_empty()


func _push(p: Vector2, vector: Vector2, radius: float) -> Vector2:
	var dest := p+vector
	if Rush.clear_at(field.paths,dest,radius): return dest
	return p


func _impact(id: String) -> void:
	knocked = id
	if not id.is_empty():
		hits += 1
		if id == "worker": pause_worker = true
		var victim: Vector2 = hunter if id == "hunter" else field.actor
		var away := pos.direction_to(victim)
		if away == Vector2.ZERO: away = lane.axis
		var block := id == "hunter" and guarding()
		var damage: int = attack().guarded if block else attack().power
		if block and response==Response.GUARD:
			damage += -1 if shield else 1
		var shove: float = KIT[1 if block else 0].push
		# At a moving contact put both circles back on the touching plane.
		if victim.distance_to(pos) < Rush.RADIUS+Rush.BODY:
			victim = pos+away*(Rush.RADIUS+Rush.BODY)
		victim = _push(victim,away*shove,Rush.BODY)
		pos = _push(pos,-away*8,Rush.RADIUS)
		if id == "hunter":
			hunter = victim
			hunter_hp = maxf(0.0,hunter_hp-damage)
			field.main.workers[0].hp = hunter_hp
		else:
			field.actor = victim
			displaced = true
			var worker = field.main.workers[1]
			worker.hp = maxf(0,worker.hp-damage)
		outcome = ("防御" if block else "命中")+"  −"+str(damage)
	elif lane.wall:
		pos = _push(pos,-lane.axis*7,Rush.RADIUS)
		outcome = "岩壁で停止"
	else:
		outcome = "突進回避　追撃に注意" if combo_level()>0 else "回避成功"
	print("VALLEY stop ",elapsed," first=",id," at=",lane.center()," hits=",hits," hunter_hp=",hunter_hp)
	change(Phase.STUN)


func _resume_worker() -> void:
	pause_worker = false
	if displaced:
		field.resume_job()
	displaced = false


func _next_attack() -> void:
	if ordinary or hunter_hp <= FieldOperations.RETREAT_HP:
		queued_food = -1
		change(Phase.RESET)
	elif pulse_index < combo().pulses.size():
		facing = field.Motion.heading(pos-hunter,facing)
		direction = field.Motion.heading(hunter-pos,direction)
		change(Phase.WINDUP)
		print("VALLEY ring at=",elapsed," n=",pulse_index+1," feeds=",feeds)
	else:
		# Recovery varies by the committed move, independently of attack speed.
		var delay: float = [1.12,1.68,1.80][announced]
		# The insect recovers more quickly after the second meal.
		if combo_level()>=Combo.DOUBLE: delay *= 0.77
		_pressure(delay)


func in_pulse(foot: Vector2) -> bool:
	var distance := pos.distance_to(foot)
	if distance > pulse().radius: return false
	# Do not damage someone on the other side of solid terrain.
	for i in range(2,ceili(distance),2):
		if not field.paths.open(pos.move_toward(foot,i)): return false
	return true


func _strike_ground() -> void:
	# Sample the positions once at impact, never while drawing the expanding ring.
	var wave := pulse()
	pulse_damage = 0
	pulse_worker_damage = 0
	if hunter_hp > FieldOperations.RETREAT_HP and in_pulse(hunter):
		pulse_damage = wave.guarded if guarding() else wave.damage
		hunter_hp = maxf(0,hunter_hp-pulse_damage)
		field.main.workers[0].hp = hunter_hp
	var worker = field.main.workers[1]
	if worker.hp > FieldOperations.RETREAT_HP and in_pulse(field.actor):
		pulse_worker_damage = wave.damage
		worker.hp = maxf(0,worker.hp-pulse_worker_damage)
		if worker.hp <= FieldOperations.RETREAT_HP: field.resume_job()
	outcome = combo().name + ("　−%d" % pulse_damage if pulse_damage else "　範囲外")
	print("VALLEY pulse feeds=",feeds," combo=",combo_level()," n=",pulse_index+1,
			" dodged=",dodged," distance=",snappedf(pos.distance_to(hunter),0.1),
			" radius=",wave.radius," damage=",pulse_damage," worker=",pulse_worker_damage," hunter_hp=",hunter_hp)
	change(Phase.PULSE)


func _pressure(seconds: float) -> void:
	recovery = seconds
	response = Response.AUTO
	knocked = ""
	step_left = -1
	change(Phase.PRESSURE)


func _position(dt: float, wait_outside := false) -> bool:
	# Close from either side without crossing the target. A manual sidestep
	# also waits clear of every ripple instead of chasing into the landing.
	var side := 1 if hunter.x>=pos.x else -1
	var gap := REACH
	if wait_outside and combo_level()>0:
		gap = float(combo().pulses.back().radius)+6.0
	var dest := pos+Vector2(side*gap,0)
	var point := hunter.move_toward(dest,dt*156)
	if not Rush.clear_at(field.paths,point,Rush.BODY): return false
	closing_in = point!=hunter
	hunter = point
	facing = field.Motion.heading(pos-hunter,facing)
	return hunter.is_equal_approx(dest)


func _attack_in_range(dt: float) -> void:
	if not _position(dt):
		swing = -1
		return
	if queued_food>=0:
		# Resume in range only after the rush, stun and every committed pulse.
		if phase==Phase.PRESSURE:
			var item := queued_food
			queued_food = -1
			_throw(item)
		return
	if swing<0:
		if next_swing>elapsed+0.000001: return
		next_swing = elapsed+INTERVAL
		swing = 0
	var before := swing
	swing += dt
	if before < CONTACT and swing>=CONTACT:
		last_damage = mini(STRIKE,hp)
		last_hit = elapsed
		hp -= last_damage
		print("VALLEY jab at=",snappedf(elapsed,0.001)," phase=",Phase.keys()[phase]," gap=",snappedf(hunter.distance_to(pos),0.1)," damage=",last_damage," hp=",hp)
		if hp==0:
			swing = -1
			queued_food = -1
			_resume_worker()
			change(Phase.DEFEATED)
			field.drop_bug_loot(pos)
			print("VALLEY defeated at=",elapsed," fight_s=",snappedf(elapsed-fight_at,0.001)," stock=",available(FAVORITE)," hp=",hunter_hp)
			return
	if swing>=SWING: swing = -1


func calm_duration() -> float:
	return REACTION_TIME if field.joined else rest_after_meal


func can_offer() -> bool:
	if ordinary or field.joined or field.returning or queued_food>=0: return false
	if hp<=0 or hp>=MAX_HP or hunter_hp<=FieldOperations.RETREAT_HP: return false
	return phase in [Phase.PRESSURE,Phase.WARN,Phase.RUN,Phase.STUN,Phase.WINDUP,Phase.PULSE]


func wait_for_gap() -> bool:
	return phase!=Phase.PRESSURE or closing_in


func missing_fraction() -> float:
	return 1.0 - float(hp)/MAX_HP


func preview(item: int) -> int:
	# A continuous curve, rounded once. A pending throw holds the attacker's
	# swing, so HP is stable even when a dash or follow-up must resolve first.
	if hp<=0 or hp>=MAX_HP: return bond
	var missing := missing_fraction()
	var extra := roundi(FOOD[item].bonus * missing * missing)
	return mini(100, bond + int(FOOD[item].base) + extra)


func bonus_points(item: int) -> int:
	# Only progress above the base amount actually credited counts for training.
	return maxi(0, preview(item) - bond - int(FOOD[item].base))


func open_picker() -> void:
	if menu or not can_offer(): return
	menu = true
	print("VALLEY menu at=",elapsed," phase=",Phase.keys()[phase]," hp=",hp," bond=",bond,
			" to=",preview(FAVORITE)," stock=",field.warehouse.count(FAVORITE)," x=",pos.x)


func cancel_picker() -> void:
	if not menu: return
	menu = false
	print("VALLEY cancel at=",elapsed," bond=",bond," stock=",field.warehouse.count(FAVORITE))


func choose(item: int) -> void:
	if not menu or not can_offer() or not FOOD.has(item) or available(item)<1: return
	menu = false
	# Stop only the hunter's next swing. The enemy's warning and response
	# controls remain live. HP cannot drift between the preview and landing.
	swing = -1
	if wait_for_gap():
		queued_food = item
		print("VALLEY queued at=",elapsed," phase=",Phase.keys()[phase]," hp=",hp," item=",item)
	else:
		_throw(item)


func _throw(item: int) -> void:
	if not can_offer() or available(item)<1:
		field.notice("餌が足りません")
		return
	food = item
	change(Phase.FEED)
	print("VALLEY throw at=",elapsed," hp=",hp," bond=",bond," to=",preview(item))


func _land() -> void:
	if phase!=Phase.FEED or timer<SHOW_FOOD+FLIGHT-0.000001 or field.joined: return
	# Work orders or meal claims may have changed since selection. Never
	# reward a failed debit.
	if available(food)<1 or not field.main.storage.take_item(food):
		field.notice("餌が足りません")
		_pressure(1.30)
		return
	var extra := bonus_points(food)
	skilled_points += extra
	prior_bond = bond
	bond = preview(food)
	var received_hp := hp
	rest_after_meal = lerpf(CALM_TIME, REACTION_TIME, missing_fraction())
	hp = MAX_HP
	feeds += 1
	outcome = ("好物" if food == FAVORITE else "苦手")+"  ＋"+str(bond-prior_bond)
	if bond == 100:
		field.joined = true
		field.trained = skilled_points>=TRAINING_POINTS
	print("VALLEY land ",food," count=",feeds," stock=",field.warehouse.count(food)," bond=",bond," hp=",hp,
			" received_hp=",received_hp," gain=",bond-prior_bond," fight_s=",snappedf(elapsed-fight_at,0.001),
			" hunter_hp=",hunter_hp," worker_hp=",field.main.workers[1].hp," joined=",field.joined,
			" bonus=",extra," training=",skilled_points," trained=",field.trained)
	change(Phase.REACT)


func dig() -> void:
	if phase != Phase.FRIEND or field.loosened: return
	step_aside = pos.x < hunter.x
	route = field.paths.route(pos,HARD-Vector2(36,0))
	if not route.is_empty(): change(Phase.DIG)


# Zooming out may dismiss a passive inspection, never a pending intervention.
func can_fold() -> bool:
	return selected and not menu and phase in [Phase.WILD,Phase.FRIEND,Phase.DONE,Phase.DEFEATED]


func _reset(dt: float) -> void:
	if not ordinary and hunter_hp>FieldOperations.RETREAT_HP:
		_pressure(1.30)
		return
	# Leave the charging line clear while a missed rush returns past the hunter.
	if not ordinary and pos.x < STANCE.x + 24 and (step_aside or pos.x < hunter.x):
		step_aside = true
		hunter = hunter.move_toward(STANCE + Vector2(0,30),dt*136)
		if hunter.y < STANCE.y + 25: return
	else:
		step_aside = false
	direction = field.Motion.heading(HOME-pos,direction)
	pos = pos.move_toward(HOME,dt*132)
	if not ordinary and not step_aside:
		hunter = hunter.move_toward(STANCE,dt*136)
	if pos != HOME or (not ordinary and hunter != STANCE): return
	if ordinary:
		cooldown = 6.0
		selected = false
		change(Phase.WILD)
		if target_id=="hunter" or knocked=="hunter":
			field.resume_job(job)
		if pending_attack:
			pending_attack = false
			start()
	else:
		hp = MAX_HP
		route = field._travel(job,CAMP)
		field.notice("ネズ吉は舟へ　体力を回復")
		change(Phase.WILD)


func tick(dt: float) -> void:
	if menu or field.returning: return
	closing_in = false
	elapsed += dt
	timer += dt
	var last_hunter := hunter
	var worker_from := last_worker
	last_worker = field.actor
	match phase:
		Phase.WILD:
			cooldown -= dt
			if not route.is_empty() and _move_hunter(dt) and field.bag_for(job).total():
				field._deposit_pack(job)
			if hunter.distance_to(HOME)<120 and cooldown<=0 and hunter.x<HOME.x and hunter_hp>FieldOperations.RETREAT_HP and job.task!=field.Task.IDLE:
				if field.relay.intercept(): return
				ordinary = true
				selected = true
				begin_warning("hunter")
			elif field.actor.distance_to(HOME) < 120 and cooldown <= 0 and field.actor.x < HOME.x and field.main.workers[1].hp > FieldOperations.RETREAT_HP:
				if field.relay.intercept(): return
				ordinary = true
				selected = true
				begin_warning("worker")
		Phase.APPROACH:
			if _move_hunter(dt):
				fight_at = elapsed
				print("VALLEY combat at=",elapsed," hp=",hp," hunter_hp=",hunter_hp," worker_hp=",field.main.workers[1].hp)
				_pressure(2.10)
		Phase.PRESSURE:
			direction = field.Motion.heading(hunter-pos,direction)
			_attack_in_range(dt)
			if phase==Phase.PRESSURE and timer>=recovery and not closing_in:
				begin_warning("hunter")
		Phase.WARN:
			if lane.threatens(field.actor): pause_worker = true
			if not ordinary and response==Response.AUTO and timer<AUTO_AT:
				_attack_in_range(dt)
				if phase==Phase.DEFEATED: return
			elif timer>=AUTO_AT and response==Response.AUTO:
				swing = -1
				if not shield or target_id=="worker": _auto_step()
			_step_side(dt)
			if timer+0.000001 >= Rush.WARNING:
				print("VALLEY dash warning=",elapsed-warning_start)
				change(Phase.RUN)
		Phase.RUN:
			_step_side(dt)
			var hit := lane.step(dt,{"worker":[worker_from,field.actor],"hunter":[last_hunter,hunter]},attack().speed)
			pos = lane.center()
			if hit != "" or lane.progress >= lane.distance:
				_impact(hit)
		Phase.STUN:
			if not ordinary and knocked=="" and response!=Response.GUARD:
				_position(dt,response==Response.EVADE)
			if timer >= STUN_TIME:
				_resume_worker()
				_next_attack()
		Phase.WINDUP:
			if response!=Response.GUARD and (knocked!="hunter" or response==Response.EVADE): _position(dt,response==Response.EVADE)
			if timer+0.000001 >= pulse().delay: _strike_ground()
		Phase.PULSE:
			if timer+0.000001 >= PULSE_SHOW:
				pulse_index += 1
				_next_attack()
		Phase.FEED:
			if timer+0.000001 >= SHOW_FOOD+FLIGHT: _land()
		Phase.REACT:
			if timer+0.000001 >= calm_duration():
				if exit_after_meal and not field.joined:
					ordinary=true
					target_id="hunter"
				exit_after_meal=false
				change(Phase.FRIEND if field.joined else Phase.RESET)
		Phase.RESET:
			_reset(dt)
		Phase.DIG:
			if step_aside:
				hunter = hunter.move_toward(STANCE+Vector2(0,32),dt*136)
				if hunter.y < STANCE.y+31: return
			if not route.is_empty():
				var dest := route[0]
				if step_aside and pos.x < STANCE.x+26:
					dest = Vector2(STANCE.x+26,592)
				direction = field.Motion.heading(dest-pos,direction)
				pos = pos.move_toward(dest,dt*114)
				if pos == dest:
					if step_aside and pos.x == STANCE.x+26:
						route = field.paths.route(pos,HARD-Vector2(36,0))
						step_aside = false
					else:
						route.remove_at(0)
				timer = 0
			elif timer+0.000001 >= (TRAINED_DIG_TIME if field.trained else DIG_TIME):
				field.loosened = true
				field.loosen()
				print("VALLEY rock loosened seconds=",snappedf(timer,0.001))
				change(Phase.DONE)
