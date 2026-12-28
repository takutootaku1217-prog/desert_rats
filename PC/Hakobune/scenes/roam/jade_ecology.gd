extends RefCounted
## Wildlife transactions in the free-roam valley. Crew battles retain their
## previous owner. Wildlife never calls the field's crew-damage or loot UI.
const REMAINS := 95.
const SPECIES := {"bug":"砂掘りトゲムシ","boar":"コケイノシシ","hare":"ムギウサギ","goat":"イワヤギ",
	"neck":"ノッポクビ","glider":"ハネトカゲ"}
const HERBIVORES := ["hare","neck","boar"]
const ORCHARD := ["fruit","bower"]
const FOLIAGE := ["oak","fir","maple"]
const COATS := {"neck":Color(1.40,1.10,.53),"glider":Color(1.62,1.22,.56)}
const MARKS := {"neck":"琥珀紋","glider":"若葉紋"}
const EXTRA_HOMES := [
	Vector2(1176,4530), Vector2(3110,5040), Vector2(3856,5540),
	Vector2(4590,5244), Vector2(5312,1184), Vector2(9620,2352),
	Vector2(7432,6422), Vector2(11480,5740)]
var remains:Dictionary = {} # actor ID -> existing loose-site dictionary
var first_neck:=-1
var first_hunter:=-1
var call_after:=0.

func populate(w)->void:
	var stream:int=w.rng.state
	w.rng.seed=int(w.f.seed_value)^0xE631
	# Additional slots are appended *after* the last historic draw. A save's
	# tame, study, and track IDs must not shift when a bridge opens.
	first_neck=w._spawn("neck",w.f.terrain.near(Vector2(1610,5484),-1),-1,true)
	var giant:Dictionary=w.all[first_neck]
	giant.staged=true
	giant.hunger=.76
	giant.facing=6
	var browsing:int=w._spawn("neck",w.f.terrain.near(Vector2(2558,5822),-1))
	w.all[browsing].hunger=.82
	first_hunter=w._spawn("glider",w.f.terrain.near(Vector2(2620,6160),-1),-1,true)
	var hunter:Dictionary=w.all[first_hunter]
	hunter.hunger=.95
	hunter.staged=true
	hunter.facing=2
	hunter.left=false
	var hare:int=w._spawn("hare",w.f.terrain.near(Vector2(2712,6152),-1))
	w.all[hare].staged=true
	w.all[hare].duration=3.
	# Isolated hollows favour small packs of herbivores. Each clearing
	# has at most one new hunter, and a food source for it to follow.
	for center:Vector2 in EXTRA_HOMES:
		var p:Vector2=center+Vector2(w.rng.randi_range(-64,64),w.rng.randi_range(-72,72))
		var kind:="glider" if w.rng.randf()<.57 else "neck"
		var j:int=w._spawn(kind,w.f.terrain.near(p,-1))
		if kind=="glider":
			var rabbit:int=w._spawn("hare",w.f.terrain.near(p+Vector2(135,-22),-1))
			if w.rng.randf()<.45:w._spawn("hare",w.f.terrain.near(p+Vector2(141,48),-1),rabbit)
		elif w.rng.randf()<.33:w._spawn("neck",w.f.terrain.near(p+Vector2(80,26),-1),j)
	for k in range(first_neck,w.all.size()):_variant(w,w.all[k])
	w.rng.state=stream

func _variant(w,m:Dictionary)->void:
	# A replacement inherits its habitat, not the defeated animal's mood.
	# The generation changes only on real replenishment, never on loading.
	if not COATS.has(m.kind):return
	if m.generation>0:
		# A local roll excludes both the daily simulation stream and the
		# number of times the area was loaded. No bonus damage or HP.
		var salt:=int(w.f.seed_value)+int(m.id)*197+int(m.generation)*1009
		var pigment:=RandomNumberGenerator.new()
		pigment.seed=salt^0x3BA7
		m.rare=pigment.randf()<.074
		m.tint=Color(1.,.94+.02*(salt%4),.85+.03*(salt%5))
		if m.kind=="glider":m.temper=["慎重","飛び逃げ","執念深い"][salt%3]
		else:m.temper="物好き" if salt%2 else "温厚"
	if m.rare:m.tint=COATS[m.kind]
	m.name=("★ " if m.rare else "")+SPECIES[m.kind]
	m.trait=m.temper+"・"+(MARKS[m.kind] if m.rare else ("大柄" if m.size>1.06 else "身軽"))

func replace(w,m:Dictionary)->void:
	m.generation+=1
	m.escort=-1
	m.sated=0.
	m.corpse_until=0.
	m.chain=0
	m.crashed=false
	m.nosing=-1
	m.hunter=-1
	m.prey=-1
	m.target=-1
	m.hurt=0.
	m.react=0.
	m.cool=2.
	m.assess=0.
	m.ready=true
	m.far_at=w.f.elapsed
	m.lane=null
	_variant(w,m)

func snapshot(w)->Array:
	var out:=[]
	for m:Dictionary in w.all:
		if m.escort<0 and m.generation==0 and m.sated<=w.f.elapsed and m.corpse_until<=0.:continue
		var until:float=m.corpse_until if remains.has(m.id) and not remains[m.id].empty else 0.
		out.append([m.id,m.generation,m.escort,m.sated,until])
	return out

static func valid(wild:Dictionary,existing:Dictionary,sites:Array)->bool:
	# v1 saves without ecology may still have gone timers and ordinary meat.
	var stamp=wild.get("at",0)
	if typeof(stamp) not in [TYPE_FLOAT,TYPE_INT] or not is_finite(stamp) or stamp<0:return false
	var stream=wild.get("state",0)
	if not stream is int and not (stream is String and stream.is_valid_int()):return false
	for row in existing.values():
		if not SPECIES.has(row[1]) or row[8]<-1 or row[8]>1:return false
		if row[5]<0 or row[5]>100 or row[6]<0 or row[7]<0:return false
		if row[9]<0 or row[9]>1000 or row[10]<0 or row[11]<0 or row[11]>7:return false
		if row[12]<0 or row[12]>=12800 or row[13]<0 or row[13]>=7200:return false
	var gone=wild.get("gone",{})
	if not gone is Dictionary:return false
	for code in gone:
		if not code is String or not code.is_valid_int() or str(int(code))!=code:return false
		if not existing.has(int(code)) or existing[int(code)][4]!=0:return false
		if typeof(gone[code]) not in [TYPE_FLOAT,TYPE_INT] or not is_finite(gone[code]) or gone[code]<0:return false
	var records=wild.get("ecology",[])
	if not records is Array or records.size()>10000:return false
	var claimed:={}
	var corpses:={}
	for row in records:
		if not row is Array or row.size()!=5:return false
		for j in [0,1,2]:
			if not row[j] is int:return false
		if not existing.has(row[0]) or claimed.has(row[0]):return false
		if row[1]<0 or row[1]>10000000 or row[2]<-1 or row[2]>1:return false
		claimed[row[0]]=true
		for j in [3,4]:
			if typeof(row[j]) not in [TYPE_FLOAT,TYPE_INT] or not is_finite(row[j]) or row[j]<0:return false
		if row[2]>=0 and (not existing.has(row[0]) or not existing[row[0]][3]):return false
		if row[4]>0:
			var actor:Array=existing.get(row[0],[])
			if actor.is_empty() or actor[1]!="hare" or actor[4]!=0:return false
			corpses[row[0]]=true
	for s in sites:
		if s[2]!="meat" or s[9]==0:continue
		var key:int=s[9]-1
		if not corpses.has(key) or s[3]!=1 or s[5]!=1:return false
		if existing[key][12]!=s[0] or existing[key][13]!=s[1]:return false
		corpses.erase(key)
	return corpses.is_empty()

func restore(w,data:Dictionary)->void:
	for row in data.get("ecology",[]):
		if row[0]<0 or row[0]>=w.all.size():continue
		var m:Dictionary=w.all[row[0]]
		m.generation=row[1]
		m.escort=row[2] if m.tamed else -1
		m.sated=float(row[3])
		m.corpse_until=float(row[4])
		_variant(w,m)
	for m:Dictionary in w.all:
		m.far_at=w.f.elapsed
		# Old v1 saves may predate the timer map. Do not create an immortal
		# empty slot. A dead animal still waits a full cycle, out of sight.
		if m.dead and not w.gone.has(str(m.id)):
			w.gone[str(m.id)]=w.f.elapsed+(420. if m.rare else 210.)
	if not "nodes" in w.f:return
	for n:Dictionary in w.f.nodes.all:
		if n.art!="meat" or n.cycle<=0 or n.empty:continue
		var k:int=n.cycle-1
		if k>=w.all.size() or not w.all[k].dead or remains.has(k):
			_expire(n)
			continue
		w.all[k].pos=n.pos
		_index(k,n)
	sweep(w)

func _index(k:int,n:Dictionary)->void:
	n.name="ウサギの肉"
	remains[k]=n

func _expire(n:Dictionary)->void:
	n.empty=true
	n.hp=0
	n.seen_empty=true
	n.seen_amount=0

func _leave_remains(w,m:Dictionary)->void:
	if remains.has(m.id) or not "nodes" in w.f:return
	# Exactly one source of truth: the field's loose node. The array of
	# loose nodes compacts on save, so the animal ID goes in the otherwise
	# unused regeneration-cycle column rather than storing a node index.
	var p:Vector2=m.pos.round()
	if not w.f.terrain.walkable(p,-1):p=m.pos.floor()
	m.pos=p
	var n:Dictionary=w.f.nodes._add(p,"meat",1,0)
	n.cycle=m.id+1
	m.corpse_until=w.f.elapsed+REMAINS
	if w.f.visible_at(p):
		n.known=true
		n.seen_amount=1
		w.f.nodes.found+=1
		if not w.f.returning:w.f.notice("野生の狩り　残った肉は右クリックで拾える",3.0)
	_index(m.id,n)
	if OS.is_debug_build():print("WILD remains id=",m.id," pos=",p," until=",m.corpse_until)

func sweep(w)->void:
	for k in remains.keys():
		var n:Dictionary=remains[k]
		var m:Dictionary=w.all[k]
		if n.empty or w.f.elapsed>=m.corpse_until or not m.dead:
			_expire(n)
			m.corpse_until=0.
			remains.erase(k)

func distant(w,m:Dictionary)->void:
	# Free roaming far from the two actors runs on a coarse clock. A hunt
	# already underway keeps its fine simulation until both animals disengage.
	var dt:float=w.f.elapsed-m.far_at
	m.far_at=w.f.elapsed
	m.cool=maxf(0.,m.cool-dt)
	m.react=0.
	m.hurt=0.
	m.hunger=minf(1.,m.hunger+dt*.005)
	var day:=floori(w.f.elapsed/12.)+int(m.id)*13
	var angle:=float(day)*2.399963
	var dest:Vector2=m.home+Vector2.from_angle(angle)*float(26+day%38)
	var p:Vector2=m.pos.move_toward(dest,62.)
	if clear(w.f,m.pos,p):m.pos=p
	m.print_at=m.pos
	if m.hunger>.66 and m.kind in HERBIVORES:
		m.hunger-=.32
		w._change(m,"graze",1.7)
	else:w._change(m,"sense" if day%3 else "rest",1.2)

func clear(f,a:Vector2,b:Vector2)->bool:
	return f.terrain.same_area(a,b) and f.terrain.walkable(a,-1) and f.terrain.walkable(b,-1) and f.terrain._clear(a,b,0)

func approaches(w,m:Dictionary,i:int,d:float)->bool:
	if m.kind=="neck":
		# A gentle individual can approach and sniff but leaves the crew
		# alone. A curious one occasionally nudges, with no contact damage.
		return m.temper=="物好き" and d<=109. and m.bond==0 and m.home.distance_to(m.pos)<194.
	if d>168. or m.hp<m.max_hp*.33:return false
	if m.home.distance_to(w.f.crew[i].pos)>264.:return false
	if w.f.elapsed<m.sated and d>62.:return false
	if m.temper=="慎重":
		for mate in w.f.crew:
			if mate!=w.f.crew[i] and mate.hp>0 and mate.pos.distance_to(w.f.crew[i].pos)<156.:return false
		if m.hunger<.35 and d>83.:return false
	# Never chain a group ambush onto an already telegraphed crew attack.
	for k in w.awake:
		var other:Dictionary=w.all[k]
		if other.id==m.id or other.dead or other.tamed:continue
		if other.target==i or (other.state=="alert" and other.get("watch",-1)==i):return false
	return true

func _bank_open(w,m:Dictionary,bank:Vector2)->bool:
	# The approach itself reserves a place. Flight, interruption or
	# departure releases it without a second list of owners to maintain.
	for k in w.awake:
		if k==m.id:continue
		var other:Dictionary=w.all[k]
		if other.dead or other.tamed or (other.state!="bank" and other.state!="drink"):continue
		var spot:Vector2=other.dest if other.state=="bank" else other.pos
		var gap:=48. if m.kind=="neck" or other.kind=="neck" else 29.
		if bank.distance_squared_to(spot)<gap*gap:return false
	return true

func _shore(w,m:Dictionary)->bool:
	# Follow the actual bank rather than drinking on dry grass anywhere
	# in a "river" biome. Check only on idle transitions, never per frame.
	if m.kind not in HERBIVORES and m.kind!="goat":return false
	var land=w.f.terrain
	if w.f.elapsed<m.get("water_at",0.) or land.zone(m.pos) not in ["lake","river","marsh","falls"]:return false
	m.water_at=w.f.elapsed+18.
	var origin:Vector2i=land._cell(m.pos)
	for distance:int in range(1,6):
		for j in 4:
			var axis:Vector2i=[Vector2i.RIGHT,Vector2i.DOWN,Vector2i.LEFT,Vector2i.UP][(j+m.id)%4]
			var cell:Vector2i=origin+axis*distance
			if not Rect2i(Vector2i.ZERO,land.GRID).has_point(cell):continue
			if land.floor_map[land._id(cell)] not in [land.WATER,land.WADE]:continue
			var dry:Vector2i=cell-axis
			if land.floor_map[land._id(dry)] in [land.WATER,land.WADE,land.FOOT,land.BRIDGE]:continue
			var bank:Vector2=(Vector2(dry)+Vector2(.5,.5))*land.STEP
			if m.home.distance_to(bank)>215. or not clear(w.f,m.pos,bank):continue
			if not _bank_open(w,m,bank):
				# Only search along the bank when the usual spot is busy.
				# Keep the drinking direction perpendicular to a real wet cell.
				var along:=Vector2i(-axis.y,axis.x)
				bank=Vector2.INF
				for step:int in [1,-1,2,-2]:
					var pool:Vector2i=cell+along*step
					if not Rect2i(Vector2i.ZERO,land.GRID).has_point(pool):continue
					if land.floor_map[land._id(pool)] not in [land.WATER,land.WADE]:continue
					var side:Vector2=(Vector2(pool-axis)+Vector2(.5,.5))*land.STEP
					if m.home.distance_to(side)>215. or not land.harvest_ground(side):continue
					if not clear(w.f,m.pos,side) or not _bank_open(w,m,side):continue
					cell=pool
					bank=side
					break
				if bank==Vector2.INF:continue
			m.pool=cell
			w._leg(m,"bank",bank,7.)
			return true
	return false

# Reserve room for noses and feet when the hunter sleeps beside its kill.
# Only sample alternatives on a new scent, not during every travel step.
func _meal_edge(w,m:Dictionary,food:Vector2)->Vector2:
	var axis:Vector2=m.pos.direction_to(food)
	if axis==Vector2.ZERO:axis=Vector2.DOWN
	for step in [0,1,-1,2,-2,3,-3,4,-4,5,-5]:
		var approach:=axis.rotated(step*PI/8.)
		var gap:=24.
		if m.kind=="boar":
			# More space for a side view, less for a snout pointing south.
			var vertical:=43. if approach.y<0. else 26.
			var lateral:=39. if approach.y>.40 else 43.
			gap=roundf(Vector2(approach.x*lateral,approach.y*vertical).length()*m.size)
		# A hunter already on the remains need not back out before
		# eating. Only take an extra step if its side is now occupied.
		var spot:Vector2=food.move_toward(m.pos,gap) if step==0 else food-approach*gap
		if not clear(w.f,m.pos,spot) or not clear(w.f,spot,food):
			# Don't reach around a blocked bank or a different district.
			if step==0:return Vector2.INF
			continue
		if _meal_open(w,m,spot):return spot
	return Vector2.INF

func _meal_open(w,m:Dictionary,spot:Vector2)->bool:
	for k in w.awake:
		if k==m.id:continue
		var other:Dictionary=w.all[k]
		if other.dead or other.tamed or other.state not in ["scavenge","eat","rest"]:continue
		var occupied:Vector2=other.dest if other.state=="scavenge" else other.pos
		var room:=maxf(40.,21.*(other.size+m.size))
		if spot.distance_squared_to(occupied)<room*room:return false
		if other.state!="scavenge" and m.pos.distance_squared_to(occupied)>400.:
			var nearest:=Geometry2D.get_closest_point_to_segment(occupied,m.pos,spot)
			if nearest.distance_squared_to(occupied)<256.:return false
	return true

func forage(w,m:Dictionary)->bool:
	if m.kind=="glider" or m.kind=="boar":
		for k in remains:
			var n:Dictionary=remains[k]
			if n.empty or m.hunger<.28 or m.sated>w.f.elapsed or m.pos.distance_to(n.pos)>215.:continue
			var spot:=_meal_edge(w,m,n.pos)
			if spot==Vector2.INF:continue
			m.nosing=k
			w._leg(m,"scavenge",spot,5.)
			return true
	if m.kind=="glider":
		# The carnivore cannot fill its stomach by grazing.
		if m.hunger<.27:w._change(m,"rest",w.rng.randf_range(2.6,5.))
		else:
			var dest:Vector2=m.home+Vector2.from_angle(w.rng.randf()*TAU)*w.rng.randf_range(43,162)
			if clear(w.f,m.pos,dest):w._leg(m,"roam",dest,3.5)
			else:w._change(m,"sense",1.7)
		return true
	if "nodes" in w.f and _shore(w,m):return true
	if m.kind not in HERBIVORES or m.hunger<.35 or not "nodes" in w.f:return false
	# Choose an actual ripe plant in the current patch. Browsing the
	# surrounding leaves never consumes a harvest promised to the crew.
	var best:float=214.
	var choice:=-1
	var approach:=Vector2.ZERO
	for k in w.f.nodes.nearby(Rect2(m.pos-Vector2(218,218),Vector2(436,436))):
		var n:Dictionary=w.f.nodes.all[k]
		if n.empty or n.loose or n.pos.distance_to(m.home)>229.:continue
		if n.art not in (FOLIAGE if m.kind=="neck" else ORCHARD):continue
		var dist:float=m.pos.distance_to(n.pos)
		if dist>best:continue
		var spot:Vector2=n.pos.move_toward(m.pos,39. if m.kind=="neck" else 17.)
		if not clear(w.f,m.pos,spot):continue
		approach=spot
		best=dist
		choice=k
	if choice<0:return false
	m.nosing=choice
	w._leg(m,"browse",approach,9.)
	return true

func follow_scent(w,m:Dictionary,dt:float)->void:
	if m.state=="bank":
		var land=w.f.terrain
		if w._travel(m,m.dest,m.speed*.61,dt):return
		if m.pos.distance_to(m.dest)>3. or land.floor_map[land._id(m.pool)] not in [land.WATER,land.WADE]:
			w._change(m,"sense",1.4)
			return
		w._face(m,Vector2(m.pool-land._cell(m.dest)))
		w._change(m,"drink",2.6)
		m.water_at=w.f.elapsed+38.
		return
	var scavenger:bool=m.state=="scavenge"
	var n:Dictionary=remains.get(m.nosing,{}) if scavenger else w.f.nodes.all[m.nosing]
	if n.is_empty() or n.empty:
		w._change(m,"sense",1.3)
		return
	if w._travel(m,m.dest,m.speed*(.74 if scavenger else .61),dt):return
	if m.pos.distance_to(m.dest)>3.:
		w._change(m,"sense",1.5)
		return
	w._face(m,m.pos.direction_to(n.pos))
	if scavenger:
		# Feeding on scraps is visual. Only the one loose node is lootable.
		m.hunger=maxf(0.,m.hunger-.49)
		m.sated=w.f.elapsed+19.
		m.contact_frame=-1 # Scavenging is not a second bite.
		w._change(m,"eat",2.3)
	else:
		m.hunger=maxf(0.,m.hunger-.43)
		n.browsed_until=w.f.clock+4.
		w._change(m,"sniff" if m.kind=="neck" else "graze",2.6)

func release(w,m:Dictionary)->void:
	if m.prey>=0 and w.all[m.prey].hunter==m.id:w.all[m.prey].hunter=-1
	m.prey=-1

func _abort(w,m:Dictionary)->void:
	if m.kind=="glider":
		# Let a quarry that reached cover stay safe for a while. This
		# hunter can still switch to another animal or return to its range.
		m.lost_id=m.prey
		m.lost_until=w.f.elapsed+(8. if m.temper=="執念深い" else 16.)
	elif m.kind=="bug":
		# Short sprints cost the digger more than the glider. It can
		# still forage, defend itself or spot a different rabbit.
		m.lost_id=m.prey
		m.lost_until=w.f.elapsed+21.
	release(w,m)
	m.cool=5.2
	w._change(m,"sense",1.25)

func _target(w,m:Dictionary)->int:
	# Prefer a wounded, isolated animal. A rabbit and its herd can
	# attract *one* pursuer; nearby hares may warn one another.
	var best:=INF
	var target:=-1
	var reach:=196. if m.kind=="glider" else 146.
	for k in w.awake:
		var prey:Dictionary=w.all[k]
		if prey.kind!="hare" or prey.dead or prey.tamed or prey.hunter>=0 or prey.bond>0:continue
		if k==m.get("lost_id",-1) and m.get("lost_until",0.)>w.f.elapsed:continue
		var d:float=m.pos.distance_to(prey.pos)
		if d>reach or not w.f.terrain.same_area(m.pos,prey.pos) or not w.f.terrain.melee_clear(m.pos,prey.pos):continue
		var rank:float=d+62.*prey.hp/prey.max_hp
		if prey.leader>=0 and not w.all[prey.leader].dead and w.all[prey.leader].pos.distance_to(prey.pos)<108.:rank+=36.
		if rank<best:
			best=rank
			target=k
	return target

func hunt(w,m:Dictionary,dt:float)->bool:
	if m.state=="eat" and m.timer<m.duration:return true
	if m.prey<0:
		if m.hunger<.70 or m.cool>0 or m.sated>w.f.elapsed or m.state in ["home","flee","alert","scavenge"]:return false
		if w.f.clock<m.assess:return false
		m.assess=w.f.clock+.33+.05*(m.id%5)
		var choice:=_target(w,m)
		if choice<0:return false
		m.prey=choice
		w.all[choice].hunter=m.id
		m.until=w.f.clock+(7.5 if m.kind=="glider" else 4.35)
		m.cool=4.
		w._face(m,m.pos.direction_to(w.all[choice].pos))
		if m.kind=="glider":
			w._change(m,"prowl",1.76+.05*(m.id%6))
			if not w.f.returning and w.f.clock>=call_after and w.f.visible_at(m.pos):
				w.f.notice("ハネトカゲが狩りを始めた　離れて見守ろう",2.2)
				call_after=w.f.clock+26.
		else:w._change(m,"sense",.85)
		return true
	var prey:Dictionary=w.all[m.prey]
	var reach:=(368. if prey.hp<prey.max_hp else 316.) if m.kind=="glider" else 198.
	if prey.dead or prey.tamed or m.home.distance_to(m.pos)>reach or w.f.clock>m.until:
		_abort(w,m)
		return true
	# Losing the trail before takeoff gives the prey a chance to escape.
	# A committed attacker still follows its original short landing arc.
	if m.state!="pounce" and not w.f.terrain.melee_clear(m.pos,prey.pos):
		_abort(w,m)
		return true
	if m.state in ["sense","prowl"]:
		if m.timer>=m.duration:
			w._change(m,"hunt",3.5)
			if OS.is_debug_build():print("ROAM hunt ",m.id," -> ",prey.id," t=",snappedf(w.f.clock,.01))
		elif m.state=="prowl" and m.pos.distance_to(prey.pos)>71.:
			w._travel(m,prey.pos,m.speed*.17,dt)
		return true
	if m.state=="circle":
		w._face(m,m.pos.direction_to(prey.pos))
		if m.timer>=m.duration:w._change(m,"hunt",1.8)
		return true
	if m.state=="pounce":
		_bite(w,m,prey,dt)
		return true
	var d:float=m.pos.distance_to(prey.pos)
	if d<74. and prey.state not in ["flee","startle"]:
		w._alarm(prey,m.pos)
		w._flee(prey,m.pos)
	var takeoff:=25.
	if m.kind=="glider":
		takeoff=40. if prey.hp<prey.max_hp else 36.
	if d<=takeoff and clear(w.f,m.pos,prey.pos):
		w._face(m,m.pos.direction_to(prey.pos))
		var lead:=Vector2.ZERO
		if prey.state=="flee":lead=prey.pos.direction_to(prey.dest)*21.
		m.dest=prey.pos+lead
		m.landed=false
		m.contact_frame=-1
		w._change(m,"pounce",.38 if m.kind=="glider" else .45)
	elif not w._travel(m,prey.pos,m.speed*(1.67 if m.kind=="glider" else 1.7),dt):
		_abort(w,m)
	return true

func _bite(w,m:Dictionary,prey:Dictionary,dt:float)->void:
	var impact:float=m.duration*.50
	# Keep the landing point fixed. A fleeing animal turning behind
	# cover can dodge. Damage and flinch happen only at contact.
	if m.timer-dt<impact:
		var step:float=minf(dt,impact-(m.timer-dt))
		var speed:=244. if m.kind=="glider" else 160.
		# Land with the jaw at the near edge of a running animal. The
		# take-off vector stays locked. Never brake to follow a reversal
		# or a sidestep, or reach through cover to correct a missed jump.
		if m.kind=="glider":
			const FOOT_GAP:=24.
			var forward:Vector2=m.pos.direction_to(m.dest)
			var offset:Vector2=prey.pos-m.pos
			var lateral:=absf(forward.cross(offset))
			var ahead:=forward.dot(offset)
			if ahead>0. and lateral<FOOT_GAP and (prey.state!="flee" or forward.dot(prey.pos.direction_to(prey.dest))>.3):
				var clearance:=sqrt(FOOT_GAP*FOOT_GAP-lateral*lateral)
				step=minf(step,maxf(0.,ahead-clearance)/speed)
		if step>0. and w.f.terrain.melee_clear(m.pos,m.pos.move_toward(m.dest,speed*step)):
			w._travel(m,m.dest,speed,step)
	if m.timer>=impact and m.timer-dt<impact:
		if m.pos.distance_to(prey.pos)<=27. and w.f.terrain.same_area(m.pos,prey.pos) and w.f.terrain.melee_clear(m.pos,prey.pos):
			var bite:=roundi((14. if m.kind=="glider" else 12.)*m.power)
			prey.damage=mini(int(prey.hp),bite)
			prey.hp=maxf(0.,prey.hp-prey.damage)
			prey.hurt=.22
			if "cues" in w.f and w.f.cues:
				w.f.cues.quarry_strike(m.pos,prey.pos,m.kind=="glider")
			if OS.is_debug_build():print("WILD bite ",m.id," -> ",prey.id," loss=",prey.damage," hp=",prey.hp," t=",snappedf(w.f.clock,.01))
			if prey.hp<=0:
				w._lost(prey,false)
				_leave_remains(w,prey)
				release(w,m)
				m.hunger=0.
				m.sated=w.f.elapsed+34.
				m.cool=4.
				w._change(m,"eat",2.65)
				w.Encounter._mark_contact(m)
			else:
				m.landed=true
				# A surviving hare recoils on this tick too. The attacker
				# stays in pounce, so record the tick within its clip.
				if m.kind=="glider":
					m.contact_at=m.timer
					w.Encounter._mark_contact(m)
				w._leg(prey,"startle",m.pos,.41 if m.kind=="glider" else .28)
				prey.cool=1.6
	if m.state=="pounce" and m.timer>=m.duration:
		# Land and turn before the next leap. This gives prey a second
		# chance to bolt behind cover and the observer time to react.
		if m.kind=="glider" and m.landed:
			var pause:=.60 if m.temper=="慎重" else (.45 if m.temper=="執念深い" else .50)
			w._change(m,"circle",pause)
		else:w._change(m,"hunt",1.6)
