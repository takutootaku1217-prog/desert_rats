extends Control
## Four views into one real stop. The gate owns recall, interactions, and travel.
const Sign=preload("res://ui/voyage/brass.gd")
const Cycle=preload("res://scenes/valley/field_cycle.gd")
const Trip=preload("res://scenes/valley/expedition.gd")
const Item=GameData.Item
const Guide=preload("res://ui/first_loop_guide.gd")
const Plan=preload("res://ui/craftdesk/plan.gd")
const Maps=[preload("region0.png"), preload("region1.png"),preload("region2.png"),preload("region3.png")]
const Titles=["翡翠の谷","風鳴りの段丘","白潮の干潟","巨樹の森床"]
const Kana=["ひすいのたに","かざなりのだんきゅう","しらしおのひがた","きょじゅのもりゆか"]
const Riches=["木材・石・鉄鉱石","鉄鉱石・木材・石","潮麻（しおあさ）・澄晶","赤い実・結び蔓（つる）"]
const Risk=["硬い岩と こなぼこり","強風と 細い坂","潮が満ちると 遠回り","トゲの茂みと 胞子"]
const Tints=[Color("99e9ca"),Color("ffcf75"),Color("99dfff"),Color("c3e484")]
const Gold=Color("ffcf75")
const Cream=Color("fff6db")
const Mint=Color("99e9ca")
const Ink=Color("10292b")
var gate
var g
var buttons:Array[Button]=[]
var step:Label
var note:Label
var stock:Label
var marks:Array[Label]=[]
var tools:Array[Label]=[]
var explore:Button
var trailer:Button
var show_haul:Button
var slip:Control
var slip_text:Label
var slip_scroll:ScrollContainer
const Bot=preload("res://bridge/quarry_factory_bot.gd")
var skip:Button
var ripening:Label
const Growth=preload("res://scenes/valley/regrowth.gd")
var elapsed:=0.0

## These landscape excerpts predate the current hull. Show the valley and
## three other landscapes past the old parked vehicles on the left edge.
## Keep the same aspect ratio at the station and in the on-board guide.
static func thumbnail(index:int) -> Texture2D:
	var crop := AtlasTexture.new()
	crop.atlas = Maps[index]
	crop.region = Rect2(106, 14, 456, 219) if index in [0,3] else Rect2(84, 0, 478, 230)
	crop.filter_clip = true
	return crop

func _frame(r:Rect2,bg:Color,edge:Color):
	var p:=Panel.new()
	p.position=r.position
	p.size=r.size
	p.mouse_filter=MOUSE_FILTER_IGNORE
	p.add_theme_stylebox_override("panel",Sign.plate(bg,edge) if r.size.y>10 else UIKit.box(bg,edge,1,0))
	add_child(p)

func _label(x:int,y:int,w:int,s:String,f:=18,c:=Cream) -> Label:
	var l:=UIKit.lbl(s,f,c)
	l.position=Vector2(x,y)
	l.size=Vector2(w,maxi(f+10,32))
	l.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	l.clip_text=true
	l.mouse_filter=MOUSE_FILTER_IGNORE
	add_child(l)
	return l

func _action(x:int,y:int,w:int,title:String,cb:Callable) -> Button:
	var b:=UIKit.button(title,cb)
	b.position=Vector2(x,y)
	b.size=Vector2(w,46)
	b.alignment=HORIZONTAL_ALIGNMENT_CENTER
	b.add_theme_font_size_override("font_size",19)
	add_child(b)
	Sign.dress(b,"","sea",19)
	buttons.append(b)
	return b

func build(owner_gate):
	gate=owner_gate
	g=gate.game
	size=Vector2(1280,640)
	mouse_filter=MOUSE_FILTER_STOP
	_frame(Rect2(19,15,1242,615),Sign.BOARD,Sign.EDGE)
	_label(46,30,358,"採集地の駅　｜　行き先",26,Gold)
	stock=_label(411,34,639,"",18,Mint)
	skip=_action(1062,27,174,"案内を休む",_toggle)
	buttons.clear()
	_frame(Rect2(44,82,1192,48),Color("1a393a"),Color("385957"))
	step=_label(61,89,1162,"",20)
	for i in 4:
		var x:int=44+301*i
		var accent:Color=Tints[i]
		_frame(Rect2(x,146,289,340),Color("183636"),Color("577771"))
		var art:=TextureRect.new()
		art.position=Vector2(x+4,150)
		art.texture=thumbnail(i)
		art.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
		art.size=Vector2(281,135)
		art.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR
		art.mouse_filter=MOUSE_FILTER_IGNORE
		add_child(art)
		_frame(Rect2(x+2,283,285,3),accent,accent)
		_frame(Rect2(x+11,157,87,31),Ink,Ink)
		marks.append(_label(x+20,156,78,"",16,accent))
		if i==3:
			ripening=_label(x+8,247,273,"",17,Cream)
			ripening.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
			ripening.add_theme_stylebox_override("normal",UIKit.box(Color("0b2327ee"),accent,1,3))
			ripening.mouse_filter=MOUSE_FILTER_STOP
			ripening.hide()
		_label(x+14,291,129,Titles[i],20,accent)
		var reading:=_label(x+133,292,146,Kana[i],12,Color("dfebe4"))
		reading.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
		reading.custom_minimum_size.x=0
		reading.size.x=140
		_label(x+14,316 if i==0 else 329,264,Riches[i],18)
		if i!=0: _label(x+14,361,264,"！ "+Risk[i],17,Gold)
		tools.append(_label(x+14,396 if i==0 else 392,264,"",16,Mint))
		if i==0:
			_action(x+12,429,265,"川辺でまとめて回収　›",gate.enter_valley)
			explore=_action(x+12,351,265,"自由探索　谷の奥へ　›",gate.enter_valley.bind(false,false,false,true))
			buttons.pop_back()
			Sign.dress(explore,"go","gold",19)
		else:
			_action(x+12,429,265,Titles[i]+"へ行く　›",gate.enter_valley.bind(i==1,i==2,i==3))
	note=_label(47,496,1180,"",18,Mint)
	trailer=Sign.button("旧採石場へ　荷台をつなぐ","load",gate.enter_vein,"on",18)
	trailer.tooltip_text="鉄鉱脈のそばで「荷台をウインチで連結」。積める重さが%d増えます。"%VehicleLoadout.TOW_GAIN
	Sign.put(self,trailer,Rect2(899,491,337,45))
	trailer.hide()
	_action(44,550,311,"舟の加工場　道具を作る",gate.open_upgrade_panel)
	_action(367,550,254,"街へ戻る",gate._depart_to_town)
	_action(633,550,254,"給油所の地図",gate._view_fuel_station)
	_action(899,550,337,"ほかの仕事・旧採石場",gate.more_at_stop)
	var board=Sign.button("舟の中を見る","inside",gate.board_at_stop,"on",19)
	board.tooltip_text="仲間の仕事を眺める・舟の中を整える。「採集地へ」で戻れます。"
	Sign.put(self,board,Rect2(21,652,313,53))
	show_haul=Sign.button("くわしく","load",_read_slip,"plain",18)
	Sign.put(self,show_haul,Rect2(1045,491,191,45))
	show_haul.hide()
	# The gate stores the authoritative receipt (including what stayed
	# behind). Read it here, never recompute against later stock.
	slip=Panel.new()
	slip.mouse_filter=MOUSE_FILTER_STOP
	slip.add_theme_stylebox_override("panel",Sign.plate(Color("102632"),Sign.GOLD))
	Sign.put(self,slip,Rect2(25,139,1230,404))
	var head:=UIKit.lbl("今回の持ち帰り　｜　くわしい記録",22,Gold)
	Sign.put(slip,head,Rect2(29,20,834,45))
	Sign.put(slip,Sign.button("閉じる","back",_close_slip,"sea"),Rect2(1014,15,189,46))
	slip_scroll=ScrollContainer.new()
	slip_scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	Sign.put(slip,slip_scroll,Rect2(29,80,1170,296))
	slip_text=UIKit.lbl("",19,Cream)
	slip_text.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	slip_text.size_flags_horizontal=SIZE_EXPAND_FILL
	slip_text.add_theme_constant_override("line_spacing",6)
	slip_scroll.add_child(slip_text)
	slip.hide()
	visibility_changed.connect(_close_slip)

func _read_slip():
	if not show_haul.visible:return
	slip.show()
	slip_scroll.scroll_vertical=0

func _close_slip():
	slip.hide()

func _input(event:InputEvent):
	if not is_visible_in_tree() or not slip.visible:return
	if event.is_action_pressed("ui_cancel") or (event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_RIGHT):
		_close_slip()
		get_viewport().set_input_as_handled()

func _entry(text:String)->String:
	return text.replace("この便の確定入庫","今回 舟に届けたもの").replace("この便の入庫","今回 舟に届けたもの").replace("帰還時の倉庫","戻った時の倉庫").replace("直近1作業で","最後の1回で").replace("個車載。","個運びました。").replace("入庫","舟に届けた")

func _toggle():
	g.set_meta("guide_on",not g.get_meta("guide_on",true))
	refresh()

func _process(dt):
	if not is_visible_in_tree():return
	elapsed-=dt
	if elapsed>0:return
	elapsed=0.25
	refresh()

# Show the next crop only after the first harvest, not the location
# of unknown plants. Both halves of the bower need time to replenish.
func _crop_timer(visit:Dictionary,creel:bool):
	var remaining:=-1
	if creel:
		var timers:Dictionary=visit.get("grove",{}).get("growth",{})
		for key:String in timers:
			if key.begins_with("bower/"):
				remaining=maxi(remaining,Growth.LONG-int(timers[key]))
	ripening.visible=remaining>=0
	if not ripening.visible:return
	ripening.text="うろの実　森の外であと%d秒働く"%remaining if remaining else "うろの実　実りの時期"
	ripening.tooltip_text="森以外で採り、舟に届けよう。\n働いた時間だけ育ちます。1回に%d秒まで。"%Growth.TRIP_CAP if remaining else "森へ戻ってみよう。前の実は舟へ届けてね。"

func refresh():
	var visit:Dictionary=g.get_meta("jade_valley",{})
	var pick:=Guide.jade_pick_equipped(g)
	var done:bool=g.storage.count_of(GameData.Item.THORN_CREEL)>0
	_crop_timer(visit,done)
	var on:bool=g.get_meta("guide_on",true)
	var w:Dictionary=visit.get("wind",{})
	var worn:bool=g.quarry_upgrades.levels.workbench>0
	var ready:int=g.storage.count_of(GameData.Item.IRON)
	var enough:bool=g.storage.count_of(GameData.Item.WOOD)>=3 and ready+g.storage.count_of(GameData.Item.IRON_ORE)>=2
	var gem:int=g.warehouse_discard_limit(Item.PRISM)
	var food:int=g.warehouse_discard_limit(Item.FOOD)
	var silk:int=g.warehouse_discard_limit(Item.TIDE_FLAX)
	var veil:bool=visit.get("veil",false)
	var tip:bool=visit.get("tip",false)
	var shoes:bool=visit.get("boots",false)
	var mask:Dictionary=Cycle.VEIL
	var cutter:Dictionary=Trip.TIDE_GEAR[2]
	var creel:Dictionary=GameData.recipe_by_id("thorn_creel")["in"]
	# The workbench accepts unreserved stock split across the workshop
	# and ship. A queued basket already owns its two nonrenewable vines.
	var shipping:=Plan.basket_status(g)
	var issue:=Plan.basket_issue(g,shipping)
	var pending:bool=not done and shipping=="注文済み"
	var vines:int=g.procurement_available(Item.VINE)
	var lumber:int=g.procurement_available(Item.WOOD)
	var has_vines:bool=vines>=creel[Item.VINE]
	var can_weave:bool=shipping.is_empty() and issue.is_empty() and has_vines and lumber>=creel[Item.WOOD]
	var can_sew:bool=not veil and done and gem>=mask[Item.PRISM] and food>=mask[Item.FOOD]
	var can_hone:bool=shoes and not tip and gem>=cutter[Item.PRISM] and silk>=cutter[Item.TIDE_FLAX]
	var idx:=-1
	var river_mined:bool=visit.has("relay") and visit.has("spots") and not visit.spots.any(func(row):return row[2]=="rich")
	var hint:="どこからでも出発できます。集めたいものを見つけよう。"
	if pick:
		hint="鉄製ピッケルを装備中。谷の硬い岩を試そう。" if not visit.get("boots",false) else "磯靴とピッケルを装備中。干潟で晶柱を掘れます。"
		idx=2 if visit.get("boots",false) else 0
		if idx==0 and river_mined:
			hint="川辺の硬い岩は採り終えました。段丘で鉄鉱石を集めると、磯靴を作れます。"
			idx=1
	elif not worn and g.town.credits<6 and g.storage.count_of(GameData.Item.WOOD)>=7:
		hint="道具のために街の交易所でお金を作ろう。走りながら鉄鉱石を鉄にできます。"
		idx=5
	elif enough or worn or g.storage.count_of(GameData.Item.PICKAXE)>0:
		hint="加工場で鉄製ピッケルの準備をしよう。足りない材料もそこで分かります。"
		idx=4
	else:
		hint="谷の奥を歩いてみよう。短い旅なら「川辺でまとめて回収」から旅支度を選べます。"
		idx=0
		if g.get_meta("pick_goal",false):hint="ピッケルが目標です。「川辺でまとめて回収」から旅支度を選ぼう。"
	# Advice follows delivered stock. Do not count carried material or
	# supplies already committed to another job. Keep both choices visible.
	if not issue.is_empty():
		hint=Plan.basket_hint(issue)
		idx=4 if issue=="保留中" else (5 if issue=="満載" else -1)
	elif can_sew and can_hone:
		hint="澄晶を何に使う？　森の面布で胞子を防ぐか、干潟で澄晶刃を作って深い岩を掘ろう。"
		idx=-1
	elif can_sew:
		hint="森に着いたら右上の「作る」で面布をつけよう。光茸の谷で胞子を防げます。"
		idx=3
	elif can_weave:
		hint="加工場で棘よけ籠を編もう。森の奥で１人が食料６個を運べます。"
		idx=4
	elif can_hone:
		hint="干潟で澄晶刃を作れます。深い岩を掘れて、谷でも鉄鉱石を手早く採れます。"
		idx=2
	elif veil and done and not tip and shoes and gem>=cutter[Item.PRISM]:
		hint="干潟で潮麻をあと%d個集めると、深い岩を掘る澄晶刃を作れます。"%(cutter[Item.TIDE_FLAX]-silk)
		idx=2
	elif pending:
		hint="仲間が棘よけ籠を準備中。舟に届いたら森のうろを探検できます。"
		idx=-1
	elif not veil and gem>=mask[Item.PRISM]:
		if done:
			hint="森の赤い実から食料をあと%d個届けると、胞子を防ぐ面布を作れます。"%(mask[Item.FOOD]-food)
		elif not has_vines and vines+g.procurement_transit(Item.VINE)>=creel[Item.VINE]:
			hint="仲間が結び蔓を運んでいます。届いたら加工場で棘よけ籠の材料を確認しよう。"
		elif not has_vines:
			hint="森で結び蔓をあと%d個集めよう。棘よけ籠を編むと、澄晶で面布も作れます。"%(creel[Item.VINE]-vines)
		else:
			hint="棘よけ籠の材料に木材があと%d個必要です。森の手前で集めよう。"%(creel[Item.WOOD]-lumber)
		idx=3
	elif veil and done and shoes and pick and not tip:
		var missing:="澄晶をあと%d個"%(cutter[Item.PRISM]-gem)
		if silk<cutter[Item.TIDE_FLAX]:missing+="、潮麻をあと%d個"%(cutter[Item.TIDE_FLAX]-silk)
		hint="面布で光茸の谷へ。澄晶刃も作るなら干潟で"+missing+"集めよう。"
		idx=2
	elif veil and done and tip:
		hint="面布で光茸の谷の低地へ。澄晶刃で干潟の奥も掘れます。"
		idx=-1
	if issue.is_empty() and not pick and shoes and (can_hone or tip) and idx!=3 and not can_weave and not pending:
		if can_hone:
			hint="干潟で澄晶刃を作れます。深い岩を掘るには鉄製ピッケルも装備しよう。"
		else:
			hint="澄晶刃を使うなら、掘る仲間に鉄製ピッケルも装備させよう。"
			idx=4
	for i in 4:
		marks[i].text="訪問済み" if (visit.has("spots") if i==0 else visit.has(["","wind","tide","grove"][i])) else "未探索"
	if g.has_meta("jade_range"): marks[0].text="訪問済み"
	tools[0].text="鉄製ピッケルで硬い岩も" if pick else "初めてなら　川辺で木と石"
	if river_mined:
		tools[0].text="川辺の硬い岩は採取ずみ"
	tools[1].text="南の近道が使えます" if w.get("board",false) else "渡し板で荷車に近道を"
	tools[2].text="磯靴あり　水辺を渡れます" if visit.get("boots",false) else "浜で潮麻　奥には磯靴を"
	tools[3].text="籠あり　うろに入れます" if done else "棘よけ籠で木のうろへ"
	if shoes and not pick:tools[2].text="晶柱には鉄製ピッケルも"
	elif can_hone:tools[2].text="澄晶刃を作れる　深い岩へ"
	elif tip:tools[2].text="澄晶刃あり　深い岩も掘れる"
	if can_sew:tools[3].text="面布を作れる　胞子対策に"
	elif veil:tools[3].text="面布あり　胞子を防げます"
	elif issue: tools[3].text={"作業場":"籠は作業場から倉庫へ","運搬中":"棘よけ籠を運んでいます","保留中":"籠の注文を保留中","作業台なし":"籠には作業台が必要","満載":"籠を置く場所が必要"}[issue]
	elif pending:tools[3].text="仲間が籠を準備中"
	elif can_weave:tools[3].text="加工場で籠を編めます"
	step.text="次の一歩　 "+hint if on else "どこからでも出発できます。　案内は右上からいつでも再開できます。"
	skip.text="案内を休む" if on else "案内を再開"
	stock.text="舟の倉庫　 "+gate._quarry_warehouse_text()+"　　お金 %d Cr"%g.town.credits
	var free_roam:bool=idx==0 and not pick and not g.get_meta("pick_goal",false)
	Sign.dress(explore,"go","gold" if on and free_roam else "on",19)
	for i in buttons.size():
		var split:bool=can_sew and can_hone and i in [2,3]
		var next:=on and (split or (i==idx and not free_roam))
		Sign.dress(buttons[i],["load","go","go","go","work","harbor","map","menu"][i],"gold" if next else ("sea" if i<5 else "plain"),18)
	var receipt:String=gate._trial_receipt.text
	# The free-roam return can leave real cargo outside a full warehouse.
	# Preserve its two short lines instead of clipping the recovery advice.
	var cargo:bool=not gate._notice.visible and receipt.begins_with("谷の探索　") and receipt.contains("\n")
	# Keep the full width for outstanding cargo and longer return notices.
	var offer:bool=not cargo and not gate._notice.visible and g.get_meta("quarry_winch_trial",false) and g.get_meta("quarry_smith_trial",false)
	if offer:
		var state:Dictionary=g.base.vehicle_loadout
		var hitch:bool=state.get("recovery_winch",false) and not VehicleLoadout.towing(state)
		offer=hitch or Bot.joined(g)
		trailer.text="旧採石場へ　荷台をつなぐ" if hitch else "旧採石場へ　ボットと運ぶ"
		trailer.tooltip_text="鉄鉱脈のそばで「荷台をウインチで連結」。積める重さが%d増えます。"%VehicleLoadout.TOW_GAIN if hitch else ("ボットは荷運びの担当です。" if Bot.enabled(g) else "採石場で「運搬に回す」を押すと、ボットが荷を運びます。")
	show_haul.hide()
	trailer.visible=offer
	note.size.x=851 if offer else 1180
	if cargo:
		var lines:=receipt.split("\n",true,2)
		note.add_theme_font_size_override("font_size",17)
		note.position.y=490
		note.text=lines[0]+"\n"+lines[1]
		note.size.y=54
		note.mouse_filter=MOUSE_FILTER_STOP
		note.tooltip_text=receipt
		return
	if note.mouse_filter!=MOUSE_FILTER_IGNORE:
		note.mouse_filter=MOUSE_FILTER_IGNORE
		note.add_theme_font_size_override("font_size",18)
		note.position.y=496
		note.text=""
		note.size.y=32
	var msg:String=_entry(receipt).replace("\n","　")
	if gate._notice.visible:msg=gate._notice.text
	elif receipt.contains("\n") or note.get_theme_font("font").get_string_size(msg,HORIZONTAL_ALIGNMENT_LEFT,-1,18).x>note.size.x:
		slip_text.text=_entry(receipt)
		show_haul.position.x=703 if offer else 1045
		show_haul.show()
		note.size.x=show_haul.position.x-note.position.x-9
		msg=slip_text.text.get_slice("\n",0)
		for line in slip_text.text.split("\n"):
			if line.begins_with("今回 舟に届けた"):
				msg=line
				break
		if note.get_theme_font("font").get_string_size(msg,HORIZONTAL_ALIGNMENT_LEFT,-1,18).x>note.size.x:
			msg="今回の記録は「くわしく」で読めます。"
	note.text=msg if msg else "現地で「舟へ戻る」を押すと、この駅に戻ります。ここで保存できます。"
	if offer and note.get_theme_font("font").get_string_size(note.text,HORIZONTAL_ALIGNMENT_LEFT,-1,18).x>note.size.x:
		trailer.hide()
		note.size.x=1180
	note.tooltip_text=note.text
