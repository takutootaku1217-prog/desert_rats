extends RefCounted
## One hunting ground east of the fruit arch, one ambush on the low road.
## The old orchard clock runs while the party is inside any clearing. Persistent
## deadlines belong to that clock, not to the scene, a timer or wall time.
const Living := preload("res://living_art/living.gd")
const Compass := preload("../crew_motion/sheets.gd")
const Motion := preload("orchard_motion.gd")
const Fight := preload("taming.gd")
const S := Vector2(2560.0/1672.0,1440.0/941.0)
const DENS := {6:Vector2(1095,577)*S,7:Vector2(1180,709)*S}
const PATCH := {6:Vector2(1244,623)*S,7:Vector2(1036,729)*S,8:Vector2(1002,594)*S}
const REWARD := {6:"黄金の実",7:"夜光茸",8:"水辺の結び蔓"}
const RESPITE := 126.0
const RECOVERY := 185.0
const HP := 48
const BITE := 9
const SQUIRREL := 6
const SCALE := 1.65
const RANGE := 570.0
const WARNING := 1.12
const HIT_RADIUS := 74.
const WINDUP_RANGE := 154.
const HELP_RANGE := 460.
const FRUIT_CYCLE := 105.
const RUSTLE := 5.
const SCENT := 440.
const HUSKS := [Vector2(1194,1036),Vector2(1252,1077),Vector2(1355,1103),
	Vector2(1406,1102),Vector2(1498,1084),Vector2(1584,1029)]
const STONE := Color("ffe69f")
const WARM := Color("ffaf7b")
const COLD := Color("71faff")

var o
var sounds:=preload("../roam/foley.gd").new()
var z:Dictionary={}
var home:Vector2
var prey:Dictionary={}
var aim:Vector2
var landing:Vector2
var launch:Vector2
const CLAW_CONTACT := .68
var facing:=6
var stride:=0.0
var mode:="idle"
var since:=0.0
var span:=0.0
var seq:=0.0
var hunting:=false
var aggressive:=false
var landed:=false
# Presentation only. Fixed-step combat may advance six ticks or more before
# the next draw. Remember the gesture and heading, never a second hit or a
# frozen world position. These three fields are deliberately not serialized.
var gesture:=""
var gesture_time:=0.
var gesture_face:=0
var flash:=-100.0
var impact:=Vector2.ZERO
var defend:=-1.0
var helping:=false
var help_origin:Vector2
var help_check:=0.
var help_aim:=Vector2.INF
var help_blocked:=-1.
var swing:=-100.0
var striker:=-1
var heading:=0
var connected:=false
var blade_contact:=false
var injured:=-100.0
var handled:=-100.0
var escaped:=-100.0
var paths:PackedVector2Array=[]
var tracks:Array=[]
var footprints:=-1.0
var rethink:=-1.0
var surged:=false
var sight:=false

static func _row()->Dictionary:
	return {
		"plant":0.0,"seen":false,"den_seen":false,"generation":0,
		"hp":HP,"pos":Vector2.ZERO,"respawn":0.0,"looted":false,"fed":0.0,
		"quarry":Vector2.ZERO,"quarry_hp":BITE,"return_at":0.0,"taken":false,
		"ambush":0,"supper":0.0
	}

static func valid(state)->bool:
	if not state is Dictionary or state.size()>3:return false
	var schema:=_row()
	for k in state:
		if not k is int or k not in [6,7,8]:return false
		var row=state[k]
		if not row is Dictionary or row.size()!=schema.size():return false
		for key in schema:
			if typeof(row.get(key))!=typeof(schema[key]):return false
			var v=row[key]
			if v is float and (not is_finite(v) or v<0 or v>1e10):return false
			if v is int and (v<0 or v>2147483647):return false
			if v is Vector2 and (not v.is_finite() or not Rect2(0,0,2560,1440).has_point(v)):return false
		if row.hp>HP or row.quarry_hp>BITE:return false
		if (row.hp==0)!=(row.respawn>0) or (row.quarry_hp==0)!=(row.return_at>0):return false
		if row.hp>0 and row.looted:return false
		if row.quarry_hp>0 and row.taken:return false
		if k!=6 and (row.quarry_hp!=BITE or row.quarry!=Vector2.ZERO):return false
		if k==8 and (row.hp!=HP or row.pos!=Vector2.ZERO):return false
	return true

# Match the existing orchard rule. Only time spent on productive expeditions
# elsewhere advances these timers. Keep a positive deadline on a dead slot
# until it can be replenished out of sight, even on a very early save.
static func recover(state:Dictionary,seconds:int)->void:
	if seconds<=0:return
	for row in state.values():
		for key in ["plant","respawn","fed","return_at","supper"]:
			if row[key]>0.:row[key]=maxf(.001,row[key]-seconds)

func enter(orchard)->void:
	o=orchard
	sounds.setup(o.field)
	if not o.memory.has("thicket"):o.memory["thicket"]={}
	var grounds:Dictionary=o.memory.thicket
	if not grounds.has(o.area):
		var fresh:=_row()
		if o.area!=8:fresh.pos=DENS[o.area]
		if o.area==6:
			fresh.quarry=o.wild.animals[SQUIRREL].pos
			# The branch will shed its first fruit on its own if undisturbed.
			# Existing saves keep their current absolute deadline.
			fresh.plant=o.clock+FRUIT_CYCLE
		grounds[o.area]=fresh
	z=grounds[o.area]
	paths.clear()
	tracks.clear()
	footprints=-1
	rethink=-1
	hunting=false
	sight=false
	stand_down()
	gesture=""
	flash=-100
	swing=-100
	striker=-1
	connected=false
	blade_contact=false
	injured=-100
	handled=-100
	escaped=-100
	facing=6
	stride=0.0
	prey={}
	_state("idle",0.)
	if o.area==8:
		_water(true)
		return
	home=DENS[o.area]
	if not o.ground.open(o.area,z.pos):z.pos=o.ground.nearest(o.area,home)
	if o.area==6:
		prey=o.wild.animals[SQUIRREL]
		prey.pos=z.quarry if o.ground.open(o.area,z.quarry) else prey.home
		prey.missing=z.quarry_hp==0
		prey.guided=true
		prey.fleeing=false
		prey.eating=false
	_replenish()
	_personality()
	if z.hp<=0:
		_state("down",.74)
		since=o.clock-maxf(.74,RECOVERY-z.respawn+o.clock)
	elif z.fed>o.clock:
		_state("rest",z.fed-o.clock)
	else:
		_state("idle",1.1)
	print("THICKET enter area=",o.area," id=",o.area*100000+z.generation," hp=",z.hp," quarry=",z.quarry_hp," bold=",aggressive," den=",home," patch=",PATCH[o.area])

func _personality()->void:
	# Variation is a property of a living individual, not a new visit.
	aggressive=posmod(hash(Vector3i(o.wild.fauna.salt,o.area,z.generation)),3)!=0

func _replenish()->void:
	if z.hp==0 and o.clock>=z.respawn and not _seen(home):
		z.generation+=1
		_personality()
		z.hp=HP
		z.looted=false
		z.respawn=0.
		z.ambush=0
		z.pos=o.ground.nearest(o.area,home)
		z.fed=o.clock+4.
		hunting=false
		_state("rest",4.)
		print("THICKET claw returns area=",o.area," gen=",z.generation)
	if o.area==6 and z.quarry_hp==0 and o.clock>=z.return_at and not _seen(prey.home):
		z.quarry_hp=BITE
		z.taken=false
		z.return_at=0.
		z.quarry=prey.home
		prey.pos=prey.home
		prey.missing=false
		prey.hold=-1.
		print("THICKET east ground repopulated")

func _state(next:String,duration:float)->void:
	if next=="rush":launch=z.pos
	if next in ["warn","rush","attack"] and _seen(z.pos):
		sounds.play("hiss" if next=="warn" else "swipe",o.plane.to_global(z.pos),-9.,.81)
	mode=next
	since=o.clock
	span=duration
	seq=0.
	paths.clear()
	rethink=-1
	landed=false

func _water(initial:=false)->void:
	var phase:=fmod(o.wild.fauna.tide,24.)
	surged=phase>=14.
	if not o.ground.set_surge(surged,o.field.boots) or initial:return
	# Replan only an active click route, preserving a queued harvest or exit.
	if o.step<o.path.size():
		var path:PackedVector2Array=o.ground.route(8,o.actor,o.path[-1],o.wild.fauna.friends[2]>=0)
		if not path.is_empty():
			o.path=path
			o.step=0
	if o.actor.distance_to(PATCH[8])<480:
		if surged:o.notice("飛び石が水の下へ　"+_water_help(),2.6)
		else:o.notice("水が引いた　飛び石のそばに結び蔓が見える",2.5)
	print("THICKET surge=",surged," boots=",o.field.boots," otter=",o.wild.fauna.friends[2]>=0," tide=",snappedf(o.wild.fauna.tide,.01))

func _water_help()->String:
	if o.wild.fauna.friends[2]>=0:return "カワウソの案内で渡れる"
	if o.field.boots:return "磯靴で飛び石を歩ける"
	return "浅瀬はゆっくり　北の根を回れる"

func _ripe()->bool:
	return o.clock>=z.plant and (o.area!=8 or not surged or o.wild.fauna.friends[2]>=0)

func _first_fruit()->bool:
	# A harvest records "seen". A squirrel consuming an unseen fruit
	# records "supper". Neither can be accelerated after the first drop.
	return o.area==6 and not z.seen and z.supper==0. and z.plant>o.clock

func _rustle()->void:
	if not _first_fruit() or z.plant<=o.clock+RUSTLE:return
	var p:Vector2=PATCH[6]
	if o.actor.distance_squared_to(p)>SCENT*SCENT or not clear_line(o.actor,p):return
	# Footsteps below the branch loosen this one fruit. Moving the camera
	# cannot start a hunt, and leaving the clearing cannot reset this clock.
	z.plant=o.clock+RUSTLE
	sounds.play("leaf",o.plane.to_global(p),-9.)
	o.notice("枝がゆれた　近くの実が落ちそう",2.6)
	print("THICKET rustle t=",snappedf(o.clock,.01)," at=",o.actor," due=",snappedf(z.plant,.01))

func _seen(p:Vector2)->bool:
	return p.distance_squared_to(o.actor)<RANGE*RANGE

func _can_take_prey()->bool:
	return o.area==6 and z.quarry_hp==0 and not z.taken and o.clock<z.return_at-65. and _seen(z.quarry)

func _can_take_claw()->bool:
	return o.area!=8 and z.hp==0 and not z.looted and o.clock<z.respawn-95. and _seen(z.pos)

func at(p:Vector2,near:=false)->String:
	if _can_take_prey() and p.distance_to(z.quarry+Vector2(0,-9))<(90 if near else 42):return "prey"
	if _can_take_claw() and p.distance_to(z.pos+Vector2(0,-15))<(90 if near else 56):return "carcass"
	if _seen(PATCH[o.area]) and _ripe() and p.distance_to(PATCH[o.area]+Vector2(0,-18))<(87 if near else 34):return "plant"
	if not near and danger() and p.distance_to(z.pos+Vector2(0,-35))<55:return "claw"
	return ""

func point(what:String)->Vector2:
	if what=="prey":return z.quarry
	if what=="plant":return PATCH[o.area]
	return z.pos

func _label(what:String)->String:
	match what:
		"prey":return "葉尾リスのなきがら　生肉 ×1"
		"carcass":return "カギヅメのなきがら　生肉 ×3"
		"plant":
			if o.area==6:
				return "黄金の実　食べて回復・加速"+(" ／ リスと友好" if o.wild.fauna.friends[0]<0 else "")
			return "夜光茸　食料 ×3" if o.area==7 else "水辺の結び蔓 ×2"
		"claw":return "カギヅメ　%s　HP %d/%d　クリックで近づき迎撃"%["勇敢" if aggressive else "慎重",z.hp,HP]
	return ""

func hover(p:Vector2)->String:
	var live:=_label(at(p))
	if live or o.zoom!=0:return live
	if z.seen and p.distance_to(PATCH[o.area])<38. and not _seen(PATCH[o.area]):
		return REWARD[o.area]+"を見た場所　近づいて探そう"
	if z.den_seen and o.area!=8 and p.distance_to(home)<47. and not _seen(home):
		return "カギヅメの通り道　今いるかは近づいて確かめよう"
	return ""

func take(what:String,where:Vector2)->void:
	if point(what).distance_to(where)>1. or o.actor.distance_to(where)>100 or not clear_line(o.actor,where):
		o.notice("岩か根を回りこんで、そばへ行こう")
		return
	if (what=="prey" and not _can_take_prey()) or (what=="carcass" and not _can_take_claw()) or (what=="plant" and not _ripe()):
		o.notice("もう採れないようだ")
		return
	if what=="plant" and o.area==6:
		if o.wild.fauna.amber:
			o.notice(o.wild.amber_hint(o))
			return
		o.wild.fauna.amber=true
		z.plant=o.clock+FRUIT_CYCLE
		o.wild._burst(o,where,STONE)
		o.notice(o.wild.amber_hint(o))
		return
	var kind:=GameData.Item.MEAT
	var qty:=1
	match what:
		"prey":pass
		"carcass":qty=3
		"plant":
			kind=GameData.Item.FOOD if o.area==7 else GameData.Item.VINE
			qty=3 if o.area==7 else 2
		_:return
	if not o.bag.fits(kind,qty):
		o.notice("バッグがいっぱい　採らずに残した")
		return
	if what=="plant":z.plant=o.clock+88.
	elif what=="prey":z.taken=true
	else:z.looted=true
	o.bag.stock.add(kind,qty,Inventory.SOURCE_TRANSFER)
	o.wild._burst(o,where,COLD if what=="plant" else STONE)
	o.notice(o.field.item_name(kind)+" ×%d をバッグへ　外周に戻ると舟へ運ぶ"%qty)
	print("THICKET pickup ",what," n=",qty," area=",o.area," actor=",o.job.label," t=",snappedf(o.clock,.01))

func armed()->bool:
	return o.clock<defend

func approach(p:Vector2,radius:float)->Vector2:
	var delta:=p.direction_to(o.actor)
	for angle in [0.,.8,-.8,1.6,-1.6,PI]:
		var dest:Vector2=p+delta.rotated(angle)*radius
		if o.ground.open(o.area,dest) and clear_line(dest,p):return dest
	return o.ground.nearest(o.area,p)

func arm(move_to_target:=false)->bool:
	if not danger():
		o.notice("近くに危険な相手はいない",1.5)
		return true
	if o.going_home or o.field.health(o.job)<=FieldOperations.RETREAT_HP:
		o.notice("荷物を持って外周へ戻ろう",1.5)
		return true
	if _rescue_window() and o.gate==0 and (move_to_target or o.pressed.is_empty()):
		# Q while backing off is still a parry. Stationary Q or a deliberate
		# click on a stalking hunter commits to a short rescue attempt.
		o._cancel()
		helping=true
		help_origin=o.actor
		help_check=-1.
		help_aim=Vector2.INF
	elif move_to_target:
		if o.actor.distance_to(z.pos)>84. or not clear_line(o.actor,z.pos):
			if not o._go(approach(z.pos,58.)):return true
		else:o._cancel()
	defend=o.clock+6.
	o.notice("6秒間 迎撃　近くのカギヅメを追い払う",1.6)
	return true

func stand_down()->void:
	defend=-1.0
	help_blocked=-1.
	cancel_help()

func cancel_help()->void:
	if not helping:return
	helping=false
	o.path.clear()
	o.step=0

func _rescue_window()->bool:
	return hunting and mode in ["alert","chase","warn"] and danger() and not prey.is_empty() and not prey.missing and not o.wild._tame(prey)

func _intercept()->void:
	if not helping:return
	if not armed() or not _rescue_window() or o.must_return() or o.going_home:
		cancel_help()
		return
	if z.pos.distance_to(o.actor)<68. and clear_line(o.actor,z.pos):
		o.path.clear()
		o.step=0
		return
	if o.clock<help_check:return
	help_check=o.clock+.16
	var meet:Vector2=z.pos
	# If the prey is visible and the run-up is clear, get between them
	# instead of walking to the spot where the predator used to stand.
	if mode!="warn" and o.wild._near(o,prey) and clear_line(z.pos,prey.pos):
		meet=z.pos.move_toward(prey.pos,maxf(0.,z.pos.distance_to(prey.pos)-WINDUP_RANGE))
	if o.step<o.path.size() and meet.distance_to(help_aim)<14.:return
	help_aim=meet
	var foot:=approach(meet,53.)
	var route:=PackedVector2Array()
	if clear_line(o.actor,foot):
		route.append(foot)
	else:
		route=o.ground.route(o.area,o.actor,foot)
	var length:=help_origin.distance_to(o.actor)
	var last:Vector2=o.actor
	for waypoint in route:
		length+=last.distance_to(waypoint)
		last=waypoint
	if route.is_empty() or length>HELP_RANGE:
		cancel_help()
		help_blocked=o.clock+1.8
		return
	o.path=route
	o.step=0

func in_action()->bool:
	return o.clock<swing+Fight.SWING or o.clock<injured+.25

func danger()->bool:
	return o.area in [6,7] and z.hp>0 and sight and _seen(z.pos)

func warning()->String:
	if not danger():return ""
	if hunting and mode in ["alert","chase","warn"]:
		if helping:return "リスを助けに向かう　スペースで停止"
		if o.clock<help_blocked:return "リスが遠い　もう少し近づいてから Q"
		return "リスが狙われた　見守るか、Q で助けに行く"
	if mode in ["warn","rush","attack"]:
		if hunting:return ""
		if landed:return ""
		if _escort():return o.buddy.label+"が護衛中　そばにいれば爪を防ぐ"
		if armed():return "迎撃中　爪が届くと反撃する"
		return "飛びかかる！　横に逃げるか Q で迎撃"
	if mode in ["alert","chase"] and not hunting:return "カギヅメがこちらを狙う　赤い跡から離れよう"
	return ""

func hint()->String:
	var nearby:=at(o.actor,true)
	if nearby:return "E　"+_label(nearby)
	if o.area==8:
		var phase:=fmod(o.wild.fauna.tide,24.)
		if not _seen(PATCH[8]):return ""
		if o.wild.white_live and o.wild.animals[-1].pos.distance_to(o.actor)<500:return ""
		if surged:return "水が引くまで %d秒　"%ceili(24.-phase)+_water_help()
		if phase>9.:return "あと%d秒で飛び石に水がかかる　北の根は安全"%ceili(14.-phase)
		if _ripe():return "浅瀬の飛び石のそばで、結び蔓が顔を出している"
	if _first_fruit() and o.wild._hit(o,o.actor,true).is_empty():
		if z.plant-o.clock<=RUSTLE and _seen(PATCH[6]):return "枝の下に実が落ちてくる…"
		if o.actor.distance_to(HUSKS[1])<263.:return "かじった実のあとが、右の茂みへ続いている"
	if not danger():return ""
	if mode=="eat":return "食事中　今なら奥の実を探せる"
	if mode=="rest":return "カギヅメが休んでいる　そっと通ろう"
	if mode=="flee":return "追い払った　今なら通れそうだ"
	if hunting:return ""
	if o.area==7 and o.wild._mist(o):return ""
	return "近くにカギヅメ　距離を取るか Qで迎撃"


func clear_line(a:Vector2,b:Vector2)->bool:
	# Use the navigation map, including the shoulder of a rock. A leap is a
	# committed straight line; when a bend is needed, the animal has to walk.
	var steps:=maxi(1,ceili(a.distance_to(b)/4.))
	for i in range(1,steps+1):
		if not o.ground.open(o.area,a.lerp(b,float(i)/steps)):return false
	return true

func _face(v:Vector2)->void:
	if v.length_squared()>.001:facing=Compass.direction(Vector2(v.x,v.y/.565),facing)

func _mark()->void:
	if o.clock<footprints:return
	footprints=o.clock+.28
	if tracks.size()>=14:tracks.pop_front()
	tracks.append([z.pos,o.clock,facing])

func _walk(goal:Vector2,speed:float,dt:float)->float:
	if o.clock>=rethink:
		paths.clear()
		if not clear_line(z.pos,goal):
			paths=o.ground.route(o.area,z.pos,o.ground.nearest(o.area,goal))
		rethink=o.clock+.39
	var waypoint:=goal
	while not paths.is_empty() and z.pos.distance_to(paths[0])<1.:paths.remove_at(0)
	if not paths.is_empty():waypoint=paths[0]
	var start:Vector2=z.pos
	var next:=start.move_toward(waypoint,speed*dt)
	if not clear_line(start,next):return 0.
	var delta:=next-start
	_face(delta)
	z.pos=next
	var step:=Vector2(delta.x,delta.y/.565).length()
	stride=fposmod(stride+step/(SCALE*(38 if speed>115 else 22)),1.)
	if step>.01:_mark()
	return step

func _squirrel(dt:float)->void:
	if prey.is_empty() or prey.missing:return
	var start:Vector2=prey.pos
	var spooked:bool=hunting and (mode=="rush" or (mode=="warn" and seq>.78))
	var running:bool=spooked or o.clock<escaped
	if o.wild._tame(prey):
		# Friendship protects exactly the befriended animal, even mid-pounce.
		prey.guided=false
		prey.fleeing=false
		prey.eating=false
		z.quarry=prey.pos
		return
	var target:Vector2=prey.home+Vector2(32*cos(o.clock*1.7),22*sin(o.clock))
	var pace:=82.
	if running:
		# A long flight through the trees on alternate attacks. A very late
		# start on the first visit leaves the trail for observant gatherers.
		pace=135. if _quick() else 83.
		target=Vector2(1448,641)*S
	elif _ripe() and o.clock>z.supper:
		target=PATCH[6]+Vector2(46,-6)
	elif prey.hold>=o.clock:target=prey.pos
	var next:=start.move_toward(target,pace*dt)
	if clear_line(start,next) and o.wild._clearance(o,prey,start,next):
		prey.pos=next
	var delta:Vector2=prey.pos-start
	prey.moving=delta.length()>dt*12.
	prey.fleeing=running
	prey.eating=not running and _ripe() and o.clock>z.supper and prey.pos.distance_to(PATCH[6])<77
	if absf(delta.x)>.2:prey.face=-signf(delta.x)
	if prey.eating and o.clock-z.plant>20. and not hunting:
		# The isolated animal can finish the eastern fruit. The guaranteed
		# fruit by the two residents at the entrance is never consumed.
		z.plant=o.clock+FRUIT_CYCLE
		z.supper=o.clock+24.
		prey.eating=false
		if _seen(prey.pos):o.notice("葉尾リスが実を食べた　入口の近くにも実がある")
	if prey.eating:
		prey.gaze=PATCH[6]
		if absf(PATCH[6].x-prey.pos.x)>1.:prey.face=signf(prey.pos.x-PATCH[6].x)
		prey.frame=2+int(o.clock*5.)%2
	elif prey.moving:prey.frame=4+floori(o.clock*(16. if running else 9.))%4
	else:prey.frame=int(o.clock*3.)%3
	if hunting and mode=="warn":prey.gaze=z.pos
	Motion.sample(o,prey,delta,dt,hunting and mode=="warn")
	z.quarry=prey.pos

func _quick()->bool:
	return z.ambush%2==0

func _can_hunt()->bool:
	return o.area==6 and z.quarry_hp>0 and not o.wild._tame(prey) and _ripe() and o.clock>z.supper and o.clock>escaped

func _intruder()->bool:
	if o.clock<z.fed or o.going_home or o.field.health(o.job)<=FieldOperations.RETREAT_HP:return false
	if not _seen(z.pos):return false
	var reach:=335. if o.area==7 else 256.
	if not aggressive and o.buddy:reach*=.65
	if o.area==7 and o.field.veil:reach*=.74
	return o.actor.distance_to(z.pos)<reach and clear_line(z.pos,o.actor)

func _escort()->bool:
	return o.buddy!=null and o.field.health(o.buddy)>FieldOperations.RETREAT_HP and o.other.distance_to(o.actor)<108 and clear_line(o.other,o.actor)

func _begin_hunt(quarry:bool)->void:
	hunting=quarry
	# The first stalk has a longer look around. Subsequent attacks and
	# every attack on the party use the established timings.
	var look:=1.85 if z.ambush==0 and z.generation==0 else .65
	_state("alert",look if quarry else .82)
	_face((prey.pos if hunting else o.actor)-z.pos)
	print("THICKET alert area=",o.area," target=","squirrel" if hunting else "leader"," t=",snappedf(o.clock,.01))

func _rest(seconds:float)->void:
	z.fed=o.clock+seconds
	hunting=false
	_state("home",5.0)

func _withdraw()->void:
	hunting=false
	z.fed=o.clock+24.
	_state("flee",3.7)
	# Avoid fleeing through a player standing right at the den.
	var away:Vector2=o.actor.direction_to(z.pos)
	aim=o.ground.nearest(o.area,z.pos+away*178.,128.)
	if not o.ground.open(o.area,aim):aim=home

func _draw_back()->void:
	aim=prey.pos if hunting else o.actor
	# The squirrel bolts as the claw lands. A defending gatherer stays put.
	# Leave room for the reach of the forelegs in both poses.
	var offset:=28. if hunting else 59.
	landing=z.pos if aim.distance_to(z.pos)<59. else aim+aim.direction_to(z.pos)*offset
	_face(aim-z.pos)
	if hunting:z.ambush+=1
	_state("warn",.83 if hunting else WARNING)
	print("THICKET windup area=",o.area," hunter=",z.pos," target=",aim," t=",snappedf(o.clock,.01))

func _remember_gesture(clip:String)->void:
	gesture=clip
	gesture_time=o.clock
	gesture_face=facing

func _contact()->void:
	landed=true
	if hunting:
		if _can_hunt() and prey.pos.distance_to(z.pos)<=HIT_RADIUS and clear_line(z.pos,prey.pos):
			z.quarry_hp=maxi(0,z.quarry_hp-BITE)
			_remember_gesture(mode)
			if _seen(z.pos):sounds.play("snap",o.plane.to_global(prey.pos),-10.)
			impact=prey.pos
			flash=o.clock
			prey.hurt_until=o.clock+.18
			if z.quarry_hp==0:
				z.taken=false
				z.return_at=o.clock+RESPITE
				z.quarry=prey.pos
				prey.missing=true
				z.fed=o.clock+26.
				print("THICKET predation prey=",SQUIRREL," at=",z.quarry," hp=",z.quarry_hp," t=",snappedf(o.clock,.01))
		else:
			escaped=o.clock+1.7
			z.supper=o.clock+16.
			print("THICKET squirrel escaped t=",snappedf(o.clock,.01))
		return
	if o.actor.distance_to(z.pos)>HIT_RADIUS or not clear_line(z.pos,o.actor):
		print("THICKET evaded t=",snappedf(o.clock,.01))
		return
	impact=o.actor
	flash=o.clock
	var guarded:=_escort()
	if guarded or armed():
		var name:String=o.buddy.label if guarded else o.job.label
		o.notice(name+"が爪を防いだ　けがなし",2.25)
		_remember_gesture(mode)
		sounds.play("iron",o.plane.to_global(o.actor),-12.,.87)
		handled=o.clock
		_counter(true)
		print("THICKET parry buddy=",guarded," t=",snappedf(o.clock,.01))
		return
	var person=o.field.crew_member(o.job)
	if person.hp<=FieldOperations.RETREAT_HP:return
	var prior:float=person.hp
	person.hp=maxf(FieldOperations.RETREAT_HP,prior-BITE)
	_remember_gesture(mode)
	sounds.play("snap",o.plane.to_global(o.actor),-10.)
	injured=o.clock
	print("THICKET hit ",o.job.label," hp=",prior," -> ",person.hp," t=",snappedf(o.clock,.01))
	o.notice("%s が爪を受けた　横に逃げるか Qで迎撃"%o.job.label,2.0)
	if person.hp<=FieldOperations.RETREAT_HP:
		o.walk_to_gate(5,true)
		o.notice("けがをした　荷物を持って外周に戻る",4.)

func _counter(force:=false)->void:
	if o.clock<swing+Fight.INTERVAL or z.hp<=0 or o.must_return():return
	var escort:=_escort()
	if not force and not armed() and not (escort and not hunting and mode in ["warn","stun","hurt"]):return
	var pos:Vector2=o.other if escort else o.actor
	if z.pos.distance_to(pos)>106 or not clear_line(pos,z.pos):
		if not armed():return
		escort=false
		pos=o.actor
		if z.pos.distance_to(pos)>90 or not clear_line(pos,z.pos):return
	if o.going_home or (not escort and o.gathering>=0):return
	striker=o.companion if escort else 1-o.companion
	var delta:Vector2=z.pos-pos
	heading=Compass.direction(Vector2(delta.x,delta.y/.565),heading)
	swing=o.clock
	connected=false

func _strike()->void:
	if connected or striker<0 or o.clock+1e-6<swing+Fight.CONTACT:return
	connected=true
	if o.going_home or o.must_return():return
	var pos:Vector2=o.other if striker==o.companion else o.actor
	if z.hp<=0 or z.pos.distance_to(pos)>106 or not clear_line(pos,z.pos):return
	z.hp=maxi(0,z.hp-Fight.STRIKE)
	blade_contact=true
	flash=o.clock
	impact=z.pos
	var rescue:=hunting and mode in ["alert","chase","warn"]
	if rescue:
		# A blow before take-off breaks the stalk. Once the animal leaps,
		# the squirrel can still dodge, but a late guard cannot rewind it.
		escaped=o.clock+1.7
		z.supper=o.clock+16.
		hunting=false
		print("THICKET interrupted t=",snappedf(o.clock,.01))
	print("THICKET counter hp=",z.hp," t=",snappedf(o.clock,.01)," actor=",striker)
	if z.hp==0:
		gesture=""
		z.respawn=o.clock+RECOVERY
		z.looted=false
		hunting=false
		_state("down",.74)
		stand_down()
		o.notice("カギヅメを倒した　近づいて E で素材を回収")
	elif rescue:
		o.notice("葉尾リスが逃げ切った　落ち着いてから近づこう",2.2)
		_withdraw()
	elif mode not in ["warn","rush","attack","flee"]:
		hunting=false
		_state("hurt",.31)
		if z.hp<=HP/2 or not aggressive:_withdraw()
	# _withdraw may have replaced hurt on this same tick. Show the recoil
	# once, facing the attacker, while the real escape continues immediately.
	if mode=="flee":
		_remember_gesture("hurt")
		var from_hit:Vector2=pos-z.pos
		gesture_face=Compass.direction(Vector2(from_hit.x,from_hit.y/.565),facing)
	elif mode=="hurt":
		_face(pos-z.pos)

func crew_poses()->void:
	if o.area==8:return
	if (o.clock<swing+Fight.SWING or blade_contact) and striker>=0:
		var unit=o.units[striker]
		unit.start("attack",heading)
		# A displayed frame can include several combat steps. Hold the
		# authored sword contact just until the field submits this frame.
		var clip:Dictionary=unit.spec.actions.attack
		var count:int=clip.timeline.size()
		var hit:=int(clip.events.hit)
		var elapsed:float=o.clock-swing
		if blade_contact:
			unit.frame=hit
		elif elapsed<Fight.CONTACT:
			unit.frame=mini(hit-1,floori(hit*elapsed/Fight.CONTACT))
		else:
			var tail:=inverse_lerp(Fight.CONTACT,Fight.SWING,elapsed)
			unit.frame=mini(count-1,hit+floori(tail*(count-hit)))
		unit._draw_layers()
	if o.clock<injured+.25:
		var unit=o.units[1-o.companion]
		unit.start("hurt",unit.heading)
		var n:int=unit.spec.actions.hurt.timeline.size()
		unit.frame=mini(n-1,int((o.clock-injured)*n/.25))
		unit._draw_layers()

func _step_hunter(dt:float)->void:
	seq=clampf((o.clock-since)/maxf(.001,span),0.,1.)
	if mode=="down":return
	var alive:bool=not hunting or (not prey.is_empty() and not prey.missing and not o.wild._tame(prey))
	match mode:
		"idle","rest":
			if seq<1.:return
			if o.clock<z.fed:return
			if _intruder():
				_begin_hunt(false)
			elif _can_hunt() and prey.eating and z.pos.distance_to(prey.pos)<510:
				_begin_hunt(true)
			else:
				var t:float=o.clock*.48+o.area
				var here:Vector2=home+Vector2(60*cos(t),28*sin(t))
				aim=o.ground.nearest(o.area,here)
				_state("walk",1.8)
		"walk":
			if _intruder():_begin_hunt(false)
			elif _can_hunt() and prey.eating:_begin_hunt(true)
			elif _walk(aim,73.,dt)<=0. or seq>=1.:_state("idle",1.48)
		"alert":
			if not alive:_rest(9.)
			elif seq>=1.:_state("chase",3.4 if aggressive else 2.3)
		"chase":
			if not alive or seq>=1. or z.pos.distance_to(home)>455:
				_rest(10.)
				return
			var target:Vector2=prey.pos if hunting else o.actor
			if not hunting and (o.going_home or o.field.health(o.job)<=FieldOperations.RETREAT_HP):
				_rest(10.)
			elif z.pos.distance_to(target)<WINDUP_RANGE and clear_line(z.pos,target):
				_draw_back()
			else:_walk(target,219. if aggressive else 187.,dt)
		"warn":
			if seq>=1.:
				# Keep the old target point. The player can still sidestep.
				if not clear_line(z.pos,aim):_rest(7.)
				elif aim.distance_to(z.pos)<59.:_state("attack",.56)
				else:_state("rush",.43)
		"rush","attack":
			if mode=="rush" and not landed:
				if z.pos.distance_to(landing)>0.:
					# Arrive with cel 8 of 12. The sprite, warning line,
					# player selection and sword all use the same feet.
					var next:Vector2=launch.lerp(landing,minf(1.,seq/CLAW_CONTACT))
					if clear_line(z.pos,next):z.pos=next
			if not landed and seq>=(CLAW_CONTACT if mode=="rush" else .5):_contact()
			if seq>=1.:
				if hunting and z.quarry_hp==0:_state("eat",3.8)
				else:_state("stun",1.4)
		"eat":
			if seq>=1. or z.taken:_rest(19.)
		"stun","hurt":
			if seq>=1.:
				if z.hp<=HP/2 or o.clock-handled<2.:_withdraw()
				else:_rest(8. if aggressive else 15.)
		"flee":
			if seq>=1. or _walk(aim,210.,dt)<.01:_rest(18.)
		"home":
			if seq>=1. or _walk(home,104.,dt)<.01:
				_state("rest",maxf(.1,z.fed-o.clock))

func advance(dt:float)->void:
	if o.area==8:
		_water()
		if _seen(PATCH[8]) and _ripe():z.seen=true
		return
	_replenish()
	_rustle()
	_squirrel(dt)
	sight=_seen(z.pos)
	if sight:z.den_seen=true
	if _seen(PATCH[o.area]) and _ripe():z.seen=true
	_step_hunter(dt)
	if z.hp>0:
		_counter()
		_strike()
	_intercept()


# The flat caps, spotted gills and knotted water leaves are separate from
# inventory icons. Build two small nearest-sampled textures once per visit.
const LANTERN := [
	"          ####       ",
	"        ##gggg##     ",
	"       #gg**oggg#    ",
	"      #ppggooogog#   ",
	"     #gogpppogoppp#  ",
	"    #pgppggpoopoggp# ",
	"    #oooooooogogooo# ",
	"    #pptwttwtwwttp#  ",
	"     ##ppwtwwttp##   ",
	"      ## #witt##     ",
	"   ###gg##wit#       ",
	"  #gg**og#tit#       ",
	" #pgogppgg#it#  ##   ",
	" #ooooggop#it# #t#   ",
	"  #pwttwp#ti# #im#   ",
	"   ##wit##ti##it#    ",
	" #m##ttt#twm#mtm#    ",
	"  #mptpmmtmmimmm##   ",
	"  ##mmm#mmmmmmm##    ",
	"    #### ######      "]
const RIVER := [
	"      ##             ",
	"      #i#       #### ",
	"  ##  #tl#    ##tii# ",
	"  #i# #til#  #tiim#  ",
	"  #ti# #il# #tim##   ",
	"   #tt##il##im## ##  ",
	"    #tmm#l#mm# ##t#  ",
	"   ##mm##ttm# #tlm#  ",
	" ##litt##lt# #tim#   ",
	"#tlimmml#il##imm#    ",
	"#ii#  #l#it#lmm# ##  ",
	" ##    #lit#i## #t#  ",
	"    #####tl#il##im#  ",
	"   #ttttllm#tmlmm#   ",
	"   #mm###tiimlmm#    ",
	"    #ttiiii#mm##     ",
	"     #mmm##mm#       ",
	"       ## ####       "]
const INK := {"#":"233538","p":"72569b","o":"a97dd5","g":"ddaffe","*":"fff8d2","w":"9efbf9","t":"5bd4ba","i":"34885f","m":"1e593e","l":"ddc670"}
var botanical:={}
func _stamp(area:int)->Texture2D:
	if not botanical.has(area):
		var chart:=LANTERN if area==7 else RIVER
		var img:=Image.create(21,chart.size(),false,Image.FORMAT_RGBA8)
		for y in chart.size():
			for x in chart[y].length():
				var tag:String=chart[y][x]
				if INK.has(tag):img.set_pixel(x,y,Color(INK[tag]))
		botanical[area]=ImageTexture.create_from_image(img)
	return botanical[area]

func _shadow(g,p:Vector2,r:float)->void:
	g.draw_set_transform(p.round(),0.,Vector2(1.,.31))
	g.draw_circle(Vector2.ZERO,r,Color("12201874"))
	g.draw_set_transform(Vector2.ZERO)

func _falling(g,p:Vector2)->void:
	var t:float=o.clock+RUSTLE-z.plant
	if t<0.:return
	# Right edge of the arch, then one bounce and a roll down the bank.
	# Keeping the shadow on the bank makes a falling fruit distinct from
	# the pickable one at the foot of the slope, including at chart zoom.
	var fall:=clampf((t-2.3)/1.28,0.,1.)
	var hop:=clampf((t-3.58)/.79,0.,1.)
	var roll:=clampf((t-4.37)/.63,0.,1.)
	var dy:=174.*(1.-fall*fall)+27.*sin(hop*PI)+6.*sin(roll*PI)
	var drift:float=1.-(.28*fall+.45*hop+.27*roll)
	var base_point:=p+Vector2(-81.,-76.)*drift
	var fruit:=base_point+Vector2(5.*sin(4.*t)*(1.-fall),-dy)
	_shadow(g,base_point,11.+9.*fall)
	# The canopy rustles before the fruit falls. It becomes pickable
	# when it settles, at the same foot as the normal harvest action.
	for i in 4:
		var age:=clampf((t-.54*i)/3.,0.,1.)
		if age<=0. or age>=1.:continue
		var base:Vector2=(p+Vector2(-83.+i*17.+26.*sin(i+t*3.),-220.+age*207.)).round()
		var tip:Vector2=base+Vector2(7.*cos(t*5.+i),5.)
		g.draw_line(base,tip,Color("35642a"),6.)
		g.draw_line(base+Vector2.UP,tip,Color("f9db62") if i==1 else Color("abdb55"),3.)
	g.draw_set_transform(fruit.round(),sin(roll*PI)*.25-.22*sin(hop*PI))
	var size:=1.1+.35*fall
	o.wild._tile(g,5,0,size,size,Color("ffc964").lerp(Color.WHITE,fall))
	g.draw_set_transform(Vector2.ZERO)

func _plant(g)->void:
	var p:Vector2=PATCH[o.area]
	if not _seen(p):return
	var t:float=o.clock
	if o.area==8 and surged and o.wild.fauna.friends[2]<0:
		if o.clock>=z.plant:o.wild._ripples(g,p,t,23)
		return
	var fresh:=_ripe()
	if _first_fruit():
		_falling(g,p)
		return
	if o.area==6 and not fresh and z.plant-t>14:return
	var hue:=STONE if o.area==6 else COLD
	if fresh:
		hue.a=.5+.18*sin(t*2.4)
		o.wild._glow(g,p-Vector2(0,22),112,78,hue)
	_shadow(g,p,20 if fresh else 11)
	if o.area==6:
		# A dropped fruit with a tiny crown of leaves. Only the eastern
		# surplus ripens here. The first lure and all six baskets stay intact.
		var s:=1.45 if fresh else .84
		g.draw_set_transform(p.round(),0.,Vector2.ONE)
		o.wild._tile(g,5,0,s,s,Color.WHITE if fresh else Color("87b878"))
		g.draw_set_transform(Vector2.ZERO)
	else:
		var spr:=_stamp(o.area)
		var wh:Vector2=spr.get_size()*(2.4 if fresh else 1.)
		g.draw_texture_rect(spr,Rect2((p-wh*Vector2(.5,1)).round(),wh.round()),false,Color.WHITE if fresh else Color("6f946d"))
	if fresh:
		var v:=Vector2(sin(t*1.9)*14,-46-sin(t*2.2)*6)
		g.draw_rect(Rect2((p+v).round(),Vector2(3,3)),Color("fff2bd"))

func _den_movement(g)->void:
	if not danger():return
	if mode in ["alert","warn","chase","rush","flee"]:
		var dust:=Color("e4d3a1")
		for i in 6:
			var life:=fposmod(o.clock*2.1+i/6.,1.)
			var d:=Vector2((-1 if i%2 else 1)*(12+i*3)*life,8-20*life)
			dust.a=(1.-life)*.78
			g.draw_rect(Rect2((z.pos+d).round(),Vector2(4,3)),dust)
	if mode in ["alert","chase","warn"]:
		# Twigs move before the animal leaves cover.
		var root:Vector2=z.pos+Vector2(-30,5)
		for i in 8:
			var base:=root+Vector2(i*8,4*sin(i*1.8))
			var tip:=base+Vector2(5*sin(o.clock*13+i),-7-i%4*3)
			g.draw_line(base,tip,Color("256041"),4.)
			g.draw_line(tip,tip+Vector2(4,-3),Color("badd63"),3.)
	if mode=="eat" or mode=="rest":return
	if mode not in ["warn","rush","attack"]:return
	var tint:=Color("ff9059") if hunting else Color("ff584b")
	if z.pos.distance_squared_to(landing)>4.:
		g.draw_line(z.pos,landing,Color("541b2399"),8.)
		g.draw_dashed_line(z.pos,landing,tint,4.,9.)
	# Warning uses the exact hit radius and foot position, including bites
	# that originate in place. Never squash it to a decorative ellipse.
	g.draw_set_transform(landing)
	g.draw_circle(Vector2.ZERO,HIT_RADIUS,Color(.8,.14,.09,.12))
	g.draw_arc(Vector2.ZERO,HIT_RADIUS,0.,TAU,40,Color("652836d8"),8.)
	g.draw_arc(Vector2.ZERO,HIT_RADIUS,0.,TAU,40,tint,4.)
	g.draw_arc(Vector2.ZERO,HIT_RADIUS,-PI/2,TAU*(seq if mode=="warn" else 1.)-PI/2,40,Color("ffdf95"),3.)
	g.draw_set_transform(Vector2.ZERO)

# Actual crown centres on the illustrated ford. The current covers the stones
# rather than tinting an arbitrary rectangle, and each ledge catches spray.
const FORD_ROCKS:=[
	[928,532,30],[950,549,28],[952,565,21],[986,568,28],
	[1020,573,29],[1051,587,32],[1075,606,24],[1087,621,29]]
var stone_line:=PackedVector2Array([
	Vector2(905,524),Vector2(926,520),Vector2(944,523),Vector2(955,534),
	Vector2(969,544),Vector2(967,558),Vector2(986,556),Vector2(1010,563),
	Vector2(1025,566),Vector2(1035,574),Vector2(1048,576),Vector2(1070,584),
	Vector2(1078,596),Vector2(1091,602),Vector2(1089,611),Vector2(1102,615),
	Vector2(1104,623),Vector2(1084,630),Vector2(1070,626),Vector2(1070,613),
	Vector2(1057,611),Vector2(1060,600),Vector2(1036,597),Vector2(1023,584),
	Vector2(1002,583),Vector2(982,581),Vector2(969,575),Vector2(946,573),
	Vector2(932,563),Vector2(931,553),Vector2(923,545),Vector2(911,540)])

func _flood(g)->void:
	var t:float=o.wild.fauna.tide
	var phase:=fmod(t,24.)
	if phase<10. or not _seen(PATCH[8]):return
	var depth:=clampf(minf(phase-13.,24.-phase)*1.6,0.,1.)
	if depth>0.:
		g.draw_set_transform(Vector2.ZERO,0.,S)
		g.draw_colored_polygon(stone_line,Color(.015,.49,.55,.68*depth))
		g.draw_set_transform(Vector2.ZERO)
	for i in FORD_ROCKS.size():
		var rock:Array=FORD_ROCKS[i]
		var foot:=Vector2(rock[0],rock[1])*S
		if not _seen(foot):continue
		var span:float=rock[2]
		# The first narrow ripple travels along the upstream edge. When the
		# stones go under, broken white crests travel downstream across them.
		var water:=foot+Vector2(span*.22*cos(i*3.),-13.+2.*sin(t*3.+i))
		for j in 3:
			var age:=fposmod(t*.85+i*.27+j*.36,1.)
			var offset:=Vector2((.43-age)*span*1.9,age*(5.+20.*depth)-2.*j)
			var width:=span*(.23+.73*sin(age*PI))
			var p:Vector2=(water+offset-Vector2(width*.5,0.)).round()
			var alpha:=sin(age*PI)*(.30+.57*depth)
			if depth>0.:
				g.draw_rect(Rect2(p+Vector2(-6,2),Vector2(width+13.,4.)),Color(.04,.92,.81,depth*alpha*.5))
			g.draw_rect(Rect2(p,Vector2(width,2)),Color(.84,1.,.97,alpha))
			g.draw_rect(Rect2(p+Vector2(-7,2),Vector2(8,2)),Color(.77,1.,.94,alpha))
			g.draw_rect(Rect2(p+Vector2(width+4.,-2),Vector2(4.,2.)),Color(1.,1.,.98,alpha))

func traces(g)->void:
	if _first_fruit():
		# Split seed husks between the apple trees and the eastern meadow.
		# A fixed tell in the grass, never a marker tracking live animals.
		for i in HUSKS.size():
			var p:Vector2=HUSKS[i]
			if not _seen(p):continue
			g.draw_set_transform(p,float(i%3-1)*.53)
			g.draw_arc(Vector2.ZERO,8.,.2,PI-.2,8,Color("603423"),7.)
			g.draw_arc(Vector2.ZERO,8.,.25,PI-.25,8,Color("ffaf35"),4.)
			g.draw_arc(Vector2(0,-1),6.,.25,PI-.25,8,STONE,2.)
			g.draw_rect(Rect2(12,-2,4,4),Color("80512e"))
			g.draw_rect(Rect2(17,1,3,3),STONE)
		g.draw_set_transform(Vector2.ZERO)
	# On the chart a dried sprig and two faded tracks only mark known
	# habitats. Neither reveals live position, availability or a death.
	if o.zoom==0:
		if z.seen and not _seen(PATCH[o.area]):
			var root:Vector2=PATCH[o.area]
			g.draw_line(root+Vector2(-12,6),root+Vector2(10,-18),Color("3a422a"),6.)
			for k in 3:
				var stem:=root+Vector2(k*7-7,-k*7)
				var tip:=stem+Vector2(-6,-12) if k!=1 else stem+Vector2(14.,0.)
				g.draw_line(stem,tip,Color("624b30"),9.)
				g.draw_line(stem,tip,STONE,5.)
		if z.den_seen and o.area!=8 and not _seen(home):
			for k in 2:
				g.draw_set_transform(home+Vector2(k*17,k*11),.4)
				g.draw_circle(Vector2(-3,0),8.,Color("50291cd4"))
				for j in 3:g.draw_rect(Rect2(1,-8+6*j,8,4),WARM)
			g.draw_set_transform(Vector2.ZERO)
	if o.area==8:
		_flood(g)
		return
	for trace in tracks:
		var p:Vector2=trace[0]
		var age:float=o.clock-trace[1]
		if age>5. or not _seen(p):continue
		var ink:=Color(.24,.14,.1,.66*(1.-age/5.))
		g.draw_set_transform(p,(2-trace[2])*PI/4.,Vector2(1,.78))
		for i in 3:g.draw_rect(Rect2(1,-6+5*i,5+2*(i%2),3),ink)
		g.draw_circle(Vector2(-3,0),4.5,ink)
	g.draw_set_transform(Vector2.ZERO)
	_den_movement(g)

func _claw(g)->void:
	var action:=mode
	var t:=seq
	var look:=facing
	match mode:
		"walk","home","flee","chase":
			action="run" if mode in ["flee","chase"] else "walk"
			if mode=="walk" and o.area==7 and o.wild._cycle(o)<o.wild.HAZE:
				action="prowl"
			t=stride
		"eat":
			action="graze"
			t=fposmod(o.clock*1.45,1.)
		"rest","idle":t=fposmod(o.clock*.77,1.)
	var tone:=Color.WHITE if aggressive else Color("d7ecf8")
	if mode=="down":
		tone=Color("ccaa9d")
	if o.clock-flash<.09 and impact==z.pos:tone=Color("ffa789")
	if gesture:
		var age:float=o.clock-gesture_time
		# Drop stale poses after a stall. At normal frame rates the attack
		# is already on the correct cel; at 10 Hz preserve it for one draw.
		if age<.16 and z.hp>0:
			action=gesture
			look=gesture_face
			match action:
				"attack":t=.5 # 6 of 12, zero-based
				"rush":t=CLAW_CONTACT # 8 of 12
				"hurt":
					t=clampf(.19+age*3.,.19,.49)
					tone=Color("ffa789")
		# Give a fast renderer the first few recoil frames too, rather
		# than a near-invisible single-frame flash before the turn.
		if gesture!="hurt" or age>=.065:gesture=""
	_shadow(g,z.pos,28. if action!="rush" else 25.-9.*sin(minf(t/CLAW_CONTACT,1.)*PI))
	Living.draw(g,"claw",z.pos,look,SCALE,action,t,tone)
	if mode=="rest" and z.hp>0:
		var mote:=Vector2(18,-60-7*sin(o.clock*2.7))
		o.wild._glow(g,z.pos+mote,14,12,Color("b6ffee8e"))
	if z.hp>0 and z.hp<HP and (armed() or mode in ["stun","hurt","flee"]):
		var bar:Vector2=(z.pos-Vector2(25,99)).round()
		g.draw_rect(Rect2(bar-Vector2.ONE,Vector2(52,6)),Color("303230"))
		g.draw_rect(Rect2(bar,Vector2(50.*z.hp/HP,4)),WARM)

func draw(g,front:bool)->void:
	if (PATCH[o.area].y>o.actor.y)==front:_plant(g)
	if o.area==8:return
	if _can_take_prey() and (z.quarry.y>o.actor.y)==front:
		_shadow(g,z.quarry,24.)
		if Motion.has_clip(prey,"down"):
			var age:float=o.clock+RESPITE-z.return_at
			# Keep the last impact visible even when it is lethal. The one
			# reclaimable body is still the only source of the meat.
			if age<.18 and Motion.has_clip(prey,"hurt"):
				Living.draw(g,"squirrel",z.quarry,prey.heading,prey.size,"hurt",clampf(age/.18,0.,1.),Color("ffd6bd"))
			else:
				Living.draw(g,"squirrel",z.quarry,prey.heading,prey.size,"down",clampf((age-.18)/.57,0.,1.),Color("c6a994"))
		else:
			g.draw_set_transform(z.quarry.round(),-.14,Vector2.ONE)
			o.wild._tile(g,0,3,1.49,.86,Color("c6a994"))
			g.draw_set_transform(Vector2.ZERO)
		if o.actor.distance_to(z.quarry)<150:
			o.wild._glow(g,z.quarry-Vector2(0,10),64,34,Color("ffe18688"))
	if (danger() or _can_take_claw()) and (z.pos.y>o.actor.y)==front:_claw(g)

func effects(g)->void:
	if o.area==8:return
	if armed():
		g.draw_set_transform(o.actor,0.,Vector2(1,.5))
		g.draw_arc(Vector2.ZERO,43,PI,TAU,24,COLD,4.)
		g.draw_set_transform(Vector2.ZERO)
	if o.clock-handled<.32:
		g.draw_arc(impact+Vector2(0,-26),38.,0.,TAU,24,Color("c5faff"),3.)
	var at_hit:float=(o.clock-flash)/.25
	if at_hit<0 or at_hit>1 or not _seen(impact):return
	var p:=impact-Vector2(0,12 if o.area==6 and z.quarry_hp==0 and impact==z.quarry else 29)
	var bright:=Color(1.,.96,.76,1.-at_hit)
	for i in 3:
		var offset:=Vector2((-1+i)*11,-39.+at_hit*39.)
		g.draw_line(p+offset+Vector2(10,-12),p+offset+Vector2(-8,9),bright,3.)
	for i in 5:
		var n:=Vector2.from_angle(i*TAU/5.)
		g.draw_line(p+n*14.,p+n*(18.+23.*at_hit),bright,3.)
