extends Panel
## 食卓を映したまま1人に相談。状態・席・手荷物は仲間AIだけが更新する。
const B=preload("res://ui/voyage/brass.gd")
const Galley=preload("res://scripts/galley/service.gd")
const Side=preload("res://scripts/crew_side.gd")
var rooms
var rows:Array=[]
var summary:Label
var page:=0
var paging:Button

func setup(owner_card)->void:
	rooms=owner_card
	mouse_filter=MOUSE_FILTER_STOP
	add_theme_stylebox_override("panel",B.plate(Color("102632"),B.EDGE,4))
	summary=B.text("",19,B.GOLD)
	B.put(self,summary,Rect2(15,8,240,38))
	B.put(self,B.button("戻る","back",hide,"plain",17),Rect2(286,7,118,44))
	paging=B.button("次へ","",_turn,"plain",16)
	B.put(self,paging,Rect2(202,7,74,44))
	for i in 3:
		var y:=61+i*83
		var pic:=TextureRect.new()
		pic.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
		pic.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		pic.texture_filter=CanvasItem.TEXTURE_FILTER_NEAREST
		pic.mouse_filter=MOUSE_FILTER_IGNORE
		B.put(self,pic,Rect2(10,y,57,60))
		var head:=B.text("",18,B.IVORY)
		var body:=B.text("",16,B.MUTED)
		for l in [head,body]:
			l.clip_text=true
			l.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
		B.put(self,head,Rect2(72,y,185,32))
		B.put(self,body,Rect2(72,y+32,187,29))
		var key:=B.button("","",_choose.bind(i),"sea",18)
		B.put(self,key,Rect2(262,y+8,142,46))
		rows.append({"key":key,"pic":pic,"head":head,"body":body,"worker":null,"cancel":false})
	hide()

func open()->void:
	page=0
	show()
	refresh()

func _turn()->void:
	page=(page+1)%maxi(1,ceili(rooms._g.workers.size()/3.0))
	refresh()

func _reason(w)->String:
	var reason:String=w.ai.life_action_reason("eat")
	if not reason:return "待機中" if w.ai.return_request else w.ai.status_text()
	if w.away:return "遠征中"
	if w.down:return "動けません"
	if w.hunger>=CrewStatusDB.MAX_HUNGER:return "おなかいっぱい"
	if w.ai.life_request!="":return "休憩の予定あり"
	if w.ai.eat_wait>0:return "もうすぐ頼めます"
	if rooms._g.food_for_eating()<=0:return "使える食料がない"
	return reason

func _meal_status(w)->String:
	if w.ai.life_request=="eat":
		return "待機をやめたら食事" if w.ai.return_request else "食事を頼みました"
	if w.ai.state==CharacterAI.State.EAT and w.position.is_equal_approx(w.target):
		return "その場で食事中" if Galley.seat_of(w).is_empty() else "食堂で食事中"
	return w.ai.status_text()

func refresh()->void:
	if not visible:return
	var g=rooms._g
	paging.visible=g.workers.size()>3
	summary.text="食事　使える分 %d食"%g.food_for_eating()
	for i in rows.size():
		var r:Dictionary=rows[i]
		var idx:=i+page*3
		var btn:Button=r.key
		if btn.button_pressed:continue
		for element in [btn,r.pic,r.head,r.body]:element.visible=idx<g.workers.size()
		if idx>=g.workers.size():
			r.worker=null
			continue
		var w=g.workers[idx]
		var undo:bool=w.ai.can_cancel_meal()
		r.worker=w
		r.cancel=undo
		r.pic.texture=Side.portrait(w,w.mental)
		var fullness:=floori(w.hunger)
		r.head.text="%s　満腹 %d"%[w.char_name,fullness]
		r.body.text=_meal_status(w) if undo else _reason(w)
		var why:String=w.ai.life_action_reason("eat") if not undo else ("遠征中" if w.away else "")
		btn.text="取り消す" if undo else "食事を頼む"
		btn.disabled=not why.is_empty()
		btn.tooltip_text=why if why else ("食べ終わる前なら1食を使いません。" if undo else "荷物を届けてから。満席のときはその場で食べます。")
		B.dress(btn,"back" if undo else "request","plain" if undo else "sea",17)

func _choose(i:int)->void:
	if not is_visible_in_tree():return
	var r:Dictionary=rows[i]
	if r.key.disabled or not is_instance_valid(r.worker):return
	var w=r.worker
	var index:int=rooms._g.workers.find(w)
	# No reversal on a late click between completion, a full table and rest.
	if index<0 or w.away or w.ai.can_cancel_meal()!=r.cancel:
		refresh()
		return
	hide()
	if r.cancel:rooms._cancel_meal(w,true)
	else:rooms._life(index,"eat")
