extends Node2D
## Small fixed controls at the perimeter. World hints only appear on hover.
const INK := Color("102c29ed")
const MINT := Color("9fe3c6")
const GOLD := Color("ffda83")
const CREAM := Color("fff6dc")
const EDGE := Color("719184")
const TINT := {5:CREAM,6:GOLD,7:Color("82e7fc"),8:Color("a2efaf")}
const STATUS := Rect2(18,16,225,67)
const CARGO := Rect2(990,16,272,67)
const CHART := Rect2(1040,658,117,44)
const STOP := Rect2(1165,658,97,44)
const CREW := Rect2(18,643,336,59)
const PARTNER := Rect2(242,651,102,43)
const GUIDE := Rect2(369,658,656,44)
const SNACK := Rect2(696,658,158,44)
const OFFER := Rect2(862,658,163,44)
const EAT_ACTION := 11
const SPUR_BASE := 20
const SPUR_RECT := Rect2(256,18,150,44)
const SPUR_LABEL := ["","低地を出る","倒木で東へ","倒木で西へ"]
const OFFER_BASE := 100
const SHORT_NAME := ["リス","蝶鹿","カワウソ","白いカワウソ"]
const WARD := Rect2(899,18,85,42)
const RUST := Color("ffad84")
const DIRECTIONS := ["→","↘","↓","↙","←","↖","↑","↗"]
var o
var font:Font
var style := StyleBoxFlat.new()

func setup(orchard) -> void:
	o=orchard
	font=GameData.font()
	style.set_border_width_all(1)
	style.set_corner_radius_all(9)
	style.shadow_size=3
	style.shadow_offset=Vector2(0,2)
	style.shadow_color=Color("18212666")

func entry_rect() -> Rect2:
	var f=o.field
	if not f.creel or o.active() or f.hud.preview_index>=0 or not f.climate.view.shown(f.hud): return Rect2()
	var b:Vector2=f.to_global(Vector2(612,242))
	if b.x<140 or b.x>1128 or b.y<202 or b.y>606: return Rect2()
	var p:=Rect2(b.round()-Vector2(103,66),Vector2(206,36))
	if p.intersects(f.hollow.watch_rect(f)) or p.intersects(f.hud.ORDER_BAR):
		return Rect2()
	return p

func _obscures(rect:Rect2) -> bool:
	if not o.active(): return false
	var p:Vector2=o.plane.to_global(o.actor)
	var ratio:float=o.plane.scale.x
	return rect.intersects(Rect2(p-Vector2(25,82)*ratio,Vector2(50,88)*ratio))

func _panel(rect:Rect2,edge:=EDGE,fill:=INK) -> void:
	if _obscures(rect):
		edge.a=.42
		fill.a=.25
	var box:=style.duplicate() as StyleBoxFlat
	box.bg_color=fill
	box.border_color=edge
	draw_style_box(box,rect)

func _line(rect:Rect2,text:String,size:=16,color:=CREAM,align:=HORIZONTAL_ALIGNMENT_CENTER) -> void:
	if not text: return
	if _obscures(rect): color.a=.45
	while size>12 and font.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,size).x>rect.size.x-8: size-=1
	var p:=Vector2(rect.position.x+4,rect.get_center().y+size*.355)
	draw_string(font,p.round(),text,align,rect.size.x-8,size,color)

func _button(r:Rect2,text:String,edge:=EDGE,active:=false) -> void:
	var hot:=r.has_point(get_local_mouse_position())
	_panel(r,CREAM if hot else edge,edge if active else Color("275350") if hot else INK)
	_line(r,text,16,INK if active else edge)

func _waypoints() -> Dictionary:
	var gates:Dictionary=o.ground.gates(o.area)
	var start:=610.0-95.0*gates.size()
	var rects:={}
	for key in gates:
		rects[key]=Rect2(start,18,181,42)
		start+=190
	return rects

func hit(p:Vector2) -> int:
	if o.area==7 and SPUR_RECT.has_point(p):
		var route:int=o.spur_choice()
		if route:return SPUR_BASE+route
	if WARD.has_point(p) and o.hunt.danger(): return 10
	if CHART.has_point(p): return 2
	if STOP.has_point(p): return 3
	if PARTNER.has_point(p):
		if o.buddy: return 4
		return 9 if o.can_request_food() else 1
	if CREW.has_point(p): return -1
	if STATUS.has_point(p) or CARGO.has_point(p): return -1
	if GUIDE.has_point(p):
		if o.must_return(): return -1
		if SNACK.has_point(p) and o.wild.fauna.amber: return EAT_ACTION
		if OFFER.has_point(p) and not o.wild.choice(o).is_empty():
			# A release after an area or recipient change must not spend the lure.
			return OFFER_BASE + o.area*10 + o.wild.observed.id
		return -1
	var gates:=_waypoints()
	for k in gates:
		if gates[k].has_point(p): return k
	return 0

func _location() -> void:
	var ink:Color=TINT[o.area]
	_panel(STATUS,ink)
	_line(Rect2(25,18,199,24),"巨樹の森床",14,MINT,HORIZONTAL_ALIGNMENT_LEFT)
	_line(Rect2(25,41,208,34),o.TITLES[o.area],21,ink,HORIZONTAL_ALIGNMENT_LEFT)
	var route:int=o.spur_choice()
	if route:
		var label:String=SPUR_LABEL[route]
		if o.spur:label="草地へ移動中" if route==1 else "倒木を渡る…"
		_button(SPUR_RECT,label,GOLD if route==1 else MINT,o.spur!=0)
	var gates:Dictionary=o.ground.gates(o.area)
	var nav:=_waypoints()
	for id in gates:
		var direction:Vector2=gates[id]-o.actor
		var arrow:String=DIRECTIONS[posmod(roundi(direction.angle()*4/PI),8)]
		if id==5: arrow="Esc"
		var text:="%s　%s"%[arrow,o.TITLES[id]]
		_button(nav[id],text,TINT[id],o.gate==id)

func escort_note()->String:
	if not o.hunt.danger():return "一緒に移動中"
	if o.hunt._escort():return "近づく爪を防ぐ"
	return "護衛が届かない　近くへ"

func partner_status() -> String:
	var f=o.field
	var who=f.team.who(o.companion)
	var away:bool=f.team.leaving(who)
	var moved:PackedStringArray=[]
	for item in f.delivered:
		var n:int=f.delivered[item]-o.partner_base.get(item,0)
		if n>0: moved.append(f.item_name(item)+"+"+str(n))
	var subtitle:="待機中"
	if o.buddy:
		subtitle=escort_note()
	elif away:
		var bag=f.bag_for(who)
		var carrying:int=bag.total()
		if who.task==f.Task.IDLE and not f.busy(who) and who.actor.distance_to(who.dock)>3.0:
			return "帰り道が通れない　再指示"
		if carrying>0:
			return "退避中　荷物%d個"%carrying
		if who.actor.distance_to(who.dock)<=3.0 and not who.held:
			return "舟で待機（退避）" if moved.is_empty() else "退避　舟に"+"・".join(moved)
		return "舟へ退避中"
	elif f.climate.stopped.has(who): subtitle=f.climate.stopped[who]
	elif f.bag_for(who).unloading or who.held: subtitle="舟へ運搬中"
	elif who.target: subtitle=who.target.title()+"を採集中"
	elif who.task==f.Task.GO: subtitle="移動中"
	elif f.team.reason: subtitle=f.team.reason
	if not moved.is_empty() and who.task==f.Task.IDLE and not away and not o.buddy:
		subtitle="舟に届けた　"+"・".join(moved)
	return subtitle

func _crew() -> void:
	var f=o.field
	var who=f.team.who(o.companion)
	var away:bool=f.team.leaving(who)
	_panel(CREW,MINT if not away else GOLD)
	var detail:String=who.label+"　"+("護衛" if o.buddy else "外周")
	var subtitle:=partner_status()
	if f.team.hollow_order and not f.team.goal.is_empty() and not o.buddy:
		detail=who.label+"　うろ→舟 %d/%d"%[f.team.tally(f.FRUIT),f.team.goal[f.FRUIT]]
	_line(Rect2(26,647,212,21),detail,15,MINT,HORIZONTAL_ALIGNMENT_LEFT)
	_line(Rect2(26,668,212,28),subtitle,16,CREAM,HORIZONTAL_ALIGNMENT_LEFT)
	if o.buddy:
		_button(PARTNER,"Tab　交代",MINT)
	elif o.can_request_food():
		_button(PARTNER,"J　実を頼む",GOLD)
	else:
		_button(PARTNER,"P　復帰" if away else "P　退避",GOLD if away else MINT)
	_panel(CARGO)
	var exposed:bool=o.area==7 and not f.veil and o.wild._mist(o)
	var losing:bool=exposed and f.health(o.job)>31.
	var text:="%s　HP %d"%[o.job.label,ceili(f.health(o.job))]
	if losing:text+=" ↓"
	_line(Rect2(1001,20,151,25),text,16,RUST if losing else CREAM,HORIZONTAL_ALIGNMENT_LEFT)
	var gear:String="面布あり" if f.veil else "面布なし"
	if o.area==6:gear="棘よけ籠"
	if o.area==8: gear="磯靴あり" if f.boots else "磯靴なし"
	var ready:bool=f.boots if o.area==8 else o.area==6 or f.veil
	if exposed:gear="胞子で減速" if not losing else "胞子でHP減"
	_line(Rect2(1152,20,103,25),gear,14,RUST if exposed else MINT if ready else GOLD)
	var list:PackedStringArray=[]
	var b=o.bag
	for k in b.stock.counts:
		if b.count(k)>0: list.append(f.item_name(k)+str(b.count(k)))
	var counts:="　".join(list) if list.size()>0 else "空き"
	_line(Rect2(1001,46,254,29),"バッグ %d/%d　%s"%[b.slots().size(),b.capacity(),counts],16,GOLD,HORIZONTAL_ALIGNMENT_LEFT)

func _bar(y:float,text:String,tint:Color) -> void:
	if not text: return
	var w:=minf(690,font.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,16).x+30)
	var box:=Rect2(roundf(640-w*.5),y,w,33)
	_panel(box,tint)
	_line(box,text,16,tint)

func _avoid(feet:Vector2,sides:float,height:float)->Rect2:
	var p:Vector2=o.plane.to_global(feet)
	var scale_px:float=o.plane.scale.x
	return Rect2(p-Vector2(sides,height)*scale_px,Vector2(2.*sides,height+16.)*scale_px).grow(10.)

func tooltip_rect(p:Vector2,w:float)->Rect2:
	# A pointer left on a plant after the order used to cover the gatherer,
	# and the same box hid an incoming claw. Reserve space for both actors
	# and the attack footprint before choosing a side for the short caption.
	var zones:Array[Rect2]=[_avoid(o.actor,42.,107.)]
	if o.buddy:zones.append(_avoid(o.other,42.,107.))
	var h=o.hunt
	if h.danger():
		zones.append(_avoid(h.z.pos,76.,112.))
		if h.mode in ["warn","attack","rush"]:
			zones.append(_avoid(h.landing,78.,78.).grow_individual(0,0,0,64.*o.plane.scale.x))
		if h.hunting and o.area==6 and not h.prey.missing:zones.append(_avoid(h.prey.pos,59.,86.))
	var offsets:=[
		Vector2(-w*.5,-54.),Vector2(-w-24.,-22.),Vector2(24.,-22.),
		Vector2(-w*.5,29.),Vector2(-w*.5,-112.),Vector2(-w*.5,72.),
		Vector2(-w-88.,-18.),Vector2(88.,-18.),Vector2(-w*.5,-202.)]
	var best:=Rect2()
	var score:=INF
	for d in offsets:
		var pt:Vector2=p+d
		var r:=Rect2(pt.round().clamp(Vector2(10.,132.),Vector2(1270.-w,564.)),Vector2(w,32.))
		var blocked:=1e5 if r.grow(11.).has_point(p) else 0.
		for zone in zones:blocked+=r.intersection(zone).get_area()
		if blocked==0.:return r
		if blocked<score:
			best=r
			score=blocked
	return best

# The widest view is a live map. Two small silhouettes survive the dense
# mushrooms at 1:2 and do not rely on distinguishing red from green.
func _field_flags()->void:
	if o.zoom!=0:return
	var tip:Vector2=o.plane.to_global(o.actor).round()-Vector2(0,52)
	if o.buddy:
		var b:Vector2=o.plane.to_global(o.other).round()
		draw_arc(b,13.,.1,PI-.1,14,INK,6.)
		draw_arc(b,13.,.1,PI-.1,14,Color("abffea"),3.)
	draw_set_transform(tip)
	draw_colored_polygon(PackedVector2Array([Vector2(-13,-7),Vector2(0,-4),Vector2(13,-7),Vector2(0,9)]),Color("062429"))
	draw_colored_polygon(PackedVector2Array([Vector2(-8,-4),Vector2(0,-2),Vector2(8,-4),Vector2(0,5)]),Color("75ffdf"))
	draw_set_transform(Vector2.ZERO)
	var h=o.hunt
	if not h.danger() or h.mode in ["eat","rest","flee","home"]:return
	var claw:Vector2=o.plane.to_global(h.z.pos).round()-Vector2(0,60)
	if claw.distance_to(tip)<26.:claw.x+=24 if claw.x>=tip.x else -24
	draw_set_transform(claw)
	draw_colored_polygon(PackedVector2Array([Vector2(-12,-7),Vector2(12,-7),Vector2(7,9),Vector2(2,1),Vector2(-2,1),Vector2(-7,9)]),Color("40122a"))
	draw_colored_polygon(PackedVector2Array([Vector2(-9,-5),Vector2(9,-5),Vector2(6,4),Vector2(3,-1),Vector2(-3,-1),Vector2(-6,4)]),Color("ff9255"))
	draw_set_transform(Vector2.ZERO)

func _guide(can_offer:bool) -> void:
	var fruit:bool=o.wild.fauna.amber
	if o.must_return() or (not fruit and not can_offer):
		_panel(GUIDE)
		var keys:="WASD・左右クリック　移動／採取"
		if o.area==6: keys="WASD・クリック　Shift＋実で予約"
		_line(GUIDE,keys+"　E 調べる　好物で友好　Esc 外周へ",16)
		return
	# Keep the two consumption targets stationary even if a choice expires.
	var hint:=Rect2(369,658,319 if fruit else 485,44)
	_panel(hint)
	_line(hint,"クリックで移動　E 調べる　Esc 外周へ",16)
	if fruit: _button(SNACK,"F　黄金の実を食べる",GOLD)
	if can_offer:
		_button(OFFER,"T　"+SHORT_NAME[o.wild.observed.s]+"に渡す",MINT,true)
	else:
		_panel(OFFER)
		var choose:bool=o.area==6 and o.wild.fauna.friends[0]<0
		_line(OFFER,"渡すならリスを選ぶ" if choose else "回復＋40秒 加速",15,MINT)

func _hover(shown:String) -> void:
	var p:=get_local_mouse_position()
	if hit(p)!=0: return
	var point:Vector2=o.plane.to_local(p)
	var msg:=""

	for key in o.ground.gates(o.area):
		if point.distance_to(o.ground.gates(o.area)[key])<60:
			msg=o.TITLES[key]+"へ歩く"
	var crop:int=o._crop_at(point)
	if crop>=0:
		var n:int=o.memory.crop[crop][0]
		msg="琥珀の実　食料 ×%d"%n if n else "収穫済み"
	if not msg: msg=o.hunt.hover(point)
	if not msg: msg=o.wild.hover(o,point)
	if not msg: msg=o.wild.track_hint(o,point)
	if not msg or msg==shown: return
	var width:=minf(550,font.get_string_size(msg,HORIZONTAL_ALIGNMENT_LEFT,-1,15).x+26)
	var box:=tooltip_rect(p,width)
	_panel(box,GOLD)
	_line(box,msg,15)

func _draw() -> void:
	if not o: return
	if not o.active():
		var r:=entry_rect()
		if not r.has_area(): return
		if r.has_point(get_local_mouse_position()) and not o.job:
			_button(r,"果樹庭へ　Shiftで護衛同行",GOLD,true)
		else:
			_button(r,"果樹庭へ移動中…" if o.job else "R　琥珀の果樹庭へ　›",GOLD,not o.job)
		return
	_field_flags()
	_location()
	_crew()
	if o.hunt.danger():
		var action:="Q 助ける" if o.hunt._rescue_window() else "Q 迎撃"
		_button(WARD,"救助中" if o.hunt.helping else action,RUST,o.hunt.armed())
	_button(CHART,"M　戻す" if o.zoom==0 else "M　全景",MINT)
	_button(STOP,"退避中" if o.must_return() else "停止",CREAM)
	var tip:String=o.wild.choice(o)
	_guide(not tip.is_empty())
	if not tip:tip=o.hunt.hint()
	if not tip:tip=o.wild.hint(o)
	var note:String=o.message if o.clock<o.until else ""
	if o.must_return(): note="大けがをしたので、荷物を持って舟へ逃げています"
	elif not note and o.going_home: note="外周に向かって移動中　スペースで中断"
	if note.begins_with("胞子が濃い！") and (not o.wild._mist(o) or not o.spur_choice()):
		note=""
	if o.gathering>=0:
		var p:Vector2=o.plane.to_global(o.actor)
		draw_rect(Rect2(p+Vector2(-26,8),Vector2(52,5)),INK)
		draw_rect(Rect2(p+Vector2(-25,9),Vector2(50*o.gathering/o.PICK_TIME,3)),GOLD)
	var y:=90.0 if o.plane.to_global(o.actor).y>596 else 613.0
	var warning:String=o.hunt.warning()
	var shown:String=warning if warning else (note if note else tip)
	_bar(y,shown,RUST if warning else (GOLD if note else MINT))
	_hover(shown)
