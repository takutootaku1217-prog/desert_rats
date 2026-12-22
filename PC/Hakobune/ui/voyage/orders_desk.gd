extends Control
## Two fixed-size, repeatable supply requests. The town keeps the only live
## quote. Viewing another offer invalidates the previous one, never buys it.
const B := preload("res://ui/voyage/brass.gd")
const I := GameData.Item
const ITEMS := [I.WOOD,I.STONE]
const LINE := Color("547377")
const CARD := Color("183541")
const CHOSEN := Color("124846")
var ui
var game
var town
var cards := {}
var heading: Label
var seal: TextureRect
var counter: Panel
var uses: Control
var rethink: Button
var guided := false
var taken := false

func build(owner) -> void:
	ui=owner
	game=ui.game
	town=game.town
	guided=game.get_meta("guide_on",true)
	taken=town.supply=="accepted"
	name="SupplyDesk"
	custom_minimum_size=Vector2(924,446)
	_ticket(I.WOOD,0)
	_ticket(I.STONE,470)
	var route=game.quarry_town_loop
	_sprite(self,GameData.item_tex(I.HAMMER),Rect2(13,267,34,34))
	_caption(self,"石のピッケル用に木材%d個と石%d個を先に残します。ほかの仕事に使う分も渡せません。"%[
		route.reserve_for(I.WOOD),route.reserve_for(I.STONE)],Rect2(55,264,862,40),17,B.MUTED)
	counter=B.board(self,Rect2(0,307,924,138),LINE,Color("0c212d"))
	seal=_sprite(counter,B.icon("request"),Rect2(17,17,32,32))
	heading=_caption(counter,"",Rect2(60,13,506,40),22,B.GOLD)
	ui._detail=_caption(counter,"",Rect2(23,53,533,70),18,B.IVORY)
	ui._detail.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	uses=Control.new()
	B.put(counter,uses,Rect2(571,11,330,116))
	_line(uses,Rect2(0,6,2,104))
	_caption(uses,"お礼の使い道",Rect2(28,2,298,34),18,B.GOLD)
	var prices:Dictionary=town.market_prices("buy")
	for i in 2:
		var item:int=[I.FOOD,I.FUEL][i]
		_sprite(uses,GameData.item_tex(item),Rect2(28,39+i*36,35,35))
		_caption(uses,"市場で%s 1個"%ItemDB.name_of(item),Rect2(72,39+i*36,158,34),17,B.MUTED)
		_caption(uses,"%d Cr"%prices[item],Rect2(231,39+i*36,94,34),20,B.IVORY,HORIZONTAL_ALIGNMENT_RIGHT)
	ui._confirm=B.button("","check",ui.confirm,"gold",19)
	B.put(counter,ui._confirm,Rect2(577,14,330,52))
	rethink=B.button("選び直す","back",_reset,"plain")
	B.put(counter,rethink,Rect2(577,76,330,46))
	_rest()

func _caption(parent:Control,caption:String,box:Rect2,px:int,tint:Color,align:=HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var l:=B.text(caption,px,tint)
	l.horizontal_alignment=align
	B.put(parent,l,box)
	return l

func _sprite(parent:Control,art:Texture2D,box:Rect2) -> TextureRect:
	var icon:=TextureRect.new()
	icon.texture=art
	icon.texture_filter=TEXTURE_FILTER_NEAREST
	icon.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.mouse_filter=MOUSE_FILTER_IGNORE
	B.put(parent,icon,box)
	return icon

func _line(parent:Control,box:Rect2,tint:=LINE) -> void:
	var line:=ColorRect.new()
	line.mouse_filter=MOUSE_FILTER_IGNORE
	line.color=tint
	B.put(parent,line,box)

func _button(panel:Panel,label:String,action:String,item:int,box:Rect2) -> Button:
	var b:=B.button(label,"",ui.preview.bind(action,item),"sea",19)
	B.put(panel,b,box)
	ui._action_buttons[b]=[action,item]
	return b

func _ticket(item:int,x:int) -> void:
	var current:bool=taken and town.supply_item==item
	var offer:Dictionary=TownDB.SUPPLY_OFFERS[item]
	var needed:int=town.supply_count if current else offer.count
	var thanks:int=town.supply_reward if current else offer.reward
	var total:int=game.storage.count_of(item)
	var free:int=town.available(item)
	var missing:int=game.quarry_town_loop.supply_gap(item,needed)
	var kind:=ItemDB.name_of(item)
	var p:=B.board(self,Rect2(x,0,454,262),LINE,CARD)
	p.name="Wood" if item==I.WOOD else "Stone"
	cards[item]=p
	# These two inventory sprites are opaque. Their dark backgrounds sit
	# inside a small socket even when the rest of the ticket lights up.
	var socket:=B.board(p,Rect2(14,7,71,71),B.EDGE,Color("252c37"))
	socket.mouse_filter=MOUSE_FILTER_IGNORE
	_sprite(socket,GameData.item_tex(item),Rect2(3,3,65,65))
	_caption(p,"%s　%d個"%[kind,needed],Rect2(96,8,167,39),24,B.IVORY)
	_caption(p,"お礼  ＋%d Cr"%thanks,Rect2(260,8,173,39),22,B.GOLD,HORIZONTAL_ALIGNMENT_RIGHT)
	var price:int=town.market_prices("sell")[item]*needed
	_caption(p,"同じ数を市場で売ると %d Cr"%price,Rect2(97,45,332,30),17,B.MUTED)
	_line(p,Rect2(18,82,418,2))
	# Subtract from real stock, never add a recipe's reserve to a queue
	# reservation that already includes that same pick.
	var columns:=[total,total-free,free]
	for i in 3:
		var left:=12+144*i
		if i>0:_line(p,Rect2(left,95,1,55))
		_caption(p,["舟の倉庫","残す分","渡せる数"][i],Rect2(left,89,144,28),17,B.MUTED,HORIZONTAL_ALIGNMENT_CENTER)
		_caption(p,"%d個"%columns[i],Rect2(left,114,144,39),23,B.IVORY if i!=2 else B.MINT,HORIZONTAL_ALIGNMENT_CENTER)
	# One segment per item requested. Do not count stock set aside for
	# tools, production and transport as progress.
	var pitch:=floori(210.0/needed)
	for j in needed:
		_line(p,Rect2(20+j*pitch,168,pitch-5,12),B.MINT if j<free else Color("52616b"))
	var status:="そろっています" if missing==0 else "あと%d個"%missing
	if missing>maxi(0,needed-free):status="残す分込み  あと%d個"%missing
	_caption(p,status,Rect2(230,152,204,42),18,
		B.MINT if missing==0 else B.GOLD,HORIZONTAL_ALIGNMENT_RIGHT)
	if current:
		var claim:=_button(p,"渡す数とお礼を確認","claim_supply",-1,Rect2(17,195,247,50))
		claim.disabled=missing>0
		claim.tooltip_text="翡翠の谷で%sをあと%d個集めよう。"%[kind,missing] if missing>0 else "渡す数とお金を確かめます"
		_button(p,"依頼をやめる","cancel_supply",-1,Rect2(275,195,162,50))
	elif taken:
		_caption(p,"今の依頼が終わると選べます",Rect2(12,195,430,50),18,B.MUTED,HORIZONTAL_ALIGNMENT_CENTER)
	else:
		var accept:=_button(p,kind+"の依頼","accept_supply",item,Rect2(17,195,420,50))
		# The picture, figures and balance bar are one large target, too.
		var face:=Button.new()
		face.flat=true
		face.focus_mode=Control.FOCUS_NONE
		face.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
		face.pressed.connect(ui.preview.bind("accept_supply",item))
		face.mouse_entered.connect(_outline.bind(item,true))
		face.mouse_exited.connect(_outline.bind(item,false))
		accept.mouse_entered.connect(_outline.bind(item,true))
		accept.mouse_exited.connect(_outline.bind(item,false))
		B.put(p,face,Rect2(3,3,448,191))

func _outline(item:int,hover:=false) -> void:
	var on:bool=(taken and town.supply_item==item) or (ui._action=="accept_supply" and ui._item==item)
	var plate:=B.plate(CHOSEN if on else CARD,B.GOLD if hover else (B.MINT if on else LINE))
	if on:plate.border_width_left=6
	cards[item].add_theme_stylebox_override("panel",plate)

func _mark() -> void:
	for item in ITEMS:_outline(item)
	var suggest:int=I.WOOD
	if town.available(I.WOOD)<TownDB.SUPPLY_OFFERS[I.WOOD].count:suggest=I.STONE
	for b in ui._action_buttons:
		var pair:Array=ui._action_buttons[b]
		var on:bool=pair==[ui._action,ui._item]
		var primary:bool=guided and ui._action.is_empty() and not b.disabled and (
			pair[0]=="claim_supply" or (pair[1]==suggest and town.available(suggest)>=TownDB.SUPPLY_OFFERS[suggest].count))
		if pair[0]=="accept_supply":
			b.text=ItemDB.name_of(pair[1])+"の依頼"+("　選択中" if on else "を選ぶ")
		if pair[0]=="cancel_supply":
			B.dress(b,"minus" if on else "","danger" if on else "plain",19)
		else:
			B.dress(b,"check" if on else "","on" if on else ("gold" if primary else "sea"),19)

func _key(b:Button,symbol:String,tone:String) -> void:
	B.dress(b,symbol,tone,19)
	for part in ["normal","hover","pressed","hover_pressed","focus"]:
		b.add_theme_color_override("icon_"+part+"_color",B.DARK if tone=="gold" else Color.WHITE)

func _say(key:String,title:String,body:String,tint:=B.GOLD) -> void:
	seal.texture=B.icon(key)
	heading.text=title
	heading.add_theme_color_override("font_color",tint)
	ui._detail.text=body

func _rest() -> void:
	ui._confirm.hide()
	ui._confirm.disabled=true
	rethink.hide()
	uses.show()
	_mark()
	var go_out:=false
	if taken:
		var gap:int=game.quarry_town_loop.supply_gap(town.supply_item,town.supply_count)
		go_out=gap>0
		var next:="「渡す数とお礼を確認」を選ぼう。\n次の画面で、渡すかどうかを決められます。"
		if go_out:next="翡翠の谷で%sをあと%d個集めよう。\n「街へ戻る」から「4つの採集地へ」を選べます。"%[ItemDB.name_of(town.supply_item),gap]
		_say("request","受けた依頼　"+town.supply_text(),next,B.MINT)
	else:
		_say("request","どちらの依頼を受ける？","受けるだけでは、素材は減りません。\n足りない分は、あとから翡翠の谷で集められます。")
	_key(ui._room_back,"back","gold" if guided and go_out else "plain")

func _reset() -> void:
	ui.stop_clock()
	ui._message=""
	ui._action=""
	ui._item=-1
	_rest()

func preview(action:String,item:int) -> void:
	if action not in ["accept_supply","claim_supply","cancel_supply"]:return
	ui._action=action
	ui._item=item
	ui._message=""
	ui._quote=town.quote(action,item,1)
	_mark()
	uses.hide()
	rethink.show()
	_key(ui._room_back,"back","plain")
	var q:Dictionary=ui._quote
	var ok:Button=ui._confirm
	ok.show()
	ok.disabled=not q.ok
	if action=="cancel_supply":_key(ok,"minus","danger")
	else:_key(ok,"check","gold")
	if not q.ok:
		_say("bell","このままでは決められません",q.reason,B.ALERT)
		ok.text="もう一度確かめてください"
		return
	match action:
		"accept_supply":
			var offer:Dictionary=TownDB.SUPPLY_OFFERS[item]
			var gap:int=game.quarry_town_loop.supply_gap(item,offer.count)
			var next:="受けたら、すぐに渡せます。" if gap==0 else "翡翠の谷であと%d個集めよう。"%gap
			_say("request","%s%d個の依頼を受ける？"%[ItemDB.name_of(item),offer.count],
				"今はまだ渡しません。渡すと %d Cr もらえます。\n"%offer.reward+next)
			ok.text="この依頼を受ける"
		"claim_supply":
			var stock:int=game.storage.count_of(town.supply_item)
			_say("load",town.supply_text()+"を渡す？","舟の倉庫　%d → %d個\nお金　　　%d → %d Cr"%[
				stock,stock-town.supply_count,town.credits,town.credits-q.cost])
			ok.text="渡して %d Cr もらう"%(-q.cost)
		"cancel_supply":
			_say("request",town.supply_text()+"の依頼をやめる？","素材は舟に残ります。お礼はもらえません。\n別の依頼を受けられるようになります。",B.ALERT)
			ok.text="この依頼をやめる"

func receipt(action:String,ok:bool,old_money:int,old_stock:int) -> void:
	if not ok:
		_say("bell","取引はしていません","持ち物や予約が変わりました。もう一度選んでください。",B.ALERT)
		return
	match action:
		"accept_supply": _say("check",town.supply_text()+"の依頼を受けました",ui._detail.text,B.MINT)
		"cancel_supply": _say("check","依頼をやめました","舟の素材は減っていません。別の依頼を選べます。",B.MINT)
		"claim_supply":
			_say("check","依頼達成！　お礼 ＋%d Cr"%(town.credits-old_money),
				"%sを渡しました。倉庫 %d → %d個\nお金　%d → %d Cr"%[
				town.supply_text(),old_stock,game.storage.count_of(town.supply_item),old_money,town.credits],B.MINT)
			if guided:_key(ui._room_back,"back","gold")
	# Small nonblocking stamp. Bind the tween to this desk, not the whole
	# town, so moving on straight away also removes the effect.
	seal.pivot_offset=seal.size*.5
	seal.scale=Vector2(1.55,1.55)
	var tween:=create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tween.tween_property(seal,"scale",Vector2.ONE,.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
