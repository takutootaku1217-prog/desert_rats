extends Control
## The book and the purse use the same live Town ticket. Never use the
## SpinBox's last committed value to price the text currently being edited.
const B:=preload("res://ui/voyage/brass.gd")
const Goal:=preload("res://bridge/quarry_winch_goal.gd")
const Counter:=preload("res://ui/voyage/ticket_count.gd")
const I:=GameData.Item
var ui
var game
var town
var sale:bool
var spinner:Counter
var qty_row:Control
var title:Label
var message:Label
var order:Button
var less:Button
var more:Button
var held:=PackedStringArray()
var prices:Dictionary

func build(owner,header:HBoxContainer) -> void:
	ui=owner
	game=ui.game
	town=game.town
	sale=ui._market_mode=="sell"
	name="MarketDesk"
	custom_minimum_size=Vector2(924,446)
	prices=town.market_prices(ui._market_mode)
	header.add_theme_constant_override("separation",12)
	for mode in ["buy","sell"]:
		var on:bool=mode==ui._market_mode
		var b:=B.button(("✓  " if on else "")+("売る" if mode=="sell" else "買う"),"",ui.select_market_tab.bind(mode),"on" if on else "plain",20)
		b.name="MarketSellTab" if mode=="sell" else "MarketBuyTab"
		b.icon=GameData.tex("res://assets/ui/market_%s.svg"%mode)
		b.expand_icon=true
		b.add_theme_constant_override("icon_max_width",30)
		b.custom_minimum_size.x=159
		header.add_child(b)
		ui._market_tabs.append(b)
	header.add_child(B.text("  積載 %d / %d  "%[game.storage.current_weight(),game.storage.max_weight()],18,B.MUTED))
	header.move_child(ui._room_back,-1)
	B.dress(ui._room_back,"back","plain")
	_catalog()
	_cart()
	if ui._message!="":
		receipt(true)
	elif ui._market_items.is_empty():
		_describe("今は売れるものがありません","翡翠の谷で木材や石を集めて、仲間が舟に届けたらまた来よう。",B.IVORY)
	else:
		_describe("売りたいものを選ぼう" if sale else "買いたいものを選ぼう","個数を選ぶと、倉庫の数とお金がどう変わるかわかります。",B.IVORY)

func _label(parent:Control,s:String,r:Rect2,px:=18,tint:=B.IVORY)->Label:
	var l:=B.text(s,px,tint)
	B.put(parent,l,r)
	return l

func _catalog() -> void:
	var notes:="1個の値段です。使い道や合計は、商品を選んで確かめよう。"
	if sale:
		notes="仕事や道具の分を残して、余ったものを売れます。"
		var free:int=town.available(I.STONE)
		var stone:=B.button("売れる石を選ぶ　%d個"%mini(free,99) if free>0 else "売れる石はありません","",ui._preview_surplus_stone,"plain",17)
		stone.disabled=free<1
		B.put(self,stone,Rect2(685,1,238,44))
	_label(self,notes,Rect2(4,1,678,44),18,B.MUTED)
	var goods:=prices.keys()
	if not sale:goods.append(I.RECOVERY_WINCH)
	for it in goods:
		var free:int=town.available(it)
		var count:int=game.storage.count_of(it)
		if sale and count>free:held.append("%s%d"%[ItemDB.name_of(it),count-free])
		if sale and free<1:continue
		var i:int=ui._market_items.size()
		var code:String=ui._market_mode
		var label:String
		var unique:bool=it==I.RECOVERY_WINCH
		if unique:
			var entry:=_winch()
			code=entry[0]
			label=entry[1]
		else:
			label="%s   %d Cr"%[ItemDB.name_of(it),prices[it]]
			if sale:label+="   売れる数 %d"%free
		var b:=B.button(label,"",_pick.bind(code,it),"sea",17 if sale or unique else 19)
		b.icon=GameData.item_tex(it)
		b.expand_icon=true
		b.add_theme_constant_override("icon_max_width",34 if sale else 44)
		if unique:
			b.name="RecoveryWinch"
			b.disabled=code==""
		if b.disabled:b.tooltip_text="すでに所持しています。倉庫にあるときに装備できます。"
		var h:=46 if sale else 79
		var row:=floori(i/3.0)
		B.put(self,b,Rect2((i%3)*310,51+row*(h+6),302,h))
		var tick:=_label(b,"✓",Rect2(273,(h-30)*.5,25,30),18,B.IVORY)
		tick.name="Chosen"
		tick.hide()
		ui._market_items.append(it)
		ui._market_buttons.append(b)
	if not sale:
		_label(self,"買ったものは舟の倉庫へ。燃料や修理板を使うときは「給油と修理」へ。",Rect2(4,218,915,36),17,B.MUTED)
	elif ui._market_items.is_empty():
		_label(self,"取り置き中　"+"・".join(held) if not held.is_empty() else "売り物は、舟に届いた素材から選べます。",Rect2(15,94,897,75),19,B.GOLD).autowrap_mode=TextServer.AUTOWRAP_WORD_SMART

func _winch()->Array:
	match town.winch_location():
		"warehouse":return ["equip_winch","回収ウインチを装備"]
		"equipped":
			if VehicleLoadout.towing(game.base.vehicle_loadout):return ["release_trailer","荷台を切り離す"]
			return ["remove_winch","回収ウインチを外す"]
		"elsewhere":return ["","回収ウインチ　倉庫の外"]
	return ["buy_winch","ウインチ  %d Cr＋鉄鉱石%d個"%[TownDB.WINCH_PRICE,TownDB.WINCH_ORE]]


func _cart()->void:
	qty_row=Control.new()
	B.put(self,qty_row,Rect2(0,264,924,46))
	_label(qty_row,"個数",Rect2(6,0,62,46),20)
	spinner=Counter.new()
	var edit:=spinner.get_line_edit()
	edit.add_theme_font_size_override("font_size",21)
	B.put(qty_row,spinner,Rect2(130,0,116,46))
	ui._quantity=spinner
	less=B.button("−","",_step.bind(-1),"plain",21)
	more=B.button("＋","",_step.bind(1),"plain",21)
	less.name="Less"
	more.name="More"
	B.put(qty_row,less,Rect2(63,0,57,46))
	B.put(qty_row,more,Rect2(256,0,57,46))
	spinner.recount.connect(_changed)
	spinner.needs_number.connect(_reject)
	for r in [[0,"1個に戻す",338,139],[5,"＋5",486,86],[10,"＋10",581,92],[-1,"売れる分",683,239]]:
		if r[0]<0 and not sale:continue
		var b:=B.button(r[1],"",_batch.bind(r[0]),"plain",18)
		b.set_meta("batch",r[0])
		B.put(qty_row,b,Rect2(r[2],0,r[3],46))
		ui._batches.append(b)
	var card:=B.board(self,Rect2(0,318,924,123),Color("547377"),Color("183541"))
	title=_label(card,"",Rect2(14,5,891,35),20)
	message=_label(card,"",Rect2(14,41,572,75),17,B.MUTED)
	message.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	ui._detail=message
	order=B.button("商品を選ぼう","check",ui.confirm,"gold",18)
	B.put(card,order,Rect2(600,48,308,60))
	for state in ["normal","pressed","hover","hover_pressed","focus"]:
		order.add_theme_color_override("icon_"+state+"_color",B.DARK)
	ui._confirm=order
	order.disabled=true
	_steps(false)

func _describe(top:String,note:String,tint:Color)->void:
	title.text=top
	title.add_theme_color_override("font_color",tint)
	message.text=note

func receipt(ok:bool)->void:
	order.disabled=true
	order.text="次の商品を選ぼう"
	if ok:
		_describe("取引ができました",ui._message,B.MINT)
	else:
		_describe("取引はしていません","お金や使える数が変わりました。商品をもう一度選んでください。",B.ALERT)

func _pick(action:String,item:int)->void:
	if not _active() or action.is_empty():return
	if spinner.invalid or (ui._item>=0 and ui._item!=item):
		spinner.set_count(1)
	preview(action,item)

func _active()->bool:
	return ui._market==self and ui.is_open() and ui._selection=="market" and ui._panel.visible

func _steps(active:bool)->void:
	spinner.editable=active
	var n:=int(spinner.value)
	var cap:int=ui._sale_cap() if active else 1
	less.disabled=not active or (not spinner.invalid and n<=1)
	more.disabled=not active or (not spinner.invalid and n>=cap)
	for b in ui._batches:
		var step:int=b.get_meta("batch")
		b.disabled=not active or (not spinner.invalid and ((step==0 and n==1) or (step>0 and n>=cap) or (step<0 and n==cap)))
		if step<0:b.text="売れる分　%d個"%cap if active else "売れる分"
		b.tooltip_text="一度に選べるのは99個までです。" if active else "個数を選べる商品を先に選んでください。"

func _step(delta:int)->void:
	if not _active() or not spinner.editable:return
	spinner.set_count(1 if spinner.invalid else clampi(int(spinner.value)+delta,1,maxi(1,ui._sale_cap())))
	preview(ui._action,ui._item)

func _batch(step:int)->void:
	if not _active() or not spinner.editable:return
	if spinner.invalid:spinner.set_count(1)
	ui._choose_amount(step)

func _changed()->void:
	if _active():preview(ui._action,ui._item)

func _digits(text:String)->bool:
	return Counter.valid_number(text)

func _reject()->void:
	if not _active():return
	spinner.invalid=true
	ui.stop_clock()
	order.disabled=true
	order.text="個数を選び直そう"
	_describe("個数を確認してください","1～99の数字を入れるか、「1個に戻す」でやり直せます。",B.ALERT)
	_steps(true)

func ready_to_pay()->bool:
	if not _active() or order.disabled or not ui._quote.get("ok",false):return false
	if ui._quote.item!=ui._item or ui._action!=ui._quote.action:return false
	return not spinner.editable or spinner.matches(int(ui._quote.n))


func preview(action:String,it:int)->void:
	if not _active():return
	ui._action=action
	ui._item=it
	var goods:=action in ["buy","sell"]
	if not goods:spinner.set_count(1)
	_steps(goods)
	var n:=int(spinner.value)
	if goods and (n<1 or spinner.invalid):
		_reject()
		return
	for i in ui._market_items.size():
		var b:Button=ui._market_buttons[i]
		var id:int=ui._market_items[i]
		B.dress(b,"","on" if id==it else "sea",17 if sale or id==I.RECOVERY_WINCH else 19)
		b.icon=GameData.item_tex(id)
		b.get_node("Chosen").visible=id==it
	var q:Dictionary=town.quote(action,it,n)
	ui._quote=q
	order.disabled=not q.ok
	if not goods:
		var title_by_action:={"equip_winch":"回収ウインチを装備","remove_winch":"回収ウインチを外す","release_trailer":"荷台を切り離す","buy_winch":"回収ウインチを1台買う"}
		var label:String=title_by_action[action]
		order.text=label if q.ok else "今はできません"
		var detail:String=q.text if q.ok else q.reason
		if action=="buy_winch" and not q.ok and q.reason.contains("購入に必要"):
			detail="購入に必要　鉄鉱石 %d / %d個・お金 %d / %d Cr\n鉄鉱石は翡翠の谷で集められます。"%[town.available(I.IRON_ORE),TownDB.WINCH_ORE,town.credits,TownDB.WINCH_PRICE]
		_describe("旧採石場で荷台をつなぐと積載 ＋%d　　ウインチの重さ %d"%[VehicleLoadout.TOW_GAIN,CargoDB.size_of(it)],detail,B.GOLD)
		return
	var count:int=game.storage.count_of(it)
	var free:int=town.available(it)
	var item:=ItemDB.name_of(it)
	var cost:int=absi(q.cost)
	var cash:int=town.credits
	if not q.ok:
		var why:String=q.reason
		if sale and n>free:
			why="%d個まで売れます。倉庫の%d個から仕事や道具に%d個残します。"%[free,count,count-free]
		elif not sale and q.reason.contains("積載"):
			why="舟にのるのはあと%d個です。先に余った素材を売ると軽くなります。"%game.storage.free_for(it)
		elif q.cost>cash:
			why="お金があと%d Cr必要です。交易所で依頼をこなすか、余ったものを売ろう。"%(q.cost-cash)
		_describe("%s　%d個 × %d Cr　　合計 %d Cr　　持っているお金 %d Cr"%[item,n,prices[it],cost,cash],why,B.GOLD)
		order.text="今は売れません" if sale else "今は買えません"
		return
	var info:="1個の重さ %d"%CargoDB.size_of(it)
	if sale:
		info="仕事や道具に残す分 %d個　　売れる分 %d個"%[count-free,free]
		if it==I.IRON_ORE and town.winch_location()=="unowned":
			info+="\n"+Goal.sale_text(free,cash,n,cost)
		elif it in NpcFuelFacility.MATERIALS and not game.world.npc_service.restored():
			var remaining:int=game.warehouse_discard_available(it)-n
			var need:int=NpcFuelFacility.MATERIALS[it]
			info+="\n旧給油所の修理用　%s %d / %d個%s"%[item,remaining,need,"（あと%d個）"%(need-remaining) if remaining<need else ""]
		elif it in TownDB.TIDE_SURPLUS:
			info+="\n澄晶刃や浮桟橋の材料も残します。"
	else:
		info+="　　"+str({I.MEAT:"厨房で調理すると仲間の食事になります。",I.MACHINE_PARTS:"廃工場で運搬ロボットを直す部品です。",I.FOOD:"お腹がすいた仲間が食堂で食べます。",I.FUEL:"走行に必要な燃料。タンクには給油して入れます。",I.REPAIR_KIT:"舟の傷んだところを直せます。"}.get(it,""))
	var final_n:=count-n if sale else count+n
	order.text="%d個売る　＋%d Cr"%[n,cost] if sale else "%d個買う　−%d Cr"%[n,cost]
	_describe("%s　%d個 × %d Cr　　倉庫 %d → %d個　　お金 %d → %d Cr"%[item,n,prices[it],count,final_n,cash,cash-int(q.cost)],info,B.IVORY)
