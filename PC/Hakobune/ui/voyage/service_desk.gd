extends Control
## The yard is a view on the existing services. Non-binding comparisons use
## evaluate(). Only selecting an option calls quote(). TownUI still executes
## the one-use ticket and reports back the actual committed state.
const B:=preload("res://ui/voyage/brass.gd")
const FUEL:=GameData.Item.FUEL
const KIT:=GameData.Item.REPAIR_KIT
const PARTS:=[-1,GameData.Part.HULL,GameData.Part.DRIVE,GameData.Part.MACHINE]
const TITLES:=["燃料","車体","走行装置","加工設備"]
const SYMBOLS:=["fuel","hull","fix","work"]
const LINE:=Color("547377")
const PANEL:=Color("183541")
const FILL:=Color("70d6bc")
const BAR:=280.0
var ui
var town
var game
var rows:={}
var ticket:Panel
var icon:TextureRect
var heading:Label
var info:Label
var steps:Control
var again:Button
var less:Button
var more:Button
var maximum:Button
const Counter:=preload("res://ui/voyage/ticket_count.gd")
var spinner:Counter
var started:=false
var working:=false
var any_needed:=false
var any_option:=false
var route_fuel:=0.0

func build(owner,header:HBoxContainer) -> void:
	ui=owner
	town=ui.game.town
	game=ui.game
	# Like the journey map, use the present vehicle and voyage for the
	# estimate. The town is paused and repair/fuel receipts rebuild this view.
	route_fuel=game.quarry_town_loop.route_cost("c_quarry").fuel
	name="ServiceDesk"
	custom_minimum_size=Vector2(924,446)
	_header(header)
	_label(self,"今の量　／　耐久",Rect2(13,0,313,32),17,B.MUTED)
	_label(self,"お金で　最大%dずつ"%TownDB.SERVICE_UNIT,Rect2(339,0,270,32),17,B.MUTED,true)
	_label(self,"品物で　1つずつ",Rect2(619,0,294,32),17,B.MUTED,true)
	for i in PARTS.size():_make_row(i)
	_checkout()
	_idle()

func _label(box:Control,text:String,r:Rect2,px:=18,tint:=B.IVORY,center:=false) -> Label:
	var l:=B.text(text,px,tint)
	if center:l.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	B.put(box,l,r)
	return l

func _symbol(box:Control,key:String,r:Rect2) -> TextureRect:
	var t:=TextureRect.new()
	t.mouse_filter=MOUSE_FILTER_IGNORE
	t.texture=B.icon(key)
	t.texture_filter=TEXTURE_FILTER_NEAREST
	t.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	B.put(box,t,r)
	return t

func _header(header:HBoxContainer) -> void:
	header.add_theme_constant_override("separation",12)
	header.add_child(B.text("使える品",17,B.MUTED))
	for item in [FUEL,KIT]:
		var img:=_symbol(header,"",Rect2())
		img.texture=GameData.item_tex(item)
		img.custom_minimum_size=Vector2(36,36)
		var free:int=town.available(item)
		var total:int=game.storage.count_of(item)
		var title:=("燃料 %d個" if item==FUEL else "修理板 %d枚")%free
		if total>free:title+="（%d予約中）"%(total-free)
		header.add_child(B.text(title,18,B.IVORY if free>0 else B.GOLD))
	header.move_child(ui._room_back,-1)
	B.dress(ui._room_back,"back","plain")

func _part(p:int) -> String:
	return TITLES[PARTS.find(p)]

func _stock(p:int) -> int:
	return FUEL if p==-1 else KIT

func _level(p:int) -> float:
	return game.base.fuel if p==-1 else game.base.condition(p)

func _cap(p:int) -> float:
	return GameData.FUEL_CAP if p==-1 else 100.0

func _units(p:int) -> int:
	return maxi(1,ceili((_cap(p)-_level(p))/TownDB.SERVICE_UNIT))

static func level_text(v:float) -> String:
	return preload("res://ui/voyage/levels.gd").level_text(v)

func _bar(parent:Control,left:int,w:float,tint:Color) -> ColorRect:
	var c:=ColorRect.new()
	c.mouse_filter=MOUSE_FILTER_IGNORE
	c.color=tint
	B.put(parent,c,Rect2(left,40,w,9))
	return c

func _make_row(i:int) -> void:
	var p:int=PARTS[i]
	var v:=_level(p)
	var full:=v>=_cap(p)
	var held:bool=game.base.refuel_reserved if p==-1 else game.base.repair_reserved.has(p)
	var panel:=B.board(self,Rect2(0,34+i*63,924,57),LINE,PANEL)
	panel.name=["Fuel","Hull","Drive","Workshop"][i]
	_symbol(panel,SYMBOLS[i],Rect2(12,12,32,32))
	_label(panel,TITLES[i],Rect2(54,4,105,32),20)
	var score:=_label(panel,level_text(v)+" / %d"%_cap(p),Rect2(159,4,172,32),18,
		B.MINT if full else (B.ALERT if v<GameData.PART_BAD else B.IVORY))
	score.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
	_bar(panel,53,BAR,Color("071b24"))
	var after:=_bar(panel,53,0,B.GOLD)
	var current:=_bar(panel,53,BAR*v/_cap(p),B.ALERT if v<GameData.PART_BAD else FILL)
	for cut in [1,2,3]:
		_bar(panel,53+70*cut,2,Color("0a242f"))
	var left:=_choice(panel,"fuel_cash" if p==-1 else "repair_cash",p,Rect2(349,6,261,45))
	var right:=_choice(panel,"fuel_item" if p==-1 else "repair_item",p,Rect2(620,6,293,45))
	rows[p]={"panel":panel,"cash":left,"stock":right,"after":after,"current":current}
	if full or held:
		left.hide()
		right.hide()
		left.disabled=true
		right.disabled=true
		_symbol(panel,"time" if held else "check",Rect2(380,16,26,26))
		var status:="満タンです" if p==-1 else "修理は不要です"
		if held:status="仲間が給油を担当中です" if p==-1 else "仲間が修理を担当中です"
		_label(panel,status,Rect2(420,5,474,46),18,B.GOLD if held else B.MUTED)
		working=working or held
		return
	any_needed=true
	any_option=any_option or not left.disabled or not right.disabled

func _choice(row:Panel,action:String,p:int,rect:Rect2) -> Button:
	var q:Dictionary=town.evaluate(action,p,1)
	var label:="＋"+level_text(q.amount)
	if action.ends_with("cash"):
		if q.cost>town.credits:
			label+="　%d Cr（あと%d Cr）"%[q.cost,q.cost-town.credits]
		elif q.ok:label+="　%d Cr"%q.cost
		else:label=q.reason
	elif q.ok:label+=("　燃料 1個" if p==-1 else "　修理板 1枚")
	elif town.available(_stock(p))==0:
		label=("燃料" if p==-1 else "修理板")+("は予約中です" if game.storage.count_of(_stock(p))>0 else "がありません")
	else:label=q.reason
	var b:=B.button(label,"",ui.preview.bind(action,p),"sea",18)
	B.put(row,b,rect)
	b.disabled=not q.ok
	b.set_meta("unit",label)
	ui._action_buttons[b]=[action,p]
	return b

func _checkout() -> void:
	ticket=B.board(self,Rect2(0,289,924,156),LINE,Color("0c212d"))
	icon=_symbol(ticket,"fix",Rect2(14,11,30,30))
	heading=_label(ticket,"",Rect2(57,6,531,38),21,B.GOLD)
	ui._detail=_label(ticket,"",Rect2(18,45,569,40),18)
	info=_label(ticket,"",Rect2(18,90,567,50),17,B.MUTED)
	var how:=B.board(ticket,Rect2(596,13,311,129),LINE,PANEL)
	_label(how,"整備料金",Rect2(15,6,284,38),19,B.GOLD)
	_label(how,"%dあたり %d Cr"%[TownDB.SERVICE_UNIT,TownDB.SERVICE_PRICE],Rect2(15,44,284,36),20)
	_label(how,"料金は1 Cr単位で切り上げ",Rect2(15,80,284,38),17,B.MUTED)
	how.name="Prices"
	steps=Control.new()
	B.put(ticket,steps,Rect2(14,92,566,51))
	_label(steps,"回数",Rect2(3,0,59,48))
	less=B.button("−","",_step.bind(-1),"plain",22)
	less.name="Less"
	B.put(steps,less,Rect2(62,0,52,48))
	spinner=Counter.new()
	var edit:=spinner.get_line_edit()
	edit.add_theme_font_size_override("font_size",20)
	edit.add_theme_color_override("font_color",B.IVORY)
	B.put(steps,spinner,Rect2(124,0,98,48))
	ui._quantity=spinner
	more=B.button("＋","",_step.bind(1),"plain",20)
	more.name="More"
	B.put(steps,more,Rect2(231,0,52,48))
	maximum=B.button("上限まで","",_step.bind(0),"plain",18)
	B.put(steps,maximum,Rect2(292,0,167,48))
	spinner.recount.connect(_changed)
	spinner.needs_number.connect(_reject)
	ui._confirm=B.button("","check",ui.confirm,"gold",19)
	B.put(ticket,ui._confirm,Rect2(596,19,311,54))
	for k in ["normal","pressed","hover","hover_pressed","focus"]:
		ui._confirm.add_theme_color_override("icon_"+k+"_color",B.DARK)
	again=B.button("選び直す","back",_clear,"plain",18)
	B.put(ticket,again,Rect2(596,85,311,51))

func hint() -> String:
	if not started:
		if working:return "仲間の担当分はおまかせ。街を閉じると時間が進みます。"
		if not any_needed:return "旅の準備ができたら「街へ戻る」から「4つの採集地へ」を選ぼう。"
		if not any_option:return "市場で余った素材を売ると、整備に使うお金を用意できます。"
		if _level(-1)>=route_fuel*2.0:return "気になる場所のボタンを選ぼう。見積もりで、直る量と残るお金がわかります。"
	if started and ui._item!=-1:
		var reason:String={
			GameData.Part.HULL:"休んでも疲れが取れにくくなります。",
			GameData.Part.DRIVE:"走る速さが落ちます。",
			GameData.Part.MACHINE:"加工の速さが半分になります。",
		}[ui._item]
		return "%sの耐久が%dより低いと、%s"%[_part(ui._item),GameData.PART_BAD,reason]
	return "採集地までの燃料の目安　片道 約%.1f　往復 約%.1f　　帰りの分もあると安心です。"%[route_fuel,route_fuel*2.0]

func _describe(key:String,title:String,line:String,foot:String,tint:=B.GOLD) -> void:
	icon.texture=B.icon(key)
	heading.text=title
	heading.add_theme_color_override("font_color",tint)
	ui._detail.text=line
	info.text=foot
	if game.get_meta("guide_on",true):
		ui._area_hint.text=hint()
		ui._area_hint.tooltip_text=ui._area_hint.text

func _idle() -> void:
	started=false
	ticket.get_node("Prices").show()
	ui._confirm.hide()
	ui._confirm.disabled=true
	again.hide()
	steps.hide()
	spinner.editable=false
	info.show()
	_mark()
	if any_option:
		_describe("fix","どこを整備する？","お金か手持ちの品を選ぶと、どれだけ直るか見られます。","品物は少ししか使わなくても、1つ減ります。")
	elif any_needed:
		_describe("bell","今は整備できません","交易所で依頼をこなすとお金をもらえます。","市場では燃料と修理板を買えます。",B.ALERT)
	elif working:
		_describe("time","仲間が整備を担当中です","「街へ戻る」から舟の中へ。街を閉じると仕事が進みます。","ほかの仕事で使う分は、使える品に含みません。")
	else:
		_describe("check","満タンです。修理もいりません。","次の旅の準備は「街へ戻る」から。","燃料や修理板を予備に持っていくなら、市場で買えます。",B.MINT)

func _clear() -> void:
	ui.stop_clock()
	ui._action=""
	ui._item=-1
	ui._message=""
	spinner.set_count(1)
	_idle()

func _cash() -> bool:
	return started and ui._action.ends_with("cash")

func _step(change:int) -> void:
	if not _cash():return
	var limit:=_units(ui._item)
	spinner.set_count(limit if change==0 else clampi(int(spinner.value)+change,1,limit))
	preview(ui._action,ui._item)

func _changed()->void:
	if _cash() and ui._service==self:preview(ui._action,ui._item)

func _reject()->void:
	if not _cash() or ui._service!=self:return
	less.disabled=false
	more.disabled=false
	maximum.disabled=false
	ui.stop_clock()
	ui._confirm.disabled=true
	ui._confirm.text="回数を選び直そう"
	_describe("bell","回数を選び直そう","1～%d回の数字を入れるか、＋と−で選べます。"%_units(ui._item),"",B.ALERT)
	_mark()

func _mark() -> void:
	for p in PARTS:
		var row:Dictionary=rows[p]
		var here:bool=started and ui._item==p
		row.panel.add_theme_stylebox_override("panel",B.plate(Color("124846") if here else PANEL,B.MINT if here else LINE))
		row.after.size.x=0
		if here and ui._quote.get("ok",false):row.after.size.x=BAR*(_level(p)+float(ui._quote.amount))/_cap(p)
	for b in ui._action_buttons:
		var on:bool=started and ui._action_buttons[b]==[ui._action,ui._item]
		B.dress(b,"check" if on else "","on" if on else "sea",18)
		b.text=b.get_meta("unit")
		if on and _cash() and int(ui._quote.get("n",0))>1 and ui._quote.amount>0:
			b.text="＋%s　%d Cr"%[level_text(ui._quote.amount),ui._quote.cost]
		var part:int=ui._action_buttons[b][1]
		b.tooltip_text=("給油" if part==-1 else _part(part)+"を修理")+"　"+b.text

func preview(action:String,p:int) -> void:
	if action in ["fuel_cash","fuel_item"]:p=-1
	elif action not in ["repair_cash","repair_item"] or p not in GameData.Part.values():return
	if started and (action!=ui._action or p!=ui._item or spinner.invalid):spinner.set_count(1)
	started=true
	ui._action=action
	ui._item=p
	ui._message=""
	var cash:=_cash()
	var n:=int(spinner.value) if cash else 1
	var limit:=_units(p)
	ui._quote=town.quote(action,p,n)
	var q:Dictionary=ui._quote
	var ok:Button=ui._confirm
	ok.show()
	ok.disabled=not q.ok or n>limit
	again.show()
	var show_qty:bool=cash and _level(p)<_cap(p) and rows[p].cash.visible
	spinner.editable=show_qty
	steps.visible=show_qty
	info.visible=not show_qty
	ticket.get_node("Prices").hide()
	less.disabled=n<=1
	more.disabled=n>=limit
	maximum.disabled=n==limit
	maximum.text="満タンまで" if p==-1 else "耐久を100に"
	var verb:="給油" if p==-1 else _part(p)+"の修理"
	if show_qty and (n<1 or n>limit):
		ui.stop_clock()
		_mark()
		_describe("bell","回数を選び直そう","1～%d回まで選べます。お金や品物は減っていません。"%limit,"",B.ALERT)
		ok.text="回数を選び直そう"
		return
	_mark()
	if not q.ok:
		var issue:String=q.reason
		if q.cost>town.credits:
			issue="お金があと%d Cr必要です。"%int(q.cost-town.credits)
			if n>1:issue+="「−」で回数を減らせます。"
		_describe("bell",verb+"はできません",issue,"手持ちの品も確かめよう。",B.ALERT)
		ok.text="この方法ではできません"
		return
	var now:=_level(p)
	var title:="%s　%s → %s（＋%s）"%[verb,level_text(now),level_text(now+q.amount),level_text(q.amount)]
	if cash:
		_describe("fix",title,"お金　%d → %d Cr　　1回で最大%d回復"%[town.credits,town.credits-q.cost,TownDB.SERVICE_UNIT],"")
		ok.text="%d Crで%s"%[q.cost,"給油する" if p==-1 else _part(p)+"を直す"]
	else:
		var have:int=town.available(_stock(p))
		var label:="燃料" if p==-1 else "修理板"
		var unit:="個" if p==-1 else "枚"
		var nominal:float=TownDB.SERVICE_UNIT if p==-1 else GameData.REPAIR_AMOUNT
		var note:="お金は減りません。"
		if q.amount<nominal:note="上限までしか回復しません。残りは戻りません。"
		_describe("load",title,"使える%s　%d → %d%s"%[label,have,have-1,unit],note)
		ok.text="%sを1%s使う"%[label,unit]

func ready_to_pay() -> bool:
	if not started or ui._quote.is_empty() or ui._confirm.disabled:return false
	if not _cash():return true
	return spinner.matches(int(ui._quote.n))

func reading() -> Dictionary:
	var p:int=ui._item
	return {"part":p,"before":_level(p),"cash":_cash(),"money":town.credits,"available":town.available(_stock(p))}

func receipt(ok:bool,old:Dictionary) -> void:
	if not ok:
		_describe("bell","整備はしませんでした","仲間の予約や持ち物が変わりました。もう一度選んでください。","お金や品物は減っていません。",B.ALERT)
		return
	var p:int=old.part
	var now:=_level(p)
	var paid:="お金　%d → %d Cr"%[old.money,town.credits]
	if not old.cash:
		paid=("使える燃料　%d → %d個" if p==-1 else "使える修理板　%d → %d枚")%[old.available,town.available(_stock(p))]
	var title:="給油しました" if p==-1 else _part(p)+"を直しました"
	_describe("check",title+"　＋"+level_text(now-old.before),"%s　%s → %s　　%s"%[_part(p),level_text(old.before),level_text(now),paid],
		"別の場所も選べます。" if any_option else "「街へ戻る」で店を出られます。",B.MINT)
	var bar:ColorRect=rows[p].current
	var end:=bar.size.x
	bar.size.x=BAR*float(old.before)/_cap(p)
	rows[p].after.size.x=end
	var t:=create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	t.tween_property(bar,"size:x",end,.36).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
