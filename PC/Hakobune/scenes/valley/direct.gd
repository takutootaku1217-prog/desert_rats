extends RefCounted
## Input for the valley visit only. Actions and deliveries stay with the expedition.
const DIR := {KEY_W:Vector2.UP, KEY_A:Vector2.LEFT, KEY_S:Vector2.DOWN, KEY_D:Vector2.RIGHT}
# A pile can land 56 px across a rock + 12 px below the standing point.
const NEAR := 60.0
const HOLD := 0.23
var field
var down := {}
var manual := false
var held_spot
var held_by
var press_age := 0.0
var formation_start := Vector2.INF

func _init(world) -> void:
	field = world

func release() -> void:
	down.clear()
	if not manual: return
	manual = false
	var j = field.encounter.job
	# Never give the automatic haul tick an empty path, even on a crew swap.
	if j.held:
		var previous_age: float = j.age
		field.resume_job(j)
		if j.held: j.age = previous_age
	else:
		j.idle()

func forget_hold(stop_work := false) -> void:
	if stop_work and held_by and held_by.target==held_spot and not held_by.held:
		held_by.idle()
	held_spot = null
	held_by = null
	press_age = 0.0

func reset() -> void:
	formation_start=Vector2.INF
	release()
	forget_hold(true)
	field.pressed = false
	field.dragged = false

func _allowed(j) -> bool:
	return not field.team.leaving(j) and not field.returning and not field.encounter.menu and not field.busy(j) and field.health(j)>FieldOperations.RETREAT_HP

func key(event: InputEventKey) -> bool:
	var code := event.physical_keycode if event.physical_keycode in DIR else event.keycode
	if not DIR.has(code): return false
	if not event.pressed:
		down.erase(code)
		if down.is_empty(): release()
		return true
	if event.echo or event.ctrl_pressed or event.meta_pressed or event.alt_pressed: return true
	var j = field.encounter.job
	if not _allowed(j): return true
	# A fresh movement key always takes Nezu. Nico's last order stays intact.
	if field.controlled!=j: field.select_crew(0)
	if not manual:
		field.team.duties[0]={}
		forget_hold(true)
		field.pressed = false
		field.dragged = false
		if j.target and j.target.hp>0: field.stop()
		field.cancel_pack_trip(j)
		j.target = null
		j.walk(field.Task.HAUL if j.held else field.Task.GO,PackedVector2Array())
		# Picking up has already completed. Do not replay the hand animation.
		if j.held: j.age = 0.1
		manual = true
	down[code] = DIR[code]
	return true

func _can_step(start: Vector2, to: Vector2, cart: bool) -> bool:
	var grid = field.paths
	if not grid.open(to): return false
	# Only the timber bridge carries the iron cart. The two north crossings
	# pass through the same open-water strip between the riverbanks.
	if cart and not grid.cart_allowed(to): return false
	# Same corner rule as the existing AStarGrid2D.
	if start.x!=to.x and start.y!=to.y:
		return grid.open(Vector2(start.x,to.y)) and grid.open(Vector2(to.x,start.y))
	return true

func move(dt: float) -> void:
	var j = field.encounter.job
	var axis := Vector2.ZERO
	for delta in down.values(): axis += delta
	var step := axis.normalized() * dt * (106.0 if j.held else 125.0)
	var cart: bool = (j.held!=null and j.held.item==field.ORE) or field.bag_for(j).count(field.ORE)>0
	var at: Vector2 = j.actor
	# Called at 60 Hz. One step is shorter than a navigation cell.
	if field.wind or field.tidal or field.grove: cart=j==field.relay.cart
	if _can_step(at,at+step,cart): j.actor += step
	elif _can_step(at,at+Vector2(step.x,0),cart): j.actor.x += step.x
	elif _can_step(at,at+Vector2(0,step.y),cart): j.actor.y += step.y
	if j.actor!=at: j.heading = field.Motion.heading(j.actor-at,j.heading)
	if not field.follow and field.zoom_index>0:
		var screen: Vector2 = field.to_global(j.actor)
		var safe := screen.clamp(Vector2(168,156),Vector2(1112,570))
		if safe!=screen: field._pan(field.position+safe-screen)

func nearest():
	var j = field.controlled
	var best
	var distance := NEAR
	for s in field.resources:
		if s.maximum or field.relay.orders.has(s) or s==field.worker.target or s==field.encounter.job.target: continue
		var d: float = j.actor.distance_to(s.pos)
		if d>distance: continue
		# No interaction across a wall or bank. The click path still decides
		# approach, reservation, hand contact and real inventory transfer.
		var clear := true
		for i in range(1,ceili(d),2):
			if not field.paths.open(j.actor.move_toward(s.pos,i)):
				clear = false
				break
		if clear:
			best = s
			distance = d
	return best

func interact() -> void:
	var c = field.encounter
	if c.can_offer():
		c.open_picker()
		return
	var j = field.controlled
	if j.held:
		release()
		return
	if not _allowed(j) or j.task==field.Task.PICK: return
	var s = nearest()
	if not s:
		field.notice("足元に拾える物がありません",1.3)
		return
	reset()
	field.order(s.rect().get_center())

func mouse(event: InputEventMouseButton) -> bool:
	if event.button_index==MOUSE_BUTTON_RIGHT:
		if event.pressed:
			if field.hud.over_ui(event.position):return true
			reset()
			if field.team.mask==field.team.BOTH:
				formation_start=event.position
			else:field.team.issue(field.to_local(event.position))
		elif formation_start!=Vector2.INF:
			var origin:=formation_start
			formation_start=Vector2.INF
			if field.hud.over_ui(event.position):return true
			if origin.distance_to(event.position)>8.:
				field.team.place_line(field.to_local(origin),field.to_local(event.position),true)
			else:field.team.issue(field.to_local(event.position))
		return true
	if event.button_index!=MOUSE_BUTTON_LEFT: return false
	if not event.pressed:
		var consumed: bool = held_by!=null
		forget_hold(true)
		return consumed
	if field.hud.over_ui(event.position): return false
	release()
	var p: Vector2 = field.to_local(event.position)
	var s = field.at(p)
	if s and s.maximum and s.art not in ["bedrock","rich"] and field.controlled==field.encounter.job:
		held_spot = s
	elif not field.defeated and not field.joined and p.distance_to(field.encounter.pos-Vector2(0,9))<25:
		held_spot = field.encounter
	return false

func tick(dt: float) -> void:
	if manual and not _allowed(field.encounter.job): release()
	if not held_spot or held_by: return
	if not field.pressed or field.dragged:
		forget_hold()
		return
	press_age += dt
	if press_age < HOLD: return
	var spot = held_spot
	var original = field.controlled
	field.pressed = false
	forget_hold()
	if spot==field.encounter:
		# Attacking commits to the usual automatic encounter, including on release.
		field.order(spot.pos-Vector2(0,9))
	elif field.resources.has(spot) and _allowed(original) and not original.held:
		if field.relay.orders.has(spot): return
		held_by = original
		held_spot = spot
		field.order(spot.rect().get_center())
		if original.target!=spot: forget_hold()
