extends RefCounted
## Short-lived orders for a single field visit. No item counts are stored here.
const Map = preload("valley.gd")
const Tame = preload("taming.gd")
enum { WORK, RESPOND, LEAVE }
const NAMES := ["仕事", "対応", "退避"]
const BOTH := 3
const GOALS := [
	{Map.WOOD:18, Map.STONE:6, Map.ORE:3},
	{Map.WOOD:12}, {Map.WOOD:6,Map.STONE:3}, {Map.ORE:3}, {Map.ORE:6}
]
const GROVE_GOALS := [
	{Map.VINE:2}, {Map.FRUIT:6}, {Map.WOOD:6,Map.STONE:3}, {Map.FRUIT:6}, {Map.ORE:6}
]
const TIDE_GOALS := [
	{Map.FLAX:4,Map.GEM:2}, {Map.FLAX:4}, {Map.GEM:2}, {Map.GEM:3}, {Map.ORE:6}
]
var f
var deep_only:=false
var selected_row:=-1
var mask := 2
var custom := false
# Local orders never contribute stock to a delivery goal. References to
# spots are rechecked after combat, regrowth and every other actor's pickup.
const RADIUS := 240.0
var duties := [{},{}]
var picking := ""
var camera_drag := false

func select(bits:int,shift:bool) -> void:
	picking=""
	mask=mask^bits if shift else bits
	custom=true
	if not shift and mask in [1,2]:f.select_crew(0 if mask==1 else 1)

func hit(p:Vector2)->int:
	for i in 2:
		if Rect2(who(i).actor-Vector2(16,42),Vector2(32,48)).has_point(p):return i
	return -1

func command(kind:String)->void:
	picking=""
	if kind=="全員":
		mask=0
		for i in 2:
			if f.health(who(i))>FieldOperations.RETREAT_HP:mask|=1<<i
		custom=true
		return
	if not mask:
		f.notice("先に仲間を選ぼう")
		return
	if kind in ["追従","範囲採取"]:
		picking=kind
		f.notice("追従先の仲間をクリック" if kind=="追従" else "範囲の中心にする資源をクリック")
		return
	for i in 2:
		if mask & (1<<i):_local(i,kind,who(i).actor)

func _local(i:int,kind:String,center:Vector2,spot=null)->void:
	var j:=who(i)
	if j.held or f.busy(j) or leaving(j) or f.health(j)<=FieldOperations.RETREAT_HP or f.relay.owns(j):
		f.notice(j.label+"は運搬・戦闘・退避を優先中")
		return
	if i==0:f.direct.reset()
	f._before_order(j)
	j.idle()
	policy[i]=WORK
	duties[i]={"kind":kind,"center":center,"first":spot,"item":spot.item if spot else -1}
	check_at=0

func choose(p:Vector2)->void:
	if picking=="追従":
		var leader:=hit(p)
		if leader<0 or not (mask & (1<<(1-leader))) or duties[leader].get("kind")=="追従" or leaving(who(leader)) or f.health(who(leader))<=FieldOperations.RETREAT_HP:
			f.notice("追従先を確認してください")
			return
		_local(1-leader,picking,who(leader).actor)
	else:
		var s=f.at(p)
		if not s or s.art in ["bedrock","rich"] or f.relay.orders.has(s):
			f.notice("通常の採取対象を選んでください")
			return
		for i in 2:
			if mask & (1<<i):_local(i,picking,s.pos,s)
	picking=""

func _local_tick(i:int)->void:
	var d:Dictionary=duties[i]
	var j:=who(i)
	if d.is_empty() or j.held or leaving(j) or f.busy(j) or f.relay.owns(j) or f.packs[i].unloading or (i==0 and f.direct.manual):return
	if d.kind=="追従":
		var leader:=who(1-i)
		if leaving(leader) or f.health(leader)<=FieldOperations.RETREAT_HP:
			duties[i]={}
			j.idle()
			return
		var gap:=j.actor.distance_to(leader.actor)
		if gap>=32. and gap<=60.:
			if j.task==Map.Task.GO:j.idle()
			return
		if j.task==Map.Task.IDLE or d.center.distance_to(leader.actor)>26.:
			d.center=leader.actor
			var back:=leader.actor.direction_to(j.actor) if gap>1. else Vector2.RIGHT
			for turn in [0.,PI/2.,-PI/2.,PI]:
				var dest:=leader.actor+back.rotated(turn)*48.
				if not f.paths.open(dest):continue
				var path:PackedVector2Array=f._travel(j,dest)
				if not path.is_empty():
					j.walk(Map.Task.GO,path)
					return
			if gap>60.:
				var route:PackedVector2Array=f._travel(j,leader.actor)
				if not route.is_empty():j.walk(Map.Task.GO,route)
		return
	if j.task!=Map.Task.IDLE or f.clock<d.get("retry",0.):return
	if d.kind=="位置維持":
		if j.actor.distance_to(d.center)>15.:
			var path:PackedVector2Array=f._travel(j,d.center)
			if not path.is_empty():j.walk(Map.Task.GO,path)
		return
	var nearest:=INF
	var target:Map.Spot
	var space_needed:=false
	for s in f.resources:
		if s.art in ["bedrock","rich"] or f.relay.orders.has(s) or f.missing(j,s):continue
		if s.item==Map.ORE and f.relay.site>=0 and s.pos.x>520:continue
		if s==who(1-i).target or s==f.packs[1-i].waiting or s==pending[1-i]:continue
		if d.item>=0 and s.item!=d.item:continue
		if d.center.distance_to(s.pos)>RADIUS:continue
		var distance:float=0 if s==d.first else j.actor.distance_to(s.pos)
		if distance>=nearest or f.path_for(s,j).is_empty():continue
		if not f.packs[i].fits(s.item,1):
			space_needed=true
			continue
		target=s
		nearest=distance
	if target:
		d.first=null
		f._collect_at(j,target)
	elif space_needed:
		if not f._go_unload(j):d.retry=f.clock+2.
	elif d.kind!="自由行動":
		duties[i]={}
		f.notice(j.label+"　範囲の採取を終了")

# The short outings have a separate two-person pathfinder and scripted
# encounters. Reuse their hold duty, including its relay and rescue checks.
func place_line(a:Vector2,b:Vector2,commit:=false)->Array:
	if f.returning or mask!=BOTH or a==b:return []
	var axis:=a.direction_to(b)
	var half:=maxf(25.,a.distance_to(b)*.5)
	var ends:=[(a+b)*.5-axis*half,(a+b)*.5+axis*half]
	if who(0).actor.dot(axis)>who(1).actor.dot(axis):ends.reverse()
	var slots:=[]
	for i in 2:
		var j:=who(i)
		var dest:=Vector2.INF
		if not j.held and not f.busy(j) and not leaving(j) and f.health(j)>FieldOperations.RETREAT_HP and not f.relay.owns(j):
			for n in 17:
				var p:Vector2=ends[i]
				if n>0:p+=axis.rotated((n-1)*PI/4.)*(28. if n<=8 else 52.)
				if not f.paths.open(p) or (i==1 and p.distance_to(slots[0].p)<47.):continue
				if f._travel(j,p).is_empty():continue
				dest=p
				break
		slots.append({"p":dest,"ideal":ends[i]})
	if commit:
		if not slots[0].p.is_finite() or not slots[1].p.is_finite():
			f.notice("２人が配置できる場所を選んでください")
		else:
			for i in 2:_local(i,"位置維持",slots[i].p)
	return slots

func issue(p:Vector2)->void:
	var saved=f.controlled
	var spot=f.at(p)
	var enemy:bool=(not f.defeated and p.distance_to(f.encounter.pos-Vector2(0,9))<25) or (f.goat and f.goat.picked(p))
	if enemy:
		if mask&1:
			if duties[0].get("kind") in ["追従","位置維持"]:duties[0]={}
			f.order(p)
		else:f.notice("この相手への攻撃にはネズ吉を選択")
		return
	var placed:=false
	for i in 2:
		if not (mask & (1<<i)):continue
		var j:=who(i)
		if j.held or leaving(j) or f.busy(j) or f.health(j)<=FieldOperations.RETREAT_HP:continue
		f.controlled=j
		if spot:
			if f.missing(j,spot) and mask==BOTH and not f.missing(who(1-i),spot):continue
			f.order(p)
			break
		if Map.View.ship_rect(Map.BASE).has_point(p):
			f.order(p)
			continue
		var dest:=p
		if placed or (mask!=BOTH and p.distance_to(who(1-i).actor)<30):
			for offset in [Vector2(48,0),Vector2(-48,0),Vector2(0,48),Vector2(0,-48)]:
				if not f.at(p+offset) and not f._travel(j,p+offset).is_empty():
					dest=p+offset
					break
			if dest==p:continue
		f.walk_order(j,dest)
		placed=true
	f.controlled=saved

var policy := [WORK,WORK]
var paused := [false,false]
var blocked := ["",""]
var parked := [false,false]
var pending := [null,null]
var goal := {}
var enrolled := 0
var base := {}
var start := 0.0
var trips := 0
# J asks for fruit from two specific hollow bushes. Orchard fruit is the
# same warehouse item. Mark the actual pickup so changing courier mid-trip
# cannot turn the explorer's separate harvest into a completed request.
var hollow_order:=false
var hollow_cargo:Array[int]=[0,0]
var hollow_delivered:=0
var check_at := 0.0
var reason := ""
var message := ""

func _init(field):
	f = field

func who(i: int) -> Map.Job:
	return f.worker if i==1 else f.encounter.job

func index(j: Map.Job) -> int:
	return 1 if j==f.worker else 0

func leaving(j: Map.Job) -> bool:
	return policy[index(j)] == LEAVE

func on_shift(j:Map.Job) -> bool:
	return not leaving(j) and (not goal.has(Map.ORE) or (not paused[index(j)] and (enrolled & (1<<index(j)))!=0))

func scope() -> String:
	if not mask:return "未選択"
	if mask==BOTH: return "選択 2" if custom else "全員"
	return who(0 if mask==1 else 1).label

func cycle() -> void:
	if mask!=BOTH:
		mask=BOTH
		custom=false
	else:
		mask=1<<index(f.controlled)

func toggle(i:int) -> void:
	var bit := 1<<i
	mask=bit if not custom or mask==bit else mask^bit
	custom=true

func eligible(j: Map.Job) -> bool:
	return not leaving(j) and not paused[index(j)] and f.health(j)>FieldOperations.RETREAT_HP

# A warning belongs to one crew member. Keep the order strip's selection.
func pull_clear(i:int) -> void:
	if i<0 or i>1 or f.returning or leaving(who(i)):return
	var previous_mask:=mask
	mask=1<<i
	act(LEAVE)
	mask=previous_mask

func act(mode:int) -> void:
	if f.returning: return
	var denied := false
	for i in 2:
		if not (mask & (1<<i)): continue
		var j:=who(i)
		if f.health(j)<=FieldOperations.RETREAT_HP:
			denied=true
			evacuate(j)
			continue
		if mode==LEAVE:
			evacuate(j)
			continue
		duties[i]={}
		blocked[i]=""
		policy[i]=mode
		paused[i]=false
		# Evacuation computed a path to the ship. An early resume changes
		# the recipient back to the box; update the physical route as well.
		var was_heading_home:bool=parked[i]
		parked[i]=false
		if was_heading_home and not f.busy(j):
			if j.held: f.resume_job(j)
			else: j.idle()
		if mode==WORK and i==0:
			if f.goat:f.goat.cancel()
			f.encounter.disengage()
		# Restore the assigned fruit courier, leaving the other pair of hands free.
		if not goal.is_empty() and not (f.grove and deep_only and enrolled!=BOTH and eligible(who(0 if enrolled==1 else 1))):
			enrolled |= (1<<i)
	if mode!=LEAVE and f.relay.paused and f.relay.reason.begins_with("退避"):
		f.relay.toggle()
	check_at=0
	f.notice("HP 30％以下は退避を優先" if denied else scope()+"　"+NAMES[mode]+("・近くで自衛" if mode==RESPOND and mask==2 else ""))
	print("TEAM policy ",mask," ",NAMES[mode]," now=",policy," t=",f.clock)

func evacuate(j:Map.Job) -> void:
	var i:=index(j)
	if policy[i]!=LEAVE and j.target and not f.relay.owns(j): pending[i]=j.target
	policy[i]=LEAVE
	parked[i]=false
	paused[i]=false
	if i==0:
		f.direct.reset()
		if f.goat:f.goat.cancel()
		f.encounter.disengage()
	f.cancel_pack_trip(j)
	f.relay.detach(j)
	j.target=null
	if not j.held: j.idle()
	if not f.busy(j): head_home(j)

func head_home(j:Map.Job) -> void:
	var i:=index(j)
	parked[i]=true
	if j.actor.distance_to(j.dock)<=3 and not j.held:
		j.idle()
		f._deposit_pack(j)
		return
	var path:PackedVector2Array=f.ship_path(j)
	if path.is_empty():
		# Do not lose a load or retry continuously at an impassable crossing.
		j.task=Map.Task.IDLE
		j.route.clear()
		f.notice(j.label+"　帰路が閉塞・再指示で再探索")
		return
	j.walk(Map.Task.HAUL if j.held else Map.Task.GO,path)

func resume(j:Map.Job) -> void:
	if leaving(j):
		if not f.busy(j): head_home(j)
		else: parked[index(j)]=false

# A proposal for this field only. Do not count the ship's old stock or any
# visual marker. Same rules as assignment: manual-only sites are excluded.
func _matches(s:Map.Spot,item:int,deep:bool) -> bool:
	if s.item!=item or s.art in ["bedrock","rich","twig","pebble"]:return false
	if item==Map.FRUIT: return deep==(s.art in ["bower","heartfruit"])
	if deep and s.art=="crystal":return false
	if not deep and s.art=="core":return false
	return true

func _prerequisite(s:Map.Spot) -> String:
	var why:=""
	var alt:=""
	for i in 2:
		var j:=who(i)
		var gate:String=f.missing(j,s)
		if mask & (1<<i):
			if gate.is_empty():return ""
			why=gate
		elif gate.is_empty():
			alt=j.label+"を対象に追加"
	return alt if alt else why

func offer(i:int) -> Dictionary:
	var deep:bool=(f.tidal or f.grove) and i==3
	var wants:Dictionary=(GROVE_GOALS if f.grove else (TIDE_GOALS if f.tidal else GOALS))[i]
	# If the two vines alone would leave the first basket unfinished,
	# include the missing wood in the same ordinary delivery.
	if f.grove and i==0 and not f.creel and f.main.creel_status()=="":
		var missing:=maxi(0,2-f.main.warehouse_discard_limit(Map.WOOD))
		if missing and f.main.storage.free_for(Map.WOOD)>=3:
			wants=wants.duplicate()
			wants[Map.WOOD]=missing
	var ticket:=0
	# Only adjust the optional full valley trip. Round to whole
	# rocks and keep the nearby provision route and all other stops intact.
	if i==0 and not (f.wind or f.tidal or f.grove) and f.main.quarry_town_loop!=null:
		var t=f.main.town
		if t.supply=="accepted" and t.supply_item==Map.STONE:
			ticket=f.main.quarry_town_loop.supply_gap(Map.STONE,t.supply_count)
			if ticket>int(wants[Map.STONE]):
				wants=wants.duplicate()
				wants[Map.STONE]=ticket
	var plan:={}
	var issue:=""
	for k in wants:
		var batch:=1
		var total:int=f.relay.stock+f.relay.carried() if k==Map.ORE else 0
		for j in 2:
			if mask & (1<<j):total+=f.packs[j].count(k)
		for s in f.resources:
			if not _matches(s,k,deep):continue
			var gate:=_prerequisite(s)
			if gate:
				issue=gate
				continue
			total+=s.amount
			if k==Map.STONE:batch=maxi(batch,s.amount)
		if total>0:
			var requested:int=wants[k]
			if k==Map.STONE and ticket>int(GOALS[0][Map.STONE]):
				requested=ceili(ticket/float(batch))*batch
				wants[k]=requested
			plan[k]=mini(total,requested)
	if plan.is_empty() and not issue:
		if wants.has(Map.ORE) and f.resources.any(func(s):return s.art=="rich"):
			issue="普通の鉄なし　硬い露頭は別指定"
		elif wants.has(Map.GEM):
			issue="深層は回収済み" if deep else "浅い晶柱は回収済み"
		else:issue="ここでは回収済み"
	return {"load":plan,"partial":plan!=wants,"hint":issue,"ticket":ticket}

func quantities(loads:Dictionary) -> String:
	var names:={Map.WOOD:"木",Map.STONE:"石",Map.ORE:"鉄鉱",Map.FLAX:"潮麻",Map.GEM:"澄晶",Map.VINE:"蔓",Map.FRUIT:"食料"}
	var parts:PackedStringArray=[]
	for item in loads:parts.append(names[item]+str(loads[item]))
	return "・".join(parts)

func begin(n:int,confirmed:Dictionary={},from_hollow:=false) -> void:
	if not goal.is_empty():
		goal={}
		reason=""
		message=""
		f.notice("目標を解除　着手した作業は継続")
		return
	if n<0 or n>=GOALS.size(): return
	var requested:Dictionary=GROVE_GOALS[n] if f.grove else (TIDE_GOALS[n] if f.tidal else GOALS[n])
	_start_goal(n,confirmed if confirmed else requested,mask)
	hollow_order=from_hollow and f.grove and n==3


# Spoils stay on this map. The button offers only what is still loose.
func spoils() -> Dictionary:
	var loose:={}
	if f.defeated:
		for s in f.resources:
			if s.art in ["meat","shell"]: loose[s.item]=loose.get(s.item,0)+s.amount
	return loose


func claim_spoils() -> void:
	if f.returning or not goal.is_empty():return
	var load_now:=spoils()
	if load_now.is_empty():return
	# One free carrier makes the short round. Don't wake a retreating ally,
	# steal another person's order or change the selected crew for later.
	var carrier:=-1
	var distance:=INF
	for s in f.resources:
		if not load_now.has(s.item):continue
		if s in [who(0).target,who(1).target,f.packs[0].waiting,f.packs[1].waiting]:
			f.notice("戦利品は回収中です")
			return
		for i in 2:
			var j:=who(i)
			if not (mask & (1<<i)) or not eligible(j) or j.task!=Map.Task.IDLE:continue
			if j.held or f.busy(j) or f.relay.owns(j) or j==f.relay.runner or (i==0 and f.direct.manual):continue
			var d:=j.actor.distance_to(s.pos)
			if d<distance and not f.path_for(s,j).is_empty():
				distance=d
				carrier=i
	if carrier<0:
		f.notice("選択中の仲間と戦利品までの道を確認")
		return
	_start_goal(-1,load_now,1<<carrier)
	f.notice(who(carrier).label+"が戦利品を回収　舟まで運びます")


func _start_goal(n:int,load_now:Dictionary,scope_mask:int) -> void:
	selected_row=n
	deep_only=(f.tidal or f.grove) and n==3
	# One basket, one free hand. Keep the other member on their existing task.
	if f.grove and deep_only and scope_mask==BOTH and not f.packs[0].count(Map.FRUIT) and not f.packs[1].count(Map.FRUIT):
		for i in [1,0]:
			var courier:=who(i)
			if not leaving(courier) and f.health(courier)>FieldOperations.RETREAT_HP and not f.busy(courier) and courier.task==Map.Task.IDLE and not (i==0 and f.direct.manual):
				scope_mask=1<<i
				break
	hollow_order=false
	hollow_cargo.fill(0)
	hollow_delivered=0
	goal=load_now.duplicate()
	enrolled=scope_mask
	for i in 2:
		if enrolled & (1<<i):
			paused[i]=false
			duties[i]={}
	base=f.delivered.duplicate()
	trips=0
	start=f.clock
	check_at=0
	reason=""
	message=""
	print("TEAM start ",goal," mask=",enrolled," t=",start)

func stowed(j:Map.Job,spot:Map.Spot,taken:int)->void:
	if hollow_order and not goal.is_empty() and spot.art in ["bower","heartfruit"]:
		hollow_cargo[index(j)]+=taken

func arrived(j:Map.Job,n:int,food_delivered:int=0) -> void:
	if goal.is_empty() or n<=0: return
	if f.grove and goal.has(Map.FRUIT) and not food_delivered: return
	if hollow_order:
		var i:=index(j)
		var delivered:=mini(food_delivered,hollow_cargo[i])
		if delivered==0:return
		hollow_cargo[i]-=delivered
		hollow_delivered+=delivered
	trips+=1
	print("TEAM dock ",j.label," trips=",trips," at=",f.clock-start," count=",f.delivered)

func tally(k:int) -> int:
	if hollow_order and k==Map.FRUIT:return hollow_delivered
	return f.delivered.get(k,0)-base.get(k,0)

func progress() -> String:
	var rows:=PackedStringArray()
	for k in goal:
		rows.append(("%s%d/%d" % ["木" if k==Map.WOOD else {Map.STONE:"石",Map.FLAX:"潮麻",Map.GEM:"澄晶",Map.VINE:"蔓",Map.FRUIT:"食料",GameData.Item.MEAT:"肉",GameData.Item.CARAPACE:"殻"}.get(k,"鉱"),tally(k),goal[k]]))
	return " ".join(rows)

func _needed(k:int) -> int:
	var n:int=goal[k]-tally(k)
	for i in 2:
		var j:=who(i)
		if enrolled & (1<<i) and not paused[i]:
			n-=hollow_cargo[i] if hollow_order and k==Map.FRUIT else f.packs[i].count(k)
			if j.target and j.target.item==k: n-=j.target.amount
			if f.packs[i].waiting and f.packs[i].waiting.item==k: n-=f.packs[i].waiting.amount
	if k==Map.ORE:
		n-=f.relay.stock+f.relay.carried()
		for s in f.relay.orders:
			if s!=f.worker.target and s!=f.encounter.job.target: n-=s.amount
	return n

func _find(j: Map.Job) -> Map.Spot:
	var best:Map.Spot
	var score:=INF
	for k in goal:
		if _needed(k)<=0: continue
		for s in f.resources:
			if not _matches(s,k,deep_only) or f.missing(j,s):continue
			if s==f.worker.target or s==f.encounter.job.target or f.relay.orders.has(s): continue
			if f.packs[0].waiting==s or f.packs[1].waiting==s: continue
			var d:=j.actor.distance_to(s.pos)
			# Let the equipped miner take mineral jobs first. No permanent class.
			if k!=Map.WOOD and f.iron_pick(j): d-=520
			# The iron tool has only one owner. Let them start the long leg
			# immediately; the second carrier can finish both shoreside cuts.
			if k==Map.GEM and f.iron_pick(j) and f.tidal: d-=1024
			if k==Map.WOOD and j==f.worker: d-=380
			if k==Map.ORE and goal.size()>1: d+=350
			if d<score and not f.path_for(s,j).is_empty():
				score=d
				best=s
	return best

func _assign(j:Map.Job) -> void:
	var bag=f.bag_for(j)
	var target:=_find(j)
	if target and target.item==Map.ORE and f.relay.site>=0 and target.pos.x>520:
		# Reserve the next reachable seam before the first three items arrive.
		# Only references are queued. No transfer until the hauler reaches it.
		for slot in 2:
			f.relay.request(target)
			if not f.relay.orders.has(target) or _needed(Map.ORE)<=0: break
			target=_find(j)
			if not target or target.item!=Map.ORE or target.pos.x<=520: break
		return
	if bag.total() and (not target or not bag.fits(target.item,target.amount)):
		if not f._go_unload(j):
			paused[index(j)]=true
			blocked[index(j)]="満載・閉塞"
			reason="満載・閉塞　仕事で再開"
		return
	if target:
		f._collect_at(j,target)
		print("TEAM assign ",j.label," ",target.art," ",target.pos," t=",f.clock)
	elif not f.relay.active() and not f.worker.target and not f.encounter.job.target:
		if not f.packs[0].unloading and not f.packs[1].unloading:
			reason=_shortage()
			for s in f.resources:
				if s.item==Map.GEM and goal.has(Map.GEM) and _needed(Map.GEM)>0 and (s.art=="core")==deep_only and f.missing(j,s):
					reason=f.missing(j,s)
					break

func _shortage() -> String:
	# A specific, voluntary alternative when the last ordinary seam is gone.
	# Do not consume a hard deposit just because the normal goal was larger.
	if f.grove and deep_only and not f.creel: return "棘よけ籠が必要"
	if goal.has(Map.ORE) and _needed(Map.ORE)>0:
		if f.resources.any(func(s):return s.art in ["vein","ore"]):
			return "鉄鉱石までの道か担当を確認"
		if f.resources.any(func(s):return s.art=="rich"):
			if f.iron_pick(who(0)) or f.iron_pick(who(1)):return "普通の鉄は終了　硬い露頭を選択可"
			return "普通の鉄は終了　次は鉄製ピッケル"
		return "鉄は回収済み　別の現地へ"
	return "対象不足・経路を確認"

func tick() -> void:
	if f.returning: return
	for i in 2:
		var j:=who(i)
		if f.health(j)<=FieldOperations.RETREAT_HP and not leaving(j):
			evacuate(j)
		if leaving(j) and not parked[i] and not f.busy(j):
			head_home(j)
	if f.clock<check_at: return
	check_at=f.clock+0.17
	for i in 2:_local_tick(i)
	var c=f.encounter
	if policy[0]==RESPOND and not f.busy(c.job) and not f.defeated and not f.joined and eligible(c.job) and not c.job.held and not f.direct.manual:
		if c.phase==Tame.Phase.WILD and c.route.is_empty() and (c.pos.distance_to(c.hunter)<184 or (c.pos.distance_to(f.actor)<155 and c.hunter.distance_to(f.actor)<270)):
			c.start()
	for i in 2:
		if pending[i] and eligible(who(i)) and not f.busy(who(i)):
			var s=pending[i]
			pending[i]=null
			if who(i).task==Map.Task.IDLE and f.resources.has(s) and who(1-i).target!=s and not f.relay.orders.has(s):
				f._collect_at(who(i),s)
	if goal.is_empty(): return
	if goal.keys().all(func(k):return tally(k)>=goal[k]):
		message="入庫完了　%d便・%.1f秒" % [trips,f.clock-start]
		if f.grove and goal.has(Map.FRUIT):
			message=("うろから" if hollow_order else "食料")+"%d個　%d便・%.1f秒" % [tally(Map.FRUIT),trips,f.clock-start]
		print("TEAM complete ",progress()," trips=",trips," seconds=",snappedf(f.clock-start,0.01))
		f.notice(message,5)
		goal={}
		return
	reason=""
	var available:=false
	var priority: Array=[1,0]
	if (goal.size()==1 and goal.has(Map.ORE) or goal.has(Map.GEM)) and f.iron_pick(who(0)): priority=[0,1]
	for i in priority:
		var j:=who(i)
		if not duties[i].is_empty() or not (enrolled & (1<<i)) or not eligible(j): continue
		available=true
		if j.task!=Map.Task.IDLE or j.held or f.busy(j) or f.relay.owns(j) or j==f.relay.runner: continue
		if f.direct.manual and i==0: continue
		_assign(j)
	if not available: reason="待機中　仕事で再開"
	for i in 2:
		if paused[i] and blocked[i]:
			reason=who(i).label+" "+blocked[i]+"・仕事で再開"
			break
