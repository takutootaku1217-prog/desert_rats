extends PanelContainer
## Read the existing cargo/processor handoffs. All orders still go through
## request_order, the crew carries both ways, the hold credits the receipt.
const SMELT := "smelt"
const BATCH := "smelt_batch"
const Upgrade := preload("res://bridge/quarry_equipment_upgrades.gd")
const PATCH := "repair_stone"
const IRON := GameData.Item.IRON
const ORE := GameData.Item.IRON_ORE
const NAMES := {SMELT:"鉄",BATCH:"まとめ精錬",PATCH:"修理板"}
var game
var header:Label
var status:Label
var cabin:Button
var smelt:Button
var repair:Button
var timer:=0.0
var active_leg:=false
var manifest:={}
var provision:Label
var selected:=""
var state:=""
var inspected:=""
var _shown:={}
var _held:={}
var _retry_until:=0


func setup(g) -> void:
	game=g
	position=Vector2(846,14)
	custom_minimum_size=Vector2(418,0)
	add_theme_stylebox_override("panel",UIKit.box(Color("142f32f5"),Color("569891"),5,9))
	var stack:=VBoxContainer.new()
	stack.add_theme_constant_override("separation",6)
	add_child(stack)
	header=UIKit.lbl("",18,UIKit.GOLD)
	stack.add_child(header)
	status=UIKit.lbl("",17,UIKit.MINT)
	stack.add_child(status)
	var line:=HBoxContainer.new()
	line.add_theme_constant_override("separation",6)
	stack.add_child(line)
	smelt=UIKit.button("鉄を精錬",_activate.bind(SMELT))
	repair=UIKit.button("修理板",_activate.bind(PATCH))
	watch_order(smelt,SMELT)
	watch_order(repair,PATCH)
	cabin=UIKit.button("車内を見る",toggle)
	for button in [smelt,repair,cabin]:
		button.add_theme_font_size_override("font_size",17)
		button.custom_minimum_size=Vector2(124,44)
		button.alignment=HORIZONTAL_ALIGNMENT_CENTER
		button.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		line.add_child(button)
	provision=UIKit.lbl("",16,UIKit.C_TEXT)
	stack.add_child(provision)
	for l in [header,status,provision]:
		l.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
		l.custom_minimum_size.x=394
	repair.tooltip_text="木材1・石1で修理板1。着手前の注文の順だけ変えます。"

func toggle():
	game.base_view.set_travel_cabin(not game.base_view.cabin)
	timer=0.0

func waiting(id:String) -> int:
	return ProductionPlan.pending_count(game,id)

# Sales normally hold just the first unit of each recipe. Planning a new
# multi-unit travel order must account for the entire queue (as upgrades do).
func uncommitted(item:int)->int:
	return maxi(0,game.warehouse_discard_available(item)-int(ProductionPlan.held_for_orders(game,true).get(item,0)))

func room_for(id:String) -> int:
	var recipe:=GameData.recipe_by_id(id)
	var n:int=3 if id==SMELT else 1
	for item in recipe["in"]:
		n=mini(n,floori(float(uncommitted(item))/recipe["in"][item]))
	return n

func outstanding(id:String) -> Dictionary:
	var logbook:Dictionary=game.processing_handoff.records
	for key in logbook:
		var record:Dictionary=logbook[key]
		if record.recipe==id and not record.cancelled and record.stored<0: return record
	return {}

# Never replace an accepted order when the furnace level, ore balance
# or priority changes. With less than three free ore use the normal recipe.
func smelting_choice()->String:
	for id in [SMELT,BATCH]:
		if not outstanding(id).is_empty():return id
	if game.quarry_upgrades and game.quarry_upgrades.levels.furnace>0 and room_for(BATCH)>0:
		return BATCH
	return SMELT

func next_use()->String:
	if not game.quarry_upgrades:return ""
	for unit in game.workers:
		if unit.tools.get("mine",-1)==GameData.Item.PICKAXE:
			var visit:Dictionary=game.get_meta("jade_valley",{})
			if visit.get("tip",false):
				var spots:Array=visit.get("tide",{}).get("spots",[])
				if spots.any(func(r):return r[2]=="core"):return "装着済み　磯靴・澄晶刃　干潟で深層晶柱を採掘可"
				if spots.any(func(r):return r[2]=="gem"):return "干潟に残した澄晶あり　浜で回収"
				var spare:int=game.town.available(GameData.Item.PRISM)
				if spare>0:return "深層は回収済み　Aで澄晶%d個を売却可"%spare
				if spots.any(func(r):return r[2]=="crystal"):return "深層は回収済み　干潟に浅い晶柱あり"
				return "深層は回収済み　谷や段丘で補給"
			if visit.get("boots",false):return "磯靴で干潟の晶柱へ　澄晶2・潮麻1で澄晶刃"
			if visit.get("wind",{}).get("receipts",0)>=3:
				return "段丘で磯靴 → 干潟の晶柱　鉄%d/1　石%d/1" % [uncommitted(IRON),uncommitted(GameData.Item.STONE)]
			return "%sの鉄製ピッケル　谷・段丘の硬い露頭へ" % unit.char_name
	if game.storage.count_of(GameData.Item.PICKAXE)>0:return "鉄製ピッケルは倉庫にあります。舟の加工場で装備"
	var pick:=GameData.recipe_by_id("tool_pick")
	var bench:Dictionary=Upgrade.DEFINITIONS.workbench
	var base:bool=game.quarry_upgrades.levels.workbench==0
	var label:="作業台と鉄製ピッケル" if base else "鉄製ピッケル"
	# Only show presently unreserved material, never carried ore as finished iron.
	for k in [IRON,GameData.Item.WOOD]:
		var price:=int(pick["in"][k])+(int(bench.materials[k]) if base else 0)
		label+="　%s%d/%d" % [("鉄" if k==IRON else "木"),uncommitted(k),price]
	if base:label+="　%d/%d Cr" % [game.town.credits,bench.credits]
	return label

# Both layouts use the same offer. Snapshot scalar IDs, never live records.
# "first" resumes every queued unit of the recipe, even on other tickets.
func _offer(id:String) -> Dictionary:
	var orders:=[]
	var records:Dictionary=game.processing_handoff.records
	for key in records:
		var row:Dictionary=records[key]
		if row.recipe==id and not row.cancelled and row.stored<0:
			orders.append([key,row.get("ticket",key)])
	var pending:=[]
	var paused:=false
	var first:=true
	if not orders.is_empty():
		for queue in [game.production_orders,game.craft_queue]:
			for q in queue:
				if q.id!=id:continue
				pending.append([q.get("handoff_id",0),q.n,q.get("paused",false)])
				if q.get("paused",false):paused=true
				if queue[0].id!=id:first=false
	return {"id":id,"orders":orders,"qty":room_for(id) if orders.is_empty() else 0,
		"pending":pending,"paused":paused,"first":first}

func watch_order(button:Button,id:String) -> void:
	# A second press in the same frame owns a different release token.
	button.button_down.connect(func():_held[button]=_shown.get(id,{}).duplicate())
	# A cancelled drag also emits button_up. Keep the offer through pressed,
	# whichever signal comes first for this input device.
	button.button_up.connect(func():_release.call_deferred(button,_held.get(button)))
	button.visibility_changed.connect(func():
		if not button.is_visible_in_tree():_held.erase(button))

func _release(button:Button,offer) -> void:
	if _held.has(button) and is_same(_held[button],offer):
		_held.erase(button)
		timer=0

func _activate(id:String) -> void:
	prioritize(id,smelt if id==SMELT else repair)

func prioritize(id:String,button:Button=null) -> void:
	if not visible or not active_leg: return
	var expected:Dictionary=_held.get(button,_shown.get(id,{}))
	_held.erase(button)
	if button!=null and (button.disabled or not button.is_visible_in_tree()):return
	if id==SMELT:id=smelting_choice()
	var offer:=_offer(id)
	timer=0
	if button!=null and expected!=offer:
		_retry_until=Time.get_ticks_msec()+2500
		return
	_retry_until=0
	selected=id
	inspected=""
	if offer.orders.is_empty():
		var qty:int=offer.qty
		if qty<=0:
			inspected=id
			return
		game.request_order(id,qty)
	ProductionPlan.manage_pending(game,id,"first")
	game.base_view.set_travel_cabin(true)
	print("PASSAGE priority ",id," ore=",game.storage.count_of(ORE)," iron=",game.storage.count_of(IRON)," fuel=",game.base.fuel," waiting=",game.production_orders.map(func(q): return q.handoff_id))

func detail(id:String) -> String:
	var row:=outstanding(id)
	if row.is_empty():
		if room_for(id)<=0:
			if id==PATCH:
				return "修理板に木材1・石1が必要　谷の近場で補給"
			if game.storage.count_of(ORE)>0: return "鉄鉱石が不足　倉庫の鉱石は他の仕事で予約中"
			return "鉄鉱石が不足　谷で掘って舟に届けよう"
		if id==PATCH:return "木材1＋石1 → 修理板1"
		if game.base.fuel<ProductionPlan.FURNACE_DISPATCH_FUEL:return "精錬はタンク燃料%d以上で搬入" % int(ProductionPlan.FURNACE_DISPATCH_FUEL)
		if id==BATCH:return "炉Lv1　鉄鉱石3＋燃料6 → 鉄3"
		return "鉄鉱石1＋燃料3 → 鉄1　最大3個ずつ"
	if row.finished>=0: return "完成品を倉庫へ"
	if row.started>=0: return "加工中"
	if row.materials>=0: return "仲間を待っています"
	for unit in game.workers:
		if unit.ai.haul_recipe.get("id","")==id and unit.ai.state in [CharacterAI.State.HAUL_TAKE,CharacterAI.State.HAUL_MOVE]:
			return unit.char_name+"が材料を運んでいます"
	if waiting(id)==0: return "仲間が材料を運んでいます"
	return preload("res://ui/craftdesk/plan.gd").status(game,id)

func refresh(active:bool) -> void:
	if not game.processing_handoff:
		hide()
		return
	if active!=active_leg:
		active_leg=active
		timer=0.0
		_shown.clear()
		_held.clear()
		_retry_until=0
		if active:
			manifest.clear()
			for key in game.processing_handoff.records:
				manifest[key]=game.processing_handoff.records[key].received
			selected=""
			inspected=""
			state=""
		else:
			print("PASSAGE arrived iron=",game.storage.count_of(IRON)," ore=",game.storage.count_of(ORE)," fuel=",game.base.fuel)
	if not visible or not _held.is_empty(): return
	timer-=get_process_delta_time()
	if timer>0.0: return
	timer=.2
	var iron:int=game.storage.count_of(IRON)
	var ore:int=game.storage.count_of(ORE)
	var stored:=0
	var boards:=0
	for key in game.processing_handoff.records:
		var row:Dictionary=game.processing_handoff.records[key]
		var landed:=maxi(0,int(row.received)-int(manifest.get(key,0)))
		if row.recipe in [SMELT,BATCH]:stored+=landed
		elif row.recipe==PATCH:boards+=landed
	# A handoff receipt counts deliveries even if an item was used later.
	# Do not count a completed board still in the lane or in someone's hands.
	if boards or not outstanding(PATCH).is_empty():
		var kits:int=game.storage.count_of(GameData.Item.REPAIR_KIT)
		header.text="倉庫　鉄鉱石%d　鉄%d　修理板%d　今便 鉄+%d 板+%d"%[ore,iron,kits,stored,boards]
	else:
		header.text="舟の加工場　鉄鉱石 %d　鉄 %d" % [ore,iron]
		if stored:header.text+="　この便 ＋%d" % stored
	var order_id:=smelting_choice()
	var focus:=selected
	if focus=="":
		focus=order_id if not outstanding(order_id).is_empty() or outstanding(PATCH).is_empty() else PATCH
	elif outstanding(focus).is_empty() and not inspected:
		if not outstanding(PATCH).is_empty():focus=PATCH
		elif not outstanding(order_id).is_empty():focus=order_id
	var info:=detail(focus)
	if not outstanding(focus).is_empty():
		info="%s　%s" % [NAMES[focus],info]
		if waiting(focus)>0:info+="　待ち %d" % waiting(focus)
	elif (stored or boards) and not inspected:
		var arrived:=PackedStringArray()
		if stored:arrived.append("鉄%d"%stored)
		if boards:arrived.append("修理板%d"%boards)
		info="・".join(arrived)+" を舟に届けました"
	status.text="材料か注文が変わりました。もう一度選んでね" if Time.get_ticks_msec()<_retry_until else info
	var guided:bool=game.get_meta("guide_on",true)
	provision.visible=guided
	var smelting:bool=not outstanding(order_id).is_empty()
	var can_smelt:bool=not smelting and room_for(order_id)>0 and game.base.fuel>=ProductionPlan.FURNACE_DISPATCH_FUEL
	var to_town:bool=game.quarry_town_loop!=null and game.quarry_town_loop.destination=="a_start"
	var suggest:bool=guided and can_smelt and to_town and iron<2 and not stored and game.quarry_upgrades.levels.workbench==0
	UIKit.prompt(smelt,suggest)
	provision.text=next_use()
	if suggest:provision.text="帰り道に、道具用の鉄を作ろう。"
	elif to_town and game.town.supply=="accepted" and not smelting:
		if game.town.available(game.town.supply_item)>=game.town.supply_count:
			provision.text="街の交易所で%sを渡そう。"%game.town.supply_text()
		else:
			provision.text="街の依頼　%s　使える分 %d個"%[game.town.supply_text(),game.town.available(game.town.supply_item)]
	elif not to_town and not smelting and not can_smelt and iron==0:provision.text="移動は自動です。着いたら場所を選ぼう。"
	smelt.tooltip_text=("炉Lv1。鉄鉱石3個・燃料6で鉄3個。" if order_id==BATCH else "最大3回。鉄鉱石1個と燃料3で鉄1個。")+"手配済みなら着手前の順だけ変更。"
	if state!=info:
		state=info
		print("PASSAGE ",state," iron=",iron," ore=",ore," received=",stored," at=",game.processing_handoff.clock)
	for button in [smelt,repair]:
		var id:=order_id if button==smelt else PATCH
		var offer:=_offer(id)
		_shown[SMELT if button==smelt else PATCH]=offer
		if offer.orders.is_empty():
			var n:int=offer.qty
			button.disabled=n==0
			if id==PATCH:
				button.text="修理板を作る" if n else "修理板・不足"
				if not n:
					var needs:PackedStringArray=[]
					if uncommitted(GameData.Item.WOOD)<1:needs.append("木材")
					if uncommitted(GameData.Item.STONE)<1:needs.append("石")
					repair.tooltip_text="修理板1枚に木材1・石1。足りないもの　"+"・".join(needs)
				else:repair.tooltip_text="木材1・石1で修理板1。着手前の注文の順だけ変えます。"
			else:
				button.text="鉄を作る×%d"%(3 if id==BATCH else n) if n else "鉱石不足"
		else:
			var in_line:bool=not offer.pending.is_empty()
			var first:bool=in_line and offer.first
			button.disabled=not in_line
			var label:String="鉄" if id==BATCH else NAMES[id]
			if offer.paused:
				button.text=label+"を再開"
				button.tooltip_text="保留を解除し、材料を運ぶ前の注文を優先します。"
			else:
				button.text=label+("・優先中" if first else ("を優先" if in_line else "・進行中"))
				button.tooltip_text="材料を運ぶ前の注文を優先します。" if in_line else "もう作業を始めています。"
	cabin.text="外を見る" if game.base_view.cabin else "舟内を見る"
