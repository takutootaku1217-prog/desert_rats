extends RefCounted
## The F5 hold is only a view. InventoryUI owns selection and input safety.
## Counts, transfers, discard snapshots and recipes use the existing services.
const B := preload("res://ui/voyage/brass.gd")
const Plan := preload("res://ui/craftdesk/plan.gd")
const Compare := preload("res://ui/craftdesk/comparison.gd")
const I := GameData.Item
const PAGE := 6
const DAILY_USE := {I.FOOD:"食事",I.FUEL:"給油",I.REPAIR_KIT:"修理"}
var _cargo: Label
var _fill: ProgressBar
var _tasks: Button
var _footer: Label
var _limits: Label
var _pause: Label
var _lower: VBoxContainer
var _page := 0
var _queue := false
var _links: Array = []

static func _row(parent: Control, gap := 8) -> HBoxContainer:
	var node := HBoxContainer.new()
	node.add_theme_constant_override("separation",gap)
	parent.add_child(node)
	return node

static func _col(parent: Control, gap := 6) -> VBoxContainer:
	var node := VBoxContainer.new()
	node.add_theme_constant_override("separation",gap)
	node.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(node)
	return node

static func _tile(parent: Control, pad := 9) -> VBoxContainer:
	var frame := PanelContainer.new()
	frame.add_theme_stylebox_override("panel",B.plate(Color("15343e"),Color("4a7776"),pad,1))
	parent.add_child(frame)
	return _col(frame)

static func _line(parent: Control, text: String, px := 18, tint := B.IVORY, wrap := false) -> Label:
	var label := B.text(text,px,tint)
	if wrap: label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	parent.add_child(label)
	return label

static func _action(parent: Control, text: String, fn: Callable, key := "", tone := "sea", width := 0) -> Button:
	var b := B.button(text,key,fn,tone)
	b.custom_minimum_size.x = width
	parent.add_child(b)
	return b

static func _icon(parent: Control, key: String) -> void:
	var t := TextureRect.new()
	t.texture = B.icon(key)
	t.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(t)

static func _picker(parent: Control, split := false) -> QtyPicker:
	var q := QtyPicker.new().setup([1,5] if split else [1,5,10,-1])
	q.add_theme_constant_override("separation",6)
	for child in q.get_children():
		if child is Button:
			B.dress(child,"","plain",18)
			child.custom_minimum_size = Vector2(58 if child.text=="全部" else 44,44)
		elif child is Label:
			child.custom_minimum_size.x=62
			child.add_theme_font_size_override("font_size",21)
			child.add_theme_color_override("font_color",B.GOLD)
	parent.add_child(q)
	return q

func build(ui) -> void:
	var frame := PanelContainer.new()
	frame.add_theme_stylebox_override("panel",B.plate(B.BOARD,B.EDGE,14))
	frame.position = Vector2(20,14)
	frame.custom_minimum_size = Vector2(1240,692)
	frame.name = "HoldFrame"
	ui._overlay.add_child(frame)
	var column := _col(frame,10)
	var bar := _row(column,12)
	_icon(bar,"load")
	_line(bar,"舟の持ち物",26,B.GOLD)
	_cargo = _line(bar,"",18)
	_fill = ProgressBar.new()
	_fill.show_percentage = false
	_fill.custom_minimum_size = Vector2(124,14)
	_fill.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_fill.add_theme_stylebox_override("background",UIKit.box(Color("091e27"),Color("658a89"),1,0))
	bar.add_child(_fill)
	_pause = _line(bar,"",16,B.MINT)
	_pause.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	# Main creates the workshop after this canvas. Resolve on click.
	_action(bar,"注文を見る",func(): ui.game.craft_ui.open_jobs(),"request").name = "HoldOrders"
	_action(bar,"仕事場 (F)",func(): ui.game.craft_ui.open(),"work","gold").name = "HoldCraft"
	_action(bar,"戻る (Tab / Esc)",ui.close,"back","plain").name = "HoldClose"
	var body := _row(column,16)
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var left := _col(body,8)
	left.size_flags_horizontal = Control.SIZE_FILL
	left.custom_minimum_size.x = 442
	var tabs := _row(left)
	for i in 2:
		var b := _action(tabs,ui.TAB_NAMES[i],ui._set_tab.bind(i),"","plain",132)
		b.name = "HoldTab%d" % i
		ui._tab_btns.append(b)
	_action(tabs,"束をまとめる",ui._sort,"","plain").size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ui._search = LineEdit.new()
	ui._search.placeholder_text = "品名でさがす"
	ui._search.clear_button_enabled = true
	ui._search.custom_minimum_size.y = 44
	ui._search.add_theme_font_override("font",GameData.font())
	ui._search.add_theme_font_size_override("font_size",18)
	ui._search.add_theme_color_override("font_color",B.IVORY)
	ui._search.add_theme_color_override("font_placeholder_color",B.MUTED)
	ui._search.add_theme_stylebox_override("normal",B.plate(Color("0b2029"),Color("4e7a7f"),8,1))
	ui._search.add_theme_stylebox_override("focus",UIKit.box(Color.TRANSPARENT,B.MINT,2,8))
	ui._search.text_changed.connect(ui._on_search_changed)
	left.add_child(ui._search)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical=Control.SIZE_EXPAND_FILL
	left.add_child(scroll)
	ui._list=_col(scroll,5)
	_tasks = _action(left,"運ぶ荷物を見る",show_transfers.bind(ui),"request","plain")
	_tasks.name="HoldTransfers"
	var part := ScrollContainer.new()
	part.name="HoldRight"
	part.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	part.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	body.add_child(part)
	ui._detail=_col(part,9)
	_footer=_line(_tile(column,5),"",17,B.GOLD)
	_footer.clip_text=true
	_footer.custom_minimum_size.y=26
	ui._msg=_footer

func confirm_view(ui) -> void:
	var dlg := ColorRect.new()
	dlg.color=Color(0.02,0.07,0.1,0.83)
	dlg.set_anchors_preset(Control.PRESET_FULL_RECT)
	ui.add_child(dlg)
	ui._discard_dialog=dlg
	var pane:=PanelContainer.new()
	pane.position=Vector2(308,204)
	pane.custom_minimum_size=Vector2(664,290)
	pane.add_theme_stylebox_override("panel",B.plate(B.DARK,B.ALERT,20))
	dlg.add_child(pane)
	var box:=_col(pane,14)
	_line(box,"倉庫から捨てますか？",25,B.ALERT)
	ui._discard_text=_line(box,"",18,B.IVORY,true)
	ui._discard_text.custom_minimum_size=Vector2(610,134)
	var row:=_row(box,18)
	ui._discard_no=_action(row,"捨てずに戻る (Esc)",ui._cancel_discard,"back","gold")
	ui._discard_no.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	ui._discard_yes=_action(row,"捨てる",ui._confirm_discard,"","danger",210)
	dlg.hide()

func prepare(ui) -> void:
	_pause.text = "一時停止中" if ui._was_paused else "一時停止中　閉じると再開"
	for i in 2:
		var on:bool=ui._tab==i
		var b:Button=ui._tab_btns[i]
		b.text=ui.TAB_NAMES[i]
		B.dress(b,"check" if on else ("load" if i==0 else "work"),"gold" if on else "plain")
	var used:int=ui.game.storage.current_weight()
	var capacity:int=ui.game.storage.max_weight()
	_cargo.text="積載　%d / %d" % [used,capacity]
	_fill.max_value=maxi(1,capacity)
	_fill.value=used
	var shade:=B.MINT if used < capacity * 0.9 else (B.ALERT if used>=capacity else B.GOLD)
	_fill.add_theme_stylebox_override("fill",UIKit.box(shade,shade,0,0))
	_fill.tooltip_text="積載の空き　%d" % maxi(0,capacity-used)
	var total:=0
	for t in ui.game.transfer_queue: total+=int(t.n)
	var worker=ui.game.transfer_worker
	var active:bool=is_instance_valid(worker) and worker.ai.state==CharacterAI.State.XFER_MOVE
	_tasks.text="運搬待ち　%d個" % total if total else "運搬の状況"
	if active:
		_tasks.text="%sが%d個運搬中"%[worker.char_name,worker.carry_n] + ("　待ち %d個"%total if total else "")
	_tasks.tooltip_text="倉庫と作業場の間で仲間に運んでもらう荷物"

func item_row(ui, s: ItemStack, idx: int, selected: bool) -> PanelContainer:
	var row:=PanelContainer.new()
	row.tooltip_text="%s ×%d（%s）"%[ItemDB.name_of(s.item),s.n,ItemDB.category_of(s.item)]
	row.add_theme_stylebox_override("panel",B.plate(Color("235153") if selected else Color("142f38"),B.GOLD if selected else Color("436767"),5,2 if selected else 1))
	var h:=_row(row,8)
	h.add_child(ItemWidgets.icon(s.item,40))
	var name:="◆ " if selected else ""
	var nm:=_line(h,name+ItemDB.name_of(s.item),18,B.GOLD if selected else B.IVORY,true)
	nm.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	_line(h,ItemDB.category_of(s.item),15,B.MUTED)
	var number:=_line(h,"×%d"%s.n,20,B.MINT)
	number.custom_minimum_size.x=63
	number.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
	# The invisible button covers the same bounds as the item and accepts
	# release over the row only. Dragging out cancels the click.
	var hit:=UIKit.button("",ui._select.bind(idx))
	hit.tooltip_text=row.tooltip_text
	hit.name="SelectStack%d"%idx
	hit.add_theme_stylebox_override("normal",StyleBoxEmpty.new())
	hit.add_theme_stylebox_override("hover",UIKit.box(Color("fff5d610"),B.MINT,1,1))
	hit.add_theme_stylebox_override("pressed",UIKit.box(Color("071c3280"),B.GOLD,2,1))
	row.add_child(hit)
	return row

static func _source(item:int) -> String:
	if item in [I.WOOD,I.STONE,I.IRON_ORE,I.IRON,I.VINE]: return Plan.source(item)
	if item==I.MEAT:return "はじまりの街の市場で買う（%d Cr）、野生生物から手に入る"%TownDB.MEAT_PRICE
	if item in [I.HIDE,I.BONE,I.FAT]: return "野生生物から手に入る"
	if item==I.FOOD:return "街の市場で買う（%d Cr）、遠征で集める、舟で生肉を調理する"%TownDB.BUY[item]
	if item==I.FUEL:return "街の市場で買う（%d Cr）、舟で木材や脂肪から作る"%TownDB.BUY[item]
	if item==I.REPAIR_KIT:return "街の市場で買う（%d Cr）、舟で木材や皮などから作る"%TownDB.BUY[item]
	if Compare.personal(item):return "舟で作る。倉庫に届いたら、下の「装備・製作」から仲間に持たせよう。"
	var sources:=ItemDB.sources_of(item)
	if not sources.is_empty(): return "　".join(PackedStringArray(sources))
	return ItemDB.category_of(item)

static func _use_tip(item:int) -> String:
	# Describe the next action for items which have no recipe of their own,
	# or which behave differently on the workbench and in storage.
	match item:
		I.MEAT:
			var recipe:=GameData.recipe_by_id("cook")
			return "生肉%d個を料理すると、食料が%d食できます。"%[recipe["in"][item],recipe.n]
		I.FOOD:return "お腹がすくと、仲間が倉庫の食料を取りに行きます。"
		I.FUEL:return "仲間が倉庫から機関室へ運びます。1個で燃料が最大%d増えます。"%int(GameData.FUEL_ITEMS[I.FUEL])
		I.REPAIR_KIT:return "傷んだ所に1枚使うと、耐久が最大%d回復します。"%int(GameData.REPAIR_AMOUNT)
		I.IRON_ORE:return "まとめ精錬なら同じ量の鉄を少ない燃料で作れます。炉の強化が必要です。"
		I.PICKAXE:return "谷の硬い鉄と晶柱を掘れるようになります。"
		I.ARMOR_PLATE_KIT:return "倉庫に届いたら、舟の改造で鉄板装甲に使えます。"
		I.THORN_CREEL,I.TIDE_FLAX,I.PRISM,I.HORN_CHIP,I.CARAPACE,I.MACHINE_PARTS,I.RECOVERY_WINCH:return ItemDB.effect_text(item)
	return ""

static func _fact(row:Control, title:String, count:int, color:Color, hint:String) -> void:
	var col:=_col(row,1)
	col.custom_minimum_size.x=92
	col.tooltip_text=hint
	_line(col,title,16,B.MUTED).horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	_line(col,str(count),23,color).horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER

func _headline(ui,s:ItemStack) -> void:
	var data:=Plan.material(ui.game,s.item)
	var summary:=_tile(ui._detail)
	var row:=_row(summary,10)
	row.add_child(ItemWidgets.icon(s.item,64))
	var names:=_col(row,4)
	_line(names,ItemDB.name_of(s.item),22,B.GOLD,true)
	var sub:=_row(names,8)
	ui._own_store=_line(sub,"倉庫 ×%d"%data.warehouse,16,B.IVORY)
	ui._own_work=_line(sub,"作業場 ×%d"%data.bench,16,B.IVORY)
	var stats:=_row(row,5)
	stats.custom_minimum_size.x=412
	_fact(stats,"合計",data.warehouse+data.bench,B.IVORY,"倉庫と作業場にある分。運搬中や加工中の分は含みません。")
	_fact(stats,"取り置き",data.reserved,B.GOLD,"使うことや運ぶことが決まっている分")
	_fact(stats,"注文予定",data.pending,B.GOLD,"先の注文や建設で使う予定の分。材料が足りない分も含みます。")
	_fact(stats,"追加に使える",data.unpromised,B.MINT,"先の注文をすべて残して、次の製作に使える数")
	_line(summary,"入手先・用途　"+_source(s.item),17,B.MUTED,true)

func _controls(ui,s:ItemStack) -> void:
	var zone:=_tile(ui._detail,8)
	var row:=_row(zone,8)
	var name:=_line(row,"%sの束　×%d" % [ui.TAB_NAMES[ui._tab],s.n],18,B.MINT)
	name.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	_line(row,"選ぶ数",17)
	ui._qty=_picker(row)
	ui._qty.set_max(s.n)
	ui._qty.set_value(ui._qty_val,false)
	ui._qty_val=ui._qty.value
	ui._qty.changed.connect(_set_amount.bind(ui))
	var acts:=_row(zone,12)
	ui._move_btn=_action(acts,"運ぶ",ui._move,"load","sea",240)
	ui._move_btn.name="RequestTransfer"
	ui._split_btn=_action(acts,"束を分ける",_split.bind(ui),"","plain",150)
	ui._split_btn.name="SplitStack"
	var pad:=Control.new()
	pad.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	acts.add_child(pad)
	if ui._tab==0:
		ui._discard_btn=_action(acts,"捨てる…",ui._ask_discard,"","plain",126)
		ui._discard_btn.name="ReviewDiscard"
	ui._split_box=_row(zone,10)
	var split:HBoxContainer=ui._split_box
	_line(split,"新しい束に移す数",17,B.GOLD)
	ui._split_qty=_picker(split,true)
	ui._split_qty.changed.connect(func(_n:int):_adjust_picker(ui._split_qty))
	_action(split,"分ける",ui._do_split,"check","gold").name="ConfirmSplit"
	split.hide()
	_limits=_line(zone,"",16,B.MUTED,true)
	ui._discard_available=_limits if ui._tab==0 else null

func _split(ui) -> void:
	var split:HBoxContainer=ui._split_box
	split.visible=not split.visible
	ui._split_btn.text="分割をやめる" if split.visible else "束を分ける"
	if split.visible:
		var s:ItemStack=ui.selected_stack()
		ui._split_qty.set_max(maxi(1,s.n-1))
		ui._split_qty.set_value(maxi(1,floori(s.n*0.5)),false)
		_adjust_picker(ui._split_qty)

func _set_amount(n:int,ui) -> void:
	ui._qty_val=n
	update(ui)

static func _adjust_picker(q:QtyPicker) -> void:
	for button in q.get_children():
		if not button is Button:continue
		var amount:int=button.text.to_int()
		var one:bool=amount==q.value
		B.dress(button,"","on" if one else "plain",18)
		button.disabled=amount>q.max_value or (button.text=="＋" and q.value==q.max_value) or (button.text=="－" and q.value==1)
		button.tooltip_text=("1個ずつから選べます。" if button.text=="－" else "最大%d個まで選べます。"%q.max_value) if button.disabled else ""

func update(ui) -> void:
	var s:ItemStack=ui.selected_stack()
	if s==null or ui._qty==null: return
	var g=ui.game
	var n:int=ui._qty.value
	var can:int=AutoCraftGuard.available(g,s.item,null,true) if ui._tab==0 else g.workshop_available(s.item)
	var stock_free:=can
	can=mini(can,s.n) if s.item in ItemDB.ORDER else 0
	var amount:=mini(n,can)
	var dest:="作業場" if ui._tab==0 else "倉庫"
	ui._move_btn.disabled=amount<=0
	ui._move_btn.text="%sへ%d個運ぶ"%[dest,amount] if amount else dest+"へ運ぶ"
	ui._move_btn.tooltip_text="仲間が運びます。画面を閉じると仕事が進みます。"
	var text:="この束から運べる数　%d"%can
	if ui._discard_btn!=null:
		var limit:int=mini(s.n,g.warehouse_discard_limit(s.item))
		ui._discard_btn.disabled=n>limit
		text+="　　　捨てられる数　%d"%limit
		if s.item in [I.VINE,I.THORN_CREEL]: text+="　大切な品は捨てられません。"
		elif n>limit and limit>0: text+="　予約分を残して数を減らそう。"
		elif can>0 and n>Plan.material(g,s.item).unpromised: text+="　後の注文で使う予定です。"
	if s.item==I.THORN_CREEL:
		if ui._tab==0:
			text="森へ持ち出せるのは舟の倉庫にあるときだけです。" if amount else "作業場への運搬待ちです。左下の運搬ボタンで取り消せます。"
		else:
			text="倉庫へ戻すと、森のうろに入れます。" if amount else "倉庫へ戻す予定です。"
	elif s.item in DAILY_USE and ui._tab==0 and can==0 and g._queued_transfer(s.item,"to_workshop")>0:
		text="作業場への運搬待ちです。左下の運搬ボタンで取り消せます。"
	elif can==0: text+="　仕事に使う分か、運搬待ちです。"
	elif s.item in DAILY_USE and ui._tab==0 and amount==stock_free:
		text+="　運ぶと%s用の予備は残りません。"%DAILY_USE[s.item]
	elif s.item in DAILY_USE and ui._tab==1:
		text+="　倉庫へ戻すと%sに使えます。"%DAILY_USE[s.item]
	elif n>amount: text+="　運べる分だけ頼めます。"
	elif s.n<2: text+="　分けるには2個必要です。"
	_limits.text=text
	ui._split_btn.disabled=s.n<2
	_adjust_picker(ui._qty)

func _route(ui, key:String) -> void:
	# Looking at a recipe must never order or move anything.
	if not ui.is_open() or ui._discard_dialog.visible:return
	ui.game.craft_ui.open_entry(key)

func _build_links(ui,item:int) -> void:
	_links=[]
	var entries:=CraftDB.entries(ui.game)
	var uses:Array=[]
	var makes:Array=[]
	for e in entries:
		if e.kind=="recipe" and int(e.out)==item:
			makes.append(e)
		else:
			var cost:Dictionary=ui.game.build_cost(e.id) if e.kind=="build" else e["in"]
			if cost.has(item):
				e["required"]=int(cost[item])
				uses.append(e)
			elif e.kind=="build" and FacilityDB.packed_item_of(e.id)==item:
				# A whole uninstalled facility at the workbench can be used
				# only after being transferred back to the warehouse.
				e["required"]=0
				uses.append(e)
	var focus:=["smelt","smelt_batch","tool_pick","handcart","thorn_creel","cook","haul_frame"]
	for e in makes:
		_links.append({"key":e.key,"title":("装備・製作" if Compare.personal(item) else "作り方")+"　"+str(e.name).trim_suffix("（未設置）"),"item":item})
	for id in focus:
		for e in uses:
			if e.key==id:_append_use(e,item)
	for e in uses:
		if e.key not in focus:_append_use(e,item)

func _append_use(e:Dictionary,material:int) -> void:
	var item:int=e.out if e.kind=="recipe" else FacilityDB.packed_item_of(e.id)
	var title:=str(e.name).trim_suffix("（未設置）")
	if item==material:
		title=title.trim_suffix("の設置")+("を設置" if e.required else "　倉庫へ戻そう")
	else:
		title+="　%s×%d"%[ItemDB.name_of(material),e.required]
	_links.append({"key":e.key,"title":title,"item":item})

func _draw_links(ui) -> void:
	UIKit.clear(_lower)
	var top:=_row(_lower)
	_line(top,"使い道と作り方",19,B.MINT).size_flags_horizontal=Control.SIZE_EXPAND_FILL
	var pages:=maxi(1,ceili(_links.size()/float(PAGE)))
	_page=clampi(_page,0,pages-1)
	if pages>1:
		var prev:=_action(top,"前",_page_to.bind(ui,-1),"","plain",61)
		prev.disabled=_page==0
		_line(top,"%d / %d"%[_page+1,pages],18,B.GOLD)
		var nxt:=_action(top,"次",_page_to.bind(ui,1),"","plain",61)
		nxt.disabled=_page>=pages-1
		nxt.name="NextUses"
	else: _line(top,"押すと仕事場で確認できます" if not _links.is_empty() else "この品の働き",16,B.MUTED)
	var tip:=_use_tip(ui.selected_stack().item)
	if tip:_line(_lower,tip,17,B.IVORY,true)
	if _links.is_empty():return
	var grid:=GridContainer.new()
	grid.columns=2
	grid.add_theme_constant_override("h_separation",9)
	grid.add_theme_constant_override("v_separation",7)
	_lower.add_child(grid)
	for link in _links.slice(_page*PAGE,(_page+1)*PAGE):
		var b:=_action(grid,link.title,_route.bind(ui,link.key),"","plain")
		b.name="Recipe_"+str(link.key).replace(":","_")
		b.tooltip_text=link.title
		b.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		b.custom_minimum_size.x=314
		b.clip_text=true
		if b.text.length()>16:b.add_theme_font_size_override("font_size",17)
		b.alignment=HORIZONTAL_ALIGNMENT_LEFT
		if link.item>=0:
			b.icon=ItemDB.tex(link.item)
			b.add_theme_constant_override("icon_max_width",34)
		else: b.icon=B.icon("work")

func _page_to(ui,offset:int) -> void:
	_page+=offset
	_draw_links(ui)

func show_transfers(ui) -> void:
	_queue=not _queue
	ui._msg_clear()
	ui._refresh(true)

func _withdraw(ui) -> void:
	ui.game.cancel_transfers()
	ui._refresh(true)
	ui._say("まだ出発していない分を取り消しました。いま運んでいる荷物はそのまま届きます。")

func _withdraw_one(ui,item:int,dir:String) -> void:
	var n:int=ui.game.cancel_transfer(item,dir)
	ui._refresh(true)
	if n>0:
		ui._say("%s%d個の運搬待ちを取り消しました。運搬中の荷物はそのまま届きます。"%[ItemDB.name_of(item),n])
	else:
		ui._say("取り消せる分はありません。運搬中の荷物はそのまま届きます。")

func _manifest(ui) -> void:
	var g=ui.game
	var top:=_row(_lower)
	_line(top,"運搬の依頼",19,B.MINT).size_flags_horizontal=Control.SIZE_EXPAND_FILL
	if g.transfer_queue.size()>1:
		_action(top,"待ちの分をすべて取り消す",_withdraw.bind(ui),"","plain").name="CancelTransfers"
	if ui._qty!=null: _action(top,"戻る",show_transfers.bind(ui),"back")
	var worker=g.transfer_worker
	if is_instance_valid(worker) and worker.ai.state==CharacterAI.State.XFER_MOVE:
		var dest:="作業場" if worker.ai.xfer_dir=="to_workshop" else "倉庫"
		_line(_lower,"%sが%s%d個を%sへ運んでいます。"%[worker.char_name,ItemDB.name_of(worker.carrying),worker.carry_n,dest],18,B.GOLD)
	elif not g.transfer_queue.is_empty():
		var names:=Plan.worker_names(g,GameData.Job.HAUL)
		if names=="担当なし":_line(_lower,"今は運べる仲間がいません。「仲間」で運搬の担当を選ぼう。",18,B.ALERT,true)
		elif is_instance_valid(worker):_line(_lower,"%sが荷物を取りに行きます。"%worker.char_name,18,B.GOLD)
		else:_line(_lower,"運べる仲間　"+names,18,B.MUTED)
	if g.transfer_queue.is_empty():
		_line(_lower,"運搬待ちはありません。左で品を選ぶと、仲間に運搬を頼めます。",17,B.MUTED,true)
	for task in g.transfer_queue:
		var row:=_row(_lower)
		row.add_child(ItemWidgets.icon(task.item,32))
		var dest:="作業場" if task.dir=="to_workshop" else "倉庫"
		_line(row,"%s ×%d　→　%s" % [ItemDB.name_of(task.item),task.n,dest],18).size_flags_horizontal=Control.SIZE_EXPAND_FILL
		var stop:=_action(row,"取り消す",_withdraw_one.bind(ui,task.item,task.dir),"","plain",132)
		stop.name="Withdraw_%d_%s"%[task.item,task.dir] if g.transfer_queue.size()>1 else "CancelTransfers"
		stop.tooltip_text="%sを%sへ運ぶ依頼だけを取り消します。"%[ItemDB.name_of(task.item),dest]

func reset(ui) -> void:
	_page=0
	_queue=false
	ui._detail.get_parent().scroll_vertical=0

func detail(ui) -> void:
	var s:ItemStack=ui.selected_stack()
	ui._msg=_footer
	_footer.text=ui._msg_text if ui._msg_text else "使い道を押すと、材料や装備を確認できます。注文したら仲間が自分で材料を運びます。"
	if _queue and ui._msg_text.is_empty():
		_footer.text="取り消せるのは運搬待ちの分です。すでに運んでいる分はそのまま届きます。"
	_footer.tooltip_text=_footer.text
	if s==null:
		_line(ui._detail,"倉庫は空です。" if ui._tab==0 else "作業場で動かせる品はありません。",21,B.MINT)
		_line(ui._detail,"製作を頼むと、必要な材料は仲間が自分で運びます。",18,B.IVORY,true)
	elif not ui._matches(s.item):
		_line(ui._detail,"検索結果から品を選んでください。",20,B.MINT)
		_line(ui._detail,"前に選んだ品は、検索を消すともう一度表示します。",17,B.MUTED,true)
	else:
		_headline(ui,s)
		_controls(ui,s)
	_limits_if_empty(ui)
	_lower=_tile(ui._detail)
	if _queue or ui._qty==null:
		_manifest(ui)
		return
	_build_links(ui,s.item)
	_draw_links(ui)

func _limits_if_empty(ui) -> void:
	if ui._qty!=null:return
	_limits=null
	if not ui._query.is_empty():
		_action(ui._detail,"検索を消す",_clear_filter.bind(ui),"back","plain")

func _clear_filter(ui) -> void:
	ui._search.clear()
	ui._on_search_changed("")
