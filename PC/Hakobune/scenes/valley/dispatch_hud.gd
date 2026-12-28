extends "bag_hud.gd"
## Action strip is independent of the selected pilot. Orders use the marked scope.
const SCOPE := Rect2(22,603,100,43)
const WORK_KEYS := [Rect2(128,603,72,43),Rect2(206,603,78,43),Rect2(290,603,76,43)]
const GOAL := Rect2(372,603,108,43)
const ORDER_BAR := Rect2(22,603,458,43)
const MISSION := Rect2(22,168,311,66)
const GOAL_ROWS := ["旅支度　木材18・石6・鉄鉱石3","林で木を切る　木材12","近場の補給　木材6・石3","鉄の岩　鉄鉱石3","鉄の岩　鉄鉱石6"]
const GROVE_ROWS := [
	"籠の材料　舟側で結び蔓2",
	"外の林　広く赤実を探す　食料6",
	"近場の補給　木材6・石3",
	"巨樹のうろ　光る実・食料6を1人で運ぶ",
	"東の岩場　鉄鉱石6"
]
const TIDE_ROWS := [
	"島の支度　潮麻4・澄晶2　桟橋と刃の材料",
	"手前で刈り取り　潮麻4",
	"晶柱を採掘　澄晶2　磯靴＋鉄製ピッケル",
	"深層晶柱　澄晶3　澄晶刃で掘る",
	"浜の鉄の岩　鉄鉱石6　集荷箱で荷車便"
]
var planning := false

func mission_over(p:Vector2) -> bool:
	return not game.team.goal.is_empty() and Rect2(MISSION.position,Vector2(302,66 if game.team.reason else 38)).has_point(p)

const EXPLAIN := Rect2(849,603,134,43)
const WILD_CARD := Rect2(991,603,263,43)
const MAIN_ACTION := Rect2(350,20,416,54)
const VIEW_BACK := Rect2(350,20,118,54)
const VIEW_GO := Rect2(477,20,289,54)
const HELP_TOGGLE := Rect2(178,522,198,46)
const DISMISS := Rect2(730,522,152,46)
const CANCEL_JOB := Rect2(398,477,484,41)
const HARD_TIP:=Rect2(350,124,324,44)
func hard_available()->bool:
	return guide_enabled() and preview_index<0 and not (game.wind or game.tidal or game.grove or game.encounter.selected or game.returning or game.relay.active()) and game.team.goal.is_empty() and (game.iron_pick(game.worker) or game.iron_pick(game.encounter.job)) and game.resources.any(func(s):return s.art=="rich")
func show_hard():
	for rock in game.resources:
		if rock.art=="rich":
			_focus(rock,5)
			return

var preview_index:=-1
var marker
var former_zoom:int
var former_position:Vector2
var former_follow:bool
var problem:=""

func guide_enabled()->bool:
	return game.main!=null and game.main.get_meta("guide_on",true)

func _see_rect(row:Dictionary)->Rect2:
	return Rect2(178,row.rect.position.y,198,row.rect.size.y)

func leave_preview():
	if preview_index<0:return
	preview_index=-1
	marker=null
	game.zoom(former_zoom,game.SIZE*0.5,former_follow)
	game._pan(former_position)

func open_plan():
	leave_preview()
	game.direct.reset()
	choosing_site=false
	problem=""
	planning=true

func _peek(row:Dictionary):
	var o=game.team
	var pos:Vector2=game.controlled.actor
	var nearest:=INF
	marker=null
	# Only point out resources already offered on the public gathering list.
	for spot in game.resources:
		if not row.load.has(spot.item) or not o._matches(spot,spot.item,row.index==3 and (game.tidal or game.grove)):continue
		if o._prerequisite(spot):continue
		var distance:float=pos.distance_to(spot.pos)
		if distance<nearest:
			marker=spot
			nearest=distance
	if not marker:
		problem=row.locked if row.locked else "地面に残っていません。バッグや箱を確認しよう"
		return
	_focus(marker,row.index)

func _focus(spot,n:int):
	marker=spot
	former_zoom=game.zoom_index
	former_position=game.position
	former_follow=game.follow
	preview_index=n
	planning=false
	game.zoom(2,game.SIZE*0.5)
	game._pan(game.SIZE*0.5-marker.pos*game.scale)

func preview_hit(p:Vector2)->bool:
	if preview_index<0:return false
	if VIEW_BACK.has_point(p):
		open_plan()
	elif VIEW_GO.has_point(p):
		if preview_index==5:
			var rock=marker
			leave_preview()
			if game.resources.has(rock):game.relay.request(rock)
			else:game.notice("すでに採り終えました")
			return true
		var n:=preview_index
		open_plan()
		# Re-check availability, consent and merged rows after a live preview.
		for row in choices():
			if row.index==n and not row.load.is_empty():
				plan_hit(row.rect.get_center())
				break
	else:
		leave_preview()
	return true

func _headline():
	var o=game.team
	if hard_available():_button(HARD_TIP,"鉄製ピッケルで掘れる岩を見る",true)
	if preview_index>=0:
		if game.resources.has(marker):
			var p:Vector2=game.to_global(marker.pos-Vector2(0,18 if marker.hp else 3))
			draw_arc(p,35+sin(game.clock*5)*3,0,TAU,48,INK,7,true)
			draw_arc(p,35+sin(game.clock*5)*3,0,TAU,48,GOLD,4,true)
			var text:String=marker.title()
			var w:float=FONT.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,18).x
			var spot:=Vector2(clampf(p.x-w/2,30,1248-w),clampf(p.y+60,255,573))
			_panel(Rect2(spot-Vector2(10,25),Vector2(w+20,34)),INK,GOLD)
			_text(spot,text,18,CREAM)
		_button(VIEW_BACK,"‹ 戻る",false)
		var who:String=o.scope()
		if preview_index==5:who="仲間"
		_button(VIEW_GO,who+"に任せる",true)
	elif not o.goal.is_empty():
		var source:="うろから舟へ　" if o.hollow_order else "舟に届けた　"
		_button(MAIN_ACTION,source+o.progress().replace("鉱","鉄鉱石")+"  ›",false)
	elif game.relay.active():
		_button(MAIN_ACTION,"鉄鉱石　"+("一時停止中" if game.relay.paused else "お仕事中")+"　›",false)
	elif o.message:
		_button(MAIN_ACTION,"届けました！　次を選ぶ  ›",false)
	elif guide_enabled():
		_button(MAIN_ACTION,"集めるものを選ぶ　 ›",not hard_available())
	else:
		_button(MAIN_ACTION,"集めるものを選ぶ　 ›",false)

func plan_hit(p: Vector2) -> void:
	var o=game.team
	if HELP_TOGGLE.has_point(p):
		game.main.set_meta("guide_on",not guide_enabled())
		problem=""
		return
	if DISMISS.has_point(p) or not Rect2(151,103,755,490).has_point(p):
		planning=false
		return
	if CANCEL_JOB.has_point(p) and not o.goal.is_empty():
		o.begin(-1)
		planning=false
		return
	for row in choices():
		if _see_rect(row).has_point(p):
			_peek(row)
			return
		if row.rect.has_point(p):
			if row.load.is_empty():
				problem=row.locked if row.locked else "ここでは集め終わりました"
				return
			if not o.goal.is_empty(): o.begin(-1)
			o.begin(row.index,row.load)
			planning=false
			return


func _dispatch_press(p:Vector2) -> bool:
	if SCOPE.has_point(p):
		game.team.cycle()
		game.notice("対象　"+game.team.scope()+"　Shift＋顔で複数選択")
		return true
	if GOAL.has_point(p) or mission_over(p) or EXPLAIN.has_point(p) or (not game.encounter.selected and MAIN_ACTION.has_point(p)):
		open_plan()
		return true
	for i in 3:
		if WORK_KEYS[i].has_point(p):
			game.team.act(i)
			return true
	return false

func _dispatch_bar() -> void:
	var o=game.team
	_button(SCOPE,o.scope()+" ▼",false)
	var current: int = o.policy[0 if o.mask&1 else 1]
	if o.mask==3 and o.policy[0]!=o.policy[1]: current=-1
	for i in 3:
		_button(WORK_KEYS[i],["仕事","守る","逃げる"][i],current==i)
	_button(GOAL,"集める" if o.goal.is_empty() else "目標変更",not o.goal.is_empty())
	for i in 3:
		if WORK_KEYS[i].has_point(get_global_mouse_position()):
			var hint:String=["仕事に戻る　敵は追わず自衛","ネズ吉は近くへ応援　ニコは自衛","荷を保ち、選択した仲間を舟へ"][i]
			_panel(Rect2(22,562,338,36))
			_text(Vector2(35,585),hint,16,MINT)
	_button(EXPLAIN,"集め方  ?",false)
	if not o.goal.is_empty():
		var scope_label:String="全員" if o.enrolled==3 else o.who(0 if o.enrolled==1 else 1).label
		var reason:String=o.reason.replace("待機中","休み中").replace("閉塞","道がふさがった")
		_panel(Rect2(MISSION.position,Vector2(311,66 if reason else 38)),INK,GOLD if reason else MINT)
		_text(Vector2(34,193),scope_label+"　"+(o.progress() if game.encounter.selected else ("仕事が止まりました" if reason else "自動で集めています")),16,MINT)
		if reason:_text(Vector2(34,220),reason,14 if reason.length()>16 else 16,GOLD)
	if SCOPE.has_point(get_global_mouse_position()):
		_panel(Rect2(22,562,338,36))
		_text(Vector2(35,585),"押すと 全員 ／ 操作中の仲間 に切替",16,MINT)

func plan_row(i:int,proposal:Dictionary) -> String:
	var text:String=GROVE_ROWS[i] if game.grove else (TIDE_ROWS[i] if game.tidal else GOAL_ROWS[i])
	if game.tidal and i==3 and game.tip and not proposal.load.is_empty():
		text="深層晶柱　"+game.team.quantities(proposal.load)+"　澄晶刃を装着中"
	if game.grove and i==0 and proposal.load.has(game.WOOD):
		return "籠の材料　"+game.team.quantities(proposal.load)+"を舟へ"
	if not proposal.load.is_empty() and proposal.get("ticket",0)>0:
		var shortage:int=proposal.ticket-int(proposal.load.get(game.STONE,0))
		var suffix:="石の依頼込み" if shortage<=0 else "納品に石%d不足"%shortage
		return "旅支度　"+game.team.quantities(proposal.load)+"　"+suffix
	if i==4 and not proposal.load.is_empty():
		return "鉄鉱石%d　%s"%[proposal.load[game.ORE],game.relay.delivery_text()]
	if not proposal.partial:return text
	var label:=text.get_slice("　",0)
	if proposal.load.is_empty():return label+"　"+proposal.hint
	var why:String="残り分" if not proposal.hint else "今は"
	return label+"　"+why+"　"+game.team.quantities(proposal.load)

# Two formerly different quantities can become a single trip on a revisit.
# Share the whole hit area, including the gap between the old rows.
func choices() -> Array[Dictionary]:
	var rows:Array[Dictionary]=[]
	var o=game.team
	for i in GOAL_ROWS.size():
		var proposal:Dictionary=o.offer(i)
		var rect:=Rect2(398,205+i*54,484,46)
		var label:=plan_row(i,proposal)
		var active:bool=not o.goal.is_empty() and o.selected_row==i
		if not game.grove and not rows.is_empty() and not proposal.load.is_empty() and rows.back().load==proposal.load and not (game.tidal and i in [3,4]):
			var group:Dictionary=rows.back()
			group.rect=group.rect.merge(rect)
			group.active=group.active or active
			group.title="残り分を回収　"+o.quantities(proposal.load)
			if game.tidal and proposal.load.has(game.FLAX):
				group.hint="澄晶は"+(group.locked if group.locked else "回収済み")+"　手前の潮麻を集めます"
			elif game.tidal:
				group.hint="潮麻は回収済み。浅い晶柱を掘ります"
			elif proposal.load.has(game.ORE):
				group.hint=game.relay.delivery_text()+"　硬い岩は別指定"
			else:
				group.hint="今いる場所の残りを舟まで運びます"
			continue
		rows.append({"index":i,"rect":rect,"title":label,"load":proposal.load,
			"active":active,"hint":"","locked":proposal.hint})
	return rows

func _choice(row:Dictionary) -> void:
	var box:Rect2=row.rect
	if row.load.is_empty():
		_panel(box,Color("182b30"),Color("405555"))
		_text(box.position+Vector2(14,29),row.title,16,BAG_MUTED)
	elif row.hint.is_empty():
		_button(box,row.title,row.active)
	else:
		var hot:=box.has_point(get_global_mouse_position())
		_panel(box,GOLD if row.active else (Color("275350") if hot else INK),CREAM if hot else EDGE)
		var pos:Vector2=box.get_center()+Vector2(-213,-7)
		_text(pos,row.title,18,INK if row.active else CREAM)
		_text(pos+Vector2(0,30),row.hint,15,INK if row.active else MINT)

func _draw_plan() -> void:
	var o=game.team
	draw_rect(Rect2(0,0,1280,720),Color("081c22ad"))
	_panel(Rect2(151,103,755,490),INK,GOLD)
	_text(Vector2(178,146),"どれを集める？　　担当　"+o.scope(),24,GOLD)
	_text(Vector2(760,145),"時間停止中",17,MINT)
	_text(Vector2(178,183),"場所を見るだけ",17,MINT)
	var hint:="ここを押すと、仲間が集めて舟まで運びます"
	if not o.goal.is_empty():hint="押すと、今の目標から選んだ仕事に変わります"
	elif guide_enabled() and game.main.get_meta("pick_goal",false) and not (game.tidal or game.grove or game.wind):hint="ピッケルが目標　旅支度で木材と鉄鉱石を集めよう"
	_text(Vector2(398,183),hint,17,CREAM)
	for row in choices():
		var see:=_see_rect(row)
		if row.load.is_empty():
			_panel(see,Color("253b3b"))
			_text(see.get_center()+Vector2(-57,6),"今は集められません",14,BAG_MUTED)
		else:_button(see,"場所を見る",false)
		_choice(row)
		if guide_enabled() and row.index==0 and not game.grove and not game.tidal and not game.wind and not row.load.is_empty() and o.goal.is_empty():
			draw_rect(row.rect.grow(1),GOLD,false,2)
	if not o.goal.is_empty():
		_button(CANCEL_JOB,"次の仕事をやめる（今の分は続ける）",false)
	elif problem:
		_text(Vector2(178,505),problem,17,GOLD)
	else:
		_text(Vector2(178,505),"集める人を変えるには、戻って左下の「"+o.scope()+" ▼」を押そう",17,MINT)
	_button(HELP_TOGGLE,"案内を休む" if guide_enabled() else "案内を再開する",false)
	_button(DISMISS,"‹　戻る",false)
	_text(Vector2(397,551),"中ボタンドラッグで見回す　Esc で戻る",15,CREAM)
	game.climate.view.guide(self)
	if game.grove and game.creel:
		var tip:="うろを選ぶと、もう1人は木を切れる"
		if game.hollow.seen_at>=0:tip="リスの助けで　うろも24秒で再生"
		_panel(Rect2(924,559,332,34),INK,MINT)
		_text(Vector2(940,581),tip,16,MINT)
	if guide_enabled():
		_panel(Rect2(924,103,332,162),INK,MINT)
		_text(Vector2(944,137),"仲間に任せよう",20,MINT)
		_text(Vector2(944,171),"① 集めたいものを押す",17)
		_text(Vector2(944,204),"② 届けた数は上のバーで確認",17)
		_text(Vector2(944,237),"③ 左上の「舟へ戻る」で駅へ",17)

# The sandbar runs through y=604. Retain the stack count until the cart
# actually leaves the visible field; keep it off the controls even at zoom.
func _cargo_label(foot: Vector2) -> Rect2:
	if not Rect2(45,134,1190,516).has_point(foot): return Rect2()
	var at := foot+Vector2(-49,-44*game.scale.y-28)
	if (game.wind or game.tidal) and foot.y<270 and foot.x>965:
		at=foot+Vector2(-49,12)
	at.y=clampf(at.y,93,576)
	return Rect2(at,Vector2(99,23))

# Cargo on a cart is not the total load on its driver. This chip sits
# above the feet at all zooms, so keep it within the existing 99 px.
func cargo_text(person:String,kind:String,held:int,bag:int) -> String:
	if held<=0:return person+"　袋"+str(bag) if bag else ""
	if bag==0:return person+"　"+kind+str(held)
	var short_kind:="車" if kind=="荷車" else ("箱" if kind=="箱へ" else "手")
	return "%s %s%d 袋%d" % [person,short_kind,held,bag]


func cargo_font(title:String) -> int:
	return 12 if FONT.get_string_size(title,HORIZONTAL_ALIGNMENT_LEFT,-1,13).x>89 else 13


func _carriers() -> void:
	for i in 2:
		var j=game.team.who(i)
		var p:Vector2=game.to_global(j.actor)
		var tag:=_cargo_label(p)
		if not tag.has_area(): continue
		var cart:bool=j==game.relay.cart
		var kind:="荷車" if cart else ("箱へ" if j.held and game.relay.box_bound(j) else "荷")
		var title:=cargo_text(j.label,kind,j.held.amount if j.held else 0,game.packs[i].total())
		if not title:continue
		_panel(tag,INK,GOLD if cart else EDGE)
		_text(tag.position+Vector2(5,17),title,cargo_font(title),GOLD if cart else CREAM)
