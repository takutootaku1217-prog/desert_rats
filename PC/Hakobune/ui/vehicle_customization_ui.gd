class_name VehicleCustomizationUI
extends CanvasLayer
## The road keeps moving while this panel is open. Only the final confirmation
## begins a paid transaction. All comparisons read the live loadout and cargo.
const B := preload("res://ui/voyage/brass.gd")
const Levels := preload("res://ui/voyage/levels.gd")
const Data := preload("res://ui/voyage/refit_data.gd")
const Preview := preload("res://ui/quarry_armor_vehicle_preview.gd")
const PAGES := ["装甲","荷台・けん引","整備","試作部品","試し撃ち"]
const ICONS := ["hull","load","fix","work","bell"]
const COLOR_LINE := Color("38606a")
const COLOR_FIELD := Color("152f3a")
const GAUGE_W := 174
const COLOR_ROW := Color("1c3e49")
var game
var _overlay: Control
var _armor_dialog: ConfirmationDialog
var _armor_token := -1
var _preset_dialog: ConfirmationDialog
var _panel: Panel
var _preview
var _page := 0
var _slot := "chassis"
var _part := "medium"
var _after := false
var _tabs: Array[Button] = []
var _fields := {}
var _gauges := {}
var _buttons := {}
var _stats := []
var _actions := []
var _ribbon: Panel
var _body: Panel
var _badge: TextureRect
var _current: Button
var _try: Button
var _slot_buttons := {}
var _choices: Array[Button] = []
var _shoot := []
var _update_left := 0.0
var _message := ""
var _message_time := 0.0
var _last := ""
var _repair_target := -1

func _ready() -> void:
	layer = 28
	process_mode = Node.PROCESS_MODE_ALWAYS
	_overlay = ColorRect.new()
	_overlay.color = Color("071723df")
	_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_overlay)
	_panel = B.board(_overlay, Rect2(16,14,1248,692))
	_panel.name = "Refit"
	_label(_panel,"title","舟の改造",Rect2(24,8,176,52),28,B.GOLD)
	_label(_panel,"weight","",Rect2(220,9,826,50),19,B.IVORY)
	var back := _button(_panel,"Back","戻る  (V / Esc)","back",close,Rect2(1046,11,182,45),"plain")
	back.tooltip_text = "V または Esc で閉じます"
	for i in PAGES.size():
		_tabs.append(_button(_panel,"Tab%d" % i,PAGES[i],ICONS[i],_show.bind(i),Rect2(20+243*i,72,235,47)))
	_build_ship()
	_build_inspector()
	_armor_dialog = _dialog("鉄板装甲を取り付けますか？","キット1個で装着",_confirm_armor)
	_armor_dialog.dialog_hide_on_ok = false
	_armor_dialog.canceled.connect(_cancel_armor)
	_armor_dialog.close_requested.connect(_cancel_armor)
	_preset_dialog = _dialog("戦闘の試作セット","試作セットに変える",_combat_preset)
	_preset_dialog.dialog_hide_on_ok = false
	_preset_dialog.dialog_text = "3階建ての試作車に変えます。外観・操作が変わります。\n装甲はそのままです。試験弾薬は12発になります。\n積載制限が外れ、この画面では元に戻せません。"
	_overlay.hide()
	set_process(false)

func _label(parent: Control, key: String, text: String, box: Rect2, px := 18, tint := B.IVORY, center := false) -> Label:
	var l := B.text(text,px,tint)
	l.name = key
	l.clip_text = true
	if center: l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	B.put(parent,l,box)
	_fields[key] = l
	return l

func _say(key: String, text: String, tint := B.IVORY) -> void:
	var l: Label = _fields[key]
	if l.text != text: l.text = text
	if l.get_theme_color("font_color") != tint: l.add_theme_color_override("font_color",tint)

func _button(parent: Control, key: String, text: String, icon: String, cb: Callable, box: Rect2, tone := "sea", px := 18) -> Button:
	var b := B.button(text,icon,cb,tone,px)
	b.name = key
	B.put(parent,b,box)
	_buttons[key] = b
	return b

func _dialog(title: String, action: String, cb: Callable) -> ConfirmationDialog:
	var d := ConfirmationDialog.new()
	d.title = title
	d.ok_button_text = action
	d.cancel_button_text = "やめる（消費なし）"
	d.dialog_autowrap = false
	d.unresizable = true
	d.exclusive = true
	d.confirmed.connect(cb)
	add_child(d)
	d.add_theme_stylebox_override("panel",B.plate(B.DARK,B.EDGE,18))
	d.add_theme_font_override("title_font",GameData.font())
	d.get_label().add_theme_font_override("font",GameData.font())
	d.get_label().add_theme_font_size_override("font_size",20)
	d.get_label().add_theme_color_override("font_color",B.IVORY)
	d.get_label().add_theme_constant_override("line_spacing",6)
	for b in [d.get_ok_button(),d.get_cancel_button()]:
		b.add_theme_font_override("font",GameData.font())
		b.custom_minimum_size = Vector2(230,48)
		B.dress(b,"check" if b == d.get_ok_button() else "back","gold" if b == d.get_ok_button() else "plain",18)
	return d

func _build_ship() -> void:
	var p := B.board(_panel,Rect2(20,133,518,541),COLOR_LINE,COLOR_FIELD)
	_label(p,"frame","",Rect2(16,8,324,36),20,B.GOLD)
	_label(p,"shield","",Rect2(346,8,154,36),18,B.MINT,true)
	var picture := B.board(p,Rect2(14,48,490,204),COLOR_LINE,Color("0c202a"))
	_preview = Preview.new()
	_preview.game = game
	_preview.name = "Vehicle"
	B.put(picture,_preview,Rect2(4,2,482,200))
	_current = _button(p,"Now","いまの外装","",_set_after.bind(false),Rect2(16,265,236,44))
	_try = _button(p,"Try","装甲の見た目","",_set_after.bind(true),Rect2(264,265,236,44))
	_label(p,"outside","",Rect2(14,265,490,44),18,B.IVORY,true)
	_label(p,"wear","部位の耐久",Rect2(18,319,147,31),20,B.GOLD)
	_label(p,"condition","",Rect2(171,319,330,32),17,B.MUTED)
	for key in GameData.Part.values():
		var y: int = 356+key*40
		_label(p,"part%d"%key,GameData.PART_NAMES[key],Rect2(18,y,90,37))
		var track := ColorRect.new()
		track.color = Color("081822")
		B.put(p,track,Rect2(108,y+12,GAUGE_W,13))
		var bar := ColorRect.new()
		B.put(track,bar,Rect2(0,0,GAUGE_W,13))
		_gauges[key] = bar
		_label(p,"life%d"%key,"",Rect2(288,y,211,37),18,B.MINT,true)
	_label(p,"cargo","",Rect2(18,486,485,40),17,B.MUTED)

func _build_inspector() -> void:
	_body = B.board(_panel,Rect2(552,133,676,541),COLOR_LINE,COLOR_FIELD)
	_badge = TextureRect.new()
	_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_badge.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_badge.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_badge.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	B.put(_body,_badge,Rect2(20,15,48,48))
	_label(_body,"item","",Rect2(79,10,567,50),24,B.GOLD)
	_label(_body,"status","",Rect2(22,67,634,35),18,B.MUTED)
	for i in Data.SLOTS.size():
		var key: String = Data.SLOTS[i]
		_slot_buttons[key] = _button(_body,key,Data.NAMES[i],"",_switch.bind(key),Rect2(19+i*129,16,121,44))
	for i in 3:
		_choices.append(_button(_body,"Choice%d"%i,"","",_choose.bind(i),Rect2(20+i*216,71,206,44),"plain",17))
	_ribbon = B.board(_body,Rect2(20,120,636,228),COLOR_LINE,Color("102632"))
	_label(_ribbon,"fixed","固定性能",Rect2(16,1,219,38),16,B.GOLD)
	_label(_ribbon,"before","いま",Rect2(244,1,105,38),17,B.MUTED,true)
	_label(_ribbon,"after","変更後",Rect2(379,1,122,38),17,B.MUTED,true)
	_label(_ribbon,"diff","変化",Rect2(504,1,119,38),17,B.MUTED,true)
	for i in 5:
		var row := ColorRect.new()
		row.color = COLOR_ROW if i%2==0 else Color("17313c")
		B.put(_ribbon,row,Rect2(4,39+i*36,628,36))
		_label(row,"stat%d"%i,"",Rect2(12,0,211,36),18,B.MUTED)
		_label(row,"from%d"%i,"",Rect2(240,0,102,36),19,B.IVORY,true)
		_label(row,"arrow%d"%i,"→",Rect2(344,0,32,36),19,B.MUTED,true)
		_label(row,"to%d"%i,"",Rect2(376,0,122,36),19,B.IVORY,true)
		_label(row,"delta%d"%i,"",Rect2(500,0,119,36),18,B.MINT,true)
		_stats.append(row)
	_label(_body,"effect","",Rect2(23,353,635,34),18,B.IVORY)
	_label(_body,"cost","",Rect2(23,393,635,31),17,B.MUTED)
	_label(_body,"reason","",Rect2(23,430,635,37),18,B.GOLD)
	for i in 3:
		_actions.append(_button(_body,"Do%d"%i,"","",_do.bind(i),Rect2(20+i*215,478,206,47),"plain"))
	for i in 5:
		var x := 20 + (i%2)*327
		var y := 131 + floori(i/2.0)*63
		_shoot.append(_button(_body,"Test%d"%i,"","",_trial.bind(i),Rect2(x,y,308 if i!=4 else 636,50),"plain"))
	_label(_body,"trial","",Rect2(21,316,631,72),17,B.MUTED).autowrap_mode = TextServer.AUTOWRAP_WORD_SMART

func open() -> void:
	game.close_other_panels(self)
	_overlay.show()
	_message_time = 0.0
	set_process(true)
	_show(0)

func close() -> void:
	_cancel_armor()
	if _preset_dialog != null: _preset_dialog.hide()
	if _overlay != null: _overlay.hide()
	set_process(false)

func is_open() -> bool:
	return _overlay != null and _overlay.visible

func _show(index: int) -> void:
	_page = index
	_after = false
	_message_time = 0.0
	for i in PAGES.size():
		B.dress(_tabs[i],ICONS[i],"gold" if i==index else "plain",19)
	var parts := _page==3
	_badge.visible = not parts
	_fields.item.visible = not parts
	_fields.status.visible = not parts
	for b in _slot_buttons.values(): b.visible = parts
	for b in _choices: b.visible = parts
	for b in _shoot: b.visible = _page==4
	for b in _actions: b.visible = false
	_ribbon.visible = _page!=4
	_fields.trial.visible = _page==4
	_fields.effect.visible = _page!=4
	_fields.effect.position.y = 357 if parts else 353
	if parts: _switch(_slot)
	else: refresh()

func _switch(slot: String) -> void:
	_slot = slot
	var ids := Data.choices(_slot)
	_part = str(game.base.vehicle_loadout[slot])
	for key in _slot_buttons:
		B.dress(_slot_buttons[key],"","on" if key==slot else "plain",18)
	for i in _choices.size():
		_choices[i].visible = i < ids.size()
		if i < ids.size():
			_choices[i].text = Data.name_of(slot,ids[i])
			_choices[i].tooltip_text = VehicleLoadout.part(slot,ids[i]).desc
	_message_time = 0.0
	refresh()

func _choose(index: int) -> void:
	_part = Data.choices(_slot)[index]
	_message_time = 0.0
	refresh()

func _set_after(value: bool) -> void:
	_after = value
	refresh()

func _process(delta: float) -> void:
	if not is_open() or _armor_dialog.visible or _preset_dialog.visible: return
	_message_time -= delta
	_update_left -= delta
	if _update_left <= 0.0: refresh()

func _status_ship(cargo: Dictionary) -> void:
	var base = game.base
	var state: Dictionary = base.vehicle_loadout
	var frame := Data.name_of("chassis",state.chassis)
	_say("frame",frame,B.GOLD)
	_say("shield","防御　%d" % base.vehicle_defense(),B.MINT)
	var label := "積載　%d / %d　　新たに積む分　%d　　空き　%d" % [cargo.weight,cargo.max,cargo.held,cargo.free]
	if state.get("prototype_unlimited",false): label += "　　試作で積載制限を解除中"
	_say("weight",label,B.ALERT if cargo.free<0 else B.IVORY)
	_say("cargo","外装など %d　　荷物・装備など %d　　燃料 %s" % [cargo.parts,cargo.weight-cargo.parts,Levels.level_text(base.fuel)],B.MUTED)
	var can_try: bool = _page == 0 and state.armor == "none"
	_current.visible = can_try
	_try.visible = can_try
	_fields.outside.visible = not can_try
	_say("outside","いまの外装　／　" + Data.name_of("armor",state.armor),B.MUTED)
	var mode: bool = _after and can_try
	B.dress(_current,"check" if not mode else "","on" if not mode else "plain",18)
	B.dress(_try,"check" if mode else "","on" if mode else "plain",18)
	if mode: _say("shield","試着　防御 %.0f" % game.base._armor_comparison("plate").defense,B.GOLD)
	var key := "%s/%s/%s/%s" % [state.chassis,state.armor,mode,state.primary]
	if _last != key:
		_last = key
		_preview.set_after(mode)
	var condition := "100 で万全"
	var tint := B.MUTED
	if base.engine_leaking():
		condition = "燃料もれ　走行装置を修理しよう"
		tint = B.ALERT
	elif base.condition(GameData.Part.DRIVE) < GameData.PART_BAD:
		condition = "不調　最高速度が %.0f に低下" % base.speed_limit()
		tint = B.ALERT
	elif base.condition(GameData.Part.MACHINE) < GameData.PART_BAD:
		condition = "不調　加工の速さが半分"
		tint = B.ALERT
	elif game.emergency_repair_target()>=0:
		condition = "整備で傷を直せます"
		tint = B.GOLD
	_say("condition",condition,tint)
	for id in _gauges:
		var life: float = base.condition(id)
		var weak := life < GameData.PART_BAD
		var ink := B.ALERT if weak else (B.GOLD if life < GameData.REPAIR_BELOW else B.MINT)
		var bar: ColorRect = _gauges[id]
		bar.size.x = roundf(GAUGE_W*clampf(life/100.0,0.0,1.0))
		bar.color = ink
		var suffix := "　修理中" if base.repair_reserved.has(id) else ("　要修理" if weak else "")
		_say("life%d"%id,(Levels.level_text(life)+" / 100")+suffix,ink)

func _act(i: int, text: String, icon: String, enabled: bool, primary := false, reason := "") -> void:
	var b: Button = _actions[i]
	b.visible = true
	b.text = text
	b.disabled = not enabled
	b.tooltip_text = reason if not enabled else ""
	B.dress(b,icon,"gold" if primary else "sea",18)

func _market_reason() -> String:
	if not game.get_meta("quarry_winch_trial",false) or game.world.region != PrototypeTownLoop.FIRST_TOWN_REGION:
		return "はじまりの街の市場で取り扱っています。"
	return _town_reason()

func _town_reason() -> String:
	if not game.town.location_ok(): return "街に停泊中に利用できます。"
	return game.town.entry_reason()

func _table(data: Dictionary) -> void:
	var rows: Array = data.stats
	var title := "固定性能"
	if _page==2: title = "耐久（応急修理板1個）"
	if _page==3: title = "試作・固定性能"
	_ribbon.position.y = 124 if _page == 3 else 113
	_say("fixed",title,B.GOLD)
	_say("before","いま",B.MUTED)
	var after := "変更後"
	if _page in [1,2]: after = data.to
	if _page==0 and data.fitted: after = "装着中"
	_say("after",after,B.MUTED)
	var rh := floorf(180.0/rows.size())
	for i in _stats.size():
		var band: ColorRect = _stats[i]
		band.visible = i < rows.size()
		if not band.visible: continue
		band.position.y = 40+rh*i
		band.size.y = rh
		for l in band.get_children(): l.size.y = rh
		var item: Dictionary = rows[i]
		_say("stat%d"%i,item.name,B.MUTED)
		_say("from%d"%i,item.from)
		_say("to%d"%i,item.to,item.color)
		_say("delta%d"%i,item.delta,item.color)
	if _page!=3:
		_say("item",data.title,B.GOLD)
		_say("status",data.status,B.MUTED)
	_say("cost",data.materials,B.MUTED)
	_say("reason",data.note,B.GOLD)

func refresh() -> void:
	if not is_open() or game==null or game.base==null: return
	_update_left = 0.4
	var cargo := Data.load_info(game)
	_status_ship(cargo)
	match _page:
		0:
			var d := Data.armor(game,cargo)
			_badge.texture = GameData.item_tex(Data.Kit) if game.base.vehicle_loadout.armor!="composite" else B.icon("hull")
			_table(d)
			_say("effect","装甲　%s → %s" % [d.from,d.to] if not d.fitted else "舟をねらう攻撃の被害を減らします。",B.IVORY)
			if d.fitted:
				_actions[0].hide()
				_actions[1].hide()
			else:
				_act(0,"作り方を見る","work",true,not d.ok)
				_act(1,"装着を確認","check",d.ok,d.ok,d.note)
			_act(2,"整備を見る","fix",true)
		1:
			var d := Data.trailer(game,cargo)
			var reason := _market_reason()
			_badge.texture = GameData.item_tex(Data.Winch)
			_table(d)
			_say("effect","荷台で積める量が増えます。1回の作業量は同じです。" if reason.is_empty() else reason,B.GOLD if reason else B.IVORY)
			_act(0,"市場へ","market",reason.is_empty(),true,reason)
			_act(1,"倉庫を見る","load",true)
		2:
			var d := Data.service(game)
			var reason := _town_reason()
			_badge.texture = GameData.item_tex(Data.Repair)
			_table(d)
			_say("effect","街では代金を払って修理することもできます。" if reason.is_empty() else reason)
			_repair_target = d.target
			_act(0,"修理板を1個使う","fix",d.ok,d.ok,d.note)
			_act(1,"修理板の作り方","work",true,not d.ok)
			_act(2,"整備ヤードへ","harbor",reason.is_empty(),false,reason)
		3:
			var d := Data.prototype(game,cargo,_slot,_part)
			_table(d)
			var ids := Data.choices(_slot)
			for i in ids.size():
				B.dress(_choices[i],"","gold" if ids[i]==_part else "plain",17)
			_say("effect",d.status)
			_act(0,"装備中" if d.equipped else "付けかえる","fix",d.ok,true,d.note)
			_act(1,"試し撃ちへ","bell",true)
		4:
			_test_view()
	if _message_time > 0:
		_say("reason",_message,B.MINT)

func _targets() -> Array:
	var targets: Array=[]
	if not is_instance_valid(game.enemies_root):return targets
	for e in game.enemies_root.get_children():
		if e is Enemy and not e.dead and not e.is_queued_for_deletion() and e.practice_left>=0:
			targets.append(e)
	return targets

func _stop_practice() -> void:
	var group:=_targets()
	for target in group:
		# Do not damage, award drops, or change regular encounters.
		target.dismiss_practice()
	if not group.is_empty():
		game.base.vehicle_loadout.last_note="試験を終えました。使った弾や舟の傷はそのままです。"

func _test_view() -> void:
	var state: Dictionary = game.base.vehicle_loadout
	var ammo := int(state.ammo)
	_badge.texture = B.icon("bell")
	_say("item","試し撃ち　／　試験弾薬 %d 発"%ammo,B.GOLD)
	var group:=_targets()
	var warning:="試験でも舟が傷みます。3回攻撃すると帰ります。"
	if not group.is_empty():
		warning="試験中　あと %d 回まで攻撃します。下のボタンで中止できます。"%group[0].practice_left
	_say("status",warning,B.ALERT)
	for i in 2:
		var slot := "primary" if i==0 else "secondary"
		var part := VehicleLoadout.selected(state,slot)
		var b: Button = _shoot[i]
		var title := "主砲" if i==0 else "補助砲"
		b.disabled = part.damage <=0 or ammo<int(part.ammo)
		b.text = "%sを撃つ　弾 %d 発"%[title,part.ammo]
		if part.damage<=0: b.text = title + "がありません"
		elif b.disabled: b.text = "%s　弾が不足（%d 発）"%[title,part.ammo]
		B.dress(b,"go","sea",18)
	_shoot[2].disabled=not group.is_empty()
	_shoot[2].text = "試験用のサソリを呼ぶ" if group.is_empty() else "試験中　あと %d 回"%group[0].practice_left
	_shoot[3].text = "試験弾薬を6発補給"
	_shoot[3].disabled = ammo>=99
	if ammo>=99: _shoot[3].text = "弾薬は上限です"
	_shoot[4].text = "戦闘の試作セットを確認"
	B.dress(_shoot[2],"bell","danger",18)
	B.dress(_shoot[3],"plus","sea",18)
	B.dress(_shoot[4],"menu","plain",18)
	_say("trial",str(state.get("last_note","")).replace("試験用の既存敵を呼ぶ","試験用のサソリを呼ぶ"),B.MUTED)
	_say("cost","主砲　%s　　補助砲　%s"%[Data.name_of("primary",state.primary),Data.name_of("secondary",state.secondary)])
	_say("reason","試作部品で装備してから試し撃ちできます。" if group.is_empty() else "試験のサソリだけを帰します。使った弾と舟の傷は残ります。",B.GOLD)
	_act(0,"試作部品へ","work",true)
	if not group.is_empty():
		_act(1,"試験をやめる","back",true,true)
	else:
		_actions[1].hide()

func _trial(index: int) -> void:
	if not is_open() or _page != 4 or _shoot[index].disabled: return
	match index:
		0,1: game.fire_vehicle_weapon("primary" if index==0 else "secondary")
		2: game.spawn_vehicle_test_enemy()
		3: game.refill_vehicle_ammo()
		4:
			_preset_dialog.popup_centered(Vector2i(680,260))
			_preset_dialog.get_cancel_button().grab_focus()
	refresh()

func _combat_preset() -> void:
	if is_open() and _page==4 and _preset_dialog.visible:
		_preset_dialog.hide()
		game.apply_vehicle_combat_preset()
		refresh()

func _do(index: int) -> void:
	if not is_open() or not _actions[index].visible or _actions[index].disabled: return
	_message_time = 0.0
	match _page:
		0:
			if index==0: game.craft_ui.open_entry("armor_plate_kit")
			elif index==1: preview_armor("plate")
			else: _show(2)
		1:
			if index==1:
				game.inventory_ui.open()
			elif _market_reason().is_empty():
				game.town_ui.open()
				if game.town_ui.is_open(): game.town_ui._open_winch_offer()
		2:
			if index==0:
				var target: int = game.emergency_repair_target()
				# This view stays live. Do not spend a plate on a different part
				# if an AI repair reservation changed in between two UI updates.
				if target>=0 and target==_repair_target and AutoCraftGuard.available(game,Data.Repair)>0 and game.emergency_repair():
					_notify("%sを修理しました。耐久 %.1f / 100" % [GameData.PART_NAMES[target],game.base.condition(target)])
			elif index==1:
				game.craft_ui.open_entry("repair_stone")
			elif _town_reason().is_empty():
				game.town_ui.open()
				if game.town_ui.is_open(): game.town_ui.show_facility("service")
		3:
			if index==0:
				if _slot=="chassis" and _part=="medium" and Data.upper_in_use(game):
					refresh()
					return
				game.equip_vehicle_part(_slot,_part)
				if game.base.vehicle_loadout[_slot]==_part:
					_notify("試作部品を変更しました。材料は使っていません。")
			else: _show(4)
		4:
			if index==0:_show(3)
			elif index==1:_stop_practice()
	refresh()

func _notify(text: String) -> void:
	_message = text
	_message_time = 5.0

func preview_armor(id: String) -> void:
	if not is_open(): return
	if _page!=0: _show(0)
	var q: Dictionary = game.base.begin_armor_preview(id)
	_armor_token = int(q.token)
	var first := "左右に鉄板を付けて、舟を守ります。"
	var damage: float = game.vehicle_test_enemy_damage()
	var lines := PackedStringArray([
		first,"舟の防御　%.0f → %.0f　　攻撃 %.0f の被害　%.0f → %.0f"%[
			q.before_defense,q.defense,damage,game.base.damage_after_armor(damage),maxf(0,damage-q.defense)]])
	if q.stock>0:
		lines.append("積載　%d → %d / %d　　新たに積む分 %d　　空き %d"%[q.before_weight,q.used,q.capacity,q.reserved,q.left])
	lines.append("倉庫のキット1個を使います。鉄と皮は追加で使いません。")
	lines.append("耐久や燃料は回復しません。取り外し・交換はできません。")
	if not q.ok:
		lines = PackedStringArray(["装着できません。キットは消費しません。",str(q.reason).replace("。","。\n").strip_edges()])
	_armor_dialog.dialog_text = "\n".join(lines)
	_armor_dialog.get_ok_button().disabled = not q.ok
	_armor_dialog.popup_centered(Vector2i(748,310))
	_armor_dialog.get_cancel_button().grab_focus()

func _cancel_armor() -> void:
	if game != null and game.base != null: game.base.cancel_armor_preview()
	_armor_token = -1
	if _armor_dialog != null: _armor_dialog.hide()

func _confirm_armor() -> void:
	if not _armor_dialog.visible or _armor_dialog.get_ok_button().disabled: return
	var prior: float = game.base.vehicle_defense()
	var attack: float = game.vehicle_test_enemy_damage()
	var damage: float = game.base.damage_after_armor(attack)
	var ok: bool = game.base.confirm_armor_install(_armor_token)
	_armor_token = -1
	if ok:
		_armor_dialog.hide()
		_notify("装甲を取り付けました。防御 %.0f → %.0f　攻撃 %.0f の被害 %.0f → %.0f"%[
				prior,game.base.vehicle_defense(),attack,damage,game.base.damage_after_armor(attack)])
	else:
		_armor_dialog.dialog_text = "倉庫の数や予約、装備が変わりました。\nキットは消費していません。\nいったん戻り、もう一度確認してください。"
		_armor_dialog.get_ok_button().disabled = true
		_armor_dialog.get_cancel_button().grab_focus()
	refresh()

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_V:
			if is_open(): close()
			else: open()
			get_viewport().set_input_as_handled()
		elif event.keycode == KEY_ESCAPE and is_open():
			close()
			get_viewport().set_input_as_handled()
