extends Control
## The station uses the same stock, queue, loadout and install confirmation
## as the ship. Looking at either picture never creates a payment token.
const B := preload("res://ui/voyage/brass.gd")
const Data := preload("res://ui/voyage/refit_data.gd")
const Plan := preload("res://ui/craftdesk/plan.gd")
const Guide := preload("res://ui/workshop_guide.gd")
const Goal := preload("res://bridge/quarry_armor_goal.gd")
const Preview := preload("res://ui/quarry_armor_vehicle_preview.gd")
const I := GameData.Item
const EDGE := Color("43717a")
const INSET := Color("173440")
const STRIPE := Color("20434a")
const ID := "armor_plate_kit"

var game
var workshop
var preview
var current_view: Button
var after_view: Button
var goal_button: Button
var craft_button: Button
var install_button: Button
var materials: Label
var effect: Label
var status: Label
var showing_after := true
var _readouts := {}
var _smelt: Button
var _watch: Button
var _resume: Button
var _paused_runs := 0
var _hunt: Button
var _nearby: Array = []

func _label(id: String, box: Rect2, text := "", px := 18, tint := B.IVORY, center := false) -> Label:
	var field := B.text(text,px,tint)
	field.name = id
	field.clip_text = true
	if center: field.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_readouts[id] = field
	B.put(self,field,box)
	return field

func _say(id: String, text: String, tint := B.IVORY) -> void:
	var field: Label = _readouts[id]
	if field.text != text: field.text = text
	if field.get_theme_color("font_color") != tint:
		field.add_theme_color_override("font_color",tint)

func _button(title: String, key: String, cb: Callable, x: int, y: int, width: int, tone := "sea") -> Button:
	return B.put(self,B.button(title,key,cb,tone),Rect2(x,y,width,46))

func _ready() -> void:
	name = "ArmorWorkshop"
	custom_minimum_size = Vector2(1168,624)
	var icon := ItemWidgets.icon(I.ARMOR_PLATE_KIT,44)
	icon.name = "ArmorKitIcon"
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	B.put(self,icon,Rect2(0,0,44,44))
	_label("Title",Rect2(54,0,237,46),"鉄板のよろい",28,B.GOLD)
	_label("Objective",Rect2(294,0,463,46),"",18,B.MUTED)
	goal_button = _button("目標にする","guide",_toggle_goal,770,0,184)
	goal_button.name = "SelectArmorGoal"
	_button("加工場に戻る","back",workshop.close_armor_goal,966,0,202,"plain")
	_build_exterior()
	_build_table()
	_build_supply()
	refresh()

func _build_exterior() -> void:
	B.board(self,Rect2(0,60,588,307),EDGE,Color("10212d"))
	preview = Preview.new()
	preview.game = game
	B.put(self,preview,Rect2(9,68,570,237))
	current_view = _button("いまの外装","",_show_exterior.bind(false),16,308,272)
	after_view = _button("つけた姿","",_show_exterior.bind(true),300,308,272)
	_label("Installed",Rect2(16,308,556,46),"",20,B.MINT,true)

func _build_table() -> void:
	B.board(self,Rect2(602,60,566,307),EDGE,INSET)
	effect = _label("Effect",Rect2(620,68,203,38),"固定性能",20,B.GOLD)
	_label("Before",Rect2(830,68,80,38),"いま",18,B.MUTED,true)
	_label("After",Rect2(926,68,108,38),"つけると",18,B.MUTED,true)
	_label("Delta",Rect2(1040,68,110,38),"差",18,B.MUTED,true)
	for i in 3:
		var y := 111 + 53*i
		B.board(self,Rect2(615,y,540,47),STRIPE,STRIPE)
		_label("Stat%d"%i,Rect2(627,y,202,47),"",19)
		_label("Now%d"%i,Rect2(830,y,80,47),"",21,B.IVORY,true)
		_label("To%d"%i,Rect2(910,y,22,47),"→",18,B.MUTED,true)
		_label("New%d"%i,Rect2(935,y,90,47),"",21,B.MINT,true)
		_label("Diff%d"%i,Rect2(1035,y,115,47),"",19,B.MINT,true)
	_label("Impact",Rect2(621,274,530,38),"",20)
	_label("Load",Rect2(621,315,530,38),"",17,B.MUTED)

func _build_supply() -> void:
	B.board(self,Rect2(0,381,731,243),EDGE,INSET)
	materials = _label("Materials",Rect2(16,389,343,36),"",21,B.GOLD)
	_label("Bench",Rect2(367,389,348,36),"",18,B.MUTED).horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_label("Free",Rect2(16,430,183,30),"使える数 / 必要",17,B.MUTED,true)
	_label("Owned",Rect2(203,430,66,30),"倉庫",17,B.MUTED,true)
	_label("Shelf",Rect2(274,430,74,30),"作業場",17,B.MUTED,true)
	_label("Held",Rect2(353,430,112,30),"予約・予定",17,B.MUTED,true)
	_label("Place",Rect2(477,430,238,30),"集める場所・作り方",17,B.MUTED)
	for i in 2:
		var y := 463 + 45*i
		var item := ItemWidgets.icon([I.IRON,I.HIDE][i],34)
		item.mouse_filter = Control.MOUSE_FILTER_IGNORE
		B.put(self,item,Rect2(16,y+2,34,34))
		_label("Use%d"%i,Rect2(58,y,143,38),"",19)
		_label("Stored%d"%i,Rect2(203,y,66,38),"",19,B.IVORY,true)
		_label("Room%d"%i,Rect2(274,y,74,38),"",19,B.IVORY,true)
		_label("Claim%d"%i,Rect2(353,y,112,38),"",19,B.IVORY,true)
	_label("Source0",Rect2(477,463,238,38),"谷の鉄鉱石を炉で溶かす",17)
	_hunt = _button("狩りの依頼へ","map",_open_hunt,477,504,238,"plain")
	_hunt.name = "FindHide"
	status = _readouts.Use0
	_smelt = _button("鉄を作る","work",_open_smelt,16,564,238)
	craft_button = _button("キットの注文へ","work",_open_recipe,266,564,449)
	B.board(self,Rect2(745,381,423,243),EDGE,INSET)
	_label("Step",Rect2(761,389,391,36),"2　舟に取り付ける",21,B.GOLD)
	_label("Kits",Rect2(761,430,391,36),"",18)
	_label("Report",Rect2(761,473,391,37),"",19)
	_label("Hint",Rect2(761,513,391,37),"",17)
	install_button = _button("装着を確認","hull",_install,761,564,391)
	_watch = _button("仲間の仕事を見る","inside",_watch_order,761,564,391)
	_resume = _button("注文を再開","go",_resume_order,761,564,391,"gold")

func _show_exterior(after: bool) -> void:
	showing_after = after and game.base.vehicle_loadout.armor == "none"
	if preview.after != showing_after:
		preview.set_after(showing_after)
	B.dress(current_view,"check" if not showing_after else "","plain" if showing_after else "on")
	B.dress(after_view,"check" if showing_after else "","on" if showing_after else "plain")

func _toggle_goal() -> void:
	game.set_meta("quarry_armor_goal_active",not game.get_meta("quarry_armor_goal_active",false))
	refresh()

func _performance(data: Dictionary) -> void:
	current_view.visible = not data.fitted
	after_view.visible = not data.fitted
	_readouts.Installed.visible = data.fitted
	_say("Installed","いまの外装　%s" % data.from,B.MINT)
	_say("Effect","固定性能" if not data.fitted else data.from,B.GOLD)
	_say("After","装着済み" if data.fitted else "つけると",B.MUTED)
	_show_exterior(showing_after)
	for i in 3:
		var line: Dictionary = data.stats[i]
		_say("Stat%d"%i,line.name)
		_say("Now%d"%i,line.from)
		_say("New%d"%i,line.to,line.color)
		_say("Diff%d"%i,line.delta,line.color)
		_readouts["To%d"%i].text = "＝" if data.fitted else "→"
	var defense := "装着中のよろいは取り外し・交換ができません。"
	if not data.fitted:
		var hit: float = game.vehicle_test_enemy_damage()
		var reduction: float = game.base.damage_after_armor(hit) - float(data.stats[1].to)
		defense = "舟が攻撃 %.0f を受けたとき、被害が %.0f 減ります。" % [hit,reduction]
	_say("Impact",defense,B.MINT if not data.fitted else B.GOLD)
	var note := "仲間自身の防御や、舟の耐久は変わりません。"
	if not data.fitted:
		var size_of_kit: int = game.storage.item_weight(I.ARMOR_PLATE_KIT)
		var extra := int(VehicleLoadout.part("armor","plate").weight) - size_of_kit
		note = "キットの重さ %d が装甲に移り、舟の総積載は変わりません。" % size_of_kit if extra == 0 else "キットを装着したときの総積載の変化　%+d" % extra
	_say("Load",note,B.MUTED)

func _material_name(item: int) -> String:
	# The older dedicated quarry scenario used 鉄材 on both the goal and
	# the field HUD. The voyage uses the inventory name throughout.
	if item == I.IRON and not game.get_meta("quarry_winch_trial",false): return "鉄材"
	return ItemDB.name_of(item)

func _ingredients(goal: Dictionary, pending: bool, fitted: bool) -> void:
	var recipe := GameData.recipe_by_id(ID)
	var extra: bool = pending or fitted or goal.kit_bank>0
	var title := "キットをもう1個作るなら" if extra else "1　鉄板装甲キットを作る"
	_say("Materials","装甲キットの作り方" if fitted else title,B.GOLD)
	var bench := "作業台 Lv.2以上" if goal.bench_ready else "作業台 Lv.2が必要"
	_say("Bench","%s　　基準 %.1f秒 ＋ 運ぶ時間"%[bench,recipe.time],B.MUTED if goal.bench_ready else B.ALERT)
	var planned := ProductionPlan.requested_inputs(game,true)
	var enough := true
	var needs_iron := false
	for i in 2:
		var item: int = [I.IRON,I.HIDE][i]
		var row := Plan.material(game,item,planned)
		var need: int = recipe["in"][item]
		var spare: int = row.unpromised
		var held: int = row.warehouse + row.bench - spare
		if spare < need:
			enough = false
			if item == I.IRON: needs_iron = true
		_say("Use%d"%i,"%s %d / %d"%[_material_name(item),spare,need],B.MUTED if extra else (B.MINT if spare>=need else B.ALERT))
		_say("Stored%d"%i,str(row.warehouse))
		_say("Room%d"%i,str(row.bench))
		_say("Claim%d"%i,str(held),B.GOLD if held else B.MUTED)
	_show_hunt(not extra and goal.hide_missing>0)
	_smelt.text = "鉄の作り方" if not needs_iron or extra else "鉄の注文へ"
	_smelt.tooltip_text = Plan.source(I.IRON)
	B.dress(_smelt,"work","on" if not extra and needs_iron else "plain")
	var ready: bool = goal.bench_ready and enough and game.storage.transform_limit(recipe)>0
	craft_button.text = "注文の内容を見る" if pending else ("キットの作り方" if extra else ("キットの注文へ" if ready else "材料を確認・先に予約"))
	B.dress(craft_button,"work","gold" if ready and not extra else "sea")

func _show_hunt(needed: bool) -> void:
	_nearby = CraftUI.local_hunt_sources(game,GameData.creature_sources_for(I.HIDE))
	var best := 0
	var animal := ""
	for species in _nearby:
		var count: int = GameData.hunting_drops(species,game).get(I.HIDE,0)
		if count > best:
			best = count
			animal = GameData.CREATURES[species].name
	_hunt.text = "%sの狩りへ" % animal if best else "獲物なし　場所を見る"
	_hunt.tooltip_text = "%s 1体から皮%d枚。依頼は次の画面で選べます。" % [animal,best] if best else "この近くに皮をとれる生き物がいません。移動中はドードーの狩りもできます。"
	B.dress(_hunt,"map","sea" if needed else "plain")

# Open the actual order details on the hide row. This is a navigation action:
# only the existing explicit hunt / cancel buttons can issue instructions.
func _open_hunt() -> void:
	_open_recipe()
	game.craft_ui.open_hunt_source(I.HIDE)

func _delivery(data: Dictionary, goal: Dictionary, progress: String) -> void:
	var available: int = game.warehouse_discard_available(I.ARMOR_PLATE_KIT)
	_say("Kits","倉庫 %d　予約 %d　使えるキット %d 個"%[goal.kit_bank,goal.kit_bank-available,available])
	var report := "倉庫にキットが届くと使えます"
	var hint := "先に材料を集めて、注文しましょう。"
	var tint := B.IVORY
	if data.fitted:
		report = "%sを装着中" % data.from
		tint = B.MINT
		hint = "キットや材料の追加は不要です。"
	elif data.ok:
		report = "キット1個で取り付けられます"
		tint = B.MINT
		hint = "一度つけると外せません。"
	elif goal.kit_bank > 0:
		report = "倉庫のキットは予約中です" if available == 0 else "今は装着できません"
		tint = B.ALERT
		hint = "運ぶ予定を倉庫で確認しよう。" if available == 0 else "積み荷と予約分を確認しよう。"
	elif not progress.is_empty():
		report = progress
		tint = B.GOLD
		hint = "倉庫に届いた後で取り付けられます。"
	elif not goal.bench_ready:
		report = "作業台 Lv.2が必要です"
		hint = "製作の「建設・強化」で作業台を強化しよう。"
		tint = B.ALERT
	elif not goal.capacity_ok:
		report = "倉庫の空きが足りません"
		hint = "荷物を減らして場所を空けよう。"
		tint = B.ALERT
	elif goal.craft_ready:
		report = "材料がそろいました"
		hint = "注文すると仲間が作って運びます。"
		tint = B.MINT
	elif goal.iron_missing and not goal.furnace_ready:
		report = "鉄を作るには炉が必要です"
		hint = "先に建設画面で炉を用意しよう。"
	elif goal.iron_missing and goal.smelt_ordered:
		report = "鉄の注文があります"
		hint = "鉄が届いてから材料の数を見よう。"
	else:
		var missing: PackedStringArray = []
		if goal.iron_missing>0: missing.append("%s%d個" % [_material_name(I.IRON),goal.iron_missing])
		if goal.hide_missing>0: missing.append("皮%d枚" % goal.hide_missing)
		if not missing.is_empty():
			report = "あと%sが必要です" % "と".join(missing)
			tint = B.GOLD
		hint = "材料を集める前に予約もできます。"
	_paused_runs = _resumable_runs()
	if _paused_runs > 0:
		report = "キットの注文を保留中"
		hint = "再開するのはこのキットの注文だけです。"
		_resume.text = "キットの注文を再開　%d回分" % _paused_runs
	var wait_for_skin: bool = goal.needs_materials and goal.hide_missing>0 and goal.bench_ready and goal.capacity_ok and goal.iron_missing==0
	if not data.fitted and wait_for_skin and (progress.is_empty() or ProductionPlan.pending_count(game,ID)>ProductionPlan.pending_count(game,ID,true)):
		hint = "皮の行から狩りを頼めます。"
		if _nearby.is_empty():
			hint = "道中のドードーも皮を落とします。"
		elif Plan.worker_names(game,GameData.Job.HUNT) == "担当なし":
			hint = "仲間の「仕事・能力」で狩猟に星を。"
	_say("Step","2　装着完了" if data.fitted else "2　舟に取り付ける",B.MINT if data.fitted else B.GOLD)
	_say("Report",report,tint)
	_say("Hint",hint,B.MUTED)
	_resume.visible = _paused_runs > 0
	_watch.visible = not _resume.visible and not progress.is_empty() and not data.fitted and goal.kit_bank==0 and game.processing_handoff!=null
	install_button.visible = not (_watch.visible or _resume.visible)
	install_button.disabled = not data.ok
	install_button.text = "装着済み" if data.fitted else "装着を確認"
	install_button.tooltip_text = data.note
	B.dress(install_button,"hull","gold" if data.ok else "plain")

func refresh() -> void:
	var goal := Goal.snapshot(game)
	var data := Data.armor(game,Data.load_info(game))
	var active: bool = goal.active
	goal_button.text = "目標を外す" if active else "目標にする"
	goal_button.disabled = data.fitted and not active
	B.dress(goal_button,"check" if active else "guide","on" if active else "sea")
	var objective := "旧採石場で必要な数を表示中" if active else "目標にすると旧採石場で必要数が分かります"
	if data.fitted: objective = "目標達成！　装甲を取り付けました" if active and goal.armor_equipped else "装甲はすでに付いています"
	_say("Objective",objective,B.MINT if active else B.MUTED)
	var progress := Guide.state(game,ID)
	if progress.is_empty():
		if goal.kit_receiving>0: progress = "キットを倉庫に運んでいます"
		elif goal.kit_processing>0: progress = "キットを製作・運搬中です"
		elif ProductionPlan.pending_count(game,ID)>0: progress = Plan.status(game,ID)
	_performance(data)
	_ingredients(goal,not progress.is_empty(),data.fitted)
	_delivery(data,goal,progress)

func _open_smelt() -> void:
	workshop._open_recipe("smelt")

func _open_recipe() -> void:
	workshop._open_recipe(ID)

func _resumable_runs() -> int:
	var count := ProductionPlan.pending_count(game,ID,true)
	if count == 0 or count != ProductionPlan.pending_count(game,ID): return 0
	if game.base.vehicle_loadout.armor != "none" or game.storage.count_of(I.ARMOR_PLATE_KIT)>0: return 0
	var lane: Dictionary = game.processor.manual_status(ID)
	if lane.active or lane.output or lane.incoming or lane.loaded: return 0
	for w in game.workers:
		if w.carrying==I.ARMOR_PLATE_KIT and w.carry_source==Inventory.SOURCE_PROCESSING: return 0
	return count

func _resume_order() -> void:
	# The simulation may change while the panel is open. Recheck the number
	# of paused kit runs before executing the same command as the job list.
	if _paused_runs > 0 and _paused_runs == _resumable_runs():
		ProductionPlan.manage_pending(game,ID,"resume")
	refresh()

func _watch_order() -> void:
	workshop.gate.open_handoff_watch(ID)

func _install() -> void:
	if not game.base._armor_comparison("plate").ok:
		refresh()
		return
	workshop.close_armor_goal()
	workshop.gate.close_upgrade_panel()
	game.vehicle_ui.open()
	game.vehicle_ui.preview_armor("plate")
