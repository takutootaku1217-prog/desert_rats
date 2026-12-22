extends RefCounted
## Local hazards never alter orders, inventories, combat clocks or movement permissions.
const Map := preload("valley.gd")
const Tide := preload("tide_ground.gd")
const Display := preload("cycle_display.gd")
const VEIL := {Map.GEM:1,Map.FRUIT:2}
const WIND := Rect2(472,74,304,386)
const WOODS := Rect2(454,174,756,302)
const SHALLOWS := Vector2(410,388)
const WARN := 1.8
const CYCLE := 14.0
const STORM := 6.0

var f
var view := Display.new()
var start_at := {}
var hits := {}
var fractured := {}
var sound:AudioStreamPlayer
var alert := false
var gust := false
var remaining := 0.0
var on_site := false
var cart_waiting := false
var stopped := {}
var work_seconds := 0.0
var blows := 0
var breaks := 0
var last_hit := ""

func _init(field):
	f=field

func start() -> void:
	if DisplayServer.get_name()=="headless": return
	sound=AudioStreamPlayer.new()
	f.add_child(sound)
	var pcm:=PackedByteArray()
	var rate:=22050
	for i in range(int(rate*.42)):
		var t:=float(i)/rate
		var progress:=fmod(t,.21)/.21
		var frequency:=680.0 if t<.21 else 510.0
		var value:=sin(t*frequency*TAU)*sin(PI*progress)*exp(-2.2*progress)
		pcm.append(int(value*58)&255)
	var wave:=AudioStreamWAV.new()
	wave.mix_rate=rate
	wave.data=pcm
	wave.format=AudioStreamWAV.FORMAT_8_BITS
	sound.stream=wave

func ping() -> void:
	if sound and not sound.playing: sound.play()

func can_make() -> bool:
	if not f.grove or f.veil or f.closing or f.returning or not f.creel: return false
	for k in VEIL:
		if f.main.warehouse_discard_limit(k)<VEIL[k]: return false
	return true

func craft() -> bool:
	if not can_make() or not f.main.storage.take_set(VEIL): return false
	f.veil=true
	f.notice("澄晶の面布を全員に装着　森の胞子と谷の粉じんを防ぐ",5)
	print("CYCLE veil made gem=",f.warehouse.count(Map.GEM)," food=",f.warehouse.count(Map.FRUIT)," t=",f.clock)
	return true

func begin_work(j) -> void:
	start_at[j]=f.clock
	hits[j]=0

func impact(j,s) -> void:
	if not start_at.has(j): begin_work(j)
	hits[j]+=1
	blows+=1
	var grade:=1
	if s.item in [Map.ORE,Map.STONE,Map.GEM] and f.iron_pick(j): grade=3 if f.tip else 2
	if not (f.wind or f.grove or f.tidal) and s.art=="vein" and not fractured.has(s) and s.hp==s.maximum:
		fractured[s]=f.clock
		print("CYCLE dust warning ",s.pos," t=",f.clock)
		if not f.veil: ping()
	if not s.is_tree(): view.spark(s,grade)
	if s.hp==1:
		var span:float=f.clock-start_at[j]
		work_seconds+=span
		breaks+=1
		last_hit="%s %d打・%.1f秒"%[s.title(),hits[j],span]
		if OS.is_debug_build():
			print("CYCLE cut ",j.label," ",s.art," ",s.pos," tier=",grade," hits=",hits[j]," elapsed=",snappedf(span,.01)," t=",f.clock)
		start_at.erase(j)

func receipt(item:int,n:int) -> void:
	if n>0: view.docked(f,item,n)

func tick() -> void:
	var warning:=false
	if f.wind or f.grove:
		var local:=fmod(f.clock+1.0,CYCLE)
		gust=local>=CYCLE-STORM
		remaining=(CYCLE if gust else CYCLE-STORM)-local
		warning=not gust and remaining<WARN
	elif f.tidal:
		gust=Tide.flood(f.clock)
		remaining=Tide.remaining(f.clock)
		warning=not gust and remaining<WARN
	for s in fractured.keys():
		if f.clock-fractured[s]>WARN+2.25 or not f.resources.has(s):
			fractured.erase(s)
	if not f.returning and warning and not alert and not (f.grove and f.veil):
		if (f.tidal and (f.relay.runner or f.relay.cart) and not f.paths.bridged) or [f.worker,f.encounter.job].any(func(j):return exposed(j.actor) or (j.target and exposed(j.target.pos))):
			ping()
	alert=warning
	if cart_waiting and (not f.relay.cart or not Tide.high_water(f.relay.cart.actor,f.clock) or f.returning):
		print("CYCLE surf clear t=",f.clock)
		cart_waiting=false
	for j in stopped.keys():
		if f.returning or j.task!=Map.Task.WORK or not cause(j.target):
			print("CYCLE resume ",j.label," ",stopped[j]," t=",f.clock)
			stopped.erase(j)

func exposed(p:Vector2) -> bool:
	if f.wind: return WIND.has_point(p)
	if f.grove: return WOODS.has_point(p)
	return Tide.SURF.grow(120).has_point(p) or p.distance_to(SHALLOWS)<125

func cause(s) -> String:
	if s==null: return ""
	if f.grove and not f.veil and gust and WOODS.has_point(s.pos) and s.art in ["fruit","bower"]: return "胞子待ち"
	if f.tidal and gust and s.pos==SHALLOWS and s.art=="rush": return "引き潮待ち"
	if not f.veil and fractured.has(s) and f.clock-fractured[s]>=WARN: return "粉じん待ち"
	return ""

func shelter(j) -> bool:
	var reason:=cause(j.target)
	if reason=="": return false
	if not stopped.has(j):
		stopped[j]=reason
		print("CYCLE wait ",j.label," ",reason," t=",f.clock)
	return true

func speed(j) -> float:
	if f.direct.manual and j==f.encounter.job: return 1.0
	if f.tidal and j==f.relay.cart and Tide.high_water(j.actor,f.clock):
		if not cart_waiting:
			cart_waiting=true
			print("CYCLE surf hold ",j.label," t=",f.clock)
		# Leave the current route intact. The cart never teleports to a new deck.
		return 0.0
	if f.wind and gust and WIND.has_point(j.actor) and (j.held or f.bag_for(j).total()):
		if not on_site:
			print("CYCLE headwind ",j.label," at=",j.actor," t=",f.clock)
			on_site=true
		return .8 if j==f.relay.cart and f.wheels else .42
	if f.grove and not f.veil and gust and WOODS.has_point(j.actor):
		return .56
	return 1.0

func paint() -> void:
	view.paint(f,self)

func over(h,p:Vector2) -> bool:
	return view.over(h,p) or (f.grove and h.preview_index<0 and view.shown(h) and f.hollow.over(f,p))

func press(h,p:Vector2) -> bool:
	if not over(h,p): return false
	if f.grove and f.hollow.over(f,p):
		f.hollow.press(f,p)
	elif view.FILTER.has_point(p):
		if not craft():
			f.notice("先に加工室で棘よけ籠を製作" if not f.creel else "干潟の澄晶1と食料2を舟の倉庫へ",4)
	else:
		f.direct.reset()
		h.planning=true
	return true

func display(h) -> void:
	view.display(h,self)
	if f.grove and h.preview_index<0 and view.shown(h): f.hollow.hud(h,f)
