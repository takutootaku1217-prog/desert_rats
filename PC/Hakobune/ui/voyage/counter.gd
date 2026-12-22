extends Control
## The station shows the real jobs from the same processor as the moving ship.
const Sign=preload("res://ui/voyage/brass.gd")
const Compare=preload("res://ui/craftdesk/comparison.gd")
const I=GameData.Item
var host
var game
var titles:={}
var offers:={}
var stamps:={}
var product:Label
var totals:Label
var hints:Label
var gap:Label

func _box(x:int,y:int,w:int,h:int):
	return Sign.board(self,Rect2(x,y,w,h),Color("47767a"),Color("193944"))

func _label(s:String,x:int,y:int,w:int,h:int,px:=18,c:=Sign.IVORY)->Label:
	var label:=Sign.text(s,px,c)
	label.clip_text=true
	label.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	Sign.put(self,label,Rect2(x,y,w,h))
	return label

func _button(s:String,icon:String,f:Callable,x:int,y:int,w:int,tone:="sea")->Button:
	var b:=Sign.button(s,icon,f,tone)
	b.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
	Sign.put(self,b,Rect2(x,y,w,44))
	return b

func setup(parent)->void:
	host=parent
	game=parent.game
	custom_minimum_size=Vector2(1168,632)
	_label("炉と運び方",4,0,262,44,28)
	host.feedback=_label("",242,2,511,40,18,Sign.GOLD)
	if game.get_meta("quarry_armor_trial",false):
		_button("鉄板のよろい","hull",parent.open_armor_goal,774,0,178).name="OpenArmorGoal"
	_button("加工場に戻る","back",parent.show_guide,964,0,204,"plain")
	host.inventory=_label("",4,52,1158,33,19)
	for k in ["furnace","workbench"]:
		var furnace:bool=k=="furnace"
		var x:=0 if furnace else 590
		_box(x,94,578,193)
		Sign.put(self,ItemWidgets.icon(I.IRON if furnace else I.PICKAXE,38),Rect2(x+14,106,38,38))
		titles[k]=_label("",x+68,105,258,38,22)
		stamps[k]=_label("",x+323,105,243,38,18,Sign.MINT)
		stamps[k].horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
		offers[k]=_label("",x+16,148,548,32,18,Sign.MINT)
		host.quotes[k]=_label("",x+16,187,546,32)
		host.actions[k]=_button("強化する","fix",parent._purchase.bind(k),x+16,229,171)
		if furnace:
			_button("鉄を作る","work",parent._open_recipe.bind("smelt"),x+199,229,157)
			_button("まとめて作る","work",parent._open_recipe.bind("smelt_batch"),x+368,229,194)
		else:
			_button("鉄製ピッケル","work",parent._open_recipe.bind("tool_pick"),x+199,229,181)
			host.basket=_button("棘よけ籠","work",parent._open_recipe.bind("thorn_creel"),x+392,229,170)
	_box(0,300,1168,184)
	_label("次の注文の受渡口",16,315,265,43,22)
	for id in ["original","warehouse"]:
		host.ports[id]=_button("","",parent._select_port.bind(id),293 if id=="original" else 490,312,185)
	_button("仲間の仕事を見る","inside",parent.gate.open_handoff_watch,897,312,254)
	host.handoff=_label("",16,365,1130,32,18,Sign.MUTED)
	product=_label("",16,404,580,32,19,Sign.GOLD)
	totals=_label("",598,404,550,32,19,Sign.MINT)
	host.last_order=_label("",16,441,1132,32)
	_box(0,497,1168,67)
	host.equipped=_label("",16,509,318,43,19)
	gap=_label("",343,509,331,43,17,Sign.MUTED)
	host.tools[I.HAMMER]=_button("石のピッケル","",parent._equip.bind(I.HAMMER),681,508,228)
	host.tools[I.PICKAXE]=_button("鉄製ピッケル","",parent._equip.bind(I.PICKAXE),921,508,230)
	hints=_label("石・木材・鉄鉱石は翡翠の谷で。お金は街の依頼や売り買いで集めよう。",4,582,772,44,18,Sign.MUTED)
	_button("旅を保存","save",_menu.bind("save"),782,581,175)
	host.resume=_button("続きから","back",_menu.bind("load"),969,581,199,"plain")

func _menu(action:String)->void:
	# Use the same confirmation flow as the quay. Never replace a trip in one click.
	game.save_ui.open()
	game.save_ui.ask(action)

func refresh()->void:
	var stock:Dictionary={}
	var held:=ProductionPlan.held_for_orders(game,true)
	for item in [I.STONE,I.WOOD,I.IRON_ORE,I.IRON]:
		stock[item]=maxi(0,AutoCraftGuard.available(game,item)-int(held.get(item,0)))
	host.inventory.text="倉庫　設備に使える数　　石 %d　　 木材 %d　　 鉄鉱石 %d　　 鉄 %d　　　 お金 %d Cr　　 燃料 %.1f" % [
		stock[I.STONE],stock[I.WOOD],stock[I.IRON_ORE],stock[I.IRON],game.town.credits,game.base.fuel]
	for k in titles:
		var st:Dictionary=game.quarry_upgrades.status(k)
		var ready:bool=st.level>=st.max_level
		var bill:="%s・%d Cr"%[host._counts(st.material_cost),st.credit_cost]
		titles[k].text="%s　Lv %d / %d"%[st.name,st.level,st.max_level]
		stamps[k].text="✓ 強化済み" if ready else ("強化できます" if st.ok else "条件を確認")
		stamps[k].add_theme_color_override("font_color",Sign.MINT if ready or st.ok else Sign.MUTED)
		offers[k].text=host._comparison(k)
		host.quotes[k].text=("支払済み　" if ready else "費用　")+bill
		if not st.ok and not ready:host.quotes[k].text+="　｜　"+str(st.reason)
		host.quotes[k].add_theme_color_override("font_color",Sign.IVORY if st.ok or ready else Sign.ALERT)
		host.actions[k].disabled=not st.ok
		host.actions[k].text="強化済み" if ready else "強化する"
		Sign.dress(host.actions[k],"check" if ready else "fix","gold" if st.ok else "plain")
	var selected:String=game.processing_handoff.selected_port
	for k in host.ports:
		host.ports[k].text=("作る場所のそば" if k=="original" else "倉庫のそば")
		Sign.dress(host.ports[k],"check" if selected==k else "","on" if selected==k else "plain")
	var r:=GameData.recipe_by_id("smelt").duplicate()
	var normal:Vector2=game.processor.station_point(r)
	r.handoff_port="warehouse"
	var alternate:Vector2=game.processor.handoff_point(r)
	var diff:float=absf(normal.x-game.storage.access_point().x)-absf(alternate.x-game.storage.access_point().x)
	var short:String="鉄を作るなら倉庫側で運ぶ道が短くなります。" if diff>1 and GameData.floor_of_y(normal.y)==GameData.floor_of_y(game.storage.access_point().y) else "倉庫側では部屋の入り口で材料を渡します。"
	host.handoff.text=short+"　すでに頼んだ分の場所は変わりません。"
	_record(game.processing_handoff.records)
	var worker:Worker=host.guided._miner()
	var current:int=worker.tools.get("mine",-1)
	host.equipped.text=worker.char_name+"　"+(ItemDB.name_of(current) if current>=0 else "谷の標準工具")
	gap.text=""
	for item in host.tools:
		var reason:=Compare.reason(game,worker,item)
		if game.tool_auto and current!=item:reason="仲間で「おまかせ」を解除"
		host.tools[item].disabled=not reason.is_empty()
		host.tools[item].tooltip_text=reason
		host.tools[item].text=ItemDB.name_of(item)+("　装備中" if current==item else "を使う")
		if not reason.is_empty() and current!=item and (item==I.PICKAXE or current==I.PICKAXE):
			gap.text="倉庫に"+ItemDB.name_of(item)+"がありません" if game.storage.count_of(item)<1 else reason
	gap.tooltip_text=gap.text
	host.resume.disabled=not host.TrialSave.exists(game)
	if host.resume.disabled:host.resume.text="保存がありません"
	else:host.resume.text="続きから"

func _record(rows:Dictionary)->void:
	if rows.is_empty():
		product.text="まだ注文はありません"
		totals.text=""
		host.last_order.text="仕事を頼むと、作る時間と運ぶ時間がここに出ます。"
		host.last_order.tooltip_text=""
		return
	var id:int=rows.keys().max()
	var group:Dictionary=game.processing_handoff.receipt_summary(id)
	var r:Dictionary=rows[group.focus]
	var label:String=GameData.recipe_by_id(r.recipe).get("name","注文")
	product.text="最近の注文　"+label+("　｜　倉庫側" if r.port=="warehouse" else "　｜　作る場所のそば")
	if group.quantity==0:
		totals.text="取り消しました　%d個"%group.cancelled
		host.last_order.text="この注文で使う予定だった材料は、ほかの仕事に使えます。"
		host.last_order.tooltip_text=""
		return
	totals.text="倉庫に届いた数　%d / %d"%[group.received,group.quantity]
	if group.duration>=0:totals.text+="　 注文から %.1f秒"%group.duration
	elif group.pending>0:totals.text+="　 途中です"
	if group.cancelled>0:totals.text+="　 取消 %d個"%group.cancelled
	var focus:="" if group.units==1 else ("作業中の1回　" if group.pending>0 else "最後の1回　")
	host.last_order.text=focus+"材料待ちと運搬 %s　　順番待ち %s　　作る %s　　倉庫へ運ぶ %s"%[
		host._elapsed(r,"accepted","materials"),host._elapsed(r,"materials","started"),
		host._elapsed(r,"started","finished"),host._elapsed(r,"finished","stored")]
	host.last_order.tooltip_text=focus+"手を動かした時間　%.2f秒\n順番待ちや、材料を運ぶ時間は含みません。"%r.active_work
