extends RefCounted
## Small work queue for the two existing field jobs. No warehouse writes here.
## Each ore unit is in exactly one place: a loose Spot, Job.held, stock or BaseStorage.
const Map := preload("valley.gd")
const HARD := Vector2(904,536)
const SITES := [Vector2(920,604), Vector2(756,516)]
const NAMES := ["露頭脇", "橋のたもと"]
const COST := {Map.WOOD:2, Map.STONE:1}
const CAP := 6
const DANGER := 0
var field
var site := -1
var stock := 0
var paused := false
var reason := ""
var orders := [] # references to still-visible resources, never saved as extra goods
var miner: Map.Job
var runner: Map.Job
var inbound: Map.Job
var cart: Map.Job
var to_ship := 0
var to_box := 0
var started := -1.0
var miner_path := 0.0
var cart_load_path := 0.0
var last_line := ""
var dispatch_at := 0.0

func _init(game) -> void:
	field = game

func site_name(i:int) -> String:
	return "森の南道" if field.grove and i==1 else NAMES[i]

func point() -> Vector2:
	return SITES[site]

# Two adjacent interaction points keep the courier, miner and box legible.
func drop_point() -> Vector2:
	return point()+Vector2(-20 if site==DANGER else 20,8)

func load_point() -> Vector2:
	return point()+Vector2(16 if site==DANGER else -12,12)

func ground() -> int:
	var n := 0
	for s in field.resources:
		if s.art=="ore": n += s.amount
	return n

func carried() -> int:
	var n := 0
	for j in [field.worker,field.encounter.job]:
		if j.held and j.held.item==Map.ORE: n += j.held.amount
	return n

func active() -> bool:
	return not orders.is_empty() or stock>0 or inbound!=null or cart!=null

func status() -> String:
	if field.returning: return "手荷物を舟へ　箱の中身は残る"
	if paused: return reason
	if stock==CAP: return "箱6/6　荷車を待機中"
	if field.grove and (cart or runner):return "荷車は根を避けて南道へ"
	if field.tidal and (cart or runner): return ("浮桟橋・直通" if field.paths.bridged else "荷車は南・満ち潮で減速")
	if field.wind and cart: return cart.label+" 荷車 ×"+str(cart.held.amount)+("　鉄輪 1.5倍" if field.wheels else "")
	if field.wind and runner and runner.task==Map.Task.GO and runner!=inbound: return runner.label+"が箱へ　"+("南の近道" if field.paths.bridged else "細坂不可・北を迂回")
	if stock and runner and not cart and (inbound or not orders.is_empty()): return "荷車待機　次の荷とまとめる"
	if cart: return cart.label+"が舟へ　鉄鉱石×"+str(cart.held.amount)
	if inbound: return inbound.label+("が集荷箱へ" if site>=0 else "が舟へ直送")
	if stock and not runner and orders.is_empty(): return "運搬できる仲間を待機中"
	if not orders.is_empty():
		if not miner or field.busy(miner): return "採取できる仲間を待機中"
		if miner.target and miner.target.hp:
			return miner.label+"が採掘中"+("　次の予約 ×%d" % (orders.size()-1) if orders.size()>1 else "")
		return miner.label+"が回収中"
	if stock: return runner.label+"が集荷へ"
	if ground()>0 and not field.team.goal.has(Map.ORE):
		return "地面に鉄鉱石　回収目標か袋を選択"
	return last_line if last_line else ("鉄露頭を選んで採掘・運搬　追加可" if site>=0 else "集荷箱なし・舟へ直送")

func log_event(event: String) -> void:
	print("RELAY ",event," site=",site," ground=",ground()," box=",stock," moving=",carried(),
		" stored=",field.delivered.get(Map.ORE,0)," mine_px=",roundi(miner_path)," cart_px=",roundi(cart_load_path)," dock_trips=",to_ship," box_trips=",to_box,
		" t=",snappedf(field.clock,0.001)," elapsed=",snappedf(field.clock-started,0.001) if started>=0 else 0.0)

func shortfall() -> String:
	return "" if site>=0 else supplies_needed(field.main)

static func supplies_needed(main) -> String:
	var missing:=PackedStringArray()
	for k in COST:
		var n:int=COST[k]-main.warehouse_discard_limit(k)
		if n>0:missing.append(("木" if k==Map.WOOD else "石")+str(n))
	return "・".join(missing)

func delivery_text() -> String:
	if site>=0:return "荷車便　"+site_name(site)
	var need:=shortfall()
	return "徒歩便　箱に"+need+"不足" if need else "徒歩便　箱を置くと荷車便"

func place(index: int) -> bool:
	if field.returning or index<0 or index>=SITES.size() or index==site: return false
	if armed or remaining()>0:
		field.notice("罠がある間は移設できません")
		return false
	if active() or carried()>0:
		field.notice("回収中・箱に荷あり　移設できません")
		return false
	var dest: Vector2 = SITES[index]
	if field.paths.cart_route(dest,field.worker.dock).is_empty():
		field.notice("設置先までの道がありません")
		return false
	if site<0:
		var missing:=shortfall()
		if missing:
			field.notice("箱に"+missing+"不足。徒歩便は使えます",4)
			return false
		if not field.main.storage.take_set(COST): return false
	site = index
	last_line = ""
	field.notice("集荷箱を設置　"+site_name(site))
	log_event("placed")
	return true

func _capable(j: Map.Job,s: Map.Spot) -> bool:
	return field.team.on_shift(j) and field.health(j)>FieldOperations.RETREAT_HP and (s.art!="rich" or field.iron_pick(j))

func _free(j: Map.Job) -> bool:
	return field.team.on_shift(j) and j.task==Map.Task.IDLE and not j.held and field.health(j)>FieldOperations.RETREAT_HP and not field.busy(j) and not (field.direct.manual and j==field.encounter.job)

func _other(j: Map.Job) -> Map.Job:
	return field.worker if j==field.encounter.job else field.encounter.job

func _begin() -> void:
	if started>=0: return
	started = field.clock
	to_ship = 0
	to_box = 0
	miner_path = 0
	cart_load_path = 0
	last_line = ""
	log_event("start")

func request(s: Map.Spot) -> void:
	if orders.has(s):
		field.notice("回収を予約済みです")
		return
	if s.art=="rich" and not (field.iron_pick(field.worker) or field.iron_pick(field.encounter.job)):
		field.notice("鉄製ピッケル以上が必要　作業台Lv.2から")
		return
	if not _capable(field.worker,s) and not _capable(field.encounter.job,s):
		field.notice("担当できる仲間が療養中です")
		return
	if s in [field.worker.target,field.encounter.job.target]: return
	_begin()
	orders.append(s)
	log_event("queue "+s.art+" count="+str(orders.size()))
	field.notice("鉄鉱石の採掘と回収を予約" if s.hp else "鉄鉱石の回収を予約")
	dispatch_at = 0.0
	tick()

func replace_order(source: Map.Spot, bags: Array) -> void:
	if not orders.has(source): return
	orders.erase(source)
	orders = bags + orders
	log_event("mined")
	field.notice("鉄鉱石 ×%d　回収に向かいます" % (bags.size()*source.amount))

func block(why: String) -> void:
	if paused: return
	paused = true
	reason = why
	field.notice(why)
	log_event("pause "+why)

func toggle() -> void:
	if not active() or field.returning: return
	if not paused:
		block("回収を中断中　再開できます")
		return
	paused = false
	reason = ""
	for j in [inbound,cart]:
		if j and j.held and not field.busy(j): field.resume_job(j)
	for j in [miner,runner]:
		if j and not j.held and owns(j) and not field.busy(j) and j.task==Map.Task.GO:
			field.resume_job(j)
	log_event("resume")
	dispatch_at = 0.0
	tick()

func owns(j: Map.Job) -> bool:
	return j==inbound or j==cart or orders.has(j.target) or (j==runner and j.task==Map.Task.GO and not j.route.is_empty() and j.route[-1]==load_point())

func detach(j:Map.Job) -> void:
	# A departing carrier still owns the physical load until reaching the dock.
	if j==runner and j!=cart: runner=null
	if j==miner: miner=null
	dispatch_at=0.0

func interrupt(j: Map.Job) -> void:
	if not owns(j) or j.held: return
	block("回収を中断中　再開できます")
	if j==runner: runner=null

func can_step(j: Map.Job) -> bool:
	if field.returning or field.team.leaving(j) or not owns(j) or field.health(j)<=FieldOperations.RETREAT_HP: return true
	if paused: return false
	if j.task in [Map.Task.GO,Map.Task.HAUL] and j.step<j.route.size() and not field.paths.open(j.route[j.step]):
		block("道が塞がっています　再開で再探索")
		return false
	return true

func box_bound(j: Map.Job) -> bool:
	return site>=0 and not field.returning and not field.team.leaving(j) and field.health(j)>FieldOperations.RETREAT_HP and (j==inbound or (j.target and not j.target.hp and orders.has(j.target)))

func pickup(j: Map.Job) -> void:
	orders.erase(j.held)
	inbound = j
	log_event("pickup "+j.label)

func store(j: Map.Job) -> void:
	# Invoked only on actual arrival at the box, including after a dodge.
	if j.actor.distance_to(drop_point())>3 or stock+j.held.amount>CAP:
		block("集荷箱までの道か空きが不足")
		return
	stock += j.held.amount
	j.held = null
	j.idle()
	inbound = null
	to_box += 1
	log_event("boxed "+j.label)
	dispatch_at = 0.0

func deposited(j: Map.Job) -> void:
	if j==inbound: inbound = null
	if j==cart:
		cart = null
		runner = null
	to_ship += 1
	log_event("dock "+j.label)
	if not active():
		last_line = "舟へ%d便　%.1f秒で入庫" % [to_ship,field.clock-started]
		if not field.returning: field.notice(last_line,4.0)
		log_event("complete")
		started = -1
		paused = false
		miner = null
	dispatch_at = 0.0

func _send_miner(s: Map.Spot) -> void:
	if miner and miner.target==s: return
	if not field.resources.has(s):
		orders.pop_front()
		return
	if not _capable(field.worker,s) and not _capable(field.encounter.job,s):
		block("退避中　仕事で再開" if field.team.leaving(field.worker) or field.team.leaving(field.encounter.job) else "担当者が療養中　舟へ帰還してください")
		return
	if site>=0 and stock+s.amount>CAP:
		miner = null # single healthy member can switch to the cart
		return
	if not s.hp and site<0 and field.main.storage.free_for(Map.ORE)<s.amount:
		block("積載枠不足　鉄鉱石は地面に残る")
		return
	var preferred: Map.Job = miner if miner else field.controlled
	if field.team.goal.has(Map.ORE) and field.iron_pick(_other(preferred)) and not field.iron_pick(preferred):
		preferred=_other(preferred)
	miner = null
	for j in [preferred,_other(preferred)]:
		if j==cart or not _free(j) or not _capable(j,s): continue
		if j==runner and stock: continue
		miner = j
		if miner==runner: runner=null
		var path: PackedVector2Array = field.path_for(s,miner)
		if path.is_empty():
			block("採取地点へ通れません　再開で再探索")
			return
		miner.target = s
		miner.walk(Map.Task.GO,path)
		log_event("go "+miner.label)
		return

func tick() -> void:
	if field.returning or paused or not active() or field.clock<dispatch_at: return
	dispatch_at = field.clock+0.10
	_begin()
	if not orders.is_empty() and not inbound: _send_miner(orders[0])
	if paused or site<0 or cart or (not stock and not inbound and not miner): return
	_send_cart()

func _send_cart() -> void:
	# Let the miner fill an available slot. Do not expose an empty courier
	# to the nest when no ore can be unloaded at the ship.
	if field.main.storage.free_for(Map.ORE)<=0:
		var no_more_room: bool = orders.is_empty() or stock+orders[0].amount>CAP
		if stock and not inbound and no_more_room:
			block("積載枠不足　集荷箱に保管中")
		return
	if not runner and stock and field.team.leaving(field.worker) and field.team.leaving(field.encounter.job):
		block("退避中　仕事で再開")
		return
	if runner and not owns(runner) and not _free(runner): runner=null
	if not runner:
		var prefer: Map.Job = _other(miner) if miner else field.worker
		for j in [prefer,_other(prefer)]:
			if not _free(j) or (j==miner and not orders.is_empty()): continue
			runner = j
			break
	if not runner or not _free(runner):
		if not runner and stock and field.health(field.worker)<=FieldOperations.RETREAT_HP and field.health(field.encounter.job)<=FieldOperations.RETREAT_HP:
			block("運搬役が療養中　箱に保管中")
		return
	if runner.actor.distance_to(load_point())>3:
		var path: PackedVector2Array = field.paths.approach_box(runner.actor,load_point())
		if path.is_empty():
			block("集荷箱へ通れません　再開で再探索")
			return
		runner.walk(Map.Task.GO,path)
		log_event("dispatch "+runner.label)
		return
	if not stock: return
	var next_amount: int = inbound.held.amount if inbound else (orders[0].amount if not orders.is_empty() else 0)
	if next_amount>0 and stock+next_amount<=CAP and miner and field.health(miner)>FieldOperations.RETREAT_HP:
		return # wait for second sack
	var n := mini(stock,GameData.HANDCART_LIMIT)
	n = mini(n,field.main.storage.free_for(Map.ORE))
	if n<=0:
		block("積載枠不足　集荷箱に保管中")
		return
	var route: PackedVector2Array = field.cart_path(runner)
	if route.is_empty():
		block("荷車道が通れません　箱に保管中")
		return
	cart = runner
	cart.held = Map.Spot.new(int(point().x),int(point().y),"ore",n)
	stock -= n
	cart.walk(Map.Task.HAUL,route)
	log_event("cart "+cart.label)


# A single-use obstacle for the wild charge at the exposed loading point.
# Armed traps survive departure. Time already spent immobilising a bug does not.
const SNARE_COST := {Map.WOOD:1, GameData.Item.IRON:1}
const HOLD_SECONDS := 10.0
var armed := false
var hold_until := -1.0

func remaining() -> float:
	return maxf(0.0,hold_until-field.clock)

func can_pay_snare() -> bool:
	for item in SNARE_COST:
		if field.main.warehouse_discard_limit(item)<SNARE_COST[item]: return false
	return true

func arm() -> bool:
	var c = field.encounter
	if field.returning or field.joined or field.defeated or site!=DANGER or armed or remaining()>0: return false
	if c.phase!=field.Tame.Phase.WILD:
		field.notice("戦闘中は設置できません")
		return false
	if not can_pay_snare() or not field.main.storage.take_set(SNARE_COST):
		field.notice("木材1・鉄1が必要　舟で鉄鉱石を精錬")
		return false
	armed = true
	field.notice("罠を設置　通行時に10秒足止め")
	log_event("armed")
	return true

func intercept() -> bool:
	# Called only before a wild creature initiates a new warning. Never
	# interrupt a dash, a red warning or a player-initiated encounter.
	if remaining()>0: return true
	if not armed: return false
	armed = false
	hold_until = field.clock + HOLD_SECONDS
	field.notice("罠が作動　運搬班はそのまま通過")
	log_event("snared")
	return true
