extends RefCounted
## Player encounters in the valley. Predation uses separate prey and states.
## The lane is locked once, when the painted warning first appears.
const Lane := preload("../valley/rush.gd")
const Sites := preload("forage.gd")
const GOAT_RUN := 152.0
const LEAP := 126.0
const GOAT_SPEED := 272.0
const LEAP_SPEED := 298.0
const BITE := 4.0
const RAM := 6.0
const SNOUT := 23.0
const JAWS := 21.0
const ROCK_RADIUS := 13.0
const FRIEND_FOOD_GAIN := 32
# The asymmetric silhouettes matter more here than distance between feet.
# A long neck below one worker can completely cover the other worker.
const FLANKS := [Vector2(76,18),Vector2(76,53),Vector2(0,82),Vector2(76,-32),
	Vector2(104,12),Vector2(0,-84),Vector2(38,91),Vector2(99,-41),Vector2(55,-82)]

static func _body(m:Dictionary,p:Vector2)->Rect2:
	var sz:Vector2=(Vector2(100,94) if m.kind=="neck" else Vector2(56,58))*m.size
	return Rect2(p-Vector2(sz.x*.5,sz.y-7),sz).grow(4.)

static func _space(w,m:Dictionary,p:Vector2)->bool:
	var f=w.f
	var body:=_body(m,p)
	if body.intersects(Sites.View.ship_rect(f.BASE-Vector2(60,6))):return false
	if body.intersects(Rect2(f.BASE+Vector2(28,-47),Vector2(48,48))):return false
	for c in f.crew:
		if body.intersects(Rect2(c.pos-Vector2(21,64),Vector2(42,76))):return false
	if "boxes" in f:
		for box in f.boxes:
			if body.intersects(Rect2(box.pos-Vector2(23,59),Vector2(46,65))):return false
	for id in w.companions:
		if id==m.id:continue
		var other:Dictionary=w.all[id]
		if other.has("stand") and body.intersects(_body(other,other.stand)):return false
	return true

static func _brush(f,body:Rect2)->bool:
	if not "nodes" in f or not f.nodes:return false
	for k in f.nodes.nearby(body.grow(116.)):
		var site:Dictionary=f.nodes.all[k]
		if site.empty or (site.art not in Sites.TREES and site.art not in Sites.MINES):continue
		if body.intersects(f.nodes.rect(k)):return true
	return false

static func _choose(w,m:Dictionary,leader:Vector2,i:int,entry:bool)->Vector2:
	var side:=1. if i==1 else -1.
	var second:=Vector2.INF
	for step in FLANKS:
		var offset:Vector2=step
		if m.kind=="neck":
			if offset.x!=0.:offset.x=maxf(108.,offset.x)
			if offset.y>64.:offset.y+=36.
		for sign_x in [side,-side]:
			if sign_x!=side and offset.x==0.:continue
			var p:=leader+Vector2(offset.x*sign_x,offset.y)
			if not _space(w,m,p) or not clear(w.f,leader,p):continue
			if not entry and not clear(w.f,m.pos,p):continue
			if not _brush(w.f,_body(m,p)):return p
			if second==Vector2.INF:second=p
	if second!=Vector2.INF:return second
	# A large group or several constructed crates can fill the first ring.
	for ring in range(2,6 if entry else 3):
		for j in 12:
			var p:=leader+Vector2.from_angle(TAU*j/12.)*float(84*ring)
			if _space(w,m,p) and clear(w.f,leader,p) and (entry or clear(w.f,m.pos,p)):return p
	return leader

static func arrive(w)->void:
	for k in w.companions:
		var m:Dictionary=w.all[k]
		var i:int=m.escort if m.escort>=0 else (w.f.active if "active" in w.f else 0)
		var leader:Vector2=w.f.crew[i].pos
		m.pos=_choose(w,m,leader,i,true)
		m.stand=m.pos
		m.anchor=leader
		m.print_at=m.pos
		w._face(m,m.pos.direction_to(leader))

static func rally_point(w,m:Dictionary,leader:Vector2)->Vector2:
	# Follow a common path in narrow passages. Reserve the last few steps
	# per animal, never making it cross a wall or squeeze into a full slot.
	# An outer ring may already be occupied on arrival by a large pack.
	# Keep that place while the crew stands still, even beyond normal range.
	if m.pos.distance_squared_to(leader)>188.*188. and (not m.has("stand") or m.anchor.distance_squared_to(leader)>=24.*24.):
		m.erase("stand")
		return leader
	if m.has("stand") and w.f.clock<m.get("check_stand",0.) and leader==m.get("stand_by",Vector2.INF):
		return m.stand
	m.check_stand=w.f.clock+.24
	m.stand_by=leader
	if m.has("stand") and m.get("anchor",leader).distance_squared_to(leader)<24.*24.:
		if _space(w,m,m.stand) and clear(w.f,leader,m.stand) and clear(w.f,m.pos,m.stand):return m.stand
	var i:int=m.escort if m.escort>=0 else w.f.active
	var spot:=_choose(w,m,leader,i,false) if clear(w.f,m.pos,leader) else leader
	m.anchor=leader
	if spot==leader:m.erase("stand")
	else:m.stand=spot
	return spot

static func signal_fruit(w,m: Dictionary) -> void:
	# Don't disclose anything remote or unobserved. Point the nose at a
	# reachable ripe bush while together; allow another ping after regrowth.
	var field=w.f
	if field.clock<m.get("fruit_scan",0.) or not "nodes" in field or not field.nodes:return
	# A competing discovery can interrupt the first scan after a long walk.
	# Retry at the end of the banner, without rounding up to another scan.
	var available:=maxf(.6,maxf(w.report_at,field.reported_at+2.8))
	if field.clock<available:
		m.fruit_scan=available
		return
	m.fruit_scan=field.clock+1.2
	if not field.visible_at(m.pos):return
	var nearest: int=-1
	var r2:=232.*232.
	for k in field.nodes.nearby(Rect2(m.pos-Vector2.ONE*232,Vector2.ONE*464)):
		var site:Dictionary=field.nodes.all[k]
		if site.empty or not site.known or site.art not in ["fruit","bower"]:continue
		if site.art=="bower" and not field.creel:continue
		var d2:float=site.pos.distance_squared_to(m.pos)
		if d2>=r2 or not field.visible_at(site.pos) or not clear(field,m.pos,site.pos):continue
		# Match the crew planner, including Shift-queued work on either worker.
		if field.jobs._scheduled(0,k) or field.jobs._scheduled(1,k):continue
		nearest=k
		r2=d2
	if nearest<0:return
	var bush:Dictionary=field.nodes.all[nearest]
	w._face(m,m.pos.direction_to(bush.pos))
	# Changing a reservation can bring the same ripe patch back into focus.
	# Keep one cycle per pointed patch for this outing, never in the save.
	if w.fruit_hints.get(nearest,-1)==bush.cycle:return
	if field.clock<m.get("fruit_ready",0.):return
	# The strip can still be showing tracks. Only retire an accepted tip.
	if not field.report("ノッポクビの鼻先に赤実 ×%d"%bush.amount,bush.pos):return
	w.fruit_hints[nearest]=bush.cycle
	m.fruit_ready=field.clock+18.
	w.report_at=field.clock+2.8

static func clear(field, a: Vector2, b: Vector2) -> bool:
	# A different view through the cave roof is not a combat shortcut.
	var t = field.terrain
	return t.walkable(a,-1) and t.walkable(b,-1) and t.in_sight(a,b) and t._clear(a,b,0)

static func _solid_rock(site: Dictionary) -> bool:
	return not site.empty and site.art in Sites.MINES

static func clip_rocks(w, m: Dictionary, lane: Lane) -> void:
	if not "nodes" in w.f or not w.f.nodes: return
	var r := Lane.RADIUS + ROCK_RADIUS
	var region := Rect2(lane.origin,lane.tip()-lane.origin).abs().grow(r)
	# Query spatial bins only at commitment, not for each pixel of travel.
	for k in w.f.nodes.nearby(region):
		var n: Dictionary = w.f.nodes.all[k]
		if not _solid_rock(n): continue
		var v: Vector2 = n.pos - lane.origin
		var forward := lane.axis.dot(v)
		if forward <= 0.: continue
		var off := lane.axis.cross(v)
		if absf(off) >= r: continue
		var contact := maxf(0., forward - sqrt(r*r-off*off))
		if contact >= lane.distance: continue
		lane.distance = contact
		lane.wall = true
		m.rock = k

static func warn(w,m: Dictionary,p: Vector2) -> void:
	m.crashed = false
	m.rock = -1
	m.lane = null
	m.contact_frame = -1
	var d: float = m.pos.distance_to(p)
	if m.kind == "neck":
		# The nose follows the warning circle, never a moving player.
		m.dest = m.pos.move_toward(p,44.*m.size)
		m.radius = 24.
		w._change(m,"warn",1.1)
	elif m.kind == "glider" and d <= SNOUT*m.size + JAWS - 1.:
		# If the stationary jaws can already reach the target, a sweep
		# would end before the wings can open. Keep the old bite geometry.
		m.dest = m.pos.move_toward(p,SNOUT*m.size)
		m.radius = JAWS
		w._change(m,"warn",.76)
	else:
		var lane := Lane.new(w,m.pos,p)
		var limit := GOAT_RUN if m.kind == "goat" else minf(LEAP,d+17.)
		if lane.distance > limit:
			lane.distance = limit
			lane.wall = false
		clip_rocks(w,m,lane)
		if m.kind == "glider":
			# Aim the airborne key pose at first disc contact, not the
			# far end of the warning. A dodge doesn't move that mark.
			m.leap_peak = d - Lane.RADIUS - Lane.BODY
		m.lane = lane
		m.dest = lane.tip()
		w._change(m,"warn",1.2 if m.kind == "goat" else .88)

static func _mark_contact(m:Dictionary)->void:
	# Render metadata only. Damage stays on the swept or timed hit below.
	m.contact_frame = Engine.get_process_frames()
	m.contact_face = m.facing
	if m.state=="thrust": m.contact_at = m.timer

static func _recover(w,m: Dictionary,hit: int) -> void:
	var lane: Lane = m.lane
	if hit >= 0:
		var amount := 0. if m.kind == "neck" else (RAM if m.kind == "goat" else BITE)
		w.f.hurt(hit,amount*m.power,m.pos)
		if OS.is_debug_build():
			print("ENCOUNTER contact ",m.id," ",m.kind," crew=",hit," damage=",amount*m.power," t=",snappedf(w.f.clock,.01))
	# Breaking cover while a charge is winding up never lengthens its telegraph.
	# The animal simply stops at the painted tip without colliding with thin air.
	elif m.kind == "goat" and lane and lane.wall:
		m.crashed = m.rock < 0 or _solid_rock(w.f.nodes.all[m.rock])
		if m.crashed and OS.is_debug_build():
			print("ENCOUNTER rock ",m.id," site=",m.rock," pos=",m.pos," t=",snappedf(w.f.clock,.01))
	if lane and (hit>=0 or m.crashed): _mark_contact(m)
	m.chain += 1
	w._change(m,"stun",1.7 if m.crashed else (.79 if m.kind=="glider" else .72))
	if m.kind == "glider":
		# A short lateral bound leaves space to run past. Never cross a ledge.
		var axis: Vector2 = m.pos.direction_to(w.f.crew[m.target].pos)
		if axis.is_zero_approx(): axis=Vector2.RIGHT
		var out: Vector2 = axis.orthogonal() * (-1. if m.id%2 else 1.) * 30. - axis * 13.
		m.dest = m.pos
		for side in [out,-out-axis*26.]:
			if w.f.terrain.melee_clear(m.pos,m.pos+side):
				m.dest = m.pos + side
				break

static func _rush(w,m: Dictionary,dt: float) -> void:
	var lane: Lane = m.lane
	var bodies := {}
	for i in w.f.crew.size():
		if w.f.jobs.intangible(i) or w.f.crew[i].hp<=0: continue
		var p: Vector2 = w.f.crew[i].pos
		if p.distance_squared_to(m.pos)>40.*40. or not w.f.terrain.melee_clear(m.pos,p): continue
		bodies[str(i)] = [w.previous[i],p]
	var speed := GOAT_SPEED if m.kind == "goat" else LEAP_SPEED
	var actor := lane.step(dt,bodies,speed)
	var end := lane.center()
	if not w.f.terrain.melee_clear(m.pos,end):
		# Water rose between the warning and this frame. Stop short.
		lane.wall = false
		_recover(w,m,-1)
		return
	var travelled: Vector2 = end-m.pos
	m.stride += Vector2(travelled.x/16.,travelled.y/9.033).length()/m.size
	m.pos = end
	w._tracks(m)
	if actor != "" or lane.distance<=lane.progress:
		_recover(w,m,int(actor) if actor!="" else -1)

static func _within_snout(m: Dictionary,p: Vector2) -> bool:
	# A warning locked at point-blank range may extend behind the animal.
	# Crossing behind its head evades the strike, even inside the radius.
	var axis: Vector2 = m.dest-m.pos
	if axis.is_zero_approx(): axis = Vector2.DOWN.rotated(-PI*.25*m.facing)
	return m.dest.distance_squared_to(p)<=m.radius*m.radius and axis.dot(p-m.pos)>=0.

static func _commit(w,m: Dictionary,dt: float) -> void:
	var lane: Lane = m.lane
	var cue: float = m.duration-.38
	if m.timer>=cue and m.timer-dt<cue:
		for i in w.f.crew.size():
			var actor: Dictionary = w.f.crew[i]
			if m.kind=="neck" and actor.policy not in ["無抵抗","逃げろ"]: continue
			if (lane.threatens(actor.pos) if lane else _within_snout(m,actor.pos)) and w.f.terrain.melee_clear(m.pos,actor.pos):
				w.f.tactics.respond(i,m)
	if m.timer+.000001<m.duration: return
	if lane:
		var speed := GOAT_SPEED if m.kind=="goat" else LEAP_SPEED
		w._change(m,"rush",maxf(.04,lane.distance/speed))
	else:
		w._change(m,"thrust",.62 if m.kind=="neck" else .36)

static func _thrust(w,m: Dictionary,dt: float) -> void:
	if m.timer>=m.duration*.5 and m.timer-dt<m.duration*.5:
		var from_target: int = m.target
		var order:=range(w.f.crew.size())
		order.erase(from_target)
		order.push_front(from_target)
		for i in order:
			var p: Vector2 = w.f.crew[i].pos
			if not _within_snout(m,p) or w.f.crew[i].hp<=0 or w.f.jobs.intangible(i): continue
			if not w.f.terrain.melee_clear(m.pos,p): continue
			_mark_contact(m)
			if m.kind=="neck":
				w.f.hurt(i,0.,m.pos)
			else:
				w.f.hurt(i,BITE*m.power,m.pos)
			if OS.is_debug_build():
				print("ENCOUNTER touch ",m.id," ",m.kind," crew=",i," t=",snappedf(w.f.clock,.01))
			break
	if m.timer>=m.duration: _recover(w,m,-1)

static func _after(w,m: Dictionary,p: Vector2,dt: float) -> void:
	if m.kind=="glider" and m.timer>.12 and m.timer<.4 and m.pos.distance_squared_to(m.dest)>1.:
		w._travel(m,m.dest,142.,dt)
	if m.timer < m.duration: return
	if m.kind=="neck":
		w._withdraw(m)
		m.cool = 15.
		return
	if m.kind=="glider" and m.hp>.38*m.max_hp and not w.f.returning:
		var cap: int = 3 if m.temper=="執念深い" else (1 if m.temper=="慎重" else 1+m.id%2)
		var d: float = m.pos.distance_to(p)
		if m.chain < cap and d < 184. and w.f.terrain.melee_clear(m.pos,p) and w.f.crew[m.target].hp>0:
			w._change(m,"chase",1.7)
			return
	w._flee(m,p)
	m.cool = 9. if m.kind=="glider" else 6.

static func fight(w,m: Dictionary,dt: float,p: Vector2) -> void:
	match m.state:
		"warn": _commit(w,m,dt)
		"rush": _rush(w,m,dt)
		"thrust": _thrust(w,m,dt)
		"stun": _after(w,m,p,dt)
		_:
			var reach := 67. if m.kind=="goat" else (54. if m.kind=="neck" else 112.)
			var d: float = m.pos.distance_to(p)
			if m.hp<=.38*m.max_hp:
				w._flee(m,p)
				m.cool=9.
			elif w.f.returning or w.f.crew[m.target].hp<=0 or d>m.pursuit or p.distance_to(m.home)>m.leash or m.timer>m.duration:
				w._withdraw(m)
			# A goat may still charge an outcrop. The lane is clipped at
			# its face, so the warning shows the crash the player set up.
			elif not (clear(w.f,m.pos,p) if m.kind=="goat" and d<=reach else w.f.terrain.melee_clear(m.pos,p)):
				w._withdraw(m)
			elif d<=reach:
				w._warn(m,p)
			elif not w._travel(m,p,m.speed,dt):
				w._withdraw(m)
