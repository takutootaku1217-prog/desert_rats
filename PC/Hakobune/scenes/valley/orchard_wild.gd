extends RefCounted
## Local wildlife is independent of the warehouse. A picked lure occupies its
## own one-item pouch until fed or eaten. Picking already records the regrowth
## time, so leaving mid-decision never respawns the same fruit.
const SHEET := preload("art/orchard_fauna.png")
const Motion := preload("orchard_motion.gd")
const SCALE := Vector2(2560.0/1672.0,1440.0/941.0)
const SPECIES := ["葉尾リス","月光蝶鹿","若葉カワウソ","白い若葉カワウソ"]
const FOOD := ["黄金の実","月灯草の蜜","水蓮の芽"]
const LURE := ["amber","nectar","lily"]
const REWARD := ["果樹庭でいつも足が速くなる","胞子の影響が半分になる","浅瀬で加速・増水中も蔓を採れる","森床の奥で足が速くなる"]
const OFFER_EFFECT := ["果樹庭で足が速くなる","胞子の影響が半分","増水時も蔓を採れる","森の奥で加速"]
const RESIDENTS := {
	# sprite row, home in scenery coordinates, size, range, initial direction
	6:[[0,648,627,.86,39,-1],[0,727,629,.97,36,1],[0,324,319,.87,39,-1],
		[0,867,207,.91,57,1],[0,815,375,1.00,46,-1],[0,934,372,.88,40,1],[0,1314,591,1.01,81,1]],
	7:[[1,1167,286,.81,53,-1],[1,1293,226,1.00,70,1],[1,1451,315,1.13,86,1]],
	8:[[2,258,355,1.08,54,-1],[2,315,354,.64,41,1],[2,369,427,1.03,62,1],
		[2,304,440,.71,40,-1],[2,1210,656,.92,46,1],[2,602,577,.95,33,-1],
		[3,815,580,1.03,114,1],[3,1220,565,.95,97,1],[4,1100,572,.95,88,-1]]
}
const PLANTS := {
	6:[Vector2(684,631)],
	7:[Vector2(565,719),Vector2(914,764),Vector2(1290,690),Vector2(1105,265),Vector2(1503,212)],
	8:[Vector2(672,612),Vector2(962,596),Vector2(1328,559),Vector2(1394,676)]
}
const TOUCH := 100.0
# E lets a nearby observer turn and approach a passing white otter.
# Taking a gift still requires an explicit T and normal touch distance.
const WATCH_SWIM := 170.0
const SIGHT := 500.0
const HAZE := 16.0
const CYCLE := 27.0
const TIDE := 24.0
const TIDES := 7
const COLORS := [Color("ffcc43"),Color("5ffbff"),Color("ff96b2")]
# Short, asymmetric circuits around the same fallen fruit. Every segment
# stays outside the clickable fruit, even while passing its far/near side.
const SEATS := [
	[Vector2(-63,-30),Vector2(-67,-5),Vector2(-62,27),Vector2(0,75),Vector2(-62,27),Vector2(-63,2)],
	[Vector2(66,2),Vector2(62,27),Vector2(65,1),Vector2(62,-31),Vector2(0,-75),Vector2(62,-31)]
]
# The wader's home is the start of this crossing even when entering
# during a surge. The direct line stays clear of the lily's stem.
const INLET := Vector2(739,573)*SCALE
var fauna:Dictionary
var animals:Array[Dictionary]=[]
var plants:Array[Dictionary]=[]
var focus:Dictionary={}
# Like the pointer, a choice belongs to this visit. Only an actual friendship
# is saved. Keep an expired choice as a guard against passing the bait on.
var observed:Dictionary={}
var choice_until:=-1.0
var pointed:=Vector2.INF
var affect_until:=0.0
var burst_pos:=Vector2.ZERO
var burst_color:=Color.WHITE
var bloom_at:=-10.0
var crossed:=false
var white_live:=false

# A round of seven tides contains one visit. Salt is generated in the orchard,
# not at the spring gate. Neither area changes nor loading consumes randomness.
static func white_window(seconds:float,salt:int)->bool:
	var tide:=floori(seconds/TIDE)
	var round_id:=floori(seconds/(TIDE*TIDES))
	var visit:=hash(Vector2i(salt,round_id))%TIDES
	return tide%TIDES==visit

static func valid(data:Dictionary)->bool:
	if not data.has("fauna"):return true
	if not data.fauna is Dictionary:return false
	var m:Dictionary=data.fauna
	if m.size()!=(10 if m.has("tracks") else 9):return false
	if not m.get("tracks",0) is int or m.get("tracks",0)<0 or m.get("tracks",0)>=1<<26:return false
	for k in LURE:
		if not m.get(k) is bool:return false
	for k in ["tide","boost"]:
		if not m.get(k) is float or not is_finite(m[k]) or m[k]<0.0 or m[k]>1e10:return false
	if not m.get("salt") is int or m.salt<0 or m.salt>2147483647:return false
	if not m.get("seen") is int or m.seen<0 or m.seen>15:return false
	if not m.get("friends") is Array or m.friends.size()!=4:return false
	for s in 4:
		var i=m.friends[s]
		if not i is int or i< -1 or i>=[7,3,8,9][s]:return false
		if i>=0 and ((s==3 and i!=8) or not (m.seen & (1<<s))):return false
	if not m.get("picked") is Dictionary or m.picked.size()>10:return false
	for k in m.picked:
		if not k is int or k not in [60,70,71,72,73,74,80,81,82,83]:return false
		var deadline=m.picked[k]
		if not deadline is float or not is_finite(deadline) or deadline<0.0 or deadline>1e10:return false
	return true

func enter(o)->void:
	if not o.memory.has("fauna"):
		o.memory["fauna"]={"tide":0.0,"salt":randi()&0x7fffffff,"boost":0.0,"seen":0,
			"friends":[-1,-1,-1,-1],"amber":false,"nectar":false,"lily":false,"picked":{}}
	fauna=o.memory.fauna
	if not fauna.has("tracks"):fauna["tracks"]=0
	if fauna.seen&1:_squirrel(o)
	plants.clear()
	animals.clear()
	focus={}
	observed={}
	choice_until=-1.0
	pointed=Vector2.INF
	crossed=false
	bloom_at=-10.0
	white_live=white_window(fauna.tide,fauna.salt)
	for p in PLANTS[o.area]:
		plants.append({"id":o.area*10+plants.size(),"pos":p*SCALE,"herb":true})
	for a in RESIDENTS[o.area]:
		var base:=Vector2(a[1],a[2])*SCALE
		var species:=int(a[0]) if a[0]<3 else int(a[0])-1
		animals.append({"id":animals.size(),"row":a[0],"s":species,"pos":base,"home":base,
			"size":a[3]*1.57,"radius":a[4],"face":a[5],"hold":-1.0,"moving":false,
			"herb":false,"heart":-1.0,"frame":0})
	for a in animals:
		Motion.prepare(a)
		if a.s==1:
			a.heard=-1
			a.bound=Vector2.INF
			a.settle=-1.
		if a.row==2:
			a.shelter=-1.
			a.splash=-1.
		a.shy=true
		_discover(o,a)

func _squirrel(o)->void:
	# The old rule still requires a real food deposit and work in another land.
	if o.field.hollow.seen_at<0:o.field.hollow.seen_at=o.field.clock

func _tame(a:Dictionary)->bool:
	return fauna.friends[a.s]==a.id

func _active(a:Dictionary)->bool:
	return not a.get("missing",false) and (a.row!=4 or white_live)

# A wide view can revisit known residents, never scout a new one across
# the map. The rare visitor always needs fresh line-of-sight proximity.
func _track(o,a:Dictionary)->int:
	return 1<<((o.area-6)*9+a.id)

func _discover(o,a:Dictionary)->void:
	if a.row!=4 and a.pos.distance_squared_to(o.actor)<=SIGHT*SIGHT:
		fauna.tracks|=_track(o,a)

func _visible(o,a:Dictionary)->bool:
	if not _active(a):return false
	if _near(o,a):return true
	return o.zoom==0 and a.row!=4 and (fauna.tracks&_track(o,a))!=0

func _near(o,a:Dictionary)->bool:
	return a.pos.distance_squared_to(o.actor)<=SIGHT*SIGHT

func track_hint(o,p:Vector2)->String:
	if o.zoom!=0:return ""
	for a in animals:
		if a.row==4 or not (fauna.tracks&_track(o,a)) or _near(o,a):continue
		if p.distance_to(a.home)<47:
			return ["葉尾リスが木の実をかじった跡","月光蝶鹿が草を食べに来る場所","若葉カワウソの泳ぎ場"][a.s]+"　近づいて探そう"
	return ""

func _ready(o,a:Dictionary)->bool:
	return o.clock>=fauna.picked.get(a.id,0.0)

func _cycle(o)->float:
	return fmod(o.clock,CYCLE)

func _mist(o)->bool:
	return o.area==7 and _cycle(o)<HAZE and o.ground.spores(o.actor)

func speed(o)->float:
	var rate:=1.38 if o.clock<fauna.boost else 1.0
	if fauna.friends[3]>=0:rate*=1.12
	if o.area==6 and fauna.friends[0]>=0:rate*=1.18
	if not o.field.veil and _mist(o):rate*=.75 if fauna.friends[1]>=0 else .50
	if o.area==8 and o.ground.wet(o.actor):rate*=1.12 if fauna.friends[2]>=0 else .59
	return rate

func advance(o,dt:float)->void:
	if o.area==8:
		fauna.tide+=dt
		var present:=white_window(fauna.tide,fauna.salt)
		if present and not white_live and animals[-1].pos.distance_to(o.actor)<SIGHT:
			o.notice("近くに白い波紋が立った…",3)
		white_live=present
	elif o.area==7:
		var exposed:bool=_mist(o) and not o.field.veil
		if exposed:
			if not crossed and not o.going_home and not o.spur:
				o.notice("胞子が濃い！　左上の「低地を出る」で草地へ",2.5)
			var worker=o.field.crew_member(o.job)
			if worker.hp>31.0:
				worker.hp=maxf(31.0,worker.hp-dt*(1.9 if fauna.friends[1]>=0 else 3.8))
		crossed=exposed
	# Walking away from an inspection should not leave the animal frozen
	# in place for the full route timeout. A completed choice has its own hold.
	if not focus.is_empty() and (o.clock>affect_until or o.inspect!=pointed):
		if not focus.herb and focus.hold==affect_until:focus.hold=-1.
		focus={}
	for a in animals:
		if _active(a):
			if not a.get("guided",false):
				var old:Vector2=a.pos
				_move(o,a,dt)
				Motion.sample(o,a,a.pos-old,dt,o.clock<a.listen_until)
			_discover(o,a)

# A deer's single bound is exactly one full run cycle in projected space.
# Pick a clear landing up front; if another animal cuts in, stop short. No
# teleporting through a stone or hopping in place against the meadow edge.
func _landing(o,a:Dictionary,away:Vector2)->Vector2:
	if away.is_zero_approx():away=Vector2.RIGHT
	for angle in [0.,.58,-.58,1.17,-1.17]:
		var line:=away.rotated(angle)
		var stride:Vector2=line*(Motion.SPRINT[a.s]*a.size/Vector2(line.x,line.y/.565).length())
		var clear:=true
		for i in range(1,13):
			var p:Vector2=a.pos+stride*(i/12.)
			if not o.ground.open(7,p) or not _clearance(o,a,a.pos,p):
				clear=false
				break
		if clear:return a.pos+stride
	return Vector2.INF

func _meadow(o,a:Dictionary,goal:Vector2,friendly:bool)->Vector2:
	a.fleeing=false
	var distance:float=o.actor.distance_to(a.pos)
	if distance>146. and o.actor.distance_to(a.home)>160.:a.shy=true
	if a.hold>=o.clock:
		a.bound=Vector2.INF
		a.listen_until=-1.
		a.shy=false
		return a.pos
	if o.clock<a.settle or o.clock<a.listen_until:return a.pos
	if a.bound.is_finite():
		a.fleeing=true
		return a.bound
	var round_id:=floori(o.clock/CYCLE)
	var gust:bool=a.heard!=round_id and _cycle(o)>=CYCLE-4.+.2*a.id and _cycle(o)<CYCLE-1.4
	var startled:bool=a.shy and not friendly and distance<85.
	if not gust and not startled:return goal
	if gust:a.heard=round_id
	if startled:a.shy=false
	# The forest breeze ripples from the low path to the hilltop even with
	# a mask equipped. A closer, unexpected visitor takes precedence.
	var away:=Vector2(1. if a.pos.x<a.home.x else -1.,-.23)
	if startled:away=o.actor.direction_to(a.pos)
	a.gaze=o.actor if startled else a.pos+away*90.
	a.listen_until=o.clock+.62
	a.bound=_landing(o,a,away)
	return a.pos

func _bank(o,a:Dictionary,goal:Vector2,friendly:bool)->Vector2:
	# This one wader listens just before the stepping stones disappear.
	# A stranger can also surprise it once, but standing still never drives
	# an endless loop. Observation and an existing bond override flight.
	a.fleeing=false
	var distance:float=o.actor.distance_to(a.pos)
	if distance>140. and o.actor.distance_to(a.home)>140.:a.shy=true
	if friendly or a.hold>=o.clock:
		a.shy=false
		a.shelter=-1.
		a.listen_until=-1.
		return goal
	var phase:=fmod(fauna.tide,TIDE)
	if not a.afloat and o.clock>=a.shake_until:
		if a.shy and distance<86. and phase<11.85 and o.clock>=a.shelter:
			a.shy=false
			a.listen_until=o.clock+.60
			a.shelter=o.clock+5.1
			a.gaze=o.actor
		if phase>=11.85 and phase<12.60 and o.clock>=a.shelter:
			a.listen_until=o.clock+(12.60-phase)
			a.gaze=INLET
		if o.clock<a.listen_until:return a.pos
	if phase>=12.60 or o.clock<a.shelter:
		a.fleeing=not a.afloat
		return INLET
	return a.home

# Roam a short distance, pause, graze, turn back. Different stride and rest
# times even within a litter. A befriended animal greets you in its habitat.
func _move(o,a:Dictionary,dt:float)->void:
	var swimming:bool=a.row>=3
	var t:float=o.clock*(.69+.078*((a.id*3+1)%5))+a.id*4.1
	var range_x:float=a.radius
	var dx:float=sin(t*(.69 if swimming else .8))
	var dy:float=sin(t*.94)*range_x*.27
	var goal:Vector2=a.home+Vector2(dx*range_x,dy)
	var friendly:=_tame(a)
	if friendly and a.home.distance_to(o.actor)<220:
		goal=o.actor+Vector2(61 if a.home.x>o.actor.x else -61,-8)
	# Residents look for food near home. Leave some space around the stem
	# so that choosing a plant never requires clicking through an animal.
	elif not swimming and a.hold<o.clock and sin(t*.41)>.12:
		for c in plants:
			if _ready(o,c) and c.pos.distance_to(a.home)<117:
				goal=c.pos+c.pos.direction_to(a.home)*64.
				break
	# One wader shuttles between the reed bed and the sheltered bank,
	# while the otters at the northeast waterfall stay in the channel.
	var wader:bool=o.area==8 and a.id==5
	if wader:goal=_bank(o,a,goal,friendly)
	if a.s==1:goal=_meadow(o,a,goal,friendly)
	var guard:bool=a.row==0 and a.id<2 and _ready(o,plants[0])
	if guard and not friendly:
		var seat:=floori(o.clock*(.328 if a.id==0 else .267)+a.id*.4+.1*sin(t*.31))
		a.gaze=plants[0].pos
		var offset:Vector2=SEATS[a.id][posmod(seat,6)]
		# An arrival at the middle of the circuit still has to round the
		# fruit rather than walking straight through it to a far seat.
		if offset.x==0. and (a.pos.y-a.gaze.y)*signf(offset.y)<26.:
			offset=Vector2(-62 if a.id==0 else 62,28*signf(offset.y))
		goal=a.gaze+offset
	var nibble:bool=a.row==2 and not friendly and a.hold<o.clock and fmod(t,8.)<1.26
	if nibble and not wader:goal=a.pos
	var stride:float=[88,65,73,69,48][a.row]
	if a.fleeing:stride*=1.72
	var move:bool=a.hold<o.clock and o.clock>=a.shake_until and (guard or swimming or wader or a.fleeing or friendly or sin(t*1.5)>-.12)
	var start:Vector2=a.pos
	if move:
		var next:Vector2=start.move_toward(goal,stride*dt)
		var legal:bool=o.ground.wet(next) if swimming else o.ground.open(o.area,next)
		if o.area==8 and not swimming and not wader and o.ground.swim(next):legal=false
		if legal and _clearance(o,a,start,next):a.pos=next
	if a.s==1 and a.fleeing and (a.pos==start or a.pos==a.bound):
		a.bound=Vector2.INF
		a.settle=o.clock+.59
	if wader:
		var wet:bool=o.ground.wet(a.pos)
		if a.afloat and not wet:a.shake_until=o.clock+.81
		if wet and not a.afloat:
			a.splash=o.clock
			a.entry=a.pos
			a.fleeing=false
		a.afloat=wet
	var shift:Vector2=a.pos-start
	a.moving=shift.length()>dt*12.0
	if absf(shift.x)>dt*5:a.face=-signf(shift.x)
	elif guard and a.pos.x!=plants[0].pos.x:a.face=signf(a.pos.x-plants[0].pos.x)
	elif (friendly or a.hold>=o.clock) and absf(a.pos.x-o.actor.x)>8:
		a.face=signf(a.pos.x-o.actor.x)
	if swimming:a.frame=floori(t*6)%8
	elif a.moving:a.frame=4+floori(t*10)%4
	else:
		var idle:=floori(t*4)%15
		a.frame=3 if idle==14 or (a.row==1 and idle>=10) else ([0,1,0,2] if a.row!=1 else [0,1,0,0])[idle%4]
	if a.row==0:a.eating=guard and not friendly and not a.moving and a.pos.distance_to(plants[0].pos)<80.
	if a.row==2:
		if wader:
			nibble=not friendly and a.pos==a.home and fmod(fauna.tide,4.1)<2.2
			if nibble and o.clock>=a.listen_until:a.gaze=plants[0].pos
		a.eating=nibble and not a.moving and not a.afloat
	if a.row==1 and not a.moving and a.hold<o.clock:
		if _cycle(o)>CYCLE-4.:a.frame=0
		elif _cycle(o)<HAZE and sin(t*.93)<.35:a.frame=3

func _clearance(o,a:Dictionary,start:Vector2,next:Vector2)->bool:
	# Nearby plants remain clickable while in bloom. If a flower regrows
	# underneath an animal, allow it to move away from the stem.
	for c in plants:
		var d:=next.distance_squared_to(c.pos)
		if d<3000 and d<start.distance_squared_to(c.pos) and _ready(o,c):return false
	for other in animals:
		if a.id==other.id or not _active(other):continue
		var d:=next.distance_squared_to(other.pos)
		var margin:float=21*(a.size+other.size)
		if d<margin*margin and d<start.distance_squared_to(other.pos):return false
	return true

func white_in_reach(o)->bool:
	if o.area!=8 or not white_live or fauna.friends[3]>=0:return false
	var guest:=animals[-1]
	return _active(guest) and o.actor.distance_squared_to(guest.pos)<WATCH_SWIM*WATCH_SWIM

func _hit(o,p:Vector2,near:bool)->Dictionary:
	var best:Dictionary={}
	var shortest:=INF
	for c in plants:
		if not _ready(o,c):continue
		var d:float=c.pos.distance_to(p) if near else (c.pos-Vector2(0,25)).distance_to(p)
		if d<(TOUCH if near else 39.0) and d<shortest:
			best=c
			shortest=d
	if not near and not best.is_empty():return best
	var plant:=best
	var plant_distance:=shortest
	shortest=INF
	for a in animals:
		if not _visible(o,a) or not _near(o,a):continue
		var height:float=[19,27,13,10,10][a.row]*a.size
		var span:float=[30,34,34,35,35][a.row]*a.size
		var d:float=a.pos.distance_to(p)
		if not near:
			var offset:Vector2=p-a.pos+Vector2(0,height)
			d=Vector2(offset.x*height/span,offset.y).length()
		if d<(TOUCH if near else height+11.0) and d<shortest:
			best=a
			shortest=d
	# E cannot pick another copy into a full lure pouch. Give a closer
	# plant's turn only to a nearby local animal that can accept this food.
	# Preserve direct picks above and the visitor's special approach below.
	if near and not plant.is_empty() and plant_distance<=shortest:
		var k:int=o.area-6
		if best.herb or best.s!=k or not fauna[LURE[k]] or fauna.friends[k]>=0 or white_in_reach(o):
			return plant
	if near and white_in_reach(o) and (best.is_empty() or (not best.herb and fauna.lily and fauna.friends[2]>=0)):
		return animals[-1]
	return best

func amber_hint(o)->String:
	var text:="小袋の黄金の実　F 回復（最大35）・40秒加速"
	return text+" ／ リスを選んで友好" if o.area==6 and fauna.friends[0]<0 else text

# Both coats share a pouch, but friendship is separate. Only an observation
# unlocks the visitor's name. Never use the tide roll to predict its location.
func _lure_hint(k:int,action:String="")->String:
	var text:String=FOOD[k]+"を小袋に　" if action.is_empty() else action+FOOD[k]+"を摘む　"
	if fauna.friends[k]<0:return text+SPECIES[k]+("を選んで渡そう" if action.is_empty() else "の好物")
	if k==1:return text+"月光蝶鹿と友好中"
	if fauna.friends[3]>=0:return text+"カワウソ2匹と友好中"
	if fauna.seen&8:return text+"白いカワウソにも渡せる"
	return text+"潮が変わったら水辺を探そう"

func _chosen(o,a:Dictionary)->bool:
	return not observed.is_empty() and a.id==observed.id and o.clock<choice_until and _active(a) and o.actor.distance_to(a.pos)<TOUCH+14.

func _gift(o,a:Dictionary)->bool:
	return _chosen(o,a) and fauna.friends[a.s]<0 and fauna[LURE[o.area-6]]

func choice(o)->String:
	if observed.is_empty() or not _gift(o,observed):return ""
	return "T "+FOOD[o.area-6]+"で"+SPECIES[observed.s]+"1匹と友好・同行なし　"+OFFER_EFFECT[observed.s]

func _help(o,a:Dictionary,click:=false)->String:
	var k:int=o.area-6
	if a.herb:
		var action:="クリック " if click else "E "
		if k==0:
			if fauna.amber:return amber_hint(o)
			return action+"黄金の実　食べて回復・加速"+(" ／ リスと友好" if fauna.friends[0]<0 else "")
		return _lure_hint(k,"" if fauna[LURE[k]] else action)
	var name:String=SPECIES[a.s]
	if not (fauna.seen&(1<<a.s)):return ("クリック " if click else "E ")+name+"を観察"
	if _tame(a):return "この"+name+"と友好中　"+REWARD[a.s]
	if fauna.friends[a.s]>=0:return "野生の"+name+"　別の1匹と友好中"
	if _gift(o,a):return choice(o)
	if fauna[LURE[k]]:
		var action:="クリック" if click or a.s==3 else "E "
		return action+"で"+name+"を選ぶ　"+FOOD[k]+"が好物"
	return name+"の好物　"+FOOD[k]+"を探そう"

func hover(o,p:Vector2)->String:
	var target:=_hit(o,p,false)
	if target.is_empty():return ""
	return _help(o,target,true)

func hint(o)->String:
	var target:=_hit(o,o.actor,true)
	if not target.is_empty() and not crossed:
		if not target.herb and target.row==4 and white_in_reach(o):
			return "E 白いカワウソに近づいて観察"
		return _help(o,target)
	if o.area==7:
		var phase:=_cycle(o)
		if phase>=HAZE:return "晴れ間　胞子が戻るまで %d秒　低地を渡るなら今"%ceili(CYCLE-phase)
		var weather:="低地は胞子でHPが減る　倒木の橋なら通れる"
		if o.field.veil:weather="面布で胞子を防いでいる"
		elif _mist(o):
			weather="蝶鹿のおかげで影響は半分" if fauna.friends[1]>=0 else "胞子で足が重い　面布があれば防げる"
		return weather+"　晴れ間まで %d秒"%ceili(HAZE-phase)
	if o.area==8:
		if white_live and animals[-1].pos.distance_to(o.actor)<SIGHT:return "白い個体が近くを泳いでいる！"
		if o.ground.wet(o.actor):return "浅瀬　"+("カワウソが導く" if fauna.friends[2]>=0 else "飛び石の上なら足が速い")
		if fauna.lily:return _lure_hint(2)
	if fauna.amber:return amber_hint(o)
	if o.clock<fauna.boost:return "黄金の実で足が軽い　あと %d秒"%ceili(fauna.boost-o.clock)
	return ""

# A short step to the same side gives the paws and fruit room between
# the two silhouettes. Never sidestep into an encounter or around a wall.
func _gift_spot(o,a:Dictionary)->Vector2:
	var delta:Vector2=o.actor-a.pos
	if absf(delta.x)>65. and delta.length()<TOUCH-6.:return o.actor
	if o.hunt.danger() and (o.hunt.z.pos.distance_to(o.actor)<320. or o.hunt.aggressive):return Vector2.INF
	var turn:=1. if delta.x>=0. else -1.
	for offset in [Vector2(76,24),Vector2(76,-24),Vector2(70,43),Vector2(70,-43)]:
		var point:Vector2=a.pos+Vector2(offset.x*turn,offset.y)
		if delta.length()<TOUCH-6. and o.actor.distance_to(point)>64.:continue
		if not o.ground.open(o.area,point) or not o.hunt.clear_line(a.pos,point):continue
		if not o.hunt.clear_line(o.actor,point):continue
		var open:=true
		for other in animals:
			if other.id!=a.id and _active(other) and point.distance_to(other.pos)<57.:
				open=false
				break
		if open:return point
	return Vector2.INF

func approach(o,p:Vector2,near:=false)->Vector2:
	focus=_hit(o,p,near)
	if focus.is_empty():return Vector2.INF
	pointed=p
	affect_until=o.clock+18.0
	if not focus.herb:
		focus.hold=affect_until
		# Clicking another animal invalidates the old gift immediately, even
		# during the walk or if that animal dives before we reach it.
		observed=focus
		choice_until=-1.0
	if not focus.herb and focus.s==0 and fauna.amber and fauna.friends[0]<0:
		var beside:=_gift_spot(o,focus)
		if beside.is_finite():return beside
	if o.actor.distance_to(focus.pos)<TOUCH-6:return o.actor
	var side:Vector2=focus.pos.direction_to(o.actor)
	# Stop beside the object rather than standing over its sprite.
	for turn in [0.,-.9,.9,1.8,-1.8,PI]:
		var beside:Vector2=focus.pos+side.rotated(turn)*65.0
		if o.ground.open(o.area,beside):return beside
	return o.ground.nearest(o.area,focus.pos)

func _burst(o,at:Vector2,color:Color)->void:
	burst_pos=at
	burst_color=color
	bloom_at=o.clock

func interact(o,p:Vector2)->bool:
	var a:=focus if p==pointed and not focus.is_empty() else _hit(o,p,p==o.actor)
	focus={}
	if a.is_empty():return false
	if not a.herb and not _active(a):
		o.notice("波紋だけを残して潜った…" if a.row>=3 else "逃げたあとだ　茂みの動きを見よう")
		return true
	if a.pos.distance_to(o.actor)>TOUCH:
		o.notice("もう少し近づこう")
		return true
	var k:int=o.area-6
	if a.herb:
		if not _ready(o,a):return true
		if fauna[LURE[k]]:
			o.notice(_help(o,a))
			return true
		fauna[LURE[k]]=true
		fauna.picked[a.id]=o.clock+(105.0 if k==0 else 44.0)
		_burst(o,a.pos,COLORS[k])
		o.notice(amber_hint(o) if k==0 else _lure_hint(k),4)
	else:
		a.hold=o.clock+5.0
		observed=a
		choice_until=o.clock+12.0
		var first:bool=not (fauna.seen&(1<<a.s))
		fauna.seen|=1<<a.s
		_burst(o,a.pos,COLORS[k])
		if a.s==0:_squirrel(o)
		if first:
			var note:String=["実が早く育つ！　段丘などで24秒働き舟に届けよう","月灯草の蜜が好物らしい","水蓮の芽をくわえて浮かんだ","白い毛並みを観察した！　水蓮の芽を好む"][a.s]
			if _gift(o,a) and a.s!=0:note+="　友好は森だけ"
			o.notice(SPECIES[a.s]+"　"+note,4)
		else:o.notice(_help(o,a))
	return true

func key(o,code:int)->bool:
	if code==KEY_F:
		if not fauna.amber:
			o.notice("果樹庭の地面に落ちた黄金の実を探そう")
			return true
		var w=o.field.crew_member(o.job)
		var prior:=ceili(w.hp)
		w.hp=minf(CrewStatusDB.MAX_HP,w.hp+35.0)
		fauna.amber=false
		fauna.boost=o.clock+40.0
		_burst(o,o.actor,COLORS[0])
		var healing:="HP＋%d　"%(ceili(w.hp)-prior) if ceili(w.hp)>prior else ""
		o.notice("黄金の実を食べた　"+healing+"40秒間 足が速くなる")
		return true
	if code!=KEY_T:return false
	var recipient:Dictionary=observed
	if not recipient.is_empty():
		if not _chosen(o,recipient):
			o.notice("まだ渡していません　相手をクリックで選び直そう")
			return true
	else:
		# Preserve T for a lone, known animal. A crowd needs a deliberate pick.
		for a in animals:
			if not _active(a) or a.pos.distance_to(o.actor)>=TOUCH+14.:continue
			if not recipient.is_empty():
				o.notice("渡す相手をクリックしてから T")
				return true
			recipient=a
	if recipient.is_empty():
		o.notice("生き物に近づき、E で観察しよう")
		return true
	var s:int=recipient.s
	var k:int=o.area-6
	if fauna.friends[s]>=0 or not (fauna.seen&(1<<s)) or not fauna[LURE[k]]:
		o.notice(_help(o,recipient))
		return true
	fauna[LURE[k]]=false
	fauna.friends[s]=recipient.id
	recipient.heart=o.clock+3
	if s==0:recipient.gift_at=o.clock
	recipient.hold=o.clock+1
	_burst(o,recipient.pos,COLORS[k])
	o.notice(SPECIES[s]+"と友好！　この子は森に残る　"+REWARD[s],4)
	return true

func _tile(g,row:int,frame:int,scale_x:float,scale_y:float,color:=Color.WHITE)->void:
	g.draw_texture_rect_region(SHEET,Rect2(-48*scale_x,-78*scale_y,96*scale_x,84*scale_y),Rect2(frame*96,row*84,96,84),color)

func _glow(g,p:Vector2,width:float,height:float,tint:Color)->void:
	g.draw_texture_rect_region(SHEET,Rect2(p-Vector2(width,height)*.5,Vector2(width,height)),Rect2(104,506,80,80),tint)

func _ripples(g,p:Vector2,t:float,span:float)->void:
	g.draw_set_transform(p.round(),0,Vector2(1,.32))
	for i in 3:
		var phase:=fmod(t*.73+i/3.0,1.0)
		var r:=span*(.69+.84*phase)
		var offset:=.32*sin(t+5*i)
		var tint:=Color(.87,1,1,(1.0-phase)*.87)
		g.draw_arc(Vector2.ZERO,r,offset,PI+offset-.25,22,tint,3)
		g.draw_arc(Vector2.ZERO,r,PI+offset+.26,TAU+offset-.14,22,tint,2)
	g.draw_set_transform(Vector2.ZERO)

func _draw_animal(g,o,a:Dictionary)->void:
	var p:Vector2=a.pos.round()
	var t:float=o.clock+a.id*2.3
	var scale:float=a.size
	var dy:=0.0
	if a.afloat:
		if a.row==4:_glow(g,p,155,96,Color("c4fffdab"))
		_ripples(g,p,t,34*scale)
		# A single burst at the original entry point, not a moving emitter.
		if a.row==2 and o.clock-a.splash<.49:
			var u:float=(o.clock-a.splash)/.49
			for i in 8:
				var splash_x:=sin(2.4*i)*(9.+43.*u)
				var splash_y:=(i%3-1)*7.*u-sin(u*PI)*(17.+4.*(i%4))
				g.draw_rect(Rect2((a.entry+Vector2(splash_x,splash_y)).round(),Vector2(3,5)),Color(.74,1.,1.,1.-u))
		dy=roundf(sin(t*3.1)*1.4)
		if a.pose=="dive":
			var depth:=sin(PI*a.biophase)
			for i in 3:
				var b:=Vector2(-9+8*i,-8-fmod(t*32+i*11,21))
				g.draw_arc(p+b,2.+i,0,TAU,11,Color(.8,1.,1.,depth*.93),1.5)
			if not Motion.has_clip(a,"dive") and depth>.74:return
	else:
		g.draw_set_transform(p,0,Vector2(1,.29))
		g.draw_circle(Vector2.ZERO,scale*(24 if a.row==1 else 17),Color("14251e6a"))
		if a.moving and a.frame%2:dy=-2
		if a.get("fleeing",false):dy-=roundf(absf(sin(t*15))*9)
		if a.row==1 and a.moving:dy-=roundf(absf(sin(t*8))*4)
	var tint:=Color("ff8c7a") if o.clock<a.get("hurt_until",0.) else Color.WHITE
	var custom:=Motion.paint(g,a,p,tint)
	if not custom:
		g.draw_set_transform(p+Vector2(0,dy),0,Vector2(a.face,1))
		_tile(g,3 if a.afloat and a.row==2 else a.row,a.frame,scale,scale,tint)
	if not custom and a.eating:
		g.draw_set_transform((p+Vector2(-18*a.face,-8+2*sin(t*11))).round())
		_tile(g,5,0,.52,.52)
	if a.row==1:
		g.draw_set_transform(Vector2.ZERO)
		var pulse:=0.
		if o.clock<a.listen_until:pulse=sin(PI*(a.listen_until-o.clock)/.62)
		var rear:=Vector2.from_angle((6-a.heading)*PI*.25)
		var wing:=p+Vector2(12.*rear.x,-30.+6.78*rear.y)*scale
		_glow(g,wing,46+22*pulse,27+13*pulse,Color(.54,.91,1,.16+.07*sin(4*t)+.59*pulse))
		if not custom:
			for i in 3:
				var spark:=Vector2((6+6*i)*a.face,-32+2*(i%2))*scale
				g.draw_circle((p+spark).round(),1.6,Color(.9,1,1,.65+.33*sin(4*t+i)))
	if _gift(o,a):
		g.draw_set_transform(p,0,Vector2(1,.43))
		var width:=1.8 if o.zoom==0 else 1.
		for arc in [.26,PI+.26]:
			g.draw_arc(Vector2.ZERO,26.*scale,arc,arc+PI-.52,14,Color("473024"),9.*width)
			g.draw_arc(Vector2.ZERO,26.*scale,arc,arc+PI-.52,14,Color("ffe495"),5.*width)
	if _tame(a) and (a.heart>o.clock or o.actor.distance_to(p)<115):
		var rise:float=[47,75,41,39,36][a.row]*scale
		g.draw_set_transform((p+Vector2(0,-rise+sin(t*5)*3)).round())
		g.draw_texture_rect_region(SHEET,Rect2(-10,-10,20,20),Rect2(41,539,14,14))
	g.draw_set_transform(Vector2.ZERO)

func _draw_plant(g,o,c:Dictionary)->void:
	var k:int=o.area-6
	var fresh:=_ready(o,c)
	if not fresh and k==0:return
	var p:Vector2=c.pos.round()
	var t:float=o.clock*2.8+c.id
	var center:=p+Vector2(0,-[16,29,17][k])
	var color:Color=COLORS[k]
	if k==2:
		_ripples(g,p,t*.35,34)
		p.y+=roundf(1.3*sin(t))
	else:
		g.draw_set_transform(p,0,Vector2(1,.37))
		g.draw_circle(Vector2.ZERO,24,Color("11242173"))
		g.draw_set_transform(Vector2.ZERO)
	if fresh:
		color.a=.79+.21*sin(t)
		_glow(g,center,138,127,color)
	g.draw_set_transform(p)
	var s:float=[1.65,1.48,1.64][k]
	_tile(g,5,2*k+(0 if fresh else 1),s,s)
	g.draw_set_transform(Vector2.ZERO)
	if fresh:
		for i in 4:
			var u:=fmod(t*.22+i*.25,1.0)
			var offset:=Vector2(25*cos(t*.47+i*5),14-59*u)
			var pos:Vector2=(center+offset).round()
			var a:=sin(u*PI)
			g.draw_rect(Rect2(pos-Vector2(1,1),Vector2(3,3)),Color(1,1,.9,a))
			if a>.88:
				g.draw_rect(Rect2(pos-Vector2(0,4),Vector2(1,9)),color)
				g.draw_rect(Rect2(pos-Vector2(3,0),Vector2(7,1)),color)

func _spores(g,o)->void:
	var phase:=_cycle(o)
	if phase>=HAZE:return
	var alpha:=minf(1.0,minf(phase*1.6,(HAZE-phase)*.9))
	# Small overlapping pockets follow the lower trail, leaving the log clear.
	for i in 19:
		var pos:=Vector2(820+i*29,800-5*i+29*sin(i*7.3))*SCALE
		if not o.view.grow(140).has_point(pos):continue
		var t:float=o.clock+i*8.7
		pos+=Vector2(sin(t*.7)*17,cos(t*.6)*18)
		_glow(g,pos,270,195,Color(.87,.72,1,.41*alpha))
		for j in 8:
			var u:=fmod(t*.21+j*.125,1.0)
			var p:Vector2=(pos+Vector2(48*sin(t*.54+j*4),69-138*u)).round()
			g.draw_rect(Rect2(p,Vector2(4,4)),Color(1,.88,1,alpha*sin(u*PI)))
			if j<2:_glow(g,p,24,24,Color(.91,.47,1,alpha*sin(u*PI)))

func _render(g,o,top:bool)->void:
	var screen:Rect2=o.view.grow(125)
	for c in plants:
		if (c.pos.y>o.actor.y)==top and screen.has_point(c.pos):_draw_plant(g,o,c)
	for a in animals:
		if _near(o,a):
			if _active(a) and (a.pos.y>o.actor.y)==top and screen.has_point(a.pos):_draw_animal(g,o,a)
		elif not top and o.zoom==0 and a.row!=4 and fauna.tracks&_track(o,a):
			# At chart scale show a pair of tracks at the known feeding
			# ground, never a moving dot over a creature beyond sight.
			for i in 2:
				var p:Vector2=a.home+Vector2(11*i,12*i)
				g.draw_circle(p,6,Color("3e2a1baf"))
				for j in 3:
					g.draw_circle(p+Vector2(-5*j+6,-9+absf(1-j)*3),2.8,Color("ffe9bcbd"))

func draw(g,o)->void:
	_render(g,o,false)

func front(g,o)->void:
	_render(g,o,true)
	if o.area==7:_spores(g,o)
	if o.area==8 and o.ground.wet(o.actor):_ripples(g,o.actor,o.clock,26)
	var elapsed:float=o.clock-bloom_at
	if elapsed<0.0 or elapsed>1.0:return
	var tint:=burst_color
	tint.a=1.0-elapsed
	for i in 13:
		var p:=burst_pos+Vector2.from_angle(i*2.4)*(20+elapsed*(36+2*i))
		p.y+=-129*elapsed+137*elapsed*elapsed-19
		g.draw_rect(Rect2(p.round(),Vector2(5,4)),tint)
