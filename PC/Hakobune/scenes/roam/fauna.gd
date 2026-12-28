extends RefCounted
## Wildlife inhabits persistent patches. Its wake-up area follows the crew,
## not the camera. Population, traits and each home are fixed by the save seed.
const Tame = preload("../valley/taming.gd")
const Lane = preload("../valley/rush.gd")
const Art = preload("fauna_art.gd")
const Ecology = preload("jade_ecology.gd")
const Traces = preload("traces.gd")
const I = GameData.Item
const SPECIES := Ecology.SPECIES
const BASE_HP := {"bug":100, "goat":54, "hare":22, "boar":63, "neck":90, "glider":24}
const SPEED := {"bug":74,"goat":68,"hare":99,"boar":57,"neck":45,"glider":112}
const BATTLE := ["warn", "rush", "windup", "thrust", "pulse"]
const STUDY_SECONDS := 2.0
const TRACK_LIFE := 36.0
const TRACK_LIMIT := 86
const SCOUT := 5 # existing hunter on the way to the old bones
const HABITAT := {
	"dock":["hare"], "meadow":["hare","boar","hare"], "forest":["boar","hare"],
	"river":["hare","boar"], "lake":["hare","boar"], "rock":["goat","bug"],
	"cliff":["goat","goat","bug"], "falls":["goat","hare"],
	"cave":["bug"], "marsh":["boar","bug"], "plateau":["goat","hare"], "ruin":["bug","boar"]}
const LABEL := {"rest":"昼寝","idle":"休息","graze":"草を食べる","drink":"水を飲む",
	"roam":"散歩","flee":"逃走","sense":"警戒","dig":"土掘り","curious":"興味津々",
	"home":"巣へ戻る","warn":"突進注意","rush":"突進","thrust":"角突き","stun":"隙あり",
	"chase":"追跡","react":"なついた","windup":"地響き注意","pulse":"地響き","friend":"採掘を手伝う","feed":"餌を投げる","hunt":"狩り","eat":"食事","alert":"威嚇","alarm":"仲間に警告",
	"prowl":"忍び寄る","pounce":"飛びかかる","circle":"獲物を見定める","sniff":"若葉を探す","browse":"餌へ向かう",
	"scavenge":"においをたどる","bank":"水辺へ向かう","startle":"飛びのく"}
var all:Array = []
var protected := -1
var f
var rng := RandomNumberGenerator.new()
var art := Art.new()
var ecology := Ecology.new()
var notebook:=preload("sightings.gd").new()
var previous := [Vector2.ZERO, Vector2.ZERO]
var awake := []
var sweep := 0.0
var companions := []
var thrower := -1
var food := -1
var thrown_from := Vector2.ZERO
var trail := []
var signs := []
var signs_near := []
var marks := Traces.new()
var coat_hint_at:=0.
var sign_at := 0.0
var gone := {}
var falling:Array = []
var report_at := 0.0
var fruit_hints:={} # one announced harvest per patch across all companions on this trip

func _init(field):
	f = field

func _spawn(kind:String,p:Vector2,leader:int=-1, fixed:=false)->int:
	var k := all.size()
	var rare := not fixed and rng.randf()<.074
	var size := 1.0 if fixed else rng.randf_range(.89,1.16)
	var hp := float(roundi(BASE_HP[kind]*size*(1.15 if rare else 1.0)))
	var courage := rng.randf()
	var curious := rng.randf()
	var temper := "臆病" if courage<.28 else ("物好き" if curious>.58 else "慎重")
	if kind=="bug":temper="巣守り" if fixed or courage<.42 else ("腹ぺこ" if curious>.4 else "執念深い")
	if kind=="goat":temper="一撃離脱" if courage>.38 or fixed else "威嚇好き"
	if kind=="neck":temper="物好き" if fixed or curious>.39 else "温厚"
	if kind=="glider":temper="飛び逃げ" if fixed or courage>.7 else ("執念深い" if courage>.48 else "慎重")
	if kind=="boar" and fixed:temper="物好き"
	var tint := Color("ffe1a5") if rare else Color(1,rng.randf_range(.92,1),rng.randf_range(.84,1))
	var m := {"id":k,"kind":kind,"name":("★ " if rare else "")+SPECIES[kind],"rare":rare,"tint":tint,
		"trait":temper+("・金毛" if rare else ("・大柄" if size>1.06 else "・身軽")),
		"temper":temper,"hp":hp,"max_hp":hp,"size":size,"speed":SPEED[kind]*rng.randf_range(.9,1.1),
		"power":(1. if fixed else rng.randf_range(.88,1.16)), "carry":roundi(size*6*(1.2 if rare else 1.0)),
		"pos":p,"home":p,"dest":p,"leader":leader,"facing":6,"stride":0.,"target":-1,"prey":-1,
		"dead":false,"tamed":false,"bond":0,"feeds":0,"bonus":0,"owner":-1,
		"state":"idle","timer":0.,"duration":rng.randf_range(.3,2.4),"known":false,
		"hunger":rng.randf_range(.1,.9),"cool":0.0,"hurt":0.0,"react":0.,"good":true,"damage":0,"gain":0,
		"lane":null,"power_index":0,"pulse":0,"radius":0.,"path":PackedVector2Array(),"path_at":0.}
	# No extra RNG calls in population generation. Old saves refer to
	# these exact slot numbers and all subsequent traits use the same draw.
	# Per-animal tuning, derived without consuming a population RNG draw.
	# Keep the observation bug and warning-only goats non-aggressive.
	var special:=kind in ["goat","neck","glider"]
	m.aggressive=(kind=="bug" and k!=0 and temper=="執念深い") or (kind=="goat" and temper=="一撃離脱")
	m.sense={"bug":124.,"goat":92.,"neck":109.,"glider":168.,"hare":82.}.get(kind,172.)
	m.pursuit=242. if special else 305.
	m.leash=(368. if special else 495.) if temper=="執念深い" else (240. if special else 315.)
	m.studied=false
	m.study=0.
	m.print_at=p
	m.ready=false
	m.left=true
	m.escort=-1
	m.chain=0
	m.crashed=false
	m.sated=0.
	m.generation=0
	m.corpse_until=0.
	m.hunter=-1
	m.staged=false
	m.nosing=-1
	m.far_at=0.
	m.assess=0.
	m.seam=kind=="bug" and (rare or k==SCOUT)
	if m.seam:
		m.trait="金殻" if rare else "琥珀斑"
		m.tint=Color(1.68,1.25,.65) if rare else Color(1.38,1.06,.78)
	elif rare:
		m.tint=Color(1.19,1.04,.71)
	all.append(m)
	return k

# Building a public path must never shift the random sequence or turn
# another creature into the player's previously befriended one.
func _habitat(p:Vector2)->bool:
	for center:Vector2 in f.terrain.bridges:
		if p.distance_squared_to(center)<300.*300.:return false
	return f.terrain.original_habitat(p)

func setup(data:Dictionary,restore_pass:=Callable())->void:
	rng.seed = int(f.seed_value) ^ 0x23FE91
	_spawn("bug",f.terrain.near(Vector2(1500,5872),-1),-1,true)
	var leader := _spawn("hare",f.terrain.near(Vector2(958,5570),-1),-1,true)
	_spawn("hare",f.terrain.near(Vector2(1008,5552),-1),leader)
	_spawn("boar",f.terrain.near(Vector2(730,5660),-1),-1,true)
	_spawn("goat",f.terrain.near(Vector2(1920,5680),-1),-1,true)
	# A hungry patrol between the bare ledge and the meadow. The rabbit
	# is a possible distraction, so the pack is not always the only target.
	var hunter:=_spawn("bug",f.terrain.near(Vector2(2188,5604),-1))
	all[hunter].temper="腹ぺこ"
	all[hunter].hunger=.93
	_spawn("hare",f.terrain.near(Vector2(2286,5658),-1))
	for y in 13:
		for x in 18:
			var p := Vector2(x*704+rng.randi_range(145,568),y*546+rng.randi_range(107,448))
			if p.distance_to(f.BASE)<1140 or not _habitat(p):continue
			var group:Array = HABITAT.get(f.terrain.zone(p),["hare"])
			var kind:String = group[rng.randi_range(0,group.size()-1)]
			leader = _spawn(kind,f.terrain.near(p,-1))
			if kind in ["hare","goat"] and rng.randf()<.55:
				for j in rng.randi_range(1,2):
					var side := p + Vector2(51*j+38,rng.randi_range(-29,36))
					if _habitat(side):_spawn(kind,f.terrain.near(side,-1),leader)
	# The old slot order ends here. Extra residents have a separate seeded roll.
	ecology.populate(self)
	# First roll the same habitats as a fresh expedition. Reopen the mined
	# path only now, before restoring saved feet and remains on that terrain.
	if restore_pass.is_valid():restore_pass.call()
	if data.get("gone") is Dictionary:gone=data.gone.duplicate()
	var away:=maxf(0,f.elapsed-float(data.get("at",f.elapsed)))
	var records = data.get("mobs",[])
	if records is Array:
		for a in records:
			if not a is Array or a.size()!=14:continue
			var k := int(a[0])
			if k<0 or k>=all.size():continue
			var m:Dictionary = all[k]
			if m.kind!=a[1]:continue
			m.known=bool(a[2])
			m.tamed=bool(a[3])
			m.hp=clampf(float(a[4]),0,m.max_hp)
			m.dead=m.hp<=0
			m.bond=clampi(int(a[5]),0,100)
			m.feeds=int(a[6])
			m.bonus=int(a[7])
			m.owner=clampi(int(a[8]),-1,f.crew.size()-1)
			m.hunger=minf(1.,float(a[9])/1000.0+away*.005)
			m.cool=maxf(0.,float(a[10])/1000.-away)
			m.facing=posmod(int(a[11]),8)
			m.pos=Vector2(int(a[12]),int(a[13]))
			if not f.terrain.walkable(m.pos,-1):m.pos=m.home
			m.print_at=m.pos
			m.ready=true
			m.left=m.facing in [5,6,7]
			if m.tamed:
				companions.append(k)
				m.state="friend"
	# Optional top-level data leaves the 14-value v1 rows intact.
	if data.get("studied") is Array:
		for idx in data.studied:
			if idx is int and idx>=0 and idx<all.size() and all[idx].known:
				all[idx].studied=true
	ecology.restore(self,data)
	notebook.restore(data,all)
	# Only restoration establishes the current generation's markings.
	_nest_signs()
	# Only now are individual escorts known. Reserve separate places for
	# boarding, before the first frame or any of the wildlife sweeps.
	Encounter.arrive(self)
	if data.has("state"):rng.state=int(data.state)
	previous=f.crew.map(func(member):return member.pos)

func save_data()->Dictionary:
	var out := []
	var studied := []
	for m in all:
		if m.studied:studied.append(m.id)
		if m.dead or m.known or m.tamed or m.hp<m.max_hp or m.pos!=m.home or m.generation>0 or m.sated>f.elapsed:
			# Walkability uses floor(position / 32). Keep feet inside that cell.
			out.append([m.id,m.kind,m.known,m.tamed,roundi(m.hp),m.bond,m.feeds,m.bonus,
				m.owner,roundi(m.hunger*1000),roundi(m.cool*1000),m.facing,floori(m.pos.x),floori(m.pos.y)])
	return {"mobs":out,"state":str(rng.state),"at":f.elapsed,"gone":gone.duplicate(),"studied":studied,
		"ecology":ecology.snapshot(self),"journal":notebook.entries.duplicate(true),"clues":notebook.trace_data()}

# Old shell fragments lead to a patch, never to a live offscreen position.
# Fresh prints are laid only on the actual path of a moving creature.
func _nest_signs()->void:
	signs.clear()
	for m in all:
		if Traces.animal(m):Traces.add(self,m)
		if not m.seam:continue
		var home:Vector2=m.home
		var dir:=home.direction_to(f.BASE)
		if m.id==SCOUT:dir=home.direction_to(Vector2(1900,5870))
		for turn:float in [0.,1.22,-1.22,PI]:
			var axis:=dir.rotated(turn)
			var positions:=[]
			for j in range(1,20):
				var p:=home+axis*j*15.+axis.orthogonal()*sin(j*.42)*18.
				if not f.terrain.walkable(p,-1):break
				if j>=4 and j%2==0:positions.append(p.round())
			if positions.size()<3:continue
			for j in positions.size():
				var p:Vector2=positions[j]
				var face:=p.direction_to(home if j==0 else positions[j-1])
				signs.append({"pos":p,"face":face,"route":p.direction_to(home),"id":m.id,"shed":j==positions.size()-1})
			break

func _signs_nearby()->void:
	signs_near.clear()
	for j in range(signs.size()-1,-1,-1):
		var mark:Dictionary=signs[j]
		if mark.has("brood") and not Traces.current(mark,all[mark.id]):signs.remove_at(j)
	for sign_row in signs:
		var m:Dictionary=all[sign_row.id]
		if m.dead or m.tamed or not f.visible_at(sign_row.pos):continue
		signs_near.append(sign_row)
		if not sign_row.shed or m.get("hinted",false) or f.returning:continue
		if f.visible_at(m.pos):continue
		# Keep a trace even if danger, another report or the first live
		# encounter takes the notification strip before it can be read.
		if not m.get("written",false):
			var fresh:bool=notebook.remember(f.terrain.area(sign_row.pos),sign_row,m.rare)
			m.written=true
			if not fresh:
				m.hinted=true
				continue
		if sign_row.has("brood"):
			if f.clock<coat_hint_at:continue
			coat_hint_at=f.clock+8.
		else:
			if f.clock<sign_at:continue
			sign_at=f.clock+12.
		m.hinted=true
		Traces.tell(f,Traces.clue(sign_row,m.rare),sign_row.pos)

func _tracks(m:Dictionary)->void:
	if m.tamed or not (m.rare or m.seam or m.state in ["hunt","flee"]):return
	var p:Vector2=m.pos
	if p.distance_squared_to(m.print_at)<22.*22.:return
	var v:Vector2=m.print_at.direction_to(p)
	m.print_at=p
	# Cap per insertion too. Many animals may leave tracks between sweeps.
	if trail.size()>=TRACK_LIMIT:trail.pop_front()
	var mark:Dictionary={"pos":(p-v*13.).round(),"face":v,"kind":m.kind,"gold":m.rare or m.seam,"at":f.clock}
	if Traces.animal(m):
		mark.id=m.id
		mark.brood=m.generation
	trail.append(mark)

func _study(m:Dictionary,dt:float,distance:float)->void:
	if m.studied or m.tamed or f.returning or not m.known:return
	if f.selected!="mob" or f.target!=m.id or not f.visible_at(m.pos):return
	if m.target>=0 or m.state in BATTLE or m.state=="feed" or distance<105.:return
	m.study+=dt
	if m.study<STUDY_SECONDS:return
	m.studied=true
	notebook.note(m,f.terrain.area(m.pos))
	print("ROAM observed ",m.id," ",m.name," ",m.temper," t=",snappedf(f.clock,.01))
	if m.kind=="bug":
		f.notice(("金殻" if m.rare else "琥珀斑")+"！　仲間になると岩を掘る力がさらに＋１" if m.seam else "好物は食料　弱るほどなつきやすい",4)
	elif m.kind=="hare":f.notice("耳を立てて走ったら、近くで狩りが始まるかも")
	elif m.kind=="neck":f.notice("なつくと谷で一緒に赤実を探す　食料あと%d個"%_remaining_food(m),4.)
	elif m.kind=="glider":f.notice("仲間と歩けば狙われにくい" if m.temper=="慎重" else "獲物に夢中なときは通り抜けるチャンス",4.)
	elif m.kind=="boar":f.notice("こちらから手を出さなければ安全。土を掘って食べ物を探します")
	else:f.notice("威嚇だけで退きます" if m.temper=="威嚇好き" else "角を下げたら離れよう。一度突くと逃げます")

func _change(m:Dictionary,state:String,duration:float)->void:
	if state in ["warn","rush","stun","windup"] and "cues" in f:f.cues.tell(m,state)
	m.state=state
	m.timer=0.
	m.duration=duration

# The atlas uses facing. Preserve the last lateral direction for the
# two-sided fallback on vertical moves.
func _face(m:Dictionary,axis:Vector2)->void:
	m.facing=Art.Sheet.direction(axis,m.facing)
	if m.facing in [1,2,3,5,6,7]:
		m.left=m.facing>4

func _travel(m:Dictionary,to:Vector2,speed:float,dt:float)->bool:
	var p:Vector2=m.pos
	var dest:=p.move_toward(to,minf(10.,dt*speed))
	if dest==p or not f.terrain.walkable(dest,-1):return false
	# Do not slip diagonally between the ends of two cliff cells.
	if Vector2i(p/32.)!=Vector2i(dest/32.) and not f.terrain._clear(p,dest,0):return false
	_face(m,dest-p)
	m.pos=dest
	var advance:float=Vector2((dest.x-p.x)/16.,(dest.y-p.y)/9.033).length()/m.size
	m.stride+=advance
	# Walk and gallop have different physical strides. Only apply a change
	# of stride to new ground, never to the whole path behind the animal.
	if m.kind=="neck" or (m.kind=="glider" and m.state not in ["pounce","stun","rush","thrust"]):
		var step:float=Art.Living.RUN[m.kind] if Art.running(m) else Art.Living.STEPS[m.kind]
		m.gait=fposmod(m.get("gait",0.)+advance*16./step,1.)
	_tracks(m)
	return dest.distance_to(to)>0.5

func _leg(m:Dictionary,state:String,dest:Vector2,time:float)->void:
	m.dest=dest
	_change(m,state,time)

func _flee(m:Dictionary,p:Vector2)->void:
	var axis:Vector2=p.direction_to(m.pos)
	if axis.is_zero_approx():axis=Vector2.LEFT
	# Run along the bank if the straight line dead-ends at a ledge.
	axis=axis.rotated(rng.randf_range(-.32,.32))
	var end:Vector2=m.pos
	for turn:float in [0.,.57,-.57,1.18,-1.18,1.61,-1.61]:
		var to:Vector2=m.pos
		var step:=axis.rotated(turn)*12.
		for j in 14:
			if not f.terrain.walkable(to+step,-1):break
			to+=step
		# Use the next turn when a retreat would run through an intact
		# outcrop. One cover query per candidate, not per travel tick.
		if to!=m.pos and f.terrain.blocking_rock(m.pos,to)!=Vector2.INF:continue
		if to.distance_squared_to(m.pos)>end.distance_squared_to(m.pos):end=to
		if end.distance_squared_to(m.pos)>132.*132.:break
	_leg(m,"flee",end,1.75)
	m.cool=4.
	m.target=-1

func _alarm(prey:Dictionary,p:Vector2)->void:
	# Only nearby herd mates react. A warning cannot cascade between camps.
	for k in awake:
		var other:Dictionary=all[k]
		if k==prey.id or other.dead or other.kind!="hare" or other.cool>0:continue
		if other.pos.distance_squared_to(prey.pos)>142.*142.:continue
		_face(other,other.pos.direction_to(p))
		_leg(other,"alarm",p,.38)
		other.cool=1.

func _regroup_neck(m:Dictionary)->bool:
	# A herd slot survives an adoption, but the wild animal stays in its
	# clearing. Its former leader can now be at the far end of the valley.
	if m.leader<0 or m.tamed:return false
	var lead:Dictionary=all[m.leader]
	if lead.dead or lead.tamed or lead.pos.distance_to(m.home)>215.:return false
	var gap:float=m.pos.distance_to(lead.pos)
	if gap>=48. and gap<=78.:return false
	# Arrive on the near shoulder, halfway between separation and recall.
	# Check both sides of cover only when picking a waypoint.
	var away:Vector2=lead.pos.direction_to(m.pos)
	if away.is_zero_approx():away=Vector2.DOWN.rotated(m.id*2.4)
	for turn:float in [0.,.78,-.78]:
		var flank:Vector2=lead.pos+away.rotated(turn)*63.
		if flank.distance_to(m.home)>215.:continue
		if not ecology.clear(f,m.pos,flank) or not ecology.clear(f,lead.pos,flank):continue
		if f.terrain.blocking_rock(m.pos,flank)!=Vector2.INF or f.terrain.blocking_rock(lead.pos,flank)!=Vector2.INF:continue
		_leg(m,"roam",flank,4.)
		return true
	return false

func _idle(m:Dictionary)->void:
	# Decision only on reaching a waypoint or completing a behaviour.
	if m.id==0:
		_change(m,"dig" if m.state!="dig" else "idle",2.6)
		return
	# Before settling down, one herd mate walks aside. The lower slot
	# keeps its position so both do not sidestep in the same direction.
	if m.kind in ["hare","neck","goat","boar"] and m.hunter<0:
		for k in awake:
			if k>=m.id:break
			var other:Dictionary=all[k]
			if other.dead or other.kind!=m.kind:continue
			var space:=48. if m.kind=="neck" else 29.
			if other.pos.distance_squared_to(m.pos)>=space*space:continue
			if m.kind=="neck" and k==m.leader and not other.tamed:
				if _regroup_neck(m):return
				continue
			var away:Vector2=other.pos.direction_to(m.pos)
			if away.is_zero_approx():away=Vector2.DOWN.rotated(m.id*2.4)
			var edge:Vector2=m.pos+away*space
			if edge.distance_to(m.home)<215. and ecology.clear(f,m.pos,edge):
				_leg(m,"roam",edge,3.5)
				return
	if m.kind!="neck" and m.leader>=0 and not all[m.leader].dead:
		var p:Vector2=all[m.leader].pos
		if p.distance_to(m.pos)>78:
			_leg(m,"roam",p+Vector2(39,23 if m.id%2==1 else -23),4.)
			return
	if ecology.forage(self,m):return
	# A moving herd must not keep a hungry browser from a reachable tree.
	if m.kind=="neck" and _regroup_neck(m):return
	if rng.randf() < .49:
		var dest:Vector2=m.home+Vector2.from_angle(rng.randf()*TAU)*rng.randf_range(32,124)
		_leg(m,"roam",dest,4.)
	elif m.hunger>.4:
		_change(m,"dig" if m.kind in ["bug","boar"] else "graze",2.5)
		m.hunger=maxf(0,m.hunger-.32)
	else:
		_change(m,"rest" if m.hunger<.2 else "sense",rng.randf_range(1.3,3.5))

func _react(m:Dictionary,i:int,d:float)->void:
	if m.cool>0 or m.target>=0 or m.state in BATTLE or m.state in ["react","feed","stun","home","flee","alert","alarm","startle"]:return
	if d>m.sense or f.returning or f.crew[i].hp<=0 or m.get("friendly",false) or m.get("npc",false):return
	var p:Vector2=f.crew[i].pos
	if not ecology.clear(f,m.pos,p):return
	if m.aggressive:
		if m.prey>=0:ecology.release(self,m)
		_face(m,m.pos.direction_to(p))
		m.watch=i
		_change(m,"alert",1.15 if m.kind=="goat" else .92)
	elif m.kind=="hare":
		_alarm(m,p)
		_flee(m,p)
	elif m.kind in ["neck","glider"]:
		if not ecology.approaches(self,m,i,d):return
		_face(m,m.pos.direction_to(p))
		m.watch=i
		_change(m,"alert",1.1 if m.kind=="neck" else .86)
	elif (m.kind=="bug" and m.id!=0 and (m.hunger>.69 or d<60)) or (m.kind=="goat" and m.temper=="威嚇好き"):
		# A warning is not yet an attack order, so neutral escorts need
		# not break ranks. Stepping back here entirely avoids combat.
		_face(m,m.pos.direction_to(p))
		m.watch=i
		_change(m,"alert",1.15 if m.kind=="goat" else .92)
	elif m.temper=="物好き" and d<172 and d>59:
		_leg(m,"curious",p.move_toward(m.pos,48.),2.55)
		m.cool=6.

func _animal(m:Dictionary,dt:float)->void:
	if m.timer>=m.duration:
		if m.state=="alert":
			var actor:Dictionary=f.crew[m.watch]
			var reach:float=minf(m.pursuit,m.sense+(15. if m.kind=="glider" else 9.))
			if (not m.aggressive and m.temper=="威嚇好き") or f.returning or actor.hp<=0 or actor.pos.distance_to(m.pos)>reach or not ecology.clear(f,m.pos,actor.pos):
				_change(m,"sense",1.6)
				m.cool=4.
			else:
				m.chain=0
				m.target=m.watch
				_change(m,"chase",2.9)
			return
		elif m.state in ["alarm","startle"]:
			_flee(m,m.dest)
		elif m.state=="home":
			_change(m,"sense",1.5)
		else:_idle(m)
	match m.state:
		"browse","scavenge","bank":ecology.follow_scent(self,m,dt)
		"flee","home","roam","curious":
			var v:float=m.speed*({"flee":1.35,"home":1.2,"roam":.38,"curious":.63}[m.state])
			if not _travel(m,m.dest,v,dt):_change(m,"sense",1.3)

func threat(i:int)->int:
	var best := -1
	var range2 := 182.0*182.
	for k in awake:
		var m:Dictionary=all[k]
		if m.dead or m.tamed or m.kind=="neck" or m.target<0 or protects(k,i):continue
		var d:float=m.pos.distance_squared_to(f.crew[i].pos)
		if d<range2 and f.visible_at(m.pos):
			best=k
			range2=d
	return best

# Reoccupation uses world time and takes place only outside sight, never
# on reload or in the middle of observation. Adopted animals keep their slot.
func _lost(m:Dictionary,show_fall:bool=true)->void:
	if m.dead or m.tamed:return
	ecology.release(self,m)
	if show_fall and m.kind in ["goat","neck","glider","hare","bug","boar"] and f.visible_at(m.pos):
		falling.append([m.id,f.clock])
	m.dead=true
	m.target=-1
	m.prey=-1
	m.hp=0.
	gone[str(m.id)]=f.elapsed+(420. if m.rare else 210.)
	f.jobs.stop_attack(m.id)

func _repopulate()->void:
	for key in gone.keys():
		var k:=int(key)
		if k<0 or k>=all.size() or not (gone[key] is float or gone[key] is int):continue
		var m:Dictionary=all[k]
		if f.elapsed<gone[key] or not m.dead or m.tamed or f.visible_at(m.home):continue
		m.dead=false
		m.hp=m.max_hp
		m.pos=m.home
		m.owner=-1
		m.bond=0
		m.bonus=0
		m.feeds=0
		m.hunger=.45
		m.known=false
		m.ready=false
		m.study=0.
		m.studied=false
		m.hinted=false
		m.written=false
		m.print_at=m.home
		ecology.replace(self,m)
		Traces.add(self,m)
		_change(m,"idle",2.)
		gone.erase(key)

func _hunt(m:Dictionary,dt:float)->bool:
	return ecology.hunt(self,m,dt)

func _sweep()->void:
	ecology.sweep(self)
	_repopulate()
	awake.clear()
	for m in all:
		if m.dead:continue
		var d2:=INF
		for member in f.crew:d2=minf(d2,m.pos.distance_squared_to(member.pos))
		# First encounters belong to the live sight checks below. Known
		# animals on older saves only earn a district when re-sighted.
		if m.known and not m.tamed and d2<=370.*370. and f.visible_at(m.pos):
			notebook.note(m,f.terrain.area(m.pos))
		if m.hunter>=0 and all[m.hunter].prey!=m.id:m.hunter=-1
		if m.tamed or m.target>=0 or m.id==protected or m.prey>=0 or m.hunter>=0 or d2<=maxf(550.*550.,m.sense*m.sense):
			awake.append(m.id)
			m.far_at=f.elapsed
		elif m.ready and f.elapsed-m.far_at>10.:
			ecology.distant(self,m)
	while not trail.is_empty() and f.clock-trail[0].at>TRACK_LIFE:trail.pop_front()
	if trail.size()>TRACK_LIMIT:trail=trail.slice(-TRACK_LIMIT)
	_signs_nearby()

func tick(dt:float)->void:
	while not falling.is_empty() and f.clock-falling[0][1]>=.64:falling.pop_front()
	sweep-=dt
	if sweep<=0:
		sweep=.22
		_sweep()
	elif not ecology.remains.is_empty():
		# Loose meat expires before this substep's pickup contact, even
		# when the next territorial/visibility update isn't due yet.
		ecology.sweep(self)
	for k in awake:
		var m:Dictionary=all[k]
		if m.dead:continue
		m.timer+=dt
		m.hurt=maxf(0,m.hurt-dt)
		m.react=maxf(0,m.react-dt)
		m.cool=maxf(0,m.cool-dt)
		m.hunger=minf(1.,m.hunger+.015*dt)
		if m.tamed:
			_friend(m,dt)
			continue
		var i:=0
		var d:=INF
		for j in f.crew.size():
			if f.crew[j].hp<=0:continue
			var distance:float=m.pos.distance_to(f.crew[j].pos)
			if distance<d:
				d=distance
				i=j
		if not m.known and f.visible_at(m.pos):
			m.known=true
			notebook.note(m,f.terrain.area(m.pos))
			if (m.rare or m.kind=="bug" or f.clock>report_at) and not f.returning:
				if Traces.animal(m):
					m.hinted=true
					Traces.tell(f,"★ "+Ecology.MARKS[m.kind]+"の"+SPECIES[m.kind]+"　離れて観察しよう",m.pos)
				else:
					f.report(m.trait+"の虫！　離れて左クリックで観察" if m.seam else f.crew[i].name+"が"+m.name+"を発見",m.pos)
				report_at=f.clock+7.
		_study(m,dt,d)
		# This first hunt starts at observation distance so a passer-by
		# can actually witness it. Never re-stage it on reload.
		if (m.staged or k in [SCOUT,SCOUT+1]) and not m.ready:
			var wake:=225. if m.kind=="glider" else 300.
			if (d>wake or (m.staged and not f.visible_at(m.pos))) and m.target<0 and m.hp==m.max_hp and m.hunter<0:
				m.timer=0.
				continue
			m.ready=true
			if k==SCOUT:all[SCOUT+1].ready=true
		m.ready=true
		if protected==k and not m.state in BATTLE:
			if m.prey>=0:ecology.release(self,m)
			if _throw(m,dt):continue
		if m.state=="react" and m.timer<m.duration:continue
		if m.state in BATTLE or m.state=="stun" or m.target>=0:
			_fight(m,dt)
			continue
		if m.get("friendly",false) or m.get("npc",false):continue
		if m.kind in ["bug","glider"] and m.id!=0 and not (m.aggressive and d<=m.sense) and (d>58 or m.prey>=0 or m.state=="eat") and _hunt(m,dt):continue
		_react(m,i,d)
		if m.target<0:_animal(m,dt)
	for i in f.crew.size():previous[i]=f.crew[i].pos

# Reuse the valley's fixed lane and swept first-contact test.
func open(p:Vector2)->bool:
	return f.terrain.walkable(p,-1)

const Encounter := preload("encounter.gd")

func _withdraw(m:Dictionary)->void:
	m.target=-1
	m.cool=4.0
	_leg(m,"home",m.home,5.)

func _warn(m:Dictionary,p:Vector2)->void:
	_face(m,m.pos.direction_to(p))
	m.power_index=0 if m.hp>.70*m.max_hp else (1 if m.hp>.40*m.max_hp else 2)
	if m.kind=="bug":
		m.lane=Lane.new(self,m.pos,p)
		Encounter.clip_rocks(self,m,m.lane)
		_change(m,"warn",Lane.WARNING)
	elif m.kind in ["goat","neck","glider"]:
		Encounter.warn(self,m,p)
	else:
		m.dest=m.pos.move_toward(p,52)
		m.radius=36.
		_change(m,"warn",1.2)
	if OS.is_debug_build():print("ROAM warn ",m.id," ",m.name," ",m.temper," hp=",m.hp," t=",snappedf(f.clock,.01))

func _splash(m:Dictionary)->void:
	for i in f.crew.size():
		var p:Vector2=f.crew[i].pos
		if p.distance_to(m.dest)>m.radius or f.jobs.intangible(i) or not f.terrain.melee_clear(m.pos,p):continue
		var damage:=6.0
		if m.kind=="bug":damage=Tame.COMBOS[mini(m.feeds,3)].pulses[m.pulse].damage
		f.hurt(i,damage*m.power,m.pos)

func _post_dash(m:Dictionary)->void:
	var pulses:Array=Tame.COMBOS[mini(m.feeds,3)].pulses
	if m.pulse>=pulses.size():
		_change(m,"stun",.95)
		return
	var pulse:Dictionary=pulses[m.pulse]
	m.radius=pulse.radius
	m.dest=m.pos
	_change(m,"windup",pulse.delay)

func _fight(m:Dictionary,dt:float)->void:
	if m.target<0:
		_withdraw(m)
		return
	var p:Vector2=f.crew[m.target].pos
	if m.kind in ["goat","neck","glider"]:
		Encounter.fight(self,m,dt,p)
		return
	match m.state:
		"warn":
			var when:float=m.duration-.51
			if m.timer>=when and m.timer-dt<when:
				for i in f.crew.size():
					var r:Vector2=f.crew[i].pos
					if (m.lane.threatens(r) if m.kind=="bug" else m.dest.distance_to(r)<36.) and f.terrain.melee_clear(m.pos,r):
						f.tactics.respond(i,m)
			if m.timer+0.000001>=m.duration:
				if m.kind=="bug":
					_change(m,"rush",1.)
					if OS.is_debug_build():print("ROAM rush ",m.id," t=",snappedf(f.clock,.01))
				else:
					m.radius=36.
					_change(m,"thrust",.5)
		"rush":
			var bodies:Dictionary={}
			for i in f.crew.size():
				var body:Vector2=f.crew[i].pos
				if m.pos.distance_squared_to(body)>54.*54. or f.jobs.intangible(i):continue
				if f.terrain.melee_clear(m.pos,body):bodies[str(i)]=[previous[i],body]
			var phase:Dictionary=Tame.ATTACKS[m.power_index]
			var id:String=m.lane.step(dt,bodies,phase.speed)
			var step:Vector2=m.lane.center()
			# The ford may have flooded during wind-up. Stay on this bank
			# and do not resolve a hit or a pulse on the submerged cell.
			if not f.terrain.melee_clear(m.pos,step):
				_change(m,"stun",.95)
				return
			m.pos=step
			if id!="":
				f.hurt(int(id),phase.power*m.power,m.pos)
				m.hurt=.18
			if id!="" or m.lane.distance<=m.lane.progress:
				m.pulse=0
				_post_dash(m)
		"thrust":
			if m.timer>=m.duration:
				_splash(m)
				_change(m,"stun",.72)
		"windup":
			var cue:=maxf(.01,m.duration-.34)
			if m.timer>=cue and m.timer-dt<cue:
				for i in f.crew.size():
					var point:Vector2=f.crew[i].pos
					if point.distance_to(m.dest)<=m.radius and f.terrain.melee_clear(m.pos,point):f.tactics.respond(i,m,true)
			if m.timer>=m.duration:
				_splash(m)
				_change(m,"pulse",.34)
		"pulse":
			if m.timer>=m.duration:
				m.pulse+=1
				_post_dash(m)
		"stun":
			if m.timer<m.duration:return
			if m.kind!="bug" or m.temper=="腹ぺこ":
				_flee(m,p)
			else:_change(m,"chase",3.5)
		_:
			var d:float=p.distance_to(m.pos)
			if f.returning or f.crew[m.target].hp<=0 or d>m.pursuit or p.distance_to(m.home)>m.leash or m.timer>3.5 or not f.terrain.melee_clear(m.pos,p):
				_withdraw(m)
			elif d<=(132 if m.kind=="bug" else 67):
				_warn(m,p)
			elif not _travel(m,p,m.speed,dt):
				_withdraw(m)

func _recoil(m:Dictionary,source:Vector2)->void:
	# Keep foot coordinates and committed telegraphs authoritative. Only
	# the shoulders recoil; clip the small sprite offset at solid terrain.
	m.flinch=m.state not in BATTLE and m.state!="pounce" and not (m.kind=="boar" and m.state=="stun")
	m.hit_origin=m.pos
	m.hit_shift=Vector2.ZERO
	if not m.flinch:return
	var axis:=source.direction_to(m.pos)
	m.hit_face=Art.Sheet.direction(-axis,m.facing)
	var back:=axis*(4. if m.kind=="neck" else (7. if m.kind=="glider" else 6.))
	for n in 3:
		if f.terrain.melee_clear(m.pos,m.pos+back):
			m.hit_shift=back
			break
		back*=.5

func strike(k:int,i:int)->void:
	var m:Dictionary=all[k]
	if not f.jobs._valid_mob(k) or protects(k,i) or not f.jobs.can_strike(i,m.pos):return
	if m.prey>=0:ecology.release(self,m)
	if "cues" in f:f.cues.mix.play("swipe",f.screen(m.pos),-11.)
	var hit:float=Tame.STRIKE*f.main.workers[i].weapon_mult()
	m.hp=maxf(0,m.hp-hit)
	if OS.is_debug_build():print("ROAM hit ",k," hp=",m.hp," bond=",m.bond," t=",snappedf(f.clock,.01))
	m.hurt=.21
	m.damage=hit
	if m.hp<=0:
		_lost(m)
		f.nodes.drop(m.pos,I.MEAT,2 if m.kind=="boar" else 1)
		if m.kind=="bug":f.nodes.drop(m.pos+Vector2(10,7),I.CARAPACE,1)
		if m.kind=="goat":f.nodes.drop(m.pos+Vector2(10,7),I.HORN_CHIP,1)
		f.notice(m.name+"を倒した　落ちた品を拾えます")
		print("ROAM defeated ",k," ",m.name," t=",snappedf(f.clock,.01))
		return
	if m.kind in ["goat","glider","neck","boar"]:_recoil(m,f.crew[i].pos)
	# A defender can draw an approaching enemy off a worker. Never redirect
	# a telegraphed lane or an attack that has already committed.
	if m.state=="chase" and m.target>=0 and f.jobs.formation_role(i)=="防御":
		m.target=i
	if m.state in BATTLE or m.state=="stun" or m.target>=0:return
	if m.kind in ["hare","neck"] or m.temper=="臆病":
		_flee(m,f.crew[i].pos)
	else:
		m.chain=0
		m.target=i
		_change(m,"chase",2.)

func gauge(k:int)->int:
	return all[k].bond

# The last successful feeder may deliberately weaken a bonded bug again.
# This is a display hint, not an ownership requirement for the next gift.
func weakener(k:int)->int:
	var m:Dictionary=all[k]
	if m.kind!="bug" or m.dead or m.tamed or m.bond<=0:return -1
	return m.owner

func protects(k:int,i:int)->bool:
	var m:Dictionary=all[k]
	return m.tamed or k==protected or (m.bond>0 and m.owner!=i) or m.react>0

# Sated gliders still defend their personal space. Read the existing
# hunting deadline, never infer a safe passage from hunger or a rest pose.
func meal_pause(m:Dictionary)->float:
	if m.kind!="glider" or m.dead or m.tamed or not m.known or m.sated<=f.elapsed:return 0.
	if m.target>=0 or m.prey>=0 or m.hurt>0 or m.state not in ["eat","idle","rest","roam","sense"]:return 0.
	if not f.visible_at(m.pos):return 0.
	return m.sated-f.elapsed

# Studying a live animal reveals its nature, even when the lower
# line has to carry an urgent warning or identify the last feeder.
func animal_heading(k:int)->String:
	var m:Dictionary=all[k]
	var label:String=m.name
	if m.studied and not m.dead and m.kind in ["neck","bug"]:
		label+=" "+m.temper
	return "%s　HP %d/%d"%[label,ceili(m.hp),int(m.max_hp)]

func _remaining_food(m:Dictionary)->int:
	return ceili((100-m.bond)/float(Encounter.FRIEND_FOOD_GAIN))

func explain(k:int)->String:
	var m:Dictionary=all[k]
	if m.dead:return "倒した"
	if m.tamed:
		if m.get("waiting",false):return "道が切れたので待機中"
		var task: String="赤実を探す" if m.kind=="neck" else "採掘＋%d"%_strength(m)
		return task+"　"+_escort_name(m)+"と一緒"
	if k==protected:return "攻撃のあとに餌を渡す" if m.state in BATTLE else "餌を投げています"
	if m.kind=="neck" and m.state in ["alert","warn","thrust"]:return "鼻で押すよ　けがはしない"
	if m.kind=="goat":
		if m.state=="warn":return "岩を盾にして横へ"
		if m.state=="stun" and m.crashed:return "岩にぶつかり目を回している"
	if m.kind=="glider" and m.state in ["warn","rush","thrust"]:
		return "飛びかかる！　横へ逃げよう" if m.lane else "かみつく！　離れよう"
	if m.state=="alert":return "威嚇中　離れて避けよう"
	if m.kind=="neck" and m.studied:
		var coat:String=Ecology.MARKS.neck if m.rare else ("大柄" if m.size>1.06 else "身軽")
		return "%s　食料あと%d個で谷の仲間"%[coat,_remaining_food(m)]
	if m.kind=="glider" and m.studied:
		var pause_left:=meal_pause(m)
		if pause_left>0.:
			for member in f.crew:
				if member.hp>0 and member.pos.distance_squared_to(m.pos)<80.*80.:
					return "満腹でも近すぎるよ　離れよう"
			if pause_left<=5.:return "もうすぐ食休みが終わる　離れよう"
			return "おなかいっぱい　少し離れて通ろう"
	if m.state in BATTLE or m.target>=0 or m.bond or m.hp<m.max_hp:
		return m.trait+"　"+LABEL.get(m.state,"警戒")
	if not m.studied:
		var d:=INF
		for member in f.crew:d=minf(d,m.pos.distance_to(member.pos))
		if d<105.:return "少し離れると観察できる"
		return "%s　観察 %d％"%[LABEL.get(m.state,"休息"),floori(m.study*100/STUDY_SECONDS)]
	if m.kind=="bug":return "%s　谷で同行・採掘＋%d"%[m.trait,_strength(m)] if m.seam else "好物は食料　谷で一緒に採掘"
	return m.trait+"　"+LABEL.get(m.state,"休息")

func _gain(m:Dictionary,item:int)->int:
	if m.kind=="neck":
		return mini(100-m.bond,Encounter.FRIEND_FOOD_GAIN) if item==I.FOOD and m.studied and m.hp>0 else 0
	if m.hp>=m.max_hp or m.hp<=0:return 0
	var spec:Dictionary=Tame.FOOD[item]
	var missing:float=1.0-m.hp/m.max_hp
	return mini(100-m.bond,spec.base+roundi(spec.bonus*missing*missing))

func foods(k:int)->Array:
	if k<0 or k>=all.size():return []
	var m:Dictionary=all[k]
	var result := []
	if m.kind=="bug" and not m.dead and not m.tamed:
		for item in Tame.FOOD:
			result.append({"item":item,"label":Tame.FOOD[item].label,"gain":_gain(m,item)})
	elif m.kind=="neck" and not m.dead and not m.tamed:
		result.append({"item":I.FOOD,"label":Tame.FOOD[I.FOOD].label,"gain":_gain(m,I.FOOD)})
	return result

func feed_reason(k:int,i:int)->String:
	if k<0 or k>=all.size():return "相手を選んでください"
	var m:Dictionary=all[k]
	if m.dead or m.tamed or m.kind not in ["bug","neck"]:return "この相手には渡せません"
	if protected>=0:return "餌を渡しています"
	if m.kind=="neck" and not m.studied:return "少し離れて２秒ほど観察しよう"
	if m.kind=="bug" and m.hp>=m.max_hp:
		var who:=weakener(k)
		if who>=0:return f.crew[who].name+"で弱らせよう　餌はどちらからでも"
		return "少し弱らせると餌を渡せます"
	if f.returning or f.crew[i].hp<=30:return "今は舟で休もう"
	if f.crew[i].policy=="逃げろ":return f.crew[i].name+"は退避中　再開してから餌を渡そう"
	if f.crew[i].pos.distance_to(m.pos)>240:return "もう少し近づこう"
	if not Encounter.clear(f,f.crew[i].pos,m.pos):return "間に障害物があります　回りこもう"
	return ""

func feed(k:int,i:int,item:int)->bool:
	var reason:=feed_reason(k,i)
	if not reason.is_empty():
		f.notice(reason)
		return false
	if all[k].kind=="neck" and item!=I.FOOD:
		f.notice("ノッポクビには食料を渡そう")
		return false
	if not Tame.FOOD.has(item) or f.stock(item)<1:
		f.notice("舟の餌が足りません")
		return false
	thrower=i
	food=item
	protected=k
	f.notice("動きが止まったら餌を渡します" if all[k].state in BATTLE else "餌を投げます")
	return true

# Cancel at the order boundary. A quick resume in the same tick must
# never resurrect an offer, including one waiting for a wind-up to end.
func cancel_food(i:int)->bool:
	if protected<0 or thrower!=i:return false
	var m:Dictionary=all[protected]
	protected=-1
	if m.state=="feed":_withdraw(m)
	f.notice(f.crew[i].name+"は退避　餌は使っていません")
	return true

func _throw(m:Dictionary,_dt:float)->bool:
	var who:Dictionary=f.crew[thrower]
	if f.returning or who.hp<=30 or who.pos.distance_to(m.pos)>330 or not Encounter.clear(f,who.pos,m.pos):
		protected=-1
		f.notice("餌を渡せませんでした　消費なし")
		if m.state=="feed":_withdraw(m)
		return false
	if m.state!="feed":
		thrown_from=who.pos
		f.jobs.freeze(thrower,Tame.SHOW_FOOD+Tame.FLIGHT)
		_change(m,"feed",Tame.SHOW_FOOD+Tame.FLIGHT)
	elif m.timer>=m.duration:
		protected=-1
		var gain:=_gain(m,food)
		if gain<=0 or not f.pay({food:1}):
			f.notice("いまは受け取れません　消費なし" if gain<=0 else "舟に餌がありません")
			_withdraw(m)
			return true
		m.gain=gain
		m.bond+=m.gain
		if m.kind=="bug":
			m.bonus+=maxi(0,m.gain-Tame.FOOD[food].base)
		else:
			m.cool=20.
		# A successful gift supersedes *both* crew members' earlier attacks.
		# The feeder may issue a new order after the reaction has ended.
		f.jobs.stop_attack(m.id)
		m.owner=thrower
		m.feeds+=1
		m.hp=m.max_hp
		m.good=food==Tame.FAVORITE
		m.react=.68
		m.target=-1
		m.prey=-1
		_change(m,"react",1.)
		print("ROAM fed ",m.id," item=",food," owner=",thrower," gain=",m.gain," bond=",m.bond," remaining=",f.stock(food))
		if m.bond>=100:
			m.tamed=true
			notebook.note(m,f.terrain.area(m.pos) if f.visible_at(m.pos) else "")
			companions.append(m.id)
			if m.kind=="neck":
				f.notice("ノッポクビが仲間に！　近くの赤実を知らせます",5)
			else:
				f.notice("トゲムシが仲間になった！　近くの採掘に＋%d"%_strength(m),5)
		elif m.kind=="neck":
			f.notice("なつき ＋%d　食料があと%d個で仲間に" % [m.gain,_remaining_food(m)])
		else:
			f.notice("なつき ＋%d　あと%d　体力が低いほど効果大" % [m.gain,100-m.bond])
	return true

func _escort_name(m:Dictionary)->String:
	return "操作中の人" if m.escort==-1 else f.crew[m.escort].name

func assign(k:int,who:int)->bool:
	if k<0 or k>=all.size() or who < -1 or who>=f.crew.size() or f.returning:return false
	var m:Dictionary=all[k]
	if m.dead or not m.tamed or not f.visible_at(m.pos):return false
	m.escort=who
	m.waiting=false
	m.erase("stand")
	m.path.clear()
	m.path_at=-1.
	f.notice(m.name+"は"+_escort_name(m)+"についていきます")
	if OS.is_debug_build():print("ENCOUNTER escort ",k," who=",who," t=",snappedf(f.clock,.01))
	return true

func _friend(m:Dictionary,dt:float)->void:
	if m.state in ["react","dig"] and m.timer<m.duration:return
	var leader:Vector2=f.BASE if f.returning else f.crew[f.active if m.escort==-1 else m.escort].pos
	var dist:float=m.pos.distance_to(leader)
	var target:=Encounter.rally_point(self,m,leader)
	var pace:=150.
	var near_enough:=46.
	if m.kind=="neck":
		if dist>148.:m.catch_up=true
		elif dist<75.:m.catch_up=false
		pace=151. if m.get("catch_up",false) else 86.
		near_enough=62.
	# A reserved silhouette may just clear a crate. Finish the last step
	# (move_toward clamps it) instead of parking short inside that crate.
	if target!=leader:near_enough=.01
	if m.pos.distance_to(target)<near_enough and Encounter.clear(f,m.pos,target):
		if m.state!="friend":_change(m,"friend",1.)
		m.waiting=false
		m.path.clear()
		if m.kind=="neck" and not f.returning:Encounter.signal_fruit(self,m)
		return
	if target!=leader:
		m.waiting=false
		m.path.clear()
		if m.state!="roam":_change(m,"roam",1.)
		_travel(m,target,pace,dt)
		return
	if f.clock>m.path_at:
		var stop:Vector2=f.terrain.near(target,-1)
		m.path=f.terrain.route(m.pos,stop,-1)
		if stop!=target and stop.distance_squared_to(m.pos)<1.:m.path.clear()
		m.path_at=f.clock+(.45 if not m.path.is_empty() else 1.5)
		m.waiting=m.path.is_empty()
		if m.waiting and m.state!="friend":_change(m,"friend",1.)
	if m.path.is_empty():return
	if m.state!="roam":_change(m,"roam",1.)
	if not _travel(m,m.path[0],pace,dt):m.path.remove_at(0)

func _strength(m:Dictionary)->int:
	return 1+int(m.bonus>=Tame.TRAINING_POINTS)+int(m.seam)

func _helper(i:int)->int:
	var best:=-1
	for k in companions:
		var m:Dictionary=all[k]
		if m.kind!="bug" or m.dead:continue
		var p:Vector2=f.crew[i].pos
		if m.pos.distance_squared_to(p)>=116.*116. or not Encounter.clear(f,m.pos,p):continue
		if best<0 or _strength(m)>_strength(all[best]):
			best=k
	return best

func dig_bonus(i:int)->int:
	var k:=_helper(i)
	return _strength(all[k]) if k>=0 else 0

func assist(i:int,at:Vector2)->void:
	var k:=_helper(i)
	if k<0:return
	var m:Dictionary=all[k]
	_face(m,m.pos.direction_to(at))
	_change(m,"dig",.42)

func draw_ground(c:Node2D,rows:Array,actor_view:Rect2)->void:
	var area:Rect2=f.bounds()
	# A player's kill already drops normal inventory items. Keep the fall
	# short and visual only. Predator kills use their one lootable body.
	for row in falling:
		var body:Dictionary=all[row[0]]
		if not body.dead or not area.grow(86).has_point(body.pos) or not f.visible_at(body.pos):continue
		art.carcass(c,body,minf(.999,(f.clock-row[1])/.56))
	for mark in signs_near:
		if area.has_point(mark.pos) and f.visible_at(mark.pos) and not all[mark.id].tamed and not all[mark.id].dead:
			if mark.has("brood"):marks.draw(c,mark,1.,f.clock)
			else:art.traces(c,mark,1.,f.clock)
	for track in trail:
		if area.has_point(track.pos) and f.visible_at(track.pos):
			var duration:=TRACK_LIFE if track.gold else 8.
			var fade:float=1.-(f.clock-track.at)/duration
			if fade<=0.:continue
			if track.has("brood"):
				if Traces.current(track,all[track.id]):marks.draw(c,track,fade,f.clock)
			else:art.traces(c,track,fade,f.clock)
	# Visibility cannot change between shadows and bodies in this draw.
	# Keep the larger margin for attack telegraphs at the edge of the view.
	var ground_view:=area.grow(236)
	for k in awake:
		var m:Dictionary=all[k]
		if m.dead or not ground_view.has_point(m.pos) or not f.visible_at(m.pos):continue
		art.ground(c,m)
		if actor_view.has_point(m.pos):rows.append([m.pos.y,3,k])

func draw_one(c:Node2D,k:int)->void:
	var m:Dictionary=all[k]
	art.sprite(c,m,self)

func draw_carcass(c:Node2D,n:Dictionary,accent:bool)->void:
	if n.empty or n.cycle<1 or n.cycle>all.size():return
	var m:Dictionary=all[n.cycle-1]
	if not m.dead:return
	if accent:c.draw_arc(n.pos,18,0,TAU,18,Color("ffd971"),2.)
	var age:float=Ecology.REMAINS-(m.corpse_until-f.elapsed)
	art.carcass(c,m,clampf(age/.47,0.,1.))
