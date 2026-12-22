extends RefCounted
## Running orders on the road. This view never creates an order on open.
## The existing production planner owns all priorities and reservations.
const B=preload("res://ui/voyage/brass.gd")
const ITEMS=GameData.Item
const TABS=["作り置き","道ばたの回収","狩りの依頼","積載","採取の道具"]
const SIGNS=["work","map","request","load","fix"]
const TIP=[
	"足りない品だけ、仲間に作ってもらおう。目標数は － と ＋ で決められます。",
	"停車した時、舟の近くで何を集める？　大きい数字を優先。谷などの自由探索は別に指示します。",
	"舟の外で狩る相手は、製作でほしい材料から選べます。ここで依頼を取り消せます。",
	"荷物の重さを見て、次の遠征にどれだけ積めるか確かめよう。",
	"仲間が使う道具と、倉庫にある道具のはたらきを比べよう。"
]
var game
var host
var box:Panel
var page:=0
var tabs:Array[Button]=[]
var body:Control
var rows:Dictionary={}
var note:Label
var info:Label
var specialist
var timer:=0.

class Fauna extends Control:
	var game
	var species:String
	var pose:=8
	func _draw() -> void:
		var fit:=minf(1.0,70./maxf(1,GameData.creature_height_px(species)))
		GameData.draw_creature(self,species,pose if preload("res://scripts/vista/road_fauna.gd").applies(self,species) else 0,Vector2(67,82),1,false,fit)

func setup(owner,root:Control)->void:
	host=owner
	game=owner.game
	box=B.board(root,Rect2(40,24,1200,672))
	var top:=B.text("舟の運営方針",26,B.GOLD)
	B.put(box,top,Rect2(24,12,260,45))
	B.put(box,B.text("設定はすぐ反映されます。舟の時間は進みます。",17,B.MUTED),Rect2(432,12,558,44))
	B.put(box,B.button("閉じる  P / Esc","back",host.close,"plain"),Rect2(987,12,190,44))
	for i in TABS.size():
		var tab:=B.button(TABS[i],SIGNS[i],_show.bind(i))
		B.put(box,tab,Rect2(22+233*i,70,224,46))
		tabs.append(tab)
	note=B.text("",18)
	B.put(box,note,Rect2(24,120,1150,41))
	info=B.text("",17,B.MUTED)
	B.put(box,info,Rect2(22,608,636,54))
	B.put(box,B.button("仲間の仕事","crew",_open.bind(0),"plain"),Rect2(662,614,163,44))
	B.put(box,B.button("持ち物","load",_open.bind(1),"plain"),Rect2(835,614,145,44))
	B.put(box,B.button("製作を開く","work",_open.bind(2)),Rect2(990,614,187,44))

func _open(which:int)->void:
	host.close()
	match which:
		0:game.detail.toggle()
		1:game.inventory_ui.open()
		2:
			var key:String=specialist.recipe_key() if page==4 and specialist!=null else ""
			if key!="":game.craft_ui.open_entry(key)
			else:game.craft_ui.open()

func open()->void:
	_show(page)

func _show(index:int)->void:
	if is_instance_valid(body):
		body.hide()
		body.queue_free()
	rows.clear()
	specialist=null
	page=index
	body=Control.new()
	body.clip_contents=true
	B.put(box,body,Rect2(22,161,1156,448))
	for i in tabs.size():
		B.dress(tabs[i],SIGNS[i],"gold" if i==page else "plain",19)
	note.text=TIP[page]
	info.text=[
		"注文・道具・街の依頼を残します。緊急の時は補給が先です。",
		"倉庫に空きを残します。すでに頼んだ目標や建設の分は別です。",
		"狩りを頼んでいない生き物は追いません。",
		"倉庫の中身は「持ち物」から整理できます。",
		"「装備を見る」で一人ずつ道具を持ち替えられます。"
	][page]
	match page:
		0:_stock_page()
		1:_gather_page()
		2:_hunt_page()
		_:
			specialist=preload("res://ui/voyage/policy_load.gd").new()
			specialist.mount(body,game,page==4)
	refresh()

func tick(seconds:float)->void:
	timer-=seconds
	if timer<=0.:
		refresh()

func refresh()->void:
	timer=.4
	match page:
		0:
			for it in rows:
				_update_stock(it,rows[it])
		1:
			for it in rows:_update_gather(it,rows[it])
		2:
			for animal in rows:_update_hunt(animal,rows[animal])
		_:
			if specialist!=null:specialist.refresh()

func _item(p:Control,it:int)->void:
	var portrait:=TextureRect.new()
	portrait.texture=GameData.item_tex(it)
	portrait.mouse_filter=Control.MOUSE_FILTER_IGNORE
	portrait.texture_filter=CanvasItem.TEXTURE_FILTER_NEAREST
	portrait.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	portrait.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	B.put(p,portrait,Rect2(18,12,60,60))
	B.put(p,B.text(ItemDB.name_of(it),23,B.GOLD),Rect2(91,13,177,39))

func _stock_page()->void:
	var i:=0
	for key in ProductionPlan.defaults():
		var it:int=key
		var target:int=game.refill_settings.get(it,ProductionPlan.defaults()[it]).target
		var p:=B.board(body,Rect2(i*388,0,379,446),Color("647e80"),Color("19323c"))
		_item(p,it)
		var status:=B.text("",18,B.MINT)
		B.put(p,status,Rect2(92,47,280,33))
		var stock:=B.text("",18)
		B.put(p,stock,Rect2(21,83,340,35))
		var track:=ColorRect.new()
		track.color=Color("0c1d27")
		B.put(p,track,Rect2(21,122,337,9))
		var fill:=ColorRect.new()
		fill.color=B.MINT
		B.put(track,fill,Rect2(0,0,0,9))
		B.put(p,B.text("目標数",18,B.MUTED),Rect2(21,145,86,47))
		var minus:=B.button("","minus",_change.bind(it,-1),"plain")
		var plus:=B.button("","plus",_change.bind(it,1),"plain")
		B.put(p,minus,Rect2(125,145,52,46))
		B.put(p,plus,Rect2(303,145,54,46))
		var amount:=SpinBox.new()
		amount.min_value=0
		amount.max_value=999
		amount.value=target
		amount.alignment=HORIZONTAL_ALIGNMENT_CENTER
		amount.name="StockTarget%d"%it
		var field:=amount.get_line_edit()
		field.add_theme_stylebox_override("normal",B.plate(B.DARK,Color("637881"),5))
		field.add_theme_stylebox_override("focus",B.plate(B.DARK,B.GOLD,5))
		field.add_theme_font_size_override("font_size",20)
		field.add_theme_color_override("font_color",B.IVORY)
		amount.value_changed.connect(_target.bind(it))
		B.put(p,amount,Rect2(186,145,107,46))
		var action:=B.button("","go",_toggle.bind(it))
		action.name="PolicyRefill%d"%it
		B.put(p,action,Rect2(21,206,336,48))
		var recipe:=B.text(_ingredients(it),17,B.MUTED)
		B.put(p,recipe,Rect2(21,265,343,86))
		var next:=B.text("",17)
		next.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
		B.put(p,next,Rect2(21,349,341,88))
		rows[it]={"action":action,"status":status,"stock":stock,"fill":fill,"amount":amount,"plus":plus,"minus":minus,"reason":next}
		i+=1

func _ingredients(item:int)->String:
	var names:=PackedStringArray()
	for r in ProductionPlan.refill_recipes():
		if r.out!=item:continue
		var needs:=PackedStringArray()
		for ingredient in r["in"]:
			needs.append("%s%d"%[ItemDB.name_of(ingredient),int(r["in"][ingredient])])
		names.append(" ＋ ".join(needs)+"  →  %d個"%r.n)
	return "\n".join(names)

func _write(item:int)->Dictionary:
	if not game.refill_settings.has(item):
		game.refill_settings[item]={"enabled":false,"target":int(rows[item].amount.value)}
	return game.refill_settings[item]

func _change(item:int,delta:int)->void:
	rows[item].amount.value+=delta

func _target(value:float,item:int)->void:
	var entry:=_write(item)
	entry.target=int(value)
	if value==0:entry.enabled=false
	_update_stock(item,rows[item])

func _toggle(item:int)->void:
	rows[item].amount.apply()
	var entry:=_write(item)
	entry.enabled=not entry.enabled and entry.target>0
	refresh()

func _update_stock(it:int,r:Dictionary)->void:
	var target:=int(r.amount.value)
	var enabled:bool=game.refill_settings.get(it,{}).get("enabled",false) and target>0
	var n:int=game.storage.count_of(it)
	var future:=ProductionPlan.future(game,it)+ProductionPlan.promised(game,it)
	var done:=ProductionPlan.finished(game,it)
	var underway:=maxi(0,future+done-n)
	r.stock.text="倉庫 %d　手元 %d　予定 %d"%[n,done-n,future]
	r.stock.tooltip_text="手元は仲間と作業場にある物です。予定には運搬前の完成品も含みます。"
	r.fill.size.x=337*clampf(float(n)/maxi(1,target),0.,1.)
	r.fill.color=B.MINT if enabled else Color("90a9ac")
	r.plus.disabled=target>=999
	r.minus.disabled=target<=0
	r.action.disabled=target==0
	r.action.text="作り置きをやめる" if enabled else "作り置きを始める"
	B.dress(r.action,"hold" if enabled else "go","plain" if enabled else "sea",19)
	r.status.text="自動で補充" if enabled else "お休み中"
	r.status.modulate=Color.WHITE if enabled else Color("b9c7c8")
	var msg:=""
	if target==0:
		msg="始めるには、目標数を1以上にしよう。"
	elif enabled:
		msg=_reason(it,n,target,done+future)
	elif underway>0:
		msg="すでに始めた仕事や手元にある分は、取り消しません。"
	else:
		msg={
			ITEMS.FOOD:"生肉を調理。2食ずつできるので、目標を1食こえることがあります。",
			ITEMS.FUEL:"脂肪、次に木材を使います。倉庫の燃料を仲間がタンクに運びます。",
			ITEMS.REPAIR_KIT:"上の順で、使える材料を選びます。鉄を使うには作業台が必要です。"
		}[it]
	r.reason.text=msg
	r.reason.add_theme_color_override("font_color",B.GOLD if enabled and n<target else B.IVORY)

func _reason(it:int,stock:int,target:int,total:int)->String:
	if stock>=target:return "目標に届きました。減ったらまた作ります。"
	if total>=target:
		if game.processor.all_output().has(it):return "完成！　作った物を仲間が倉庫に運びます。"
		if game.processor.pending_of(it)>0:return "製作中です。倉庫に届くと上の数が増えます。"
		if ProductionPlan.promised(game,it,true)>0:return "保留中の注文を含みます。「製作を開く」から再開できます。"
		if ProductionPlan.promised(game,it)>0:return "先に頼んだ注文を待っています。"
		if game.workshop_count(it)>0:return "作業台の分も数えています。必要なら持ち物を見よう。"
		if ProductionPlan.future(game,it)>0:return "すでに注文した分を待っています。"
		return "仲間が持っている分も数えています。"
	var protected:=""
	var urgent:=ProductionPlan.urgent(game,it)
	for recipe in ProductionPlan.refill_recipes():
		if recipe.out!=it or not ProductionPlan.ready(game,recipe):continue
		if not urgent and not ProductionPlan.spares_orders(game,recipe):
			protected=ProductionPlan.reserve_reason(game,recipe)
			continue
		if game.processor.free_slots()<=0:return "台が空くのを待っています。"
		var status:="急ぎで補給します。" if urgent else ""
		if not _staff(GameData.Job.HAUL):return "運ぶ人がいません。「仲間の仕事」で運搬を頼もう。"
		if not _staff(GameData.Job.PROCESS):return "加工する人がいません。「仲間の仕事」で加工を頼もう。"
		return status+"材料があります。仲間が空いたら運びます。"
	if not protected.is_empty():return protected
	var text:=ProductionPlan.refill_reason(game,it)
	var why:=text.get_slice(" / ",0).replace("積載満杯","荷物がいっぱいです").replace("不足 ","あと ")
	if why.contains("あと ") and it==ITEMS.FUEL and text.contains("薪の燃料"):
		return "脂肪か木材があと1個必要です。" if text.get_slice(" / ",1).contains("不足 木材1") else text.get_slice(" / ",1)
	return why

func _staff(job:int)->bool:
	for w in game.workers:
		if not w.away and not w.down and w.priorities.get(job,0)>0:return true
	return false


func _gather_page()->void:
	var i:=0
	for key in GameData.GROUND_ITEMS:
		var it:int=key
		var p:=B.board(body,Rect2(i*388,0,379,446),Color("647e80"),Color("19323c"))
		_item(p,it)
		var stored:=B.text("",18,B.MUTED)
		B.put(p,stored,Rect2(92,48,276,34))
		B.put(p,B.text("拾う順番　　0 は拾わない",18),Rect2(22,100,340,32))
		var choices:Array[Button]=[]
		for n in GameData.MAX_PRIORITY+1:
			var choice:=B.button(str(n),"",_gather.bind(it,n),"plain",21)
			B.put(p,choice,Rect2(20+57*n,145,51,52))
			choices.append(choice)
		var priority:=B.text("",19,B.GOLD)
		B.put(p,priority,Rect2(22,209,342,39))
		var region:=B.text("",18,B.MINT)
		B.put(p,region,Rect2(22,268,340,37))
		var how:=B.text("",18)
		how.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
		B.put(p,how,Rect2(22,306,337,118))
		rows[it]={"stored":stored,"priority":priority,"region":region,"hint":how,"choices":choices}
		i+=1
	info.text="木材と石は空きを%d％残します。注文などの不足分は別です。"%roundi(CargoDB.AUTO_GATHER_RESERVE_RATIO*100.)

func _gather(it:int,level:int)->void:
	game.gather_policy[it]=level
	_update_gather(it,rows[it])

func _update_gather(it:int,r:Dictionary)->void:
	var n:int=game.gather_policy.get(it,3)
	for j in r.choices.size():
		B.dress(r.choices[j],"","gold" if j==n else "plain",21)
	r.stored.text="倉庫に %d個"%game.storage.count_of(it)
	r.priority.text="優先度  %d / %d"%[n,GameData.MAX_PRIORITY] if n>0 else "自動の回収をお休み"
	if game.procurement_goals.has(it):
		r.priority.text="別に頼んだ目標が優先です"
	r.region.text="近くの採取場所"
	r.hint.text="停車したら、舟のそばを確認します。"
	if game.world.phase!="stopped":return
	var found=null
	for point in game.resources_root.get_children():
		if not point is GatherPoint or point.item!=it or point.position.x<60. or point.position.x>1250.:continue
		if not point.available() or not game.quarry.allowed_resource(point):continue
		if found==null or point.claimed_by!=null:found=point
		if point.claimed_by!=null:break
	if found==null:
		r.hint.text="今の停車位置に採取場所はありません。"
		return
	r.region.text="%s　残り %d"%[GatherDB.POINTS[found.kind]["name"],found.remaining]
	var hint:String=game.gather_point_hint(found)
	r.hint.text={
		"全体の採取優先が0":"数字を1以上にすると、また拾えます。",
		"採取可":"採れます。仲間が空いたら、近さと優先度で選びます。",
		"採取担当がいない":"「仲間の仕事」で、採取をだれかに頼もう。",
		"収納容量が満杯":"荷物がいっぱいです。積載を見てください。",
		"採取中":"仲間が向かっているか、すでに採っています。"
	}.get(hint,hint)

func _hunt_page()->void:
	var i:=0
	for species in GameData.CREATURES:
		var p:=B.board(body,Rect2(i%3*388,floori(i/3.)*228,379,218),Color("647e80"),Color("19323c"))
		var animal:=Fauna.new()
		animal.species=species
		animal.game=game
		animal.texture_filter=CanvasItem.TEXTURE_FILTER_NEAREST
		animal.mouse_filter=Control.MOUSE_FILTER_IGNORE
		B.put(p,animal,Rect2(4,6,136,90))
		B.put(p,B.text(GameData.CREATURES[species]["name"],22,B.GOLD),Rect2(148,9,216,41))
		var status:=B.text("",18)
		B.put(p,status,Rect2(148,52,220,41))
		var reward:=B.text("",17)
		B.put(p,reward,Rect2(16,97,351,45))
		var cancel:=B.button("この依頼を取り消す","back",_cancel_hunt.bind(species),"plain")
		B.put(p,cancel,Rect2(20,150,338,49))
		rows[species]={"portrait":animal,"cancel":cancel,"status":status,"reward":reward}
		i+=1

func _cancel_hunt(species:String)->void:
	if game.hunt_request_remaining(species)>0:
		game.cancel_hunt(species)
	refresh()

func _update_hunt(species:String,r:Dictionary)->void:
	var n:int=game.hunt_request_remaining(species)
	var beat:=int(Time.get_ticks_msec()/400.+GameData.CREATURES.keys().find(species)*3)%21
	var frame:=10 if beat==1 else 8+floori(beat/2.)%2
	if frame!=r.portrait.pose:
		r.portrait.pose=frame
		r.portrait.queue_redraw()
	r.reward.text=GameData.drops_text(species,game)
	r.cancel.disabled=n<=0
	r.status.text="依頼なし" if n<=0 else "あと %d体"%n
	r.status.add_theme_color_override("font_color",B.MUTED if n<=0 else B.MINT)
	if n>0 and not _staff(GameData.Job.HUNT):
		r.status.text+="　担当なし"
