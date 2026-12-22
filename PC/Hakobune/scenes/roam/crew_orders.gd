extends RefCounted
## An order points to a surveyed place, never to inventory. Cargo survives every
## command change in the same FieldPack used by the short expedition.
const Tame = preload("../valley/taming.gd")
const NONE := Vector2(-1,-1)
const RANGE := 330.0
# Idle labels describe the last survey. They are neither a completed
# delivery goal nor a reason to abandon a standing collection order.
const COLLECTED := "見つけた分は完了 Q"
const SCOUT := "素材を探そう Q"
const TAKEN := "仲間が担当中"
const TRANSIT := "仲間のお届け待ち"
const RETREAT := FieldOperations.RETREAT_HP
const COVER_RANGE := 350.0
const COVER_GRACE := 3.0
const ORE := GameData.Item.IRON_ORE
const STONE := GameData.Item.STONE
const CRYSTAL := GameData.Item.PRISM
const CART_SPEED := 1.64
const HITCH_TIME := 1.35
const BATCH := 18 # Two standard three-slot backpacks.
const Pack := preload("../valley/field_pack.gd")
const Sheets := preload("../crew_motion/sheets.gd")
# Sites are anchored at the ground. Put the feet on the near side of the
# object, with the hand on a loose item or the pick just inside its surface.
# Rows follow Sheets.DIRECTIONS. Vertical distances use the projected ground.
const PICK_STANCE := [Vector2(0,-18),Vector2(-22,-14),Vector2(-34,2),Vector2(-24,12),
	Vector2(0,16),Vector2(24,12),Vector2(34,2),Vector2(24,-14)]
const HAND_STANCE := [Vector2(0,-13),Vector2(-16,-9),Vector2(-20,0),Vector2(-14,8),
	Vector2(0,11),Vector2(15,8),Vector2(20,-2),Vector2(14,-10)]
const REACH := 37.0

class Runner:
	var job := {}
	var queue := []
	var hold := false
	var manual := Vector2.ZERO
	var dest := NONE
	var route := PackedVector2Array()
	var waypoint := 0
	var cart := false
	# The large deck is a real eight-slot field pack. Small loads stay in
	# the driver's own pack. Never grant a permanent backpack upgrade.
	var wagon := Pack.new()
	var loaded := false
	var secured_at := 0.0
	var staged := 0
	var loaded_trips := 0
	var azimuth := Vector2.ZERO
	var warning := ""
	var survey_status := ""
	var retry := 0.0
	var reroutes := 0
	var idle_until := 0.0
	var ignore := {}
	var haul := false
	var unloading := false
	var swing := -1
	var animation := ""
	var time := 0.0
	var span := 0.0
	var contact := 0.0
	var impact_frame := -1
	var impact_time := -1.0
	var previous_policy := "中立"
	var cool := 0.0
	var step_ready := 0.0
	var frozen := 0.0
	var reactive := -1
	var engage_from := NONE
	var cover_until := -1.0
	var held_before_cover := false
	var role_before_cover := ""
	var pushed := false
	var watch := 0.0
	var complete := false
	var limp := false
	var assisting := false
	var resting := false
	var trips := 0
	var distance := 0.0
	var searches := 0

	func reset_path():
		dest=NONE
		route.clear()
		waypoint=0
		retry=0
		reroutes=0
		warning=""

	func interrupt():
		reset_path()
		if animation in ["attack","mine","gather"]:
			animation=""
		reactive=-1
		idle_until=0
		ignore.clear()

var f
var state := [Runner.new(),Runner.new()]
var goal := {}
# This flag is shared across both runners and cleared every simulation slice.
# Counting one productive instant twice would let a larger party grow fruit faster.
var supply_step:=false
var relay_seq := 0
# Receipt-only references to real bundles left by this trip's carts.
# A bundle collected before departure changes its own empty flag. No
# warehouse quantity, item identity, or second copy of stock is stored.
var parked_stacks:Array[Dictionary]=[]


func _init(field):
	f=field
	for runner in state:runner.wagon.level=Pack.SIZES.size()-1

func setup(_data:Dictionary):
	pass

func save_data()->Dictionary:
	return {}

func using_cart(i:int)->bool:
	return state[i].cart

func cargo_pack(i:int)->Pack:
	var deck:Pack=state[i].wagon
	return deck if deck.total()>0 else f.crew[i].bag

func target_pos(i:int)->Vector2:
	return state[i].dest

func at_home()->bool:
	for i in 2:
		if f.crew[i].pos.distance_to(f.BASE)>29 or not state[i].complete:
			return false
	return true

# Station recall is a temporary override, unlike an individual home order.
# The returning branch in _tick handles the walk and all real deposits.
# Never snapshot or restore bags, wagons or orders. On cancel only abandon
# the path; a worker who was escaping or receiving care must stay safe.
func pause_for_recall()->void:
	for i in 2:
		var r:Runner=state[i]
		if r.cover_until>=0:_end_cover(i)
		r.interrupt()
		r.manual=Vector2.ZERO
		r.hold=true
		r.assisting=false
		r.cart=r.loaded
		r.complete=false
		f.crew[i].role="待機"

func _issue(i:int,job:Dictionary,append:=false):
	var r:Runner=state[i]
	# Following has no end point. A queued instruction should take effect
	# immediately for a follower, or after the current load for a worker.
	if append and not r.job.is_empty() and r.job.type!="follow":
		if r.queue.size()>=12:
			f.notice("予約は12件までです")
			return
		r.queue.append(job)
		f.notice("%s に予約　あと%d件"%[f.crew[i].name,r.queue.size()])
		return
	if r.cover_until>=0:_end_cover(i)
	r.hold=false
	r.queue.clear()
	if f.crew[i].policy=="逃げろ" and job.get("type","")!="home":
		f.crew[i].policy=r.previous_policy
	_assign(i,job)

# Advancing a queue is not a fresh player instruction. A kill or feed by
# someone else can invalidate an attack even while this runner is away.
func _assign(i:int,job:Dictionary):
	var r:Runner=state[i]
	r.interrupt()
	r.job=job
	r.cart=r.loaded
	r.haul=false
	r.unloading=false
	r.complete=false
	if r.cover_until>=0:
		r.role_before_cover=job.get("role","待機")
	else:
		f.crew[i].role="待機" if r.hold else job.get("role","待機")
	print("ROAM order ",i," ",job," t=",snappedf(f.clock,.01))

func _finish(i:int):
	var r:Runner=state[i]
	if not r.queue.is_empty():
		_assign(i,r.queue.pop_front())
	else:
		_assign(i,{})
		if not r.hold and not r.resting and f.crew[i].policy!="逃げろ":
			f.crew[i].status="待機"

# A click on the truck is a short route back to its two unload bays,
# not a party recall. Reuse the normal delivery, including full-hold waits.
func dock(mask:int,append:bool):
	for i in 2:
		if mask & (1<<i):
			_issue(i,{"type":"home","role":"舟へ帰還"},append)

func move(mask:int,p:Vector2,append:=false):
	for i in 2:
		if not (mask & (1<<i)):continue
		if not f.terrain.walkable(p,i):
			f.notice(f.crew[i].name+"　"+f.terrain.blocked_reason(p,i,false))
			continue
		# Keep stationary arrivals selectable even when sent individually.
		# Reserve a moving companion's destination, never push the occupant.
		var mate:Runner=state[1-i]
		var parked:Vector2=f.crew[1-i].pos
		if mate.job.get("type")=="move" and not mate.hold:
			parked=mate.job.to
		var same_spot:=mask!=3 and parked.distance_squared_to(p)<30.*30.
		var landing:=p
		if (mask==3 and i==1) or same_spot:
			if mask==3:parked=p
			for axis in [Vector2.RIGHT,Vector2.LEFT,Vector2.DOWN,Vector2.UP]:
				var candidate:Vector2=p+axis*40.
				if candidate.distance_squared_to(parked)<39.*39.:continue
				var free:=true
				for n in range(1,6):
					if not f.terrain.walkable(p+axis*8*n,i):
						free=false
						break
				if free:
					landing=candidate
					break
		_issue(i,{"type":"move","role":"移動","to":landing},append)

# Test permanent barriers without searching the entire grid for each site.
# The actual walk still uses terrain.route and may discover a detour.
func _accessible(i:int,p:Vector2)->bool:
	if not f.terrain.walkable(p,i):return false
	var kind:int=f.terrain.access(i,false)
	return f.terrain.lock_group(f.crew[i].pos,kind)==f.terrain.lock_group(p,kind)

func _scheduled(i:int,k:int)->bool:
	if _booked(i)==k:return true
	var r:Runner=state[i]
	if r.hold or r.resting or f.crew[i].policy=="逃げろ":return false
	for order in r.queue:
		if order.type=="work" and order.k==k:return true
	return false

func _available_for_auto(i:int)->bool:
	var r:Runner=state[i]
	var c:Dictionary=f.crew[i]
	return c.hp>RETREAT and c.policy!="逃げろ" and not r.resting and not r.assisting and r.cover_until<0

func _score(i:int,k:int)->float:
	var s:Dictionary=f.nodes.all[k]
	if not _available_for_auto(i) or not _accessible(i,s.pos):return -INF
	var why:String=f.nodes.reason(k,i)
	if why!="" and not why.contains("バッグ"):return -INF
	var mine:bool=s.item in [ORE,STONE,CRYSTAL]
	var rating:float=float(f.pick(i)*3+(1 if i==0 else 0)) if mine else float(i)
	if state[i].job.size()>0 and not state[i].hold:rating-=1.5
	return rating-f.crew[i].pos.distance_to(s.pos)/650.0

# The selected-site card and the order itself must agree on who goes.
# This preview is read-only, in particular it must not enlarge a box,
# reserve a job, or commit a pair while the player is still looking.
func auto_plan(k:int,mode:int)->Dictionary:
	var s:Dictionary=f.nodes.all[k]
	var first:=_score(0,k)
	var second:=_score(1,k)
	var pick:=0 if first>=second else 1
	var plan:={"pick":pick,"blocked":"","box":-1,"solo":false}
	if maxf(first,second)==-INF:
		if not _available_for_auto(0) and not _available_for_auto(1):
			plan.blocked="２人とも安全優先中です　落ち着いたら再開"
			return plan
		if not _available_for_auto(pick):pick=1-pick
		plan.pick=pick
		plan.blocked=f.nodes.reason(k,pick)
		if not _accessible(pick,s.pos):plan.blocked=f.terrain.blocked_reason(s.pos,pick,false)
		if plan.blocked=="":plan.blocked="けがの手当てが必要です"
	elif mode in [3,4]:
		if not _available_for_auto(1-pick):
			# A relay would silently replace a partner's emergency order.
			plan.solo=true
		else:
			var b:int=f.nearest_box(s.pos)
			if b>=0 and f.boxes[b].pos.distance_to(s.pos)<=RANGE and _accessible(pick,f.boxes[b].pos) and _accessible(1-pick,f.boxes[b].pos):
				plan.box=b
	return plan

func gather(mask:int,k:int,mode:int,append:=false):
	if k<0 or k>=f.nodes.all.size():return
	var s:Dictionary=f.nodes.all[k]
	if not s.known or s.get("seen_empty",s.empty):
		f.notice("近くを探索してから選ぼう")
		return
	var pick:int=f.active
	for i in 2:
		if _scheduled(i,k) and (append or mode==1 or (mode==0 and not (mask & (1<<i)))):
			f.notice(f.crew[i].name+" がここを担当しています")
			return
	var relay:=NONE
	var solo:=false
	if mode in [1,3,4]:
		var plan:=auto_plan(k,mode)
		if plan.blocked!="":
			f.notice(plan.blocked)
			return
		pick=plan.pick
		mask=1<<pick
		solo=plan.solo
		if mode in [3,4] and not solo:
			var b:int=plan.box
			if b>=0:
				# Do not queue half a relay if either queue is already full.
				if append and (state[0].queue.size()>=12 or state[1].queue.size()>=12):
					f.notice("予約は12件までです")
					return
				relay=f.boxes[b].pos
				relay_seq+=1
				if mode==3:
					# A cart crew also sorts goods into eight stacks at the
					# station. Keeping the stock in place preserves prior loads.
					f.boxes[b].bag.level=Pack.SIZES.size()-1
			else:mask=3
	var sent:=[]
	var assigned:=false
	for i:int in [pick,1-pick]:
		if not (mask & (1<<i)):continue
		var why:String=f.nodes.reason(k,i)
		if not _accessible(i,s.pos):why=f.terrain.blocked_reason(s.pos,i,false)
		var shared:=mode>=2 and not solo
		var own:=not assigned and (why=="" or why.contains("バッグ"))
		if relay==NONE and _scheduled(1-i,k) and (not (mask & (1<<(1-i))) or not shared):
			own=false
			why=f.crew[1-i].name+" が担当中"
		# Group collection may have a basic tool and an iron pick. Let the
		# former collect other accessible ore while its partner takes the seam.
		if not own and not shared:
			f.notice(f.crew[i].name+"　"+why)
			continue
		var job:={"type":"work","role":"指定作業","k":k if own else -1,"item":s.item,"center":s.pos,"radius":RANGE if shared else 0.0,"box":relay}
		if relay!=NONE:job.pair=relay_seq
		if not own and _next(i,job)<0:
			if why!="":f.notice(f.crew[i].name+"　"+why)
			continue
		_issue(i,job,append)
		if relay!=NONE and mode==3:
			# Mine in parallel while the other worker fills the first load.
			# The driver may only claim surveyed sites the other worker has
			# not reserved. The same driver makes the last, partial delivery.
			var driver:=job.duplicate()
			driver.role="荷車"
			driver.driver=true
			driver.k=-1
			_issue(1-i,driver,append)
		elif relay!=NONE:
			_issue(1-i,{"type":"carrier","role":"運搬","box":relay,"hand":true,"pair":relay_seq},append)
		if own:assigned=true
		sent.append(f.crew[i].name)
		if not shared:break
	if not sent.is_empty() and not append:
		var suffix:=""
		if solo:
			suffix="　仲間は安全優先、１人で舟へ"
		elif mode in [3,4]:
			suffix="　近くに使える箱がないため手分け"
			if relay!=NONE:suffix="　集荷箱から徒歩で運搬" if mode==4 else "　箱から荷車で運搬（最大24個）"
		f.notice("・".join(sent)+"　"+s.name+"を集めます"+suffix)

func attack(mask:int,k:int,append:=false):
	if k<0 or k>=f.wild.all.size():return
	var mob:Dictionary=f.wild.all[k]
	if mob.dead or mob.tamed or not f.visible_at(mob.pos):return
	var feeder:int=f.wild.weakener(k)
	for i in 2:
		if not (mask & (1<<i)):continue
		# With both selected the other worker's refusal must not overwrite
		# the actual attacker's order feedback (including queued orders).
		if feeder>=0 and feeder!=i and _safe(k,i):
			if mask!=3:f.notice("左下の"+f.crew[feeder].name+"を選び、虫を選び直して攻撃しよう")
			continue
		if _refuses_combat(i):
			f.notice(f.crew[i].name+"は戦いません　Qで戦い方を選ぼう")
			continue
		if _safe(k,i):
			f.notice("餌をあげている相手です")
			continue
		_issue(i,{"type":"fight","role":"攻撃","k":k,"center":mob.pos},append)

func stop_attack(k:int):
	for i in 2:
		var r:Runner=state[i]
		r.queue=r.queue.filter(func(order):return order.type!="fight" or order.k!=k)
		if r.animation=="attack" and r.swing==k:r.animation=""
		if r.reactive==k:r.reactive=-1
		if r.job.get("type")=="fight" and r.job.k==k:_finish(i)

func _refuses_combat(i:int)->bool:
	var policy:String=f.crew[i].policy
	return policy=="無抵抗" or (policy=="逃げろ" and state[i].previous_policy=="無抵抗")

func set_role(mask:int,role:String):
	for i in 2:
		if not (mask & (1<<i)):continue
		var r:Runner=state[i]
		var c:Dictionary=f.crew[i]
		if role in ["追従","護衛"] and mask==3 and i==f.active:continue
		if role=="護衛" and _refuses_combat(i):
			f.notice(c.name+"は戦いません　Qで戦い方を選ぼう")
			continue
		if r.cover_until>=0:_end_cover(i)
		match role:
			"再開","待機":
				r.hold=role=="待機"
				if c.policy=="逃げろ":c.policy=r.previous_policy
				c.role=role if r.hold else r.job.get("role","待機")
				r.interrupt()
			"舟へ帰還":
				_issue(i,{"type":"home","role":role})
			"追従","護衛":
				_issue(i,{"type":"follow","role":role})
			"運搬":
				_issue(i,{"type":"carrier","role":role,"box":NONE})
			"自動作業","自由行動":
				_issue(i,{"type":"work","role":role,"k":-1,"item":-1,"center":c.pos,"radius":RANGE if role=="自動作業" else 950.0,"box":NONE})

func set_policy(mask:int,policy:String):
	for i in 2:
		if not (mask & (1<<i)):continue
		if state[i].cover_until>=0:_end_cover(i)
		if policy=="逃げろ" and f.crew[i].policy!="逃げろ":
			state[i].previous_policy=f.crew[i].policy
		f.crew[i].policy=policy
		state[i].interrupt()
		state[i].cart=state[i].loaded
		state[i].complete=false
		if policy=="逃げろ":
			state[i].hold=false
			if f.wild.cancel_food(i):state[i].frozen=0.0

func set_target(mask:int,item:int,count:int):
	goal={"item":item,"start":int(f.shipped.get(item,0)),"amount":maxi(1,count)}
	for i in 2:
		if mask & (1<<i):
			_issue(i,{"type":"work","role":"目標回収","k":-1,"item":item,"center":f.crew[i].pos,"radius":INF,"box":NONE,"amount":goal.start+goal.amount})

func goal_text()->String:
	if goal.is_empty():return ""
	var now:int=int(f.shipped.get(goal.item,0))-int(goal.start)
	return "%s　舟へ %d / %d%s"%[f.item_name(goal.item),now,goal.amount,"　達成" if now>=goal.amount else ""]

func control(i:int,dir:Vector2,_dt:float):
	state[i].manual=dir.limit_length(1.0)

func intangible(_i:int)->bool:
	# Side-steps are real displacement, not a period of invulnerability.
	return false

func freeze(i:int,seconds:float):
	state[i].frozen=f.clock+seconds
	state[i].interrupt()

func dodge(i:int):
	var r:Runner=state[i]
	var c:Dictionary=f.crew[i]
	if r.step_ready>f.clock or c.hp<=RETREAT or r.animation=="hit" or f.returning:return
	var axis:Vector2=r.manual
	if axis.is_zero_approx():
		var k:int=f.wild.threat(i)
		var toward:Vector2=c.pos.direction_to(f.wild.all[k].pos) if k>=0 else c.face
		axis=toward.orthogonal()
		if not f.terrain.walkable(c.pos+axis*70,i):axis=-axis
	if axis.is_zero_approx():axis=Vector2.LEFT
	r.reset_path()
	r.step_ready=f.clock+.92
	_animate(i,"dodge",.24)
	r.azimuth=axis*302

func hurt(i:int,damage:float,source:Vector2):
	var c:Dictionary=f.crew[i]
	if c.hp<=0 or c.pos.distance_to(f.BASE)<70:return
	var r:Runner=state[i]
	c.hp=maxf(0,c.hp-damage)
	r.pushed=damage<=0
	r.reset_path()
	_animate(i,"hit",.25)
	r.azimuth=source.direction_to(c.pos)*50
	if c.hp<=RETREAT:
		if r.cover_until>=0:_end_cover(i)
		r.resting=true
		r.limp=c.hp<=0
		f.notice(c.name+"が負傷　舟へ逃げます")

func _animate(i:int,anim:String,span:float,k:=-1,contact:=-1.0):
	var r:Runner=state[i]
	r.animation=anim
	r.time=0.0
	r.span=span
	r.swing=k
	r.contact=contact
	r.impact_frame=-1
	f.crew[i].action=anim
	f.crew[i].phase=0.0

# Freeze the rendered pose on the contact cell for this process frame, even
# if a slower render frame contains several 30 Hz simulation substeps. The
# simulation clock and the number of impacts are independent of drawing.
func _contact_pose(c:Dictionary,r:Runner):
	var frame:=14 if r.animation=="mine" else (13 if r.animation=="gather" else 8)
	var count:=18.0 if r.animation=="attack" else 24.0
	if r.contact>=0 and r.time>=r.contact:
		r.impact_frame=Engine.get_process_frames()
		r.impact_time=f.clock
	if r.impact_frame==Engine.get_process_frames() and f.clock-r.impact_time<.18:
		c.phase=(frame+.25)/count
	elif r.contact>=0:
		c.phase=minf(c.phase,(frame-.25)/count)

func _impact(i:int)->Vector2:
	var c:Dictionary=f.crew[i]
	var clip:Dictionary=f.display.specs[i].actions[c.action]
	var row:String=Sheets.DIRECTIONS[Sheets.direction(c.face,0)]
	var xy:Array=clip.event_position_px[row]
	return c.pos.round()+Vector2(xy[0]-48,xy[1]-66).round()

func _animated(i:int,dt:float):
	var c:Dictionary=f.crew[i]
	var r:Runner=state[i]
	r.time+=dt
	c.action=r.animation
	c.phase=minf(1,r.time/r.span)
	if r.animation in ["mine","gather","attack"]:_contact_pose(c,r)
	match r.animation:
		"dodge","hit":
			c.status="回避中" if r.animation=="dodge" else ("押された" if r.pushed else "被弾")
			_step(i,r.azimuth*dt,r.animation=="hit")
		"attack":
			if r.contact>=0 and r.time>=r.contact:
				r.contact=-1
				var assigned:bool=not r.hold and r.job.get("type")=="fight" and r.job.k==r.swing
				if _valid_mob(r.swing) and not _safe(r.swing,i) and (assigned or _responds(i,r.swing)) and c.pos.distance_to(f.wild.all[r.swing].pos)<=42:
					# The displayed swing stays facing its original side. A sidestep
					# behind it should dodge the hit, even within the reach radius.
					var gap:Vector2=f.wild.all[r.swing].pos-c.pos
					if c.face.dot(gap)>=0.:f.wild.strike(r.swing,i)
		"mine","gather":
			if r.contact>=0 and r.time>=r.contact:
				r.contact=-1
				var k:int=r.swing
				var s:Dictionary=f.nodes.all[k]
				if not s.empty and c.pos.distance_to(s.pos)<=REACH and f.nodes.reason(k,i)=="":
					s.hit_pos=_impact(i)
					f.nodes.hit(k,i)
	if r.time>=r.span:r.animation=""

func _step(i:int,delta:Vector2,recoil:=false)->bool:
	var c:Dictionary=f.crew[i]
	var original:Vector2=c.pos
	var r:Runner=state[i]
	var parts:=maxi(1,ceili(delta.length()/5.0))
	for _j in parts:
		var d:=delta/float(parts)
		var x:=Vector2(d.x,0)
		var y:=Vector2(0,d.y)
		var okx:bool=f.terrain.walkable(c.pos+x,i,r.cart)
		var oky:bool=f.terrain.walkable(c.pos+y,i,r.cart)
		# Forced recoil must respect the same intact rock as the attacker.
		# Check the actual movement, including a slide along a blocked shore.
		var step:=Vector2.ZERO
		if okx and oky and f.terrain.walkable(c.pos+d,i,r.cart):step=d
		elif okx:step=x
		elif oky:step=y
		if recoil and f.terrain.blocking_rock(c.pos,c.pos+step)!=Vector2.INF:break
		c.pos+=step
	r.distance+=original.distance_to(c.pos)
	return original!=c.pos

func _velocity(i:int)->float:
	var r:Runner=state[i]
	var c:Dictionary=f.crew[i]
	var speed:=125.0
	if r.cart:speed*=CART_SPEED
	elif r.limp:speed*=.43
	elif c.bag.total()>0:speed*=.93 if i==1 else .86
	return speed*f.terrain.speed(c.pos,i,r.cart)

func _path(i:int,p:Vector2,cart:bool)->bool:
	var c:Dictionary=f.crew[i]
	var r:Runner=state[i]
	r.dest=p
	r.waypoint=0
	r.cart=cart
	r.route=f.terrain.route(c.pos,p,i,cart)
	r.searches+=1
	if not r.route.is_empty() and r.route[-1].distance_to(p)>2 and f.terrain.walkable(p,i,cart):r.route.append(p)
	return not r.route.is_empty()

# 1 reached, 0 travelling, -1 blocked. A temporarily unavailable crossing
# invalidates only this worker's path and does not erase their cargo.
func _go(i:int,p:Vector2,radius:float,dt:float,status:String,cart:=false,supply:=false)->int:
	var c:Dictionary=f.crew[i]
	var r:Runner=state[i]
	if c.pos.distance_to(p)<=radius:
		r.reset_path()
		return 1
	c.status=status
	if r.dest.distance_to(p)>maxf(radius*.65,4.0) or r.cart!=cart:r.reset_path()
	if r.retry>f.clock:
		c.status=r.warning
		return 0 if r.reroutes in [1,2] else -1
	if r.waypoint>=r.route.size():
		if not _path(i,p,cart):
			r.reroutes=0
			r.warning=f.terrain.blocked_reason(p,i,cart)
			if r.warning=="":r.warning="道が通れません"
			c.status=r.warning
			r.retry=f.clock+2.0
			return -1
	var remaining:=_velocity(i)*dt
	while remaining>0.01 and r.waypoint<r.route.size():
		var dest:Vector2=r.route[r.waypoint]
		var from:Vector2=c.pos
		var gap:=from.distance_to(dest)
		if gap<.01:
			r.waypoint+=1
			continue
		var stride:=minf(remaining,gap)
		var d:=from.direction_to(dest)*stride
		if not _step(i,d) or c.pos.distance_to(from+d)>.12:
			r.route.clear()
			r.reroutes+=1
			r.retry=f.clock+.25
			r.warning="道を探し直します" if r.reroutes<=2 else "道がふさがっています"
			c.status=r.warning
			return 0 if r.reroutes<=2 else -1
		c.action="walk"
		if supply:supply_step=true
		c.face=d.normalized()
		remaining-=stride
		if gap-stride<.01:r.waypoint+=1
		if c.pos.distance_to(p)<=radius:return 1
	return 0

func _valid_mob(k:int)->bool:
	return k>=0 and k<f.wild.all.size() and not f.wild.all[k].tamed and not f.wild.all[k].dead

func _safe(k:int,i:int)->bool:
	return f.wild.protected==k or f.wild.protects(k,i)

func _guarding(i:int)->bool:
	var c:Dictionary=f.crew[i]
	return c.role=="護衛" or c.policy=="護衛"

# Wild-on-wild hunts and harmless nudges are not calls for reinforcements.
# Even the feeder's own AI must leave a bonded animal alone. A deliberate
# attack order by that person may still weaken it for another meal.
func _responds(i:int,k:int)->bool:
	var c:Dictionary=f.crew[i]
	var m:Dictionary=f.wild.all[k]
	if c.policy in ["無抵抗","逃げろ"] or m.bond>0 or m.kind=="neck":return false
	if _guarding(i):return m.target in [0,1]
	return m.target==i or c.policy=="積極攻撃"

func _threat(i:int)->int:
	var c:Dictionary=f.crew[i]
	if c.policy=="無抵抗":return -1
	var guard:=_guarding(i)
	var reach:=210.0 if guard else (205.0 if c.policy=="積極攻撃" else (45.0 if c.bag.total() else 110.0))
	var best:=-1
	var score:=INF
	for k in f.wild.awake:
		if not _valid_mob(k) or _safe(k,i) or not _responds(i,k):continue
		var m:Dictionary=f.wild.all[k]
		var d:float=c.pos.distance_squared_to(m.pos)
		if d>reach*reach or not f.terrain.in_sight(c.pos,m.pos) or not f.visible_at(m.pos):continue
		# Cover the threatened worker before pursuing another animal.
		if guard and m.target!=1-i:d+=reach*reach
		elif not guard and m.target!=i:d+=reach*reach
		if d<score:
			best=k
			score=d
	return best

func danger_for(i:int)->int:
	var best:=-1
	var score:=INF
	for k in f.wild.awake:
		var m:Dictionary=f.wild.all[k]
		if m.dead or m.tamed or m.kind=="neck":continue
		# A display is an invitation to withdraw or call for cover. Do not
		# authorize a neutral strike until the animal actually commits.
		if m.state=="alert":
			if m.get("watch",-1)!=i:continue
		elif m.target!=i or m.state not in ["warn","windup","rush","thrust","pulse","chase"]:continue
		if not f.visible_at(m.pos):continue
		var d:float=m.pos.distance_squared_to(f.crew[i].pos)
		if m.state=="alert":d+=COVER_RANGE*COVER_RANGE*2.
		elif m.state=="chase":d+=COVER_RANGE*COVER_RANGE
		if d<score:
			best=k
			score=d
	return best

# Emergency cover borrows a nearby worker without replacing their assignment.
# Paused jobs release reservations, just like manual scouting. Box carriers
# can then depart with a partial load instead of waiting on an absent miner.
func cover_reason(i:int)->String:
	var c:Dictionary=f.crew[i]
	var r:Runner=state[i]
	if f.returning or c.policy=="逃げろ":return c.name+"は退避中"
	if r.resting or c.hp<=RETREAT:return c.name+"は手当て中"
	if r.loaded:return c.name+"は荷車で移動"
	if r.assisting:return c.name+"は救助中"
	if r.frozen>f.clock or (f.wild.protected>=0 and f.wild.thrower==i):return c.name+"は餌付け中"
	if c.policy=="無抵抗":return c.name+"は戦わない"
	if c.role=="護衛" or r.cover_until>=0:return c.name+"が護衛中"
	if state[1-i].cover_until>=0:return "護衛中です"
	var p:Vector2=f.crew[1-i].pos
	if c.pos.distance_squared_to(p)>COVER_RANGE*COVER_RANGE:return c.name+"が遠い"
	if not _accessible(i,p):return "護衛の道がない"
	return ""

func can_cover(i:int)->bool:
	return cover_reason(i).is_empty()

func cover(i:int)->void:
	var k:=danger_for(1-i)
	if k<0 or not can_cover(i) or _safe(k,i) or f.wild.all[k].bond>0:
		f.notice("今は護衛に向かえません")
		return
	var r:Runner=state[i]
	var c:Dictionary=f.crew[i]
	r.interrupt()
	r.cover_until=f.clock+COVER_GRACE
	r.held_before_cover=r.hold
	r.role_before_cover=c.role
	r.hold=true
	r.cart=false
	r.watch=0.
	c.role="護衛"
	c.status="仲間を守る"
	f.notice(c.name+"が護衛　安全になれば元の仕事に戻ります")
	print("ROAM cover ",i," target=",k," t=",snappedf(f.clock,.01))

func _end_cover(i:int)->void:
	var r:Runner=state[i]
	r.cover_until=-1.
	r.hold=r.held_before_cover
	f.crew[i].role=r.role_before_cover
	r.interrupt()
	r.watch=0.
	print("ROAM cover end ",i," role=",r.role_before_cover," t=",snappedf(f.clock,.01))

func _fight(i:int,k:int,dt:float,explicit:bool):
	var r:Runner=state[i]
	var c:Dictionary=f.crew[i]
	if not _valid_mob(k) or c.policy=="無抵抗":
		if explicit:_finish(i)
		return
	if _safe(k,i):
		if f.wild.all[k].get("bond",0)>0 and f.wild.all[k].get("owner",i)!=i:
			if explicit:_finish(i)
			return
		c.status="餌を待つ"
		return
	var mob:Dictionary=f.wild.all[k]
	if not f.visible_at(mob.pos) or (explicit and mob.pos.distance_to(r.job.center)>485):
		if explicit:
			_finish(i)
			c.status="追跡を終了"
		else:
			r.reactive=-1
			r.reset_path()
		return
	var p:Vector2=mob.pos
	if not f.terrain.walkable(p,i):p=f.terrain.near(p,i)
	r.cart=false
	var covering:bool=not explicit and _guarding(i) and mob.target==1-i
	# A bank or thin wall can lie entirely inside melee range. Step onto
	# the target's side before swinging, matching the damage check.
	var reach:=28.
	var close:bool=c.pos.distance_squared_to(p)<46.*46.
	var rock:Vector2=f.terrain.blocking_rock(c.pos,p) if close else Vector2.INF
	if rock!=Vector2.INF:
		var flank:Vector2=f.terrain.flank(c.pos,p,rock)
		if flank!=Vector2.INF:
			if _go(i,flank,1.,dt,"岩を回り込む")>=0:return
		r.reset_path()
	elif close and not f.wild.Encounter.clear(f,mob.pos,c.pos):
		reach=4.
	var result:=-1 if rock!=Vector2.INF else _go(i,p,reach,dt,("護衛　" if covering else "追う　")+mob.name,false)
	if result==0:return
	if result<0 or c.pos.distance_to(mob.pos)>39 or not f.terrain.melee_clear(c.pos,mob.pos):
		if explicit:
			_finish(i)
			c.status="近づけません"
		else:
			r.reactive=-1
			r.watch=f.clock+2.0
		return
	c.face=c.pos.direction_to(mob.pos)
	c.status=("護衛　" if covering else "攻撃　")+mob.name
	if f.clock>=r.cool:
		_animate(i,"attack",Tame.SWING,k,Tame.CONTACT)
		r.cool=f.clock+Tame.INTERVAL

func _box_at(p:Vector2)->int:
	for j in f.boxes.size():
		if f.boxes[j].pos==p:return j
	return -1

func _transfer(src,dest):
	for slot in src.slots():
		if not dest.fits(slot[0],slot[1]):continue
		var n:int=src.stock.take_n(slot[0],slot[1])
		if n>0:dest.stock.add(slot[0],n,Inventory.SOURCE_TRANSFER)

# Only used if the player actually leaves with a full ship, or a loaded
# cart loses its road. Ordinary interruptions keep the load on its cart.
# The v1 save owns personal packs and loose stacks. Keep overflow at the
# crew member's feet in pickup-sized bundles rather than inventing stock.
func _park_load(i:int):
	var r:Runner=state[i]
	var c:Dictionary=f.crew[i]
	_transfer(r.wagon,c.bag)
	var overflow:=r.wagon.total()
	# Ground slots can be recycled after pickup. Track the actual new
	# bundles, regardless of whether the site's array grew.
	parked_stacks=parked_stacks.filter(func(p):return not p.empty)
	for slot in r.wagon.slots():
		var n:=r.wagon.stock.take_n(slot[0],slot[1])
		if n<=0:continue
		var dropped:Dictionary=f.nodes.drop(c.pos,slot[0],n)
		if not dropped.is_empty():parked_stacks.append(dropped)
	if overflow>0:f.notice("荷車の残り%d個を足元に置きました"%overflow)
	r.cart=false
	r.loaded=false

func _to_ship(i:int,dt:float,status:String,cart:=false)->bool:
	var r:Runner=state[i]
	var c:Dictionary=f.crew[i]
	var dock:Vector2=f.BASE+Vector2(-21 if i==0 else 21,10)
	var step:=_go(i,dock,4,dt,status,cart,r.loaded or c.bag.total()>0)
	if step<0 and cart:
		if r.loaded:_park_load(i)
		r.cart=false
		r.unloading=true
		c.status="荷車が通れず徒歩へ"
	if step!=1:return false
	var cargo:=cargo_pack(i)
	var had:=cargo.total()
	r.complete=true
	if had>0:
		if r.idle_until>f.clock and not f.returning:
			c.status="舟がいっぱい"
			return false
		var ok:bool=f.deposit(i,cargo)
		if had>cargo.total():
			r.trips+=1
			print("ROAM delivered ",i," count=",had-cargo.total()," trips=",r.trips," t=",snappedf(f.clock,.01))
		if not ok:
			if f.returning and r.loaded:_park_load(i)
			r.idle_until=f.clock+2
			c.status="舟がいっぱい"
			return false
	r.cart=false
	r.loaded=false
	r.unloading=false
	c.status="舟に到着"
	return true

func _carrier(i:int,dt:float):
	var c:Dictionary=f.crew[i]
	var r:Runner=state[i]
	if c.bag.total():
		_to_ship(i,dt,"荷車で舟へ" if r.cart else "舟に届ける",r.cart)
		return
	if r.idle_until>f.clock:return
	if r.job.box==NONE and not r.queue.is_empty():
		_finish(i)
		return
	var b:=-1
	var d:=INF
	var other:Runner=state[1-i]
	var busy:bool=other.job.get("type")=="carrier" and not other.hold and not other.resting
	var driver:bool=r.job.get("driver",false)
	# Two successive orders may use the same box with reversed roles.
	# Only wait for this order's gatherer, never for the next driver.
	var pair:int=r.job.get("pair",-1)
	var supplied:bool=pair>=0 and other.job.get("pair",-1)==pair
	var waiting:bool=driver and supplied and not other.hold and not other.resting and f.crew[1-i].policy!="逃げろ"
	var blocked:=""
	for n in f.boxes.size():
		var box:Dictionary=f.boxes[n]
		if r.job.box!=NONE and r.job.box!=box.pos:continue
		if box.bag.total()<=0 and not waiting:continue
		if busy and other.dest==box.pos:continue
		if not _accessible(i,box.pos):
			blocked=f.terrain.blocked_reason(box.pos,i,false)
			continue
		var gap:float=c.pos.distance_to(box.pos)
		if gap<d:
			b=n
			d=gap
	if b<0:
		r.cart=false
		r.reset_path()
		if r.job.box!=NONE and blocked.is_empty():
			if not supplied and not other.queue.any(func(job):return job.get("pair",-1)==pair):
				_finish(i)
				return
		c.status="箱の荷物待ち" if blocked.is_empty() else blocked
		r.idle_until=f.clock+.36
		return
	var box:Dictionary=f.boxes[b]
	var use_cart:bool=not r.unloading and not r.job.get("hand",false)
	var step:=_go(i,box.pos,26,dt,"箱へ向かう",use_cart,true)
	if step<0:
		if use_cart:
			r.cart=false
			r.unloading=true
			c.status="箱へ徒歩で迂回"
		return
	if step==1:
		r.cart=use_cart and f.terrain.walkable(c.pos,i,true)
		r.reset_path()
		# A partial last load leaves once the gatherer is done. A stopped
		# gatherer must never keep a loaded cart waiting indefinitely.
		if waiting and box.bag.total()<BATCH and box.bag.slots().size()<box.bag.capacity():
			c.status="集荷待ち　%d個"%box.bag.total()
			r.idle_until=f.clock+.16
			return
		if r.cart and f.terrain.route(c.pos,f.BASE,i,true).is_empty():
			r.cart=false
			r.unloading=true
			c.status="荷車の道がなく徒歩へ"
		var cargo:Pack=r.wagon if r.cart and box.bag.slots().size()>c.bag.capacity() else c.bag
		_transfer(box.bag,cargo)
		if r.cart and cargo.total()>0:_secure_cart(i)
		else:r.cart=false

func _secure_cart(i:int):
	var r:Runner=state[i]
	r.cart=true
	r.loaded=true
	r.loaded_trips+=1
	r.secured_at=f.clock+HITCH_TIME
	r.complete=false
	f.crew[i].status="荷を固定　%d個"%cargo_pack(i).total()

func _haul(i:int,dt:float):
	var r:Runner=state[i]
	var c:Dictionary=f.crew[i]
	var b:=_box_at(r.job.box)
	if b>=0 and not r.unloading:
		var result:=_go(i,f.boxes[b].pos,26.0,dt,"荷物を箱へ",false,true)
		if result==0:return
		if result==1:
			var before:int=c.bag.total()
			_transfer(c.bag,f.boxes[b].bag)
			r.staged+=before-c.bag.total()
		if c.bag.total()==0:
			r.haul=false
			c.status="箱に届けた"
			return
		if result==1:
			var peer:Runner=state[1-i]
			if r.job.has("driver") and not f.terrain.route(c.pos,f.BASE,i,true).is_empty():
				# The partner filled the station during our approach. Load
				# that batch first and stage the remainder for the next trip.
				_transfer(f.boxes[b].bag,r.wagon)
				r.staged+=c.bag.total()
				_transfer(c.bag,f.boxes[b].bag)
				r.haul=false
				_secure_cart(i)
				return
			var paired:bool=peer.job.get("pair",-1)==r.job.pair and (peer.job.get("type")=="carrier" or peer.job.get("driver",false))
			if paired and not peer.hold and not peer.resting and f.crew[1-i].policy!="逃げろ" and peer.warning.is_empty():
				# A full bin is temporary while the carrier is en route.
				# Keep the untransferred stacks with the collector.
				c.status="集荷箱が満杯　運搬待ち"
				return
		r.unloading=true
		c.status="箱を使えず舟へ"
		return
	if _to_ship(i,dt,"舟に届ける"):r.haul=false

func _booked(i:int)->int:
	# Source reservations are shared, actual inventory only moves at contact.
	var r:Runner=state[i]
	if r.hold or r.resting or r.job.get("type","")!="work":return -1
	if f.crew[i].policy=="逃げろ":return -1
	return r.job.k

func _remaining(job:Dictionary)->int:
	if not job.has("amount"):return 999999
	var n:int=job.amount-f.shipped.get(job.item,0)
	for i in 2:
		var r:Runner=state[i]
		# A paused scout may keep ore indefinitely. Only count cargo that
		# actually has a delivery order when planning the next reservation.
		if r.resting or f.crew[i].policy=="逃げろ" or (not r.hold and r.job.get("type") in ["work","carrier","home"]):
			n-=cargo_pack(i).count(job.item)
		var k:=_booked(i)
		if k>=0:
			var s:Dictionary=f.nodes.all[k]
			if s.item==job.item and not s.empty:n-=s.amount
	return n

func _next(i:int,preview:Dictionary={})->int:
	var c:Dictionary=f.crew[i]
	var r:Runner=state[i]
	var job:=r.job if preview.is_empty() else preview
	var center:Vector2=c.pos if job.role=="自由行動" else job.center
	var w:float=job.radius
	var ids:Array=f.nodes.nearby(Rect2(center-Vector2(w,w),Vector2(w,w)*2)) if w<INF else range(f.nodes.all.size())
	var nearest:=INF
	var best:=-1
	var need:=_remaining(job)
	var reason:=""
	var picked_clean:=false
	var reserved:=false
	var retrying:=false
	for k in ids:
		var s:Dictionary=f.nodes.all[k]
		if not s.known:continue
		if (job.item>=0 and job.item!=s.item) or center.distance_to(s.pos)>w:continue
		# Unseen regrowth is still exhausted in the crew's notebook.
		# Never infer a new harvest from the live state outside vision.
		if s.get("seen_empty",false):
			picked_clean=true
			continue
		if s.empty:continue
		if _scheduled(1-i,k):
			reserved=true
			continue
		if preview.is_empty() and f.clock<r.ignore.get(k,0.0):
			reason=r.warning
			retrying=true
			continue
		var why:String=f.nodes.reason(k,i)
		if why=="" and not _accessible(i,s.pos):why=f.terrain.blocked_reason(s.pos,i,false)
		if why!="":
			reason=why
			continue
		var d:float=c.pos.distance_to(s.pos)
		# Prefer one nearby whole stack over many scraps. Avoid spending
		# a hard outcrop for a small order when a simple alternative exists.
		if job.has("amount"):
			d+=maxi(0,s.amount-need)*160
			d-=mini(need,s.amount)*48
		if d<nearest:
			nearest=d
			best=k
	if preview.is_empty():
		# Keep path warnings separate. They also control carrier fallback.
		r.warning=reason if best<0 else ""
		r.survey_status=""
		if best<0:
			if not reason.is_empty():r.survey_status=reason
			elif retrying:r.survey_status="道を探し直します"
			elif reserved:r.survey_status=TAKEN
			elif picked_clean:r.survey_status=COLLECTED
			else:r.survey_status=SCOUT
	return best

func _stance(i:int,target:Vector2,striking:bool,mining:=false)->Vector2:
	var here:Vector2=f.crew[i].pos
	var kind:int=f.terrain.access(i,false)
	var nearest:=INF
	var result:=NONE
	for offset:Vector2 in (PICK_STANCE if striking else HAND_STANCE):
		var point:=target+offset
		if not f.terrain.walkable(point,i):continue
		if not f.terrain._clear(point,target,kind):continue
		var score:=here.distance_squared_to(point)
		# Step to the nearer shoulder of a rock if that only costs a
		# short sidestep. Keep the rear stance on narrow ledges.
		if mining and offset.y<0.:score+=1400.
		# Prefer working from the open side rather than walking around a
		# wall for the last few steps. Do not hit through a closed gate.
		if not f.terrain._clear(here,point,kind):score+=10000
		if score<nearest:
			nearest=score
			result=point
	return result

func _approach(i:int,s:Dictionary,striking:bool,dt:float)->int:
	var c:Dictionary=f.crew[i]
	var r:Runner=state[i]
	var title:String=s.name+"へ"
	if c.pos.distance_to(s.pos)>52.0:
		r.job.erase("stand")
		return mini(0,_go(i,s.pos,52,dt,title,false,true))
	if not r.job.has("stand"):
		r.job.stand=_stance(i,s.pos,striking,s.art in f.nodes.MINES)
		r.reset_path()
	if r.job.stand==NONE:
		c.status="足場がありません"
		r.warning=c.status
		r.retry=f.clock+2.
		return -1
	return _go(i,r.job.stand,1.25,dt,title,false,true)

func _work(i:int,dt:float):
	var c:Dictionary=f.crew[i]
	var r:Runner=state[i]
	var job:=r.job
	if r.haul and c.bag.total():
		_haul(i,dt)
		return
	r.haul=false
	if r.idle_until>f.clock:return
	if job.has("driver") and job.k>=0 and c.bag.total()==0:
		var box:=_box_at(job.box)
		if box>=0 and f.boxes[box].bag.total()>=BATCH:
			# Recheck a long walk to a seam. While the driver was away
			# the other miner may already have filled the station.
			job.k=-1
			r.reset_path()
	# A paused reservation may have been taken over, or completed, while
	# this worker was scouting or recovering from an injury.
	if job.k>=0 and (f.nodes.all[job.k].empty or _booked(1-i)==job.k):
		job.k=-1
		r.reset_path()
	if job.k<0:
		job.erase("stand")
		if job.has("driver"):
			var box:=_box_at(job.box)
			if box>=0 and f.boxes[box].bag.total()+c.bag.total()>=BATCH:
				if c.bag.total()>0:r.haul=true
				else:_carrier(i,dt)
				return
		if not r.queue.is_empty() and job.role in ["自由行動","自動作業"]:
			if c.bag.total():r.haul=true
			else:_finish(i)
			return
		if job.radius>0 and _remaining(job)>0:job.k=_next(i)
		if job.k<0:
			if c.bag.total():
				r.haul=true
				return
			if job.has("driver"):
				_carrier(i,dt)
				return
			if (job.has("amount") and f.shipped.get(job.item,0)<job.amount) or job.role in ["自由行動","自動作業"]:
				c.status=r.survey_status
				if _remaining(job)<=0:c.status=TRANSIT
				elif job.has("amount") and not r.queue.is_empty() and r.queue.front().type=="move":
					# Use only the player's next scouting waypoint. Keep the
					# absolute delivery goal and the rest of the queue intact.
					r.queue.insert(1,job)
					_finish(i)
					return
				r.idle_until=f.clock+.75
				return
			_finish(i)
			return
	var k:int=job.k
	var s:Dictionary=f.nodes.all[k]
	var why:String=f.nodes.reason(k,i)
	if why!="":
		if why.contains("バッグ") and c.bag.total():
			r.haul=true
			return
		c.status=why
		job.k=-1
		return
	var striking:bool=s.art in ["granite","moss","vein","rich","core","crystal","oak","fir","maple"]
	var step:=_approach(i,s,striking,dt)
	if step<0:
		if job.radius>0:
			r.ignore[k]=f.clock+6.0
			job.k=-1
			r.idle_until=f.clock+.2
		elif r.retry>f.clock:
			r.hold=true
			f.notice(c.name+"　"+r.warning)
		return
	if step==0:return
	c.face=c.pos.direction_to(s.pos)
	if striking:
		c.status="木を切る" if s.item==GameData.Item.WOOD else s.name+"を掘る"
		var period:=.90 if i==0 else .98
		_animate(i,"mine",period,k,period*14.0/24.0)
	else:
		c.status=s.name+"を拾う"
		_animate(i,"gather",.62,k,.34)

func _rescue(i:int,dt:float)->bool:
	var r:Runner=state[i]
	var c:Dictionary=f.crew[i]
	var patient:Dictionary=f.crew[1-i]
	if patient.hp>0 or c.hp<=RETREAT or c.policy=="逃げろ" or c.pos.distance_to(patient.pos)>280:
		r.assisting=false
		return false
	var step:=_go(i,patient.pos,33.0,dt,patient.name+"を救助")
	if step<0:
		r.assisting=false
		return false
	r.assisting=true
	if step==1:
		patient.hp=20.0
		state[1-i].limp=false
		state[1-i].resting=true
		r.assisting=false
		f.notice(c.name+"が"+patient.name+"を救助")
	return true

func _tick(i:int,dt:float):
	var r:Runner=state[i]
	var c:Dictionary=f.crew[i]
	c.action="idle"
	# A carried-out rescue must be renewed each tick. Retreat, manual input
	# or a hit should never leave the patient waiting for an absent rescuer.
	r.assisting=false
	if r.cover_until>=0:
		if f.returning or r.resting or c.hp<=RETREAT or not r.manual.is_zero_approx():
			_end_cover(i)
		elif r.cover_until<=f.clock:
			if c.pos.distance_to(f.crew[1-i].pos)<=COVER_RANGE and (danger_for(1-i)>=0 or danger_for(i)>=0):
				r.cover_until=f.clock+COVER_GRACE
			else:
				_end_cover(i)
	if r.animation in ["mine","gather","attack"] and (f.returning or not r.manual.is_zero_approx()):
		r.interrupt()
	if r.animation!="":
		_animated(i,dt)
		return
	if c.pos.distance_to(f.BASE)>29.0:r.complete=false
	if c.hp<=RETREAT:r.resting=true
	if f.returning or r.resting or c.policy=="逃げろ":
		if c.hp<=0 and state[1-i].assisting and not f.returning:
			c.status="救助待ち"
			return
		var delivered:=_to_ship(i,dt,"舟に逃げる" if not f.returning else "舟へ帰る",r.cart)
		if r.resting and r.complete:
			c.hp=minf(100.0,c.hp+dt*6.0)
			c.status="舟で手当て" if delivered else "手当て中・舟が満載"
			r.limp=false
			if c.hp>=65:r.resting=false
		elif delivered and c.policy=="逃げろ":c.status="舟で待機"
		return
	if r.frozen>f.clock:
		c.status="餌を渡す"
		return
	if not r.manual.is_zero_approx():
		if not r.hold or r.warning!="":r.interrupt()
		r.hold=true
		r.cart=r.loaded
		c.face=r.manual
		if _step(i,r.manual*_velocity(i)*dt):
			c.action="walk"
			c.status="探索中"
		else:
			c.status=f.terrain.blocked_reason(c.pos+c.face*10.0,i,false)
			if c.status=="":c.status="この道は通れません"
		return
	# New instructions may change the job and its path. Keep the loaded
	# cart attached until a real delivery and before planning another job.
	if r.loaded:
		if r.hold:c.status="荷車で待機"
		elif f.clock<r.secured_at:c.status="荷を固定　%d個"%cargo_pack(i).total()
		else:_to_ship(i,dt,"荷車で舟へ　%d個"%cargo_pack(i).total(),true)
		return
	if _rescue(i,dt):return
	if not r.hold and r.job.get("type")=="fight":
		_fight(i,r.job.k,dt,true)
		return
	if r.watch<=f.clock:
		r.watch=f.clock+.16
		var k:=_threat(i)
		if r.reactive<0:r.engage_from=c.pos
		# Self defence only covers a short stretch around an interrupted job.
		if r.reactive>=0 and (c.pos.distance_to(r.engage_from)>180 or (k>=0 and f.wild.all[k].pos.distance_to(r.engage_from)>225)):
			k=-1
			r.watch=f.clock+3
			r.reset_path()
		r.reactive=k
	if _valid_mob(r.reactive) and not _safe(r.reactive,i) and _responds(i,r.reactive):
		_fight(i,r.reactive,dt,false)
		return
	if r.cover_until>=0:
		var ward:Dictionary=f.crew[1-i]
		var result:=_go(i,ward.pos,48.,dt,ward.name+"の護衛へ")
		if result>0:c.status=ward.name+"を護衛中"
		if result<0:
			_end_cover(i)
			f.notice(c.name+"は護衛に行けません　元の仕事に戻ります")
		return
	if r.hold:
		c.status=r.warning if r.warning!="" else ("待機　再開できます" if r.job.size() else "待機")
		return
	match r.job.get("type",""):
		"move":
			var step:=_go(i,r.job.to,5.0,dt,"移動中")
			if step>0:_finish(i)
			elif step<0:
				r.hold=true
				f.notice(c.name+"　"+r.warning)
		"follow":
			var who:Dictionary=f.crew[1-i]
			if _go(i,who.pos,56,dt,who.name+"についていく")>0:
				c.status="戦わず付きそう" if _refuses_combat(i) else c.role+"中"
		"work":_work(i,dt)
		"carrier":_carrier(i,dt)
		"home":
			if _to_ship(i,dt,"舟に戻る",r.cart):_finish(i)
		_: c.status="待機"

func tick(dt:float):
	supply_step=false
	for i in 2:
		_tick(i,dt)
		if f.crew[i].action in ["mine","gather"]:supply_step=true
		state[i].manual=Vector2.ZERO
