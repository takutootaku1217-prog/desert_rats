extends Node2D
## The three inner clearings are part of the same expedition. Only the
## presentation changes. The outer floor keeps ticking in expedition.gd.
const Actor := preload("../crew_motion/crew_sprite.gd")
const Sheet := preload("../crew_motion/sheets.gd")
const Interface := preload("orchard_hud.gd")
const LAND := "res://scenes/valley/orchard_ground.gd"
const LIFE := "res://scenes/valley/orchard_wild.gd"
const Hunt := preload("forest_hunt.gd")
const HOLLOW := Vector2(612,268)
const SIZE := Vector2(2560,1440)
const SCREEN := Vector2(1280,720)
const SCALE := SIZE / Vector2(1672,941)
const BUSHES := [
	Vector2(323,552)*SCALE, Vector2(672,394)*SCALE,
	Vector2(865,365)*SCALE, Vector2(967,166)*SCALE,
	Vector2(1126,513)*SCALE, Vector2(1444,226)*SCALE
]
# Inside each path mouth, clear of the compass and lower controls even in
# the overview. These points lie on the same navigation grid as the exits.
const ENTRY := {
	6:{5:Vector2(1243,1184),7:Vector2(436,390),8:Vector2(2050,347)},
	7:{6:Vector2(512,1200),8:Vector2(2264,334)},
	8:{6:Vector2(1096,1208),7:Vector2(560,427)}
}
const TITLES := {5:"森の外周",6:"琥珀の果樹庭",7:"光茸の谷",8:"根渡りの泉"}
const DIR := {KEY_W:Vector2.UP,KEY_S:Vector2.DOWN,KEY_A:Vector2.LEFT,KEY_D:Vector2.RIGHT}
const ZOOMS := [0.5,0.75,1.0,1.3,1.7,2.2]
const PACE := 175.0
const PICK_TIME := 0.9
const FOOD := GameData.Item.FOOD

var field
var job
var buddy
var bag
var ground
var wild
var hunt := Hunt.new()
var wild_pick := ""
var hud := Interface.new()
var plane := Node2D.new()
var canopy := Node2D.new()
var units := []
var memory := {}
var clock := 0.0
var area := 5
var actor := Vector2.ZERO
var other := Vector2.ZERO
var trail := PackedVector2Array()
var view := Rect2()
var zoom := 2
var path := PackedVector2Array()
var step := 0
var gate := 0
var going_home := false
var spur := 0
var harvest_queue := PackedInt32Array()
var crop := -1
var inspect := Vector2.INF
var gathering := -1.0
var press := Vector2.INF
var press_id := 0
var press_button := 0
var pressed := {}
var message := ""
var until := 0.0
var open_gates := false
var partner_base := {}
var companion := -1

func install(expedition) -> void:
	field = expedition
	memory = field.root_visit.get("grove",{}).get("orchard",{}).duplicate(true)
	clock = memory.get("clock",0.0)
	if memory.get("fauna",{}).get("seen",0) & 1:
		field.hollow.seen_at = field.clock
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(plane)
	plane.draw.connect(_paint_ground)
	plane.hide()
	for i in 2:
		var model = field.cast.hunter if i == 0 else field.cast.worker
		var unit := Actor.new()
		unit.setup(model.spec,model.sprite_frames)
		unit.scale = Vector2.ONE * 1.7
		units.append(unit)
		plane.add_child(unit)
	plane.add_child(canopy)
	canopy.draw.connect(_paint_front)
	add_child(hud)
	hud.z_index=10
	hud.setup(self)

static func valid(data) -> bool:
	if not data is Dictionary or not data.has("fauna"): return false
	if data.size()!=(5 if data.has("thicket") else 4): return false
	if data.has("thicket") and not Hunt.valid(data.thicket): return false
	if not data.get("clock") is float or not is_finite(data.clock) or data.clock < 0.0: return false
	if not data.get("discovered") is int or data.discovered not in [1,3,5,7]: return false
	if not data.get("crop") is Array or data.crop.size()!=BUSHES.size(): return false
	for patch in data.crop:
		if not patch is Array or patch.size()!=2: return false
		if not patch[0] is int or patch[0]<0 or patch[0]>3: return false
		if not patch[1] is int or patch[1]<0 or patch[1]>72: return false
		if (patch[1]==0)!=(patch[0]==3): return false
	if not load(LIFE).valid(data): return false
	if data.has("thicket"):
		for key in data.thicket:
			if not (data.discovered&(1<<(key-6))): return false
		if data.thicket.has(6) and data.thicket[6].quarry_hp<=0 and data.fauna.friends[0]==Hunt.SQUIRREL: return false
	return true

# Only delivered work in another region counts, as with the hollow.
static func recover(data:Dictionary,seconds:int) -> void:
	if data.has("thicket"): Hunt.recover(data.thicket,seconds)
	for patch in data.crop:
		if patch[0]>=3: continue
		patch[1]=maxi(0,patch[1]-seconds)
		if patch[1]==0: patch[0]=3

func save_data() -> Dictionary:
	if memory.is_empty(): return {}
	memory.clock=clock
	var data := memory.duplicate(true)
	if field.hollow.helped(field):
		for patch in data.crop:
			if patch[0]<3: patch[1]=mini(patch[1],24)
	return data

func active() -> bool:
	return area!=5

func owns(j) -> bool:
	return j!=null and (j==job or j==buddy)

func _available(j) -> bool:
	var i:int=field.team.index(j)
	if field.returning or field.closing or not field.team.eligible(j): return false
	if field.busy(j) or j.held or j.task!=field.Task.IDLE or field.packs[i].unloading: return false
	if field.relay.owns(j) or field.relay.runner==j or field.team.pending[i]: return false
	if not field.team.goal.is_empty() and field.team.enrolled & (1<<i): return false
	return true

func request(duo:=false) -> void:
	if not field.creel:
		field.notice("棘よけ籠が必要　作業台で結び蔓2・木材2を編む")
		return
	field.direct.reset()
	if job: return
	var first=field.controlled
	var second=field.team.who(1-field.team.index(first))
	if not _available(first):
		first=second
		second=field.controlled
	if not _available(first) or (duo and not _available(second)):
		field.notice("空いている仲間が必要です　作業や退避の状態を確認")
		return
	var route:PackedVector2Array=field.paths.route(first.actor,HOLLOW)
	var together:PackedVector2Array=field.paths.route(second.actor,HOLLOW) if duo else PackedVector2Array()
	if route.is_empty() or (duo and together.is_empty()):
		field.notice("うろの入口までの道が通れません")
		return
	field.select_crew(field.team.index(first))
	job=first
	job.walk(field.Task.GO,route)
	if duo:
		buddy=second
		buddy.walk(field.Task.GO,together)
	field.notice(("2人" if duo else job.label)+"で果樹庭へ　スペースで中断",6.0)

func _enter() -> void:
	if not ground:
		ground=load(LAND).new()
		wild=load(LIFE).new()
	if memory.is_empty():
		memory={"crop":[],"clock":clock,"discovered":0}
		for _i in BUSHES.size(): memory.crop.append([3,0])
	field.direct.reset()
	field.ui_down=Vector2.INF
	field.hud.hide()
	field.cast.hide()
	plane.show()
	bag=field.bag_for(job)
	companion=1-field.team.index(job)
	partner_base=field.delivered.duplicate()
	for i in 2:
		units[i].visible=(i!=companion or buddy!=null)
		units[i].start("idle",4)
	_switch(6)

func _switch(next:int) -> void:
	var old:=area
	var back:=going_home
	until=clock
	_cancel()
	area=next
	press=Vector2.INF
	if area==5:
		_leave()
		return
	memory.discovered |= 1<<(area-6)
	open_gates=true
	actor=ground.nearest(area,ENTRY[area][old])
	other=actor
	trail.clear()
	if buddy:
		other=ground.nearest(area,actor+Vector2(-54,12))
		trail=ground.route(area,other,actor)
		units[companion].position=other.round()
	units[1-companion].position=actor.round()
	for u in units: u.start("idle",Sheet.direction(SIZE*.5-actor,4))
	_update_camera()
	wild.enter(self)
	hunt.enter(self)
	print("ORCHARD ",old," -> ",area," by ",job.label," crew=",2 if buddy else 1," t=",snappedf(clock,.01)," pos=",actor," pack=",bag.total())
	if back:
		walk_to_gate(5,true)
	elif clock<0.1:
		notice("光る低木はひと房で食料3　葉尾リスの足元も探そう",4)

func _leave() -> void:
	field.hud.show()
	field.cast.show()
	plane.hide()
	var who=job
	var returning=[job,buddy]
	job=null
	buddy=null
	bag=null
	field.select_crew(field.team.index(who))
	field.notice("森の外周に戻りました")
	for j in returning:
		if not j: continue
		if field.bag_for(j).total() and field._go_unload(j): continue
		if field.health(j)<=FieldOperations.RETREAT_HP: field.resume_job(j)
	print("ORCHARD return via hollow ",who.label," at=",who.actor," t=",snappedf(clock,.01)," inbound=",field.bag_for(who).total())

func must_return() -> bool:
	return active() and job!=null and field.health(job)<=FieldOperations.RETREAT_HP

func notice(text:String,seconds:=3.0) -> void:
	message=text
	until=clock+seconds

func _cancel(clear_queue:=true) -> void:
	hunt.cancel_help()
	if clear_queue: harvest_queue.clear()
	path.clear()
	step=0
	gate=0
	going_home=false
	spur=0
	crop=-1
	wild_pick=""
	inspect=Vector2.INF
	gathering=-1.0
	pressed.clear()

func _go(to:Vector2) -> bool:
	var route:PackedVector2Array=ground.route(area,actor,to,area==8 and wild.fauna.friends[2]>=0)
	if route.is_empty():
		notice("足場がありません　近くの小道へ",1.6)
		return false
	_cancel(false)
	path=route
	return true

func spur_choice()->int:
	if area!=7 or going_home or must_return():return 0
	if spur and step<path.size():return spur
	return ground.spur_at(actor)

func follow_spur(choice:int)->void:
	if not choice or choice!=spur_choice() or spur==choice:return
	var route:PackedVector2Array=ground.dry_walk(actor,choice)
	if route.is_empty():
		notice("ここからは渡れない　近くの草地へ")
		return
	_cancel()
	path=route
	spur=choice
	notice("低地から外へ移動中" if choice==ground.Spur.LEAVE else "倒木の橋を通ります　停止で中断",1.6)

func walk_to_gate(target:int,home:=false) -> void:
	if target==area: return
	# Gate 5 always leaves the hollow, from the map, shortcut or field.
	# Capture this intent before a trip via the orchard changes target.
	if target==5:
		home=true
		if area!=6:target=6
	var gates:Dictionary=ground.gates(area)
	if gates.has(target) and _go(gates[target]):
		harvest_queue.clear()
		gate=target
		going_home=home
		notice("外周まで歩いて戻ります" if home else TITLES[target]+"へ移動中",1.6)

func _crop_at(p:Vector2) -> int:
	if area==6:
		for i in BUSHES.size():
			if Rect2(BUSHES[i]-Vector2(46,74),Vector2(92,86)).has_point(p): return i
	return -1

func _fruit(i:int) -> void:
	if memory.crop[i][0]==0:
		notice("収穫済み　別の土地で働いて荷を届けると再生")
		return
	if not bag.fits(FOOD,1):
		notice("バッグがいっぱいです　外周に戻って舟へ")
		return
	var b:Vector2=BUSHES[i]
	var side:=1 if actor.x>b.x else -1
	for offset in [Vector2(34*side,8),Vector2(-34*side,8),Vector2(0,26),Vector2.ZERO]:
		var p:Vector2=b+offset
		if ground.open(area,p) and _go(p):
			crop=i
			return

func _wild_action(p:Vector2) -> void:
	var aim:Vector2=wild.approach(self,p)
	if aim==Vector2.INF:
		_cancel()
		wild.interact(self,p)
	elif _go(aim):
		inspect=p

func _find(near:bool,p:Vector2) -> bool:
	var what:=hunt.at(p,near)
	if what=="": return false
	if what=="claw": return hunt.arm(true)
	var dest:=hunt.point(what)
	if dest.distance_to(actor)<80 and hunt.clear_line(actor,dest):
		_cancel()
	else:
		var beside:Vector2=hunt.approach(dest,38.)
		if not _go(beside): return true
	wild_pick=what
	inspect=dest
	return true

func action() -> void:
	harvest_queue.clear()
	for id in ground.gates(area):
		if actor.distance_to(ground.gates(area)[id])<60:
			walk_to_gate(id)
			return
	if _find(true,actor): return
	if area==6:
		for i in BUSHES.size():
			if actor.distance_to(BUSHES[i])<68 and memory.crop[i][0]>0:
				_fruit(i)
				return
	_cancel()
	var approach:Vector2=wild.approach(self,actor,true)
	if approach!=Vector2.INF and _go(approach): inspect=actor
	else: notice("周囲の実・生き物・出口に近づいて調べる",1.6)

func order(p:Vector2,append:=false) -> void:
	if append and area==6 and crop>=0:
		var index:=_crop_at(p)
		if index<0:
			notice("次に採る実を Shift ＋ クリック")
			return
		if index==crop or harvest_queue.has(index) or memory.crop[index][0]==0:
			notice("採取済みか、すでに予約した実です")
			return
		var count:int=memory.crop[index][0]+memory.crop[crop][0]
		for i in harvest_queue: count+=memory.crop[i][0]
		if not bag.fits(FOOD,count):
			notice("予約分の空きが足りません　先に外周で荷を預ける")
			return
		harvest_queue.append(index)
		notice("次の収穫を予約　あと%dか所"%harvest_queue.size())
		return
	harvest_queue.clear()
	for id in ground.gates(area):
		if p.distance_to(ground.gates(area)[id])<60:
			walk_to_gate(id)
			return
	var i:=_crop_at(p)
	if i>=0:
		_fruit(i)
	elif _find(false,p):
		return
	elif not wild.hover(self,p).is_empty():
		_wild_action(p)
	else:
		_go(ground.nearest(area,p,58.0))

func _move_key(axis:Vector2,budget:float) -> void:
	var d:=axis.normalized()*budget
	var x:=Vector2(d.x,0)
	var y:=Vector2(0,d.y)
	var x_ok:bool=ground.open(area,actor+x)
	var y_ok:bool=ground.open(area,actor+y)
	if x_ok and y_ok and ground.open(area,actor+d): actor+=d
	elif x_ok and d.x!=0.0: actor+=x
	elif y_ok: actor+=y
	var near:=0
	for id in ground.gates(area):
		if actor.distance_to(ground.gates(area)[id])<36: near=id
	if near==0: open_gates=true
	elif open_gates: walk_to_gate(near)

func _travel(budget:float) -> void:
	if not pressed.is_empty():
		var axis:=Vector2.ZERO
		for v in pressed.values(): axis+=v
		_move_key(axis,budget)
		return
	if gathering>=0: return
	while step<path.size() and budget>0:
		var p:=path[step]
		var length:=actor.distance_to(p)
		actor=actor.move_toward(p,budget)
		budget-=length
		if actor.is_equal_approx(p): step+=1
	if step<path.size(): return
	if (gate or going_home) and buddy and other.distance_to(actor)>12: return
	if gate:
		_switch(gate)
	elif crop>=0 or inspect!=Vector2.INF:
		gathering=0.0
	else:
		path.clear()
		step=0
		spur=0

func _gather(dt:float,unit) -> void:
	var face:Vector2=BUSHES[crop] if crop>=0 else inspect
	# E records the origin as the interaction key, not the place to look.
	if crop<0 and wild_pick.is_empty() and not wild.focus.is_empty() and inspect==wild.pointed:
		face=wild.focus.pos
	unit.start("gather",Sheet.direction(face-actor,unit.heading))
	var prev:=gathering
	gathering+=dt
	unit.frame=clampi(int(23*gathering/PICK_TIME),0,22)
	unit._draw_layers()
	if crop>=0:
		for hit in [.36,.54,.72]:
			if prev<hit and gathering>=hit and memory.crop[crop][0]>0:
				if not bag.fits(FOOD,1):
					notice("バッグが満載　残りの実は枝に残ります")
					_cancel()
					return
				bag.stock.add(FOOD,1,Inventory.SOURCE_TRANSFER)
				memory.crop[crop][0]-=1
				memory.crop[crop][1]=72
				notice("琥珀の実　バッグに食料%d　外周から舟へ運ぶ"%bag.count(FOOD),2.6)
				print("ORCHARD harvest ",crop," remaining=",memory.crop[crop][0]," bag=",bag.count(FOOD)," ship=",field.warehouse.count(FOOD))
	elif prev<.56 and gathering>=.56:
		if wild_pick!="": hunt.take(wild_pick,inspect)
		else: wild.interact(self,inspect)
	if gathering>=PICK_TIME:
		_cancel(false)
		if not harvest_queue.is_empty():
			var next:=harvest_queue[0]
			harvest_queue.remove_at(0)
			_fruit(next)

func _follow(start:Vector2,dt:float) -> void:
	if actor!=start: trail.append(actor)
	var before:=other
	var budget:=PACE*1.32*dt
	var wait:=0.0 if gate and step==path.size() else 50.0
	while trail.size() and budget>0 and (other.distance_to(actor)>wait or trail.size()>28):
		var pos:=trail[0]
		var d:=other.distance_to(pos)
		other=other.move_toward(pos,budget)
		budget-=d
		if other.is_equal_approx(pos): trail.remove_at(0)
	units[companion].move_by(other-before,dt)
	units[companion].position=other.round()
	units[companion].z_index=0 if other.y<actor.y else 1
	units[1-companion].z_index=1 if other.y<actor.y else 0

func _update_camera() -> void:
	var ratio:float=ZOOMS[zoom]
	var extent:=SCREEN/ratio
	var origin:Vector2=(actor-extent*.5).clamp(Vector2.ZERO,SIZE-extent)
	view=Rect2(origin,extent)
	plane.scale=Vector2.ONE*ratio
	plane.position=(-view.position*ratio).round()
	canopy.z_index=2

# Called once each fixed simulation step. Do not make offscreen harvesting
# depend on the rendering rate or the currently displayed clearing.
func advance(dt:float) -> void:
	if not job:
		# Crossing by hand is specific to Nezu walking north. A courier with
		# a fruit assignment or a worker emerging from the hollow stays on 05.
		if field.creel and field.direct.manual and field.direct.down.has(KEY_W) and not field.direct.down.has(KEY_S):
			var pilot=field.encounter.job
			if not pilot.held and pilot==field.controlled and Rect2(599,258,26,12).has_point(pilot.actor):
				field.direct.release()
				if _available(pilot): request()
		return
	if not active():
		var ready:=true
		for j in [job,buddy]:
			if not j: continue
			if field.returning or field.team.leaving(j) or j.target or (j.task==field.Task.GO and (j.route.is_empty() or j.route[-1]!=HOLLOW)) or (j.task==field.Task.IDLE and j.actor.distance_to(HOLLOW)>3.0):
				for partner in [job,buddy]:
					if partner and partner!=j and partner.task==field.Task.GO and not partner.target and not partner.route.is_empty() and partner.route[-1]==HOLLOW:
						partner.idle()
				job=null
				buddy=null
				return
			if j.task!=field.Task.IDLE: ready=false
		if ready: _enter()
		return
	clock+=dt
	var start:=actor
	var old:=area
	wild.advance(self,dt)
	hunt.advance(dt)
	if must_return() and not going_home: walk_to_gate(5,true)
	_travel(PACE*dt*wild.speed(self))
	if old!=area: return
	var unit=units[1-companion]
	if gathering>=0: _gather(dt,unit)
	else: unit.move_by(actor-start,dt)
	unit.position=actor.round()
	if buddy: _follow(start,dt)
	hunt.crew_poses()
	_update_camera()

func refresh() -> void:
	hunt.blade_contact=false
	hud.queue_redraw()
	if active():
		plane.queue_redraw()
		canopy.queue_redraw()

func _clusters(g,front:bool) -> void:
	if area!=6: return
	for i in BUSHES.size():
		var p:Vector2=BUSHES[i]
		if (p.y>actor.y)!=front or not view.grow(94).has_point(p): continue
		ground.cluster(g,p,memory.crop[i][0],clock)

func _paint_ground() -> void:
	if not active(): return
	ground.draw(plane,area,clock,view)
	for key in ground.gates(area):
		var p:Vector2=ground.gates(area)[key]
		if view.grow(44).has_point(p):
			plane.draw_set_transform(p,0,Vector2(1,.44))
			plane.draw_arc(Vector2.ZERO,33+2*sin(clock*3),0,TAU,48,Color("ffea98c5"),4,true)
			plane.draw_set_transform(Vector2.ZERO)
	_clusters(plane,false)
	for index in harvest_queue:
		plane.draw_arc(BUSHES[index],19,0,TAU,32,Color("a7ffbb"),3,true)
	hunt.traces(plane)
	wild.draw(plane,self)
	hunt.draw(plane,false)
	if step<path.size():
		# Keep each pebble anchored to the trail. On the sunlit bark the
		# pale gold used on grass disappears, especially on the live map.
		var ink:=Color("102d35e0")
		var guide:=Color("acfff0") if spur else Color("ffecafcf")
		var radius:=clampf(2.1/plane.scale.x,2.5,4.2)
		for i in range(path.size()-5,step-1,-4):
			if not view.grow(8.).has_point(path[i]) or actor.distance_squared_to(path[i])<850.:continue
			plane.draw_circle(path[i],radius*1.55,ink)
			plane.draw_circle(path[i],radius,guide)
		plane.draw_arc(path[-1],13,0,TAU,32,ink,6.0,true)
		plane.draw_arc(path[-1],13,0,TAU,32,guide,2.8,true)
	plane.draw_set_transform(actor,0,Vector2(1,.46))
	plane.draw_arc(Vector2.ZERO,27,0,TAU,32,Color("ffcc73ee"),3.0,true)
	plane.draw_set_transform(Vector2.ZERO)

func _paint_front() -> void:
	if not active(): return
	wild.front(canopy,self)
	hunt.draw(canopy,true)
	_clusters(canopy,true)
	ground.front(canopy,area,clock,view,actor,other if buddy else Vector2.INF)
	hunt.effects(canopy)

func clear_input() -> void:
	pressed.clear()
	press=Vector2.INF

func _key(e:InputEventKey) -> void:
	var code:=e.physical_keycode if e.physical_keycode in DIR else e.keycode
	if not e.pressed:
		pressed.erase(code)
		return
	if e.echo or e.ctrl_pressed or e.alt_pressed or e.meta_pressed: return
	if must_return() and code not in [KEY_MINUS,KEY_PLUS,KEY_EQUAL,KEY_0,KEY_HOME,KEY_M,KEY_P,KEY_J]: return
	if code in DIR:
		if pressed.is_empty(): _cancel()
		pressed[code]=DIR[code]
		return
	match code:
		KEY_ESCAPE,KEY_5: walk_to_gate(5,true)
		KEY_6,KEY_7,KEY_8: walk_to_gate(code-KEY_0)
		KEY_SPACE:
			_cancel()
			hunt.stand_down()
		KEY_Q: hunt.arm()
		KEY_E: action()
		KEY_MINUS: zoom=maxi(0,zoom-1)
		KEY_PLUS,KEY_EQUAL: zoom=mini(ZOOMS.size()-1,zoom+1)
		KEY_0,KEY_HOME: zoom=2
		KEY_M: zoom=0 if zoom!=0 else 2
		KEY_P: partner_order()
		KEY_J: request_food()
		KEY_TAB: swap_lead()
		_: wild.key(self,code)

func swap_lead() -> void:
	if not buddy: return
	if gathering>=0 or not pressed.is_empty() or step<path.size() or hunt.in_action() or hunt.helping:
		notice("止まってから交代できます　スペースで停止")
		return
	var tmp=job
	job=buddy
	buddy=tmp
	bag=field.bag_for(job)
	companion=1-companion
	var foot:=actor
	actor=other
	other=foot
	trail=ground.route(area,other,actor)
	notice(job.label+"が先頭　荷物はそれぞれのバッグへ")

# This button can only direct one idle worker to the visible 05 hollow.
# The ordinary order book owns the reservation, weather checks and receipt.
func can_request_food() -> bool:
	var team=field.team
	if buddy or not field.hollow.ripe_on_arrival or not team.goal.is_empty(): return false
	if not _available(team.who(companion)) or field.packs[companion].total(): return false
	var n:=0
	for s in field.resources:
		if s.art in ["bower","heartfruit"]: n+=s.amount
	return n==6

func request_food() -> void:
	if not can_request_food(): return
	var team=field.team
	var previous:int=team.mask
	team.mask=1<<companion
	var offer:Dictionary=team.offer(3)
	if offer.load.get(FOOD,0)==6:
		team.begin(3,offer.load,true)
		notice(team.who(companion).label+"に外周の食料6を依頼")
	team.mask=previous

func partner_order() -> void:
	if buddy: return
	var team=field.team
	var returning:bool=team.leaving(team.who(companion))
	var previous:int=team.mask
	team.mask=1<<companion
	team.act(team.WORK if returning else team.LEAVE)
	team.mask=previous
	notice(team.who(companion).label+("が仕事に復帰" if returning else "が舟へ退避　荷物は持ち帰ります"))

func handle(event:InputEvent) -> bool:
	if not active():
		if not field.climate.view.shown(field.hud) or field.hud.preview_index>=0:
			press=Vector2.INF
			return false
		if event is InputEventKey and event.keycode==KEY_R and event.pressed and not event.echo:
			request(event.shift_pressed)
			return true
		if event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT:
			if event.pressed and hud.entry_rect().has_point(event.position):
				press=event.position
				field.direct.reset()
				return true
			if not event.pressed and press!=Vector2.INF:
				if press.distance_to(event.position)<10 and hud.entry_rect().has_point(event.position):
					request(event.shift_pressed)
				press=Vector2.INF
				return true
		return false
	if event is InputEventKey: _key(event)
	elif event is InputEventMouseButton:
		if event.button_index in [MOUSE_BUTTON_WHEEL_DOWN,MOUSE_BUTTON_WHEEL_UP]:
			if event.pressed: zoom=clampi(zoom+(1 if event.button_index==MOUSE_BUTTON_WHEEL_UP else -1),0,ZOOMS.size()-1)
		elif event.button_index in [MOUSE_BUTTON_LEFT,MOUSE_BUTTON_RIGHT]:
			if event.pressed:
				press=event.position
				press_id=hud.hit(press)
				press_button=event.button_index
			elif press!=Vector2.INF:
				if must_return() and press_id not in [1,2,9]:
					press=Vector2.INF
					return true
				if event.button_index==press_button and press.distance_to(event.position)<12 and press_id==hud.hit(event.position):
					if press_id>hud.SPUR_BASE and press_id<hud.OFFER_BASE:
						follow_spur(press_id-hud.SPUR_BASE)
					elif (press_id==hud.EAT_ACTION or press_id>=hud.OFFER_BASE) and press_button==MOUSE_BUTTON_LEFT:
						wild.key(self,KEY_F if press_id==hud.EAT_ACTION else KEY_T)
					match press_id:
						0: order(plane.to_local(event.position),event.shift_pressed)
						1: partner_order()
						4: swap_lead()
						9: request_food()
						2: zoom=0 if zoom!=0 else 2
						3:
							_cancel()
							hunt.stand_down()
						10: hunt.arm()
						5,6,7,8: walk_to_gate(press_id)
				press=Vector2.INF
	return true
