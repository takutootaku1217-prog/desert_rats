extends RefCounted
## A short, optional discovery in the hollow. The squirrel never owns any
## player items. Its cache affects the *next* crop, not the current haul.
const ATLAS := preload("art/hollow.png")
const MAP := preload("valley.gd")
const WATCH := Vector2(807,202)
const MUSHROOM := Vector2(730,269)
const ASSIST := Rect2(22,214,199,43)
const AQUA := Color("99f8f3")

var ripe_on_arrival := false
var seen_at := -1.0
var side_worker := -1
var side_amount := 0
var side_delivered := 0

func enter(f) -> void:
	ripe_on_arrival=f.creel and f.resources.any(func(s):return s.art=="bower")

func observe(f) -> void:
	if not ripe_on_arrival or seen_at>=0 or f.returning: return
	seen_at=f.clock
	f.climate.ping()
	f.notice("リスが光るキノコに実を埋めた！　実が早く育ちます",5)
	print("HOLLOW observe t=",f.clock," next crop 24s of work elsewhere")

# Other land must still see 24 s of real work and a warehouse delivery.
# Never advance an older timer on a quick re-entry.
func helped(f) -> bool:
	return seen_at>=0.0 and f.delivered.get(MAP.FRUIT,0)>0

# The spare worker gets one ordinary harvest. Reuse the field's existing
# approach, axe, drop, pickup and unload actions. No parallel inventory.
func spare(f) -> int:
	var o=f.team
	if side_worker>=0 or side_delivered>0 or f.returning or not f.creel: return -1
	if o.goal.is_empty() or not o.deep_only or o.enrolled not in [1,2]: return -1
	if o.reason: return -1
	var index:=0 if o.enrolled==2 else 1
	var j=o.who(index)
	if not o.eligible(j) or f.busy(j) or j.task!=MAP.Task.IDLE or j.held: return -1
	if f.relay.owns(j) or f.relay.runner==j or (index==0 and f.direct.manual): return -1
	if f.packs[index].total() or o.pending[index]: return -1
	return index

func help(f) -> void:
	var i:=spare(f)
	if i<0:return
	var j=f.team.who(i)
	var closest=null
	var best:=INF
	for s in f.resources:
		if s.art not in ["oak","fir","maple","wood"]: continue
		if s in [f.worker.target,f.encounter.job.target,f.packs[0].waiting,f.packs[1].waiting]: continue
		var distance:float=j.actor.distance_to(s.pos)
		if distance<best and not f.path_for(s,j).is_empty():
			closest=s
			best=distance
	if not closest:
		f.notice("近くに採れる木がありません")
		return
	# Leave room for the promised fruit shipment.
	var remaining:int=f.team.goal[MAP.FRUIT]-f.team.tally(MAP.FRUIT)
	var required:int=closest.amount*CargoDB.size_of(MAP.WOOD)+remaining*CargoDB.size_of(MAP.FRUIT)
	if f.main.storage.free_for(MAP.FRUIT)*CargoDB.size_of(MAP.FRUIT)<required:
		f.notice("舟の空きが足りません　食料を先に運びます")
		return
	f._collect_at(j,closest)
	if j.target!=closest: return
	side_worker=i
	side_amount=closest.amount
	f.notice(j.label+"は木材を舟へ　食料集めはそのまま続けます")
	print("HOLLOW spare start ",j.label," ",closest.art," at=",closest.pos," wood=",side_amount," t=",f.clock)

func cancel(f,j) -> void:
	if side_worker==f.team.index(j):
		side_worker=-1
		side_amount=0

func deposit(f,j,wood:int) -> void:
	if side_worker!=f.team.index(j): return
	side_delivered=mini(wood,side_amount)
	cancel(f,j)
	if not side_delivered:return
	print("HOLLOW spare dock ",j.label," wood=",side_delivered," t=",f.clock)

# One marker in world space; the graphic, button and hit test pan together.
func watch_rect(f) -> Rect2:
	if not ripe_on_arrival:return Rect2()
	var p:Vector2=f.to_global(WATCH)
	if not Rect2(101,153,1070,407).has_point(p) or (p.x>868 and p.y<238):return Rect2()
	return Rect2(p.round()-Vector2(88,21),Vector2(176,42))

func over(f,p:Vector2) -> bool:
	return watch_rect(f).has_point(p) or (ASSIST.has_point(p) and spare(f)>=0)

func press(f,p:Vector2) -> void:
	if watch_rect(f).has_point(p):
		if seen_at<0:
			observe(f)
		else:
			f.notice("うろの実を届けたら　段丘などで24秒働き舟に届けよう",5)
	elif ASSIST.has_point(p):
		help(f)

func hud(h,f) -> void:
	var watch:=watch_rect(f)
	if watch.has_area():
		var active:=seen_at>=0
		h._button(watch,"実が早く育つ　?" if active else "リスを見る　›",false)
		if (active and f.clock-seen_at<5) or watch.has_point(h.get_global_mouse_position()):
			var line:="光るキノコのそばで何をしてる？" if not active else "別の土地で働く時間　72秒 → 24秒"
			var pos:=watch.position-Vector2(31,35)
			h._panel(Rect2(pos,Vector2(252,29)),h.INK,AQUA)
			h._text(pos+Vector2(9,20),line,14,AQUA)
	if side_worker>=0 or side_delivered:
		if f.team.reason or (f.team.selected_row!=3 and side_worker<0):return
		var line:="木材も舟に届いた　＋%d"%side_delivered
		if side_worker>=0:
			line=f.team.who(side_worker).label+("は木材を運ぶ途中" if f.packs[side_worker].count(MAP.WOOD) else "は木材を集める")
		h._panel(Rect2(ASSIST.position,Vector2(199,34)),h.INK,h.MINT)
		h._text(ASSIST.position+Vector2(9,23),line,15,h.MINT)
	else:
		var i:=spare(f)
		if i>=0:h._button(ASSIST,f.team.who(i).label+"に木を頼む",false)

func _source(frame:int) -> Rect2:
	return Rect2((frame%3)*512,512 if frame>2 else 0,512,512)

func _squirrel(f) -> void:
	if not ripe_on_arrival:return
	# Listen, spring along the root, eat, then turn back to cache the seed.
	var t:=fmod(float(f.clock if seen_at<0 else f.clock-seen_at+2.0),8.0)
	var phase:=clampf((t-1.2)/1.0,0.0,1.0)-clampf((t-4.8)/1.0,0.0,1.0)
	var running:=phase>0 and phase<1
	var frame:=1 if running else (2 if t>=2.6 and t<4.65 else 0)
	var foot:=Vector2(858,274).lerp(MUSHROOM+Vector2(35,-1),phase)
	var rise:=sin(phase*PI*3.0)*7.0 if running else 0.0
	rise=absf(rise)
	var width:=76.0 if running else 69.0
	var height:=68.0+roundf(2*sin(t*(13.0 if frame==2 else 4.0)))
	var facing:=-1.0 if t<4.8 else 1.0
	f.draw_set_transform(foot.round(),0,Vector2(1,.28))
	f.draw_circle(Vector2.ZERO,20-rise*.42,Color("1923267d"))
	f.draw_set_transform(foot.round(),0,Vector2(facing,1))
	f.draw_texture_rect_region(ATLAS,Rect2(-width*.5,-roundf(.84*height+rise),width,height),_source(frame))
	f.draw_set_transform(Vector2.ZERO)

func draw(f) -> void:
	var t:float=f.clock
	f.draw_texture_rect_region(ATLAS,Rect2(504,172,216,140),_source(5))
	if not f.creel: return
	for pos in [MUSHROOM,Vector2(510,271),Vector2(539,305),Vector2(708,305)]:
		var width:=71 if pos==MUSHROOM else (60 if pos.x==510 else 37)
		var rect:=Rect2(pos-Vector2(roundf(.5*width),roundf(.91*width)),Vector2(width,width))
		f.draw_texture_rect_region(ATLAS,rect,_source(4))
		for k in 6:
			var spark:Vector2=pos+Vector2(sin(t+k*3)*width*.39,-fmod(t*13+k*19,width))
			f.draw_rect(Rect2(spark.round(),Vector2(2,2)),Color(.54,1,1,.55+.45*sin(k*7+t*2)))
	_squirrel(f)
	if seen_at<0: return
	# Only the newly spotted fungus glows toward the picked fruit stalks.
	for k in 14:
		var d:=fmod((t-seen_at)*.55+k/14.,1.0)
		var p:=MUSHROOM.lerp(Vector2(581 if k%2==0 else 644,244),d)
		p.y-=23+36*sin(PI*d)+sin(d*6.28+k*8)*9
		var color:=AQUA
		color.a=sin(PI*d)
		f.draw_rect(Rect2(p.round(),Vector2(3,3)),color)
